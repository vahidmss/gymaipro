import { ForbiddenException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';

export async function assertCanAssignProgram(prisma: Pick<PrismaService, 'user' | 'trainerClientRelation'>, creatorId: string, athleteId: string) {
  if (creatorId === athleteId) return;
  const creator = await prisma.user.findUnique({ where: { id: creatorId } });
  const relation = await prisma.trainerClientRelation.findUnique({
    where: { trainerId_athleteId: { trainerId: creatorId, athleteId } },
  });
  if (creator?.role !== 'TRAINER' || creator.isSystem || relation?.status !== 'ACCEPTED') {
    throw new ForbiddenException('ارتباط مربی و ورزشکار تایید نشده است');
  }
}
