import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service';
import { identityRow, identitySelect } from '../../common/social-access';
import { RealtimeService } from '../../common/realtime.module';
import { customCatalogId } from '../client/catalog-write';
import {
  ModerateUserDto,
  RecordClientAuditDto,
  ReviewCustomExerciseDto,
  ToggleChannelDto,
  TriageCrashDto,
} from './dto/admin-console.dto';

const DAY_MS = 24 * 60 * 60 * 1000;

@Injectable()
export class AdminConsoleService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly events: RealtimeService,
  ) {}

  private toObj(value: unknown): Record<string, any> {
    return value && typeof value === 'object' && !Array.isArray(value)
      ? (value as Record<string, any>)
      : {};
  }

  async recordAudit(params: {
    actorId: string;
    module: string;
    action: string;
    severity?: string;
    targetType?: string | null;
    targetId?: string | null;
    summary: string;
    reason?: string | null;
    beforeState?: unknown;
    afterState?: unknown;
  }) {
    try {
      return await this.prisma.adminAuditLog.create({
        data: {
          actorId: params.actorId,
          module: params.module,
          action: params.action,
          severity: params.severity || 'info',
          targetType: params.targetType ?? null,
          targetId: params.targetId ?? null,
          summary: params.summary.slice(0, 500),
          reason: params.reason ? params.reason.slice(0, 1000) : null,
          beforeState: params.beforeState as any,
          afterState: params.afterState as any,
        },
      });
    } catch {
      return null;
    }
  }

  /**
   * Unified Executive Command Center Snapshot for Admin Console.
   */
  async getCommandSummary(actorId: string) {
    const now = new Date();
    const dayAgo = new Date(now.getTime() - DAY_MS);
    const sevenDaysAgo = new Date(now.getTime() - 7 * DAY_MS);
    const monthStart = new Date(now.getFullYear(), now.getMonth(), 1);
    const dbStart = Date.now();

    const [
      ,
      totalUsers,
      trainersCount,
      athletesCount,
      bannedUsersCount,
      newUsers7d,
      pendingPayouts,
      pendingPayoutsAgg,
      allCertificates,
      certMetaDocs,
      customExerciseDocs,
      frozenEscrows,
      frozenEscrowsAgg,
      crashDocs,
      activeSubscriptions,
      monthRevenueAgg,
      totalRevenueAgg,
      recentAdminAudits,
      recentFinanceAudits,
    ] = await Promise.all([
      this.prisma.$queryRaw`SELECT 1`,
      this.prisma.user.count({ where: { isSystem: false } }),
      this.prisma.user.count({ where: { isSystem: false, role: 'TRAINER' } }),
      this.prisma.user.count({ where: { isSystem: false, role: 'ATHLETE' } }),
      this.prisma.user.count({ where: { isSystem: false, isBanned: true } }),
      this.prisma.user.count({
        where: { isSystem: false, createdAt: { gte: sevenDaysAgo } },
      }),
      this.prisma.financePayout.findMany({
        where: { status: 'pending' },
        include: { trainer: { select: identitySelect } },
        orderBy: { createdAt: 'asc' },
        take: 50,
      }),
      this.prisma.financePayout.aggregate({
        where: { status: 'pending' },
        _count: { _all: true },
        _sum: { amountRial: true },
      }),
      this.prisma.trainerCertificate.findMany({
        where: { isApproved: false },
        include: {
          trainerDetail: {
            select: { userId: true, user: { select: identitySelect } },
          },
        },
        orderBy: { createdAt: 'asc' },
        take: 100,
      }),
      this.prisma.clientDocument.findMany({
        where: { kind: 'certificate_metadata' },
        select: { key: true, data: true },
        take: 500,
      }),
      this.prisma.clientDocument.findMany({
        where: { kind: 'custom_exercises' },
        include: { user: { select: identitySelect } },
        orderBy: { updatedAt: 'desc' },
        take: 500,
      }),
      this.prisma.trainerPurchase.findMany({
        where: { escrowStatus: 'frozen' },
        include: {
          trainer: { select: identitySelect },
          user: { select: identitySelect },
        },
        orderBy: { updatedAt: 'desc' },
        take: 50,
      }),
      this.prisma.trainerPurchase.aggregate({
        where: { escrowStatus: 'frozen' },
        _count: { _all: true },
        _sum: { trainerAmountRial: true },
      }),
      this.prisma.clientDocument.findMany({
        where: { kind: 'client_crash_reports' },
        orderBy: { createdAt: 'desc' },
        take: 250,
      }),
      this.prisma.financeSubscription.count({
        where: { status: 'active', expiryDate: { gt: now } },
      }),
      this.prisma.financeOrder.aggregate({
        where: { status: 'completed', createdAt: { gte: monthStart } },
        _sum: { amountRial: true },
      }),
      this.prisma.financeOrder.aggregate({
        where: { status: 'completed' },
        _sum: { amountRial: true },
      }),
      this.prisma.adminAuditLog.findMany({
        include: { actor: { select: identitySelect } },
        orderBy: { createdAt: 'desc' },
        take: 8,
      }),
      this.prisma.financeAudit.findMany({
        orderBy: { createdAt: 'desc' },
        take: 8,
      }),
    ]);

    const dbLatencyMs = Date.now() - dbStart;

    const certStatusByKey = new Map<string, string>();
    for (const m of certMetaDocs) {
      const status = String(this.toObj(m.data).review_status || 'pending');
      certStatusByKey.set(m.key, status);
    }
    const pendingCerts = allCertificates.filter(
      (c) => (certStatusByKey.get(c.id) || 'pending') === 'pending',
    );

    const pendingCustomExercises = customExerciseDocs.filter((doc) => {
      const d = this.toObj(doc.data);
      const reviewStatus = String(d.review_status || '');
      return d.approved !== true && reviewStatus !== 'rejected' && d.is_deleted !== true;
    });

    const openCrashes24h = crashDocs.filter((c) => {
      const d = this.toObj(c.data);
      const status = String(d.triage_status || 'open');
      return status === 'open' && c.createdAt >= dayAgo;
    });

    const openCrashesTotal = crashDocs.filter(
      (c) => String(this.toObj(c.data).triage_status || 'open') === 'open',
    ).length;

    const pendingPayoutsCount = pendingPayoutsAgg._count._all;
    const pendingPayoutsRial = pendingPayoutsAgg._sum.amountRial || 0;
    const frozenEscrowsCount = frozenEscrowsAgg._count._all;
    const frozenEscrowsRial = frozenEscrowsAgg._sum.trainerAmountRial || 0;

    const urgentQueue: any[] = [
      ...pendingPayouts.slice(0, 4).map((p) => ({
        id: p.id,
        type: 'pending_payout',
        severity: 'critical',
        title: `درخواست تسویه ${identityRow(p.trainer).full_name || identityRow(p.trainer).username || 'مربی'}`,
        subtitle: `مبلغ ${Math.round(p.amountRial / 10).toLocaleString('en-US')} تومان`,
        amount_rial: p.amountRial,
        created_at: p.createdAt,
        target_section: 'finops',
      })),
      ...pendingCerts.slice(0, 4).map((c) => ({
        id: c.id,
        type: 'pending_certificate',
        severity: 'warning',
        title: `مدرک مربیگری: ${c.title}`,
        subtitle:
          identityRow(c.trainerDetail.user).full_name ||
          identityRow(c.trainerDetail.user).username ||
          'مربی',
        created_at: c.createdAt,
        target_section: 'approvals',
      })),
      ...pendingCustomExercises.slice(0, 4).map((doc) => {
        const d = this.toObj(doc.data);
        return {
          id: doc.id,
          type: 'pending_custom_exercise',
          severity: 'info',
          title: `حرکت اختصاصی: ${d.name || 'بدون عنوان'}`,
          subtitle: `ارسال توسط ${identityRow(doc.user).full_name || identityRow(doc.user).username || 'مربی'}`,
          created_at: doc.updatedAt,
          target_section: 'approvals',
        };
      }),
      ...frozenEscrows.slice(0, 3).map((e) => ({
        id: e.id,
        type: 'frozen_escrow',
        severity: 'critical',
        title: `امانی مسدود: ${identityRow(e.trainer).full_name || 'مربی'}`,
        subtitle: e.frozenReason || 'نیازمند بررسی ادمین',
        amount_rial: e.trainerAmountRial,
        created_at: e.updatedAt,
        target_section: 'finops',
      })),
    ].slice(0, 12);

    const recentAudits = this.mergeAuditEntries(recentAdminAudits, recentFinanceAudits).slice(0, 8);
    const mem = process.memoryUsage();

    return {
      actor_id: actorId,
      kpis: {
        total_users: totalUsers,
        trainers_count: trainersCount,
        athletes_count: athletesCount,
        banned_users_count: bannedUsersCount,
        new_users_7d: newUsers7d,
        pending_payouts_count: pendingPayoutsCount,
        pending_payouts_rial: pendingPayoutsRial,
        pending_certificates_count: pendingCerts.length,
        pending_custom_exercises_count: pendingCustomExercises.length,
        frozen_escrows_count: frozenEscrowsCount,
        frozen_escrows_rial: frozenEscrowsRial,
        crashes_24h_count: openCrashes24h.length,
        open_crashes_total: openCrashesTotal,
        active_subscriptions_count: activeSubscriptions,
        monthly_revenue_rial: monthRevenueAgg._sum.amountRial || 0,
        total_revenue_rial: totalRevenueAgg._sum.amountRial || 0,
      },
      badges: {
        approvals: pendingCerts.length + pendingCustomExercises.length,
        finops: pendingPayoutsCount + frozenEscrowsCount,
        system: openCrashes24h.length,
      },
      urgent_queue: urgentQueue,
      recent_audits: recentAudits,
      system_health: {
        database_ok: true,
        database_latency_ms: dbLatencyMs,
        uptime_seconds: Math.floor(process.uptime()),
        heap_used_mb: Math.round(mem.heapUsed / (1024 * 1024)),
        rss_mb: Math.round(mem.rss / (1024 * 1024)),
        node_version: process.version,
        timestamp: now.toISOString(),
      },
    };
  }

  /**
   * User 360 Admin Inspector.
   */
  async getUser360(userId: string) {
    const user = await this.prisma.user.findUnique({
      where: { id: userId },
      include: {
        profile: true,
        wallet: {
          include: {
            transactions: {
              orderBy: { createdAt: 'desc' },
              take: 12,
            },
          },
        },
        trainerDetail: {
          include: {
            certificates: { orderBy: { createdAt: 'desc' }, take: 15 },
          },
        },
        trainerAccount: true,
      },
    });
    if (!user) throw new NotFoundException('کاربر یافت نشد');

    const [orders, subscriptions, trainerPurchases, relations, audits] = await Promise.all([
      this.prisma.financeOrder.findMany({
        where: { userId },
        orderBy: { createdAt: 'desc' },
        take: 15,
      }),
      this.prisma.financeSubscription.findMany({
        where: { userId },
        orderBy: { createdAt: 'desc' },
        take: 10,
      }),
      this.prisma.trainerPurchase.findMany({
        where: { OR: [{ userId }, { trainerId: userId }] },
        include: {
          trainer: { select: identitySelect },
          user: { select: identitySelect },
        },
        orderBy: { createdAt: 'desc' },
        take: 15,
      }),
      this.prisma.trainerClientRelation.findMany({
        where: { OR: [{ trainerId: userId }, { athleteId: userId }] },
        include: {
          trainer: { select: identitySelect },
          athlete: { select: identitySelect },
        },
        orderBy: { updatedAt: 'desc' },
        take: 20,
      }),
      this.prisma.adminAuditLog.findMany({
        where: { targetId: userId },
        include: { actor: { select: identitySelect } },
        orderBy: { createdAt: 'desc' },
        take: 15,
      }),
    ]);

    return {
      user: {
        id: user.id,
        phone: user.phone,
        username: user.username,
        role: user.role.toLowerCase(),
        is_active: user.isActive,
        is_banned: user.isBanned,
        is_system: user.isSystem,
        created_at: user.createdAt,
        display_name:
          user.profile?.displayName ||
          [user.profile?.firstName, user.profile?.lastName].filter(Boolean).join(' ') ||
          user.username ||
          'کاربر',
        avatar_url: user.profile?.avatarUrl || null,
        bio: user.profile?.bio || null,
        height: user.profile?.height ?? null,
        weight: user.profile?.weight ?? null,
        league: user.profile?.league ?? 'برنزی',
        streak_days: user.profile?.streakDays ?? 0,
        points: user.profile?.points ?? 0,
      },
      wallet: user.wallet
        ? {
            id: user.wallet.id,
            balance_rial: Math.round(user.wallet.balance * 10),
            is_frozen: user.wallet.isFrozen,
            transactions: user.wallet.transactions.map((t) => ({
              id: t.id,
              type: t.type,
              amount_rial: Math.round(t.amount * 10),
              status: t.status,
              description: t.description,
              created_at: t.createdAt,
            })),
          }
        : null,
      trainer_finance: user.trainerAccount
        ? {
            balance_rial: Number(user.trainerAccount.balanceRial),
            reserved_rial: Number(user.trainerAccount.reservedRial),
            is_frozen: user.trainerAccount.isFrozen,
            freeze_reason: user.trainerAccount.freezeReason,
          }
        : null,
      trainer_detail: user.trainerDetail
        ? {
            is_verified: user.trainerDetail.isVerified,
            score: user.trainerDetail.score,
            reviews_count: user.trainerDetail.reviewsCount,
            active_clients_count: user.trainerDetail.activeClientsCount,
            experience_years: user.trainerDetail.experienceYears,
            certificates_count: user.trainerDetail.certificates.length,
          }
        : null,
      subscriptions: subscriptions.map((s) => ({
        id: s.id,
        plan_code: s.planId,
        status: s.status,
        started_at: s.startDate,
        expires_at: s.expiryDate,
      })),
      orders: orders.map((o) => ({
        id: o.id,
        kind: o.kind,
        status: o.status,
        amount_rial: o.amountRial,
        created_at: o.createdAt,
      })),
      trainer_purchases: trainerPurchases.map((p) => ({
        id: p.id,
        service_type: p.serviceType,
        status: p.status,
        program_status: p.programStatus,
        escrow_status: p.escrowStatus,
        amount_rial: p.amountRial,
        trainer_name: identityRow(p.trainer).full_name || identityRow(p.trainer).username,
        athlete_name: identityRow(p.user).full_name || identityRow(p.user).username,
        expiry_date: p.expiryDate,
      })),
      relations_count: relations.length,
      audits: audits.map((a) => this.serializeAdminAudit(a)),
    };
  }

  /**
   * Moderated user role/ban/active update with mandatory reason + immutable audit log.
   */
  async moderateUser(actorId: string, targetUserId: string, dto: ModerateUserDto) {
    if (actorId === targetUserId) {
      throw new ForbiddenException('امکان تغییر وضعیت حساب خودتان وجود ندارد');
    }

    const { target, beforeState, updated, nextRole } = await this.prisma.$transaction(async (tx) => {
      await tx.$queryRaw`SELECT id FROM users WHERE id = ${targetUserId} FOR UPDATE`;
      const found = await tx.user.findUnique({
        where: { id: targetUserId },
        include: { profile: true },
      });
      if (!found || found.isSystem) {
        throw new NotFoundException('کاربر یافت نشد یا سیستمی است');
      }

      const nextRole = dto.role ?? found.role;
      const nextBanned = dto.isBanned ?? found.isBanned;
      const nextActive =
        dto.isActive ?? (dto.isBanned === true ? false : dto.isBanned === false ? true : found.isActive);

      if (found.role === 'ADMIN' && (nextRole !== 'ADMIN' || nextBanned || !nextActive)) {
        const otherActiveAdmins = await tx.user.count({
          where: {
            role: 'ADMIN',
            isActive: true,
            isBanned: false,
            isSystem: false,
            NOT: { id: targetUserId },
          },
        });
        if (otherActiveAdmins < 1) {
          throw new ForbiddenException('امکان تنزل یا مسدودسازی آخرین ادمین فعال سامانه وجود ندارد');
        }
      }

      if (found.role === 'TRAINER' && nextRole !== 'TRAINER') {
        const activePurchases = await tx.trainerPurchase.count({
          where: { trainerId: targetUserId, status: { in: ['paid', 'active'] } },
        });
        if (activePurchases > 0) {
          throw new BadRequestException('ابتدا خریدهای فعال این مربی را تعیین تکلیف کنید');
        }
      }

      const saved = await tx.user.update({
        where: { id: targetUserId },
        data: {
          role: nextRole,
          isBanned: nextBanned,
          isActive: nextActive,
        },
      });
      if (nextRole === 'TRAINER') {
        await tx.trainerDetail.upsert({
          where: { userId: targetUserId },
          create: { userId: targetUserId },
          update: {},
        });
      }
      if (nextBanned || !nextActive) {
        await tx.clientDocument.deleteMany({
          where: { userId: targetUserId, kind: 'auth_refresh_session' },
        });
      }
      return {
        target: found,
        beforeState: {
          role: found.role,
          isBanned: found.isBanned,
          isActive: found.isActive,
        },
        updated: saved,
        nextRole,
      };
    });
    const afterState = {
      role: updated.role,
      isBanned: updated.isBanned,
      isActive: updated.isActive,
    };

    const action =
      dto.isBanned === true
        ? 'USER_BANNED'
        : dto.isBanned === false
          ? 'USER_UNBANNED'
          : dto.role && dto.role !== target.role
            ? 'USER_ROLE_CHANGED'
            : 'USER_UPDATED';

    const severity =
      dto.isBanned === true || nextRole === 'ADMIN' ? 'critical' : 'warning';

    const displayName =
      target.profile?.displayName || target.username || target.phone;

    await this.recordAudit({
      actorId,
      module: 'users',
      action,
      severity,
      targetType: 'user',
      targetId: targetUserId,
      summary:
        action === 'USER_BANNED'
          ? `مسدودسازی کاربر ${displayName}`
          : action === 'USER_UNBANNED'
            ? `رفع مسدودیت کاربر ${displayName}`
            : action === 'USER_ROLE_CHANGED'
              ? `تغییر نقش ${displayName} از ${target.role} به ${nextRole}`
              : `ویرایش وضعیت حساب ${displayName}`,
      reason: dto.reason,
      beforeState,
      afterState,
    });

    this.events.user(targetUserId, 'account_changed', { refresh: true });
    return { id: updated.id, ...afterState };
  }

  /**
   * Custom Exercises Moderation Queue (previously zero admin coverage).
   */
  async listCustomExercises(status = 'pending') {
    const docs = await this.prisma.clientDocument.findMany({
      where: { kind: 'custom_exercises' },
      include: { user: { select: identitySelect } },
      orderBy: { updatedAt: 'desc' },
      take: 300,
    });

    const mapped = docs
      .map((doc) => {
        const d = this.toObj(doc.data);
        if (d.is_deleted === true) return null;
        const reviewStatus =
          d.approved === true
            ? 'approved'
            : String(d.review_status || 'pending');
        return {
          id: doc.id,
          key: doc.key,
          trainer: identityRow(doc.user),
          name: String(d.name || 'حرکت بدون نام'),
          main_muscle: String(d.main_muscle || ''),
          difficulty: String(d.difficulty || 'متوسط'),
          equipment: String(d.equipment || ''),
          description: String(d.short_description || d.detailed_description || ''),
          image_url: d.image_url || null,
          video_url: d.video_url || null,
          is_public: d.is_public === true,
          approved: d.approved === true,
          review_status: reviewStatus,
          rejection_reason: d.rejection_reason || null,
          created_at: doc.createdAt,
          updated_at: doc.updatedAt,
        };
      })
      .filter((x): x is NonNullable<typeof x> => x !== null);

    const counts = {
      all: mapped.length,
      pending: mapped.filter((m) => m.review_status === 'pending').length,
      approved: mapped.filter((m) => m.review_status === 'approved').length,
      rejected: mapped.filter((m) => m.review_status === 'rejected').length,
    };

    const items =
      status === 'all'
        ? mapped
        : mapped.filter((m) => m.review_status === status);

    return { counts, items };
  }

  async reviewCustomExercise(
    actorId: string,
    docId: string,
    dto: ReviewCustomExerciseDto,
  ) {
    const doc = await this.prisma.clientDocument.findFirst({
      where: { id: docId, kind: 'custom_exercises' },
      include: { user: { select: identitySelect } },
    });
    if (!doc) throw new NotFoundException('حرکت اختصاصی یافت نشد');

    const prev = this.toObj(doc.data);
    const approved = dto.decision === 'approved';
    if (!approved && (!dto.reason || dto.reason.trim().length < 3)) {
      throw new BadRequestException('ذکر دلیل رد حرکت الزامی است');
    }

    const nextData: Record<string, any> = {
      ...prev,
      approved,
      review_status: dto.decision,
      rejection_reason: approved ? null : dto.reason?.trim(),
      reviewed_by: actorId,
      reviewed_at: new Date().toISOString(),
    };

    await this.prisma.$transaction(async (tx) => {
      await tx.clientDocument.update({
        where: { id: doc.id },
        data: { data: nextData },
      });

      const catalogId = customCatalogId(doc.id);
      if (approved && nextData.is_public === true) {
        await tx.exercise.upsert({
          where: { id: catalogId },
          create: {
            id: catalogId,
            name: String(nextData.name || 'حرکت اختصاصی'),
            mainMuscle: String(nextData.main_muscle || 'عمومی'),
            secondaryMuscles: nextData.secondary_muscles
              ? String(nextData.secondary_muscles)
              : null,
            difficulty: String(nextData.difficulty || 'متوسط'),
            equipment: nextData.equipment ? String(nextData.equipment) : null,
            exerciseType: nextData.exercise_type
              ? String(nextData.exercise_type)
              : 'قدرتی',
            shortDescription: nextData.short_description
              ? String(nextData.short_description)
              : null,
            detailedDescription: nextData.detailed_description
              ? String(nextData.detailed_description)
              : null,
            imageUrl: nextData.image_url ? String(nextData.image_url) : null,
            videoUrl: nextData.video_url ? String(nextData.video_url) : null,
            isCustom: true,
            createdById: doc.userId,
            catalogData: {
              ...nextData,
              source_custom_id: doc.id,
              is_deleted: false,
            },
          },
          update: {
            name: String(nextData.name || 'حرکت اختصاصی'),
            mainMuscle: String(nextData.main_muscle || 'عمومی'),
            imageUrl: nextData.image_url ? String(nextData.image_url) : null,
            videoUrl: nextData.video_url ? String(nextData.video_url) : null,
            catalogData: {
              ...nextData,
              source_custom_id: doc.id,
              is_deleted: false,
            },
          },
        });
      } else {
        await tx.exercise.updateMany({
          where: { id: catalogId, isCustom: true },
          data: {
            catalogData: {
              ...nextData,
              source_custom_id: doc.id,
              is_deleted: true,
            },
          },
        });
      }
    });

    await this.recordAudit({
      actorId,
      module: 'moderation',
      action: approved ? 'CUSTOM_EXERCISE_APPROVED' : 'CUSTOM_EXERCISE_REJECTED',
      severity: approved ? 'info' : 'warning',
      targetType: 'custom_exercise',
      targetId: doc.id,
      summary: approved
        ? `تأیید حرکت اختصاصی «${prev.name || doc.id}»`
        : `رد حرکت اختصاصی «${prev.name || doc.id}»`,
      reason: dto.reason,
      beforeState: { approved: prev.approved, review_status: prev.review_status },
      afterState: { approved, review_status: dto.decision },
    });

    return { id: doc.id, approved, review_status: dto.decision };
  }

  /**
   * Trainer Channels & Recent Posts Moderation.
   */
  async listChannelsAndPosts() {
    const [channels, posts] = await Promise.all([
      this.prisma.clientDocument.findMany({
        where: { kind: 'trainer_channels' },
        include: { user: { select: identitySelect } },
        orderBy: { updatedAt: 'desc' },
        take: 150,
      }),
      this.prisma.clientDocument.findMany({
        where: { kind: 'trainer_channel_posts' },
        include: { user: { select: identitySelect } },
        orderBy: { createdAt: 'desc' },
        take: 100,
      }),
    ]);

    return {
      channels: channels.map((c) => {
        const d = this.toObj(c.data);
        return {
          id: c.id,
          trainer: identityRow(c.user),
          is_enabled: d.is_enabled !== false,
          post_count: Number(d.post_count || 0),
          last_post_at: d.last_post_at || null,
          updated_at: c.updatedAt,
        };
      }),
      recent_posts: posts
        .filter((p) => this.toObj(p.data).is_deleted !== true)
        .map((p) => {
          const d = this.toObj(p.data);
          return {
            id: p.id,
            trainer: identityRow(p.user),
            content_type: String(d.content_type || 'text'),
            text_content: String(d.text_content || d.caption || ''),
            media_url: d.media_url || null,
            created_at: p.createdAt,
          };
        }),
    };
  }

  async toggleChannel(actorId: string, docId: string, dto: ToggleChannelDto) {
    const doc = await this.prisma.clientDocument.findFirst({
      where: { id: docId, kind: 'trainer_channels' },
      include: { user: { select: identitySelect } },
    });
    if (!doc) throw new NotFoundException('کانال مربی یافت نشد');
    const prev = this.toObj(doc.data);
    const next = { ...prev, is_enabled: dto.enabled };
    await this.prisma.clientDocument.update({
      where: { id: doc.id },
      data: { data: next },
    });

    await this.recordAudit({
      actorId,
      module: 'moderation',
      action: dto.enabled ? 'CHANNEL_ENABLED' : 'CHANNEL_DISABLED',
      severity: dto.enabled ? 'info' : 'warning',
      targetType: 'channel',
      targetId: doc.id,
      summary: dto.enabled
        ? `فعال‌سازی کانال ${identityRow(doc.user).full_name || 'مربی'}`
        : `غیرفعال‌سازی کانال ${identityRow(doc.user).full_name || 'مربی'}`,
      reason: dto.reason,
      beforeState: { is_enabled: prev.is_enabled },
      afterState: { is_enabled: dto.enabled },
    });

    return { id: doc.id, is_enabled: dto.enabled };
  }

  async deleteChannelPost(actorId: string, docId: string, reason?: string) {
    const doc = await this.prisma.clientDocument.findFirst({
      where: { id: docId, kind: 'trainer_channel_posts' },
      include: { user: { select: identitySelect } },
    });
    if (!doc) throw new NotFoundException('پست کانال یافت نشد');
    const prev = this.toObj(doc.data);
    await this.prisma.clientDocument.delete({ where: { id: doc.id } });

    await this.recordAudit({
      actorId,
      module: 'moderation',
      action: 'CHANNEL_POST_DELETED',
      severity: 'warning',
      targetType: 'channel_post',
      targetId: doc.id,
      summary: `حذف پست کانال از ${identityRow(doc.user).full_name || 'مربی'}`,
      reason,
      beforeState: {
        content_type: prev.content_type,
        text: String(prev.text_content || '').slice(0, 200),
      },
    });
    return { id: doc.id, deleted: true };
  }

  /**
   * Trainer Reviews Moderation (recomputes TrainerDetail.score atomically).
   */
  async listReviews(search?: string) {
    const rows = await this.prisma.trainerReview.findMany({
      include: {
        athlete: { select: identitySelect },
        trainerDetail: {
          select: { userId: true, user: { select: identitySelect } },
        },
      },
      orderBy: { createdAt: 'desc' },
      take: 200,
    });

    const q = (search || '').trim().toLowerCase();
    return rows
      .map((r) => ({
        id: r.id,
        rating: r.rating,
        comment: r.comment || '',
        created_at: r.createdAt,
        athlete: identityRow(r.athlete),
        trainer: identityRow(r.trainerDetail.user),
      }))
      .filter((item) => {
        if (!q) return true;
        return [
          item.comment,
          item.athlete.full_name,
          item.athlete.username,
          item.trainer.full_name,
          item.trainer.username,
        ]
          .filter(Boolean)
          .join(' ')
          .toLowerCase()
          .includes(q);
      });
  }

  async deleteReview(actorId: string, reviewId: string, reason?: string) {
    const row = await this.prisma.trainerReview.findUnique({
      where: { id: reviewId },
      include: { trainerDetail: true, athlete: { select: identitySelect } },
    });
    if (!row) throw new NotFoundException('نظر یافت نشد');

    await this.prisma.$transaction(async (tx) => {
      await tx.trainerReview.delete({ where: { id: reviewId } });
      const agg = await tx.trainerReview.aggregate({
        where: { trainerDetailId: row.trainerDetailId },
        _avg: { rating: true },
        _count: true,
      });
      await tx.trainerDetail.update({
        where: { id: row.trainerDetailId },
        data: {
          score: agg._avg.rating || 0,
          reviewsCount: agg._count,
        },
      });
    });

    await this.recordAudit({
      actorId,
      module: 'moderation',
      action: 'REVIEW_DELETED',
      severity: 'warning',
      targetType: 'review',
      targetId: reviewId,
      summary: `حذف نظر ${identityRow(row.athlete).full_name || 'کاربر'} (امتیاز ${row.rating})`,
      reason,
      beforeState: { rating: row.rating, comment: row.comment },
    });

    return { id: reviewId, deleted: true };
  }

  /**
   * Platform-Wide Crash Reports (Fixes P0 bug where admin only saw their own crashes).
   */
  async listPlatformCrashes(query: {
    status?: string;
    platform?: string;
    fatalOnly?: string;
    search?: string;
  }) {
    const docs = await this.prisma.clientDocument.findMany({
      where: { kind: 'client_crash_reports' },
      include: { user: { select: identitySelect } },
      orderBy: { createdAt: 'desc' },
      take: 250,
    });

    const mapped = docs.map((doc) => {
      const d = this.toObj(doc.data);
      return {
        id: doc.id,
        user: identityRow(doc.user),
        error_type: String(d.error_type || d.error || 'خطای نامشخص'),
        error_message: String(d.error_message || d.message || ''),
        stack_trace: String(d.stack_trace || ''),
        platform: String(d.platform || 'unknown'),
        app_version: String(d.app_version || ''),
        is_fatal: d.is_fatal === true,
        triage_status: String(d.triage_status || 'open'),
        triage_notes: d.triage_notes || null,
        created_at: doc.createdAt,
      };
    });

    const counts = {
      all: mapped.length,
      open: mapped.filter((c) => c.triage_status === 'open').length,
      fatal: mapped.filter((c) => c.is_fatal && c.triage_status === 'open').length,
      resolved: mapped.filter((c) => c.triage_status === 'resolved').length,
    };

    const q = (query.search || '').trim().toLowerCase();
    const filtered = mapped.filter((c) => {
      if (query.status && query.status !== 'all' && c.triage_status !== query.status) {
        return false;
      }
      if (query.platform && query.platform !== 'all' && c.platform.toLowerCase() !== query.platform.toLowerCase()) {
        return false;
      }
      if (query.fatalOnly === 'true' && !c.is_fatal) return false;
      if (q) {
        return [c.error_type, c.error_message, c.app_version, c.user.username, c.user.full_name]
          .filter(Boolean)
          .join(' ')
          .toLowerCase()
          .includes(q);
      }
      return true;
    });

    return { counts, items: filtered };
  }

  async triageCrash(actorId: string, crashId: string, dto: TriageCrashDto) {
    const { doc, prev } = await this.prisma.$transaction(async (tx) => {
      await tx.$queryRaw`SELECT id FROM client_documents WHERE id = ${crashId} FOR UPDATE`;
      const found = await tx.clientDocument.findFirst({
        where: { id: crashId, kind: 'client_crash_reports' },
      });
      if (!found) throw new NotFoundException('گزارش کرش یافت نشد');
      const prevData = this.toObj(found.data);
      const next = {
        ...prevData,
        triage_status: dto.status,
        triage_notes: dto.notes?.trim() || prevData.triage_notes || null,
        triaged_by: actorId,
        triaged_at: new Date().toISOString(),
      };
      await tx.clientDocument.update({
        where: { id: found.id },
        data: { data: next },
      });
      return { doc: found, prev: prevData };
    });

    await this.recordAudit({
      actorId,
      module: 'system',
      action: 'CRASH_TRIAGED',
      severity: 'info',
      targetType: 'crash',
      targetId: doc.id,
      summary: `تغییر وضعیت کرش به ${dto.status}`,
      reason: dto.notes,
      beforeState: { triage_status: prev.triage_status || 'open' },
      afterState: { triage_status: dto.status },
    });

    return { id: doc.id, triage_status: dto.status };
  }

  /**
   * Fixes 404 Exercise Sync by offering an authenticated admin-only batch upsert.
   */
  async upsertExercises(actorId: string, items: Record<string, unknown>[]) {
    if (!items.length || items.length > 500) {
      throw new BadRequestException('تعداد تمرین‌ها باید بین ۱ تا ۵۰۰ باشد');
    }
    const validItems = items
      .map((raw) => ({
        raw,
        id: Number(raw.id),
        name: String(raw.name || '').trim(),
      }))
      .filter((entry) => Number.isInteger(entry.id) && entry.id > 0 && entry.name.length > 0);

    const upserted = await this.prisma.$transaction(async (tx) => {
      let count = 0;
      for (const { raw, id, name } of validItems) {
        const common = {
          name,
          mainMuscle: String(raw.main_muscle || 'عمومی'),
          secondaryMuscles: raw.secondary_muscles ? String(raw.secondary_muscles) : null,
          difficulty: String(raw.difficulty || 'متوسط'),
          equipment: raw.equipment ? String(raw.equipment) : null,
          exerciseType: raw.exercise_type ? String(raw.exercise_type) : 'قدرتی',
          shortDescription: raw.short_description ? String(raw.short_description) : null,
          detailedDescription: raw.detailed_description ? String(raw.detailed_description) : null,
          imageUrl: raw.image_url ? String(raw.image_url) : null,
          videoUrl: raw.video_url ? String(raw.video_url) : null,
          catalogData: raw as any,
        };
        await tx.exercise.upsert({
          where: { id },
          create: { id, ...common, isCustom: false },
          update: common,
        });
        count++;
      }
      return count;
    });

    await this.recordAudit({
      actorId,
      module: 'system',
      action: 'EXERCISES_SYNCED',
      severity: 'info',
      targetType: 'exercise_catalog',
      summary: `همگام‌سازی ${upserted} حرکت در کاتالوگ سیستم`,
      afterState: { count: upserted },
    });

    return { upserted };
  }

  async logClientAction(actorId: string, dto: RecordClientAuditDto) {
    const saved = await this.recordAudit({
      actorId,
      module: dto.module,
      action: dto.action,
      severity: dto.severity || 'info',
      targetType: dto.targetType,
      targetId: dto.targetId,
      summary: dto.summary,
      reason: dto.reason,
      beforeState: dto.beforeState,
      afterState: dto.afterState,
    });
    return { logged: Boolean(saved), id: saved?.id ?? null };
  }

  /**
   * Unified Immutable Audit Log (Niventa PlatformAuditPage pattern).
   */
  async listAuditLogs(query: {
    module?: string;
    severity?: string;
    search?: string;
    limit?: number;
    offset?: number;
  }) {
    const limit = Math.min(200, Math.max(1, Number(query.limit) || 60));
    const offset = Math.max(0, Number(query.offset) || 0);

    const [adminLogs, financeLogs] = await Promise.all([
      this.prisma.adminAuditLog.findMany({
        where: {
          ...(query.module && query.module !== 'all' ? { module: query.module } : {}),
          ...(query.severity && query.severity !== 'all' ? { severity: query.severity } : {}),
        },
        include: { actor: { select: identitySelect } },
        orderBy: { createdAt: 'desc' },
        take: 250,
      }),
      !query.module || ['all', 'finance', 'pricing'].includes(query.module)
        ? this.prisma.financeAudit.findMany({
            orderBy: { createdAt: 'desc' },
            take: 150,
          })
        : Promise.resolve([]),
    ]);

    const merged = this.mergeAuditEntries(adminLogs, financeLogs);
    const q = (query.search || '').trim().toLowerCase();
    const filtered = merged.filter((item) => {
      if (query.severity && query.severity !== 'all' && item.severity !== query.severity) {
        return false;
      }
      if (q) {
        return [item.summary, item.action, item.reason, item.actor_name, item.target_id]
          .filter(Boolean)
          .join(' ')
          .toLowerCase()
          .includes(q);
      }
      return true;
    });

    return {
      total: filtered.length,
      items: filtered.slice(offset, offset + limit),
    };
  }

  private serializeAdminAudit(a: any) {
    const actor = a.actor ? identityRow(a.actor) : null;
    return {
      id: a.id,
      source: 'admin_audit',
      module: a.module,
      action: a.action,
      severity: a.severity,
      actor_id: a.actorId,
      actor_name: actor?.full_name || actor?.username || 'ادمین',
      target_type: a.targetType,
      target_id: a.targetId,
      summary: a.summary,
      reason: a.reason,
      before_state: a.beforeState,
      after_state: a.afterState,
      created_at: a.createdAt,
    };
  }

  private mergeAuditEntries(adminLogs: any[], financeLogs: any[]) {
    const mappedAdmin = adminLogs.map((a) => this.serializeAdminAudit(a));
    const mappedFinance = financeLogs.map((f) => {
      const d = this.toObj(f.data);
      const isCritical = [
        'admin_wallet',
        'payout_action',
        'escrow_action',
        'refund',
      ].includes(f.action);
      return {
        id: `fin_${f.id}`,
        source: 'finance_audit',
        module: 'finance',
        action: f.action.toUpperCase(),
        severity: isCritical ? 'warning' : 'info',
        actor_id: f.actorId,
        actor_name: 'عملیات مالی',
        target_type: 'finance',
        target_id: f.entityId,
        summary: String(d.description || d.reason || `رویداد مالی: ${f.action}`),
        reason: d.reason ? String(d.reason) : null,
        before_state: d.balance_before !== undefined ? { balance_before: d.balance_before } : null,
        after_state: d,
        created_at: f.createdAt,
      };
    });

    return [...mappedAdmin, ...mappedFinance].sort(
      (a, b) => new Date(b.created_at).getTime() - new Date(a.created_at).getTime(),
    );
  }
}
