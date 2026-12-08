import type { NextFunction, Request, Response } from 'express';
import { sendFailure } from '../http/response.js';

const windowMs = 15 * 60 * 1000;
const maxAttempts = 5;
const attempts = new Map<string, { count: number; resetAt: number }>();

export const loginRateLimit = (req: Request, res: Response, next: NextFunction) => {
  const now = Date.now();
  if (attempts.size > 10_000) {
    for (const [ip, entry] of attempts) {
      if (entry.resetAt <= now) attempts.delete(ip);
    }
  }
  const key = req.ip || req.socket.remoteAddress || 'unknown';
  const current = attempts.get(key);
  if (!current || current.resetAt <= now) {
    attempts.set(key, { count: 1, resetAt: now + windowMs });
    return next();
  }
  if (current.count >= maxAttempts) {
    res.setHeader('Retry-After', Math.ceil((current.resetAt - now) / 1000));
    return sendFailure(res, 429, 'Too many login attempts. Please try again later.');
  }
  current.count += 1;
  return next();
};

export const clearLoginRateLimit = (req: Request) => {
  const key = req.ip || req.socket.remoteAddress || 'unknown';
  attempts.delete(key);
};
