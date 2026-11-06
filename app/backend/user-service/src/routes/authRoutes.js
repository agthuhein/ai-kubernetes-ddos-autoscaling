import { Router } from 'express';
import * as authController from '../controllers/authController.js';

export const authRoutes = Router();

authRoutes.post('/api/auth/register', authController.register);
authRoutes.post('/api/auth/login', authController.login);
