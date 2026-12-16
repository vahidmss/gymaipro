import { dailyWorkoutItems } from '../../common/daily-log-stats';
import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service';
import { assertCanAssignProgram } from '../../common/program-access';
import { identitySelect } from '../../common/social-access';
import { CreateWorkoutLogDto, CreateWorkoutProgramDto, CustomExerciseDto } from './dto/workouts.dto';

@Injectable()
export class WorkoutsService {
  constructor(private prisma: PrismaService) {}

  /**
   * List exercises with optional filtering by mainMuscle, difficulty, equipment, or search query.
   */
  async getExercises(filters: {
    mainMuscle?: string;
    difficulty?: string;
    equipment?: string;
    search?: string;
    page?: number;
    limit?: number;
  }) {
    const page = Math.max(1, Number(filters.page) || 1);
    const limit = Math.min(100, Math.max(1, Number(filters.limit) || 50));
    const skip = (page - 1) * limit;

    const where: any = { isCustom: false };

    if (filters.mainMuscle) {
      where.mainMuscle = { contains: filters.mainMuscle, mode: 'insensitive' };
    }
    if (filters.difficulty) {
      where.difficulty = { contains: filters.difficulty, mode: 'insensitive' };
    }
    if (filters.equipment) {
      where.equipment = { contains: filters.equipment, mode: 'insensitive' };
    }
    if (filters.search) {
      where.OR = [
        { name: { contains: filters.search, mode: 'insensitive' } },
        { aliases: { contains: filters.search, mode: 'insensitive' } },
      ];
    }

    const [total, rawItems] = await Promise.all([
      this.prisma.exercise.count({ where }),
      this.prisma.exercise.findMany({
        where,
        skip,
        take: limit,
        orderBy: { id: 'asc' },
      }),
    ]);
    const items = rawItems.filter((r) => (r.catalogData as Record<string, any> | null)?.is_deleted !== true);

    return {
      total,
      page,
      limit,
      totalPages: Math.ceil(total / limit),
      items,
    };
  }

  /**
   * Get single exercise by ID.
   */
  async getExerciseById(id: number) {
    const exercise = await this.prisma.exercise.findUnique({
      where: { id },
    });
    const isDeleted = (exercise?.catalogData as Record<string, any> | null)?.is_deleted === true;
    if (!exercise || exercise.isCustom || isDeleted) {
      throw new NotFoundException('حرکت تمرینی یافت نشد');
    }
    return exercise;
  }

  /**
   * Create custom exercise.
   */
  async createCustomExercise(userId: string, dto: CustomExerciseDto) {
    return this.prisma.exercise.create({
      data: {
        name: dto.name,
        mainMuscle: dto.mainMuscle,
        difficulty: dto.difficulty || 'مبتدی',
        equipment: dto.equipment,
        shortDescription: dto.shortDescription,
        imageUrl: dto.imageUrl,
        videoUrl: dto.videoUrl,
        isCustom: true,
        createdById: userId,
      },
    });
  }

  /**
   * Create workout program (trainer creates for athlete, or athlete creates for self).
   */
  async createWorkoutProgram(creatorId: string, dto: CreateWorkoutProgramDto) {
    const athleteId = dto.athleteId || creatorId;
    await assertCanAssignProgram(this.prisma, creatorId, athleteId);
    const isTrainer = creatorId !== athleteId;

    return this.prisma.$transaction(async tx => {
      // Deactivate previous active programs if this one is active
      if (dto.isActive !== false) {
        await tx.workoutProgram.updateMany({
          where: { athleteId, isActive: true },
          data: { isActive: false },
        });
      }

      const program = await tx.workoutProgram.create({
        data: {
          title: dto.title,
          description: dto.description,
          trainerId: isTrainer ? creatorId : null,
          athleteId,
          isActive: dto.isActive !== false,
          days: {
            create: dto.days.map((day) => ({
              dayNumber: day.dayNumber,
              title: day.title,
              exercises: {
                create: day.exercises.map((ex, idx) => ({
                  exerciseId: ex.exerciseId,
                  orderIndex: ex.orderIndex ?? idx,
                  sets: ex.sets,
                  reps: ex.reps,
                  suggestedWeight: ex.suggestedWeight,
                  restSeconds: ex.restSeconds ?? 60,
                  notes: ex.notes,
                })),
              },
            })),
          },
        },
        include: {
          days: {
            include: {
              exercises: {
                include: { exercise: true },
              },
            },
          },
        },
      });

      return program;
    });
  }

  /**
   * Get current active workout program for an athlete.
   */
  async getActiveProgram(athleteId: string) {
    const program = await this.prisma.workoutProgram.findFirst({
      where: {
        athleteId,
        isActive: true,
        isExpired: false,
      },
      include: {
        trainer: {
          select: identitySelect,
        },
        days: {
          orderBy: { dayNumber: 'asc' },
          include: {
            exercises: {
              orderBy: { orderIndex: 'asc' },
              include: { exercise: true },
            },
          },
        },
      },
      orderBy: { createdAt: 'desc' },
    });

    return program;
  }

  /**
   * Log completed workout.
   */
  async logWorkout(userId: string, dto: CreateWorkoutLogDto) {
    const date = dto.date ? new Date(dto.date) : new Date();

    const log = await this.prisma.workoutLog.create({
      data: {
        userId,
        workoutProgramId: dto.workoutProgramId,
        date,
        durationMinutes: dto.durationMinutes,
        notes: dto.notes,
        items: {
          create: dto.items.map((item) => ({
            exerciseId: item.exerciseId,
            setNumber: item.setNumber,
            repsDone: item.repsDone,
            weightUsed: item.weightUsed,
            rpe: item.rpe,
          })),
        },
      },
      include: {
        items: {
          include: { exercise: true },
        },
      },
    });

    // Update user streak and points
    const profile = await this.prisma.profile.findUnique({ where: { userId } });
    if (profile) {
      const now = new Date();
      let newStreak = profile.streakDays;
      if (profile.lastActivityDate) {
        const diffHours = (now.getTime() - profile.lastActivityDate.getTime()) / (1000 * 3600);
        if (diffHours >= 20 && diffHours <= 48) {
          newStreak += 1;
        } else if (diffHours > 48) {
          newStreak = 1;
        }
      } else {
        newStreak = 1;
      }

      await this.prisma.profile.update({
        where: { userId },
        data: {
          streakDays: newStreak,
          lastActivityDate: now,
          points: { increment: 20 }, // 20 points per completed workout
        },
      });
    }

    return log;
  }

  /**
   * Get workout logs for user within a date range.
   */
  async getWorkoutLogs(userId: string, startDate?: string, endDate?: string) {
    const where: any = { userId };
    if (startDate || endDate) {
      where.date = {};
      if (startDate) where.date.gte = new Date(startDate);
      if (endDate) where.date.lte = new Date(endDate);
    }

    const normalized = await this.prisma.workoutLog.findMany({
      where,
      include: {
        items: {
          include: { exercise: true },
        },
      },
      orderBy: { date: 'desc' },
      take: 50,
    });
    const daily = await this.prisma.workoutDailyLog.findMany({ where: { userId,
      ...(startDate || endDate ? { logDate: { ...(startDate ? { gte: new Date(startDate) } : {}), ...(endDate ? { lte: new Date(endDate) } : {}) } } : {}) }, orderBy: { logDate: 'desc' }, take: 365 });
    const dates = new Set(daily.map(d => d.logDate.toISOString().slice(0, 10)));
    const rows = daily.map(d => ({ id: d.id, userId, date: d.logDate, source: 'daily', items: dailyWorkoutItems(d.sessions) }));
    const ids = [...new Set(rows.flatMap(d => d.items.map(i => i.exerciseId)))];
    const exercises = await this.prisma.exercise.findMany({ where: { id: { in: ids } } });
    const result = [...normalized.filter(d => !dates.has(d.date.toISOString().slice(0, 10))),
      ...rows.map(d => ({ ...d, items: d.items.map(i => ({ ...i, exercise: exercises.find(e => e.id === i.exerciseId) })) }))];
    return result.sort((a, b) => b.date.getTime() - a.date.getTime()).slice(0, 365);
  }

  /**
   * Calculate Muscle Heatmap aggregate based on last 7 days of logs.
   * Returns fatigue/activation percentage for muscle zones:
   * chest, back, shoulders, triceps, biceps, quads, hamstrings, glutes, abs, calves.
   */
  async getMuscleHeatmap(userId: string) {
    const sevenDaysAgo = new Date(Date.now() - 7 * 24 * 60 * 60 * 1000);

    const logs = await this.getWorkoutLogs(userId, sevenDaysAgo.toISOString().slice(0, 10));

    const muscleLoad: Record<string, number> = {
      chest: 0,
      back: 0,
      shoulders: 0,
      triceps: 0,
      biceps: 0,
      legs: 0,
      abs: 0,
      quads: 0,
      hamstrings: 0,
      glutes: 0,
      calves: 0,
    };

    for (const log of logs) {
      for (const item of log.items) {
        const volume = (item.weightUsed || 1) * item.repsDone;
        const main = item.exercise?.mainMuscle?.toLowerCase();

        if (main && muscleLoad[main] !== undefined) {
          muscleLoad[main] += volume;
        }

        // Targets JSON distribution
        const targets = item.exercise?.muscleTargets as Record<string, number> | null;
        if (targets && typeof targets === 'object') {
          for (const [zone, pct] of Object.entries(targets)) {
            const cleanZone = zone.split('_')[0];
            if (muscleLoad[cleanZone] !== undefined) {
              muscleLoad[cleanZone] += (volume * (Number(pct) || 0)) / 100;
            }
          }
        }
      }
    }

    // Normalize to 0 - 100 percentage
    const maxVal = Math.max(...Object.values(muscleLoad), 1);
    const normalizedHeatmap: Record<string, number> = {};
    for (const [key, val] of Object.entries(muscleLoad)) {
      normalizedHeatmap[key] = Math.min(100, Math.round((val / maxVal) * 100));
    }

    return normalizedHeatmap;
  }
}
