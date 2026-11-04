import {
  ExceptionFilter,
  Catch,
  ArgumentsHost,
  HttpException,
  HttpStatus,
  Logger,
} from '@nestjs/common';
import { Request, Response } from 'express';
import { Prisma } from '@prisma/client';

@Catch()
export class AllExceptionsFilter implements ExceptionFilter {
  private readonly logger = new Logger(AllExceptionsFilter.name);

  catch(exception: unknown, host: ArgumentsHost) {
    const ctx = host.switchToHttp();
    const response = ctx.getResponse<Response>();
    const request = ctx.getRequest<Request>();

    let status = HttpStatus.INTERNAL_SERVER_ERROR;
    let message: string | object = 'خطای داخلی در برقراری ارتباط با سرور رخ داده است';
    let error = 'Internal Server Error';

    if (exception instanceof HttpException) {
      status = exception.getStatus();
      const res = exception.getResponse();
      if (typeof res === 'string') {
        message = res;
      } else if (typeof res === 'object' && res !== null) {
        message = (res as any).message || res;
        error = (res as any).error || error;
      }
    } else if (exception instanceof Prisma.PrismaClientKnownRequestError) {
      // Handle known Prisma errors
      switch (exception.code) {
        case 'P2002': {
          status = HttpStatus.CONFLICT;
          const target = (exception.meta?.target as string[])?.join(', ') || 'اطلاعات';
          message = `این مقدار برای فیلد (${target}) قبلاً در سیستم ثبت شده است و تکراری می‌باشد.`;
          error = 'Unique Constraint Violation';
          break;
        }
        case 'P2025': {
          status = HttpStatus.NOT_FOUND;
          message = 'رکورد مورد نظر در پایگاه‌داده یافت نشد.';
          error = 'Not Found';
          break;
        }
        case 'P2003': {
          status = HttpStatus.BAD_REQUEST;
          message = 'خطای وابستگی داده‌ها (Foreign Key Constraint).';
          error = 'Foreign Key Violation';
          break;
        }
        case 'P2024':
        case 'P2028': {
          status = HttpStatus.SERVICE_UNAVAILABLE;
          message = 'Database is busy; retry the request.';
          error = 'Database Busy';
          break;
        }
        case 'P2034': {
          status = HttpStatus.CONFLICT;
          message = 'Concurrent update; retry the request.';
          error = 'Concurrent Update';
          break;
        }
        default: {
          status = HttpStatus.INTERNAL_SERVER_ERROR;
          message = 'Database operation failed.';
          error = 'Database Error';
          break;
        }
      }
    } else if (exception instanceof Error) {
      // Internal exception text can include SQL and private input.
    }

    this.logger.error(
      `[${request.method}] ${request.path} - Status: ${status} - Error: ${JSON.stringify(message)}`,
      exception instanceof Error ? exception.stack : undefined,
    );

    response.status(status).json({
      statusCode: status,
      message,
      error,
      timestamp: new Date().toISOString(),
      path: request.path,
    });
  }
}
