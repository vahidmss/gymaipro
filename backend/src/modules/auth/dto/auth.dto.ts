import { ApiProperty } from '@nestjs/swagger';
import { IsIn, IsNotEmpty, IsOptional, IsString, Matches } from 'class-validator';

export class SendOtpDto {
  @ApiProperty({ example: '09123456789', description: 'شماره تلفن همراه' })
  @IsNotEmpty({ message: 'شماره تلفن الزامی است' })
  @IsString()
  @Matches(/^09[0-9]{9}$/, { message: 'فرمت شماره تلفن نامعتبر است (مثال: 09123456789)' })
  phone: string;
}

export class VerifyOtpDto {
  @ApiProperty({ example: '09123456789', description: 'شماره تلفن همراه' })
  @IsNotEmpty({ message: 'شماره تلفن الزامی است' })
  @IsString()
  @Matches(/^09[0-9]{9}$/)
  phone: string;

  @ApiProperty({ example: '12345', description: 'کد تایید ارسال شده' })
  @IsNotEmpty({ message: 'کد تایید الزامی است' })
  @IsString()
  @Matches(/^[0-9]{6}$/)
  code: string;
}

export class RegisterDto {
  @ApiProperty({ description: 'Token returned after verifying this phone number' })
  @IsNotEmpty()
  @IsString()
  registerToken: string;

  @ApiProperty({ example: '09123456789', description: 'شماره تلفن' })
  @IsNotEmpty()
  @IsString()
  @Matches(/^09[0-9]{9}$/)
  phone: string;

  @ApiProperty({ example: 'vahid_fit', description: 'نام کاربری منحصر به فرد' })
  @IsNotEmpty()
  @IsString()
  @Matches(/^[a-zA-Z0-9_]{3,20}$/, { message: 'نام کاربری باید بین ۳ تا ۲۰ کاراکتر و فقط حروف انگلیسی، عدد یا آندرلاین باشد' })
  username: string;

  @ApiProperty({ example: 'وحید', description: 'نام نمایشی کاربر', required: false })
  @IsOptional()
  @IsString()
  displayName?: string;

  @ApiProperty({ example: 'ATHLETE', enum: ['ATHLETE', 'TRAINER'], default: 'ATHLETE' })
  @IsOptional()
  @IsIn(['ATHLETE', 'TRAINER'])
  role?: 'ATHLETE' | 'TRAINER';
}

export class RefreshTokenDto {
  @ApiProperty({ description: 'رفرش توکن' })
  @IsNotEmpty()
  @IsString()
  refreshToken: string;
}
