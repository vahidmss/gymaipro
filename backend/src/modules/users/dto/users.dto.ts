import { ApiProperty } from '@nestjs/swagger';
import { IsEnum, IsNumber, IsOptional, IsString } from 'class-validator';

export class UpdateProfileDto {
  @ApiProperty({ example: 'علی رضایی', required: false })
  @IsOptional()
  @IsString()
  displayName?: string;

  @ApiProperty({ example: 'https://...', required: false })
  @IsOptional()
  @IsString()
  avatarUrl?: string;

  @ApiProperty({ enum: ['MALE', 'FEMALE', 'OTHER'], required: false })
  @IsOptional()
  @IsEnum(['MALE', 'FEMALE', 'OTHER'])
  gender?: 'MALE' | 'FEMALE' | 'OTHER';

  @ApiProperty({ example: '2000-01-01', required: false })
  @IsOptional()
  birthDate?: string;

  @ApiProperty({ example: 178, required: false })
  @IsOptional()
  @IsNumber()
  height?: number;

  @ApiProperty({ example: 75.5, required: false })
  @IsOptional()
  @IsNumber()
  weight?: number;

  @ApiProperty({ example: 'moderately_active', required: false })
  @IsOptional()
  @IsString()
  activityLevel?: string;

  @ApiProperty({ example: 'muscle_gain', required: false })
  @IsOptional()
  @IsString()
  fitnessGoal?: string;

  @ApiProperty({ example: 'علاقه‌مند به بدنسازی و فیتنس', required: false })
  @IsOptional()
  @IsString()
  bio?: string;
}

export class RecordWeightDto {
  @ApiProperty({ example: 75.5, description: 'وزن بر حسب کیلوگرم' })
  @IsNumber()
  weight: number;

  @ApiProperty({ example: 178, required: false, description: 'قد بر حسب سانتی‌متر' })
  @IsOptional()
  @IsNumber()
  height?: number;

  @ApiProperty({ example: 15.2, required: false, description: 'درصد چربی بدن' })
  @IsOptional()
  @IsNumber()
  bodyFat?: number;
}
