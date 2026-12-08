export class AppError extends Error {
  constructor(public status: number, message: string, public code = 'APP_ERROR', public details?: unknown) {
    super(message);
  }
}

export const validationError = (message: string, details?: unknown) =>
  new AppError(422, message, 'VALIDATION_ERROR', details);
