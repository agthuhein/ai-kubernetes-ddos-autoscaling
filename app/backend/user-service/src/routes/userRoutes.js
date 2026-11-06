import { Router } from 'express';
import * as userController from '../controllers/userController.js';
import { requireAuth } from '../middleware/requireAuth.js';

// Protected routes (need a login token).
export const userRoutes = Router();

userRoutes.get('/api/users/me', requireAuth, userController.getMe);
