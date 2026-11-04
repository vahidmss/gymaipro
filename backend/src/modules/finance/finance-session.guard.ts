import {
  CanActivate,
  ExecutionContext,
  ForbiddenException,
  Injectable,
} from "@nestjs/common";
@Injectable()
export class FinanceSessionGuard implements CanActivate {
  canActivate(context: ExecutionContext): boolean {
    const request = context.switchToHttp().getRequest();
    if (
      request.body?.expectedUserId != null &&
      request.body.expectedUserId !== request.user?.id
    ) {
      throw new ForbiddenException("حساب کاربری هنگام درخواست تغییر کرد");
    }
    return true;
  }
}
