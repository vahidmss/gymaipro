import { ApiProperty } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import { IsArray, IsBoolean, IsNotEmpty, IsNumber, IsOptional, IsString, ValidateNested } from 'class-validator';

export class CreateFoodDto {
  @ApiProperty({ example: 'سینه مرغ آب‌پز' })
  @IsNotEmpty()
  @IsString()
  name: string;

  @ApiProperty({ example: 'پروتئین', required: false })
  @IsOptional()
  @IsString()
  category?: string;

  @ApiProperty({ example: 165 })
  @IsNumber()
  calories: number;

  @ApiProperty({ example: 31 })
  @IsNumber()
  protein: number;

  @ApiProperty({ example: 0 })
  @IsNumber()
  carbs: number;

  @ApiProperty({ example: 3.6 })
  @IsNumber()
  fat: number;

  @ApiProperty({ example: 'گرم', default: 'گرم' })
  @IsOptional()
  @IsString()
  servingUnit?: string;

  @ApiProperty({ example: 100, default: 100 })
  @IsOptional()
  @IsNumber()
  servingSize?: number;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  imageUrl?: string;
}

export class MealItemInputDto {
  @ApiProperty({ example: 'صبحانه' })
  @IsString()
  mealType: string;

  @ApiProperty({ example: 1 })
  @IsNumber()
  foodId: number;

  @ApiProperty({ example: 150 })
  @IsNumber()
  amount: number;

  @ApiProperty({ example: 'گرم', default: 'گرم' })
  @IsOptional()
  @IsString()
  unit?: string;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  notes?: string;
}

export class MealDayInputDto {
  @ApiProperty({ example: 1 })
  @IsNumber()
  dayNumber: number;

  @ApiProperty({ type: [MealItemInputDto] })
  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => MealItemInputDto)
  items: MealItemInputDto[];
}

export class CreateMealPlanDto {
  @ApiProperty({ example: 'برنامه رژیم کات تابستانه' })
  @IsNotEmpty()
  @IsString()
  title: string;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  athleteId?: string;

  @ApiProperty({ example: 2200, required: false })
  @IsOptional()
  @IsNumber()
  targetCalories?: number;

  @ApiProperty({ example: 160, required: false })
  @IsOptional()
  @IsNumber()
  targetProtein?: number;

  @ApiProperty({ example: 220, required: false })
  @IsOptional()
  @IsNumber()
  targetCarbs?: number;

  @ApiProperty({ example: 60, required: false })
  @IsOptional()
  @IsNumber()
  targetFat?: number;

  @ApiProperty({ type: [MealDayInputDto] })
  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => MealDayInputDto)
  days: MealDayInputDto[];
}

export class LogMealDto {
  @ApiProperty({ example: 'صبحانه' })
  @IsString()
  mealType: string;

  @ApiProperty({ example: 1, required: false })
  @IsOptional()
  @IsNumber()
  foodId?: number;

  @ApiProperty({ example: 'تخم مرغ آب‌پز', required: false })
  @IsOptional()
  @IsString()
  customFoodName?: string;

  @ApiProperty({ example: 100 })
  @IsNumber()
  amount: number;

  @ApiProperty({ example: 155 })
  @IsNumber()
  calories: number;

  @ApiProperty({ example: 13, required: false })
  @IsOptional()
  @IsNumber()
  protein?: number;

  @ApiProperty({ example: 1.1, required: false })
  @IsOptional()
  @IsNumber()
  carbs?: number;

  @ApiProperty({ example: 11, required: false })
  @IsOptional()
  @IsNumber()
  fat?: number;

  @ApiProperty({ example: '2026-11-03', required: false })
  @IsOptional()
  date?: string;
}
