import { Injectable, NotFoundException } from '@nestjs/common';
import { Role } from '@prisma/client';
import { PrismaService } from '../../prisma/prisma.service';

@Injectable()
export class AdminService {
  constructor(private prisma: PrismaService) {}

  /**
   * System overall statistics.
   */
  async getDashboardStats() {
    const [totalUsers, athletesCount, trainersCount, activePrograms, totalExercises, totalFoods] =
      await Promise.all([
        this.prisma.user.count(),
        this.prisma.user.count({ where: { role: Role.ATHLETE } }),
        this.prisma.user.count({ where: { role: Role.TRAINER } }),
        this.prisma.workoutProgram.count({ where: { isActive: true } }),
        this.prisma.exercise.count(),
        this.prisma.food.count(),
      ]);

    const pendingCertificatesCount = await this.prisma.trainerCertificate.count({
      where: { isApproved: false },
    });

    return {
      totalUsers,
      athletesCount,
      trainersCount,
      activePrograms,
      totalExercises,
      totalFoods,
      pendingCertificatesCount,
    };
  }

  /**
   * List pending trainer certificates for approval.
   */
  async getPendingCertificates() {
    return this.prisma.trainerCertificate.findMany({
      where: { isApproved: false },
      include: {
        trainerDetail: {
          include: {
            user: { select: { id: true, username: true, phone: true, profile: true } },
          },
        },
      },
      orderBy: { createdAt: 'desc' },
    });
  }

  /**
   * Approve or reject trainer certificate.
   */
  async reviewCertificate(certificateId: string, approve: boolean) {
    const cert = await this.prisma.trainerCertificate.findUnique({
      where: { id: certificateId },
      include: { trainerDetail: true },
    });

    if (!cert) {
      throw new NotFoundException('مدرک یافت نشد');
    }

    if (approve) {
      await this.prisma.trainerCertificate.update({
        where: { id: certificateId },
        data: { isApproved: true },
      });

      // Mark trainer as verified
      await this.prisma.trainerDetail.update({
        where: { id: cert.trainerDetailId },
        data: { isVerified: true },
      });
    } else {
      await this.prisma.trainerCertificate.delete({
        where: { id: certificateId },
      });
    }

    return { success: true, approved: approve };
  }

  /**
   * Ban or unban user.
   */
  async toggleBanUser(userId: string) {
    const user = await this.prisma.user.findUnique({ where: { id: userId } });
    if (!user) throw new NotFoundException('کاربر یافت نشد');

    const updated = await this.prisma.user.update({
      where: { id: userId },
      data: { isBanned: !user.isBanned },
    });

    return { id: updated.id, isBanned: updated.isBanned };
  }
}
