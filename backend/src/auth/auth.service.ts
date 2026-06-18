// ================================================================
import {
  Injectable, UnauthorizedException, ConflictException, BadRequestException,
} from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { JwtService } from '@nestjs/jwt';
import { ConfigService } from '@nestjs/config';
import * as bcrypt from 'bcryptjs';
import { OAuth2Client } from 'google-auth-library';
import * as appleSignin from 'apple-signin-auth';
import { v4 as uuidv4 } from 'uuid';
import { User } from '../users/entities/user.entity';
import { RefreshToken } from './entities/refresh-token.entity';
import { RegisterDto } from './dto/register.dto';
import { LoginDto } from './dto/login.dto';
import { GoogleAuthDto } from './dto/google-auth.dto';
import { AppleAuthDto } from './dto/apple-auth.dto';

@Injectable()
export class AuthService {
  private readonly googleClient: OAuth2Client;

  constructor(
    @InjectRepository(User) private readonly userRepo: Repository<User>,
    @InjectRepository(RefreshToken) private readonly tokenRepo: Repository<RefreshToken>,
    private readonly jwtService: JwtService,
    private readonly config: ConfigService,
  ) {
    this.googleClient = new OAuth2Client(config.getOrThrow('GOOGLE_CLIENT_ID'));
  }

  // ── Register ────────────────────────────────────────────────
  async register(dto: RegisterDto) {
    const exists = await this.userRepo.findOne({ where: { email: dto.email } });
    if (exists) throw new ConflictException('Email already registered');

    const passwordHash = await bcrypt.hash(dto.password, 12);
    const user = this.userRepo.create({
      email: dto.email.toLowerCase(),
      displayName: dto.displayName,
      passwordHash,
      authProvider: 'email',
    });
    await this.userRepo.save(user);

    return this._issueTokens(user, dto.deviceId ?? 'default');
  }

  // ── Login ───────────────────────────────────────────────────
  async login(dto: LoginDto) {
    const user = await this.userRepo.findOne({
      where: { email: dto.email.toLowerCase() },
    });
    if (!user || !user.passwordHash) {
      throw new UnauthorizedException('Invalid credentials');
    }
    const valid = await bcrypt.compare(dto.password, user.passwordHash);
    if (!valid) throw new UnauthorizedException('Invalid credentials');

    return this._issueTokens(user, dto.deviceId ?? 'default');
  }

  // ── Google Sign-In ──────────────────────────────────────────
  async googleAuth(dto: GoogleAuthDto) {
    const ticket = await this.googleClient.verifyIdToken({
      idToken: dto.idToken,
      audience: this.config.getOrThrow('GOOGLE_CLIENT_ID'),
    });
    const payload = ticket.getPayload();
    if (!payload?.sub) throw new UnauthorizedException('Invalid Google token');

    let user = await this.userRepo.findOne({
      where: { authProvider: 'google', providerId: payload.sub },
    });

    if (!user) {
      // Also check by email in case user previously registered with email
      user = await this.userRepo.findOne({ where: { email: payload.email } });
      if (user) {
        user.authProvider = 'google';
        user.providerId = payload.sub;
        if (!user.avatarUrl && payload.picture) user.avatarUrl = payload.picture;
      } else {
        user = this.userRepo.create({
          email: payload.email,
          displayName: payload.name ?? payload.email?.split('@')[0],
          avatarUrl: payload.picture,
          authProvider: 'google',
          providerId: payload.sub,
        });
      }
      await this.userRepo.save(user);
    }

    return this._issueTokens(user, dto.deviceId ?? 'default');
  }

  // ── Apple Sign-In ────────────────────────────────────────────
  async appleAuth(dto: AppleAuthDto) {
    const applePayload = await appleSignin.verifyIdToken(dto.identityToken, {
      audience: this.config.getOrThrow('APPLE_CLIENT_ID'),
      ignoreExpiration: false,
    });

    const appleUserId = applePayload.sub;
    let user = await this.userRepo.findOne({
      where: { authProvider: 'apple', providerId: appleUserId },
    });

    if (!user) {
      const email = applePayload.email ?? `${appleUserId}@privaterelay.appleid.com`;
      user = this.userRepo.create({
        email,
        displayName: dto.firstName
          ? `${dto.firstName} ${dto.lastName ?? ''}`.trim()
          : email.split('@')[0],
        authProvider: 'apple',
        providerId: appleUserId,
      });
      await this.userRepo.save(user);
    }

    return this._issueTokens(user, dto.deviceId ?? 'default');
  }

  // ── Refresh Tokens ───────────────────────────────────────────
  async refresh(rawToken: string) {
    const hashed = await this._hashToken(rawToken);
    const tokenRecord = await this.tokenRepo.findOne({
      where: { token: hashed },
      relations: ['user'],
    });

    if (!tokenRecord || tokenRecord.isExpired) {
      throw new UnauthorizedException('Invalid or expired refresh token');
    }

    // Rotate: delete old, issue new
    await this.tokenRepo.delete(tokenRecord.id);
    return this._issueTokens(tokenRecord.user, tokenRecord.deviceId);
  }

  // ── Logout ──────────────────────────────────────────────────
  async logout(userId: string, deviceId: string) {
    await this.tokenRepo.delete({ userId, deviceId });
  }

  async logoutAll(userId: string) {
    await this.tokenRepo.delete({ userId });
  }

  // ── Validate JWT payload (used by JwtStrategy) ───────────────
  async validateUser(userId: string): Promise<User> {
    const user = await this.userRepo.findOne({ where: { id: userId } });
    if (!user || user.deletedAt) throw new UnauthorizedException();
    return user;
  }

  // ── Private helpers ──────────────────────────────────────────
  private async _issueTokens(user: User, deviceId: string) {
    const payload = { sub: user.id, email: user.email };

    const accessToken = this.jwtService.sign(payload);

    // Refresh token: 30-day opaque token stored hashed in DB
    const rawRefresh = uuidv4() + uuidv4();
    const hashedRefresh = await this._hashToken(rawRefresh);

    const expiresAt = new Date();
    expiresAt.setDate(expiresAt.getDate() + 30);

    // Upsert: one refresh token per device
    await this.tokenRepo.upsert(
      {
        userId: user.id,
        deviceId,
        token: hashedRefresh,
        expiresAt,
      },
      { conflictPaths: ['userId', 'deviceId'] },
    );

    return {
      user: {
        id: user.id,
        email: user.email,
        displayName: user.displayName,
        avatarUrl: user.avatarUrl,
        isPremium: user.isPremium,
        subscriptionTier: user.subscriptionTier,
      },
      accessToken,
      refreshToken: rawRefresh,
    };
  }

  private async _hashToken(token: string): Promise<string> {
    return bcrypt.hash(token, 8);
  }
}

