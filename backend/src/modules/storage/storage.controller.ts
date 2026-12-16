import { Body, Controller, Get, Headers, Param, Post, Query, Res, UploadedFile, UseGuards, UseInterceptors } from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { Response } from 'express';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { Public } from '../../common/decorators/roles.decorator';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { StorageService } from './storage.service';
@ApiTags('Storage & Uploads')
@ApiBearerAuth()
@Controller('storage')
export class StorageController {
  constructor(private service: StorageService) {}
  @Post('upload') @UseGuards(JwtAuthGuard) @UseInterceptors(FileInterceptor('file', { limits: { fileSize: 25 * 1024 * 1024, files: 1 } }))
  upload(@CurrentUser('id') user: string, @UploadedFile() file: Express.Multer.File, @Body() body: any) {
    return this.service.saveFile(file, body.category || body.bucket || 'general', user, body.path);
  }
  @Post('upload/:category') @UseGuards(JwtAuthGuard) @UseInterceptors(FileInterceptor('file', { limits: { fileSize: 25 * 1024 * 1024, files: 1 } }))
  uploadCategory(@CurrentUser('id') user: string, @UploadedFile() file: Express.Multer.File, @Param('category') category: string, @Body('path') logical?: string) {
    return this.service.saveFile(file, category, user, logical);
  }
  @Post('sign') @UseGuards(JwtAuthGuard)
  sign(@CurrentUser('id') user: string, @Body() body: any) { return this.service.sign(user, body.bucket, body.path, body.expires_in); }
  @Post('delete') @UseGuards(JwtAuthGuard)
  remove(@CurrentUser('id') user: string, @Body() body: any) { return this.service.remove(user, body.bucket, body.paths); }
  @Public()
  @Get(':bucket/*logicalPath')
  async read(@Param('bucket') bucket: string, @Param('logicalPath') logicalPath: string[], @Headers('authorization') authorization: string, @Query('token') token: string, @Res() response: Response) {
    const logical = logicalPath.join('/');
    const { row, buffer } = await this.service.read(bucket, logical, authorization, token);
    response.setHeader('Content-Type', row.mimeType);
    response.setHeader('Content-Length', buffer.length);
    response.setHeader('X-Content-Type-Options', 'nosniff');
    response.setHeader('Content-Security-Policy', 'sandbox');
    if (row.mimeType === 'application/pdf' || !row.mimeType.startsWith('image/')) {
      const safeName = (row.logicalPath.split('/').pop() || 'file').replace(/[^a-zA-Z0-9._-]/g, '_');
      response.setHeader('Content-Disposition', `attachment; filename="${safeName}"`);
    }
    response.setHeader('Cache-Control', row.isPublic ? 'public, max-age=3600' : 'private, no-store');
    response.send(buffer);
  }
}
