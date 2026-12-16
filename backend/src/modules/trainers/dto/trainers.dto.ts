import { ApiProperty } from '@nestjs/swagger';
import { IsIn, IsInt, IsNotEmpty, IsNumber, IsOptional, IsString, Max, Min } from 'class-validator';

export class UpdateTrainerProfileDto {
  @ApiProperty({ example: 'مربی رسمی بدنسازی و فیتنس با ۱۰ سال سابقه', required: false })
  @IsOptional()
  @IsString()
  bio?: string;

  @ApiProperty({ example: 8, required: false })
  @IsOptional()
  @IsNumber()
  @Min(0)
  @Max(60)
  experienceYears?: number;

  @ApiProperty({ example: 'بدنسازی, فیتنس, کاهش وزن, TRX', required: false })
  @IsOptional()
  @IsString()
  specializations?: string;

  @ApiProperty({ example: 500000, description: 'حق عضویت ماهانه به تومان', required: false })
  @IsOptional()
  @IsNumber()
  @Min(0)
  @Max(50000000)
  monthlyFee?: number;

  @ApiProperty({ example: 350000, description: 'هزینه برنامه تمرینی به تومان', required: false })
  @IsOptional()
  @IsNumber()
  @Min(0)
  @Max(50000000)
  workoutProgramFee?: number;

  @ApiProperty({ example: 300000, description: 'هزینه برنامه غذایی به تومان', required: false })
  @IsOptional()
  @IsNumber()
  @Min(0)
  @Max(50000000)
  mealPlanFee?: number;
}

export class AddCertificateDto {
  @ApiProperty({ example: 'مدرک درجه ۲ بدنسازی فدراسیون' })
  @IsNotEmpty()
  @IsString()
  title: string;

  @ApiProperty({ example: 'فدراسیون بدنسازی و پرورش اندام', required: false })
  @IsOptional()
  @IsString()
  organization?: string;

  @ApiProperty({ example: '1401', required: false })
  @IsOptional()
  @IsString()
  issuedYear?: string;

  @ApiProperty({ example: 'https://...', description: 'لینک تصویر مدرک' })
  @IsNotEmpty()
  @IsString()
  fileUrl: string;
}

export class TrainerReviewDto {
  @ApiProperty({ example: 5, description: 'امتیاز از ۱ تا ۵' })
  @IsInt()
  @Min(1)
  @Max(5)
  rating: number;

  @ApiProperty({ example: 'برنامه بسیار عالی و پیگیری دلسوزانه مربی', required: false })
  @IsOptional()
  @IsString()
  comment?: string;
}

export class RespondTrainerRequestDto {
  @ApiProperty({ enum: ['ACCEPTED', 'REJECTED'], example: 'ACCEPTED' })
  @IsIn(['ACCEPTED', 'REJECTED'])
  status: 'ACCEPTED' | 'REJECTED';
}
