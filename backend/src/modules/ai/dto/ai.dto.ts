import { ApiProperty } from '@nestjs/swagger';
import { IsNotEmpty, IsNumber, IsOptional, IsString } from 'class-validator';

export class AiChatDto {
  @ApiProperty({ example: 'بهترین تمرین برای تقویت بخش بالایی سینه چیست؟' })
  @IsNotEmpty()
  @IsString()
  message: string;
}

export class GenerateAiPlanDto {
  @ApiProperty({ example: 'افزایش حجم عضلات' })
  @IsNotEmpty()
  @IsString()
  goal: string;

  @ApiProperty({ example: 4, description: 'تعداد روزهای تمرین در هفته' })
  @IsNumber()
  daysPerWeek: number;

  @ApiProperty({ example: 'باشگاه کامل', required: false })
  @IsOptional()
  @IsString()
  equipment?: string;

  @ApiProperty({ example: 'کمردرد خفیف', required: false })
  @IsOptional()
  @IsString()
  injuries?: string;
}
