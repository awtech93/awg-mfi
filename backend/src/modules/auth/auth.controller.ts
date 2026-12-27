import { BadRequestException, Controller, Post, Get, Body, Req, UnauthorizedException, ConflictException } from '@nestjs/common';
import { ApiTags, ApiBearerAuth } from '@nestjs/swagger';
import { JwtService } from '@nestjs/jwt';
import * as bcrypt from 'bcryptjs';
import { IsEmail, IsOptional, IsString, MinLength } from 'class-validator';
import { PrismaService } from '../../common/prisma.service';
import { Public } from '../../common/public.decorator';
import { AuthUserPayload } from '../../common/guards/jwt-auth.guard';

class SignInDto {
  @IsEmail()
  email!: string;

  @IsString()
  @MinLength(6)
  password!: string;
}

class ClientSignUpDto {
  @IsEmail()
  email!: string;

  @IsString()
  @MinLength(6)
  password!: string;

  @IsString()
  @MinLength(2)
  fullName!: string;

  @IsOptional()
  @IsString()
  phone?: string;

  @IsString()
  homeBranchId!: string;
}

@ApiTags('Auth')
@Controller('auth')
export class AuthController {
  constructor(
    private readonly prisma: PrismaService,
    private readonly jwtService: JwtService,
  ) {}

  private buildTokens(payload: AuthUserPayload) {
    const accessToken = this.jwtService.sign(payload, { expiresIn: '2h' });
    const refreshToken = this.jwtService.sign(
      { sub: payload.sub, type: 'refresh' },
      { expiresIn: '14d' },
    );
    return { accessToken, refreshToken };
  }

  private async toPayload(userId: string): Promise<AuthUserPayload> {
    const user = await this.prisma.user.findUnique({
      where: { id: userId },
      include: {
        staffAssignments: { include: { role: true } },
      },
    });
    if (!user) throw new UnauthorizedException('User not found.');

    if (user.userType === 'CLIENT') {
      return {
        sub: user.id,
        email: user.email,
        userType: 'CLIENT',
        scope: 'CLIENT',
        branchIds: user.homeBranchId ? [user.homeBranchId] : [],
        homeBranchId: user.homeBranchId,
        permissions: ['client:self'],
      };
    }

    const isHq = user.staffAssignments.some((a) => a.scope === 'HQ' || a.role.isHqOnly);
    const branchIds = isHq
      ? ['*']
      : Array.from(
          new Set(
            user.staffAssignments
              .map((a) => a.branchId)
              .filter((id): id is string => Boolean(id)),
          ),
        );
    const permissions = Array.from(
      new Set(user.staffAssignments.flatMap((a) => a.role.permissions)),
    );

    return {
      sub: user.id,
      email: user.email,
      userType: user.userType,
      scope: isHq
        ? 'HQ'
        : branchIds.length > 1
          ? 'MULTI_BRANCH'
          : 'BRANCH',
      branchIds,
      homeBranchId: user.homeBranchId,
      permissions,
    };
  }

  @Public()
  @Post('login')
  async login(@Body() dto: SignInDto) {
    const user = await this.prisma.user.findUnique({
      where: { email: dto.email.trim().toLowerCase() },
      include: { homeBranch: true },
    });
    if (!user || !user.isActive) {
      throw new UnauthorizedException('Invalid credentials.');
    }

    const ok = await bcrypt.compare(dto.password, user.passwordHash);
    if (!ok) throw new UnauthorizedException('Invalid credentials.');

    const payload = await this.toPayload(user.id);
    const tokens = this.buildTokens(payload);
    const refreshHash = await bcrypt.hash(tokens.refreshToken, 8);
    await this.prisma.user.update({
      where: { id: user.id },
      data: { refreshTokenHash: refreshHash },
    });

    return {
      ...tokens,
      user: {
        id: user.id,
        email: user.email,
        fullName: user.fullName,
        phone: user.phone,
        userType: user.userType,
        scope: payload.scope,
        branchIds: payload.branchIds,
        homeBranch: user.homeBranch,
        kycStatus: user.kycStatus,
        clientCode: user.clientCode,
        language: user.language,
      },
    };
  }

  @Public()
  @Post('signup')
  async signup(@Body() dto: ClientSignUpDto) {
    const email = dto.email.trim().toLowerCase();
    const exists = await this.prisma.user.findUnique({ where: { email } });
    if (exists) throw new ConflictException('Email is already registered.');

    const branch = await this.prisma.branch.findUnique({ where: { id: dto.homeBranchId } });
    if (!branch) throw new BadRequestException('Selected home branch does not exist.');

    const passwordHash = await bcrypt.hash(dto.password, 10);
    const clientCode = `MFI-${branch.code.split('-')[0]}-${Date.now().toString().slice(-5)}`;

    const user = await this.prisma.$transaction(async (tx) => {
      const created = await tx.user.create({
        data: {
          email,
          phone: dto.phone?.trim() || null,
          passwordHash,
          fullName: dto.fullName.trim(),
          userType: 'CLIENT',
          homeBranchId: branch.id,
          clientCode,
        },
        include: { homeBranch: true },
      });
      await tx.wallet.create({
        data: { userId: created.id, currency: 'XAF', availableBalance: 0 },
      });
      return created;
    });

    const payload = await this.toPayload(user.id);
    const tokens = this.buildTokens(payload);
    return {
      ...tokens,
      user: {
        id: user.id,
        email: user.email,
        fullName: user.fullName,
        phone: user.phone,
        userType: user.userType,
        scope: payload.scope,
        homeBranch: user.homeBranch,
        clientCode: user.clientCode,
      },
    };
  }

  @ApiBearerAuth()
  @Get('me')
  async me(@Req() req: { user: AuthUserPayload }) {
    const user = await this.prisma.user.findUnique({
      where: { id: req.user.sub },
      include: { homeBranch: true, collectorProfile: true },
    });
    if (!user) throw new UnauthorizedException();
    return {
      id: user.id,
      email: user.email,
      fullName: user.fullName,
      phone: user.phone,
      userType: user.userType,
      scope: req.user.scope,
      branchIds: req.user.branchIds,
      homeBranch: user.homeBranch,
      kycStatus: user.kycStatus,
      clientCode: user.clientCode,
      language: user.language,
      collectorProfile: user.collectorProfile,
    };
  }
}
