import { AppError } from '../errors/AppError.js';

function sendError(res, req, status, code, message) {
  res.status(status).json({
    error: code,
    message,
    path: req.originalUrl,
    timestamp: new Date().toISOString(),
  });
}

export function notFoundHandler(req, res) {
  sendError(res, req, 404, 'not_found', 'no such endpoint');
}

export function errorHandler(err, req, res, next) {
  if (err instanceof AppError) {
    return sendError(res, req, err.status, err.code, err.message);
  }

  if (err.type === 'entity.parse.failed') {
    return sendError(
      res,
      req,
      400,
      'bad_request',
      'request body is not valid JSON',
    );
  }

  if (err.type === 'entity.too.large') {
    return sendError(
      res,
      req,
      413,
      'payload_too_large',
      'request body is too large',
    );
  }

  console.error(`Unexpected error on ${req.method} ${req.originalUrl}:`, err);
  return sendError(res, req, 500, 'internal_error', 'unexpected error');
}
