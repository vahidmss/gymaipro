import { TrainerDataService } from '../client/trainer-data.service';
import { identitySelect } from '../../common/social-access';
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
    private compatibility: TrainerDataService,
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

    const orderBy: any[] =
      filters.sortBy === 'price_low'
        ? [{ monthlyFee: 'asc' }, { id: 'asc' }]
        : filters.sortBy === 'price_high'
          ? [{ monthlyFee: 'desc' }, { id: 'asc' }]
          : filters.sortBy === 'experience'
            ? [{ experienceYears: 'desc' }, { score: 'desc' }, { id: 'asc' }]
            : [
                { isVerified: 'desc' },
                { score: 'desc' },
                { experienceYears: 'desc' },
                { activeClientsCount: 'desc' },
                { id: 'asc' },
              ];

    const [total, items] = await Promise.all([
      this.prisma.trainerDetail.count({ where }),
      this.prisma.trainerDetail.findMany({
        where,
        include: {
          user: {
            select: {
              id: true,
              username: true,
              profile: identitySelect.profile,
            },
          },
          certificates: {
            where: { isApproved: true },
          },
        },
        orderBy,
        skip,
        take: limit,
      }),
    ]);

    // Calculate smart ranking score (sorting is already applied consistently at DB level before pagination)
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
            profile: identitySelect.profile,
          },
        },
        certificates: { where: { isApproved: true } },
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
    if (!['TRAINER','ADMIN'].includes((await this.prisma.user.findUniqueOrThrow({ where: { id: userId } })).role)) throw new BadRequestException('Trainer role required');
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
    return this.compatibility.saveCertificate(userId, {
      title: dto.title,
      fileUrl: dto.fileUrl,
      issuing_organization: dto.organization,
      issuedYear: dto.issuedYear,
    });
  }

  /**
   * Send coaching request from athlete to trainer.
   */
  async requestTrainer(athleteId: string, trainerUserId: string) {
    return this.compatibility.request(athleteId, { trainer_id: trainerUserId, status: 'pending' });
  }

  /**
   * Respond to athlete request (ACCEPT or REJECT).
   */
  async respondToRequest(trainerId: string, athleteId: string, status: 'ACCEPTED' | 'REJECTED') {
    return this.compatibility.updateRelation(trainerId, undefined, { status: status === 'ACCEPTED' ? 'active' : status === 'REJECTED' ? 'rejected' : 'invalid' }, { trainer_id: trainerId, client_id: athleteId });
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
            profile: identitySelect.profile,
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
            profile: identitySelect.profile,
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
    return this.compatibility.saveReview(athleteId, { trainer_id: trainerUserId, rating: dto.rating, review: dto.comment });
  }
}
