import type { NextFunction, Request, Response } from 'express';
import { verifyAccessToken, type AuthUser } from '../auth/accessToken.js';
import { AppError } from '../errors/AppError.js';

export type { AuthUser } from '../auth/accessToken.js';
declare global {
  namespace Express {
    interface Request {
      authUser?: AuthUser;
    }
  }
}

export const requireAuth = (req: Request, _res: Response, next: NextFunction) => {
  const authorization = req.get('authorization');
  const match = authorization?.match(/^Bearer ([^\s]+)$/i);
  const token = match?.[1];
  if (!token) return next(new AppError(401, 'Authentication required', 'UNAUTHENTICATED'));
  try {
    req.authUser = verifyAccessToken(token);
    return next();
  } catch {
    return next(new AppError(401, 'Session expired or invalid', 'UNAUTHENTICATED'));
  }
};

export const requireRole = (...roles: string[]) => (req: Request, _res: Response, next: NextFunction) =>
  req.authUser && roles.some((role) => role.toLowerCase() === req.authUser?.role.toLowerCase())
    ? next()
    : next(new AppError(403, 'Insufficient permissions', 'FORBIDDEN'));
