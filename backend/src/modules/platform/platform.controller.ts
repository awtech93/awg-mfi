import { Body, Controller, Get, Post, Req } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { IsString } from 'class-validator';
import { PrismaService } from '../../common/prisma.service';
import { AuthUserPayload } from '../../common/guards/jwt-auth.guard';
import { Public } from '../../common/public.decorator';

class AdvisorPromptDto {
  @IsString()
  prompt!: string;
}

@ApiTags('Platform (Education, Notifications, Advisor, Health)')
@Controller()
export class PlatformController {
  constructor(private readonly prisma: PrismaService) {}

  @Public()
  @Get('health')
  health() {
    return { status: 'ok', service: 'awg-mfi-backend', currency: 'XAF', supabase: false };
  }

  @ApiBearerAuth()
  @Get('education/courses')
  courses() {
    return this.prisma.educationCourse.findMany({
      where: { status: 'published' },
      include: { modules: { include: { slides: true } } },
    });
  }

  @ApiBearerAuth()
  @Get('notifications')
  notifications(@Req() req: { user: AuthUserPayload }) {
    return this.prisma.notification.findMany({
      where: { userId: req.user.sub },
      orderBy: { createdAt: 'desc' },
      take: 40,
    });
  }

  @ApiBearerAuth()
  @Post('advisor/chat')
  async advisorChat(@Body() dto: AdvisorPromptDto, @Req() req: { user: AuthUserPayload }) {
    const goals = await this.prisma.goal.findMany({
      where: { userId: req.user.sub },
      include: { savingsProduct: true },
    });
    const totalSaved = goals.reduce(
      (s, g) => s + Number(g.currentPrincipal) + Number(g.accruedInterest),
      0,
    );

    const q = dto.prompt.toLowerCase();
    let reply: string;
    if (q.includes('loan') || q.includes('borrow')) {
      const maxLtv = Math.round(totalSaved * 0.8);
      reply = `Based on your current linked savings goals totaling ${totalSaved.toLocaleString()} XAF, you may qualify for up to ${maxLtv.toLocaleString()} XAF via our Savings Goal-Backed Loan (80% LTV) without breaking your savings interest.`;
    } else if (q.includes('interest') || q.includes('rate') || q.includes('product')) {
      reply =
        'Our top-yielding MFI savings products include Term Deposit (DAT) at 7.0% p.a. (6M+ lock-in), Contractual Goal Savings at 5.5% p.a., Daily Micro-Savings (Tontine) at 4.5% p.a., and Flexible Everyday Savings at 3.5% p.a. Start from "Create Goal" to link the best match to your timeline.';
    } else {
      reply = `Hello! You currently have ${goals.length} active savings goal(s) with ${totalSaved.toLocaleString()} XAF saved. I can help you choose the right MFI savings product when creating a goal, estimate your compounding interest, check savings-backed loan eligibility, or review insurance protection.`;
    }

    return { reply, engine: process.env.AI_PROVIDER ?? 'deterministic-local' };
  }
}
