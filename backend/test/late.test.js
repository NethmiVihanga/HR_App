// Company rule: office hours are 9:00 AM to 5:00 PM; checking in after 9:00 is late.
import assert from 'node:assert/strict';
import { test } from 'node:test';

import { lateStatus } from '../src/services/attendance.service.js';
import { DEFAULT_SETTINGS } from '../src/services/settings.service.js';

test('office hours default to 9:00 AM - 5:00 PM with no grace period', () => {
  assert.equal(DEFAULT_SETTINGS.workStart, '09:00');
  assert.equal(DEFAULT_SETTINGS.workEnd, '17:00');
  assert.equal(DEFAULT_SETTINGS.graceMinutes, 0);
});

test('checking in at or before 9:00 is on time; after 9:00 is late', () => {
  assert.equal(lateStatus('08:45', DEFAULT_SETTINGS), 'present');
  assert.equal(lateStatus('09:00', DEFAULT_SETTINGS), 'present');
  assert.equal(lateStatus('09:01', DEFAULT_SETTINGS), 'late');
  assert.equal(lateStatus('10:30', DEFAULT_SETTINGS), 'late');
});
