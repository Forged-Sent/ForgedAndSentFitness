import { before, after, test } from 'node:test';
import { readFileSync } from 'node:fs';
import assert from 'node:assert/strict';
import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { doc, getDoc, setDoc } from 'firebase/firestore';
import { ref, uploadBytes, getMetadata } from 'firebase/storage';
// The rules of a man's own data (S4a, FNS-005). Loaded here, and not as a test
// file of its own: `node --test` runs test files side by side, and this file
// empties the emulator when it starts. Loaded here, every Firestore test runs
// in one process, one after another.
import './s4a-own-data.suite.mjs';

const PROJECT = 'demo-forgedandsent';
let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: PROJECT,
    firestore: {
      host: '127.0.0.1', port: 8080,
      rules: readFileSync('firebase/firestore.rules', 'utf8'),
    },
    storage: {
      host: '127.0.0.1', port: 9199,
      rules: readFileSync('firebase/storage.rules', 'utf8'),
    },
  });
  await env.clearFirestore();
  await env.clearStorage();
});

after(async () => { if (env) await env.cleanup(); });

test('Firestore: user owns their smoke test document', async () => {
  const alice = env.authenticatedContext('alice');
  const path = doc(alice.firestore(), 'developer_smoke', 'alice', 'docs', 'first');
  await assertSucceeds(setDoc(path, { marker: 'local-only' }));
  const snap = await assertSucceeds(getDoc(path));
  assert.equal(snap.data().marker, 'local-only');
});

test('Firestore: unauthenticated and other-user access are denied', async () => {
  const signedOut = env.unauthenticatedContext();
  const bob = env.authenticatedContext('bob');
  await assertFails(getDoc(doc(signedOut.firestore(), 'developer_smoke', 'alice', 'docs', 'first')));
  await assertFails(setDoc(doc(bob.firestore(), 'developer_smoke', 'alice', 'docs', 'new'), { bad: true }));
});

test('Firestore: a group and a private prayer are denied to a signed-in man', async () => {
  const alice = env.authenticatedContext('alice');
  await assertFails(setDoc(doc(alice.firestore(), 'groups', 'group-1'), { members: ['alice'] }));
  await assertFails(getDoc(doc(alice.firestore(), 'private_prayers', 'secret-1')));
});

// Changed in S4a slice 1. S4a keeps nothing in Storage (FNS-005's rules table:
// "all of Storage: No"), so the smoke path there is now only what the health
// check asks, below: its owner asks after an object. Nobody stores one. Before
// that change this test expected the owner's upload to be accepted.
test('Storage: nobody writes a smoke object, its owner included', async () => {
  const alice = env.authenticatedContext('alice');
  const bob = env.authenticatedContext('bob');
  const storageA = alice.storage('gs://demo-forgedandsent.appspot.com');
  const storageB = bob.storage('gs://demo-forgedandsent.appspot.com');
  await assertFails(uploadBytes(ref(storageA, 'developer_smoke/alice/photo.txt'), new Uint8Array([1, 2, 3])));
  await assertFails(uploadBytes(ref(storageB, 'developer_smoke/alice/other.txt'), new Uint8Array([4])));
});

test('Storage: a signed-out phone, and an object outside the smoke path, are denied', async () => {
  const guest = env.unauthenticatedContext();
  const alice = env.authenticatedContext('alice');
  const bucket = 'gs://demo-forgedandsent.appspot.com';
  await assertFails(uploadBytes(ref(guest.storage(bucket), 'developer_smoke/alice/guest.txt'), new Uint8Array([5])));
  await assertFails(uploadBytes(ref(alice.storage(bucket), 'private_prayers/secret.txt'), new Uint8Array([6])));
});

// The Flutter startup health check (forged_firebase_runtime.dart) reads the
// developer_smoke/{uid} DOCUMENT itself and calls getMetadata on a missing
// Storage object. These tests pin exactly those operations.
test('Runtime health check: owner reads own developer_smoke/{uid} document', async () => {
  const owner = env.authenticatedContext('anon-owner');
  await assertSucceeds(getDoc(doc(owner.firestore(), 'developer_smoke', 'anon-owner')));
});

test('Runtime health check: other user and guest cannot read developer_smoke/{uid}', async () => {
  const other = env.authenticatedContext('anon-other');
  const guest = env.unauthenticatedContext();
  await assertFails(getDoc(doc(other.firestore(), 'developer_smoke', 'anon-owner')));
  await assertFails(getDoc(doc(guest.firestore(), 'developer_smoke', 'anon-owner')));
});

test('Runtime health check: owner getMetadata on a missing object is object-not-found', async () => {
  const owner = env.authenticatedContext('anon-owner');
  const target = ref(owner.storage('gs://demo-forgedandsent.appspot.com'),
    'developer_smoke/anon-owner/__healthcheck_missing__.txt');
  await assert.rejects(getMetadata(target), (e) => e.code === 'storage/object-not-found');
});

test('Runtime health check: guest getMetadata on the smoke path is denied', async () => {
  const guest = env.unauthenticatedContext();
  const target = ref(guest.storage('gs://demo-forgedandsent.appspot.com'),
    'developer_smoke/anon-owner/__healthcheck_missing__.txt');
  await assertFails(getMetadata(target));
});
