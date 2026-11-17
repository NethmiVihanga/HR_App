import { inBackground } from '../utils/background.js';
import { AppError } from '../utils/app-error.js';

const HISTORY_DAYS = 30;

/**
 * One group chat for everyone at i4Matrix.
 *
 * chatMessages/{id} → { userId, name, text, createdAt }
 *
 * New messages are broadcast live ('chat' event) and pushed to everyone
 * else's phone, like a WhatsApp group.
 */
export function createChatService({ store, hub, clock, users, notifications }) {
  async function list(limit = 100) {
    const since = new Date(clock().getTime() - HISTORY_DAYS * 86_400_000).toISOString();
    const recent = await store.find('chatMessages', [['createdAt', '>=', since]]);
    recent.sort((a, b) => a.createdAt.localeCompare(b.createdAt));
    return recent.slice(-limit);
  }

  async function post(actor, text) {
    const body = String(text ?? '').trim();
    if (!body) throw AppError.validation('Type a message.');
    const user = await users.mustGet(actor.id);
    const message = {
      userId: user.id,
      name: user.fullName,
      role: user.role,
      text: body,
      createdAt: clock().toISOString(),
    };
    const id = await store.create('chatMessages', null, message);
    hub.publish('chat', { audience: 'all' });
    if (notifications) {
      inBackground(
        () => notifications.pushToEveryone({ type: 'chat', title: `${user.fullName} · Team chat`, body }, { except: user.id }),
        'chat push',
      );
    }
    return { id, ...message };
  }

  async function remove(actor, id) {
    const msg = await store.get('chatMessages', id);
    if (!msg) throw AppError.notFound('Message not found.');
    if (msg.userId !== actor.id && actor.role !== 'admin') {
      throw AppError.forbidden('You can only delete your own messages.');
    }
    await store.delete('chatMessages', id);
    hub.publish('chat', { audience: 'all' });
  }

  return { list, post, remove };
}
