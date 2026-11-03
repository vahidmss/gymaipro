import { ApiProperty } from '@nestjs/swagger';
import { IsEnum, IsNotEmpty, IsNumber, IsOptional, IsString } from 'class-validator';

export class RequestPaymentDto {
  @ApiProperty({ example: 100000, description: 'مبلغ به تومان' })
  @IsNumber()
  amount: number;

  @ApiProperty({
    example: 'WALLET_TOPUP',
    enum: ['WALLET_TOPUP', 'TRAINER_PROGRAM', 'AI_PLAN', 'VIP_SUBSCRIPTION'],
  })
  @IsNotEmpty()
  @IsString()
  orderType: string;

  @ApiProperty({ enum: ['ZIBAL', 'ZARINPAL', 'WALLET'], default: 'ZIBAL' })
  @IsOptional()
  @IsEnum(['ZIBAL', 'ZARINPAL', 'WALLET'])
  gateway?: 'ZIBAL' | 'ZARINPAL' | 'WALLET';

  @ApiProperty({ required: false, description: 'داده‌های اضافه مربوط به سفارش' })
  @IsOptional()
  orderData?: any;
}
