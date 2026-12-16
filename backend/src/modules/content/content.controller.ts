import { Controller, Get, Param, Query } from '@nestjs/common';
import { ApiOperation, ApiTags } from '@nestjs/swagger';
import { Public } from '../../common/decorators/roles.decorator';
import { RateLimit } from '../../common/guards/rate-limit.guard';
import { ContentService } from './content.service';

@ApiTags('Content')
@Public()
@RateLimit(60, 60)
@Controller('content')
export class ContentController {
  constructor(private readonly contentService: ContentService) {}

  @Get('articles')
  @ApiOperation({ summary: 'لیست مقالات آکادمی (پروکسی کش‌شده سرور)' })
  getArticles(
    @Query('page') page?: string,
    @Query('per_page') perPage?: string,
  ) {
    return this.contentService.getArticles(page, perPage);
  }

  @Get('articles/:id')
  @ApiOperation({ summary: 'جزئیات یک مقاله آکادمی' })
  getArticleById(@Param('id') id: string) {
    return this.contentService.getArticleById(id);
  }

  @Get('fitness-legends')
  @ApiOperation({ summary: 'لیست اسطوره‌های بدنسازی (پروکسی کش‌شده سرور)' })
  getFitnessLegends(
    @Query('page') page?: string,
    @Query('per_page') perPage?: string,
  ) {
    return this.contentService.getFitnessLegends(page, perPage);
  }

  @Get('fitness-legends/:id')
  @ApiOperation({ summary: 'جزئیات یک اسطوره بدنسازی' })
  getFitnessLegendById(@Param('id') id: string) {
    return this.contentService.getFitnessLegendById(id);
  }

  @Get('motivational-videos')
  @ApiOperation({ summary: 'لیست ویدیوهای انگیزشی (پروکسی کش‌شده سرور)' })
  getMotivationalVideos(@Query('per_page') perPage?: string) {
    return this.contentService.getMotivationalVideos(perPage);
  }
}
