import { TrainerDataService } from '../client/trainer-data.service';
import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { Role } from '@prisma/client';
import { PrismaService } from '../../prisma/prisma.service';

@Injectable()
export class AdminService {
  constructor(private prisma: PrismaService, private trainerData: TrainerDataService) {}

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
  async reviewCertificate(certificateId: string, approve: boolean, actorId: string) {
    if (typeof approve !== 'boolean') throw new BadRequestException('approve');
    await this.trainerData.saveCertificate(actorId, { status: approve ? 'approved' : 'rejected' }, certificateId);
    return { success: true, approved: approve };
  }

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
