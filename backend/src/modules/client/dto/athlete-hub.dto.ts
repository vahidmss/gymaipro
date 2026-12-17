import { IsInt, IsNumber, IsOptional, IsString, Max, MaxLength, Min, MinLength } from 'class-validator';

export class UpsertWaterLogDto {
  @IsOptional()
  @IsString()
  log_date?: string;

  @IsInt()
  @Min(0)
  @Max(15000)
  amount_ml: number;

  @IsOptional()
  @IsInt()
  @Min(500)
  @Max(10000)
  target_ml?: number;
}

export class CreateCustomFoodDto {
  @IsString()
  @MinLength(2)
  @MaxLength(120)
  name: string;

  @IsOptional()
  @IsString()
  @MaxLength(60)
  category?: string;

  @IsNumber()
  @Min(0)
  @Max(5000)
  calories: number;

  @IsNumber()
  @Min(0)
  @Max(500)
  protein: number;

  @IsNumber()
  @Min(0)
  @Max(500)
  carbs: number;

  @IsNumber()
  @Min(0)
  @Max(500)
  fat: number;

  @IsOptional()
  @IsNumber()
  @Min(1)
  @Max(5000)
  serving_size_grams?: number;

  @IsOptional()
  @IsString()
  @MaxLength(40)
  serving_unit?: string;
}
