import * as userService from '../services/userService.js';
import {
  validateLogin,
  validateRegister,
} from '../validation/authValidation.js';

export async function register(req, res) {
  const input = validateRegister(req.body);
  const user = await userService.register(input);
  res.status(201).json(user);
}

export async function login(req, res) {
  const input = validateLogin(req.body);
  const result = await userService.login(input);
  res.json(result);
}
