import { Body, Controller, Get, Param, Post, Query, Req } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { IsArray, IsNumber, IsOptional, IsString, Min } from 'class-validator';
import { LoansService } from './loans.service';
import { AuthUserPayload } from '../../common/guards/jwt-auth.guard';

class ApplyLoanDto {
  @IsString()
  productId!: string;

  @IsString()
  name!: string;

  @IsNumber()
  @Min(1000)
  amount!: number;

  @IsNumber()
  @Min(1)
  termMonths!: number;

  @IsOptional()
  @IsArray()
  collateralGoalIds?: string[];
}

@ApiTags('Loans')
@ApiBearerAuth()
@Controller('loans')
export class LoansController {
  constructor(private readonly loans: LoansService) {}

  @Get('products')
  products() {
    return this.loans.listProducts();
  }

  @Get()
  list(@Req() req: { user: AuthUserPayload }, @Query('branchId') branchId?: string) {
    return this.loans.listLoans(req.user, branchId);
  }

  @Post('apply')
  apply(@Body() dto: ApplyLoanDto, @Req() req: { user: AuthUserPayload }) {
    return this.loans.apply(req.user, dto);
  }

  @Post(':loanId/approve')
  approve(@Param('loanId') loanId: string, @Req() req: { user: AuthUserPayload }) {
    return this.loans.approve(req.user, loanId);
  }
}
