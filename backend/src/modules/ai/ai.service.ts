import { Injectable, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import axios from 'axios';
import { PrismaService } from '../../prisma/prisma.service';
import { GenerateAiPlanDto } from './dto/ai.dto';

@Injectable()
export class AiService {
  private readonly logger = new Logger(AiService.name);
  private readonly apiKey: string;
  private readonly baseUrl: string;
  private readonly defaultModel: string;

  constructor(
    private prisma: PrismaService,
    private configService: ConfigService,
  ) {
    this.apiKey = this.configService.get<string>('OPENAI_API_KEY', '');
    this.baseUrl = this.configService.get<string>('OPENAI_BASE_URL', 'https://api.openai.com/v1');
    this.defaultModel = this.configService.get<string>('OPENAI_DEFAULT_MODEL', 'gpt-4o-mini');
  }

  /**
   * AI Fitness Coach Chat.
   */
  async chatWithCoach(userId: string, userMessage: string) {
    const profile = await this.prisma.profile.findUnique({
      where: { userId },
    });

    const userContext = `
کاربر: ${profile?.displayName || 'ورزشکار'}
جنسیت: ${profile?.gender || 'نامشخص'}
قد: ${profile?.height || 175} سانتی‌متر
وزن: ${profile?.weight || 75} کیلوگرم
هدف ورزشی: ${profile?.fitnessGoal || 'تناسب اندام عمومی'}
سطح فعالیت: ${profile?.activityLevel || 'متوسط'}
    `.trim();

    const systemPrompt = `
تو مربی هوشمند و دستیار تخصصی اپلیکیشن GymAI Pro هستی.
نام تو "جیم اِی آی" است.
وظیفه تو پاسخگویی علمی، دوستانه، انگیزه‌بخش و دقیق به سوالات ورزشی، بدنسازی، تغذیه و سلامت کاربران است.
پاسخ‌ها باید به زبان فارسی روان، شیوا و خلاصه و کاربردی باشند.
اطلاعات ورزشکار:
${userContext}
    `.trim();

    let aiReply = '';
    let modelUsed = 'rule_based';

    if (this.apiKey) {
      try {
        const response = await axios.post(
          `${this.baseUrl}/chat/completions`,
          {
            model: this.defaultModel,
            messages: [
              { role: 'system', content: systemPrompt },
              { role: 'user', content: userMessage },
            ],
            temperature: 0.7,
            max_completion_tokens: 800,
          },
          {
            headers: {
              Authorization: `Bearer ${this.apiKey}`,
              'Content-Type': 'application/json',
            },
            timeout: 30000,
          },
        );
        modelUsed = response.data?.model || this.defaultModel;
        aiReply = response.data?.choices?.[0]?.message?.content || 'پاسخی دریافت نشد.';
      } catch (error) {
        this.logger.warn('OpenAI call failed; using rule-based reply');
        aiReply = this.getFallbackReply(userMessage, profile);
      }
    } else {
      aiReply = this.getFallbackReply(userMessage, profile);
    }

    // Save chat log
    await this.prisma.aiChatLog.create({
      data: {
        userId,
        userPrompt: userMessage,
        aiResponse: aiReply,
        modelUsed,
      },
    });

    return {
      message: aiReply,
      sender: 'GymAI Coach',
      source: modelUsed === 'rule_based' ? 'rule_based' : 'openai',
    };
  }

  /**
   * Generate AI Workout Program.
   */
  async generateWorkoutPlan(userId: string, dto: GenerateAiPlanDto) {
    const prompt = `برنامه تمرینی ${dto.daysPerWeek} روزه برای هدف ${dto.goal} با تجهیزات ${dto.equipment || 'باشگاه کامل'}.`;

    const chatResult = await this.chatWithCoach(
      userId,
      `لطفاً یک برنامه تمرینی کامل و گام به گام به تفکیک روزها برای من طراحی کن: ${prompt}`,
    );

    return {
      title: `برنامه هوشمند ${dto.daysPerWeek} روزه ${dto.goal}`,
      description: chatResult.message,
    };
  }

  private getFallbackReply(message: string, profile: any): string {
    const name = profile?.displayName || 'دوست عزیز';
    return (
      `سلام ${name}! من مربی هوشمند شما در GymAI Pro هستم. ` +
      `در رابطه با سوالت: برای دستیابی به بهترین نتیجه در هدف ${profile?.fitnessGoal || 'فیتنس'}، ` +
      `نظم در انجام حرکات، رعایت اصل اضافه بار تدریجی (Overload) و تامین ۱.۶ تا ۲ گرم پروتئین به ازای هر کیلو وزن بدن کلیدی است. ` +
      `هر زمان سوالی درباره تکنیک اجرای حرکات، ریکاوری یا رژیم داشتی، در کنارت هستم!`
    );
  }
}
