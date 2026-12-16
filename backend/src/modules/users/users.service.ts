import { Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service';
import { RecordWeightDto, UpdateProfileDto } from './dto/users.dto';

@Injectable()
export class UsersService {
  constructor(private prisma: PrismaService) {}

  /**
   * Get full profile of current logged-in user.
   */
  async getMe(userId: string) {
    const user = await this.prisma.user.findUnique({
      where: { id: userId },
      include: {
        profile: true,
        wallet: true,
        trainerDetail: {
          include: {
            certificates: true,
          },
        },
      },
    });

    if (!user) {
      throw new NotFoundException('کاربر یافت نشد');
    }

    return user;
  }

  /**
   * Update profile.
   */
  async updateProfile(userId: string, dto: UpdateProfileDto) {
    const updated = await this.prisma.profile.update({
      where: { userId },
      data: {
        ...dto,
        birthDate: dto.birthDate ? new Date(dto.birthDate) : undefined,
      },
    });

    return updated;
  }

  /**
   * Record weight & physical metric with automatic BMI, BMR, TDEE calculation.
   */
  async recordWeight(userId: string, dto: RecordWeightDto) {
    const profile = await this.prisma.profile.findUnique({
      where: { userId },
    });

    const height = dto.height || profile?.height || 175; // cm
    const weight = dto.weight; // kg
    const heightInMeters = height / 100;

    // BMI Calculation
    const bmi = Number((weight / (heightInMeters * heightInMeters)).toFixed(1));

    // Age calculation
    let age = 25;
    if (profile?.birthDate) {
      const birth = new Date(profile.birthDate);
      age = Math.floor((Date.now() - birth.getTime()) / (365.25 * 24 * 60 * 60 * 1000));
    }

    // BMR (Mifflin-St Jeor formula)
    const isMale = profile?.gender !== 'FEMALE';
    let bmr = 10 * weight + 6.25 * height - 5 * age + (isMale ? 5 : -161);
    bmr = Math.round(bmr);

    // TDEE based on activity level
    const activityMultipliers: Record<string, number> = {
      sedentary: 1.2,
      lightly_active: 1.375,
      moderately_active: 1.55,
      very_active: 1.725,
      extra_active: 1.9,
    };
    const multiplier = activityMultipliers[profile?.activityLevel || 'moderately_active'] || 1.375;
    const tdee = Math.round(bmr * multiplier);

    // Save metric
    const metric = await this.prisma.physicalMetric.create({
      data: {
        userId,
        weight,
        height,
        bodyFat: dto.bodyFat,
        bmi,
        bmr,
        tdee,
      },
    });

    // Update weight on profile
    await this.prisma.profile.update({
      where: { userId },
      data: {
        weight,
        height,
      },
    });

    return metric;
  }

  /**
   * Get weight progression history.
   */
  async getWeightHistory(userId: string) {
    return this.prisma.physicalMetric.findMany({
      where: { userId },
      orderBy: { recordedAt: 'asc' },
      take: 60,
    });
  }

  /**
   * Search users by username or display name.
   */
  async searchUsers(query: string, currentUserId: string) {
    if (!query || query.trim().length === 0) return [];

    return this.prisma.user.findMany({
      where: {
        id: { not: currentUserId },
        isActive: true,
        isBanned: false,
        isSystem: false,
        profile: { isPublicProfile: true },
        blocksInitiated: { none: { blockedId: currentUserId } },
        blocksReceived: { none: { blockerId: currentUserId } },
        OR: [
          { username: { contains: query, mode: 'insensitive' } },
          { profile: { displayName: { contains: query, mode: 'insensitive' } } },
        ],
      },
      select: {
        id: true,
        username: true,
        role: true,
        profile: {
          select: {
            displayName: true,
            avatarUrl: true,
            bio: true,
          },
        },
      },
      take: 20,
    });
  }
}
