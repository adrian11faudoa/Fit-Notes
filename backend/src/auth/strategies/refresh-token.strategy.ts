// src/auth/strategies/refresh-token.strategy.ts
import { Injectable, UnauthorizedException } from '@nestjs/common';
import { PassportStrategy } from '@nestjs/passport';
import { ExtractJwt, Strategy } from 'passport-jwt';
import { ConfigService } from '@nestjs/config';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import * as bcrypt from 'bcryptjs';
import { RefreshToken } from '../entities/refresh-token.entity';
import { User } from '../../users/entities/user.entity';

@Injectable()
export class RefreshTokenStrategy extends PassportStrategy(
  Strategy,
  'jwt-refresh',
) {
  constructor(
    config: ConfigService,
    @InjectRepository(RefreshToken)
    private readonly tokenRepo: Repository<RefreshToken>,
    @InjectRepository(User)
    private readonly userRepo: Repository<User>,
  ) {
    super({
      jwtFromRequest: ExtractJwt.fromBodyField('refreshToken'),
      ignoreExpiration: true, // We check expiry manually
      secretOrKey: config.getOrThrow('JWT_SECRET'),
      passReqToCallback: true,
    });
  }

  async validate(req: any, payload: { sub: string }) {
    const rawToken: string = req.body?.refreshToken;
    if (!rawToken) throw new UnauthorizedException();

    const tokens = await this.tokenRepo.find({
      where: { userId: payload.sub },
    });

    for (const token of tokens) {
      const matches = await bcrypt.compare(rawToken, token.token);
      if (matches) {
        if (token.isExpired) throw new UnauthorizedException('Refresh token expired');
        const user = await this.userRepo.findOne({ where: { id: payload.sub } });
        if (!user) throw new UnauthorizedException();
        return user;
      }
    }

    throw new UnauthorizedException('Invalid refresh token');
  }
}
