import jwt from 'jsonwebtoken';
import { config } from '../config.js';
import { UnauthorizedError } from '../errors/AppError.js';

export function requireAuth(req, res, next) {
  const header = req.get('Authorization') ?? '';
  const [scheme, token] = header.split(' ');

  if (scheme !== 'Bearer' || !token) {
    throw new UnauthorizedError('missing Bearer token');
  }

  try {
    const payload = jwt.verify(token, config.jwt.secret, {
      algorithms: ['HS256'],
    });
    req.user = { id: Number(payload.sub), email: payload.email };
    next();
  } catch {
    throw new UnauthorizedError('invalid or expired token');
  }
}
