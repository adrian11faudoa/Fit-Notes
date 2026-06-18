// ================================================================
import { Injectable, Logger } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { ConfigService } from '@nestjs/config';
import { User } from '../users/entities/user.entity';
import axios from 'axios';

const PRODUCT_TIER_MAP: Record<string, string> = {
  fitforge_pro_monthly: 'pro_monthly',
  fitforge_pro_yearly: 'pro_yearly',
  fitforge_lifetime: 'lifetime',
};

@Injectable()
export class SubscriptionsService {
  private readonly logger = new Logger(SubscriptionsService.name);

  constructor(
    @InjectRepository(User) private readonly userRepo: Repository<User>,
    private readonly config: ConfigService,
  ) {}

  async getStatus(userId: string) {
    const user = await this.userRepo.findOne({ where: { id: userId } });
    return {
      tier: user?.subscriptionTier ?? 'free',
      isPremium: user?.isPremium ?? false,
      expiresAt: user?.subscriptionExpiresAt ?? null,
    };
  }

  async verify(userId: string, productId: string) {
    // Fetch subscriber info from RevenueCat REST API
    const apiKey = this.config.getOrThrow('REVENUECAT_API_KEY');

    try {
      const response = await axios.get(
        `https://api.revenuecat.com/v1/subscribers/${userId}`,
        {
          headers: {
            Authorization: `Bearer ${apiKey}`,
            'X-Platform': 'ios',  // or android — RC doesn't care for REST
          },
        },
      );

      const subscriber = response.data.subscriber;
      const entitlements = subscriber?.entitlements ?? {};
      const proEntitlement = entitlements['pro'];

      if (proEntitlement && proEntitlement.expires_date) {
        const expiresAt = new Date(proEntitlement.expires_date);
        const isActive = expiresAt > new Date();
        const productId = proEntitlement.product_identifier;
        const tier = PRODUCT_TIER_MAP[productId] ?? 'pro_monthly';

        await this.userRepo.update(userId, {
          isPremium: isActive,
          subscriptionTier: isActive ? tier : 'free',
          subscriptionExpiresAt: expiresAt,
          revenuecatUserId: userId,
        });

        return { tier: isActive ? tier : 'free', isPremium: isActive, expiresAt };
      }

      // Lifetime check (no expiry date)
      if (proEntitlement && !proEntitlement.expires_date) {
        await this.userRepo.update(userId, {
          isPremium: true,
          subscriptionTier: 'lifetime',
          revenuecatUserId: userId,
        });
        return { tier: 'lifetime', isPremium: true, expiresAt: null };
      }
    } catch (err) {
      this.logger.error(`RevenueCat verify failed for user ${userId}: ${err.message}`);
    }

    return { tier: 'free', isPremium: false, expiresAt: null };
  }

  async handleWebhook(event: any) {
    const eventType: string = event?.event?.type;
    const appUserId: string = event?.event?.app_user_id;
    const productId: string = event?.event?.product_id;
    const expiresAt: string | null = event?.event?.expiration_at_ms
      ? new Date(event.event.expiration_at_ms).toISOString()
      : null;

    this.logger.log(`RevenueCat webhook: ${eventType} for user ${appUserId}`);

    if (!appUserId) return { received: true };

    switch (eventType) {
      case 'INITIAL_PURCHASE':
      case 'RENEWAL':
      case 'UNCANCELLATION': {
        const tier = PRODUCT_TIER_MAP[productId] ?? 'pro_monthly';
        const isLifetime = tier === 'lifetime';
        await this.userRepo.update(
          { revenuecatUserId: appUserId },
          {
            isPremium: true,
            subscriptionTier: tier,
            subscriptionExpiresAt: isLifetime || !expiresAt ? null : new Date(expiresAt),
          },
        );
        break;
      }

      case 'CANCELLATION':
      case 'EXPIRATION':
      case 'BILLING_ISSUE': {
        const user = await this.userRepo.findOne({
          where: { revenuecatUserId: appUserId },
        });
        // Only downgrade if not lifetime
        if (user && user.subscriptionTier !== 'lifetime') {
          const isExpired = eventType === 'EXPIRATION' || (expiresAt && new Date(expiresAt) < new Date());
          if (isExpired) {
            await this.userRepo.update(user.id, {
              isPremium: false,
              subscriptionTier: 'free',
            });
          }
        }
        break;
      }

      case 'SUBSCRIBER_ALIAS': {
        const newId = event?.event?.new_app_user_id;
        if (newId) {
          await this.userRepo.update(
            { revenuecatUserId: appUserId },
            { revenuecatUserId: newId },
          );
        }
        break;
      }

      default:
        this.logger.debug(`Unhandled RC event type: ${eventType}`);
    }

    return { received: true };
  }
}

