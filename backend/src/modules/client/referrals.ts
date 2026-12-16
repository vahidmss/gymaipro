import {
  BadRequestException,
  Body,
  Controller,
  Get,
  Injectable,
  Post,
  Query,
  UseGuards,
} from "@nestjs/common";
import { CurrentUser } from "../../common/decorators/current-user.decorator";
import { JwtAuthGuard } from "../../common/guards/jwt-auth.guard";
import { FinanceSessionGuard } from "../finance/finance-session.guard";
import { FinanceService } from "../finance/finance.service";
import { object, text } from "../finance/finance.rules";

@Injectable()
export class ReferralDataService {
  constructor(private finance: FinanceService) {}
  async register(actor: string, body: any) {
    const username = text(body.username, "نام کاربری معرف", 20);
    return this.finance.store.transaction(async (tx) => {
      const user = await this.finance.store.user(tx, actor);
      const referrer = await tx.user.findFirst({
        where: {
          username: { equals: username, mode: "insensitive" },
          isActive: true,
          isBanned: false,
          isSystem: false,
        },
      });
      if (!referrer || referrer.id === actor)
        throw new BadRequestException("معرف معتبر نیست");
      const where = {
        userId: actor,
        kind: "validated_referrals",
        key: "signup",
      };
      const prior = await tx.clientDocument.findUnique({
        where: { userId_kind_key: where },
      });
      if (prior) {
        if (object(prior.data).referrer_id !== referrer.id)
          throw new BadRequestException("معرف قبلاً ثبت شده است");
        return { success: true };
      }
      if (Date.now() - user.createdAt.getTime() > 7 * 86400000)
        throw new BadRequestException(
          "ثبت معرف فقط در هفته نخست عضویت مجاز است",
        );
      let parent: string | undefined = referrer.id;
      for (let depth = 0; parent && depth < 32; depth++) {
        if (parent === actor)
          throw new BadRequestException("دعوت حلقه‌ای مجاز نیست");
        const link = await tx.clientDocument.findUnique({
          where: {
            userId_kind_key: {
              userId: parent,
              kind: "validated_referrals",
              key: "signup",
            },
          },
        });
        parent = object(link?.data).referrer_id;
        if (depth === 31 && parent)
          throw new BadRequestException("زنجیره معرف قابل ثبت نیست");
      }
      await tx.clientDocument.create({
        data: {
          ...where,
          data: {
            referrer_id: referrer.id,
            referrer_username: referrer.username,
          },
        },
      });
      await this.finance.store.audit(
        tx,
        actor,
        actor,
        "referral_registered",
        actor,
        { referrer_id: referrer.id },
      );
      return { success: true };
    }, "referrals");
  }
  async summary(actor: string, q: any) {
    const db = this.finance.store.prisma;
    await this.finance.store.user(db, actor);
    const where = {
      kind: "validated_referrals",
      data: { path: ["referrer_id"], equals: actor },
      user: { isActive: true, isBanned: false, isSystem: false },
    };
    const [total, rows, own] = await Promise.all([
      db.clientDocument.count({ where }),
      db.clientDocument.findMany({
        where,
        include: { user: { include: { profile: true } } },
        orderBy: { createdAt: "desc" },
        take: Math.min(200, Math.max(1, Number(q.limit) || 50)),
        skip: Math.max(0, Math.floor(Number(q.offset) || 0)),
      }),
      db.clientDocument.findUnique({
        where: {
          userId_kind_key: {
            userId: actor,
            kind: "validated_referrals",
            key: "signup",
          },
        },
      }),
    ]);
    return {
      total_referrals: total,
      referrer_username: object(own?.data).referrer_username || null,
      users: rows.map((r) => ({
        id: r.userId,
        username: r.user.username,
        first_name: r.user.profile?.firstName,
        last_name: r.user.profile?.lastName,
        avatar_url: r.user.profile?.avatarUrl,
        referred_at: r.createdAt.toISOString(),
      })),
    };
  }
}
@Controller("client/referrals")
@UseGuards(JwtAuthGuard, FinanceSessionGuard)
export class ReferralDataController {
  constructor(private service: ReferralDataService) {}
  @Get() summary(@CurrentUser("id") actor: string, @Query() q: any) {
    return this.service.summary(actor, q);
  }
  @Post() register(@CurrentUser("id") actor: string, @Body() body: any) {
    return this.service.register(actor, body);
  }
}
