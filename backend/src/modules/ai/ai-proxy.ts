import { BadGatewayException, BadRequestException, Controller, HttpException, Injectable, Post, Body, ServiceUnavailableException, UseGuards } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import axios from 'axios';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { FinanceService } from '../finance/finance.service';
import { FinanceSessionGuard } from '../finance/finance-session.guard';
const TOOL_NAMES = new Set(['get_today_workout', 'get_nutrition_today', 'get_weight_trend', 'get_muscle_heatmap', 'get_recovery_status']);
function toolCalls(value: any) {
  if (!Array.isArray(value) || !value.length || value.length > 5 || value.some(c => !c || c.type !== 'function' || typeof c.id !== 'string' || c.id.length > 150 ||
    !TOOL_NAMES.has(c.function?.name) || typeof c.function?.arguments !== 'string' || c.function.arguments.length > 8000)) throw new BadRequestException('Invalid tool calls');
  return value.map(c => ({ id: c.id, type: 'function', function: { name: c.function.name, arguments: c.function.arguments } }));
}
function messages(value: any) {
  if (!Array.isArray(value) || !value.length || value.length > 100 || JSON.stringify(value).length > 160000) throw new BadRequestException('Invalid messages');
  const calls = new Set<string>();
  return value.map(m => {
    if (!m || !['user', 'assistant', 'system', 'developer', 'tool'].includes(m.role)) throw new BadRequestException('Invalid message role');
    const tools = m.role === 'assistant' && m.tool_calls ? toolCalls(m.tool_calls) : undefined;
    if (typeof m.content !== 'string' && !(m.content == null && tools)) throw new BadRequestException('Invalid message content');
    if (m.role === 'tool' && (!calls.has(m.tool_call_id) || typeof m.tool_call_id !== 'string')) throw new BadRequestException('Invalid tool result');
    for (const call of tools || []) calls.add(call.id);
    return { role: m.role, content: m.content ?? null, ...(tools ? { tool_calls: tools } : {}), ...(m.role === 'tool' ? { tool_call_id: m.tool_call_id } : {}) };
  });
}
@Injectable()
export class AiProxyService {
  private active = new Set<string>();
  private recent = new Map<string, number[]>();
  constructor(private config: ConfigService, private finance: FinanceService) {}
  async complete(user: string, body: any) {
    const model = body.model || this.config.get('OPENAI_DEFAULT_MODEL', 'gpt-4o-mini');
    const allowed = this.config.get<string>('OPENAI_ALLOWED_MODELS', this.config.get<string>('OPENAI_DEFAULT_MODEL', 'gpt-4o-mini')).split(',').map(x => x.trim());
    if (!allowed.includes(model)) throw new BadRequestException('Invalid model');
    const normalized = messages(body.messages);
    let tools: any[] | undefined;
    if (body.tools != null) {
      if (!Array.isArray(body.tools) || body.tools.length > 5 || body.tools.some(t => t?.type !== 'function' || !TOOL_NAMES.has(t.function?.name))) throw new BadRequestException('Invalid tools');
      tools = body.tools.map(t => ({ type: 'function', function: { name: t.function.name, description: String(t.function.description || '').slice(0, 500), parameters: { type: 'object', properties: {}, additionalProperties: false } } }));
    }
    if (body.tool_choice != null && !['auto', 'none', 'required'].includes(body.tool_choice)) throw new BadRequestException('Invalid tool choice');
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
      if (body.feature === 'progress_analysis') await this.finance.authorizeProgressCloud(user, body.requestKey);
      else if (body.feature === 'coach_chat') await this.finance.authorizeCoachChat(user, body.requestKey);
      else await this.finance.requireAiAccess(user);
      const { data } = await axios.post(`${this.config.get('OPENAI_BASE_URL', 'https://api.openai.com/v1').replace(/\/$/, '')}/chat/completions`, {
        model, messages: normalized,
        ...(tools?.length ? { tools, ...(body.tool_choice ? { tool_choice: body.tool_choice } : {}) } : {}),
        max_completion_tokens: maximum, ...(body.temperature != null ? { temperature: body.temperature } : {}),
        ...(body.response_format ? { response_format: body.response_format } : {}), stream: false,
      }, { headers: { Authorization: `Bearer ${key}` }, timeout: 90000, maxContentLength: 4 * 1024 * 1024 });
      const reply = data.choices?.[0]?.message;
      if (reply?.tool_calls) toolCalls(reply.tool_calls);
      if (typeof reply?.content !== 'string' && !reply?.tool_calls?.length) throw new Error('Invalid provider response');
      return { choices: data.choices, model: data.model, usage: data.usage };
    } catch (error) {
      if (error instanceof HttpException) throw error;
      if (axios.isAxiosError(error) && error.response?.status === 429) throw new HttpException({ error: { message: 'سقف درخواست سرویس هوش مصنوعی پر شده است' } }, 429);
      throw new BadGatewayException({ error: { message: 'پاسخ سرویس هوش مصنوعی دریافت نشد؛ دوباره تلاش کنید' } });
    } finally { this.active.delete(user); }
  }
}
@Controller('functions')
@UseGuards(JwtAuthGuard, FinanceSessionGuard)
export class AiProxyController {
  constructor(private service: AiProxyService) {}
  @Post('openai-chat') complete(@CurrentUser('id') user: string, @Body() body: any) { return this.service.complete(user, body); }
}
