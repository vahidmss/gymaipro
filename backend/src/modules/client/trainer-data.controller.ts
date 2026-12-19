import { Body, Controller, Delete, Get, Param, Patch, Post, Query, UseGuards } from '@nestjs/common';
import { Role } from '@prisma/client';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { Roles } from '../../common/decorators/roles.decorator';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { TrainerDataService } from './trainer-data.service';
@UseGuards(JwtAuthGuard)
@Controller('client/trainers')
export class TrainerDataController {
  constructor(private service: TrainerDataService) {}
  @Get('relations') list(@CurrentUser('id') user: string, @Query() q: any) { return this.service.relations(user, q); }
  @Post('relations') request(@CurrentUser('id') user: string, @Body() body: any) { return this.service.request(user, body); }
  @Patch('relations/:id') update(@CurrentUser('id') user: string, @Param('id') id: string, @Body() body: any, @Query() q: any) { return this.service.updateRelation(user, id, body, q); }
  @Patch('relations') updateWhere(@CurrentUser('id') user: string, @Body() body: any, @Query() q: any) { return this.service.updateRelation(user, undefined, body, q); }
  @Delete('relations/:id') remove(@CurrentUser('id') user: string, @Param('id') id: string, @Query() q: any) { return this.service.deleteRelation(user, id, q); }
  @Delete('relations') removeWhere(@CurrentUser('id') user: string, @Query() q: any) { return this.service.deleteRelation(user, undefined, q); }
  @Get('details') details(@CurrentUser('id') user: string, @Query() q: any) { return this.service.details(user, q); }
  @Post('details') save(@CurrentUser('id') user: string, @Body() body: any) { return this.service.saveDetail(user, body); }
  @Patch('details/:id') edit(@CurrentUser('id') user: string, @Param('id') id: string, @Body() body: any) { return this.service.saveDetail(user, body, id); }
  @Get('reviews') reviews(@CurrentUser('id') user: string, @Query() q: any) { return this.service.reviews(user, q); }
  @Post('reviews') review(@CurrentUser('id') user: string, @Body() body: any) { return this.service.saveReview(user, body); }
  @Patch('reviews/:id') editReview(@CurrentUser('id') user: string, @Param('id') id: string, @Body() body: any, @Query() q: any) { return this.service.saveReview(user, body, id, q); }
  @Patch('reviews') editReviewWhere(@CurrentUser('id') user: string, @Body() body: any, @Query() q: any) { return this.service.saveReview(user, body, undefined, q); }
  @Get('activities') activities(@CurrentUser('id') user: string) { return this.service.activities(user); }
  @Get('certificate-statistics') stats(@CurrentUser('id') user: string, @Query() q: any) { return this.service.certificateStats(user, q); }
  @Get('certificates') certificates(@CurrentUser('id') user: string, @Query() q: any) { return this.service.certificates(user, q); }
  @Post('certificates') certificate(@CurrentUser('id') user: string, @Body() body: any) { return this.service.saveCertificate(user, body); }
  @UseGuards(RolesGuard)
  @Roles(Role.ADMIN)
  @Patch('certificates/:id') reviewCertificate(@CurrentUser('id') user: string, @Param('id') id: string, @Body() body: any) { return this.service.saveCertificate(user, body, id); }
  @Delete('certificates/:id') deleteCertificate(@CurrentUser('id') user: string, @Param('id') id: string) { return this.service.deleteCertificate(user, id); }

  @Delete('reviews/:id') deleteReview(@CurrentUser('id') user: string, @Param('id') id: string, @Query() q: any) { return this.service.deleteReview(user, id, q); }
  @Delete('reviews') deleteReviewWhere(@CurrentUser('id') user: string, @Query() q: any) { return this.service.deleteReview(user, undefined, q); }

}
