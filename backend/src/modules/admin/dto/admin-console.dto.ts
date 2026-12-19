import { ApiProperty } from '@nestjs/swagger';
import {
  ArrayMaxSize,
  ArrayMinSize,
  IsArray,
  IsBoolean,
  IsIn,
  IsNotEmpty,
  IsNumber,
  IsObject,
  IsOptional,
  IsString,
  MaxLength,
  MinLength,
} from 'class-validator';

export class ModerateUserDto {
  @ApiProperty({ enum: ['ATHLETE', 'TRAINER', 'ADMIN', 'GYM_OWNER'], required: false })
  @IsOptional()
  @IsIn(['ATHLETE', 'TRAINER', 'ADMIN', 'GYM_OWNER'])
  role?: 'ATHLETE' | 'TRAINER' | 'ADMIN' | 'GYM_OWNER';

  @ApiProperty({ required: false })
  @IsOptional()
  @IsBoolean()
  isBanned?: boolean;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsBoolean()
  isActive?: boolean;

  @ApiProperty({ example: 'ارسال پیام اسپم در چت عمومی پس از ۲ اخطار' })
  @IsNotEmpty()
  @IsString()
  @MinLength(3)
  @MaxLength(1000)
  reason: string;
}

export class ReviewCustomExerciseDto {
  @ApiProperty({ enum: ['approved', 'rejected'] })
  @IsIn(['approved', 'rejected'])
  decision: 'approved' | 'rejected';

  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  @MaxLength(1000)
  reason?: string;
}

export class ToggleChannelDto {
  @ApiProperty()
  @IsBoolean()
  enabled: boolean;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  @MaxLength(1000)
  reason?: string;
}

export class ModerationReasonDto {
  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  @MaxLength(1000)
  reason?: string;
}

export class TriageCrashDto {
  @ApiProperty({ enum: ['open', 'resolved', 'ignored'] })
  @IsIn(['open', 'resolved', 'ignored'])
  status: 'open' | 'resolved' | 'ignored';

  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  @MaxLength(1000)
  notes?: string;
}

export class UpsertAdminExercisesDto {
  @ApiProperty({ type: [Object] })
  @IsArray()
  @ArrayMinSize(1)
  @ArrayMaxSize(500)
  @IsObject({ each: true })
  items: Record<string, unknown>[];
}

export class RecordClientAuditDto {
  @ApiProperty({ enum: ['users', 'moderation', 'finance', 'pricing', 'comms', 'system'] })
  @IsIn(['users', 'moderation', 'finance', 'pricing', 'comms', 'system'])
  module: string;

  @ApiProperty()
  @IsNotEmpty()
  @IsString()
  @MaxLength(120)
  action: string;

  @ApiProperty({ enum: ['info', 'warning', 'critical'], default: 'info', required: false })
  @IsOptional()
  @IsIn(['info', 'warning', 'critical'])
  severity?: string;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  @MaxLength(80)
  targetType?: string;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  @MaxLength(120)
  targetId?: string;

  @ApiProperty()
  @IsNotEmpty()
  @IsString()
  @MaxLength(500)
  summary: string;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  @MaxLength(1000)
  reason?: string;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsObject()
  beforeState?: Record<string, unknown>;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsObject()
  afterState?: Record<string, unknown>;
}
