import { Body, Controller, Delete, Get, Param, Post, Query, UseGuards } from '@nestjs/common';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { SocialService } from './social.service';

@Controller('social')
@UseGuards(JwtAuthGuard)
export class SocialController {
  constructor(private service: SocialService) {}
  @Get('users') users(@CurrentUser('id') id: string, @Query('search') search?: string) { return this.service.users(id, search); }
  @Get('friends') friends(@CurrentUser('id') id: string) { return this.service.friends(id); }
  @Delete('friends/:target') remove(@CurrentUser('id') id: string, @Param('target') target: string) { return this.service.remove(id, target); }
  @Get('requests') requests(@CurrentUser('id') id: string, @Query('direction') direction: string) { return this.service.requests(id, direction); }
  @Post('requests/:target') send(@CurrentUser('id') id: string, @Param('target') target: string, @Body() body: any) { return this.service.sendRequest(id, target, body.message); }
  @Post('requests/:request/:action') respond(@CurrentUser('id') id: string, @Param('request') request: string, @Param('action') action: string) { return this.service.respond(id, request, action); }
  @Get('status/:target') status(@CurrentUser('id') id: string, @Param('target') target: string) { return this.service.status(id, target); }
  @Get('blocks') blocks(@CurrentUser('id') id: string) { return this.service.blocked(id); }
  @Post('blocks/:target') block(@CurrentUser('id') id: string, @Param('target') target: string) { return this.service.block(id, target); }
  @Delete('blocks/:target') unblock(@CurrentUser('id') id: string, @Param('target') target: string) { return this.service.unblock(id, target); }
  @Get('profile-stats/:target') profileStats(@CurrentUser('id') id: string, @Param('target') target: string) { return this.service.profileStats(id, target); }
  @Get('stats') stats(@CurrentUser('id') id: string) { return this.service.stats(id); }
}
