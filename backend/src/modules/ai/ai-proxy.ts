import { BadGatewayException, BadRequestException, Controller, HttpException, Injectable, Post, Body, ServiceUnavailableException, UseGuards } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import axios from 'axios';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
@Injectable()
export class AiProxyService {
  private active = new Set<string>();
  private recent = new Map<string, number[]>();
  constructor(private config: ConfigService) {}
  async complete(user: string, body: any) {
    const model = body.model || this.config.get('OPENAI_DEFAULT_MODEL', 'gpt-4o-mini');
    const allowed = this.config.get<string>('OPENAI_ALLOWED_MODELS', this.config.get<string>('OPENAI_DEFAULT_MODEL', 'gpt-4o-mini')).split(',').map(x => x.trim());
    if (!allowed.includes(model) || !Array.isArray(body.messages) || !body.messages.length || body.messages.length > 100 || JSON.stringify(body.messages).length > 160000 ||
        body.messages.some((m: any) => !m || !['user', 'assistant', 'system', 'developer'].includes(m.role) || typeof m.content !== 'string')) throw new BadRequestException('Invalid model or messages');
    const maximum = body.max_completion_tokens ?? body.max_tokens ?? 2000;
    if (!Number.isInteger(maximum) || maximum < 1 || maximum > 16000 || body.stream === true ||
        (body.temperature != null && (typeof body.temperature !== 'number' || body.temperature < 0 || body.temperature > 2)) ||
        (body.response_format && !['text', 'json_object', 'json_schema'].includes(body.response_format.type))) throw new BadRequestException('Invalid completion options');
    const key = this.config.get<string>('OPENAI_API_KEY');
    if (!key) throw new ServiceUnavailableException({ error: { message: 'کلید سرویس هوش مصنوعی در تنظیمات بک‌اند وارد نشده است' } });
    const now = Date.now();
    for (const [id, history] of this.recent) if (!history.some(t => now - t < 60000)) this.recent.delete(id);
    const times = (this.recent.get(user) || []).filter(t => now - t < 60000);
    if (this.active.has(user) || times.length >= 10) throw new HttpException('AI request limit exceeded', 429);
    this.active.add(user); times.push(now); this.recent.set(user, times);
    try {
      const { data } = await axios.post(`${this.config.get('OPENAI_BASE_URL', 'https://api.openai.com/v1').replace(/\/$/, '')}/chat/completions`, {
        model, messages: body.messages.map((m: any) => ({ role: m.role, content: m.content })),
        max_completion_tokens: maximum, ...(body.temperature != null ? { temperature: body.temperature } : {}),
        ...(body.response_format ? { response_format: body.response_format } : {}), stream: false,
      }, { headers: { Authorization: `Bearer ${key}` }, timeout: 90000, maxContentLength: 4 * 1024 * 1024 });
      if (typeof data.choices?.[0]?.message?.content !== 'string') throw new Error('Invalid provider response');
      return { choices: data.choices, model: data.model, usage: data.usage };
    } catch (error) {
      if (axios.isAxiosError(error) && error.response?.status === 429) throw new HttpException({ error: { message: 'سقف درخواست سرویس هوش مصنوعی پر شده است' } }, 429);
      throw new BadGatewayException({ error: { message: 'پاسخ سرویس هوش مصنوعی دریافت نشد؛ دوباره تلاش کنید' } });
    } finally { this.active.delete(user); }
  }
}
@Controller('functions')
@UseGuards(JwtAuthGuard)
export class AiProxyController {
  constructor(private service: AiProxyService) {}
  @Post('openai-chat') complete(@CurrentUser('id') user: string, @Body() body: any) { return this.service.complete(user, body); }
}
