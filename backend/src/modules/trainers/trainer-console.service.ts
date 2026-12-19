import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service';
import { identityRow, identitySelect } from '../../common/social-access';
import { RealtimeService } from '../../common/realtime.module';
import {
  AssignProgramTemplateDto,
  CreateCheckInDto,
  CreateClientNoteDto,
  CreateProgramTemplateDto,
  ReviewCheckInDto,
  UpdateClientNoteDto,
  UpdateProgramTemplateDto,
} from './dto/trainer-console.dto';

const DAY_MS = 24 * 60 * 60 * 1000;

@Injectable()
export class TrainerConsoleService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly events: RealtimeService,
  ) {}

  private async assertTrainer(userId: string) {
    const actor = await this.prisma.user.findUnique({
      where: { id: userId },
      include: {
        profile: true,
        trainerDetail: true,
      },
    });
    if (!actor || !['TRAINER', 'ADMIN'].includes(actor.role) || actor.isSystem) {
      throw new ForbiddenException('دسترسی فقط برای مربیان مجاز است');
    }
    return actor;
  }

  private async assertClientRelation(
    trainerId: string,
    athleteId: string,
    allowTerminated = false,
  ) {
    const allowed = allowTerminated ? ['ACCEPTED', 'TERMINATED'] : ['ACCEPTED'];
    const relation = await this.prisma.trainerClientRelation.findUnique({
      where: { trainerId_athleteId: { trainerId, athleteId } },
    });
    if (!relation || !allowed.includes(relation.status)) {
      throw new ForbiddenException('این ورزشکار در لیست شاگردان فعال شما نیست');
    }
    return relation;
  }

  private daysBetween(from: Date, to: Date): number {
    return Math.floor((to.getTime() - from.getTime()) / DAY_MS);
  }

  private toJsonObject(value: unknown): Record<string, any> {
    return value && typeof value === 'object' && !Array.isArray(value)
      ? (value as Record<string, any>)
      : {};
  }

  /**
   * Executive Dashboard Snapshot (Niventa-style single batched summary).
   */
  async getDashboardSummary(trainerId: string) {
    const actor = await this.assertTrainer(trainerId);
    const now = new Date();
    const sevenDaysAgo = new Date(now.getTime() - 7 * DAY_MS);
    const fiveDaysAgo = new Date(now.getTime() - 5 * DAY_MS);
    const sevenDaysAhead = new Date(now.getTime() + 7 * DAY_MS);
    const monthStart = new Date(now.getFullYear(), now.getMonth(), 1);

    const [
      relations,
      purchases,
      account,
      pendingCheckIns,
      approvedCertCount,
      channelDocs,
      templateCount,
      recentLedger,
    ] = await Promise.all([
      this.prisma.trainerClientRelation.findMany({
        where: { trainerId },
        include: {
          athlete: {
            select: {
              ...identitySelect,
              profile: {
                select: {
                  firstName: true,
                  lastName: true,
                  displayName: true,
                  avatarUrl: true,
                  weight: true,
                  height: true,
                  fitnessGoal: true,
                  streakDays: true,
                  lastActivityDate: true,
                  league: true,
                },
              },
            },
          },
        },
        orderBy: { updatedAt: 'desc' },
        take: 500,
      }),
      this.prisma.trainerPurchase.findMany({
        where: { trainerId, order: { status: 'completed' } },
        include: { user: { select: identitySelect } },
        orderBy: { createdAt: 'desc' },
        take: 500,
      }),
      this.prisma.trainerFinanceAccount.findUnique({ where: { userId: trainerId } }),
      this.prisma.trainerCheckIn.findMany({
        where: { trainerId, status: 'pending' },
        include: { athlete: { select: identitySelect } },
        orderBy: { createdAt: 'desc' },
        take: 30,
      }),
      actor.trainerDetail
        ? this.prisma.trainerCertificate.count({
            where: { trainerDetailId: actor.trainerDetail.id, isApproved: true },
          })
        : Promise.resolve(0),
      this.prisma.clientDocument.findMany({
        where: { userId: trainerId, kind: 'trainer_channels' },
        take: 5,
      }),
      this.prisma.trainerProgramTemplate.count({ where: { trainerId } }),
      this.prisma.trainerLedgerEntry.findMany({
        where: { trainerId },
        orderBy: { createdAt: 'desc' },
        take: 10,
      }),
    ]);

    const activeRelations = relations.filter((r) => r.status === 'ACCEPTED');
    const pendingRelations = relations.filter((r) => r.status === 'PENDING');
    const activeAthleteIds = activeRelations.map((r) => r.athleteId);

    // Fetch 7-day logs in 2 batched queries (zero N+1)
    const [workoutDailyLogs, foodDailyLogs] = activeAthleteIds.length
      ? await Promise.all([
          this.prisma.workoutDailyLog.findMany({
            where: { userId: { in: activeAthleteIds }, logDate: { gte: sevenDaysAgo } },
            select: { userId: true, logDate: true },
          }),
          this.prisma.foodDailyLog.findMany({
            where: { userId: { in: activeAthleteIds }, logDate: { gte: sevenDaysAgo } },
            select: { userId: true, logDate: true },
          }),
        ])
      : [[], []];

    const lastLogByAthlete = new Map<string, Date>();
    for (const log of [...workoutDailyLogs, ...foodDailyLogs]) {
      const prev = lastLogByAthlete.get(log.userId);
      if (!prev || log.logDate > prev) lastLogByAthlete.set(log.userId, log.logDate);
    }

    // Financial aggregates
    let pendingEscrowRial = 0;
    let monthlyEarningsRial = 0;
    let totalEarningsRial = 0;
    const pendingOrders: any[] = [];
    const delayedOrders: any[] = [];
    const expiringPurchases: any[] = [];

    for (const p of purchases) {
      totalEarningsRial += p.trainerAmountRial;
      if (p.createdAt >= monthStart) {
        monthlyEarningsRial += p.trainerAmountRial;
      }
      if (!p.releasedAt && p.escrowStatus !== 'refunded') {
        pendingEscrowRial += p.trainerAmountRial;
      }

      const needsProgram =
        ['paid', 'active'].includes(p.status) &&
        ['not_started', 'in_progress', 'delayed'].includes(p.programStatus);

      if (needsProgram) {
        const waitDays = Math.max(0, this.daysBetween(p.createdAt, now));
        const isDelayed = p.programStatus === 'delayed' || waitDays >= 3;
        const orderCard = {
          id: p.id,
          type: isDelayed ? 'delayed_order' : 'pending_order',
          priority: isDelayed ? 'urgent' : 'high',
          athlete: identityRow(p.user),
          service_type: p.serviceType,
          program_status: p.programStatus,
          wait_days: waitDays,
          amount_rial: p.trainerAmountRial,
          created_at: p.createdAt,
          expiry_date: p.expiryDate,
        };
        pendingOrders.push(orderCard);
        if (isDelayed) delayedOrders.push(orderCard);
      }

      if (
        ['paid', 'active'].includes(p.status) &&
        p.expiryDate > now &&
        p.expiryDate <= sevenDaysAhead
      ) {
        expiringPurchases.push({
          subscription_id: p.id,
          athlete: identityRow(p.user),
          service_type: p.serviceType,
          days_left: Math.max(1, this.daysBetween(now, p.expiryDate)),
          expiry_date: p.expiryDate,
        });
      }
    }

    const withdrawableRial =
      account && !account.isFrozen
        ? Math.max(0, Number(account.balanceRial) - Number(account.reservedRial))
        : 0;

    // Retention radar: inactive > 5 days OR expiring < 7 days
    const expiringMap = new Map<string, any>();
    for (const exp of expiringPurchases) {
      if (!expiringMap.has(exp.athlete.id)) expiringMap.set(exp.athlete.id, exp);
    }

    const retentionRadar: any[] = [];
    for (const rel of activeRelations) {
      const lastLog = lastLogByAthlete.get(rel.athleteId);
      const lastAct = rel.athlete.profile?.lastActivityDate || null;
      const latestTouch =
        lastLog && lastAct ? (lastLog > lastAct ? lastLog : lastAct) : lastLog || lastAct;
      const daysInactive = latestTouch ? Math.max(0, this.daysBetween(latestTouch, now)) : null;
      const exp = expiringMap.get(rel.athleteId);

      const isInactive = !latestTouch || latestTouch < fiveDaysAgo;
      if (isInactive || exp) {
        retentionRadar.push({
          athlete: identityRow(rel.athlete),
          reason: exp && isInactive ? 'expiring_and_inactive' : exp ? 'expiring_soon' : 'inactive',
          days_inactive: daysInactive,
          days_left: exp?.days_left ?? null,
          service_type: exp?.service_type ?? null,
          streak_days: rel.athlete.profile?.streakDays ?? 0,
        });
      }
    }

    // Unified Triage Queue (sorted by urgency)
    const triageQueue = [
      ...delayedOrders.slice(0, 5),
      ...pendingOrders.filter((o) => o.type !== 'delayed_order').slice(0, 5),
      ...pendingRelations.slice(0, 5).map((r) => ({
        id: r.id,
        type: 'client_request',
        priority: 'medium',
        athlete: identityRow(r.athlete),
        created_at: r.createdAt,
      })),
      ...pendingCheckIns.slice(0, 5).map((c) => ({
        id: c.id,
        type: 'pending_check_in',
        priority: 'medium',
        athlete: identityRow(c.athlete),
        weight_kg: c.weightKg,
        adherence_score: c.adherenceScore,
        created_at: c.createdAt,
      })),
    ].slice(0, 12);

    // Onboarding completeness checklist
    const clientDetails = this.toJsonObject(actor.profile?.clientDetails);
    const hasBio = Boolean(
      (actor.trainerDetail?.bio && actor.trainerDetail.bio.trim().length >= 20) ||
        (actor.profile?.bio && actor.profile.bio.trim().length >= 20),
    );
    const hasAvatar = Boolean(actor.profile?.avatarUrl);
    const hasServicesPriced =
      Number(clientDetails.monthly_training_cost || 0) > 0 ||
      Number(clientDetails.monthly_diet_cost || 0) > 0 ||
      Number(actor.trainerDetail?.monthlyFee || 0) > 0;
    const hasApprovedCert = approvedCertCount > 0;
    const hasChannel = channelDocs.length > 0;

    const checklist = [
      { key: 'avatar', label: 'تصویر پروفایل حرفه‌ای', done: hasAvatar, route: 'profile' },
      { key: 'bio', label: 'بیوگرافی و تخصص‌های مربیگری', done: hasBio, route: 'profile' },
      { key: 'services', label: 'تعرفه خدمات و پکیج‌ها', done: hasServicesPriced, route: 'services' },
      { key: 'certificate', label: 'تأیید حداقل یک مدرک مربیگری', done: hasApprovedCert, route: 'profile' },
      { key: 'channel', label: 'راه‌اندازی کانال اختصاصی مربی', done: hasChannel, route: 'channel' },
    ];
    const doneSteps = checklist.filter((item) => item.done).length;
    const readinessScore = Math.round((doneSteps / checklist.length) * 100);

    // Recent Activity Feed
    const recentActivity = [
      ...purchases.slice(0, 6).map((p) => ({
        id: `purchase_${p.id}`,
        kind: p.programSentAt ? 'program_delivered' : 'order_received',
        title: p.programSentAt ? 'تحویل برنامه به شاگرد' : 'ثبت سفارش جدید',
        subtitle: `${identityRow(p.user).full_name || identityRow(p.user).username || 'شاگرد'} · ${p.serviceType}`,
        amount_rial: p.trainerAmountRial,
        created_at: p.programSentAt || p.createdAt,
      })),
      ...recentLedger.slice(0, 5).map((l) => ({
        id: `ledger_${l.id}`,
        kind: l.type.toLowerCase(),
        title:
          l.type === 'ESCROW_RELEASE'
            ? 'آزادسازی درآمد امانت'
            : l.type === 'PAYOUT_COMPLETE'
              ? 'تسویه بانکی انجام شد'
              : l.type === 'WALLET_TRANSFER'
                ? 'انتقال به کیف پول'
                : 'تراکنش مالی',
        subtitle: l.reference || l.type,
        amount_rial: Number(l.amountRial),
        created_at: l.createdAt,
      })),
    ]
      .sort((a, b) => new Date(b.created_at).getTime() - new Date(a.created_at).getTime())
      .slice(0, 10);

    return {
      trainer: {
        id: actor.id,
        username: actor.username,
        display_name:
          actor.profile?.displayName ||
          [actor.profile?.firstName, actor.profile?.lastName].filter(Boolean).join(' ') ||
          actor.username ||
          'مربی',
        avatar_url: actor.profile?.avatarUrl || null,
        is_verified: actor.trainerDetail?.isVerified ?? false,
        score: actor.trainerDetail?.reviewsCount ? actor.trainerDetail.score : 0,
        reviews_count: actor.trainerDetail?.reviewsCount ?? 0,
        experience_years: actor.trainerDetail?.experienceYears ?? 0,
        specializations: actor.trainerDetail?.specializations || '',
      },
      kpis: {
        active_clients: activeRelations.length,
        total_clients: relations.length,
        pending_client_requests: pendingRelations.length,
        pending_program_orders: pendingOrders.length,
        delayed_orders: delayedOrders.length,
        pending_check_ins: pendingCheckIns.length,
        expiring_subscriptions_soon: expiringPurchases.length,
        at_risk_inactive_clients: retentionRadar.length,
        template_count: templateCount,
        withdrawable_rial: withdrawableRial,
        pending_escrow_rial: pendingEscrowRial,
        monthly_earnings_rial: monthlyEarningsRial,
        total_earnings_rial: totalEarningsRial,
      },
      onboarding: {
        score: readinessScore,
        completed_steps: doneSteps,
        total_steps: checklist.length,
        items: checklist,
      },
      triage_queue: triageQueue,
      retention_radar: retentionRadar.slice(0, 12),
      recent_activity: recentActivity,
    };
  }

  /**
   * Enriched Client Roster with Smart Segmentation & 7-Day Telemetry.
   */
  async getClients(
    trainerId: string,
    query: { search?: string; segment?: string } = {},
  ) {
    await this.assertTrainer(trainerId);
    const now = new Date();
    const sevenDaysAgo = new Date(now.getTime() - 7 * DAY_MS);
    const fiveDaysAgo = new Date(now.getTime() - 5 * DAY_MS);
    const sevenDaysAhead = new Date(now.getTime() + 7 * DAY_MS);

    const relations = await this.prisma.trainerClientRelation.findMany({
      where: { trainerId },
      include: {
        athlete: {
          select: {
            ...identitySelect,
            profile: {
              select: {
                firstName: true,
                lastName: true,
                displayName: true,
                avatarUrl: true,
                height: true,
                weight: true,
                fitnessGoal: true,
                streakDays: true,
                lastActivityDate: true,
                league: true,
                bio: true,
              },
            },
          },
        },
      },
      orderBy: { updatedAt: 'desc' },
      take: 500,
    });

    const athleteIds = relations.map((r) => r.athleteId);
    if (!athleteIds.length) {
      return {
        counts: {
          all: 0,
          active: 0,
          pending: 0,
          attention: 0,
          expiring: 0,
          ended: 0,
          blocked: 0,
        },
        items: [],
      };
    }

    const [workoutLogs, foodLogs, purchases, pinnedNotes, pendingCheckIns, trainerBlocks] =
      await Promise.all([
        this.prisma.workoutDailyLog.findMany({
          where: { userId: { in: athleteIds }, logDate: { gte: sevenDaysAgo } },
          select: { userId: true, logDate: true },
        }),
        this.prisma.foodDailyLog.findMany({
          where: { userId: { in: athleteIds }, logDate: { gte: sevenDaysAgo } },
          select: { userId: true, logDate: true },
        }),
        this.prisma.trainerPurchase.findMany({
          where: { trainerId, userId: { in: athleteIds }, order: { status: 'completed' } },
          orderBy: { expiryDate: 'desc' },
        }),
        this.prisma.trainerClientNote.findMany({
          where: { trainerId, athleteId: { in: athleteIds }, isPinned: true },
          orderBy: { updatedAt: 'desc' },
        }),
        this.prisma.trainerCheckIn.findMany({
          where: { trainerId, athleteId: { in: athleteIds }, status: 'pending' },
          select: { athleteId: true },
        }),
        this.prisma.userBlock.findMany({
          where: { blockerId: trainerId, blockedId: { in: athleteIds } },
          select: { blockedId: true },
        }),
      ]);

    const blockedSet = new Set(trainerBlocks.map((b) => b.blockedId));

    const workoutDaysMap = new Map<string, Set<string>>();
    const foodDaysMap = new Map<string, Set<string>>();
    const latestTouchMap = new Map<string, Date>();

    for (const w of workoutLogs) {
      const key = w.logDate.toISOString().slice(0, 10);
      if (!workoutDaysMap.has(w.userId)) workoutDaysMap.set(w.userId, new Set());
      workoutDaysMap.get(w.userId)!.add(key);
      const prev = latestTouchMap.get(w.userId);
      if (!prev || w.logDate > prev) latestTouchMap.set(w.userId, w.logDate);
    }
    for (const f of foodLogs) {
      const key = f.logDate.toISOString().slice(0, 10);
      if (!foodDaysMap.has(f.userId)) foodDaysMap.set(f.userId, new Set());
      foodDaysMap.get(f.userId)!.add(key);
      const prev = latestTouchMap.get(f.userId);
      if (!prev || f.logDate > prev) latestTouchMap.set(f.userId, f.logDate);
    }

    const activeSubByAthlete = new Map<string, any>();
    for (const p of purchases) {
      if (!activeSubByAthlete.has(p.userId) && ['paid', 'active'].includes(p.status)) {
        activeSubByAthlete.set(p.userId, p);
      }
    }

    const pinnedNoteByAthlete = new Map<string, any>();
    for (const n of pinnedNotes) {
      if (!pinnedNoteByAthlete.has(n.athleteId)) pinnedNoteByAthlete.set(n.athleteId, n);
    }

    const pendingCheckInCount = new Map<string, number>();
    for (const c of pendingCheckIns) {
      pendingCheckInCount.set(c.athleteId, (pendingCheckInCount.get(c.athleteId) || 0) + 1);
    }

    const enriched = relations.map((rel) => {
      const status = blockedSet.has(rel.athleteId)
        ? 'blocked'
        : rel.status === 'ACCEPTED'
          ? 'active'
          : rel.status === 'TERMINATED'
            ? 'ended'
            : rel.status.toLowerCase();
      const workoutDays7d = workoutDaysMap.get(rel.athleteId)?.size ?? 0;
      const foodDays7d = foodDaysMap.get(rel.athleteId)?.size ?? 0;
      const sub = activeSubByAthlete.get(rel.athleteId);
      const subDaysLeft =
        sub && sub.expiryDate > now ? Math.max(1, this.daysBetween(now, sub.expiryDate)) : null;
      const isExpiringSoon = Boolean(sub && sub.expiryDate > now && sub.expiryDate <= sevenDaysAhead);

      const logTouch = latestTouchMap.get(rel.athleteId);
      const actTouch = rel.athlete.profile?.lastActivityDate || null;
      const latestTouch =
        logTouch && actTouch ? (logTouch > actTouch ? logTouch : actTouch) : logTouch || actTouch;
      const daysInactive = latestTouch ? Math.max(0, this.daysBetween(latestTouch, now)) : null;
      const checkInsPending = pendingCheckInCount.get(rel.athleteId) ?? 0;
      const needsAttention =
        status === 'active' &&
        (isExpiringSoon ||
          checkInsPending > 0 ||
          !latestTouch ||
          latestTouch < fiveDaysAgo ||
          Boolean(sub && ['not_started', 'delayed'].includes(sub.programStatus)));

      const pinned = pinnedNoteByAthlete.get(rel.athleteId);

      return {
        relation_id: rel.id,
        status,
        start_date: rel.startDate,
        end_date: rel.endDate,
        created_at: rel.createdAt,
        updated_at: rel.updatedAt,
        athlete: {
          ...identityRow(rel.athlete),
          height: rel.athlete.profile?.height ?? null,
          weight: rel.athlete.profile?.weight ?? null,
          fitness_goal: rel.athlete.profile?.fitnessGoal ?? null,
          streak_days: rel.athlete.profile?.streakDays ?? 0,
          league: rel.athlete.profile?.league ?? null,
          last_activity_date: latestTouch,
        },
        telemetry: {
          workout_days_7d: workoutDays7d,
          food_days_7d: foodDays7d,
          adherence_7d_pct: Math.min(100, Math.round(((workoutDays7d + foodDays7d) / 10) * 100)),
          days_inactive: daysInactive,
          pending_check_ins: checkInsPending,
          needs_attention: needsAttention,
          is_expiring_soon: isExpiringSoon,
        },
        active_subscription: sub
          ? {
              id: sub.id,
              service_type: sub.serviceType,
              program_status: sub.programStatus,
              expiry_date: sub.expiryDate,
              days_left: subDaysLeft,
            }
          : null,
        pinned_note: pinned
          ? { id: pinned.id, category: pinned.category, content: pinned.content }
          : null,
      };
    });

    const counts = {
      all: enriched.length,
      active: enriched.filter((e) => e.status === 'active').length,
      pending: enriched.filter((e) => e.status === 'pending').length,
      attention: enriched.filter((e) => e.telemetry.needs_attention).length,
      expiring: enriched.filter((e) => e.telemetry.is_expiring_soon).length,
      ended: enriched.filter((e) => e.status === 'ended' || e.status === 'rejected').length,
      blocked: enriched.filter((e) => e.status === 'blocked').length,
    };

    const seg = (query.segment || 'all').toLowerCase();
    const search = (query.search || '').trim().toLowerCase();

    const filtered = enriched.filter((item) => {
      if (seg === 'active' && item.status !== 'active') return false;
      if (seg === 'pending' && item.status !== 'pending') return false;
      if (seg === 'attention' && !item.telemetry.needs_attention) return false;
      if (seg === 'expiring' && !item.telemetry.is_expiring_soon) return false;
      if (seg === 'ended' && !['ended', 'rejected'].includes(item.status)) return false;
      if (seg === 'blocked' && item.status !== 'blocked') return false;

      if (search) {
        const hay = [
          item.athlete.full_name,
          item.athlete.first_name,
          item.athlete.last_name,
          item.athlete.username,
          item.athlete.fitness_goal,
          item.pinned_note?.content,
        ]
          .filter(Boolean)
          .join(' ')
          .toLowerCase();
        return hay.includes(search);
      }
      return true;
    });

    return { counts, items: filtered };
  }

  /**
   * Client 360 Telemetry & Coaching Hub (gated by TrainerClientRelation).
   */
  async getClientOverview(trainerId: string, athleteId: string) {
    await this.assertTrainer(trainerId);
    const relation = await this.assertClientRelation(trainerId, athleteId, true);
    const now = new Date();
    const fourteenDaysAgo = new Date(now.getTime() - 14 * DAY_MS);

    const [
      athlete,
      metrics,
      workoutDailyLogs,
      workoutLogs,
      foodDailyLogs,
      workoutPrograms,
      mealPlans,
      confidentialDoc,
      purchases,
      notes,
      checkIns,
    ] = await Promise.all([
      this.prisma.user.findUnique({
        where: { id: athleteId },
        select: {
          ...identitySelect,
          profile: {
            select: {
              firstName: true,
              lastName: true,
              displayName: true,
              avatarUrl: true,
              gender: true,
              birthDate: true,
              height: true,
              weight: true,
              activityLevel: true,
              fitnessGoal: true,
              streakDays: true,
              lastActivityDate: true,
              points: true,
              league: true,
              bio: true,
            },
          },
        },
      }),
      this.prisma.physicalMetric.findMany({
        where: { userId: athleteId },
        orderBy: { recordedAt: 'desc' },
        take: 12,
      }),
      this.prisma.workoutDailyLog.findMany({
        where: { userId: athleteId, logDate: { gte: fourteenDaysAgo } },
        orderBy: { logDate: 'desc' },
        select: { id: true, logDate: true, updatedAt: true },
      }),
      this.prisma.workoutLog.findMany({
        where: { userId: athleteId, date: { gte: fourteenDaysAgo } },
        orderBy: { date: 'desc' },
        select: { id: true, date: true, durationMinutes: true },
      }),
      this.prisma.foodDailyLog.findMany({
        where: { userId: athleteId, logDate: { gte: fourteenDaysAgo } },
        orderBy: { logDate: 'desc' },
        select: { id: true, logDate: true, updatedAt: true },
      }),
      this.prisma.workoutProgram.findMany({
        where: { athleteId, trainerId },
        orderBy: { createdAt: 'desc' },
        take: 20,
      }),
      this.prisma.mealPlan.findMany({
        where: { athleteId, trainerId },
        orderBy: { createdAt: 'desc' },
        take: 20,
      }),
      this.prisma.clientDocument.findFirst({
        where: { userId: athleteId, kind: 'confidential_user_info' },
        orderBy: { updatedAt: 'desc' },
      }),
      this.prisma.trainerPurchase.findMany({
        where: { trainerId, userId: athleteId, order: { status: 'completed' } },
        orderBy: { createdAt: 'desc' },
        take: 25,
      }),
      this.prisma.trainerClientNote.findMany({
        where: { trainerId, athleteId },
        orderBy: [{ isPinned: 'desc' }, { updatedAt: 'desc' }],
        take: 50,
      }),
      this.prisma.trainerCheckIn.findMany({
        where: { trainerId, athleteId },
        orderBy: { createdAt: 'desc' },
        take: 20,
      }),
    ]);

    if (!athlete) throw new NotFoundException('ورزشکار یافت نشد');

    const workoutDates = new Set<string>([
      ...workoutDailyLogs.map((l) => l.logDate.toISOString().slice(0, 10)),
      ...workoutLogs.map((l) => l.date.toISOString().slice(0, 10)),
    ]);
    const foodDates = new Set<string>(
      foodDailyLogs.map((l) => l.logDate.toISOString().slice(0, 10)),
    );

    const orderedMetrics = [...metrics].reverse();
    const latestWeight = metrics[0]?.weight ?? athlete.profile?.weight ?? null;
    const prevWeight = metrics[1]?.weight ?? null;
    const weightDelta =
      latestWeight != null && prevWeight != null
        ? Number((latestWeight - prevWeight).toFixed(1))
        : null;

    return {
      relation: {
        id: relation.id,
        status:
          relation.status === 'ACCEPTED'
            ? 'active'
            : relation.status === 'TERMINATED'
              ? 'ended'
              : relation.status.toLowerCase(),
        start_date: relation.startDate,
        end_date: relation.endDate,
        notes: relation.notes,
      },
      athlete: {
        ...identityRow(athlete),
        gender: athlete.profile?.gender ?? null,
        birth_date: athlete.profile?.birthDate ?? null,
        height: athlete.profile?.height ?? null,
        weight: latestWeight,
        weight_delta: weightDelta,
        activity_level: athlete.profile?.activityLevel ?? null,
        fitness_goal: athlete.profile?.fitnessGoal ?? null,
        streak_days: athlete.profile?.streakDays ?? 0,
        last_activity_date: athlete.profile?.lastActivityDate ?? null,
        points: athlete.profile?.points ?? 0,
        league: athlete.profile?.league ?? 'برنزی',
        bio: athlete.profile?.bio ?? null,
      },
      adherence: {
        window_days: 14,
        workout_days: workoutDates.size,
        workout_pct: Math.min(100, Math.round((workoutDates.size / 8) * 100)),
        food_days: foodDates.size,
        food_pct: Math.min(100, Math.round((foodDates.size / 14) * 100)),
        workout_dates: Array.from(workoutDates).sort(),
        food_dates: Array.from(foodDates).sort(),
      },
      weight_history: orderedMetrics.map((m) => ({
        weight: m.weight,
        body_fat: m.bodyFat,
        bmi: m.bmi,
        recorded_at: m.recordedAt,
      })),
      workout_programs: workoutPrograms
        .filter((p) => this.toJsonObject(p.clientDocument).is_deleted !== true)
        .map((p) => ({
          id: p.id,
          title: p.title,
          is_active: p.isActive,
          is_expired: p.isExpired,
          start_date: p.startDate,
          end_date: p.endDate,
          sent_at: this.toJsonObject(p.clientDocument).sent_at || p.createdAt,
          created_at: p.createdAt,
        })),
      meal_plans: mealPlans
        .filter((p) => this.toJsonObject(p.clientDocument).is_deleted !== true)
        .map((p) => ({
          id: p.id,
          title: p.title,
          is_active: p.isActive,
          target_calories: p.targetCalories,
          start_date: p.startDate,
          end_date: p.endDate,
          sent_at: this.toJsonObject(p.clientDocument).sent_at || p.createdAt,
          created_at: p.createdAt,
        })),
      confidential_info: confidentialDoc?.data ?? null,
      subscriptions: purchases.map((p) => ({
        id: p.id,
        service_type: p.serviceType,
        status: p.status,
        program_status: p.programStatus,
        program_id: p.programId,
        amount_rial: p.amountRial,
        trainer_amount_rial: p.trainerAmountRial,
        escrow_status: p.escrowStatus,
        created_at: p.createdAt,
        expiry_date: p.expiryDate,
        program_sent_at: p.programSentAt,
        editable_until: p.editableUntil,
        first_usage_at: p.firstUsageAt,
      })),
      notes: notes.map((n) => this.serializeNote(n)),
      check_ins: checkIns.map((c) => this.serializeCheckIn(c)),
    };
  }

  private serializeNote(n: any) {
    return {
      id: n.id,
      trainer_id: n.trainerId,
      athlete_id: n.athleteId,
      category: n.category,
      content: n.content,
      tags: Array.isArray(n.tags) ? n.tags : [],
      is_pinned: n.isPinned,
      created_at: n.createdAt,
      updated_at: n.updatedAt,
    };
  }

  private serializeCheckIn(c: any) {
    return {
      id: c.id,
      trainer_id: c.trainerId,
      athlete_id: c.athleteId,
      submitted_by: c.submittedBy,
      status: c.status,
      weight_kg: c.weightKg,
      sleep_quality: c.sleepQuality,
      energy_level: c.energyLevel,
      soreness_level: c.sorenessLevel,
      adherence_score: c.adherenceScore,
      notes: c.notes,
      photos: Array.isArray(c.photos) ? c.photos : [],
      trainer_feedback: c.trainerFeedback,
      reviewed_at: c.reviewedAt,
      created_at: c.createdAt,
      ...(c.athlete ? { athlete: identityRow(c.athlete) } : {}),
    };
  }

  private serializeTemplate(t: any) {
    return {
      id: t.id,
      trainer_id: t.trainerId,
      kind: t.kind,
      title: t.title,
      description: t.description,
      goal_tag: t.goalTag,
      level_tag: t.levelTag,
      duration_weeks: t.durationWeeks,
      payload: t.payload,
      usage_count: t.usageCount,
      created_at: t.createdAt,
      updated_at: t.updatedAt,
    };
  }

  // ── Private Coach CRM Notes ────────────────────────────────────────────────

  async createClientNote(trainerId: string, athleteId: string, dto: CreateClientNoteDto) {
    await this.assertTrainer(trainerId);
    await this.assertClientRelation(trainerId, athleteId, true);
    const saved = await this.prisma.trainerClientNote.create({
      data: {
        trainerId,
        athleteId,
        category: dto.category || 'general',
        content: dto.content.trim(),
        tags: dto.tags ?? [],
        isPinned: dto.isPinned ?? false,
      },
    });
    return this.serializeNote(saved);
  }

  async updateClientNote(trainerId: string, noteId: string, dto: UpdateClientNoteDto) {
    await this.assertTrainer(trainerId);
    const existing = await this.prisma.trainerClientNote.findFirst({
      where: { id: noteId, trainerId },
    });
    if (!existing) throw new NotFoundException('یادداشت یافت نشد');
    const saved = await this.prisma.trainerClientNote.update({
      where: { id: noteId },
      data: {
        ...(dto.category !== undefined ? { category: dto.category } : {}),
        ...(dto.content !== undefined ? { content: dto.content.trim() } : {}),
        ...(dto.tags !== undefined ? { tags: dto.tags } : {}),
        ...(dto.isPinned !== undefined ? { isPinned: dto.isPinned } : {}),
      },
    });
    return this.serializeNote(saved);
  }

  async deleteClientNote(trainerId: string, noteId: string) {
    await this.assertTrainer(trainerId);
    const existing = await this.prisma.trainerClientNote.findFirst({
      where: { id: noteId, trainerId },
    });
    if (!existing) throw new NotFoundException('یادداشت یافت نشد');
    await this.prisma.trainerClientNote.delete({ where: { id: noteId } });
    return { id: noteId, deleted: true };
  }

  // ── Structured Check-Ins ───────────────────────────────────────────────────

  async getCheckIns(trainerId: string, status?: string) {
    await this.assertTrainer(trainerId);
    const rows = await this.prisma.trainerCheckIn.findMany({
      where: {
        trainerId,
        ...(status && ['pending', 'reviewed'].includes(status) ? { status } : {}),
      },
      include: { athlete: { select: identitySelect } },
      orderBy: [{ status: 'asc' }, { createdAt: 'desc' }],
      take: 100,
    });
    return rows.map((r) => this.serializeCheckIn(r));
  }

  async createCheckInAsTrainer(trainerId: string, athleteId: string, dto: CreateCheckInDto) {
    await this.assertTrainer(trainerId);
    await this.assertClientRelation(trainerId, athleteId, false);
    const saved = await this.prisma.trainerCheckIn.create({
      data: {
        trainerId,
        athleteId,
        submittedBy: 'trainer',
        status: 'reviewed',
        reviewedAt: new Date(),
        weightKg: dto.weightKg ?? null,
        sleepQuality: dto.sleepQuality ?? null,
        energyLevel: dto.energyLevel ?? null,
        sorenessLevel: dto.sorenessLevel ?? null,
        adherenceScore: dto.adherenceScore ?? null,
        notes: dto.notes?.trim() || null,
        photos: dto.photos ?? [],
      },
      include: { athlete: { select: identitySelect } },
    });
    return this.serializeCheckIn(saved);
  }

  async createCheckInAsAthlete(athleteId: string, trainerId: string, dto: CreateCheckInDto) {
    await this.assertClientRelation(trainerId, athleteId, false);
    const saved = await this.prisma.trainerCheckIn.create({
      data: {
        trainerId,
        athleteId,
        submittedBy: 'athlete',
        status: 'pending',
        weightKg: dto.weightKg ?? null,
        sleepQuality: dto.sleepQuality ?? null,
        energyLevel: dto.energyLevel ?? null,
        sorenessLevel: dto.sorenessLevel ?? null,
        adherenceScore: dto.adherenceScore ?? null,
        notes: dto.notes?.trim() || null,
        photos: dto.photos ?? [],
      },
      include: { athlete: { select: identitySelect } },
    });
    this.events.user(trainerId, 'trainer_changed', { refresh: true });
    return this.serializeCheckIn(saved);
  }

  async getMyCheckInsAsAthlete(athleteId: string, trainerId?: string) {
    const rows = await this.prisma.trainerCheckIn.findMany({
      where: {
        athleteId,
        ...(trainerId ? { trainerId } : {}),
      },
      orderBy: { createdAt: 'desc' },
      take: 50,
      include: { athlete: { select: identitySelect } },
    });
    return rows.map((r) => this.serializeCheckIn(r));
  }

  async reviewCheckIn(trainerId: string, checkInId: string, dto: ReviewCheckInDto) {
    await this.assertTrainer(trainerId);
    const existing = await this.prisma.trainerCheckIn.findFirst({
      where: { id: checkInId, trainerId },
    });
    if (!existing) throw new NotFoundException('چک‌این یافت نشد');
    const nextStatus = dto.status || 'reviewed';
    const saved = await this.prisma.trainerCheckIn.update({
      where: { id: checkInId },
      data: {
        status: nextStatus,
        trainerFeedback: dto.trainerFeedback?.trim() ?? existing.trainerFeedback,
        reviewedAt: nextStatus === 'reviewed' ? new Date() : null,
      },
      include: { athlete: { select: identitySelect } },
    });
    this.events.user(existing.athleteId, 'trainer_changed', { refresh: true });
    return this.serializeCheckIn(saved);
  }

  // ── Reusable Program Templates ─────────────────────────────────────────────

  async getTemplates(trainerId: string, kind?: string) {
    await this.assertTrainer(trainerId);
    const rows = await this.prisma.trainerProgramTemplate.findMany({
      where: {
        trainerId,
        ...(kind && ['workout', 'meal'].includes(kind) ? { kind } : {}),
      },
      orderBy: { updatedAt: 'desc' },
      take: 200,
    });
    return rows.map((t) => this.serializeTemplate(t));
  }

  async createTemplate(trainerId: string, dto: CreateProgramTemplateDto) {
    await this.assertTrainer(trainerId);
    if (JSON.stringify(dto.payload).length > 100000) {
      throw new BadRequestException('حجم قالب بیش از حد مجاز است');
    }
    const saved = await this.prisma.trainerProgramTemplate.create({
      data: {
        trainerId,
        kind: dto.kind,
        title: dto.title.trim(),
        description: dto.description?.trim() || null,
        goalTag: dto.goalTag?.trim() || null,
        levelTag: dto.levelTag?.trim() || null,
        durationWeeks: dto.durationWeeks ?? 4,
        payload: dto.payload as any,
      },
    });
    return this.serializeTemplate(saved);
  }

  async updateTemplate(trainerId: string, templateId: string, dto: UpdateProgramTemplateDto) {
    await this.assertTrainer(trainerId);
    const existing = await this.prisma.trainerProgramTemplate.findFirst({
      where: { id: templateId, trainerId },
    });
    if (!existing) throw new NotFoundException('قالب یافت نشد');
    if (dto.payload && JSON.stringify(dto.payload).length > 100000) {
      throw new BadRequestException('حجم قالب بیش از حد مجاز است');
    }
    const saved = await this.prisma.trainerProgramTemplate.update({
      where: { id: templateId },
      data: {
        ...(dto.title !== undefined ? { title: dto.title.trim() } : {}),
        ...(dto.description !== undefined ? { description: dto.description.trim() } : {}),
        ...(dto.goalTag !== undefined ? { goalTag: dto.goalTag.trim() } : {}),
        ...(dto.levelTag !== undefined ? { levelTag: dto.levelTag.trim() } : {}),
        ...(dto.durationWeeks !== undefined ? { durationWeeks: dto.durationWeeks } : {}),
        ...(dto.payload !== undefined ? { payload: dto.payload as any } : {}),
      },
    });
    return this.serializeTemplate(saved);
  }

  async deleteTemplate(trainerId: string, templateId: string) {
    await this.assertTrainer(trainerId);
    const existing = await this.prisma.trainerProgramTemplate.findFirst({
      where: { id: templateId, trainerId },
    });
    if (!existing) throw new NotFoundException('قالب یافت نشد');
    await this.prisma.trainerProgramTemplate.delete({ where: { id: templateId } });
    return { id: templateId, deleted: true };
  }

  async assignTemplate(
    trainerId: string,
    templateId: string,
    dto: AssignProgramTemplateDto,
  ) {
    await this.assertTrainer(trainerId);
    await this.assertClientRelation(trainerId, dto.athleteId, false);
    const template = await this.prisma.trainerProgramTemplate.findFirst({
      where: { id: templateId, trainerId },
    });
    if (!template) throw new NotFoundException('قالب یافت نشد');

    const now = new Date();
    const endDate = new Date(now.getTime() + template.durationWeeks * 7 * DAY_MS);
    const title = dto.customTitle?.trim() || template.title;
    const payloadObj = this.toJsonObject(template.payload);

    const assigned = await this.prisma.$transaction(async (tx) => {
      await tx.trainerProgramTemplate.update({
        where: { id: template.id },
        data: { usageCount: { increment: 1 } },
      });

      const linkPurchase = async (createdProgramId: string) => {
        if (!dto.subscriptionId) return;
        const purchase = await tx.trainerPurchase.findFirst({
          where: {
            id: dto.subscriptionId,
            trainerId,
            userId: dto.athleteId,
            status: 'paid',
          },
        });
        if (!purchase) return;
        const editableUntil = new Date(now.getTime() + (purchase.editWindowDays || 3) * DAY_MS);
        const releaseAt = new Date(now.getTime() + (purchase.holdDays || 7) * DAY_MS);
        await tx.trainerPurchase.update({
          where: { id: purchase.id },
          data: {
            programId: createdProgramId,
            programStatus: 'sent',
            programSentAt: now,
            editableUntil,
            releaseAt,
            escrowStatus: purchase.escrowStatus === 'in_platform' ? 'hold' : purchase.escrowStatus,
          },
        });
      };

      if (template.kind === 'workout') {
        const rawSessions = Array.isArray(payloadObj.sessions)
          ? payloadObj.sessions
          : Array.isArray((payloadObj.data as any)?.sessions)
            ? (payloadObj.data as any).sessions
            : [];
        const created = await tx.workoutProgram.create({
          data: {
            title,
            description: template.description,
            trainerId,
            athleteId: dto.athleteId,
            startDate: now,
            endDate,
            isActive: true,
            clientDocument: {
              ...payloadObj,
              data: {
                sessions: rawSessions,
                ...(payloadObj.notes ? { notes: payloadObj.notes } : {}),
              },
              sessions: rawSessions,
              program_name: title,
              trainer_id: trainerId,
              user_id: dto.athleteId,
              source_template_id: template.id,
              sent_at: now.toISOString(),
              editable_until: new Date(now.getTime() + 3 * 86400 * 1000).toISOString(),
              expiry_date: endDate.toISOString(),
              is_deleted: false,
            },
          },
        });
        await linkPurchase(created.id);
        return { kind: 'workout', id: created.id, title: created.title, fulfilledSubscriptionId: dto.subscriptionId || null };
      }

      const rawDays = Array.isArray(payloadObj.days)
        ? payloadObj.days
        : Array.isArray((payloadObj.data as any)?.days)
          ? (payloadObj.data as any).days
          : [];
      const created = await tx.mealPlan.create({
        data: {
          title,
          trainerId,
          athleteId: dto.athleteId,
          startDate: now,
          endDate,
          isActive: true,
          targetCalories: Number(payloadObj.target_calories || 0) || null,
          targetProtein: Number(payloadObj.target_protein || 0) || null,
          targetCarbs: Number(payloadObj.target_carbs || 0) || null,
          targetFat: Number(payloadObj.target_fat || 0) || null,
          clientDocument: {
            ...payloadObj,
            data: {
              days: rawDays,
              ...(payloadObj.notes ? { notes: payloadObj.notes } : {}),
            },
            days: rawDays,
            plan_name: title,
            trainer_id: trainerId,
            user_id: dto.athleteId,
            source_template_id: template.id,
            sent_at: now.toISOString(),
            expiry_date: endDate.toISOString(),
            is_deleted: false,
          },
        },
      });
      await linkPurchase(created.id);
      return { kind: 'meal', id: created.id, title: created.title, fulfilledSubscriptionId: dto.subscriptionId || null };
    });

    this.events.user(dto.athleteId, 'trainer_changed', { refresh: true });
    return assigned;
  }

  // ── Financial Ledger & Reputation ──────────────────────────────────────────

  async getLedger(trainerId: string, limit = 50, offset = 0) {
    await this.assertTrainer(trainerId);
    const safeLimit = Math.min(200, Math.max(1, Number(limit) || 50));
    const safeOffset = Math.max(0, Number(offset) || 0);

    const [total, entries, account] = await Promise.all([
      this.prisma.trainerLedgerEntry.count({ where: { trainerId } }),
      this.prisma.trainerLedgerEntry.findMany({
        where: { trainerId },
        orderBy: { createdAt: 'desc' },
        skip: safeOffset,
        take: safeLimit,
      }),
      this.prisma.trainerFinanceAccount.findUnique({ where: { userId: trainerId } }),
    ]);

    return {
      total,
      balance_rial: Number(account?.balanceRial || 0),
      reserved_rial: Number(account?.reservedRial || 0),
      is_frozen: account?.isFrozen ?? false,
      items: entries.map((e) => ({
        id: e.id,
        type: e.type,
        amount_rial: Number(e.amountRial),
        balance_before_rial: Number(e.balanceBeforeRial),
        balance_after_rial: Number(e.balanceAfterRial),
        reference: e.reference,
        metadata: e.metadata,
        created_at: e.createdAt,
      })),
    };
  }

  async getMyReviews(trainerId: string) {
    const actor = await this.assertTrainer(trainerId);
    if (!actor.trainerDetail) {
      return {
        average_rating: 0,
        reviews_count: 0,
        distribution: { '5': 0, '4': 0, '3': 0, '2': 0, '1': 0 },
        items: [],
      };
    }

    const reviews = await this.prisma.trainerReview.findMany({
      where: { trainerDetailId: actor.trainerDetail.id },
      include: { athlete: { select: identitySelect } },
      orderBy: { createdAt: 'desc' },
      take: 100,
    });

    const distribution: Record<string, number> = { '5': 0, '4': 0, '3': 0, '2': 0, '1': 0 };
    for (const r of reviews) {
      const key = String(Math.min(5, Math.max(1, r.rating)));
      distribution[key] = (distribution[key] || 0) + 1;
    }

    return {
      average_rating: reviews.length ? Number(actor.trainerDetail.score.toFixed(2)) : 0,
      reviews_count: reviews.length,
      distribution,
      items: reviews.map((r) => ({
        id: r.id,
        rating: r.rating,
        comment: r.comment,
        created_at: r.createdAt,
        athlete: identityRow(r.athlete),
      })),
    };
  }

  /**
   * Zero-N+1 Unified Orders & Requests Desk.
   */
  async getOrdersDesk(trainerId: string, filter = 'all') {
    await this.assertTrainer(trainerId);
    const now = new Date();

    const [purchases, pendingRelations, workoutPrograms, mealPlans] = await Promise.all([
      this.prisma.trainerPurchase.findMany({
        where: { trainerId, order: { status: 'completed' } },
        include: { user: { select: identitySelect } },
        orderBy: { createdAt: 'desc' },
        take: 250,
      }),
      this.prisma.trainerClientRelation.findMany({
        where: { trainerId, status: 'PENDING' },
        include: { athlete: { select: identitySelect } },
        orderBy: { createdAt: 'desc' },
        take: 100,
      }),
      this.prisma.workoutProgram.findMany({
        where: { trainerId },
        select: { id: true, athleteId: true, title: true, createdAt: true, clientDocument: true },
        orderBy: { createdAt: 'desc' },
        take: 300,
      }),
      this.prisma.mealPlan.findMany({
        where: { trainerId },
        select: { id: true, athleteId: true, title: true, createdAt: true, clientDocument: true },
        orderBy: { createdAt: 'desc' },
        take: 300,
      }),
    ]);

    const workoutsBySub = new Map<string, string>();
    const latestWorkoutByAthlete = new Map<string, string>();
    for (const w of workoutPrograms) {
      const doc = this.toJsonObject(w.clientDocument);
      if (doc.is_deleted === true) continue;
      if (doc.subscription_id && !workoutsBySub.has(String(doc.subscription_id))) {
        workoutsBySub.set(String(doc.subscription_id), w.id);
      }
      if (!latestWorkoutByAthlete.has(w.athleteId)) {
        latestWorkoutByAthlete.set(w.athleteId, w.id);
      }
    }

    const mealsBySub = new Map<string, string>();
    const latestMealByAthlete = new Map<string, string>();
    for (const m of mealPlans) {
      const doc = this.toJsonObject(m.clientDocument);
      if (doc.is_deleted === true) continue;
      if (doc.subscription_id && !mealsBySub.has(String(doc.subscription_id))) {
        mealsBySub.set(String(doc.subscription_id), m.id);
      }
      if (!latestMealByAthlete.has(m.athleteId)) {
        latestMealByAthlete.set(m.athleteId, m.id);
      }
    }

    const orders = purchases.map((p) => {
      const waitDays = Math.max(0, this.daysBetween(p.createdAt, now));
      const isDelayed =
        ['not_started', 'in_progress', 'delayed'].includes(p.programStatus) &&
        (p.programStatus === 'delayed' || waitDays >= 3);
      const canEdit =
        !p.programSentAt ||
        (p.editableUntil != null && p.editableUntil > now);
      const editHoursLeft =
        p.programSentAt && p.editableUntil && p.editableUntil > now
          ? Math.max(1, Math.ceil((p.editableUntil.getTime() - now.getTime()) / (60 * 60 * 1000)))
          : 0;
      const daysToExpiry =
        p.expiryDate > now ? Math.max(1, this.daysBetween(now, p.expiryDate)) : 0;

      const workoutProgramId =
        p.serviceType === 'training' || p.serviceType === 'package'
          ? workoutsBySub.get(p.id) || (p.programId && p.serviceType === 'training' ? p.programId : null) || latestWorkoutByAthlete.get(p.userId) || null
          : null;
      const mealPlanId =
        p.serviceType === 'diet' || p.serviceType === 'package'
          ? mealsBySub.get(p.id) || (p.programId && p.serviceType === 'diet' ? p.programId : null) || latestMealByAthlete.get(p.userId) || null
          : null;

      return {
        id: p.id,
        user_id: p.userId,
        trainer_id: p.trainerId,
        athlete: identityRow(p.user),
        service_type: p.serviceType,
        status: p.status,
        program_status: p.programStatus,
        escrow_status: p.escrowStatus,
        amount_rial: p.amountRial,
        trainer_amount_rial: p.trainerAmountRial,
        wait_days: waitDays,
        is_delayed: isDelayed,
        can_edit: canEdit,
        edit_hours_left: editHoursLeft,
        days_to_expiry: daysToExpiry,
        workout_program_id: workoutProgramId,
        meal_plan_id: mealPlanId,
        created_at: p.createdAt,
        expiry_date: p.expiryDate,
        program_sent_at: p.programSentAt,
        editable_until: p.editableUntil,
        first_usage_at: p.firstUsageAt,
      };
    });

    const normalizedFilter = filter.toLowerCase();
    const filteredOrders = orders.filter((o) => {
      if (normalizedFilter === 'urgent') return o.is_delayed;
      if (normalizedFilter === 'pending') {
        return ['not_started', 'in_progress', 'delayed'].includes(o.program_status);
      }
      if (normalizedFilter === 'editable') return Boolean(o.program_sent_at) && o.can_edit;
      if (normalizedFilter === 'completed') return o.program_status === 'completed';
      return true;
    });

    return {
      counts: {
        all: orders.length,
        urgent: orders.filter((o) => o.is_delayed).length,
        pending: orders.filter((o) =>
          ['not_started', 'in_progress', 'delayed'].includes(o.program_status),
        ).length,
        editable: orders.filter((o) => Boolean(o.program_sent_at) && o.can_edit).length,
        completed: orders.filter((o) => o.program_status === 'completed').length,
        client_requests: pendingRelations.length,
      },
      orders: filteredOrders,
      client_requests: pendingRelations.map((r) => ({
        id: r.id,
        athlete: identityRow(r.athlete),
        created_at: r.createdAt,
      })),
    };
  }
}
