import { ApiProperty } from '@nestjs/swagger';
import {
  IsArray,
  IsBoolean,
  IsIn,
  IsInt,
  IsNotEmpty,
  IsNumber,
  IsObject,
  IsOptional,
  IsString,
  Max,
  MaxLength,
  Min,
} from 'class-validator';

export const NOTE_CATEGORIES = [
  'general',
  'injury',
  'goal',
  'nutrition',
  'milestone',
  'reminder',
] as const;

export class CreateClientNoteDto {
  @ApiProperty({ enum: NOTE_CATEGORIES, default: 'general', required: false })
  @IsOptional()
  @IsIn(NOTE_CATEGORIES)
  category?: string;

  @ApiProperty({ example: 'درد خفیف زانوی راست هنگام اسکوات سنگین — جایگزین با لگ پرس سبک' })
  @IsNotEmpty()
  @IsString()
  @MaxLength(4000)
  content: string;

  @ApiProperty({ type: [String], required: false })
  @IsOptional()
  @IsArray()
  @IsString({ each: true })
  tags?: string[];

  @ApiProperty({ required: false, default: false })
  @IsOptional()
  @IsBoolean()
  isPinned?: boolean;
}

export class UpdateClientNoteDto {
  @ApiProperty({ enum: NOTE_CATEGORIES, required: false })
  @IsOptional()
  @IsIn(NOTE_CATEGORIES)
  category?: string;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  @MaxLength(4000)
  content?: string;

  @ApiProperty({ type: [String], required: false })
  @IsOptional()
  @IsArray()
  @IsString({ each: true })
  tags?: string[];

  @ApiProperty({ required: false })
  @IsOptional()
  @IsBoolean()
  isPinned?: boolean;
}

export class CreateCheckInDto {
  @ApiProperty({ example: 78.4, required: false })
  @IsOptional()
  @IsNumber()
  @Min(20)
  @Max(350)
  weightKg?: number;

  @ApiProperty({ example: 4, description: '1..5', required: false })
  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(5)
  sleepQuality?: number;

  @ApiProperty({ example: 4, description: '1..5', required: false })
  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(5)
  energyLevel?: number;

  @ApiProperty({ example: 2, description: '1..5', required: false })
  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(5)
  sorenessLevel?: number;

  @ApiProperty({ example: 85, description: '0..100', required: false })
  @IsOptional()
  @IsInt()
  @Min(0)
  @Max(100)
  adherenceScore?: number;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  @MaxLength(4000)
  notes?: string;

  @ApiProperty({ type: [String], required: false })
  @IsOptional()
  @IsArray()
  @IsString({ each: true })
  photos?: string[];
}

export class ReviewCheckInDto {
  @ApiProperty({ example: 'عالی بود! هفته بعد وزنه‌های حرکت اصلی رو ۵٪ افزایش بده.' })
  @IsOptional()
  @IsString()
  @MaxLength(4000)
  trainerFeedback?: string;

  @ApiProperty({ enum: ['reviewed', 'pending'], default: 'reviewed', required: false })
  @IsOptional()
  @IsIn(['reviewed', 'pending'])
  status?: 'reviewed' | 'pending';
}

export class CreateProgramTemplateDto {
  @ApiProperty({ enum: ['workout', 'meal'], example: 'workout' })
  @IsIn(['workout', 'meal'])
  kind: 'workout' | 'meal';

  @ApiProperty({ example: 'هایپرتروفی ۴ روزه بالاتنه / پایین‌تنه' })
  @IsNotEmpty()
  @IsString()
  @MaxLength(200)
  title: string;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  @MaxLength(3000)
  description?: string;

  @ApiProperty({ example: 'عضله‌سازی', required: false })
  @IsOptional()
  @IsString()
  @MaxLength(80)
  goalTag?: string;

  @ApiProperty({ example: 'متوسط', required: false })
  @IsOptional()
  @IsString()
  @MaxLength(80)
  levelTag?: string;

  @ApiProperty({ example: 4, required: false })
  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(52)
  durationWeeks?: number;

  @ApiProperty({ description: 'JSON payload for days/exercises or meals/macros' })
  @IsObject()
  payload: Record<string, unknown>;
}

export class UpdateProgramTemplateDto {
  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  @MaxLength(200)
  title?: string;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  @MaxLength(3000)
  description?: string;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  @MaxLength(80)
  goalTag?: string;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  @MaxLength(80)
  levelTag?: string;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(52)
  durationWeeks?: number;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsObject()
  payload?: Record<string, unknown>;
}

export class AssignProgramTemplateDto {
  @ApiProperty({ description: 'Target athlete user ID' })
  @IsNotEmpty()
  @IsString()
  athleteId: string;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  @MaxLength(200)
  customTitle?: string;

  @ApiProperty({ required: false, description: 'Optional paid TrainerPurchase ID to link and fulfill' })
  @IsOptional()
  @IsString()
  @MaxLength(100)
  subscriptionId?: string;
}
