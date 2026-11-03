import {
  Body,
  Controller,
  Param,
  Post,
  Query,
  UploadedFile,
  UseGuards,
  UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { ApiBearerAuth, ApiBody, ApiConsumes, ApiOperation, ApiTags } from '@nestjs/swagger';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { StorageService } from './storage.service';

@ApiTags('Storage & Uploads')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@Controller('storage')
export class StorageController {
  constructor(private readonly storageService: StorageService) {}

  @Post('upload')
  @ApiOperation({ summary: 'آپلود عمومی فایل' })
  @ApiConsumes('multipart/form-data')
  @ApiBody({
    schema: {
      type: 'object',
      properties: {
        file: { type: 'string', format: 'binary' },
        bucket: { type: 'string', default: 'general' },
        category: { type: 'string', default: 'general' },
      },
    },
  })
  @UseInterceptors(FileInterceptor('file'))
  async uploadGeneric(
    @UploadedFile() file: Express.Multer.File,
    @Body('bucket') bucket?: string,
    @Body('category') category?: string,
    @Query('bucket') qBucket?: string,
  ) {
    const targetCategory = category || bucket || qBucket || 'general';
    return this.storageService.saveFile(file, targetCategory);
  }

  @Post('upload/:category')
  @ApiOperation({ summary: 'آپلود فایل بر اساس دسته‌بندی (تصویر پروفایل، مدرک، رسانه چت یا تمرین)' })
  @ApiConsumes('multipart/form-data')
  @ApiBody({
    schema: {
      type: 'object',
      properties: {
        file: { type: 'string', format: 'binary' },
      },
    },
  })
  @UseInterceptors(FileInterceptor('file'))
  async uploadFile(
    @Param('category') category: string,
    @UploadedFile() file: Express.Multer.File,
  ) {
    return this.storageService.saveFile(file, category || 'general');
  }
}
