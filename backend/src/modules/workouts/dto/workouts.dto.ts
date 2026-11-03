import { ApiProperty } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import { IsArray, IsBoolean, IsNotEmpty, IsNumber, IsOptional, IsString, ValidateNested } from 'class-validator';

export class CustomExerciseDto {
  @ApiProperty({ example: 'شنا سوئدی با دست موازی' })
  @IsNotEmpty()
  @IsString()
  name: string;

  @ApiProperty({ example: 'chest' })
  @IsNotEmpty()
  @IsString()
  mainMuscle: string;

  @ApiProperty({ example: 'مبتدی', required: false })
  @IsOptional()
  @IsString()
  difficulty?: string;

  @ApiProperty({ example: 'وزن بدن', required: false })
  @IsOptional()
  @IsString()
  equipment?: string;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  shortDescription?: string;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  imageUrl?: string;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  videoUrl?: string;
}

export class ProgramExerciseInputDto {
  @ApiProperty({ example: 1 })
  @IsNumber()
  exerciseId: number;

  @ApiProperty({ example: 0 })
  @IsOptional()
  @IsNumber()
  orderIndex?: number;

  @ApiProperty({ example: 3 })
  @IsNumber()
  sets: number;

  @ApiProperty({ example: '10-12' })
  @IsString()
  reps: string;

  @ApiProperty({ example: 40, required: false })
  @IsOptional()
  @IsNumber()
  suggestedWeight?: number;

  @ApiProperty({ example: 60, required: false })
  @IsOptional()
  @IsNumber()
  restSeconds?: number;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  notes?: string;
}

export class ProgramDayInputDto {
  @ApiProperty({ example: 1 })
  @IsNumber()
  dayNumber: number;

  @ApiProperty({ example: 'روز اول: سینه و جلو بازو' })
  @IsString()
  title: string;

  @ApiProperty({ type: [ProgramExerciseInputDto] })
  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => ProgramExerciseInputDto)
  exercises: ProgramExerciseInputDto[];
}

export class CreateWorkoutProgramDto {
  @ApiProperty({ example: 'برنامه افزایش حجم ۴ روزه' })
  @IsNotEmpty()
  @IsString()
  title: string;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  description?: string;

  @ApiProperty({ description: 'شناسه ورزشکاری که برنامه برای اوست (اختیاری اگر برای خود کاربر باشد)' })
  @IsOptional()
  @IsString()
  athleteId?: string;

  @ApiProperty({ example: true, required: false })
  @IsOptional()
  @IsBoolean()
  isActive?: boolean;

  @ApiProperty({ type: [ProgramDayInputDto] })
  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => ProgramDayInputDto)
  days: ProgramDayInputDto[];
}

export class LogItemInputDto {
  @ApiProperty({ example: 1 })
  @IsNumber()
  exerciseId: number;

  @ApiProperty({ example: 1 })
  @IsNumber()
  setNumber: number;

  @ApiProperty({ example: 12 })
  @IsNumber()
  repsDone: number;

  @ApiProperty({ example: 50 })
  @IsNumber()
  weightUsed: number;

  @ApiProperty({ example: 8, required: false })
  @IsOptional()
  @IsNumber()
  rpe?: number;
}

export class CreateWorkoutLogDto {
  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  workoutProgramId?: string;

  @ApiProperty({ example: '2026-11-03', required: false })
  @IsOptional()
  date?: string;

  @ApiProperty({ example: 60, required: false })
  @IsOptional()
  @IsNumber()
  durationMinutes?: number;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  notes?: string;

  @ApiProperty({ type: [LogItemInputDto] })
  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => LogItemInputDto)
  items: LogItemInputDto[];
}
