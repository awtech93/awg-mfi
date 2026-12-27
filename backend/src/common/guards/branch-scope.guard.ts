import {
  CanActivate,
  ExecutionContext,
  ForbiddenException,
  Injectable,
  SetMetadata,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { AuthUserPayload } from './jwt-auth.guard';

export const HQ_ONLY_KEY = 'hqOnly';
export const HqOnly = () => SetMetadata(HQ_ONLY_KEY, true);

/**
 * Zero-trust server-side HQ vs. Branch isolation helper.
 *
 * - HQ staff receive `null` (unrestricted / all branches) when no explicit branchId
 *   filter is passed, or `[requestedBranchId]` when drilling into one branch.
 * - Branch / Multi-Branch / Collector users can ONLY ever access their own
 *   authorized `branchIds`. Requesting any other branch immediately throws `403`.
 */
export function resolveAuthorizedBranchIds(
  user: AuthUserPayload,
  requestedBranchId?: string | null,
): string[] | null {
  const cleanRequested = requestedBranchId?.trim() || null;

  if (user.scope === 'HQ' || user.branchIds.includes('*')) {
    return cleanRequested ? [cleanRequested] : null;
  }

  const allowed = user.branchIds.filter(Boolean);
  if (allowed.length === 0) {
    throw new ForbiddenException('No branch assignment found for this account.');
  }

  if (cleanRequested) {
    if (!allowed.includes(cleanRequested)) {
      throw new ForbiddenException(
        `Cross-branch access denied for branch ${cleanRequested}.`,
      );
    }
    return [cleanRequested];
  }

  return allowed;
}

export function assertCanAccessBranch(
  user: AuthUserPayload,
  targetBranchId: string,
): void {
  if (user.scope === 'HQ' || user.branchIds.includes('*')) return;
  if (!user.branchIds.includes(targetBranchId)) {
    throw new ForbiddenException(
      `Cross-branch access denied: branch ${targetBranchId} is outside your assigned scope.`,
    );
  }
}

@Injectable()
export class BranchScopeGuard implements CanActivate {
  constructor(private readonly reflector: Reflector) {}

  canActivate(context: ExecutionContext): boolean {
    const hqOnly = this.reflector.getAllAndOverride<boolean>(HQ_ONLY_KEY, [
      context.getHandler(),
      context.getClass(),
    ]);

    const req = context.switchToHttp().getRequest();
    const user: AuthUserPayload | undefined = req.user;
    if (!user) return true;

    if (hqOnly && user.scope !== 'HQ' && !user.branchIds.includes('*')) {
      throw new ForbiddenException('This action is restricted to MFI Headquarters staff.');
    }

    const requestedBranchId =
      (req.headers?.['x-branch-id'] as string | undefined) ||
      (req.query?.branchId as string | undefined) ||
      (req.params?.branchId as string | undefined) ||
      (req.body?.branchId as string | undefined);

    if (requestedBranchId && user.userType !== 'CLIENT') {
      assertCanAccessBranch(user, requestedBranchId);
    }

    req.authorizedBranchIds =
      user.userType === 'CLIENT'
        ? user.homeBranchId
          ? [user.homeBranchId]
          : []
        : resolveAuthorizedBranchIds(user, requestedBranchId);

    return true;
  }
}
