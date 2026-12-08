import type { NextFunction, Request, Response } from 'express';
import { ZodError } from 'zod';
import { AppError } from '../errors/AppError.js';
import { sendFailure } from '../http/response.js';

export const errorHandler = (error: unknown, _req: Request, res: Response, _next: NextFunction) => {
  if (error instanceof SyntaxError && 'status' in error && error.status === 400 && 'body' in error) {
    return sendFailure(res, 400, 'Malformed JSON request body');
  }
  if (error instanceof Error && 'status' in error && error.status === 413) {
    return sendFailure(res, 413, 'Request body exceeds the 1 MiB limit');
  }
  if (error instanceof ZodError) {
    return sendFailure(res, 422, 'Validation failed');
  }
  if (error instanceof AppError) {
    return sendFailure(res, error.status, error.message);
  }
  console.error('Unhandled API error', {
    name: error instanceof Error ? error.name : 'UnknownError',
  });
  return sendFailure(res, 500, 'Unexpected server error');
};
