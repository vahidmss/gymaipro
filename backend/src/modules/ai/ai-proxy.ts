import {
  BadGatewayException,
  BadRequestException,
  Body,
  Controller,
  HttpException,
  Injectable,
  Logger,
  Optional,
  Post,
  ServiceUnavailableException,
  UseGuards,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import axios from 'axios';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RateLimit } from '../../common/guards/rate-limit.guard';
import { PrismaService } from '../../prisma/prisma.service';
import { FinanceSessionGuard } from '../finance/finance-session.guard';
import { FinanceService } from '../finance/finance.service';
import { AiSafetyService } from './ai-safety.service';

const TOOL_SCHEMAS: Record<string, { description: string; parameters: Record<string, unknown> }> = {
  get_today_workout: {
    description: 'Fetch today active workout session with real exercise names, sets, reps, and rest times.',
    parameters: { type: 'object', properties: {} },
  },
  get_nutrition_today: {
    description: 'Fetch today logged calories, macros, targets, and remaining nutrition budget.',
    parameters: { type: 'object', properties: {} },
  },
  get_weight_trend: {
    description: 'Fetch recent weight history and weekly trend.',
    parameters: { type: 'object', properties: {} },
  },
  get_muscle_heatmap: {
    description: 'Fetch 7-day muscle stimulus heatmap and weakest/most-trained muscle groups.',
    parameters: { type: 'object', properties: {} },
  },
  get_recovery_status: {
    description: 'Fetch current recovery score, readiness, and last night sleep.',
    parameters: { type: 'object', properties: {} },
  },
  get_active_program_full: {
    description: 'Fetch full active workout program days and exercises.',
    parameters: { type: 'object', properties: {} },
  },
  get_exercise_history: {
    description: 'Fetch recent logged weights, reps, and progression for a specific exercise.',
    parameters: {
      type: 'object',
      properties: { exercise_name: { type: 'string' } },
    },
  },
  search_iranian_foods: {
    description: 'Search Iranian food catalog by name or high-protein filter.',
    parameters: {
      type: 'object',
      properties: { query: { type: 'string' }, high_protein: { type: 'boolean' } },
    },
  },
  find_exercise_alternatives: {
    description: 'Find safe alternative exercises matching muscle group, equipment, and injuries.',
    parameters: {
      type: 'object',
      properties: { exercise_name: { type: 'string' }, muscle: { type: 'string' } },
    },
  },
};

const KNOWN_FEATURES = new Set([
  'coach_chat',
  'progress_analysis',
  'workout_generation',
  'exercise_metadata',
  'session_narrative',
  'program_modify_advice',
  'conversation_summary',
]);

const HIGH_TIER_FEATURES = new Set([
  'workout_generation',
  'progress_analysis',
  'exercise_metadata',
]);

function badRequest(message: string): never {
  throw new BadRequestException({ error: { message } });
}

function validateClientToolCalls(value: any) {
  if (
    !Array.isArray(value) ||
    !value.length ||
    value.length > 8 ||
    value.some(
      (c) =>
        !c ||
        c.type !== 'function' ||
        typeof c.id !== 'string' ||
        !c.id.trim() ||
        c.id.length > 150 ||
        !TOOL_SCHEMAS[c.function?.name] ||
        typeof c.function?.arguments !== 'string' ||
        c.function.arguments.length > 4000,
    )
  ) {
    badRequest('ساختار فراخوانی ابزار نامعتبر است');
  }
  return value.map((c) => ({
    id: c.id,
    type: 'function',
    function: { name: c.function.name, arguments: c.function.arguments },
  }));
}

function sanitizeUpstreamToolCalls(value: any) {
  if (!Array.isArray(value)) return undefined;
  const clean: any[] = [];
  for (let i = 0; i < Math.min(value.length, 6); i++) {
    const c = value[i];
    const name = String(c?.function?.name || '').trim();
    if (!TOOL_SCHEMAS[name]) continue;
    const rawId = typeof c?.id === 'string' && c.id.trim() ? c.id.trim().slice(0, 150) : `call_${Date.now()}_${i}`;
    let args = '{}';
    if (typeof c?.function?.arguments === 'string') {
      args = c.function.arguments.slice(0, 4000);
    } else if (c?.function?.arguments && typeof c.function.arguments === 'object') {
      args = JSON.stringify(c.function.arguments).slice(0, 4000);
    }
    clean.push({
      id: rawId,
      type: 'function',
      function: { name, arguments: args },
    });
  }
  return clean.length ? clean : undefined;
}

function normalizeMessages(value: any, maxTotalBytes: number) {
  if (!Array.isArray(value) || !value.length || value.length > 60 || JSON.stringify(value).length > maxTotalBytes) {
    badRequest('پیام‌های ارسالی نامعتبر یا بیش از حد طولانی هستند');
  }
  const calls = new Set<string>();
  let hasToolResult = false;
  const out = value.map((m) => {
    if (!m || !['user', 'assistant', 'system', 'developer', 'tool'].includes(m.role)) {
      badRequest('نقش پیام نامعتبر است');
    }
    // Normalize developer -> system for Gemini OpenAI-compat proxies
    const role = m.role === 'developer' ? 'system' : m.role;
    const tools = role === 'assistant' && m.tool_calls ? validateClientToolCalls(m.tool_calls) : undefined;
    if (typeof m.content !== 'string' && !(m.content == null && tools)) {
      badRequest('محتوای پیام نامعتبر است');
    }
    if (role === 'tool') {
      if (!calls.has(m.tool_call_id) || typeof m.tool_call_id !== 'string') {
        badRequest('شناسه پاسخ ابزار نامعتبر است');
      }
      hasToolResult = true;
    }
    for (const call of tools || []) calls.add(call.id);
    const content = typeof m.content === 'string' ? m.content : null;
    return {
      role,
      content,
      ...(tools ? { tool_calls: tools } : {}),
      ...(role === 'tool' ? { tool_call_id: m.tool_call_id } : {}),
    };
  });
  return { messages: out, hasToolResult };
}

function tehranDayKey(): string {
  return new Date(Date.now() + 210 * 60000).toISOString().slice(0, 10);
}

@Injectable()
export class AiProxyService {
  private readonly logger = new Logger(AiProxyService.name);
  private readonly safety = new AiSafetyService();
  private active = new Set<string>();
  private recent = new Map<string, number[]>();
  private dailyUserTokens = new Map<string, number>();
  private globalDailyTokens = { day: '', total: 0 };

  constructor(
    private config: ConfigService,
    private finance: FinanceService,
    @Optional() private prisma?: PrismaService,
  ) {}

  resolveUpstreamModel(requestedModel: string): string {
    const rawMap = String(this.config.get<string>('OPENAI_MODEL_MAP') || '').trim();
    if (!rawMap) return requestedModel;
    for (const pair of rawMap.split(',')) {
      const idx = pair.indexOf('=');
      if (idx <= 0) continue;
      const from = pair.slice(0, idx).trim();
      const to = pair.slice(idx + 1).trim();
      if (from === requestedModel && to) return to;
    }
    return requestedModel;
  }

  private selectModelForFeature(feature: string, requestedModel?: string): string {
    const defaultModel = String(this.config.get<string>('OPENAI_DEFAULT_MODEL') || 'gpt-4o-mini').trim();
    const reasoningModel = String(this.config.get<string>('OPENAI_REASONING_MODEL') || defaultModel).trim();
    const allowed = String(
      this.config.get<string>('OPENAI_ALLOWED_MODELS') || `${defaultModel},${reasoningModel}`,
    )
      .split(',')
      .map((x) => x.trim())
      .filter(Boolean);

    const candidate = (requestedModel || '').trim() || (HIGH_TIER_FEATURES.has(feature) ? reasoningModel : defaultModel);
    if (requestedModel && !allowed.includes(candidate)) {
      badRequest('مدل انتخاب‌شده مجاز نیست');
    }

    // Lock low-tier / free features to default cost-optimized model so free users cannot escalate to heavy models
    if (!HIGH_TIER_FEATURES.has(feature)) {
      return this.resolveUpstreamModel(defaultModel);
    }
    return this.resolveUpstreamModel(candidate);
  }

  private enforceTokenBudgets(user: string, paid: boolean) {
    const day = tehranDayKey();
    if (this.globalDailyTokens.day !== day) {
      this.globalDailyTokens = { day, total: 0 };
      this.dailyUserTokens.clear();
    }
    const globalLimit = Number(this.config.get('AI_GLOBAL_DAILY_TOKEN_CAP') || 10_000_000);
    if (this.globalDailyTokens.total >= globalLimit) {
      throw new ServiceUnavailableException({
        error: { message: 'ظرفیت روزانه سرویس هوش مصنوعی موقتاً تکمیل شده است؛ لطفاً بعداً تلاش کنید' },
      });
    }
    const userLimit = paid
      ? Number(this.config.get('AI_PAID_DAILY_TOKEN_CAP') || 250_000)
      : Number(this.config.get('AI_FREE_DAILY_TOKEN_CAP') || 45_000);
    const key = `${day}:${user}`;
    if ((this.dailyUserTokens.get(key) || 0) >= userLimit) {
      throw new HttpException(
        { error: { message: 'سقف مصرف منصفانه روزانه هوش مصنوعی شما تکمیل شده است؛ فردا دوباره تلاش کنید' } },
        429,
      );
    }
  }

  private recordTokenUsage(user: string, feature: string, model: string, usage: any, userPromptPreview: string, replyText: string) {
    const total = Number(usage?.total_tokens || 0);
    if (total > 0) {
      const day = tehranDayKey();
      const key = `${day}:${user}`;
      this.dailyUserTokens.set(key, (this.dailyUserTokens.get(key) || 0) + total);
      this.globalDailyTokens.total += total;
    }
    if (this.prisma?.aiChatLog?.create && feature !== 'workout_generation') {
      void this.prisma.aiChatLog
        .create({
          data: {
            userId: user,
            userPrompt: userPromptPreview.slice(0, 500),
            aiResponse: replyText.slice(0, 500),
            modelUsed: model,
            tokensUsed: total || null,
          },
        })
        .catch(() => {});
    }
  }

  async complete(user: string, body: any) {
    const rawFeature = typeof body?.feature === 'string' && body.feature.trim() ? body.feature.trim() : 'workout_generation';
    if (!KNOWN_FEATURES.has(rawFeature)) {
      badRequest('نوع سرویس هوش مصنوعی نامعتبر است');
    }

    const maxBytes = rawFeature === 'workout_generation' ? 160_000 : rawFeature === 'progress_analysis' ? 80_000 : 48_000;
    const { messages: normalized, hasToolResult } = normalizeMessages(body?.messages, maxBytes);

    let tools: any[] | undefined;
    if (body?.tools != null) {
      if (!Array.isArray(body.tools) || body.tools.length > 8 || body.tools.some((t: any) => t?.type !== 'function' || !TOOL_SCHEMAS[t.function?.name])) {
        badRequest('ابزار درخواستی مجاز نیست');
      }
      // Use server-owned canonical tool schemas (prevents prompt injection via tool descriptions and drops Gemini-hostile additionalProperties)
      tools = body.tools.map((t: any) => ({
        type: 'function',
        function: {
          name: t.function.name,
          description: TOOL_SCHEMAS[t.function.name].description,
          parameters: TOOL_SCHEMAS[t.function.name].parameters,
        },
      }));
    }
    if (body?.tool_choice != null && !['auto', 'none', 'required'].includes(body.tool_choice)) {
      badRequest('گزینه انتخاب ابزار نامعتبر است');
    }

    const maxAllowedTokens = rawFeature === 'workout_generation' ? 8192 : rawFeature === 'progress_analysis' ? 2400 : 2000;
    const maximum = body?.max_completion_tokens ?? body?.max_tokens ?? (rawFeature === 'coach_chat' ? 1200 : 2000);
    if (
      !Number.isInteger(maximum) ||
      maximum < 1 ||
      maximum > maxAllowedTokens ||
      body?.stream === true ||
      (body?.temperature != null && (typeof body.temperature !== 'number' || body.temperature < 0 || body.temperature > 2)) ||
      (body?.response_format && !['text', 'json_object'].includes(body.response_format.type))
    ) {
      badRequest('تنظیمات تولید پاسخ نامعتبر است');
    }

    const model = this.selectModelForFeature(rawFeature, body?.model);
    const key = String(this.config.get<string>('OPENAI_API_KEY') || '').trim();
    const relaySecret = String(this.config.get<string>('OPENAI_RELAY_SECRET') || '').trim();
    if (!key && !relaySecret) {
      throw new ServiceUnavailableException({ error: { message: 'کلید سرویس هوش مصنوعی در تنظیمات بک‌اند وارد نشده است' } });
    }

    // Pre-LLM deterministic red-flag medical / PED / eating-disorder guardrail (zero tokens consumed)
    if (rawFeature === 'coach_chat') {
      const safetyResult = this.safety.checkLatestUserMessage(normalized);
      if (safetyResult.blocked && safetyResult.reply) {
        this.logger.warn(`AI safety guardrail triggered (${safetyResult.category}) user=${user}`);
        return {
          choices: [{ index: 0, message: { role: 'assistant', content: safetyResult.reply }, finish_reason: 'stop' }],
          model: 'gymai-safety-guard',
          usage: { prompt_tokens: 0, completion_tokens: 0, total_tokens: 0 },
        };
      }
    }

    const now = Date.now();
    for (const [id, history] of this.recent) {
      if (!history.some((t) => now - t < 60000)) this.recent.delete(id);
    }
    const times = (this.recent.get(user) || []).filter((t) => now - t < 60000);
    if (this.active.has(user) || times.length >= 10) {
      throw new HttpException({ error: { message: 'تعداد درخواست‌های هم‌زمان هوش مصنوعی زیاد است؛ چند ثانیه دیگر تلاش کنید' } }, 429);
    }
    this.active.add(user);
    times.push(now);
    this.recent.set(user, times);

    try {
      let paid = false;
      if (rawFeature === 'progress_analysis') {
        await this.finance.authorizeProgressCloud(user, body.requestKey);
        paid = true;
      } else if (rawFeature === 'coach_chat') {
        const res = await this.finance.authorizeCoachChat(user, body.requestKey, hasToolResult);
        paid = Boolean((res as any)?.unlimited);
      } else if (rawFeature === 'workout_generation' && typeof (this.finance as any).authorizeWorkoutGeneration === 'function') {
        await (this.finance as any).authorizeWorkoutGeneration(user, body.requestKey);
        paid = true;
      } else {
        await this.finance.requireAiAccess(user, rawFeature === 'workout_generation');
        paid = true;
      }

      this.enforceTokenBudgets(user, paid);

      // Inject immutable server-owned root system prompt ahead of client context
      const upstreamMessages = [
        { role: 'system', content: this.safety.rootSystemPrompt },
        ...normalized,
      ];

      const headers: Record<string, string> = {};
      if (key) headers.Authorization = `Bearer ${key}`;
      if (relaySecret) headers['X-Relay-Secret'] = relaySecret;

      const endpoint = `${this.config.get('OPENAI_BASE_URL', 'https://api.openai.com/v1').replace(/\/$/, '')}/chat/completions`;
      const payload = {
        model,
        messages: upstreamMessages,
        ...(tools?.length ? { tools, ...(body.tool_choice ? { tool_choice: body.tool_choice } : {}) } : {}),
        max_completion_tokens: maximum,
        ...(body.temperature != null ? { temperature: body.temperature } : {}),
        ...(body.response_format ? { response_format: body.response_format } : {}),
        stream: false,
      };

      let data: any;
      for (let attempt = 0; attempt < 2; attempt++) {
        try {
          const resp = await axios.post(endpoint, payload, {
            headers,
            timeout: 90000,
            maxContentLength: 4 * 1024 * 1024,
          });
          data = resp.data;
          break;
        } catch (err) {
          const status = axios.isAxiosError(err) ? err.response?.status : undefined;
          const retryable = attempt === 0 && (status === 502 || status === 503 || status === 504 || !status);
          if (!retryable) throw err;
          this.logger.warn(`Transient upstream AI error (status=${status ?? 'network'}), retrying once`);
          await new Promise((r) => setTimeout(r, 800));
        }
      }

      const rawReply = data?.choices?.[0]?.message;
      const cleanToolCalls = rawReply?.tool_calls ? sanitizeUpstreamToolCalls(rawReply.tool_calls) : undefined;
      if (rawReply && rawReply.tool_calls) {
        if (cleanToolCalls) rawReply.tool_calls = cleanToolCalls;
        else delete rawReply.tool_calls;
      }
      if (typeof rawReply?.content !== 'string' && !cleanToolCalls?.length) {
        throw new Error('Invalid provider response');
      }

      const lastUser = [...normalized].reverse().find((m) => m.role === 'user')?.content || '';
      this.recordTokenUsage(user, rawFeature, data.model || model, data.usage, lastUser, rawReply?.content || '');

      return { choices: data.choices, model: data.model || model, usage: data.usage };
    } catch (error) {
      if (error instanceof HttpException) throw error;
      if (axios.isAxiosError(error)) {
        this.logger.warn(`Upstream AI call failed (status=${error.response?.status ?? 'network'})`);
        if (error.response?.status === 429) {
          throw new HttpException({ error: { message: 'سقف درخواست سرویس هوش مصنوعی پر شده است' } }, 429);
        }
      } else {
        this.logger.warn('Upstream AI response validation failed');
      }
      throw new BadGatewayException({ error: { message: 'پاسخ سرویس هوش مصنوعی دریافت نشد؛ دوباره تلاش کنید' } });
    } finally {
      this.active.delete(user);
    }
  }
}

@Controller('functions')
@UseGuards(JwtAuthGuard, FinanceSessionGuard)
export class AiProxyController {
  constructor(private service: AiProxyService) {}
  @RateLimit(15, 60)
  @Post('openai-chat')
  complete(@CurrentUser('id') user: string, @Body() body: any) {
    return this.service.complete(user, body);
  }
}
