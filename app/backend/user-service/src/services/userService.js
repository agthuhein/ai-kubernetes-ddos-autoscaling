import bcrypt from 'bcrypt';
import jwt from 'jsonwebtoken';
import { config } from '../config.js';
import * as userRepository from '../repositories/userRepository.js';
import { toUserResponse } from '../dto/userDto.js';
import {
  ConflictError,
  NotFoundError,
  UnauthorizedError,
} from '../errors/AppError.js';

const DUMMY_PASSWORD_HASH =
  '$2b$10$uokaZGMY/xjmfjWNFNIsOeGhS1I8RLQZA0yfVtUVuFj8/vngUZUP6';

//Create a new account
export async function register({ email, password, name }) {
  const passwordHash = await bcrypt.hash(password, config.bcryptRounds);
  try {
    const user = await userRepository.create({ email, passwordHash, name });
    return toUserResponse(user);
  } catch (err) {
    if (err.code === 'ER_DUP_ENTRY') {
      throw new ConflictError('email is already registered');
    }
    throw err;
  }
}
//Create email
export async function login({ email, password }) {
  const user = await userRepository.findByEmail(email);
  const hashToCheck = user ? user.password_hash : DUMMY_PASSWORD_HASH;

  const passwordMatches = await bcrypt.compare(password, hashToCheck);
  if (!user || !passwordMatches) {
    throw new UnauthorizedError('invalid email or password');
  }

  const token = jwt.sign(
    { sub: String(user.id), email: user.email }, // "sub" = subject = user id
    config.jwt.secret,
    { algorithm: 'HS256', expiresIn: config.jwt.expiresInSeconds },
  );

  return {
    token,
    tokenType: 'Bearer',
    expiresIn: config.jwt.expiresInSeconds,
  };
}

//login user profile
export async function getProfile(userId) {
  const user = await userRepository.findById(userId);
  if (!user) {
    throw new NotFoundError(`user ${userId} not found`);
  }
  return toUserResponse(user);
}
