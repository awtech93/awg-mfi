import { CanActivate, ExecutionContext, Injectable, UnauthorizedException } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { Reflector } from '@nestjs/core';

export interface AuthUserPayload {
  sub: string;
  email: string;
  userType: 'CLIENT' | 'STAFF' | 'COLLECTOR';
  scope: 'HQ' | 'BRANCH' | 'MULTI_BRANCH' | 'CLIENT';
  branchIds: string[];
  homeBranchId: string | null;
  permissions: string[];
}

export const IS_PUBLIC_KEY = 'isPublic';

@Injectable()
export class JwtAuthGuard implements CanActivate {
  constructor(
    private readonly jwtService: JwtService,
    private readonly reflector: Reflector,
  ) {}

  canActivate(context: ExecutionContext): boolean {
    const isPublic = this.reflector.getAllAndOverride<boolean>(IS_PUBLIC_KEY, [
      context.getHandler(),
      context.getClass(),
    ]);
    if (isPublic) return true;

    const req = context.switchToHttp().getRequest();
    const authHeader: string | undefined = req.headers?.authorization;
    if (!authHeader || !authHeader.startsWith('Bearer ')) {
      throw new UnauthorizedException('Missing or invalid bearer token.');
    }

    const token = authHeader.slice(7).trim();
    try {
      const payload = this.jwtService.verify<AuthUserPayload>(token);
      req.user = payload;
      return true;
    } catch {
      throw new UnauthorizedException('Token expired or invalid.');
    }
  }
}
