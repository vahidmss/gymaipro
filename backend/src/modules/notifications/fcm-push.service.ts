import { Injectable, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import axios from 'axios';
import { createSign } from 'crypto';
import * as fs from 'fs';
import * as path from 'path';
import { PrismaService } from '../../prisma/prisma.service';

interface ServiceAccount {
  project_id: string;
  client_email: string;
  private_key: string;
  token_uri?: string;
}

export interface PushMessagePayload {
  title: string;
  body: string;
  data?: Record<string, string>;
}

/**
 * Zero-dependency Google FCM HTTP v1 dispatcher using Node crypto RS256 OAuth2.
 * Gracefully degrades when service account credentials are not present (e.g. unit tests / local offline).
 */
@Injectable()
export class FcmPushService {
  private readonly logger = new Logger(FcmPushService.name);
  private serviceAccount: ServiceAccount | null | undefined;
  private cachedToken?: { accessToken: string; expiresAt: number };

  constructor(
    private readonly prisma: PrismaService,
    private readonly config: ConfigService,
  ) {}

  private loadServiceAccount(): ServiceAccount | null {
    if (this.serviceAccount !== undefined) return this.serviceAccount;

    try {
      const inlineJson = String(this.config.get<string>('FIREBASE_SERVICE_ACCOUNT_JSON') || '').trim();
      if (inlineJson) {
        const parsed = JSON.parse(inlineJson) as ServiceAccount;
        if (parsed.project_id && parsed.client_email && parsed.private_key) {
          this.serviceAccount = parsed;
          return parsed;
        }
      }

      const configuredPath = String(this.config.get<string>('FIREBASE_SERVICE_ACCOUNT_PATH') || '').trim();
      const candidates = [
        ...(configuredPath ? [path.resolve(process.cwd(), configuredPath)] : []),
        path.resolve(process.cwd(), 'secrets', 'firebase-service-account.json'),
        path.resolve(process.cwd(), '..', 'secrets', 'firebase-service-account.json'),
      ];

      for (const candidate of candidates) {
        if (fs.existsSync(candidate)) {
          const parsed = JSON.parse(fs.readFileSync(candidate, 'utf8')) as ServiceAccount;
          if (parsed.project_id && parsed.client_email && parsed.private_key) {
            this.serviceAccount = parsed;
            return parsed;
          }
        }
      }
    } catch (err) {
      this.logger.warn(`Failed to load Firebase service account: ${err instanceof Error ? err.message : 'invalid JSON'}`);
    }

    this.serviceAccount = null;
    return null;
  }

  isConfigured(): boolean {
    return this.loadServiceAccount() !== null;
  }

  private createSignedJwt(sa: ServiceAccount): string {
    const now = Math.floor(Date.now() / 1000);
    const header = Buffer.from(JSON.stringify({ alg: 'RS256', typ: 'JWT' })).toString('base64url');
    const claim = Buffer.from(
      JSON.stringify({
        iss: sa.client_email,
        scope: 'https://www.googleapis.com/auth/firebase.messaging',
        aud: sa.token_uri || 'https://oauth2.googleapis.com/token',
        iat: now,
        exp: now + 3600,
      }),
    ).toString('base64url');
    const unsigned = `${header}.${claim}`;
    const signer = createSign('RSA-SHA256');
    signer.update(unsigned);
    signer.end();
    const signature = signer.sign(sa.private_key).toString('base64url');
    return `${unsigned}.${signature}`;
  }

  private async getAccessToken(sa: ServiceAccount): Promise<string> {
    if (this.cachedToken && this.cachedToken.expiresAt > Date.now() + 60_000) {
      return this.cachedToken.accessToken;
    }

    const assertion = this.createSignedJwt(sa);
    const tokenUri = sa.token_uri || 'https://oauth2.googleapis.com/token';
    const { data } = await axios.post(
      tokenUri,
      new URLSearchParams({
        grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
        assertion,
      }).toString(),
      {
        headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
        timeout: 10_000,
      },
    );

    const accessToken = String(data?.access_token || '');
    const expiresIn = Math.max(60, Number(data?.expires_in) || 3600);
    if (!accessToken) throw new Error('Google OAuth2 response missing access_token');

    this.cachedToken = {
      accessToken,
      expiresAt: Date.now() + expiresIn * 1000,
    };
    return accessToken;
  }

  private sanitizeDataMap(input?: Record<string, unknown>): Record<string, string> {
    const out: Record<string, string> = {};
    if (!input || typeof input !== 'object') return out;
    for (const [k, v] of Object.entries(input).slice(0, 20)) {
      if (v === undefined || v === null) continue;
      out[String(k).slice(0, 64)] = String(v).slice(0, 512);
    }
    return out;
  }

  async sendToUser(
    userId: string,
    payload: PushMessagePayload,
  ): Promise<{ configured: boolean; sent: number; failed: number; pruned: number }> {
    const sa = this.loadServiceAccount();
    if (!sa) {
      return { configured: false, sent: 0, failed: 0, pruned: 0 };
    }

    const docs = await this.prisma.clientDocument.findMany({
      where: { userId, kind: 'device_tokens' },
      take: 25,
    });

    const tokenDocs = docs
      .map((doc) => {
        const d = (doc.data || {}) as Record<string, any>;
        const token = String(d.fcm_token || d.token || '').trim();
        const isActive = d.is_active !== false;
        return token && isActive ? { id: doc.id, token } : null;
      })
      .filter((x): x is { id: string; token: string } => x !== null);

    if (!tokenDocs.length) {
      return { configured: true, sent: 0, failed: 0, pruned: 0 };
    }

    let accessToken: string;
    try {
      accessToken = await this.getAccessToken(sa);
    } catch (err) {
      this.logger.warn(`FCM OAuth2 token acquisition failed: ${err instanceof Error ? err.message : 'unknown'}`);
      return { configured: true, sent: 0, failed: tokenDocs.length, pruned: 0 };
    }

    const endpoint = `https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`;
    const stringData = this.sanitizeDataMap(payload.data);
    let sent = 0;
    let failed = 0;
    const staleIds: string[] = [];

    for (const entry of tokenDocs) {
      try {
        await axios.post(
          endpoint,
          {
            message: {
              token: entry.token,
              notification: {
                title: String(payload.title || '').slice(0, 200),
                body: String(payload.body || '').slice(0, 1000),
              },
              data: stringData,
              android: { priority: 'HIGH' },
            },
          },
          {
            headers: {
              Authorization: `Bearer ${accessToken}`,
              'Content-Type': 'application/json',
            },
            timeout: 8_000,
          },
        );
        sent++;
      } catch (err) {
        failed++;
        if (axios.isAxiosError(err)) {
          const details = JSON.stringify(err.response?.data || '');
          if (details.includes('UNREGISTERED') || details.includes('INVALID_ARGUMENT')) {
            staleIds.push(entry.id);
          }
        }
      }
    }

    if (staleIds.length > 0 && this.prisma.clientDocument?.deleteMany) {
      await this.prisma.clientDocument.deleteMany({ where: { id: { in: staleIds } } }).catch(() => {});
    }

    return { configured: true, sent, failed, pruned: staleIds.length };
  }
}
