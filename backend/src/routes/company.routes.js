import { Router } from 'express';

import { requireAuth } from '../middleware/auth.js';
import { validateBody } from '../middleware/validate.js';
import { chatMessageSchema } from '../validation/schemas.js';

/** Company information every signed-in user can read: /api/* */
export function companyRoutes({ auth, settings, holidays, announcements, users, avatars, chat }) {
  const router = Router();
  router.use(requireAuth(auth));

  router.get('/settings', async (_req, res) => {
    res.json({ settings: await settings.get() });
  });

  router.get('/holidays', async (req, res) => {
    const year = /^\d{4}$/.test(req.query.year ?? '') ? req.query.year : undefined;
    res.json({ holidays: await holidays.list(year) });
  });

  router.get('/announcements', async (_req, res) => {
    res.json({ announcements: await announcements.list() });
  });

  router.get('/directory', async (_req, res) => {
    res.json({ people: await users.directory() });
  });

  /** Someone's profile photo (404 when they have none: show initials). */
  router.get('/avatars/:userId', async (req, res) => {
    const photo = await avatars.get(req.params.userId);
    if (!photo) return res.status(404).json({ error: { code: 'NO_PHOTO', message: 'No photo.' } });
    res.set('Cache-Control', 'private, max-age=300');
    res.type(photo.mime).send(photo.bytes);
  });

  // ---- team chat ----------------------------------------------------------------
  router.get('/chat', async (_req, res) => {
    res.json({ messages: await chat.list() });
  });

  router.post('/chat', validateBody(chatMessageSchema), async (req, res) => {
    res.status(201).json({ message: await chat.post(req.user, req.body.text) });
  });

  router.delete('/chat/:id', async (req, res) => {
    await chat.remove(req.user, req.params.id);
    res.json({ ok: true });
  });

  return router;
}
