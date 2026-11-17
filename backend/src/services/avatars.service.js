import { AppError } from '../utils/app-error.js';

const MAX_BYTES = 400_000;

/**
 * Profile photos (like WhatsApp): one small square image per person.
 *
 * avatars/{userId} → { data (base64), mime, updatedAt }
 * users/{id}.avatarVersion changes on every upload, so apps refetch it.
 */
export function createAvatarsService({ store, hub, clock }) {
  async function set(userId, base64) {
    const bytes = Buffer.from(String(base64 ?? ''), 'base64');
    if (bytes.length < 100) throw AppError.validation('Choose a photo to upload.');
    if (bytes.length > MAX_BYTES) throw AppError.validation('The photo is too large. Please choose a smaller one.');
    const jpeg = bytes[0] === 0xff && bytes[1] === 0xd8;
    const png = bytes[0] === 0x89 && bytes.toString('ascii', 1, 4) === 'PNG';
    if (!jpeg && !png) throw AppError.validation('Use a JPEG or PNG photo.');

    const avatarVersion = clock().getTime();
    await store.set('avatars', userId, {
      data: bytes.toString('base64'),
      mime: png ? 'image/png' : 'image/jpeg',
      updatedAt: clock().toISOString(),
    });
    await store.update('users', userId, { avatarVersion, updatedAt: clock().toISOString() });
    hub.publish('employee', { userId, audience: 'all' });
    return avatarVersion;
  }

  async function remove(userId) {
    await store.delete('avatars', userId);
    await store.update('users', userId, { avatarVersion: null, updatedAt: clock().toISOString() });
    hub.publish('employee', { userId, audience: 'all' });
  }

  async function get(userId) {
    const doc = await store.get('avatars', userId);
    return doc ? { bytes: Buffer.from(doc.data, 'base64'), mime: doc.mime } : null;
  }

  return { set, remove, get };
}
