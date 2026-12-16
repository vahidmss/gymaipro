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
function hasBoundaryMatch(haystack: string | null | undefined, needle: string): boolean {
  if (!haystack) return false;
  let idx = haystack.indexOf(needle);
  while (idx !== -1) {
    const end = idx + needle.length;
    const next = haystack[end];
    if (next === undefined || next === '?' || next === '#' || next === '"' || next === "'" || /\s/.test(next)) {
      return true;
    }
    idx = haystack.indexOf(needle, idx + 1);
  }
  return false;
}

function matchesMagicBytes(ext: string, buf: Buffer): boolean {
  if (ext === '.png') return buf.length >= 8 && buf.subarray(0, 8).toString('hex') === '89504e470d0a1a0a';
  if (ext === '.jpg' || ext === '.jpeg') return buf.length >= 3 && buf.subarray(0, 3).toString('hex') === 'ffd8ff';
  if (ext === '.webp') return buf.length >= 12 && buf.subarray(0, 4).toString() === 'RIFF' && buf.subarray(8, 12).toString() === 'WEBP';
  if (ext === '.pdf') return buf.length >= 5 && buf.subarray(0, 5).toString() === '%PDF-';
  if (ext === '.wav') return buf.length >= 12 && buf.subarray(0, 4).toString() === 'RIFF' && buf.subarray(8, 12).toString() === 'WAVE';
  if (ext === '.ogg') return buf.length >= 4 && buf.subarray(0, 4).toString() === 'OggS';
  if (ext === '.mp4' || ext === '.mov' || ext === '.m4a') {
    if (buf.length < 8) return false;
    const box = buf.subarray(4, 8).toString('ascii');
    return ['ftyp', 'moov', 'mdat', 'wide', 'free'].includes(box);
  }
  if (ext === '.mp3') {
    if (buf.length < 3) return false;
    if (buf.subarray(0, 3).toString('ascii') === 'ID3') return true;
    return buf[0] === 0xff && (buf[1] & 0xe0) === 0xe0;
  }
  if (ext === '.aac') {
    return buf.length >= 2 && buf[0] === 0xff && (buf[1] & 0xf0) === 0xf0;
  }
  return false;
}

@Injectable()
export class StorageService {
  private root: string;
  private maxSize: number;
  private jwt: JwtService;
  private prefix: string;
  constructor(private prisma: PrismaService, config: ConfigService) {
    const configuredDest = String(config.get<string>('UPLOAD_DEST', '') || '').trim();
    this.root = configuredDest ? path.resolve(process.cwd(), configuredDest) : path.resolve(process.cwd(), '.local', 'uploads');
    const configuredMax = Number(config.get<string>('UPLOAD_MAX_SIZE', ''));
    this.maxSize = Number.isFinite(configuredMax) && configuredMax >= 1024 * 1024 && configuredMax <= 100 * 1024 * 1024
      ? configuredMax
      : 25 * 1024 * 1024;
    this.jwt = new JwtService({ secret: config.getOrThrow('JWT_SECRET') });
    this.prefix = '/' + config.get('API_PREFIX', 'api') + '/storage';
  }
  private logical(bucket: string, value: string) {
    if (!BUCKETS.has(bucket) || typeof value !== 'string' || value.length > 500 || !value || value.includes('..') || /[\\\x00-\x1f?#]/.test(value) || value.startsWith('/')) throw new BadRequestException('Invalid storage path');
    return value;
  }
  async saveFile(file: Express.Multer.File, bucket: string, userId: string, logicalPath?: string) {
    if (!file || !file.buffer?.length || file.buffer.length > this.maxSize || !BUCKETS.has(bucket)) throw new BadRequestException('Invalid file or bucket');
    if (bucket === 'exercises' && !['TRAINER', 'ADMIN'].includes((await this.prisma.user.findUniqueOrThrow({ where: { id: userId } })).role)) throw new ForbiddenException();
    const ext = path.extname(file.originalname).toLowerCase();
    if (!MIME[ext]) throw new BadRequestException('Unsupported file');
    if (bucket === 'avatars' && !MIME[ext].startsWith('image/')) throw new BadRequestException('Avatar must be an image');
    if (!matchesMagicBytes(ext, file.buffer)) throw new BadRequestException('File content does not match its type');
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
    if (row.bucket === 'coach_certificates' || row.bucket === 'certificates') {
      if (actor?.role === 'ADMIN') return true;
      const needle = `/storage/${row.bucket}/${row.logicalPath}`;
      const certs = await this.prisma.trainerCertificate.findMany({ where: { isApproved: true, fileUrl: { contains: needle } }, select: { fileUrl: true }, take: 20 });
      return certs.some(c => hasBoundaryMatch(c.fileUrl, needle));
    }
    if (row.bucket === 'confidential_photos') return actor?.role === 'TRAINER' && !!await this.prisma.trainerClientRelation.findFirst({ where: { trainerId: userId, athleteId: row.userId, status: 'ACCEPTED' } });
    if (['exercises', 'chat', 'general'].includes(row.bucket)) {
      const needle = `/storage/${row.bucket}/${row.logicalPath}`;
      const msgs = await this.prisma.chatMessage.findMany({ where: { senderId: row.userId, isDeleted: false, mediaUrl: { contains: needle }, conversation: { OR: [{ type: 'PUBLIC' }, { participant1Id: userId }, { participant2Id: userId }] } }, select: { mediaUrl: true }, take: 20 });
      if (msgs.some(m => hasBoundaryMatch(m.mediaUrl, needle))) return true;
      const docs = await this.prisma.clientDocument.findMany({ where: { userId: row.userId, kind: { in: ['custom_exercises','custom_music','trainer_channel_posts'] } }, take: 5000 });
      for (const doc of docs) {
        const d = doc.data as any;
        if (!hasBoundaryMatch(JSON.stringify(d), needle)) continue;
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
