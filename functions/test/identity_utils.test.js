'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const Module = require('node:module');

class MockHttpsError extends Error {
  constructor(code, message) {
    super(message);
    this.code = code;
  }
}

const originalLoad = Module._load;
Module._load = function (request, parent, isMain) {
  if (request === 'firebase-functions/v2/https') return { HttpsError: MockHttpsError };
  if (request === 'firebase-admin/firestore') {
    return {
      getFirestore: () => ({
        collection: (name) => ({
          doc: (id) => ({
            get: async () => ({
              data: () => name === 'accountBans' && id === 'banned-user' ? { active: true } : { active: false },
            }),
          }),
        }),
      }),
    };
  }
  return originalLoad.call(this, request, parent, isMain);
};

const { normalizePublicIdentifier, assertActive, validateGeneratedIdDigits, isActiveUserIdRegistryEntry } = require('../identity_utils');
Module._load = originalLoad;

test('normalizes Unicode identifiers to NFC and trims whitespace', () => {
  assert.equal(normalizePublicIdentifier('  Cafe\u0301  '), 'Café');
});

test('accepts numeric, alphanumeric, and custom readable IDs', () => {
  for (const value of ['1234567', '1234', 'Chippi_One', 'Room-Alpha.2', 'নম্বর ১২']) {
    assert.equal(normalizePublicIdentifier(value), value);
  }
});

test('rejects empty, oversized, path-like, control, and unsupported identifiers', () => {
  for (const value of ['', '   ', 'a'.repeat(33), 'room/id', 'room\\id', 'room\nname', 'room@name']) {
    assert.throws(() => normalizePublicIdentifier(value), (error) => error.code === 'invalid-argument');
  }
});

test('counts Unicode code points rather than UTF-16 code units', () => {
  const letter = String.fromCodePoint(0x10400);
  assert.equal(normalizePublicIdentifier(letter.repeat(32)), letter.repeat(32));
  assert.throws(() => normalizePublicIdentifier(letter.repeat(33)), (error) => error.code === 'invalid-argument');
});

test('blocks accounts with an active ban and permits active accounts', async () => {
  await assert.rejects(assertActive('banned-user'), (error) => error.code === 'permission-denied');
  await assert.doesNotReject(assertActive('active-user'));
});

test('accepts generated ID lengths from 3 through 12 digits', () => {
  for (const digits of [3, 4, 5, 7, 12]) {
    assert.equal(validateGeneratedIdDigits(digits), digits);
  }
});

test('rejects invalid generated ID lengths', () => {
  for (const digits of [0, 2, 13, 7.5, 'seven', null]) {
    assert.throws(() => validateGeneratedIdDigits(digits), (error) => error.code === 'invalid-argument');
  }
});

test('rejects retired or incomplete User ID registry entries', () => {
  assert.equal(isActiveUserIdRegistryEntry({ uid: 'user-1' }), true);
  assert.equal(isActiveUserIdRegistryEntry({ uid: 'user-1', retired: false }), true);
  assert.equal(isActiveUserIdRegistryEntry({ uid: 'user-1', retired: true }), false);
  assert.equal(isActiveUserIdRegistryEntry({ retired: true }), false);
  assert.equal(isActiveUserIdRegistryEntry({ uid: '' }), false);
  assert.equal(isActiveUserIdRegistryEntry(null), false);
});
