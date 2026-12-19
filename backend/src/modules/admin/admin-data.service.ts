import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from "@nestjs/common";
import { Prisma, Role } from "@prisma/client";
import { createHash } from "node:crypto";
import { FinanceService } from "../finance/finance.service";
import { integer, object, text } from "../finance/finance.rules";
import { ClientService } from "../client/client.service";
import { RealtimeService } from "../../common/realtime.module";

@Injectable()
export class AdminDataService {
  constructor(
    private finance: FinanceService,
    private client: ClientService,
    private events: RealtimeService,
  ) {}
  private get store() {
    return this.finance.store;
  }
  private get prisma() {
    return this.store.prisma;
  }
  private page(q: any) {
    return {
      take: Math.min(200, Math.max(1, Math.floor(Number(q.limit) || 50))),
      skip: Math.max(0, Math.min(1000000, Math.floor(Number(q.offset) || 0))),
    };
  }
  private userWhere(q: any): Prisma.UserWhereInput {
    const role = q.role ? String(q.role).toUpperCase() : undefined;
    if (role && !Object.values(Role).includes(role as Role))
      throw new BadRequestException("نقش نامعتبر");
    const search = q.search ? text(q.search, "جستجو", 100) : null;
    let ids: string[] | undefined;
    if (q.ids) {
      try {
        ids = JSON.parse(q.ids);
      } catch {
        throw new BadRequestException("شناسه‌ها نامعتبرند");
      }
      if (
        !Array.isArray(ids) ||
        ids.length > 200 ||
        ids.some((id) => typeof id !== "string")
      )
        throw new BadRequestException();
    }
    return {
      ...(ids ? { id: { in: ids } } : {}),
      ...(role ? { role: role as Role } : {}),
      ...(search
        ? {
            OR: [
              { username: { contains: search, mode: "insensitive" } },
              { phone: { contains: search } },
              {
                profile: {
                  is: {
                    OR: [
                      {
                        displayName: { contains: search, mode: "insensitive" },
                      },
                      { firstName: { contains: search, mode: "insensitive" } },
                      { lastName: { contains: search, mode: "insensitive" } },
                    ],
                  },
                },
              },
            ],
          }
        : {}),
    };
  }
  private userRow(r: any) {
    return {
      ...this.client.profileRow(r),
      id: r.id,
      created_at: r.createdAt.toISOString(),
      is_banned: r.isBanned,
      banned: r.isBanned,
      is_active: r.isActive,
      is_system: r.isSystem,
      is_public: r.profile?.isPublicProfile,
      ban_reason: object(r.profile?.clientDetails).ban_reason || null,
    };
  }
  async users(actor: string, q: any) {
    await this.store.admin(actor);
    const rows = await this.prisma.user.findMany({
      where: this.userWhere(q),
      include: { profile: true },
      orderBy: { createdAt: "desc" },
      ...this.page(q),
    });
    return rows.map((r) => this.userRow(r));
  }
  async userCount(actor: string, q: any) {
    await this.store.admin(actor);
    return {
      count: await this.prisma.user.count({ where: this.userWhere(q) }),
    };
  }
  async user(actor: string, id: string) {
    await this.store.admin(actor);
    const r = await this.prisma.user.findUnique({
      where: { id },
      include: { profile: true },
    });
    if (!r) throw new NotFoundException();
    return this.userRow(r);
  }
  async changeUser(actor: string, id: string, body: any) {
    return this.store.transaction(async (tx) => {
      await this.store.admin(actor, tx);
      const target = await tx.user.findUnique({
        where: { id },
        include: { profile: true },
      });
      if (!target) throw new NotFoundException();
      if (target.isSystem || id === actor)
        throw new ForbiddenException("این حساب محافظت شده است");
      const data: Prisma.UserUpdateInput = {};
      if (body.role !== undefined) {
        const role = text(body.role, "نقش", 20).toUpperCase();
        if (!Object.values(Role).includes(role as Role))
          throw new BadRequestException("نقش نامعتبر");
        if (
          target.role === "TRAINER" &&
          role !== "TRAINER" &&
          (await tx.trainerPurchase.count({
            where: { trainerId: id, status: { in: ["paid", "active"] } },
          }))
        )
          throw new BadRequestException(
            "ابتدا خریدهای فعال مربی را تعیین تکلیف کنید",
          );
        data.role = role as Role;
      }
      for (const [input, column] of [
        ["is_banned", "isBanned"],
        ["is_active", "isActive"],
      ] as const) {
        if (body[input] !== undefined) {
          if (typeof body[input] !== "boolean") throw new BadRequestException();
          data[column] = body[input];
        }
      }
      if (!Object.keys(data).length)
        throw new BadRequestException("تغییر معتبری درخواست نشده است");
      const nextRole = (data.role as Role | undefined) ?? target.role;
      const nextBanned = (data.isBanned as boolean | undefined) ?? target.isBanned;
      const nextActive = (data.isActive as boolean | undefined) ?? target.isActive;
      if (target.role === Role.ADMIN && (nextRole !== Role.ADMIN || nextBanned || !nextActive)) {
        const otherActiveAdmins = await tx.user.count({
          where: { role: Role.ADMIN, isActive: true, isBanned: false, isSystem: false, NOT: { id } },
        });
        if (otherActiveAdmins < 1) {
          throw new ForbiddenException("امکان تغییر نقش یا غیرفعال‌سازی آخرین ادمین فعال وجود ندارد");
        }
      }
      const reason = text(body.reason || "تغییر توسط مدیر", "علت", 1000);
      if (body.is_banned === true && target.profile)
        await tx.profile.update({
          where: { userId: id },
          data: {
            clientDetails: {
              ...object(target.profile.clientDetails),
              ban_reason: reason,
            },
          },
        });
      const saved = await tx.user.update({
        where: { id },
        data,
        include: { profile: true },
      });
      if (saved.isBanned || !saved.isActive) {
        await tx.clientDocument.deleteMany({
          where: { userId: id, kind: "auth_refresh_session" },
        });
      }
      await this.store.audit(tx, actor, id, "admin_user_changed", id, {
        reason,
        before: {
          role: target.role,
          banned: target.isBanned,
          active: target.isActive,
        },
        after: {
          role: saved.role,
          banned: saved.isBanned,
          active: saved.isActive,
        },
      });
      return this.userRow(saved);
    });
  }
  async archiveUser(actor: string, id: string) {
    await this.changeUser(actor, id, {
      is_active: false,
      is_banned: true,
      reason: "بایگانی حساب توسط مدیر؛ سوابق مالی محفوظ است",
    });
    return { success: true, archived: true };
  }
  async programs(actor: string, kind: "workout" | "food", q: any) {
    await this.store.admin(actor);
    const delegate: any =
      kind === "workout" ? this.prisma.workoutProgram : this.prisma.mealPlan;
    const rows = await delegate.findMany({
      where: {
        ...(q.user_id ? { athleteId: q.user_id } : {}),
        ...(q.trainer_id ? { trainerId: q.trainer_id } : {}),
      },
      include: {
        athlete: { include: { profile: true } },
        trainer: { include: { profile: true } },
      },
      ...this.page(q),
      orderBy: { createdAt: "desc" },
    });
    return rows.map((r) => ({
      ...this.client.programRow(kind, r),
      user: this.userRow(r.athlete),
      trainer: r.trainer ? this.userRow(r.trainer) : null,
    }));
  }
  async archiveProgram(actor: string, kind: "workout" | "food", id: string) {
    await this.store.admin(actor);
    return this.store.transaction(async (tx) => {
      await this.store.admin(actor, tx);
      const delegate: any =
        kind === "workout" ? tx.workoutProgram : tx.mealPlan;
      const row = await delegate.findUnique({ where: { id } });
      if (!row) throw new NotFoundException();
      if (row.sourceKey)
        throw new BadRequestException("برنامه سیستمی حذف نمی‌شود");
      await delegate.update({
        where: { id },
        data: {
          clientDocument: { ...object(row.clientDocument), is_deleted: true },
          isActive: false,
        },
      });
      if (kind === "workout")
        await tx.profile.updateMany({
          where: { activeWorkoutProgramId: id },
          data: { activeWorkoutProgramId: null, activeSessionDate: null },
        });
      await this.store.audit(
        tx,
        actor,
        row.athleteId,
        "admin_program_archived",
        id,
        { kind },
      );
      return { success: true };
    });
  }
  async relations(actor: string, q: any) {
    await this.store.admin(actor);
    const statusMap = {
      active: "ACCEPTED",
      accepted: "ACCEPTED",
      pending: "PENDING",
      rejected: "REJECTED",
      ended: "TERMINATED",
      cancelled: "TERMINATED",
    };
    if (q.status && !statusMap[q.status])
      throw new BadRequestException("وضعیت نامعتبر");
    const rows = await this.prisma.trainerClientRelation.findMany({
      where: q.status ? { status: statusMap[q.status] as any } : {},
      include: {
        trainer: { include: { profile: true } },
        athlete: { include: { profile: true } },
      },
      ...this.page(q),
      orderBy: { createdAt: "desc" },
    });
    return rows.map((r) => ({
      id: r.id,
      trainer_id: r.trainerId,
      client_id: r.athleteId,
      user_id: r.athleteId,
      status: r.status === "TERMINATED" ? "ended" : r.status.toLowerCase(),
      created_at: r.createdAt.toISOString(),
      trainer: this.userRow(r.trainer),
      client: this.userRow(r.athlete),
    }));
  }
  async changeRelation(actor: string, id: string, body: any) {
    return this.store.transaction(async (tx) => {
      await this.store.admin(actor, tx);
      const row = await tx.trainerClientRelation.findUnique({
        where: { id },
        include: { trainer: true },
      });
      if (!row || row.trainer.isSystem) throw new NotFoundException();
      const status = (
        {
          active: "ACCEPTED",
          accepted: "ACCEPTED",
          pending: "PENDING",
          rejected: "REJECTED",
          ended: "TERMINATED",
          cancelled: "TERMINATED",
        } as const
      )[body.status as string];
      if (!status) throw new BadRequestException();
      await tx.trainerClientRelation.update({
        where: { id },
        data: {
          status,
          ...(status === "ACCEPTED"
            ? { startDate: row.startDate || new Date(), endDate: null }
            : { endDate: new Date() }),
        },
      });
      const count = await tx.trainerClientRelation.count({
        where: { trainerId: row.trainerId, status: "ACCEPTED" },
      });
      await tx.trainerDetail.updateMany({
        where: { userId: row.trainerId },
        data: { activeClientsCount: count },
      });
      await this.store.audit(
        tx,
        actor,
        row.athleteId,
        "admin_relation_changed",
        id,
        { before: row.status, after: status },
      );
      return { success: true };
    });
  }
  async report(actor: string, q: any) {
    await this.store.admin(actor);
    const start = q.start_date ? new Date(q.start_date) : undefined;
    const end = q.end_date ? new Date(q.end_date) : undefined;
    if (
      (start && !Number.isFinite(start.getTime())) ||
      (end && !Number.isFinite(end.getTime())) ||
      (start && end && start > end)
    )
      throw new BadRequestException("بازه نامعتبر است");
    const createdAt = {
      ...(start ? { gte: start } : {}),
      ...(end ? { lte: end } : {}),
    };
    const [
      sales,
      refunds,
      deposits,
      commissions,
      aiSales,
      wallets,
      trainerAccounts,
      payoutPenalties,
    ] = await Promise.all([
      this.prisma.financeOrder.aggregate({
        where: {
          createdAt,
          kind: { not: "WALLET_TOPUP" },
          status: { in: ["completed", "refunded"] },
        },
        _sum: { amountRial: true },
        _count: true,
      }),
      this.prisma.financeOrder.aggregate({
        where: { createdAt, kind: { not: "WALLET_TOPUP" }, status: "refunded" },
        _sum: { amountRial: true },
      }),
      this.prisma.financeOrder.aggregate({
        where: { createdAt, kind: "WALLET_TOPUP", status: "completed" },
        _sum: { amountRial: true },
      }),
      this.prisma.trainerPurchase.aggregate({
        where: { createdAt, order: { status: "completed" } },
        _sum: { commissionRial: true, trainerAmountRial: true },
      }),
      this.prisma.financeOrder.aggregate({
        where: { createdAt, kind: "COACH_PLAN", status: "completed" },
        _sum: { amountRial: true },
      }),
      this.prisma.wallet.aggregate({ _sum: { balance: true } }),
      this.prisma.trainerFinanceAccount.aggregate({
        _sum: { balanceRial: true, reservedRial: true },
      }),
      this.prisma.financePayout.aggregate({
        where: { status: "completed", completedAt: createdAt },
        _sum: { penaltyRial: true },
      }),
    ]);
    const gross = sales._sum.amountRial || 0;
    const refund = refunds._sum.amountRial || 0;
    return {
      total_revenue: gross,
      total_refunds: refund,
      net_revenue: gross - refund,
      transaction_count: sales._count,
      average_transaction: sales._count ? Math.floor(gross / sales._count) : 0,
      wallet_deposits: deposits._sum.amountRial || 0,
      platform_revenue:
        (aiSales._sum.amountRial || 0) +
        (commissions._sum.commissionRial || 0) +
        (payoutPenalties._sum.penaltyRial || 0),
      payout_penalties: payoutPenalties._sum.penaltyRial || 0,
      trainer_revenue: commissions._sum.trainerAmountRial || 0,
      wallet_liability: Math.round((wallets._sum.balance || 0) * 10),
      trainer_balance: trainerAccounts._sum.balanceRial || 0,
      reserved_payouts: trainerAccounts._sum.reservedRial || 0,
      currency: "IRR",
    };
  }
  async overview(actor: string) {
    await this.store.admin(actor);
    const localDate = new Intl.DateTimeFormat("sv-SE", {
      timeZone: "Asia/Tehran",
    }).format(new Date());
    const today = new Date(`${localDate}T00:00:00+03:30`);
    const [
      roles,
      totalConversations,
      totalPublicMessages,
      newUsers,
      workouts,
      meals,
      relations,
      orders,
      wallets,
      discounts,
      report,
    ] = await Promise.all([
      this.prisma.user.groupBy({ by: ["role"], _count: true }),
      this.prisma.chatConversation.count({
        where: { type: { not: "PUBLIC" } },
      }),
      this.prisma.chatMessage.count({
        where: { isDeleted: false, conversation: { type: "PUBLIC" } },
      }),
      this.prisma.user.count({ where: { createdAt: { gte: today } } }),
      this.prisma.workoutProgram.count({ where: { isActive: true } }),
      this.prisma.mealPlan.count({ where: { isActive: true } }),
      this.prisma.trainerClientRelation.count(),
      this.prisma.financeOrder.count(),
      this.prisma.wallet.count(),
      this.prisma.financeDiscount.count(),
      this.report(actor, {}),
    ]);
    return {
      total_users: roles.reduce((n, r) => n + r._count, 0),
      total_athletes: roles.find((r) => r.role === "ATHLETE")?._count || 0,
      total_trainers: roles.find((r) => r.role === "TRAINER")?._count || 0,
      total_admins: roles.find((r) => r.role === "ADMIN")?._count || 0,
      total_conversations: totalConversations,
      total_public_messages: totalPublicMessages,
      new_users_today: newUsers,
      total_workout_programs: workouts,
      total_meal_plans: meals,
      total_trainer_clients: relations,
      total_transactions: orders,
      total_wallets: wallets,
      total_discount_codes: discounts,
      ...report,
    };
  }
  async conversations(actor: string, q: any) {
    await this.store.admin(actor);
    const rows = await this.prisma.chatConversation.findMany({
      where: { type: { not: "PUBLIC" } },
      include: { _count: { select: { messages: true } } },
      ...this.page(q),
      orderBy: { updatedAt: "desc" },
    });
    const ids = [
      ...new Set(
        rows
          .flatMap((r) => [r.participant1Id, r.participant2Id])
          .filter((id): id is string => !!id),
      ),
    ];
    const users = await this.prisma.user.findMany({
      where: { id: { in: ids } },
      include: { profile: true },
    });
    return rows.map((r) => ({
      id: r.id,
      user1_id: r.participant1Id,
      user2_id: r.participant2Id,
      last_message: r.lastMessage,
      message_count: r._count.messages,
      created_at: r.createdAt.toISOString(),
      updated_at: r.updatedAt.toISOString(),
      user1: users.find((u) => u.id === r.participant1Id)
        ? this.userRow(users.find((u) => u.id === r.participant1Id))
        : null,
      user2: users.find((u) => u.id === r.participant2Id)
        ? this.userRow(users.find((u) => u.id === r.participant2Id))
        : null,
    }));
  }
  async conversationMessages(actor: string, id: string, q: any) {
    await this.store.admin(actor);
    const conversation = await this.prisma.chatConversation.findFirst({
      where: { id, type: { not: "PUBLIC" } },
    });
    if (!conversation) throw new NotFoundException();
    await this.prisma.financeAudit.create({
      data: {
        actorId: actor,
        userId: actor,
        action: "admin_conversation_read",
        entityId: id,
        data: {},
      },
    });
    const rows = await this.prisma.chatMessage.findMany({
      where: { conversationId: id },
      include: { sender: { include: { profile: true } } },
      ...this.page(q),
      orderBy: { createdAt: "desc" },
    });
    return rows.reverse().map((r) => ({
      id: r.id,
      conversation_id: id,
      sender_id: r.senderId,
      text: r.isDeleted ? null : r.text,
      message: r.isDeleted ? null : r.text,
      content: r.isDeleted ? null : r.text,
      media_url: r.isDeleted ? null : r.mediaUrl,
      is_deleted: r.isDeleted,
      message_type: r.messageType,
      created_at: r.createdAt.toISOString(),
      sender_name:
        r.sender.profile?.displayName || r.sender.username || "کاربر",
    }));
  }
  async archiveConversation(actor: string, id: string) {
    const row = await this.prisma.$transaction(async (tx) => {
      await this.store.admin(actor, tx);
      await tx.$queryRaw`SELECT id FROM chat_conversations WHERE id = ${id} FOR UPDATE`;
      const conversation = await tx.chatConversation.findFirst({
        where: { id, type: { not: "PUBLIC" } },
      });
      if (!conversation) throw new NotFoundException();
      await tx.chatMessage.updateMany({
        where: { conversationId: id },
        data: { isDeleted: true },
      });
      await tx.chatConversation.update({
        where: { id },
        data: { lastMessage: null },
      });
      for (const userId of [
        conversation.participant1Id,
        conversation.participant2Id,
      ].filter((u): u is string => !!u)) {
        await tx.chatParticipantState.upsert({
          where: { conversationId_userId: { conversationId: id, userId } },
          create: {
            conversationId: id,
            userId,
            isHidden: true,
            clearedAt: new Date(),
          },
          update: { isHidden: true, clearedAt: new Date() },
        });
      }
      await this.store.audit(
        tx,
        actor,
        actor,
        "admin_conversation_archived",
        id,
      );
      return conversation;
    });
    for (const peer of [row.participant1Id, row.participant2Id])
      if (peer) this.events.user(peer, "conversation_deleted", { id });
    return { success: true };
  }
  async warnConversation(actor: string, id: string, body: any) {
    const message = text(body.message, "هشدار", 2000);
    const key = text(body.requestKey, "شناسه درخواست", 120, 8);
    const result = await this.prisma.$transaction(async (tx) => {
      await this.store.admin(actor, tx);
      await tx.$queryRaw`SELECT id FROM chat_conversations WHERE id = ${id} FOR UPDATE`;
      const conversation = await tx.chatConversation.findFirst({
        where: { id, type: { not: "PUBLIC" } },
      });
      if (!conversation) throw new NotFoundException();
      const dedupeKey = `admin-warning:${actor}:${key}`;
      const prior = await tx.financeAudit.findUnique({ where: { dedupeKey } });
      if (prior) {
        if (prior.entityId !== id || object(prior.data).message !== message)
          throw new BadRequestException("شناسه تکراری با داده متفاوت");
        return { sent: false, row: null, peers: [] as string[] };
      }
      const row = await tx.chatMessage.create({
        data: {
          conversationId: id,
          senderId: actor,
          text: message,
          messageType: "admin_warning",
        },
      });
      await tx.chatConversation.update({
        where: { id },
        data: { lastMessage: message, lastMessageAt: row.createdAt },
      });
      const peers = [
        conversation.participant1Id,
        conversation.participant2Id,
      ].filter((u): u is string => !!u);
      for (const userId of peers)
        await this.store.notify(tx, userId, "هشدار مدیریت", message, {
          conversation_id: id,
        });
      await this.store.audit(
        tx,
        actor,
        actor,
        "admin_conversation_warning",
        id,
        { message, message_id: row.id },
        dedupeKey,
      );
      return { sent: true, row, peers };
    });
    if (result.sent && result.row) {
      this.events.room(id, "new_message", {
        id: result.row.id,
        conversation_id: id,
        sender_id: actor,
        text: message,
        message,
        message_type: "admin_warning",
        created_at: result.row.createdAt.toISOString(),
      });
      this.store.changed(...result.peers);
    }
    return { success: true };
  }
  async publicMedia(actor: string, q: any) {
    await this.store.admin(actor);
    const rows = await this.prisma.storedFile.findMany({
      where: { isPublic: true, mimeType: { startsWith: "image/" } },
      include: { user: { include: { profile: true } } },
      ...this.page(q),
      orderBy: { createdAt: "desc" },
    });
    return rows.map((r) => ({
      id: r.id,
      user_id: r.userId,
      bucket: r.bucket,
      path: r.logicalPath,
      type: r.bucket,
      created_at: r.createdAt.toISOString(),
      user: {
        id: r.userId,
        username: r.user.username,
        first_name: r.user.profile?.firstName,
        last_name: r.user.profile?.lastName,
      },
    }));
  }

  async broadcasts(actor: string, q: any) {
    await this.store.admin(actor);
    const rows = await this.prisma.clientDocument.findMany({
      where: {
        kind: "notification_broadcast_requests",
        ...(q.id ? { id: q.id } : {}),
      },
      ...this.page(q),
      orderBy: { createdAt: "desc" },
    });
    return rows.map((r) => {
      const data = object(r.data);
      const { recipientIds, hash, cursor, ...visible } = data;
      return {
        ...visible,
        id: r.id,
        created_by: r.userId,
        created_at: r.createdAt.toISOString(),
        status: data.status === "completed" ? "sent" : "queued",
        delivery: "in_app",
      };
    });
  }
  async broadcast(actor: string, body: any) {
    await this.store.admin(actor);
    const key = text(body.requestKey, "شناسه درخواست", 120, 8);
    const title = text(body.title, "عنوان", 200);
    const message = text(body.body, "متن", 2000);
    const target = body.target_type || "all";
    const topicRoles = {
      athletes: "ATHLETE",
      trainers: "TRAINER",
      admins: "ADMIN",
      all: null,
    };
    let role = body.target_role ? String(body.target_role).toUpperCase() : null;
    if (target === "topic") {
      if (!Object.keys(topicRoles).includes(body.topic))
        throw new BadRequestException(
          "این موضوع به مخاطبان داخلی مشخصی متصل نیست",
        );
      role = topicRoles[body.topic];
    } else if (!["all", "role", "inactive_7d"].includes(target))
      throw new BadRequestException("مخاطب نامعتبر");
    if (target === "role" && !role)
      throw new BadRequestException("نقش مخاطب مشخص نشده است");
    if (role && !Object.values(Role).includes(role as Role))
      throw new BadRequestException("نقش نامعتبر");
    const payload = object(body.data);
    if (JSON.stringify(payload).length > 16000)
      throw new BadRequestException("داده اعلان بیش از حد بزرگ است");
    const hash = createHash("sha256")
      .update(JSON.stringify({ title, message, target, role, payload }))
      .digest("hex");
    const request = await this.prisma.$transaction(async (tx) => {
      // Serialize creation by administrator, then each existing job by its row.
      await tx.$queryRaw`SELECT id FROM users WHERE id = ${actor} FOR UPDATE`;
      await this.store.admin(actor, tx);
      const old = await tx.clientDocument.findUnique({
        where: {
          userId_kind_key: {
            userId: actor,
            kind: "notification_broadcast_requests",
            key,
          },
        },
      });
      if (old) {
        if (object(old.data).hash !== hash)
          throw new BadRequestException(
            "شناسه درخواست برای اعلان دیگری استفاده شده است",
          );
        return old;
      }
      const inactive = new Date(Date.now() - 7 * 86400000);
      const recipients = await tx.user.findMany({
        where: {
          isActive: true,
          isBanned: false,
          isSystem: false,
          ...(role ? { role: role as Role } : {}),
          ...(target === "inactive_7d"
            ? {
                OR: [
                  { profile: { is: { lastActivityDate: { lt: inactive } } } },
                  {
                    createdAt: { lt: inactive },
                    profile: { is: { lastActivityDate: null } },
                  },
                ],
              }
            : {}),
        },
        select: { id: true },
        take: 10001,
        orderBy: { id: "asc" },
      });
      if (recipients.length > 10000)
        throw new BadRequestException(
          "برای این تعداد مخاطب، گروه ارسال را کوچک‌تر کنید",
        );
      return tx.clientDocument.create({
        data: {
          userId: actor,
          kind: "notification_broadcast_requests",
          key,
          data: {
            hash,
            title,
            body: message,
            target_type: target,
            topic: body.topic || null,
            target_role: role,
            data: payload,
            recipientIds: recipients.map((r) => r.id),
            cursor: 0,
            delivered_count: 0,
            skipped_count: 0,
            status: "queued",
            delivery: "in_app",
            push_sent: false,
          },
        },
      });
    });
    return this.processBroadcast(actor, request.id);
  }
  async processBroadcast(actor: string, id: string) {
    await this.store.admin(actor);
    while (true) {
      const batch = await this.prisma.$transaction(async (tx) => {
        await this.store.admin(actor, tx);
        await tx.$queryRaw`SELECT id FROM client_documents WHERE id = ${id} FOR UPDATE`;
        const request = await tx.clientDocument.findFirst({
          where: { id, kind: "notification_broadcast_requests" },
        });
        if (!request) throw new NotFoundException();
        const data = object(request.data);
        if (data.status === "completed")
          return { done: true, data, recipients: [] as string[] };
        const all = data.recipientIds as string[];
        const candidates = all.slice(data.cursor, data.cursor + 200);
        const recipients = await tx.user.findMany({
          where: { id: { in: candidates }, isActive: true, isBanned: false },
          select: { id: true },
        });
        await tx.notification.createMany({
          data: recipients.map((r) => ({
            userId: r.id,
            title: data.title,
            body: data.body,
            type: "SYSTEM",
            data: { ...object(data.data), broadcast_id: id },
          })),
        });
        const cursor = data.cursor + candidates.length;
        const next = {
          ...data,
          cursor,
          delivered_count: data.delivered_count + recipients.length,
          skipped_count:
            data.skipped_count + candidates.length - recipients.length,
          status: cursor >= all.length ? "completed" : "queued",
          ...(cursor >= all.length
            ? { processed_at: new Date().toISOString() }
            : {}),
        };
        await tx.clientDocument.update({ where: { id }, data: { data: next } });
        return {
          done: next.status === "completed",
          data: next,
          recipients: recipients.map((r) => r.id),
        };
      });
      this.store.changed(...batch.recipients);
      if (batch.done)
        return {
          success: true,
          request_id: id,
          status: "completed",
          delivery: "in_app",
          push_sent: false,
          delivered_count: batch.data.delivered_count,
          message: `اعلان داخل اپ برای ${batch.data.delivered_count} کاربر ثبت شد`,
        };
    }
  }
}
