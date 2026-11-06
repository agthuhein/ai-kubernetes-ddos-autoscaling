import * as userService from '../services/userService.js';

export async function getMe(req, res) {
  const user = await userService.getProfile(req.user.id);
  res.json(user);
}
