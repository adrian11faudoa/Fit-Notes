// ================================================================
import { Injectable, CanActivate, ExecutionContext, ForbiddenException } from '@nestjs/common';

@Injectable()
export class PremiumGuard implements CanActivate {
  canActivate(context: ExecutionContext): boolean {
    const user = context.switchToHttp().getRequest().user;
    if (!user?.isPremium) {
      throw new ForbiddenException('This feature requires a Pro subscription');
    }
    return true;
  }
}
