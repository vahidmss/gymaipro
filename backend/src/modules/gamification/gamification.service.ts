import { Injectable } from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service';

@Injectable()
export class GamificationService {
  constructor(private prisma: PrismaService) {}

  /**
   * Get leaderboard of athletes ranked by points.
   */
  async getLeaderboard(limit = 50) {
    const profiles = await this.prisma.profile.findMany({
      where: {
        isPublicProfile: true,
        user: { isActive: true, isBanned: false },
      },
      select: {
        id: true,
        displayName: true,
        avatarUrl: true,
        points: true,
        league: true,
        streakDays: true,
        user: { select: { username: true } },
      },
      orderBy: { points: 'desc' },
      take: limit,
    });

    return profiles.map((p, index) => ({
      rank: index + 1,
      displayName: p.displayName || p.user.username,
      username: p.user.username,
      avatarUrl: p.avatarUrl,
      points: p.points,
      league: p.league,
      streakDays: p.streakDays,
    }));
  }

  /**
   * Get all achievements and progress of current user.
   */
  async getMyAchievements(userId: string) {
    const achievements = await this.prisma.achievement.findMany();
    const userUnlocked = await this.prisma.userAchievement.findMany({
      where: { userId },
    });

    const userMap = new Map(userUnlocked.map((u) => [u.achievementId, u]));

    return achievements.map((ach) => {
      const userProgress = userMap.get(ach.id);
      return {
        ...ach,
        progress: userProgress?.progress || 0,
        isUnlocked: userProgress?.isUnlocked || false,
        unlockedAt: userProgress?.unlockedAt || null,
      };
    });
  }
}
