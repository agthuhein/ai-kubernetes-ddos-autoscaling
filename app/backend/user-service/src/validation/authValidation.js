import { BadRequestError } from '../errors/AppError.js';

const EMAIL_PATTERN = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const MAX_EMAIL_LENGTH = 190;
const MIN_PASSWORD_LENGTH = 8;
const MAX_PASSWORD_LENGTH = 72; // bcrypt only uses the first 72 bytes
const MAX_NAME_LENGTH = 100;

function readEmail(body) {
  const email =
    typeof body?.email === 'string' ? body.email.trim().toLowerCase() : '';
  if (!EMAIL_PATTERN.test(email) || email.length > MAX_EMAIL_LENGTH) {
    throw new BadRequestError('a valid email is required');
  }
  return email;
}

function readPassword(body) {
  const password = typeof body?.password === 'string' ? body.password : '';
  if (
    password.length < MIN_PASSWORD_LENGTH ||
    password.length > MAX_PASSWORD_LENGTH
  ) {
    throw new BadRequestError(
      `password must be ${MIN_PASSWORD_LENGTH}-${MAX_PASSWORD_LENGTH} characters`,
    );
  }
  return password;
}

function readName(body) {
  const name = typeof body?.name === 'string' ? body.name.trim() : '';
  if (name.length < 1 || name.length > MAX_NAME_LENGTH) {
    throw new BadRequestError(`name must be 1-${MAX_NAME_LENGTH} characters`);
  }
  return name;
}

/** POST /api/auth/register body: {email, password, name} */
export function validateRegister(body) {
  return {
    email: readEmail(body),
    password: readPassword(body),
    name: readName(body),
  };
}

/** POST /api/auth/login body: {email, password} */
export function validateLogin(body) {
  return {
    email: readEmail(body),
    password: readPassword(body),
  };
}
