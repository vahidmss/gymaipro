import { Body, Controller, Delete, Get, Param, Patch, Post, Query, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { PersonalDataService } from './personal-data.service';
@ApiTags('Private editor data')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@Controller('client')
export class PersonalDataController {
  constructor(private service: PersonalDataService) {}
  @Get('catalog-likes/:kind') likes(@Param('kind') kind: string, @Query() q: any) { return this.service.likes(kind, q); }
  @Get('weights') weights(@CurrentUser('id') user: string, @Query() q: any) { return this.service.weights(user, q); }
  @Post('weights') weight(@CurrentUser('id') user: string, @Body() body: any) { return this.service.saveWeight(user, body); }
  @Patch('weights/:id') updateWeight(@CurrentUser('id') user: string, @Param('id') id: string, @Body() body: any) { return this.service.saveWeight(user, body, id); }
  @Delete('weights/:id') removeWeight(@CurrentUser('id') user: string, @Param('id') id: string) { return this.service.removeWeight(user, id); }
  @Get('data/:kind') list(@CurrentUser('id') user: string, @Param('kind') kind: string, @Query() q: any) { return this.service.list(kind, user, q); }
  @Post('data/:kind') save(@CurrentUser('id') user: string, @Param('kind') kind: string, @Body() body: any) { return this.service.save(kind, user, body); }
  @Patch('data/:kind') updateWhere(@CurrentUser('id') user: string, @Param('kind') kind: string, @Body() body: any, @Query() q: any) { return this.service.updateWhere(kind, user, body, q); }
  @Patch('data/:kind/:id') update(@CurrentUser('id') user: string, @Param('kind') kind: string, @Param('id') id: string, @Body() body: any) { return this.service.save(kind, user, body, id); }
  @Delete('data/:kind/:id') remove(@CurrentUser('id') user: string, @Param('kind') kind: string, @Param('id') id: string, @Query() q: any) { return this.service.remove(kind, user, id, q); }
  @Delete('data/:kind') clear(@CurrentUser('id') user: string, @Param('kind') kind: string, @Query() q: any) { return this.service.remove(kind, user, undefined, q); }
}
