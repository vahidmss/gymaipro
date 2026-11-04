import { BadRequestException, ForbiddenException, Injectable, NotFoundException, UnauthorizedException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { JwtService } from '@nestjs/jwt';
import { randomUUID } from 'crypto';
import * as fs from 'fs/promises';
import * as path from 'path';
import { PrismaService } from '../../prisma/prisma.service';
const PUBLIC = new Set(['avatars']);
const BUCKETS = new Set(['avatars', 'certificates', 'coach_certificates', 'confidential_photos', 'exercises', 'chat', 'general']);
const MIME: Record<string, string> = { '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.png': 'image/png', '.webp': 'image/webp', '.mp4': 'video/mp4', '.mov': 'video/quicktime', '.mp3': 'audio/mpeg', '.m4a': 'audio/mp4', '.aac': 'audio/aac', '.ogg': 'audio/ogg', '.wav': 'audio/wav', '.pdf': 'application/pdf' };
@Injectable()
export class StorageService {
  private root = path.resolve(process.cwd(), '.local', 'uploads');
  private jwt: JwtService;
  private prefix: string;
  constructor(private prisma: PrismaService, config: ConfigService) {
    this.jwt = new JwtService({ secret: config.getOrThrow('JWT_SECRET') });
    this.prefix = '/' + config.get('API_PREFIX', 'api') + '/storage';
  }
  private logical(bucket: string, value: string) {
    if (!BUCKETS.has(bucket) || typeof value !== 'string' || value.length > 500 || !value || value.includes('..') || /[\\\x00-\x1f?#]/.test(value) || value.startsWith('/')) throw new BadRequestException('Invalid storage path');
    return value;
  }
  async saveFile(file: Express.Multer.File, bucket: string, userId: string, logicalPath?: string) {
    if (!file || !file.buffer?.length || file.buffer.length > 25 * 1024 * 1024 || !BUCKETS.has(bucket)) throw new BadRequestException('Invalid file or bucket');
    if (bucket === 'exercises' && !['TRAINER', 'ADMIN'].includes((await this.prisma.user.findUniqueOrThrow({ where: { id: userId } })).role)) throw new ForbiddenException();
    const ext = path.extname(file.originalname).toLowerCase();
    if (!MIME[ext]) throw new BadRequestException('Unsupported file');
    if (bucket === 'avatars' && !MIME[ext].startsWith('image/')) throw new BadRequestException('Avatar must be an image');
    const image = file.buffer;
    if ((ext === '.png' && image.subarray(0,8).toString('hex') !== '89504e470d0a1a0a') ||
        (['.jpg','.jpeg'].includes(ext) && image.subarray(0,3).toString('hex') !== 'ffd8ff') ||
        (ext === '.webp' && !(image.subarray(0,4).toString() === 'RIFF' && image.subarray(8,12).toString() === 'WEBP')) ||
        (ext === '.pdf' && image.subarray(0,5).toString() !== '%PDF-')) throw new BadRequestException('File content does not match its type');
    const filename = randomUUID() + ext;
    const logical = this.logical(bucket, logicalPath || userId + '/' + filename);
    if (!logical.startsWith(userId + '/')) throw new ForbiddenException('Storage path must belong to the current user');
    await fs.mkdir(this.root, { recursive: true });
    await fs.writeFile(path.join(this.root, filename), file.buffer, { flag: 'wx' });
    let saved: any;
    let old: any;
    try {
      saved = await this.prisma.$transaction(async tx => {
        await tx.$queryRaw`SELECT id FROM users WHERE id = ${userId} FOR UPDATE`;
        old = await tx.storedFile.findUnique({ where: { bucket_logicalPath: { bucket, logicalPath: logical } } });
        if (old && old.userId !== userId) throw new ForbiddenException();
        return tx.storedFile.upsert({ where: { bucket_logicalPath: { bucket, logicalPath: logical } },
          create: { userId, bucket, logicalPath: logical, filename, mimeType: MIME[ext], size: file.size || file.buffer.length, isPublic: PUBLIC.has(bucket) },
          update: { filename, mimeType: MIME[ext], size: file.buffer.length } });
      });
    } catch (error) { await fs.unlink(path.join(this.root, filename)); throw error; }
    if (old) await fs.unlink(path.join(this.root, old.filename)).catch(() => {});
    return { id: saved.id, url: `${this.prefix}/${bucket}/${logical}`, path: logical, filename, is_public: saved.isPublic };
  }
  private async allowed(row: any, userId: string) {
    if (row.isPublic || row.userId === userId) return true;
    const actor = await this.prisma.user.findUnique({ where: { id: userId }, select: { role: true } });
    if (row.bucket === 'coach_certificates' || row.bucket === 'certificates') return actor?.role === 'ADMIN' || !!await this.prisma.trainerCertificate.findFirst({ where: { isApproved: true, fileUrl: { contains: `/storage/${row.bucket}/${row.logicalPath}` } } });
    if (row.bucket === 'confidential_photos') return actor?.role === 'TRAINER' && !!await this.prisma.trainerClientRelation.findFirst({ where: { trainerId: userId, athleteId: row.userId, status: 'ACCEPTED' } });
    if (['exercises', 'chat', 'general'].includes(row.bucket)) {
      const needle = `/storage/${row.bucket}/${row.logicalPath}`;
      if (await this.prisma.chatMessage.findFirst({ where: { senderId: row.userId, isDeleted: false, mediaUrl: { contains: needle }, conversation: { OR: [{ type: 'PUBLIC' }, { participant1Id: userId }, { participant2Id: userId }] } } })) return true;
      const docs = await this.prisma.clientDocument.findMany({ where: { userId: row.userId, kind: { in: ['custom_exercises','custom_music','trainer_channel_posts'] } }, take: 5000 });
      for (const doc of docs) {
        const d = doc.data as any;
        if (!JSON.stringify(d).includes(needle)) continue;
        if (doc.kind === 'custom_music' && d.visibility === 'public') return true;
        if (doc.kind === 'custom_exercises' && (d.visibility === 'public' && d.approved === true || d.shared_with_clients === true && !!await this.prisma.trainerClientRelation.findFirst({ where: { trainerId: row.userId, athleteId: userId, status: 'ACCEPTED' } }))) return true;
        if (doc.kind === 'trainer_channel_posts' && d.is_deleted !== true && await this.prisma.clientDocument.findFirst({ where: { id: d.channel_id, kind: 'trainer_channels', data: { path: ['is_enabled'], equals: true } } })) return true;
      }
    }
    return false;
  }
  async sign(userId: string, bucket: string, logical: string, expires = 300) {
    this.logical(bucket, logical);
    const row = await this.prisma.storedFile.findUnique({ where: { bucket_logicalPath: { bucket, logicalPath: logical } } });
    if (!row || !await this.allowed(row, userId)) throw new ForbiddenException();
    const token = this.jwt.sign({ sub: userId, purpose: 'file', file: row.id }, { expiresIn: Math.min(900, Math.max(1, Number(expires) || 300)) });
    return { url: `${this.prefix}/${bucket}/${logical}?token=${token}` };
  }
  async read(bucket: string, logical: string, authorization?: string, signed?: string) {
    this.logical(bucket, logical);
    const row = await this.prisma.storedFile.findUnique({ where: { bucket_logicalPath: { bucket, logicalPath: logical } } });
    if (!row) throw new NotFoundException();
    if (!row.isPublic) {
      let payload: any;
      try { payload = this.jwt.verify(signed || authorization?.replace(/^Bearer /, '') || ''); } catch { throw new UnauthorizedException(); }
      if (signed ? payload.purpose !== 'file' || payload.file !== row.id : !payload.phone || !payload.role) throw new UnauthorizedException();
      const actor = await this.prisma.user.findUnique({ where: { id: payload.sub } });
      if (!actor || !actor.isActive || actor.isBanned || actor.isSystem || !await this.allowed(row, actor.id)) throw new ForbiddenException();
    }
    try { return { row, buffer: await fs.readFile(path.join(this.root, row.filename)) }; } catch { throw new NotFoundException(); }
  }
  async remove(userId: string, bucket: string, paths: string[]) {
    if (!Array.isArray(paths) || paths.length > 100) throw new BadRequestException();
    for (const logical of paths) this.logical(bucket, logical);
    const rows = await this.prisma.storedFile.findMany({ where: { bucket, logicalPath: { in: paths } } });
    if (rows.some(row => row.userId !== userId)) throw new ForbiddenException();
    // An approved credential cannot keep its verified badge after its evidence disappears.
    for (const row of rows) {
      if (!['certificates', 'coach_certificates'].includes(row.bucket)) continue;
      const referenced = await this.prisma.trainerCertificate.findFirst({ where: {
        isApproved: true, fileUrl: { contains: `/storage/${row.bucket}/${row.logicalPath}` },
      } });
      if (referenced) throw new BadRequestException('ابتدا مدرک تأییدشده باید از بررسی خارج یا حذف شود');
    }
    await this.prisma.storedFile.deleteMany({ where: { userId, id: { in: rows.map(r => r.id) } } });
    for (const row of rows) await fs.unlink(path.join(this.root, row.filename)).catch(() => {});
    return { count: rows.length };
  }
}
