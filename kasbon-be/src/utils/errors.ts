export class AppError extends Error {
  constructor(
    public readonly status: number,
    public readonly code: string,
    message: string,
  ) {
    super(message)
    this.name = 'AppError'
  }
}

export const badRequest = (message: string, code = 'INVALID_REQUEST') =>
  new AppError(400, code, message)

export const unauthorized = (message: string, code = 'UNAUTHORIZED') =>
  new AppError(401, code, message)

export const forbidden = (message: string, code = 'FORBIDDEN') =>
  new AppError(403, code, message)

export const tooMany = (message: string, code = 'RATE_LIMITED') =>
  new AppError(429, code, message)

export const serviceUnavailable = (message: string, code = 'SERVICE_UNAVAILABLE') =>
  new AppError(503, code, message)
