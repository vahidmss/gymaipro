import { IsArray, IsDateString, IsOptional, IsString, IsUUID } from 'class-validator';

export class DailyLogDto {
  @IsOptional()
  @IsUUID()
  id?: string;

  @IsOptional()
  @IsString()
  user_id?: string;

  @IsOptional()
  @IsDateString({ strict: true })
  log_date?: string;

  @IsOptional()
  @IsArray()
  sessions?: unknown[];

  @IsOptional()
  @IsArray()
  meals?: unknown[];

  @IsOptional()
  @IsArray()
  supplements?: unknown[];
}
