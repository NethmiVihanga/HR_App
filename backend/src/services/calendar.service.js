import { eachDay, weekday } from '../utils/dates.js';

export const isWorkingDay = (date, settings, holidays) =>
  settings.workingDays.includes(weekday(date)) && !holidays.has(date);

export const countWorkingDays = (start, end, settings, holidays) =>
  eachDay(start, end).filter((d) => isWorkingDay(d, settings, holidays)).length;

/** Company holidays: holidays/{YYYY-MM-DD} → { date, name }. */
export function createHolidaysService({ store, hub, clock }) {
  async function list(year) {
    const docs = year
      ? await store.findIdRange('holidays', `${year}-01-01`, `${year}-12-31`)
      : await store.list('holidays');
    return docs.map(({ date, name }) => ({ date, name })).sort((a, b) => a.date.localeCompare(b.date));
  }

  /** Map of date → holiday name for a date range. */
  async function mapBetween(start, end) {
    const docs = await store.findIdRange('holidays', start, end);
    return new Map(docs.map((h) => [h.date, h.name]));
  }

  async function add({ date, name }) {
    await store.set('holidays', date, { date, name, createdAt: clock().toISOString() });
    hub.publish('holiday', { audience: 'all' });
    return { date, name };
  }

  /** Adds several holidays in one go; dates that already have one are kept. */
  async function addMany(items) {
    const existing = new Set((await store.list('holidays')).map((h) => h.date));
    const fresh = items.filter((h) => !existing.has(h.date));
    if (fresh.length > 0) {
      const createdAt = clock().toISOString();
      await store.batch(fresh.map((h) => ({ op: 'set', col: 'holidays', id: h.date, data: { ...h, createdAt } })));
      hub.publish('holiday', { audience: 'all' });
    }
    return fresh;
  }

  async function remove(date) {
    await store.delete('holidays', date);
    hub.publish('holiday', { audience: 'all' });
  }

  return { list, mapBetween, add, addMany, remove };
}

/** Company announcements shown on every dashboard. */
export function createAnnouncementsService({ store, hub, clock }) {
  async function list(limit) {
    const docs = (await store.list('announcements')).sort((a, b) =>
      b.createdAt.localeCompare(a.createdAt),
    );
    return limit ? docs.slice(0, limit) : docs;
  }

  async function create(author, { title, body }) {
    const data = {
      title,
      body,
      authorId: author.id,
      authorName: author.fullName,
      createdAt: clock().toISOString(),
    };
    const id = await store.create('announcements', null, data);
    hub.publish('announcement', { audience: 'all' });
    return { id, ...data };
  }

  async function remove(id) {
    await store.delete('announcements', id);
    hub.publish('announcement', { audience: 'all' });
  }

  return { list, create, remove };
}
