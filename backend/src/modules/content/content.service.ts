import {
  BadGatewayException,
  BadRequestException,
  Injectable,
  Logger,
  NotFoundException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import axios, { AxiosInstance } from 'axios';

interface CacheEntry<T> {
  expiresAt: number;
  value: T;
}

@Injectable()
export class ContentService {
  private readonly logger = new Logger(ContentService.name);
  private readonly cache = new Map<string, CacheEntry<unknown>>();
  private readonly maxCacheEntries = 100;
  private readonly defaultTtlMs = 10 * 60 * 1000;
  private readonly http: AxiosInstance;

  constructor(private readonly config: ConfigService) {
    this.http = axios.create({
      timeout: 12000,
      headers: {
        Accept: 'application/json',
        'User-Agent': 'GymAIPro-Backend/1.0',
      },
      validateStatus: () => true,
    });
  }

  private get wordpressOrigin(): string {
    const raw = (
      this.config.get<string>('WORDPRESS_API_BASE_URL') || 'https://gymaipro.ir'
    )
      .trim()
      .replace(/\/+$/, '');
    try {
      const parsed = new URL(raw);
      if (parsed.protocol !== 'https:' && parsed.protocol !== 'http:') {
        throw new Error('Invalid protocol');
      }
      return `${parsed.protocol}//${parsed.host}`;
    } catch {
      return 'https://gymaipro.ir';
    }
  }

  private clampInt(raw: unknown, fallback: number, min: number, max: number): number {
    const parsed = Number.parseInt(String(raw ?? ''), 10);
    if (!Number.isFinite(parsed)) return fallback;
    return Math.min(max, Math.max(min, parsed));
  }

  private parsePositiveId(raw: unknown): number {
    const parsed = Number.parseInt(String(raw ?? ''), 10);
    if (!Number.isFinite(parsed) || parsed < 1 || parsed > 2147483647) {
      throw new BadRequestException('شناسه محتوا نامعتبر است');
    }
    return parsed;
  }

  private getCached<T>(key: string): T | null {
    const entry = this.cache.get(key);
    if (!entry) return null;
    if (entry.expiresAt <= Date.now()) {
      this.cache.delete(key);
      return null;
    }
    return entry.value as T;
  }

  private setCached<T>(key: string, value: T, ttlMs = this.defaultTtlMs): T {
    if (this.cache.size >= this.maxCacheEntries) {
      const oldestKey = this.cache.keys().next().value;
      if (oldestKey) this.cache.delete(oldestKey);
    }
    this.cache.set(key, { expiresAt: Date.now() + ttlMs, value });
    return value;
  }

  private async fetchJson<T>(url: string, allow404 = false): Promise<T | null> {
    try {
      const response = await this.http.get(url);
      if (response.status === 200) {
        return response.data as T;
      }
      if (allow404 && response.status === 404) {
        return null;
      }
      this.logger.warn(`Upstream content status=${response.status} url=${url}`);
      throw new BadGatewayException('دریافت محتوا از سرور مرجع ناموفق بود');
    } catch (error) {
      if (error instanceof BadGatewayException || error instanceof NotFoundException) {
        throw error;
      }
      const message = error instanceof Error ? error.message : String(error);
      this.logger.warn(`Upstream content request error url=${url}: ${message}`);
      throw new BadGatewayException('اتصال به سرور محتوا ناموفق بود');
    }
  }

  async getArticles(pageRaw?: unknown, perPageRaw?: unknown): Promise<unknown[]> {
    const page = this.clampInt(pageRaw, 1, 1, 100);
    const perPage = this.clampInt(perPageRaw, 20, 1, 100);
    const key = `articles:${page}:${perPage}`;
    const cached = this.getCached<unknown[]>(key);
    if (cached) return cached;

    const url = `${this.wordpressOrigin}/wp-json/wp/v2/coaches-article?_embed=true&per_page=${perPage}&page=${page}`;
    const data = await this.fetchJson<unknown[]>(url);
    const list = Array.isArray(data) ? data : [];
    return this.setCached(key, list);
  }

  async getArticleById(idRaw: unknown): Promise<Record<string, unknown>> {
    const id = this.parsePositiveId(idRaw);
    const key = `article:${id}`;
    const cached = this.getCached<Record<string, unknown>>(key);
    if (cached) return cached;

    const url = `${this.wordpressOrigin}/wp-json/wp/v2/coaches-article/${id}?_embed=true`;
    const data = await this.fetchJson<Record<string, unknown>>(url, true);
    if (!data || typeof data !== 'object' || Array.isArray(data)) {
      throw new NotFoundException('مقاله مورد نظر یافت نشد');
    }
    return this.setCached(key, data);
  }

  async getFitnessLegends(pageRaw?: unknown, perPageRaw?: unknown): Promise<unknown[]> {
    const page = this.clampInt(pageRaw, 1, 1, 100);
    const perPage = this.clampInt(perPageRaw, 20, 1, 100);
    const key = `legends:${page}:${perPage}`;
    const cached = this.getCached<unknown[]>(key);
    if (cached) return cached;

    const url = `${this.wordpressOrigin}/wp-json/wp/v2/fitness_legends?_embed=true&per_page=${perPage}&page=${page}`;
    const data = await this.fetchJson<unknown[]>(url);
    const list = Array.isArray(data) ? data : [];
    return this.setCached(key, list);
  }

  async getFitnessLegendById(idRaw: unknown): Promise<Record<string, unknown>> {
    const id = this.parsePositiveId(idRaw);
    const key = `legend:${id}`;
    const cached = this.getCached<Record<string, unknown>>(key);
    if (cached) return cached;

    const url = `${this.wordpressOrigin}/wp-json/wp/v2/fitness_legends/${id}?_embed=true`;
    const data = await this.fetchJson<Record<string, unknown>>(url, true);
    if (!data || typeof data !== 'object' || Array.isArray(data)) {
      throw new NotFoundException('مطلب مورد نظر یافت نشد');
    }
    return this.setCached(key, data);
  }

  private hasVideoContent(item: Record<string, unknown>): boolean {
    const content =
      typeof item.content === 'object' && item.content !== null
        ? String((item.content as Record<string, unknown>).rendered ?? '')
        : '';
    const acf =
      typeof item.acf === 'object' && item.acf !== null
        ? JSON.stringify(item.acf)
        : '';
    const meta =
      typeof item.meta === 'object' && item.meta !== null
        ? JSON.stringify(item.meta)
        : '';
    const blob = `${content} ${acf} ${meta}`.toLowerCase();
    return (
      blob.includes('.mp4') ||
      blob.includes('.webm') ||
      blob.includes('.m3u8') ||
      blob.includes('<video') ||
      blob.includes('aparat.com') ||
      blob.includes('youtube.com') ||
      blob.includes('youtu.be') ||
      blob.includes('vimeo.com') ||
      blob.includes('video_url')
    );
  }

  async getMotivationalVideos(perPageRaw?: unknown): Promise<unknown[]> {
    const perPage = this.clampInt(perPageRaw, 50, 1, 100);
    const key = `videos:${perPage}`;
    const cached = this.getCached<unknown[]>(key);
    if (cached) return cached;

    const endpoints = [
      `${this.wordpressOrigin}/wp-json/wp/v2/video?per_page=${perPage}&_embed=true`,
      `${this.wordpressOrigin}/wp-json/wp/v2/posts?per_page=${perPage}&_embed=true`,
    ];

    for (const url of endpoints) {
      try {
        const response = await this.http.get(url);
        if (response.status !== 200 || !Array.isArray(response.data)) {
          continue;
        }
        const filtered = (response.data as unknown[]).filter(
          (item): item is Record<string, unknown> =>
            typeof item === 'object' &&
            item !== null &&
            !Array.isArray(item) &&
            this.hasVideoContent(item as Record<string, unknown>),
        );
        if (filtered.length > 0) {
          return this.setCached(key, filtered, 15 * 60 * 1000);
        }
      } catch {
        continue;
      }
    }

    return this.setCached(key, [], 2 * 60 * 1000);
  }
}
