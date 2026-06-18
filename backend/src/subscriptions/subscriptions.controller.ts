// ================================================================
import {
  Controller, Post, Get, Body, Headers, RawBodyRequest,
  UseGuards, Request, HttpCode, HttpStatus, UnauthorizedException,
} from '@nestjs/common';
import { ApiTags, ApiBearerAuth, ApiOperation } from '@nestjs/swagger';
import { JwtAuthGuard } from '../auth/guards/jwt-auth.guard';
import { SubscriptionsService } from './subscriptions.service';
import { Req } from '@nestjs/common';
import * as crypto from 'crypto';
import { ConfigService } from '@nestjs/config';

@ApiTags('subscriptions')
@Controller('subscriptions')
export class SubscriptionsController {
  constructor(
    private readonly subscriptionsService: SubscriptionsService,
    private readonly config: ConfigService,
  ) {}

  @Get('status')
  @UseGuards(JwtAuthGuard)
  @ApiBearerAuth()
  @ApiOperation({ summary: 'Get current subscription status' })
  getStatus(@Request() req) {
    return this.subscriptionsService.getStatus(req.user.id);
  }

  @Post('verify')
  @UseGuards(JwtAuthGuard)
  @ApiBearerAuth()
  @HttpCode(HttpStatus.OK)
  @ApiOperation({ summary: 'Verify and apply a RevenueCat purchase' })
  verify(@Request() req, @Body() body: { productId: string; receiptData?: string }) {
    return this.subscriptionsService.verify(req.user.id, body.productId);
  }

  // ── RevenueCat Webhook (no auth — verified by HMAC signature) ─
  @Post('webhook/revenuecat')
  @HttpCode(HttpStatus.OK)
  @ApiOperation({ summary: 'RevenueCat server-to-server webhook' })
  async revenuecatWebhook(
    @Req() req: RawBodyRequest<Request>,
    @Headers('x-revenuecat-signature') signature: string,
    @Body() event: any,
  ) {
    // Verify RevenueCat webhook signature
    const secret = this.config.getOrThrow('REVENUECAT_WEBHOOK_SECRET');
    const expectedSig = crypto
      .createHmac('sha256', secret)
      .update(req.rawBody ?? '')
      .digest('hex');

    if (signature !== expectedSig) {
      throw new UnauthorizedException('Invalid webhook signature');
    }

    return this.subscriptionsService.handleWebhook(event);
  }
}

