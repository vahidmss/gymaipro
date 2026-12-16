import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from "@nestjs/common";
import { FinanceDiscount } from "@prisma/client";
import { FinanceStore, FinanceTx } from "./finance.store";
import {
  addDays,
  cart,
  discountAmount,
  integer,
  object,
  text,
} from "./finance.rules";

export const DEFAULT_PLAN = {
  plan_id: "coach_pro",
  title: "برنامه مربی هوشمند",
  description: "برنامه تمرینی شخصی و همراهی مربی هوشمند",
  price_rial: 990000,
  validity_days: 33,
  features: [
    "ساخت برنامه تمرینی شخصی",
    "گفتگو و اصلاح برنامه",
    "تمرین لایو و بازبینی",
  ],
};
export const DEFAULT_COMMISSION = {
  commission_percentage: 0,
  hold_days: 3,
  edit_window_days: 3,
};

@Injectable()
export class FinanceCatalog {
  constructor(private store: FinanceStore) {}
  async setting(tx: FinanceTx, kind: string, key: string) {
    return tx.financeSetting.findFirst({
      where: { kind, key, isActive: true },
      orderBy: { createdAt: "desc" },
    });
  }
  async price(tx: FinanceTx, sku: string) {
    if (sku !== "coach_pro")
      throw new BadRequestException("پلن انتخاب‌شده قابل خرید نیست");
    const row = await this.setting(tx, "plan", sku);
    // A deliberately inactive stored SKU must never fall back to an enabled price.
    if (
      !row &&
      (await tx.financeSetting.count({ where: { kind: "plan", key: sku } }))
    )
      throw new BadRequestException("این پلن غیرفعال است");
    return row
      ? { ...object(row.data), id: row.id }
      : { ...DEFAULT_PLAN, id: "default-coach-pro" };
  }
  async commission(tx: FinanceTx) {
    const row = await this.setting(tx, "commission", "default");
    return row ? object(row.data) : DEFAULT_COMMISSION;
  }
  async discount(
    tx: FinanceTx,
    user: string,
    code: string,
    original: number,
    category: string,
    countPending: boolean,
  ): Promise<{ row: FinanceDiscount; amount: number }> {
    const row = await tx.financeDiscount.findUnique({
      where: { code: code.toUpperCase() },
    });
    const now = new Date();
    if (
      !row ||
      row.status !== "active" ||
      (row.startDate && row.startDate > now) ||
      (row.expiryDate && row.expiryDate <= now) ||
      original < row.minPurchaseRial ||
      (row.allowedUsers.length > 0 && !row.allowedUsers.includes(user)) ||
      row.blockedUsers.includes(user) ||
      (category !== "preview" &&
        row.categories.length > 0 &&
        !row.categories.includes(category))
    ) {
      throw new BadRequestException("کد تخفیف برای این خرید معتبر نیست");
    }
    const counted = countPending
      ? {
          OR: [
            { status: "completed" },
            {
              status: { in: ["pending", "processing"] },
              expiresAt: { gt: now },
            },
          ],
        }
      : { status: "completed" };
    const [total, personal, paid] = await Promise.all([
      tx.financeOrder.count({ where: { discountCodeId: row.id, ...counted } }),
      tx.financeOrder.count({
        where: { discountCodeId: row.id, userId: user, ...counted },
      }),
      row.newUsersOnly
        ? tx.financeOrder.count({
            where: { userId: user, status: "completed" },
          })
        : 0,
    ]);
    if (
      (row.maxTotalUsage != null && total >= row.maxTotalUsage) ||
      (row.maxUsagePerUser != null && personal >= row.maxUsagePerUser) ||
      (row.newUsersOnly && paid > 0)
    )
      throw new BadRequestException("سقف استفاده از تخفیف پر شده است");
    return { row, amount: discountAmount(original, row) };
  }
  async quote(tx: FinanceTx, user: string, value: ReturnType<typeof cart>) {
    await this.store.user(tx, user);
    let original = 0;
    let snapshot: Record<string, any> = {};
    let trainerId = value.trainerId;
    let serviceType = value.serviceType;
    if (value.kind === "WALLET_TOPUP") {
      original = value.amountRial!;
      snapshot.title = "شارژ کیف پول";
    } else if (value.kind === "COACH_PLAN") {
      snapshot = { ...(await this.price(tx, value.sku || "coach_pro")) };
      original = integer(snapshot.price_rial, "قیمت", 1);
      snapshot.type = "monthly";
    } else {
      let program: any;
      if (value.kind === "PROGRAM_RENEWAL") {
        program = await tx.workoutProgram.findFirst({
          where: { id: value.programId || "", athleteId: user },
          include: {
            trainer: { include: { profile: true, trainerDetail: true } },
          },
        });
        if (
          !program?.trainerId ||
          program.trainer?.isSystem ||
          object(program.clientDocument).is_deleted === true
        )
          throw new BadRequestException("این برنامه قابل تمدید نیست");
        trainerId = program.trainerId;
        serviceType = "training";
      }
      if (
        !trainerId ||
        trainerId === user ||
        !["training", "diet", "consulting", "package"].includes(
          serviceType || "",
        )
      )
        throw new BadRequestException("مربی یا خدمت نامعتبر است");
      const trainer =
        program?.trainer ||
        (await tx.user.findUnique({
          where: { id: trainerId },
          include: { profile: true, trainerDetail: true },
        }));
      if (
        !trainer ||
        trainer.role !== "TRAINER" ||
        trainer.isSystem ||
        !trainer.isActive ||
        trainer.isBanned
      )
        throw new BadRequestException("مربی در دسترس نیست");
      if (
        await tx.userBlock.count({
          where: {
            OR: [
              { blockerId: user, blockedId: trainerId },
              { blockerId: trainerId, blockedId: user },
            ],
          },
        })
      )
        throw new ForbiddenException("ارتباط با این مربی مجاز نیست");
      const details = object(trainer.profile?.clientDetails);
      const field = {
        training: "monthly_training_cost",
        diet: "monthly_diet_cost",
        consulting: "monthly_consulting_cost",
        package: "package_final_cost",
      }[serviceType!]!;
      if (details[`service_${serviceType}_enabled`] === false)
        throw new BadRequestException("این خدمت غیرفعال است");
      // The trainer editor is explicitly in TOMANS; checkout and receipts are RIALS.
      const tomans =
        serviceType === "package"
          ? Math.floor(
              (Number(details.monthly_training_cost || 0) +
                Number(details.monthly_diet_cost || 0)) *
                (1 - Number(details.package_discount_pct || 0) / 100),
            )
          : serviceType === "consulting"
            ? Number(details.monthly_consulting_cost || 0) > 0
              ? Number(details.monthly_consulting_cost)
              : Math.floor(Number(details.monthly_training_cost || 0) / 2)
            : details[field];
      original = integer(Number(tomans) * 10, "قیمت خدمت مربی", 1, 500_000_000);
      if (value.kind === "PROGRAM_RENEWAL") {
        const latest = await tx.trainerPurchase.findFirst({
          where: {
            userId: user,
            trainerId,
            serviceType: "training",
            order: { status: "completed" },
          },
          orderBy: { createdAt: "desc" },
        });
        const full = latest?.originalAmountRial || original;
        original = Math.floor(full / 2);
        snapshot.full_price_rial = full;
        const fromDocument = new Date(
          object(program.clientDocument).expiry_date ||
            object(program.clientDocument).expires_at ||
            0,
        );
        const currentExpiry =
          program.endDate ||
          (fromDocument.getTime() > 0
            ? fromDocument
            : addDays(program.createdAt, 33));
        snapshot.new_expiry = addDays(
          new Date(Math.max(Date.now(), currentExpiry.getTime())),
          33,
        ).toISOString();
        snapshot.current_expiry = currentExpiry.toISOString();
        snapshot.program_name = program.title;
      }
      snapshot = {
        ...snapshot,
        title:
          value.kind === "PROGRAM_RENEWAL"
            ? "تمدید برنامه مربی"
            : "خرید خدمت مربی",
        trainer_id: trainerId,
        trainer_name:
          trainer.profile?.displayName || trainer.username || "مربی",
        service_type: serviceType,
        commission: await this.commission(tx),
        validity_days: 30,
      };
    }
    integer(original, "قیمت", 1);
    let discount: FinanceDiscount | undefined;
    let reduction = 0;
    if (value.discountCode) {
      const result = await this.discount(
        tx,
        user,
        value.discountCode,
        original,
        value.kind === "COACH_PLAN" ? "subscription" : "trainerService",
        true,
      );
      discount = result.row;
      reduction = result.amount;
    }
    snapshot.discount_code = discount?.code || null;
    return {
      originalAmountRial: original,
      amountRial: original - reduction,
      discountAmountRial: reduction,
      discountCodeId: discount?.id,
      snapshot,
      trainerId,
      serviceType,
    };
  }
  async saveSetting(actor: string, kind: string, body: any, id?: string) {
    await this.store.admin(actor);
    return this.store.transaction(async (tx) => {
      await this.store.admin(actor, tx);
      const old = id
        ? await tx.financeSetting.findUnique({ where: { id } })
        : null;
      if (id && (!old || old.kind !== kind)) throw new NotFoundException();
      const input = { ...object(old?.data), ...body };
      const key =
        kind === "plan"
          ? text(input.plan_id || old?.key, "پلن", 80)
          : "default";
      let data: any;
      if (kind === "plan") {
        if (key !== "coach_pro")
          throw new BadRequestException("شناسه محصول نامعتبر است");
        data = {
          plan_id: key,
          title: text(input.title, "عنوان"),
          description: text(input.description || "", "توضیحات", 2000, 0),
          price_rial: integer(input.price_rial, "قیمت", 1, 500_000_000),
          validity_days: integer(input.validity_days, "مدت", 1, 365),
          features:
            Array.isArray(input.features) && input.features.length <= 30
              ? input.features.map((s: unknown) => text(s, "ویژگی", 300))
              : [],
        };
      } else if (kind === "commission") {
        const pct = Number(input.commission_percentage);
        if (!Number.isFinite(pct) || pct < 0 || pct > 100)
          throw new BadRequestException("کمیسیون نامعتبر است");
        data = {
          commission_percentage: pct,
          hold_days: integer(input.hold_days, "مهلت نگهداری", 0, 365),
          edit_window_days: integer(
            input.edit_window_days ?? 3,
            "مهلت ادیت",
            0,
            90,
          ),
        };
      } else throw new BadRequestException();
      if (body.is_active !== undefined && typeof body.is_active !== "boolean")
        throw new BadRequestException();
      if (body.is_active !== false)
        await tx.financeSetting.updateMany({
          where: { kind, key, isActive: true },
          data: { isActive: false },
        });
      else if (old?.isActive)
        await tx.financeSetting.update({
          where: { id: old.id },
          data: { isActive: false },
        });
      const saved = await tx.financeSetting.create({
        data: {
          kind,
          key,
          data,
          isActive: body.is_active !== false,
          createdBy: actor,
        },
      });
      await this.store.audit(tx, actor, actor, "setting", saved.id, {
        kind,
        before: old?.data ?? {},
        after: data,
      });
      return saved;
    });
  }
}
