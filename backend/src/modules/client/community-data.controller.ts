import { Body, Controller, Delete, Get, Param, Patch, Post, Query, Req, UseGuards } from '@nestjs/common';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { Public } from '../../common/decorators/roles.decorator';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { CommunityDataService } from './community-data.service';
@UseGuards(JwtAuthGuard)
@Controller('client/community')
export class CommunityDataController {
  constructor(private service: CommunityDataService) {}
  @Public() @Get('app_runtime_controls') runtime(@Query() q: any) { return this.service.list('app_runtime_controls', null, q); }
  @Get(':kind') list(@CurrentUser('id') user: string, @Param('kind') kind: string, @Query() q: any) { return this.service.list(kind, user, q); }
  @Post(':kind') save(@CurrentUser('id') user: string, @Param('kind') kind: string, @Body() body: any) { return this.service.save(kind, user, body); }
  @Patch(':kind/:id') update(@CurrentUser('id') user: string, @Param('kind') kind: string, @Param('id') id: string, @Body() body: any) { return this.service.save(kind, user, body, id); }
  @Delete(':kind/:id') remove(@CurrentUser('id') user: string, @Param('kind') kind: string, @Param('id') id: string, @Query() q: any) { return this.service.remove(kind, user, id, q); }
  @Delete(':kind') removeWhere(@CurrentUser('id') user: string, @Param('kind') kind: string, @Query() q: any) { return this.service.remove(kind, user, undefined, q); }
}
