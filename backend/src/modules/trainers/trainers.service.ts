import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { RelationStatus, Role } from '@prisma/client';
import { PrismaService } from '../../prisma/prisma.service';
import { SmsService } from '../sms/sms.service';
import { AddCertificateDto, TrainerReviewDto, UpdateTrainerProfileDto } from './dto/trainers.dto';

@Injectable()
export class TrainersService {
  constructor(
    private prisma: PrismaService,
    private smsService: SmsService,
  ) {}

  /**
   * Get list of trainers ranked by comprehensive formula.
   */
  async getRankedTrainers(filters: {
    specialization?: string;
    search?: string;
    sortBy?: 'rank' | 'score' | 'experience' | 'price_low' | 'price_high';
    page?: number;
    limit?: number;
  }) {
    const page = Math.max(1, Number(filters.page) || 1);
    const limit = Math.min(50, Math.max(1, Number(filters.limit) || 20));
    const skip = (page - 1) * limit;

    const where: any = {
      user: {
        role: Role.TRAINER,
        isActive: true,
        isBanned: false,
      },
    };

    if (filters.specialization) {
      where.specializations = { contains: filters.specialization, mode: 'insensitive' };
    }
    if (filters.search) {
      where.OR = [
        { user: { username: { contains: filters.search, mode: 'insensitive' } } },
        { user: { profile: { displayName: { contains: filters.search, mode: 'insensitive' } } } },
        { bio: { contains: filters.search, mode: 'insensitive' } },
      ];
    }

    const [total, items] = await Promise.all([
      this.prisma.trainerDetail.count({ where }),
      this.prisma.trainerDetail.findMany({
        where,
        include: {
          user: {
            select: {
              id: true,
              username: true,
              profile: true,
            },
          },
          certificates: {
            where: { isApproved: true },
          },
        },
        skip,
        take: limit,
      }),
    ]);

    // Calculate smart ranking score
    const ranked = items.map((trainer) => {
      const ratingScore = (trainer.score || 5.0) * 0.4; // max 2.0
      const expScore = Math.min(trainer.experienceYears || 0, 15) / 15 * 1.5; // max 1.5
      const clientScore = Math.min(trainer.activeClientsCount || 0, 30) / 30 * 1.5; // max 1.5
      const verifiedBonus = trainer.isVerified ? 1.0 : 0.0;
      const rankScore = Number((ratingScore + expScore + clientScore + verifiedBonus).toFixed(2));

      return {
        ...trainer,
        rankScore,
      };
    });

    // Sort
    if (filters.sortBy === 'price_low') {
      ranked.sort((a, b) => a.monthlyFee - b.monthlyFee);
    } else if (filters.sortBy === 'price_high') {
      ranked.sort((a, b) => b.monthlyFee - a.monthlyFee);
    } else if (filters.sortBy === 'experience') {
      ranked.sort((a, b) => b.experienceYears - a.experienceYears);
    } else {
      ranked.sort((a, b) => b.rankScore - a.rankScore);
    }

    return {
      total,
      page,
      limit,
      totalPages: Math.ceil(total / limit),
      items: ranked,
    };
  }

  /**
   * Get single trainer full detail.
   */
  async getTrainerDetail(trainerUserId: string) {
    const trainer = await this.prisma.trainerDetail.findFirst({
      where: { userId: trainerUserId },
      include: {
        user: {
          select: {
            id: true,
            username: true,
            profile: true,
          },
        },
        certificates: true,
        reviews: {
          include: {
            athlete: {
              select: {
                id: true,
                username: true,
                profile: { select: { displayName: true, avatarUrl: true } },
              },
            },
          },
          orderBy: { createdAt: 'desc' },
          take: 20,
        },
      },
    });

    if (!trainer) {
      throw new NotFoundException('مربی یافت نشد');
    }

    return trainer;
  }

  /**
   * Update trainer profile and fees.
   */
  async updateTrainerProfile(userId: string, dto: UpdateTrainerProfileDto) {
    let detail = await this.prisma.trainerDetail.findUnique({
      where: { userId },
    });

    if (!detail) {
      detail = await this.prisma.trainerDetail.create({
        data: { userId, ...dto },
      });
    } else {
      detail = await this.prisma.trainerDetail.update({
        where: { userId },
        data: dto,
      });
    }

    return detail;
  }

  /**
   * Add certificate for trainer.
   */
  async addCertificate(userId: string, dto: AddCertificateDto) {
    const trainer = await this.prisma.trainerDetail.findUnique({
      where: { userId },
    });
    if (!trainer) {
      throw new BadRequestException('حساب کاربری مربی یافت نشد');
    }

    return this.prisma.trainerCertificate.create({
      data: {
        trainerDetailId: trainer.id,
        title: dto.title,
        organization: dto.organization,
        issuedYear: dto.issuedYear,
        fileUrl: dto.fileUrl,
        isApproved: false, // Pending admin approval
      },
    });
  }

  /**
   * Send coaching request from athlete to trainer.
   */
  async requestTrainer(athleteId: string, trainerUserId: string) {
    if (athleteId === trainerUserId) {
      throw new BadRequestException('امکان ارسال درخواست به خودتان وجود ندارد');
    }

    const trainerUser = await this.prisma.user.findUnique({
      where: { id: trainerUserId },
      include: { profile: true },
    });
    if (!trainerUser || trainerUser.role !== Role.TRAINER) {
      throw new NotFoundException('مربی یافت نشد');
    }

    const relation = await this.prisma.trainerClientRelation.upsert({
      where: {
        trainerId_athleteId: {
          trainerId: trainerUserId,
          athleteId,
        },
      },
      create: {
        trainerId: trainerUserId,
        athleteId,
        status: RelationStatus.PENDING,
      },
      update: {
        status: RelationStatus.PENDING,
      },
    });

    // Create Notification
    await this.prisma.notification.create({
      data: {
        userId: trainerUserId,
        title: 'درخواست شاگرد جدید',
        body: 'شما یک درخواست مربیگری جدید از سمت ورزشکار دریافت کردید.',
        type: 'TRAINER_REQUEST',
        data: { athleteId },
      },
    });

    // Notify trainer via SMS
    const trainerName = trainerUser.profile?.displayName || trainerUser.username || 'مربی';
    await this.smsService.notifyTrainerOfRequest(trainerUser.phone, trainerName);

    return relation;
  }

  /**
   * Respond to athlete request (ACCEPT or REJECT).
   */
  async respondToRequest(trainerId: string, athleteId: string, status: 'ACCEPTED' | 'REJECTED') {
    const relation = await this.prisma.trainerClientRelation.findUnique({
      where: {
        trainerId_athleteId: { trainerId, athleteId },
      },
    });

    if (!relation) {
      throw new NotFoundException('درخواستی یافت نشد');
    }

    const updated = await this.prisma.trainerClientRelation.update({
      where: { id: relation.id },
      data: {
        status: status === 'ACCEPTED' ? RelationStatus.ACCEPTED : RelationStatus.REJECTED,
        startDate: status === 'ACCEPTED' ? new Date() : null,
      },
    });

    // Update trainer active client count
    const activeCount = await this.prisma.trainerClientRelation.count({
      where: { trainerId, status: RelationStatus.ACCEPTED },
    });

    await this.prisma.trainerDetail.updateMany({
      where: { userId: trainerId },
      data: { activeClientsCount: activeCount },
    });

    // Notify athlete
    await this.prisma.notification.create({
      data: {
        userId: athleteId,
        title: status === 'ACCEPTED' ? 'درخواست مربیگری تایید شد' : 'درخواست مربیگری رد شد',
        body:
          status === 'ACCEPTED'
            ? 'مربی درخواست شما را پذیرفت و هم‌اکنون می‌توانید چت کرده و برنامه دریافت کنید.'
            : 'متاسفانه مربی در حال حاضر امکان پذیرش شاگرد جدید ندارد.',
        type: 'TRAINER_RESPONSE',
        data: { trainerId, status },
      },
    });

    return updated;
  }

  /**
   * Get list of athlete's active and past trainers.
   */
  async getMyTrainers(athleteId: string) {
    return this.prisma.trainerClientRelation.findMany({
      where: { athleteId },
      include: {
        trainer: {
          select: {
            id: true,
            username: true,
            profile: true,
            trainerDetail: true,
          },
        },
      },
      orderBy: { updatedAt: 'desc' },
    });
  }

  /**
   * Get list of trainer's clients and requests.
   */
  async getMyClients(trainerId: string) {
    return this.prisma.trainerClientRelation.findMany({
      where: { trainerId },
      include: {
        athlete: {
          select: {
            id: true,
            username: true,
            profile: true,
            physicalMetrics: {
              orderBy: { recordedAt: 'desc' },
              take: 1,
            },
          },
        },
      },
      orderBy: { updatedAt: 'desc' },
    });
  }

  /**
   * Write review & rating for trainer.
   */
  async reviewTrainer(athleteId: string, trainerUserId: string, dto: TrainerReviewDto) {
    const trainerDetail = await this.prisma.trainerDetail.findUnique({
      where: { userId: trainerUserId },
    });

    if (!trainerDetail) {
      throw new NotFoundException('اطلاعات مربی یافت نشد');
    }

    const review = await this.prisma.trainerReview.create({
      data: {
        trainerDetailId: trainerDetail.id,
        athleteId,
        rating: dto.rating,
        comment: dto.comment,
      },
    });

    // Recalculate average rating
    const aggregate = await this.prisma.trainerReview.aggregate({
      where: { trainerDetailId: trainerDetail.id },
      _avg: { rating: true },
      _count: { rating: true },
    });

    await this.prisma.trainerDetail.update({
      where: { id: trainerDetail.id },
      data: {
        score: Number((aggregate._avg.rating || 5.0).toFixed(1)),
        reviewsCount: aggregate._count.rating || 0,
      },
    });

    return review;
  }
}
