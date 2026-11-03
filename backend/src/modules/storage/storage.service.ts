import { BadRequestException, Injectable } from '@nestjs/common';
import * as fs from 'fs';
import * as path from 'path';

@Injectable()
export class StorageService {
  private readonly uploadRoot = path.resolve(process.cwd(), 'uploads');

  constructor() {
    // Ensure upload directories exist
    const subdirs = ['avatars', 'certificates', 'exercises', 'chat', 'general'];
    for (const dir of subdirs) {
      const fullPath = path.join(this.uploadRoot, dir);
      if (!fs.existsSync(fullPath)) {
        fs.mkdirSync(fullPath, { recursive: true });
      }
    }
  }

  /**
   * Save uploaded file.
   */
  async saveFile(file: Express.Multer.File, category = 'general'): Promise<{ url: string; filename: string }> {
    if (!file) {
      throw new BadRequestException('فایلی برای آپلود انتخاب نشده است');
    }

    const ext = path.extname(file.originalname).toLowerCase();
    const allowedExts = ['.jpg', '.jpeg', '.png', '.webp', '.mp4', '.mov', '.mp3', '.pdf'];
    if (!allowedExts.includes(ext)) {
      throw new BadRequestException('فرمت فایل ارسالی مجاز نیست');
    }

    const uniqueName = `${Date.now()}-${Math.round(Math.random() * 1e9)}${ext}`;
    const targetDir = path.join(this.uploadRoot, category);

    if (!fs.existsSync(targetDir)) {
      fs.mkdirSync(targetDir, { recursive: true });
    }

    const targetPath = path.join(targetDir, uniqueName);
    fs.writeFileSync(targetPath, file.buffer);

    const publicUrl = `/uploads/${category}/${uniqueName}`;
    return {
      url: publicUrl,
      filename: uniqueName,
    };
  }
}
