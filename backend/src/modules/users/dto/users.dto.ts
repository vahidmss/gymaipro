import { ApiProperty } from '@nestjs/swagger';
import {
  IsDateString,
  IsEnum,
  IsNumber,
  IsOptional,
  IsString,
  Max,
  Min,
} from 'class-validator';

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
  @IsDateString()
  birthDate?: string;

  @ApiProperty({ example: 178, required: false })
  @IsOptional()
  @IsNumber()
  @Min(80)
  @Max(250)
  height?: number;

  @ApiProperty({ example: 75.5, required: false })
  @IsOptional()
  @IsNumber()
  @Min(20)
  @Max(350)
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
  @Min(20)
  @Max(350)
  weight: number;

  @ApiProperty({ example: 178, required: false, description: 'قد بر حسب سانتی‌متر' })
  @IsOptional()
  @IsNumber()
  @Min(80)
  @Max(250)
  height?: number;

  @ApiProperty({ example: 15.2, required: false, description: 'درصد چربی بدن' })
  @IsOptional()
  @IsNumber()
  @Min(2)
  @Max(70)
  bodyFat?: number;
}
