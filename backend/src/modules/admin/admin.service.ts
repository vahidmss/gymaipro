import { TrainerDataService } from '../client/trainer-data.service';
import { BadRequestException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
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
      take: 200,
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

  async toggleBanUser(userId: string, actor: string) {
    return this.prisma.$transaction(async tx => {
    const admin = await tx.user.findUnique({ where: { id: actor } });
    if (!admin || admin.role !== 'ADMIN' || !admin.isActive || admin.isBanned) throw new ForbiddenException();
    await tx.$queryRaw`SELECT id FROM users WHERE id = ${userId} FOR UPDATE`;
    const user = await tx.user.findUnique({ where: { id: userId } });
    if (!user) throw new NotFoundException('کاربر یافت نشد');
    if (userId === actor || user.isSystem) throw new ForbiddenException('مسدودسازی این حساب مجاز نیست');
    const nextBanned = !user.isBanned;
    if (nextBanned && user.role === Role.ADMIN) {
      const otherActiveAdmins = await tx.user.count({
        where: { role: Role.ADMIN, isActive: true, isBanned: false, isSystem: false, NOT: { id: userId } },
      });
      if (otherActiveAdmins < 1) {
        throw new ForbiddenException('امکان مسدودسازی آخرین ادمین فعال سامانه وجود ندارد');
      }
    }

    const updated = await tx.user.update({
      where: { id: userId },
      data: { isBanned: nextBanned, ...(nextBanned ? { isActive: false } : {}) },
    });

    if (updated.isBanned) {
      await tx.clientDocument.deleteMany({
        where: { userId, kind: 'auth_refresh_session' },
      });
    }

    await tx.financeAudit.create({ data: { actorId: actor, userId, action: 'admin_user_ban', entityId: userId, data: { is_banned: updated.isBanned } } });

    return { id: updated.id, isBanned: updated.isBanned };
    });
  }
}
