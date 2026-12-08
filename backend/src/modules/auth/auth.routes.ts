import { Router } from 'express';
import z from 'zod';
import argon2 from 'argon2';
import bcrypt from 'bcryptjs';
import { env } from '../../config/env.js';
import { withConnection } from '../../shared/db/pool.js';
import { AppError } from '../../shared/errors/AppError.js';
import { requireAuth, type AuthUser } from '../../shared/middleware/auth.js';
import { clearLoginRateLimit, loginRateLimit } from '../../shared/middleware/loginRateLimit.js';
import { sendSuccess } from '../../shared/http/response.js';
import { sendFailure } from '../../shared/http/response.js';
import { accessTokenLifetimeSeconds, createAccessToken } from '../../shared/auth/accessToken.js';
import crypto from 'node:crypto';
import { pool, withTransaction } from '../../shared/db/pool.js';

const loginSchema = z.object({
  email: z.string().trim().email().max(254),
  password: z.string().min(1).max(255),
});

export const authRouter = Router();

const refreshLifetimeSeconds = 30 * 24 * 60 * 60;
const refreshCookieName = 'refresh_token';
const hashRefreshToken = (token: string) =>
  crypto.createHash('sha256').update(token).digest('hex');
const randomRefreshToken = () => crypto.randomBytes(48).toString('base64url');
const refreshCookieOptions = () => ({
  httpOnly: true,
  secure: env.cookieSecure || env.nodeEnv === 'production',
  sameSite: 'strict' as const,
  path: '/api/v1/auth',
  maxAge: refreshLifetimeSeconds * 1000,
});

const createRefreshSession = async (userId: number) => {
  const rawToken = randomRefreshToken();
  const tokenHash = hashRefreshToken(rawToken);
  const sessionId = crypto.randomUUID();
  await pool.execute(
    `INSERT INTO RefreshSessions
      (SessionId,UserId,TokenHash,IssuedAt,ExpiresAt,RevokedAt,ReplacedByTokenHash)
     VALUES (:sessionId,:userId,:tokenHash,UTC_TIMESTAMP(3),DATE_ADD(UTC_TIMESTAMP(3), INTERVAL :lifetime SECOND),NULL,NULL)`,
    { sessionId, userId, tokenHash, lifetime: refreshLifetimeSeconds },
  );
  return rawToken;
};

authRouter.post('/login', (req, res, next) => {
  res.setHeader('Cache-Control', 'no-store');
  next();
}, loginRateLimit, async (req, res, next) => {
  try {
    const input = loginSchema.parse(req.body);
    const result = await withConnection(async (db) => db.execute(
      'SELECT UserId,FullName,Email,PasswordHash,`Role`,IsActive FROM Users WHERE Email=:email LIMIT 1',
      { email: input.email },
    ));
    const row = (result[0] as Array<{
      UserId: number;
      FullName: string;
      Email: string;
      PasswordHash: string;
      Role: string;
      IsActive: number | boolean;
    }>)[0];
    if (!row || Number(row.IsActive) !== 1) {
      await argon2.hash(input.password);
      throw new AppError(401, 'Invalid email or password', 'INVALID_CREDENTIALS');
    }
    let passwordMatches = false;
    if (String(row.PasswordHash).startsWith('$argon2')) {
      passwordMatches = await argon2.verify(row.PasswordHash, input.password);
    } else {
      passwordMatches = await bcrypt.compare(input.password, row.PasswordHash);
      if (passwordMatches) {
        const passwordHash = await argon2.hash(input.password);
        await withConnection(async (db) => db.execute(
          'UPDATE Users SET PasswordHash=:passwordHash WHERE UserId=:userId',
          { userId: row.UserId, passwordHash },
        ));
      }
    }
    if (!passwordMatches) {
      throw new AppError(401, 'Invalid email or password', 'INVALID_CREDENTIALS');
    }
    const user: AuthUser = { userId: row.UserId, email: row.Email, role: row.Role, name: row.FullName };
    const accessToken = createAccessToken(user);
    const refreshToken = await createRefreshSession(user.userId);
    clearLoginRateLimit(req);
    res.cookie(refreshCookieName, refreshToken, refreshCookieOptions());
    return sendSuccess(res, {
      access_token: accessToken,
      token_type: 'Bearer',
      expires_in: accessTokenLifetimeSeconds,
      user,
    }, 200, 'Signed in successfully');
  } catch (error) {
    next(error);
  }
});

authRouter.get('/me', requireAuth, (req, res) => {
  res.setHeader('Cache-Control', 'no-store');
  return sendSuccess(res, { user: req.authUser! });
});

authRouter.post('/refresh', async (req, res, next) => {
  res.setHeader('Cache-Control', 'no-store');
  const rawToken = req.cookies?.[refreshCookieName];
  if (!rawToken || typeof rawToken !== 'string') {
    return sendFailure(res, 401, 'Session expired or invalid');
  }
  try {
    const oldHash = hashRefreshToken(rawToken);
    const rotated = await withTransaction(async (tx) => {
      const [rows] = await tx.execute(
        `SELECT s.SessionId,s.UserId,s.TokenHash,s.ExpiresAt,s.RevokedAt,
                u.FullName,u.Email,u.Role,u.IsActive
         FROM RefreshSessions s
         JOIN Users u ON u.UserId=s.UserId
         WHERE s.TokenHash=:tokenHash
         LIMIT 1
         FOR UPDATE`,
        { tokenHash: oldHash },
      );
      const row = (rows as Array<{
        SessionId: string;
        UserId: number;
        ExpiresAt: Date;
        RevokedAt: Date | null;
        FullName: string;
        Email: string;
        Role: string;
        IsActive: number | boolean;
      }>)[0];
      if (!row || row.RevokedAt || Number(row.IsActive) !== 1
        || new Date(row.ExpiresAt).getTime() <= Date.now()) {
        throw new AppError(401, 'Session expired or invalid', 'UNAUTHENTICATED');
      }

      const newRawToken = randomRefreshToken();
      const newHash = hashRefreshToken(newRawToken);
      await tx.execute(
        'UPDATE RefreshSessions SET RevokedAt=UTC_TIMESTAMP(3),ReplacedByTokenHash=:newHash WHERE SessionId=:sessionId',
        { newHash, sessionId: row.SessionId },
      );
      await tx.execute(
        `INSERT INTO RefreshSessions
          (SessionId,UserId,TokenHash,IssuedAt,ExpiresAt,RevokedAt,ReplacedByTokenHash)
         VALUES (:newSessionId,:userId,:newHash,UTC_TIMESTAMP(3),DATE_ADD(UTC_TIMESTAMP(3), INTERVAL :lifetime SECOND),NULL,NULL)`,
        {
          newSessionId: crypto.randomUUID(),
          userId: row.UserId,
          newHash,
          lifetime: refreshLifetimeSeconds,
        },
      );
      return {
        rawToken: newRawToken,
        user: {
          userId: row.UserId,
          email: row.Email,
          role: row.Role,
          name: row.FullName,
        } satisfies AuthUser,
      };
    });
    res.cookie(refreshCookieName, rotated.rawToken, refreshCookieOptions());
    const accessToken = createAccessToken(rotated.user);
    return sendSuccess(res, {
      access_token: accessToken,
      token_type: 'Bearer',
      expires_in: accessTokenLifetimeSeconds,
      user: rotated.user,
    }, 200, 'Access token renewed');
  } catch (error) {
    if (error instanceof AppError) return sendFailure(res, 401, 'Session expired or invalid');
    return next(error);
  }
});

authRouter.post('/logout', async (req, res) => {
  res.setHeader('Cache-Control', 'no-store');
  const rawToken = req.cookies?.[refreshCookieName];
  if (rawToken && typeof rawToken === 'string') {
    await pool.execute(
      'UPDATE RefreshSessions SET RevokedAt=UTC_TIMESTAMP(3) WHERE TokenHash=:tokenHash AND RevokedAt IS NULL',
      { tokenHash: hashRefreshToken(rawToken) },
    );
  }
  res.clearCookie(refreshCookieName, {
    httpOnly: true,
    secure: env.cookieSecure || env.nodeEnv === 'production',
    sameSite: 'strict',
    path: '/api/v1/auth',
  });
  return sendSuccess(res, {}, 200, 'Signed out on this device');
});
