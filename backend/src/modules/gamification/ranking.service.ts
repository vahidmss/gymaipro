import { BadRequestException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service';
import { dailyWorkoutItems } from '../../common/daily-log-stats';
import { identityRow, identitySelect } from '../../common/social-access';
import * as fs from 'fs';
import * as path from 'path';

const day = () => new Intl.DateTimeFormat('en-CA', { timeZone: 'Asia/Tehran' }).format(new Date());
const definitions: Array<{code: string; title: string; description: string; target: number; points: number}> = JSON.parse(fs.readFileSync(path.join(__dirname, '../../..', 'prisma/data/achievements.json'), 'utf8'));
const leagues = [['diamond', 6000], ['platinum', 2500], ['gold', 1000], ['silver', 300], ['bronze', 0]] as const;
const cap = (n: any, max: number) => Math.max(0, Math.min(max, Number(n) || 0));
@Injectable()
export class RankingService {
  constructor(private prisma: PrismaService) {}
  async login(userId: string) {
    return this.prisma.$transaction(async tx => {
      await tx.$queryRaw`SELECT id FROM users WHERE id = ${userId} FOR UPDATE`;
      const key = { userId, kind: 'login_streak', key: 'singleton' };
      const previous = await tx.clientDocument.findUnique({ where: { userId_kind_key: key } });
      const old = previous?.data as any || {};
      const today = day();
      const gap = (Date.parse(today) - Date.parse(old.last_login_date || '1970-01-01')) / 86400000;
      const current = gap === 0 ? Number(old.login_streak) || 1 : gap === 1 ? (Number(old.login_streak) || 0) + 1 : 1;
      const data = { login_streak: current, longest_streak: Math.max(current, Number(old.longest_streak) || 0), last_login_date: today };
      await tx.clientDocument.upsert({ where: { userId_kind_key: key }, create: { ...key, data }, update: { data } });
      await tx.profile.updateMany({ where: { userId }, data: { streakDays: current } });
      return data;
    });
  }
  async snapshot(userId: string) {
    const user = await this.prisma.user.findUnique({ where: { id: userId }, select: { ...identitySelect, createdAt: true, profile: true } });
    if (!user) throw new NotFoundException();
    const [workouts, foods, docs, programs, diets, referrals] = await Promise.all([
      this.prisma.workoutDailyLog.findMany({ where: { userId } }),
      this.prisma.foodDailyLog.findMany({ where: { userId } }),
      this.prisma.clientDocument.findMany({ where: { userId, kind: { in: ['login_streak', 'user_activity_tracking', 'article_reads', 'confidential_user_info', 'achievement_unlock'] } } }),
      this.prisma.workoutProgram.count({ where: { athleteId: userId } }),
      this.prisma.mealPlan.count({ where: { athleteId: userId } }),
      this.prisma.clientDocument.count({ where: { kind: 'validated_referrals', data: { path: ['referrer_id'], equals: userId }, user: { isActive: true, isBanned: false, isSystem: false } } }),
    ]);
    const activities = new Map<string, any>();
    const activity = (date: string) => { if (!activities.has(date)) activities.set(date, {}); return activities.get(date); };
    for (const doc of docs.filter(d => d.kind === 'user_activity_tracking')) {
      const d = doc.data as any;
      activity(String(d.activity_date).slice(0, 10)).media = Math.floor(cap(d.article_reading_minutes, 50) / 5) + Math.floor(cap(d.music_listening_minutes, 50) / 10) + Math.floor(cap(d.video_watching_minutes, 50) / 5);
    }
    let totalWorkouts = 0, totalMeals = 0;
    for (const row of workouts) {
      const count = Array.isArray(row.sessions) ? row.sessions.filter(s => dailyWorkoutItems([s]).length > 0).length : 0;
      totalWorkouts += count; activity(row.logDate.toISOString().slice(0, 10)).workouts = count;
    }
    for (const row of foods) {
      const count = Array.isArray(row.meals) ? row.meals.filter((m: any) => Array.isArray(m?.foods) && m.foods.some(f => Number(f.amount) > 0)).length : 0;
      totalMeals += count; activity(row.logDate.toISOString().slice(0, 10)).meals = count;
    }
    const login = (docs.find(d => d.kind === 'login_streak')?.data || {}) as any;
    const gap = (Date.parse(day()) - Date.parse(login.last_login_date || '1970-01-01')) / 86400000;
    const currentStreak = gap <= 1 ? Number(login.login_streak) || 0 : 0, longestStreak = Number(login.longest_streak) || 0;
    let dailyActivitiesScore = 0, activeDays = 0;
    const start = Date.parse(day()) - 29 * 86400000;
    for (const [date, a] of activities) {
      if (Date.parse(date) < start || date > day()) continue;
      const score = cap(a.media, 25) + cap((a.workouts || 0) * 5, 20) + cap((a.meals || 0) * 2, 10) + (a.meals > 0 ? 3 : 0);
      dailyActivitiesScore += score; if (score > 0) activeDays++;
    }
    const membership = Math.max(0, Math.floor((Date.now() - user.createdAt.getTime()) / 86400000));
    const p = user.profile || {} as any;
    const complete = [p.firstName, p.lastName, p.gender, p.birthDate, p.height, p.weight, p.activityLevel, p.fitnessGoal].filter(Boolean).length === 8;
    const metrics: Record<string, number> = { first_login: 1, profile_complete: complete ? 100 : 0, confidential_info: docs.some(d => d.kind === 'confidential_user_info') ? 1 : 0, get_exercise_program: programs, get_diet_program: diets, log_exercise: totalWorkouts, log_diet: totalMeals, log_calorie: totalMeals > 0 ? 1 : 0 };
    const achievements = definitions.map(d => {
      const value = d.code.startsWith('membership_') ? membership : d.code.startsWith('streak_') ? longestStreak : d.code.startsWith('invite_') ? referrals : metrics[d.code] || 0;
      const unlocked = value >= d.target || docs.some(x => x.kind === 'achievement_unlock' && x.key === d.code);
      return { id: d.code, achievement_id: d.code, user_id: userId, title: d.title, current_value: value, target_value: d.target, bonus_points: unlocked ? d.points : 0, unlocked_at: unlocked ? (docs.find(x => x.kind === 'achievement_unlock' && x.key === d.code)?.createdAt || new Date()).toISOString() : null };
    });
    const articlesReadCount = docs.filter(d => d.kind === 'article_reads').length;
    const breakdown = { dailyActivitiesScore, currentStreak, longestStreak, activeDays, totalWorkouts, totalMeals, articlesReadCount,
      currentStreakScore: cap(currentStreak * 10, 500), longestStreakScore: cap(longestStreak * 5, 250), activeDaysScore: cap(activeDays * 5, 150),
      totalWorkoutsScore: cap(Math.floor(totalWorkouts / 10) * 20, 1000), totalMealsScore: cap(Math.floor(totalMeals / 20) * 10, 500), articlesReadScore: cap(articlesReadCount * 5, 300), achievementBonusScore: achievements.reduce((n, a) => n + a.bonus_points, 0) };
    const totalScore = ['dailyActivitiesScore', 'currentStreakScore', 'longestStreakScore', 'activeDaysScore', 'totalWorkoutsScore', 'totalMealsScore', 'articlesReadScore', 'achievementBonusScore'].reduce((n, k) => n + breakdown[k], 0);
    const [league, min] = leagues.find(([, min]) => totalScore >= min)!;
    return { user_id: userId, total_score: totalScore, current_league: league, league_points: totalScore - min, rank_updated_at: new Date().toISOString(), profiles: identityRow(user), breakdown: { totalScore, ...breakdown }, achievements };
  }
  async refresh(userId: string, body: any = {}, q: any = {}) {
    if ((body.user_id && body.user_id !== userId) || (q.user_id && q.user_id !== userId)) throw new ForbiddenException();
    const result = await this.snapshot(userId);
    for (const a of result.achievements.filter(a => a.unlocked_at)) {
      const key = { userId, kind: 'achievement_unlock', key: a.achievement_id };
      await this.prisma.clientDocument.upsert({ where: { userId_kind_key: key }, create: { ...key, data: {} }, update: {} });
    }
    await this.prisma.profile.updateMany({ where: { userId }, data: { points: result.total_score, league: result.current_league } });
    return result;
  }
  async list(userId: string | undefined, q: any = {}) {
    const users = await this.prisma.user.findMany({ where: { role: 'ATHLETE', isActive: true, isBanned: false, isSystem: false,
      OR: [{ profile: { isPublicProfile: true } }, ...(userId ? [{ id: userId }] : [])] }, select: { id: true }, take: 1000, orderBy: { id: 'asc' } });
    const rows = [];
    // Bounded concurrency keeps local PostgreSQL's connection pool available.
    for (let i = 0; i < users.length; i += 8) rows.push(...await Promise.all(users.slice(i, i + 8).map(u => this.snapshot(u.id))));
    rows.sort((a, b) => b.total_score - a.total_score || a.user_id.localeCompare(b.user_id));
    const ranks = new Map<string, number>();
    return rows.map((r, i) => { const rank = (ranks.get(r.current_league) || 0) + 1; ranks.set(r.current_league, rank); const { achievements, breakdown, ...safe } = r; return { ...safe, global_rank: i + 1, league_rank: rank }; })
      .filter(r => (!q.user_id || r.user_id === q.user_id) && (!q.current_league || r.current_league === q.current_league))
      .slice(Math.max(0, Number(q.offset) || 0), Math.max(0, Number(q.offset) || 0) + Math.min(1000, Math.max(1, Number(q.limit) || 100)));
  }
  async score(userId: string, target?: string) {
    if (target && target !== userId) {
      const visible = await this.prisma.user.findFirst({ where: { id: target, isActive: true, isBanned: false, profile: { isPublicProfile: true } } });
      if (!visible) throw new NotFoundException();
    }
    return (target && target !== userId ? await this.snapshot(target) : await this.refresh(userId)).breakdown;
  }
  async achievements(userId: string, q: any = {}, body?: any) {
    if (q.user_id && q.user_id !== userId || body?.user_id && body.user_id !== userId) throw new ForbiddenException();
    const rows = (await this.refresh(userId)).achievements;
    return rows.filter(a => (!q.achievement_id || a.achievement_id === q.achievement_id) && (!q.id || a.id === q.id) && (!q.unlocked_at_not_is || !!a.unlocked_at));
  }
}
