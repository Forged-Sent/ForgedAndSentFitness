// S4a, slice 1 (FNS-005): the Firestore rules of a man's own data.
//
// Contract: docs/features/sign-in-own-data-sync/design.md, "Firestore rules as
// a table", and the tests of docs/features/sign-in-own-data-sync/tasks.md that
// P19 gives to slice 1.
//
// This is loaded by security-rules.test.mjs and is not a test file of its own:
// `node --test` runs test files side by side, and that file empties the
// emulator when it starts. Loaded from it, every Firestore test runs in one
// process, one after another.
//
// How a refusal is tested: the document with one fault is refused, and then
// the same document without the fault is accepted under the same id. A test
// of a path nobody may use has no such twin, and says so.
import { after, before, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import {
  Timestamp, collection, collectionGroup, deleteDoc, doc, getDoc, getDocs, query,
  serverTimestamp, setDoc, updateDoc, where, writeBatch,
} from 'firebase/firestore';
import { deleteObject, getBytes, getMetadata, listAll, ref, updateMetadata, uploadBytes } from 'firebase/storage';
import {
  BUCKET, agreementData, asServer, changeData, commitPlan, commitWorkout, eventData, exerciseData,
  newId, newUid, nowSeconds, openEnvironment, planData, planOf, rulesText,
  sessionData, setData, setDeletionMarker, setSignOutEverywhere, signedIn, signedInStorage, signedOut,
  statePath, storageRulesText, without, withoutSmokePath, workoutIds, workoutIdsWithSets, workoutOf,
} from './support/s4a.mjs';

let env;

const SEED = new URL('../../../seed/workouts.json', import.meta.url);

// A time the phone chose, where the server's own time belongs.
const PHONE_TIME = Timestamp.fromDate(new Date('2020-01-01T00:00:00Z'));

const events = (db, uid) => collection(db, 'users', uid, 'events');
const eventAt = (db, uid, id) => doc(db, 'users', uid, 'events', id);
const planAt = (db, uid) => doc(db, 'users', uid, 'workoutPlan', 'current');
const changeAt = (db, uid, id) => doc(db, 'users', uid, 'workoutPlanChanges', id);
const agreementAt = (db, uid, version) => doc(db, 'users', uid, 'agreements', version);
const decisionAt = (db, uid, id) => doc(db, 'users', uid, 'deletionDecisions', id);

// A finished session and none of its pieces, which the rules accept from its
// owner (K24). Sent by anyone else, only the session's own rule can refuse
// it; in a whole workout a piece's rule could, and would hide a fault here.
const sessionAlone = (uid) => ({ session: workoutOf(uid, workoutIds(1, 1)).session });

// A man with one of everything on his account, written as the rules allow.
async function manWithEverything() {
  const uid = newUid();
  const db = signedIn(env, uid);
  const eventId = newId();
  await assertSucceeds(setDoc(eventAt(db, uid, eventId), eventData(uid, eventId)));
  const ids = workoutIds(1, 1);
  await assertSucceeds(commitWorkout(db, uid, workoutOf(uid, ids)));
  const plan = planOf(uid);
  await assertSucceeds(commitPlan(db, uid, plan));
  await assertSucceeds(setDoc(agreementAt(db, uid, 'v1'), agreementData(uid, 'v1')));
  const decisionId = newId();
  await asServer(env, async (server) => {
    await setDoc(statePath(server, uid), { signOutEverywhereAt: Timestamp.fromMillis(1000) });
    await setDoc(decisionAt(server, uid, decisionId), { decision: 'refused', at: Timestamp.now() });
  });
  return { uid, db, eventId, ids, changeId: plan.change.id, decisionId };
}

// Every document of his that the rules table names, as paths from one root.
function everyDocumentOf(db, man) {
  const { uid } = man;
  return {
    event: eventAt(db, uid, man.eventId),
    session: doc(db, 'users', uid, 'workoutSessions', man.ids.session),
    exercise: doc(db, 'users', uid, 'workoutExercises', man.ids.exercises[0].id),
    set: doc(db, 'users', uid, 'workoutSets', man.ids.exercises[0].sets[0]),
    plan: planAt(db, uid),
    planChange: changeAt(db, uid, man.changeId),
    agreement: agreementAt(db, uid, man.version ?? 'v1'),
    accountState: statePath(db, uid),
    deletionDecision: decisionAt(db, uid, man.decisionId),
  };
}

const HIS_COLLECTIONS = [
  'events', 'workoutSessions', 'workoutExercises', 'workoutSets', 'workoutPlan',
  'workoutPlanChanges', 'agreements', 'account', 'deletionDecisions',
];

describe('S4a rules (FNS-005, slice 1)', () => {
  before(async () => { env = await openEnvironment(); });
  after(async () => { if (env) await env.cleanup(); });

  describe('his events', () => {
    test('he creates an event, reads it, lists his events, and a second phone of his reads it', async () => {
      const uid = newUid();
      const db = signedIn(env, uid);
      const id = newId();
      await assertSucceeds(setDoc(eventAt(db, uid, id), eventData(uid, id)));
      const read = await assertSucceeds(getDoc(eventAt(db, uid, id)));
      assert.equal(read.data().item, 'devotional');
      assert.ok(read.data().receivedAt instanceof Timestamp, 'receivedAt is the time the server set');
      const listed = await assertSucceeds(getDocs(events(db, uid)));
      assert.equal(listed.size, 1);
      const secondPhone = signedIn(env, uid, { provider: 'google.com' });
      assert.ok((await assertSucceeds(getDoc(eventAt(secondPhone, uid, id)))).exists());
    });

    test('he creates an event that replaces another, with the next chain length', async () => {
      const uid = newUid();
      const db = signedIn(env, uid, { provider: 'apple.com' });
      const first = newId();
      const second = newId();
      await assertSucceeds(setDoc(eventAt(db, uid, first), eventData(uid, first)));
      await assertSucceeds(setDoc(eventAt(db, uid, second),
        eventData(uid, second, { done: false, replaces: first, chainLength: 2 })));
    });

    // The rules do not look the named event up. An event that names one of
    // another box is stored, and the phone rejects it (R2; design, "The three
    // states").
    test('an event that replaces one of another item is stored: rejecting it is the phone\'s work', async () => {
      const uid = newUid();
      const db = signedIn(env, uid);
      const first = newId();
      const second = newId();
      await assertSucceeds(setDoc(eventAt(db, uid, first), eventData(uid, first)));
      await assertSucceeds(setDoc(eventAt(db, uid, second),
        eventData(uid, second, { done: false, replaces: first, chainLength: 2, item: 'workout' })));
    });

    // Each entry breaks one thing in a sound event. `{ id, data }` in, the same out.
    const faults = [
      ['whose document id differs from its id', ({ id, data }) => ({ id, data: { ...data, id: newId() } })],
      ['whose id is in uppercase', ({ id, data }) => ({ id: id.toUpperCase(), data: { ...data, id: id.toUpperCase() } })],
      ['whose id has no hyphens', ({ id, data }) => ({ id: id.replaceAll('-', ''), data: { ...data, id: id.replaceAll('-', '') } })],
      ['whose id is one character short', ({ id, data }) => ({ id: id.slice(0, 35), data: { ...data, id: id.slice(0, 35) } })],
      ['whose id is one character long', ({ id, data }) => ({ id: `${id}0`, data: { ...data, id: `${id}0` } })],
      ['with another man\'s uid in owner', ({ id, data }) => ({ id, data: { ...data, owner: newUid() } })],
      ['with a text note', ({ id, data }) => ({ id, data: { ...data, note: 'felt good today' } })],
      ['with points', ({ id, data }) => ({ id, data: { ...data, points: 10 } })],
      ['with no replaces field', ({ id, data }) => ({ id, data: without(data, 'replaces') })],
      ['with no chain length', ({ id, data }) => ({ id, data: without(data, 'chainLength') })],
      ['with no schema', ({ id, data }) => ({ id, data: without(data, 'schema') })],
      ['with no receivedAt', ({ id, data }) => ({ id, data: without(data, 'receivedAt') })],
      ['whose done is text', ({ id, data }) => ({ id, data: { ...data, done: 'yes' } })],
      ['whose chain length is text', ({ id, data }) => ({ id, data: { ...data, chainLength: '1' } })],
      ['whose chain length is 0', ({ id, data }) => ({ id, data: { ...data, chainLength: 0 } })],
      ['whose chain length is over its bound', ({ id, data }) => ({ id, data: { ...data, chainLength: 100001 } })],
      ['whose chain length is not a whole number', ({ id, data }) => ({ id, data: { ...data, chainLength: 1.5 } })],
      ['whose tap time is a number', ({ id, data }) => ({ id, data: { ...data, tappedAtUtc: 1765199100000 } })],
      ['whose UTC offset is over 840 minutes', ({ id, data }) => ({ id, data: { ...data, utcOffsetMinutes: 841 } })],
      ['whose UTC offset is under -840 minutes', ({ id, data }) => ({ id, data: { ...data, utcOffsetMinutes: -841 } })],
      ['whose item is fasting, which stays on the phone', ({ id, data }) => ({ id, data: { ...data, item: 'fasting' } })],
      ['whose item is water, which stays on the phone', ({ id, data }) => ({ id, data: { ...data, item: 'water' } })],
      ['whose item is no box of the app', ({ id, data }) => ({ id, data: { ...data, item: 'stretching' } })],
      ['whose item is a sentence', ({ id, data }) => ({ id, data: { ...data, item: 'read and prayed' } })],
      ['whose item is empty', ({ id, data }) => ({ id, data: { ...data, item: '' } })],
      ['whose local date is not a date', ({ id, data }) => ({ id, data: { ...data, localDate: '2026-13-08' } })],
      ['whose local date is written another way', ({ id, data }) => ({ id, data: { ...data, localDate: '12/08/2026' } })],
      ['whose replaces is not a lowercase UUID', ({ id, data }) => ({ id, data: { ...data, replaces: 'the one before' } })],
      ['whose replaces is in uppercase', ({ id, data }) => ({ id, data: { ...data, replaces: newId().toUpperCase() } })],
      ['whose schema is not the one the rules know', ({ id, data }) => ({ id, data: { ...data, schema: 2 } })],
      ['whose receivedAt is a time the phone chose', ({ id, data }) => ({ id, data: { ...data, receivedAt: PHONE_TIME } })],
      ['whose receivedAt is text', ({ id, data }) => ({ id, data: { ...data, receivedAt: 'now' } })],
    ];
    for (const [name, fault] of faults) {
      test(`refused: an event ${name}; accepted without that fault`, async () => {
        const uid = newUid();
        const db = signedIn(env, uid);
        const id = newId();
        const broken = fault({ id, data: eventData(uid, id) });
        await assertFails(setDoc(eventAt(db, uid, broken.id), broken.data));
        await assertSucceeds(setDoc(eventAt(db, uid, id), eventData(uid, id)));
      });
    }

    test('refused: an event is never changed, sent again or deleted, and stays as it was', async () => {
      const uid = newUid();
      const db = signedIn(env, uid);
      const id = newId();
      await assertSucceeds(setDoc(eventAt(db, uid, id), eventData(uid, id)));
      await assertFails(updateDoc(eventAt(db, uid, id), { done: false }));
      await assertFails(setDoc(eventAt(db, uid, id), eventData(uid, id, { done: false })));
      // A replay of the same create is refused in the same way as any other.
      await assertFails(setDoc(eventAt(db, uid, id), eventData(uid, id)));
      await assertFails(deleteDoc(eventAt(db, uid, id)));
      const still = await assertSucceeds(getDoc(eventAt(db, uid, id)));
      assert.equal(still.data().done, true);
    });
  });

  describe('his finished workouts', () => {
    test('a whole finished workout is accepted in one write, and he reads every piece of it', async () => {
      const uid = newUid();
      const db = signedIn(env, uid);
      const ids = workoutIds(2, 3);
      const workout = workoutOf(uid, ids);
      // What the app may send beside the usual: a superset mark, a set with no
      // reps and no weight, a ticked set, and a load in whole pounds.
      workout.session.data.supersetPlaces = '0,1';
      workout.exercises[1].data.measure = 'tick';
      workout.exercises[1].data.weightMode = 'none';
      workout.exercises[1].data.restBaseSeconds = 0;
      workout.sets[3].data = { ...workout.sets[3].data, reps: null, weightLb: null, ticked: true, target: '' };
      workout.sets[0].data.weightLb = 135;
      await assertSucceeds(commitWorkout(db, uid, workout));

      const session = await assertSucceeds(getDoc(doc(db, 'users', uid, 'workoutSessions', ids.session)));
      assert.equal(session.data().exerciseCount, 2);
      const exercises = await assertSucceeds(getDocs(
        query(collection(db, 'users', uid, 'workoutExercises'), where('sessionId', '==', ids.session))));
      assert.equal(exercises.size, 2);
      const sets = await assertSucceeds(getDocs(
        query(collection(db, 'users', uid, 'workoutSets'), where('sessionId', '==', ids.session))));
      assert.equal(sets.size, 6);
    });

    test('the largest workout the contract allows, 250 documents, is accepted in one write', async () => {
      const uid = newUid();
      const db = signedIn(env, uid);
      const ids = workoutIdsWithSets(40, 209);
      const workout = workoutOf(uid, ids);
      assert.equal(1 + workout.exercises.length + workout.sets.length, 250);
      await assertSucceeds(commitWorkout(db, uid, workout));
      const sets = await assertSucceeds(getDocs(collection(db, 'users', uid, 'workoutSets')));
      assert.equal(sets.size, 209);
    });

    // Known problem K28, fixed in the contract: no workout the app can make
    // today comes near 250. The largest is read from seed/workouts.json and
    // sent with the words it holds there, and no other workout's. The seed
    // holds a name and a prescription for each exercise; how it is measured,
    // whether it takes a weight and its rest are worked out by the app, and
    // here they are the fixture's, as are the reps and the weight of each set.
    const seedDays = () => Object.entries(JSON.parse(readFileSync(SEED, 'utf8')))
      .flatMap(([program, all]) => all.map((day) => ({ program, ...day })))
      .filter((day) => Array.isArray(day.exercises));
    // "3 x 6-8 (RPE 7, rest 90 sec)" asks for "6-8" of each set.
    const targetOf = (prescription) => /\d+ x ([^ (.]+)/.exec(prescription)?.[1] ?? '';

    test('the largest workout in the seed, 8 exercises with the words the seed holds for it, with 12 sets each, 105 documents, is accepted in one write', async () => {
      const uid = newUid();
      const db = signedIn(env, uid);
      const days = seedDays();
      const largest = days.reduce((a, b) => (b.exercises.length > a.exercises.length ? b : a));
      assert.equal(largest.exercises.length, 8);
      const ids = workoutIds(largest.exercises.length, 12);
      const workout = workoutOf(uid, ids);
      Object.assign(workout.session.data, {
        program: largest.program,
        planDay: largest.day,
        planWeek: largest.week,
        title: largest.title,
        sessionType: largest.sessionType,
        minutes: largest.minutes,
        supersetPlaces: largest.superset.join(','),
      });
      largest.exercises.forEach(([name, prescription], place) => {
        Object.assign(workout.exercises[place].data, { movementId: name, name, prescription });
        for (const set of workout.sets.filter((one) => one.data.exerciseId === ids.exercises[place].id)) {
          set.data.target = targetOf(prescription);
        }
      });
      assert.deepEqual(
        workout.exercises.map((one) => [one.data.name, one.data.prescription]), largest.exercises);
      assert.equal(workout.sets[0].data.target, '6-8');
      assert.equal(1 + workout.exercises.length + workout.sets.length, 105);
      await assertSucceeds(commitWorkout(db, uid, workout));
      const sets = await assertSucceeds(getDocs(collection(db, 'users', uid, 'workoutSets')));
      assert.equal(sets.size, 96);
    });

    test('the longest program, title, session type, exercise name and prescription anywhere in the seed are within the bounds', async () => {
      const uid = newUid();
      const db = signedIn(env, uid);
      const days = seedDays();
      const all = days.flatMap((day) => day.exercises);
      const longest = (texts) => texts.reduce((a, b) => (b.length > a.length ? b : a));
      const workout = workoutOf(uid, workoutIds(1, 1));
      Object.assign(workout.session.data, {
        program: longest(days.map((day) => day.program)),
        title: longest(days.map((day) => day.title)),
        sessionType: longest(days.map((day) => day.sessionType)),
      });
      Object.assign(workout.exercises[0].data, {
        movementId: longest(all.map(([name]) => name)),
        name: longest(all.map(([name]) => name)),
        prescription: longest(all.map(([, prescription]) => prescription)),
      });
      workout.sets[0].data.target = longest(all.map(([, prescription]) => targetOf(prescription)));
      await assertSucceeds(commitWorkout(db, uid, workout));
    });

    test('the largest workout is accepted also when his account has a "Sign out everywhere" behind it', async () => {
      // With a state document, each of the 250 documents is held against its cutoff.
      const uid = newUid();
      await setSignOutEverywhere(env, uid, (nowSeconds() - 3600) * 1000);
      const db = signedIn(env, uid, { began: nowSeconds() - 60 });
      const workout = workoutOf(uid, workoutIdsWithSets(40, 209));
      await assertSucceeds(commitWorkout(db, uid, workout));
      const stored = await assertSucceeds(getDocs(collection(db, 'users', uid, 'workoutExercises')));
      assert.equal(stored.size, 40);
    });

    test('a workout whose finish is earlier than its start is accepted: the phone\'s clock can be moved', async () => {
      const uid = newUid();
      const db = signedIn(env, uid);
      const workout = workoutOf(uid, workoutIds(1, 1));
      workout.session.data.startedAtUtc = Timestamp.fromDate(new Date('2026-12-08T14:00:00Z'));
      workout.session.data.finishedAtUtc = Timestamp.fromDate(new Date('2026-12-08T13:00:00Z'));
      await assertSucceeds(commitWorkout(db, uid, workout));
    });

    // A session sent alone: no exercise and no set is there to refuse it for
    // another reason, so only its own checks can.
    test('refused: a session alone with another man\'s uid in owner, that names no exercise, or whose finish time is a number; accepted without that fault', async () => {
      for (const [fault, sound] of [
        [{ owner: newUid() }, {}],
        [{ exerciseCount: 0, setCount: 0 }, { exerciseCount: 1, setCount: 0 }],
        [{ finishedAtUtc: 1765202280000 }, {}],
      ]) {
        const uid = newUid();
        const db = signedIn(env, uid);
        const id = newId();
        await assertFails(commitWorkout(db, uid, { session: { id, data: sessionData(uid, id, fault) } }));
        await assertSucceeds(commitWorkout(db, uid, { session: { id, data: sessionData(uid, id, sound) } }));
      }
    });

    // Known problem K101: the rules bound all the sets of a session, twelve
    // for each exercise it names, and cannot count those of one exercise.
    test('thirteen sets of one exercise are stored when the session names two: the rules cannot count them', async () => {
      const uid = newUid();
      const db = signedIn(env, uid);
      const ids = workoutIds(2, 0);
      ids.exercises[0].sets = Array.from({ length: 13 }, () => newId());
      await assertSucceeds(commitWorkout(db, uid, workoutOf(uid, ids)));
    });

    // Each entry breaks one thing in a sound workout of two exercises, three sets each.
    // An uppercase or malformed id of a session, exercise or set is refused by
    // more than one rule: a piece must also name a session of the same write.
    const faults = [
      ['whose session document id differs from its id', (w) => { w.session.data.id = newId(); }],
      ['whose session id is in uppercase', (w) => {
        const upper = w.session.id.toUpperCase();
        w.session.id = upper; w.session.data.id = upper;
        for (const piece of [...w.exercises, ...w.sets]) piece.data.sessionId = upper;
      }],
      ['whose session has another man\'s uid in owner', (w) => { w.session.data.owner = newUid(); }],
      ['whose finish event id is not a lowercase UUID', (w) => { w.session.data.finishEventId = 'the-finish-tap'; }],
      ['whose session has no finish time', (w) => { w.session.data.finishedAtUtc = null; }],
      ['whose session leaves out its finish time', (w) => { w.session.data = without(w.session.data, 'finishedAtUtc'); }],
      ['whose session has a finish time that is a number', (w) => { w.session.data.finishedAtUtc = 1765202280000; }],
      ['whose session has no finish offset', (w) => { w.session.data.finishUtcOffsetMinutes = null; }],
      ['whose session carries a note', (w) => { w.session.data.note = 'shoulder felt off'; }],
      ['whose session carries journal text', (w) => { w.session.data.journal = 'Lord, thank you for today.'; }],
      ['whose session carries his body weight', (w) => { w.session.data.bodyWeightLb = 201.5; }],
      ['whose session carries a field only the plan has', (w) => { w.session.data.liftWeekdays = '1,3,5'; }],
      ['whose session leaves out supersetPlaces', (w) => { w.session.data = without(w.session.data, 'supersetPlaces'); }],
      ['whose superset mark is a sentence', (w) => { w.session.data.supersetPlaces = 'the last two'; }],
      ['whose title is longer than its bound', (w) => { w.session.data.title = 't'.repeat(121); }],
      ['whose title is a number', (w) => { w.session.data.title = 7; }],
      ['whose program is empty', (w) => { w.session.data.program = ''; }],
      ['whose minutes are over 600', (w) => { w.session.data.minutes = 601; }],
      ['whose minutes are negative', (w) => { w.session.data.minutes = -1; }],
      ['whose plan day is 0', (w) => { w.session.data.planDay = 0; }],
      ['whose plan week is text', (w) => { w.session.data.planWeek = 'one'; }],
      ['whose start offset is over 840 minutes', (w) => { w.session.data.startUtcOffsetMinutes = 900; }],
      ['whose local date is not a date', (w) => { w.session.data.localDate = '2026-12-32'; }],
      ['whose session names 41 exercises', (w) => { w.session.data.exerciseCount = 41; }],
      ['whose session names no exercise', (w) => { w.session.data.exerciseCount = 0; }],
      ['whose session names more than twelve sets for each exercise', (w) => { w.session.data.setCount = 25; }],
      ['whose session names a negative number of sets', (w) => { w.session.data.setCount = -1; }],
      ['whose counts add up to 251 documents', (w) => { w.session.data.exerciseCount = 40; w.session.data.setCount = 210; }],
      ['whose session has a receivedAt the phone chose', (w) => { w.session.data.receivedAt = PHONE_TIME; }],
      ['whose session schema is not the one the rules know', (w) => { w.session.data.schema = 2; }],
      ['whose program is longer than its bound', (w) => { w.session.data.program = 'p'.repeat(41); }],
      ['whose title is empty', (w) => { w.session.data.title = ''; }],
      ['whose session type is a number', (w) => { w.session.data.sessionType = 3; }],
      ['whose session type is empty', (w) => { w.session.data.sessionType = ''; }],
      ['whose session type is longer than its bound', (w) => { w.session.data.sessionType = 's'.repeat(25); }],
      ['whose plan day is over its bound', (w) => { w.session.data.planDay = 1001; }],
      ['whose plan week is 0', (w) => { w.session.data.planWeek = 0; }],
      ['whose plan week is over its bound', (w) => { w.session.data.planWeek = 201; }],
      ['whose start time is a number', (w) => { w.session.data.startedAtUtc = 1765199100000; }],
      ['whose superset mark is longer than its bound', (w) => { w.session.data.supersetPlaces = Array(41).fill('10').join(','); }],
      ['whose finish offset is under -840 minutes', (w) => { w.session.data.finishUtcOffsetMinutes = -841; }],

      ['with an exercise whose document id differs from its id', (w) => { w.exercises[0].data.id = newId(); }],
      ['with an exercise whose id is not a lowercase UUID', (w) => { w.exercises[0].id = 'exercise-1'; w.exercises[0].data.id = 'exercise-1'; }],
      ['with an exercise whose session id is not a lowercase UUID', (w) => { w.exercises[0].data.sessionId = 'todays-session'; }],
      ['with an exercise that names a session not in the write', (w) => { w.exercises[0].data.sessionId = newId(); }],
      ['with an exercise that has another man\'s uid in owner', (w) => { w.exercises[0].data.owner = newUid(); }],
      ['with an exercise that carries a running rest end', (w) => { w.exercises[0].data.restEndsAtUtc = Timestamp.now(); }],
      ['with an exercise that carries paused seconds', (w) => { w.exercises[0].data.restPausedSeconds = 30; }],
      ['with an exercise that carries a note', (w) => { w.exercises[0].data.note = 'use the belt'; }],
      ['with an exercise at position 64', (w) => { w.exercises[0].data.position = 64; }],
      ['with an exercise at a negative position', (w) => { w.exercises[0].data.position = -1; }],
      ['with an exercise whose measure is not one of the three', (w) => { w.exercises[0].data.measure = 'minutes'; }],
      ['with an exercise whose weight mode is not one of the three', (w) => { w.exercises[0].data.weightMode = 'any'; }],
      ['with an exercise whose rest is over 3,600 seconds', (w) => { w.exercises[0].data.restBaseSeconds = 3601; }],
      ['with an exercise whose name is longer than its bound', (w) => { w.exercises[0].data.name = 'n'.repeat(121); }],
      ['with an exercise whose prescription is longer than its bound', (w) => { w.exercises[0].data.prescription = 'p'.repeat(201); }],
      ['with an exercise that leaves out its movement id', (w) => { w.exercises[0].data = without(w.exercises[0].data, 'movementId'); }],
      ['with an exercise whose receivedAt the phone chose', (w) => { w.exercises[0].data.receivedAt = PHONE_TIME; }],
      ['with an exercise whose movement id is a number', (w) => { w.exercises[0].data.movementId = 7; }],
      ['with an exercise whose movement id is empty', (w) => { w.exercises[0].data.movementId = ''; }],
      ['with an exercise whose movement id is longer than its bound', (w) => { w.exercises[0].data.movementId = 'm'.repeat(81); }],
      ['with an exercise whose name is empty', (w) => { w.exercises[0].data.name = ''; }],
      ['with an exercise whose prescription is empty', (w) => { w.exercises[0].data.prescription = ''; }],
      ['with an exercise whose rest is negative', (w) => { w.exercises[0].data.restBaseSeconds = -1; }],
      ['with an exercise whose schema is not the one the rules know', (w) => { w.exercises[0].data.schema = 2; }],

      ['with a set whose document id differs from its id', (w) => { w.sets[0].data.id = newId(); }],
      ['with a set whose id is in uppercase', (w) => { const upper = w.sets[0].id.toUpperCase(); w.sets[0].id = upper; w.sets[0].data.id = upper; }],
      ['with a set whose exercise id is not a lowercase UUID', (w) => { w.sets[0].data.exerciseId = 'first-lift'; }],
      ['with a set whose session id is not a lowercase UUID', (w) => { w.sets[0].data.sessionId = 'todays-session'; }],
      ['with a set that names a session not in the write', (w) => { w.sets[0].data.sessionId = newId(); }],
      ['with a set that has another man\'s uid in owner', (w) => { w.sets[0].data.owner = newUid(); }],
      ['with a set of negative weight', (w) => { w.sets[0].data.weightLb = -1; }],
      ['with a set of more than 2,000 lb', (w) => { w.sets[0].data.weightLb = 2000.5; }],
      ['with a set whose weight is text', (w) => { w.sets[0].data.weightLb = '135'; }],
      ['with a set of more than 10,000 reps', (w) => { w.sets[0].data.reps = 10001; }],
      ['with a set of negative reps', (w) => { w.sets[0].data.reps = -1; }],
      ['with a set whose reps are not a whole number', (w) => { w.sets[0].data.reps = 7.5; }],
      ['with a set at position 64', (w) => { w.sets[0].data.position = 64; }],
      ['with a set whose ticked is a number', (w) => { w.sets[0].data.ticked = 1; }],
      ['with a set whose target is longer than its bound', (w) => { w.sets[0].data.target = 't'.repeat(201); }],
      ['with a set that carries a note', (w) => { w.sets[0].data.note = 'grinder'; }],
      ['with a set that carries his body weight', (w) => { w.sets[0].data.bodyWeightLb = 201.5; }],
      ['with a set that leaves out its reps', (w) => { w.sets[0].data = without(w.sets[0].data, 'reps'); }],
      ['with a set whose receivedAt the phone chose', (w) => { w.sets[0].data.receivedAt = PHONE_TIME; }],
      ['with a set at a negative position', (w) => { w.sets[0].data.position = -1; }],
      ['with a set whose schema is not the one the rules know', (w) => { w.sets[0].data.schema = 2; }],
    ];
    for (const [name, fault] of faults) {
      test(`refused whole: a workout ${name}; accepted without that fault`, async () => {
        const uid = newUid();
        const db = signedIn(env, uid);
        const ids = workoutIds(2, 3);
        const broken = workoutOf(uid, ids);
        fault(broken);
        await assertFails(commitWorkout(db, uid, broken));
        // All or nothing: no piece of the refused write is on the server.
        await asServer(env, async (server) => {
          for (const name of ['workoutSessions', 'workoutExercises', 'workoutSets']) {
            assert.equal((await getDocs(collection(server, 'users', uid, name))).size, 0, `${name} is empty`);
          }
        });
        await assertSucceeds(commitWorkout(db, uid, workoutOf(uid, ids)));
      });
    }

    test('refused: an exercise or a set with no session document in its write (an orphan piece)', async () => {
      const uid = newUid();
      const db = signedIn(env, uid);
      const ids = workoutIds(1, 1);
      const workout = workoutOf(uid, ids);
      await assertFails(commitWorkout(db, uid, { exercises: workout.exercises }));
      await assertFails(commitWorkout(db, uid, { sets: workout.sets }));
      await assertFails(commitWorkout(db, uid, { exercises: workout.exercises, sets: workout.sets }));
      await assertFails(setDoc(doc(db, 'users', uid, 'workoutExercises', workout.exercises[0].id), workout.exercises[0].data));
      await assertFails(setDoc(doc(db, 'users', uid, 'workoutSets', workout.sets[0].id), workout.sets[0].data));
      // The same pieces with their session, in one write, are accepted.
      await assertSucceeds(commitWorkout(db, uid, workoutOf(uid, ids)));
    });

    test('refused: a session document with no finish time, also when it is sent alone', async () => {
      const uid = newUid();
      const db = signedIn(env, uid);
      const ids = workoutIds(1, 1);
      const unfinished = workoutOf(uid, ids).session;
      unfinished.data.finishedAtUtc = null;
      await assertFails(commitWorkout(db, uid, { session: unfinished }));
      const neverFinished = workoutOf(uid, ids).session;
      neverFinished.data = without(neverFinished.data, 'finishedAtUtc');
      await assertFails(commitWorkout(db, uid, { session: neverFinished }));
      // The same workout, finished and whole, is accepted.
      await assertSucceeds(commitWorkout(db, uid, workoutOf(uid, ids)));
    });

    test('refused: a session document whose id is in uppercase, sent alone; accepted in lowercase', async () => {
      const uid = newUid();
      const db = signedIn(env, uid);
      const ids = workoutIds(1, 1);
      const upper = workoutOf(uid, ids).session;
      upper.id = upper.id.toUpperCase();
      upper.data.id = upper.id;
      assert.notEqual(upper.id, ids.session);
      await assertFails(commitWorkout(db, uid, { session: upper }));
      await assertSucceeds(commitWorkout(db, uid, workoutOf(uid, ids)));
    });

    test('refused: an exercise or a set for a session that is already on the server', async () => {
      const uid = newUid();
      const db = signedIn(env, uid);
      const ids = workoutIds(1, 1);
      await assertSucceeds(commitWorkout(db, uid, workoutOf(uid, ids)));
      const lateExercise = newId();
      const lateSet = newId();
      await assertFails(setDoc(doc(db, 'users', uid, 'workoutExercises', lateExercise),
        exerciseData(uid, lateExercise, ids.session, 1)));
      await assertFails(setDoc(doc(db, 'users', uid, 'workoutSets', lateSet),
        setData(uid, lateSet, ids.session, ids.exercises[0].id, 1)));
    });

    test('the session is looked for under his own path: another man\'s session of the same id neither stands in for his nor stands in his way', async () => {
      const other = newUid();
      const otherDb = signedIn(env, other);
      const otherIds = workoutIds(1, 1);
      await assertSucceeds(commitWorkout(otherDb, other, workoutOf(other, otherIds)));
      const uid = newUid();
      const db = signedIn(env, uid);
      // A piece under his path that names it, with no session in the write: refused.
      const exerciseId = newId();
      await assertFails(setDoc(doc(db, 'users', uid, 'workoutExercises', exerciseId),
        exerciseData(uid, exerciseId, otherIds.session, 0)));
      // A whole workout of his own under the very same ids is accepted: the
      // other man's session does not count as "already on the server".
      await assertSucceeds(commitWorkout(db, uid, workoutOf(uid, otherIds)));
      // And the other man's documents are as they were.
      const theirs = await assertSucceeds(getDoc(doc(otherDb, 'users', other, 'workoutSessions', otherIds.session)));
      assert.equal(theirs.data().owner, other);
    });

    test('refused: a workout document is never changed, sent again or deleted', async () => {
      const uid = newUid();
      const db = signedIn(env, uid);
      const ids = workoutIds(1, 1);
      await assertSucceeds(commitWorkout(db, uid, workoutOf(uid, ids)));
      const session = doc(db, 'users', uid, 'workoutSessions', ids.session);
      const exercise = doc(db, 'users', uid, 'workoutExercises', ids.exercises[0].id);
      const set = doc(db, 'users', uid, 'workoutSets', ids.exercises[0].sets[0]);
      await assertFails(updateDoc(session, { minutes: 50 }));
      await assertFails(updateDoc(exercise, { name: 'Front Squat' }));
      await assertFails(updateDoc(set, { reps: 9 }));
      // A whole new session document in its place, with the server's time:
      // a session sent alone would be accepted if it could be replaced.
      await assertFails(setDoc(session, workoutOf(uid, ids).session.data));
      await assertFails(setDoc(session, { ...workoutOf(uid, ids).session.data, minutes: 50 }));
      // A whole new exercise or set in its place. Two things refuse these: a
      // piece is create only, and its session is on the server already.
      await assertFails(setDoc(exercise, workoutOf(uid, ids).exercises[0].data));
      await assertFails(setDoc(set, workoutOf(uid, ids).sets[0].data));
      // The same id again in the place of a new workout's exercise or set. Its
      // session is new here, so only "create only" refuses it. Each write is
      // sent again with that one id fresh, and is accepted.
      const another = workoutIds(1, 1);
      const usedExercise = { ...another, exercises: [{ ...another.exercises[0], id: ids.exercises[0].id }] };
      const usedSet = { ...another, exercises: [{ ...another.exercises[0], sets: [ids.exercises[0].sets[0]] }] };
      await assertFails(commitWorkout(db, uid, workoutOf(uid, usedExercise)), 'an exercise id already used');
      await assertFails(commitWorkout(db, uid, workoutOf(uid, usedSet)), 'a set id already used');
      await assertSucceeds(commitWorkout(db, uid, workoutOf(uid, another)));
      // The whole write again is refused, as a replay of an event is.
      await assertFails(commitWorkout(db, uid, workoutOf(uid, ids)));
      await assertFails(deleteDoc(session));
      await assertFails(deleteDoc(exercise));
      await assertFails(deleteDoc(set));
      assert.equal((await assertSucceeds(getDoc(set))).data().reps, 8);
    });

    // Two limits of the rules, written as tests so that they are known. Neither
    // is wanted. The rules cannot count the documents of a write. The phone
    // sends a workout whole, and a phone that downloads one stores none of a
    // workout that does not fit (slices 7 and 8).
    test('accepted limit K24 (the limit K23 names): a finished session sent with fewer pieces than it names is accepted, and the pieces are then refused for good', async () => {
      const uid = newUid();
      const db = signedIn(env, uid);
      const ids = workoutIds(2, 3);
      const workout = workoutOf(uid, ids);
      await assertSucceeds(commitWorkout(db, uid, { session: workout.session, exercises: [workout.exercises[0]] }));
      await assertFails(commitWorkout(db, uid, { exercises: [workout.exercises[1]], sets: workout.sets }));
      const stored = await assertSucceeds(getDocs(collection(db, 'users', uid, 'workoutSets')));
      assert.equal(stored.size, 0);
    });

    test('accepted limit K24: a write with more pieces than its session names is accepted whole', async () => {
      const uid = newUid();
      const db = signedIn(env, uid);
      const ids = workoutIds(2, 3);
      const workout = workoutOf(uid, ids);
      workout.session.data.exerciseCount = 1;
      workout.session.data.setCount = 1;
      await assertSucceeds(commitWorkout(db, uid, workout));
      const sets = await assertSucceeds(getDocs(collection(db, 'users', uid, 'workoutSets')));
      assert.equal(sets.size, 6);
    });
  });

  describe('his finished workouts: one more limit', () => {
    // F20, found by the review of this slice, and part of the accepted limit
    // K24 (the maintainer's decision D5 of 2026-12-09). To check it the rules
    // would read one document for each exercise, and a batched write may make
    // 20 such reads. The phone that downloads a workout checks it (slice 8).
    test('accepted limit K24 (F20): a set that names an exercise which is not in its workout is accepted', async () => {
      const uid = newUid();
      const db = signedIn(env, uid);
      const workout = workoutOf(uid, workoutIds(1, 1));
      workout.sets[0].data.exerciseId = newId();
      await assertSucceeds(commitWorkout(db, uid, workout));
    });
  });

  describe('his plan', () => {
    test('he creates his plan with the record of its change, reads both, and replaces it with a new change', async () => {
      const uid = newUid();
      const db = signedIn(env, uid);
      const first = planOf(uid);
      await assertSucceeds(commitPlan(db, uid, first));
      assert.equal((await assertSucceeds(getDoc(planAt(db, uid)))).data().changeId, first.change.id);
      assert.ok((await assertSucceeds(getDoc(changeAt(db, uid, first.change.id)))).exists());

      const second = planOf(uid);
      second.plan = planData(uid, second.change.id, {
        equipment: 'Home Gym (Barbell + Dumbbells)', restWeekday: 3, liftWeekdays: '4,6,1', fourthDay: true,
      });
      await assertSucceeds(commitPlan(db, uid, second));
      const now = await assertSucceeds(getDoc(planAt(db, uid)));
      assert.equal(now.data().changeId, second.change.id);
      assert.equal(now.data().liftWeekdays, '4,6,1');
      // The record of the first change outlives the second.
      assert.ok((await assertSucceeds(getDoc(changeAt(db, uid, first.change.id)))).exists());
      const records = await assertSucceeds(getDocs(collection(db, 'users', uid, 'workoutPlanChanges')));
      assert.equal(records.size, 2);
    });

    const faults = [
      ['that carries a goal', (p) => { p.plan.goal = 'lose 20 lb'; }],
      ['that carries a health answer', (p) => { p.plan.healthAnswer = 'bad knee'; }],
      ['that carries a note', (p) => { p.plan.note = 'travel week'; }],
      ['that carries his body weight', (p) => { p.plan.bodyWeightLb = 201.5; }],
      ['with another man\'s uid in owner', (p) => { p.plan.owner = newUid(); }],
      ['whose rest weekday is 0', (p) => { p.plan.restWeekday = 0; }],
      ['whose rest weekday is 8', (p) => { p.plan.restWeekday = 8; }],
      ['whose rest weekday is text', (p) => { p.plan.restWeekday = '7'; }],
      ['with a lifting day on the rest day', (p) => { p.plan.liftWeekdays = '1,3,7'; }],
      ['with two lifting days', (p) => { p.plan.liftWeekdays = '1,3'; }],
      ['with four lifting days', (p) => { p.plan.liftWeekdays = '1,2,3,5'; }],
      ['with a lifting day named twice', (p) => { p.plan.liftWeekdays = '1,1,3'; }],
      ['with a lifting day of 8', (p) => { p.plan.liftWeekdays = '1,3,8'; }],
      ['whose lifting days are a list and not text', (p) => { p.plan.liftWeekdays = [1, 3, 5]; }],
      ['whose fourth day is text', (p) => { p.plan.fourthDay = 'no'; }],
      ['whose start day is not a date', (p) => { p.plan.startDay = '2026-00-07'; }],
      ['whose start day is written another way', (p) => { p.plan.startDay = 'December 7'; }],
      ['whose equipment is longer than its bound', (p) => { p.plan.equipment = 'e'.repeat(61); }],
      ['whose program is empty', (p) => { p.plan.program = ''; }],
      ['whose program is longer than its bound', (p) => { p.plan.program = 'p'.repeat(41); }],
      ['whose equipment is empty', (p) => { p.plan.equipment = ''; }],
      ['whose schema is not the one the rules know', (p) => { p.plan.schema = 2; }],
      ['that leaves out its fourth day', (p) => { p.plan = without(p.plan, 'fourthDay'); }],
      ['whose change id is not a lowercase UUID', (p) => {
        p.plan.changeId = 'change-1'; p.change.id = 'change-1'; p.change.data.changeId = 'change-1';
      }],
      ['whose change id is in uppercase', (p) => {
        const upper = p.change.id.toUpperCase();
        p.plan.changeId = upper; p.change.id = upper; p.change.data.changeId = upper;
      }],
      ['whose receivedAt the phone chose', (p) => { p.plan.receivedAt = PHONE_TIME; }],
      ['sent without the record of its change', (p) => { p.change = null; }],
      ['sent with the record of another change', (p) => {
        const otherId = newId();
        p.change = { id: otherId, data: changeData(p.plan.owner, otherId) };
      }],
      ['whose change record has an id that differs from its changeId', (p) => { p.change.data.changeId = newId(); }],
      ['whose change record carries a field of the plan', (p) => { p.change.data.program = 'Forged'; }],
      ['whose change record has another man\'s uid in owner', (p) => { p.change.data.owner = newUid(); }],
      ['whose change record has a receivedAt the phone chose', (p) => { p.change.data.receivedAt = PHONE_TIME; }],
    ];
    for (const [name, fault] of faults) {
      test(`refused whole: a plan ${name}; accepted without that fault`, async () => {
        const uid = newUid();
        const db = signedIn(env, uid);
        const changeId = newId();
        const broken = planOf(uid, changeId);
        fault(broken);
        await assertFails(commitPlan(db, uid, broken));
        await asServer(env, async (server) => {
          assert.equal((await getDoc(planAt(server, uid))).exists(), false, 'no plan was stored');
          assert.equal((await getDocs(collection(server, 'users', uid, 'workoutPlanChanges'))).size, 0, 'no record was stored');
        });
        await assertSucceeds(commitPlan(db, uid, planOf(uid, changeId)));
        // The same fault in a replacement of the plan he now has: refused, and
        // his plan stays as it was.
        const again = planOf(uid);
        fault(again);
        await assertFails(commitPlan(db, uid, again));
        assert.equal((await assertSucceeds(getDoc(planAt(db, uid)))).data().changeId, changeId);
      });
    }

    test('refused: a plan sent again under a change id the server already holds, and a plan written alone', async () => {
      const uid = newUid();
      const db = signedIn(env, uid);
      const first = planOf(uid);
      await assertSucceeds(commitPlan(db, uid, first));
      // A retry of a change that arrived: the record is there already.
      await assertFails(commitPlan(db, uid, planOf(uid, first.change.id)));
      // The plan alone, a whole new document with the server's time, under the
      // recorded id. Only one thing refuses this: the record was there before.
      await assertFails(setDoc(planAt(db, uid), planData(uid, first.change.id, { fourthDay: true })));
      // The plan alone under a new id. Only one thing refuses this: no record
      // of that change is there after the write.
      await assertFails(setDoc(planAt(db, uid), planData(uid, newId(), { fourthDay: true })));
      await assertFails(updateDoc(planAt(db, uid), { fourthDay: true }));
      assert.equal((await assertSucceeds(getDoc(planAt(db, uid)))).data().fourthDay, false);
      // The same replacement with its record is accepted.
      const second = planOf(uid);
      second.plan = planData(uid, second.change.id, { fourthDay: true });
      await assertSucceeds(commitPlan(db, uid, second));
      assert.equal((await assertSucceeds(getDoc(planAt(db, uid)))).data().fourthDay, true);
    });

    test('refused: his plan is never deleted, a change record is never changed or deleted, and no second document sits beside his plan', async () => {
      const uid = newUid();
      const db = signedIn(env, uid);
      const first = planOf(uid);
      await assertSucceeds(commitPlan(db, uid, first));
      await assertFails(deleteDoc(planAt(db, uid)));
      await assertFails(updateDoc(changeAt(db, uid, first.change.id), { receivedAt: serverTimestamp() }));
      await assertFails(setDoc(changeAt(db, uid, first.change.id), changeData(uid, first.change.id)));
      await assertFails(deleteDoc(changeAt(db, uid, first.change.id)));
      // A second document beside his plan, sound in itself and sent with the
      // record of its change: refused. The same two at `current` are accepted.
      const spare = planOf(uid);
      const beside = writeBatch(db);
      beside.set(doc(db, 'users', uid, 'workoutPlan', 'next'), spare.plan);
      beside.set(changeAt(db, uid, spare.change.id), spare.change.data);
      await assertFails(beside.commit());
      // Alone, and beside a sound change of his plan: refused too, and that
      // change is accepted once nothing stands beside it.
      await assertFails(setDoc(doc(db, 'users', uid, 'workoutPlan', 'next'), planData(uid, first.change.id)));
      const both = writeBatch(db);
      both.set(planAt(db, uid), spare.plan);
      both.set(changeAt(db, uid, spare.change.id), spare.change.data);
      both.set(doc(db, 'users', uid, 'workoutPlan', 'next'), spare.plan);
      await assertFails(both.commit());
      await assertSucceeds(commitPlan(db, uid, spare));
      await assertFails(getDoc(doc(db, 'users', uid, 'workoutPlan', 'next')));
      // His one plan is read by its path; the rules allow no listing beside it.
      await assertFails(getDocs(collection(db, 'users', uid, 'workoutPlan')));
    });

    // A record that is there is never written again, also in a write where
    // his plan takes on its id a second time. Two rules refuse that write:
    // the record's (create only) and the plan's (the record of its change
    // must not have been there before). From a client they cannot be set
    // apart, since a record's rule passes only in a write that changes his
    // plan to its id. Checked on 2026-12-23: with the record's rule widened
    // to updates, this write is still refused, by the plan's rule.
    test('refused: a change record that is there is not written again, also together with a plan that takes on its id again; the same write under a new id is accepted', async () => {
      const uid = newUid();
      const db = signedIn(env, uid);
      const first = planOf(uid);
      await assertSucceeds(commitPlan(db, uid, first));
      // His plan moves on to another change, so it no longer carries the
      // first one's id.
      await assertSucceeds(commitPlan(db, uid, planOf(uid)));
      const before = await assertSucceeds(getDoc(changeAt(db, uid, first.change.id)));
      for (const write of ['set', 'update']) {
        const again = writeBatch(db);
        again.set(planAt(db, uid), planData(uid, first.change.id));
        if (write === 'set') again.set(changeAt(db, uid, first.change.id), changeData(uid, first.change.id));
        else again.update(changeAt(db, uid, first.change.id), { receivedAt: serverTimestamp() });
        await assertFails(again.commit(), `the record written again by ${write}`);
      }
      const after = await assertSucceeds(getDoc(changeAt(db, uid, first.change.id)));
      assert.ok(after.data().receivedAt.isEqual(before.data().receivedAt), 'the record is as it was');
      await assertSucceeds(commitPlan(db, uid, planOf(uid)));
    });

    // Sent alone, a record is refused for more than one reason: no plan takes
    // on its change. Each fault on its own is in the list above, with a plan.
    test('refused: the record of a change sent without its plan, whatever its id or fields', async () => {
      const uid = newUid();
      const db = signedIn(env, uid);
      const sound = newId();
      for (const id of ['change-1', sound.toUpperCase()]) {
        await assertFails(setDoc(changeAt(db, uid, id), changeData(uid, id)));
      }
      await assertFails(setDoc(changeAt(db, uid, sound), { ...changeData(uid, sound), program: 'Forged' }));
      await assertFails(setDoc(changeAt(db, uid, sound), changeData(uid, sound)));
      // The same record, sound, is accepted with its plan.
      await assertSucceeds(commitPlan(db, uid, planOf(uid, sound)));
    });

    // Known problem K13, fixed in the contract: the record of a change is
    // accepted only in the write that creates or replaces his plan with the
    // same change id. Until slice 1 was brought up to it, this was a test of
    // the limit, accepted.
    test('refused: the record of a change sent without changing the plan, or with a plan of another change; accepted with its own plan', async () => {
      const uid = newUid();
      const db = signedIn(env, uid);
      const changeId = newId();
      // Alone, while he has no plan.
      await assertFails(setDoc(changeAt(db, uid, changeId), changeData(uid, changeId)));
      // Beside a plan of another change, with that change's own record.
      const other = planOf(uid);
      const beside = writeBatch(db);
      beside.set(planAt(db, uid), other.plan);
      beside.set(changeAt(db, uid, other.change.id), other.change.data);
      beside.set(changeAt(db, uid, changeId), changeData(uid, changeId));
      await assertFails(beside.commit());
      await asServer(env, async (server) => {
        assert.equal((await getDoc(planAt(server, uid))).exists(), false, 'no plan was stored');
        assert.equal((await getDocs(collection(server, 'users', uid, 'workoutPlanChanges'))).size, 0, 'no record was stored');
      });
      // With its own plan: accepted.
      await assertSucceeds(commitPlan(db, uid, planOf(uid, changeId)));
      // Alone, while he has a plan of another change.
      const later = newId();
      await assertFails(setDoc(changeAt(db, uid, later), changeData(uid, later)));
      assert.equal((await assertSucceeds(getDoc(planAt(db, uid)))).data().changeId, changeId);
    });

    // The record of the change his plan already carries cannot be made again
    // for a later write: before the write the plan must not carry that id. A
    // client can never delete a record; a Function deletes one only in account
    // deletion. The test deletes it itself to reach the condition.
    test('refused: the record of the change his plan already carries, made again after it is gone', async () => {
      const uid = newUid();
      const db = signedIn(env, uid);
      const first = planOf(uid);
      await assertSucceeds(commitPlan(db, uid, first));
      await asServer(env, (server) => deleteDoc(changeAt(server, uid, first.change.id)));
      await assertFails(setDoc(changeAt(db, uid, first.change.id), changeData(uid, first.change.id)));
      // A new change, with its plan, still goes through.
      await assertSucceeds(commitPlan(db, uid, planOf(uid)));
    });
  });

  // The refusals above stand one step outside each bound. These stand on the
  // bound itself, and name every permitted value of each field that takes one
  // of a few: a rule that refused a value the contract allows would leave
  // every refusal test passing.
  describe('the edge of every bound, and every permitted value, is accepted', () => {
    const workoutEdges = [
      ['a program of 1 character', (w) => { w.session.data.program = 'F'; }],
      ['a program of 40 characters', (w) => { w.session.data.program = 'p'.repeat(40); }],
      ['a title of 1 character', (w) => { w.session.data.title = 'A'; }],
      ['a title of 120 characters', (w) => { w.session.data.title = 't'.repeat(120); }],
      ['a session type of 1 character', (w) => { w.session.data.sessionType = 'A'; }],
      ['a session type of 24 characters', (w) => { w.session.data.sessionType = 's'.repeat(24); }],
      ['0 minutes', (w) => { w.session.data.minutes = 0; }],
      ['600 minutes', (w) => { w.session.data.minutes = 600; }],
      ['plan day 1', (w) => { w.session.data.planDay = 1; }],
      ['plan day 1,000', (w) => { w.session.data.planDay = 1000; }],
      ['plan week 1', (w) => { w.session.data.planWeek = 1; }],
      ['plan week 200', (w) => { w.session.data.planWeek = 200; }],
      ['a start offset of -840 minutes', (w) => { w.session.data.startUtcOffsetMinutes = -840; }],
      ['a start offset of 840 minutes', (w) => { w.session.data.startUtcOffsetMinutes = 840; }],
      ['a finish offset of -840 minutes', (w) => { w.session.data.finishUtcOffsetMinutes = -840; }],
      ['a finish offset of 840 minutes', (w) => { w.session.data.finishUtcOffsetMinutes = 840; }],
      ['a superset mark of 1 character', (w) => { w.session.data.supersetPlaces = '0'; }],
      ['a superset mark of 120 characters', (w) => {
        w.session.data.supersetPlaces = [...Array(39).fill('10'), '1', '2'].join(',');
        assert.equal(w.session.data.supersetPlaces.length, 120);
      }],
      ['a session that names 1 exercise and its 12 sets', (w) => { w.session.data.exerciseCount = 1; w.session.data.setCount = 12; }],
      ['a session that names no set', (w) => { w.session.data.setCount = 0; }],
      ['a session that names 40 exercises', (w) => { w.session.data.exerciseCount = 40; }],
      ['counts that add up to 250 documents', (w) => { w.session.data.exerciseCount = 40; w.session.data.setCount = 209; }],

      ['an exercise at position 0', (w) => { w.exercises[0].data.position = 0; }],
      ['an exercise at position 63', (w) => { w.exercises[0].data.position = 63; }],
      ['a movement id of 1 character', (w) => { w.exercises[0].data.movementId = 'm'; }],
      ['a movement id of 80 characters', (w) => { w.exercises[0].data.movementId = 'm'.repeat(80); }],
      ['an exercise name of 1 character', (w) => { w.exercises[0].data.name = 'n'; }],
      ['an exercise name of 120 characters', (w) => { w.exercises[0].data.name = 'n'.repeat(120); }],
      ['a prescription of 1 character', (w) => { w.exercises[0].data.prescription = 'p'; }],
      ['a prescription of 200 characters', (w) => { w.exercises[0].data.prescription = 'p'.repeat(200); }],
      ['an exercise measured in reps', (w) => { w.exercises[0].data.measure = 'reps'; }],
      ['an exercise measured in seconds', (w) => { w.exercises[0].data.measure = 'seconds'; }],
      ['an exercise measured by a tick', (w) => { w.exercises[0].data.measure = 'tick'; }],
      ['an exercise whose weight is required', (w) => { w.exercises[0].data.weightMode = 'required'; }],
      ['an exercise whose weight is optional', (w) => { w.exercises[0].data.weightMode = 'optional'; }],
      ['an exercise that takes no weight', (w) => { w.exercises[0].data.weightMode = 'none'; }],
      ['a rest of 0 seconds', (w) => { w.exercises[0].data.restBaseSeconds = 0; }],
      ['a rest of 3,600 seconds', (w) => { w.exercises[0].data.restBaseSeconds = 3600; }],

      ['a set at position 0', (w) => { w.sets[0].data.position = 0; }],
      ['a set at position 63', (w) => { w.sets[0].data.position = 63; }],
      ['a set with an empty target', (w) => { w.sets[0].data.target = ''; }],
      ['a set with a target of 200 characters', (w) => { w.sets[0].data.target = 't'.repeat(200); }],
      ['a set with no reps entered', (w) => { w.sets[0].data.reps = null; }],
      ['a set of 0 reps', (w) => { w.sets[0].data.reps = 0; }],
      ['a set of exactly 10,000 reps', (w) => { w.sets[0].data.reps = 10000; }],
      ['a set with no weight entered', (w) => { w.sets[0].data.weightLb = null; }],
      ['a set of 0 lb', (w) => { w.sets[0].data.weightLb = 0; }],
      ['a set of exactly 2,000 lb', (w) => { w.sets[0].data.weightLb = 2000; }],
      ['a set of a weight that is not a whole number', (w) => { w.sets[0].data.weightLb = 1999.5; }],
      ['a set that is ticked', (w) => { w.sets[0].data.ticked = true; }],
      ['a set that is not ticked', (w) => { w.sets[0].data.ticked = false; }],
    ];
    for (const [name, edge] of workoutEdges) {
      test(`accepted: a workout with ${name}, and it is stored as sent`, async () => {
        const uid = newUid();
        const db = signedIn(env, uid);
        const ids = workoutIds(2, 3);
        const workout = workoutOf(uid, ids);
        edge(workout);
        await assertSucceeds(commitWorkout(db, uid, workout));
        // Stored as sent: the value at the edge is the one on the server.
        const pieces = [
          ['workoutSessions', workout.session], ['workoutExercises', workout.exercises[0]], ['workoutSets', workout.sets[0]],
        ];
        for (const [name, piece] of pieces) {
          const stored = (await assertSucceeds(getDoc(doc(db, 'users', uid, name, piece.id)))).data();
          assert.deepEqual(without(stored, 'receivedAt'), without(piece.data, 'receivedAt'), `${name} is as sent`);
        }
      });
    }

    const eventEdges = [
      ['the devotional box', { item: 'devotional' }],
      ['the workout box', { item: 'workout' }],
      ['a box unticked', { done: false }],
      ['a UTC offset of -840 minutes', { utcOffsetMinutes: -840 }],
      ['a UTC offset of 840 minutes', { utcOffsetMinutes: 840 }],
      ['a chain length of 1', { chainLength: 1 }],
      ['a chain length of 100,000', { chainLength: 100000 }],
    ];
    for (const [name, over] of eventEdges) {
      test(`accepted: an event with ${name}, and it is stored as sent`, async () => {
        const uid = newUid();
        const db = signedIn(env, uid);
        const id = newId();
        const data = eventData(uid, id, over);
        await assertSucceeds(setDoc(eventAt(db, uid, id), data));
        const stored = (await assertSucceeds(getDoc(eventAt(db, uid, id)))).data();
        assert.deepEqual(without(stored, 'receivedAt'), without(data, 'receivedAt'));
      });
    }

    const planEdges = [
      ['a program of 1 character', { program: 'F' }],
      ['a program of 40 characters', { program: 'p'.repeat(40) }],
      ['equipment of 1 character', { equipment: 'e' }],
      ['equipment of 60 characters', { equipment: 'e'.repeat(60) }],
      ['rest on weekday 1', { restWeekday: 1, liftWeekdays: '2,4,6' }],
      ['rest on weekday 7', { restWeekday: 7, liftWeekdays: '1,3,5' }],
      ['lifting days 1, 2 and 7', { restWeekday: 4, liftWeekdays: '1,2,7' }],
      ['a fourth day', { fourthDay: true }],
      ['no fourth day', { fourthDay: false }],
    ];
    for (const [name, over] of planEdges) {
      test(`accepted: a plan with ${name}, and it is stored as sent`, async () => {
        const uid = newUid();
        const db = signedIn(env, uid);
        const sent = planOf(uid);
        sent.plan = planData(uid, sent.change.id, over);
        await assertSucceeds(commitPlan(db, uid, sent));
        const stored = (await assertSucceeds(getDoc(planAt(db, uid)))).data();
        assert.deepEqual(without(stored, 'receivedAt'), without(sent.plan, 'receivedAt'));
      });
    }

    test('accepted: an agreement to a version of 1 character and to one of 40; refused: one of 41, and an empty one', async () => {
      const uid = newUid();
      const db = signedIn(env, uid);
      for (const version of ['v', `v${'1'.repeat(39)}`, 'a.b_c-9']) {
        await assertSucceeds(setDoc(agreementAt(db, uid, version), agreementData(uid, version)), `version ${version}`);
        assert.equal((await assertSucceeds(getDoc(agreementAt(db, uid, version)))).data().version, version);
      }
      await assertFails(setDoc(agreementAt(db, uid, `v${'1'.repeat(40)}`), agreementData(uid, `v${'1'.repeat(40)}`)));
      // A version that begins with a mark, where a letter or digit belongs.
      await assertFails(setDoc(agreementAt(db, uid, '.v1'), agreementData(uid, '.v1')));
    });
  });

  describe('a day must be a day of the calendar (D6; F14)', () => {
    const pad = (n) => String(n).padStart(2, '0');
    const MONTH_DAYS_2026 = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
    // The last day of every month of 2026, the first of a month, and 29
    // February of leap years: divisible by 4 (each kind of last two digits:
    // 2004, 2012, 2024, 2028, 2032), and by 400 (1600, 2000, 2400).
    const DAYS = [
      ...MONTH_DAYS_2026.map((last, month) => `2026-${pad(month + 1)}-${pad(last)}`),
      '2026-01-01',
      '2004-02-29', '2012-02-29', '2024-02-29', '2028-02-29', '2032-02-29',
      '1600-02-29', '2000-02-29', '2400-02-29',
    ];
    // The day after the last of each month of 30 days; 29, 30 and 31
    // February of a year that is not a leap year; 29 February of a year
    // divisible by 100 and not by 400.
    // Also years that are not divisible by 4 (2001, 2013, 2025), centuries
    // not divisible by 400 (2200, 2300), day 00 and 32, a month of 00 and
    // 13, text around the date, and a number in place of the text.
    const NOT_DAYS = [
      '2026-04-31', '2026-06-31', '2026-09-31', '2026-11-31',
      '2026-02-29', '2027-02-29', '2026-02-30', '2026-02-31',
      '2100-02-29', '1900-02-29', '2200-02-29', '2300-02-29',
      '2001-02-29', '2013-02-29', '2025-02-29',
      '2026-01-00', '2026-01-32', '2026-00-10', '2026-13-10',
      ' 2026-01-31', '2026-01-31 ', '2026-01-31T00:00', 20260131,
    ];

    test('his event: a local date that does not exist is refused; the last day of every month, and 29 February of a leap year, are accepted', async () => {
      const uid = newUid();
      const db = signedIn(env, uid);
      for (const day of NOT_DAYS) {
        const id = newId();
        await assertFails(setDoc(eventAt(db, uid, id), eventData(uid, id, { localDate: day })), `${day} was accepted`);
      }
      for (const day of DAYS) {
        const id = newId();
        await assertSucceeds(setDoc(eventAt(db, uid, id), eventData(uid, id, { localDate: day })));
      }
    });

    test('his finished workout: a session whose day does not exist is refused whole; the last day of every month, and 29 February of a leap year, are accepted', async () => {
      const uid = newUid();
      const db = signedIn(env, uid);
      for (const day of NOT_DAYS) {
        const workout = workoutOf(uid, workoutIds(1, 1));
        workout.session.data.localDate = day;
        await assertFails(commitWorkout(db, uid, workout), `${day} was accepted`);
      }
      await asServer(env, async (server) => {
        assert.equal((await getDocs(collection(server, 'users', uid, 'workoutSessions'))).size, 0, 'no session was stored');
      });
      for (const day of DAYS) {
        const workout = workoutOf(uid, workoutIds(1, 1));
        workout.session.data.localDate = day;
        await assertSucceeds(commitWorkout(db, uid, workout));
      }
    });

    test('his plan: a start day that does not exist is refused; the last day of every month, and 29 February of a leap year, are accepted', async () => {
      const uid = newUid();
      const db = signedIn(env, uid);
      for (const day of NOT_DAYS) {
        const change = planOf(uid);
        change.plan.startDay = day;
        await assertFails(commitPlan(db, uid, change), `${day} was accepted`);
      }
      for (const day of DAYS) {
        const change = planOf(uid);
        change.plan.startDay = day;
        await assertSucceeds(commitPlan(db, uid, change));
        assert.equal((await assertSucceeds(getDoc(planAt(db, uid)))).data().startDay, day);
      }
    });
  });

  describe('his agreement to the terms', () => {
    test('he records his agreement to a version once, with the server\'s time, and reads it', async () => {
      const uid = newUid();
      const db = signedIn(env, uid);
      await assertSucceeds(setDoc(agreementAt(db, uid, '2026-12-placeholder'), agreementData(uid, '2026-12-placeholder')));
      const read = await assertSucceeds(getDoc(agreementAt(db, uid, '2026-12-placeholder')));
      assert.ok(read.data().receivedAt instanceof Timestamp);
      // A new version is a new record.
      await assertSucceeds(setDoc(agreementAt(db, uid, 'v2'), agreementData(uid, 'v2')));
      assert.equal((await assertSucceeds(getDocs(collection(db, 'users', uid, 'agreements')))).size, 2);
    });

    const faults = [
      ['whose version differs from its document id', (a) => { a.data.version = 'v9'; }],
      ['with a time the phone chose', (a) => { a.data.receivedAt = PHONE_TIME; }],
      ['with no time', (a) => { a.data = without(a.data, 'receivedAt'); }],
      ['with another man\'s uid in owner', (a) => { a.data.owner = newUid(); }],
      ['that carries any other text', (a) => { a.data.comment = 'I do not agree with section 4'; }],
      ['whose version is a sentence', (a) => { a.id = 'the first one'; a.data.version = 'the first one'; }],
      ['whose version is longer than its bound', (a) => { a.id = 'v'.repeat(41); a.data.version = 'v'.repeat(41); }],
    ];
    for (const [name, fault] of faults) {
      test(`refused: an agreement record ${name}; accepted without that fault`, async () => {
        const uid = newUid();
        const db = signedIn(env, uid);
        const broken = { id: 'v1', data: agreementData(uid, 'v1') };
        fault(broken);
        await assertFails(setDoc(agreementAt(db, uid, broken.id), broken.data));
        await assertSucceeds(setDoc(agreementAt(db, uid, 'v1'), agreementData(uid, 'v1')));
      });
    }

    test('refused: an agreement record is never changed, made again or deleted', async () => {
      const uid = newUid();
      const db = signedIn(env, uid);
      await assertSucceeds(setDoc(agreementAt(db, uid, 'v1'), agreementData(uid, 'v1')));
      await assertFails(updateDoc(agreementAt(db, uid, 'v1'), { receivedAt: serverTimestamp() }));
      await assertFails(setDoc(agreementAt(db, uid, 'v1'), agreementData(uid, 'v1')));
      await assertFails(deleteDoc(agreementAt(db, uid, 'v1')));
    });
  });

  describe('what only a Function writes', () => {
    test('he reads his account state, also when there is none, and can never write it', async () => {
      const uid = newUid();
      const db = signedIn(env, uid, { began: nowSeconds() - 60 });
      // No state document: no "Sign out everywhere" and no deletion. Nothing has
      // to be created when an account is made.
      assert.equal((await assertSucceeds(getDoc(statePath(db, uid)))).exists(), false);
      await assertFails(setDoc(statePath(db, uid), { signOutEverywhereAt: serverTimestamp() }));
      await assertFails(setDoc(statePath(db, uid), {}));

      await setSignOutEverywhere(env, uid, (nowSeconds() - 3600) * 1000);
      const read = await assertSucceeds(getDoc(statePath(db, uid)));
      assert.ok(read.data().signOutEverywhereAt instanceof Timestamp);
      // He cannot move the cutoff, set or clear a deletion marker, or remove the document.
      await assertFails(updateDoc(statePath(db, uid), { signOutEverywhereAt: Timestamp.fromMillis(0) }));
      await assertFails(updateDoc(statePath(db, uid), { deletion: { requestId: newId() } }));
      await assertFails(setDoc(statePath(db, uid), {}));
      await assertFails(deleteDoc(statePath(db, uid)));
      // No other document sits beside it, and the collection is not listed.
      await assertFails(getDoc(doc(db, 'users', uid, 'account', 'other')));
      await assertFails(setDoc(doc(db, 'users', uid, 'account', 'other'), { a: 1 }));
      await assertFails(getDocs(collection(db, 'users', uid, 'account')));
    });

    // A row that refuses everything has no allowed twin (known problem K15).
    test('refused: no client reads, lists, creates, changes or deletes a deletion decision, its owner included', async () => {
      const uid = newUid();
      const decisionId = newId();
      await asServer(env, (server) =>
        setDoc(decisionAt(server, uid, decisionId), { decision: 'refused', reason: 'old sign-in', at: Timestamp.now() }));
      const fresh = newId();
      for (const db of [signedIn(env, uid), signedIn(env, newUid()), signedOut(env)]) {
        await assertFails(getDoc(decisionAt(db, uid, decisionId)));
        await assertFails(getDocs(collection(db, 'users', uid, 'deletionDecisions')));
        await assertFails(setDoc(decisionAt(db, uid, fresh), { decision: 'accepted' }));
        await assertFails(updateDoc(decisionAt(db, uid, decisionId), { decision: 'accepted' }));
        await assertFails(setDoc(decisionAt(db, uid, decisionId), { decision: 'accepted' }));
        await assertFails(deleteDoc(decisionAt(db, uid, decisionId)));
      }
      // The server's document is as the Function left it.
      await asServer(env, async (server) => {
        assert.equal((await getDoc(decisionAt(server, uid, decisionId))).data().decision, 'refused');
        assert.equal((await getDoc(decisionAt(server, uid, fresh))).exists(), false);
      });
    });
  });

  describe('another signed-in man, and a signed-out client', () => {
    test('refused: another signed-in man reads nothing of his, by path or by listing', async () => {
      const man = await manWithEverything();
      const other = signedIn(env, newUid());
      for (const [name, path] of Object.entries(everyDocumentOf(other, man))) {
        await assertFails(getDoc(path), `another man reads his ${name}`);
      }
      for (const name of HIS_COLLECTIONS) {
        await assertFails(getDocs(collection(other, 'users', man.uid, name)), `another man lists his ${name}`);
      }
      // The owner reads each of the same documents, the deletion decision apart.
      for (const [name, path] of Object.entries(everyDocumentOf(man.db, man))) {
        if (name === 'deletionDecision') continue;
        assert.ok((await assertSucceeds(getDoc(path))).exists(), `he reads his own ${name}`);
      }
    });

    test('refused: another signed-in man writes nothing under his path, and nothing of his own with the other\'s uid in owner', async () => {
      const man = await manWithEverything();
      const otherUid = newUid();
      const other = signedIn(env, otherUid);

      // Under the first man's path, with either uid in owner.
      for (const owner of [man.uid, otherUid]) {
        const eventId = newId();
        await assertFails(setDoc(eventAt(other, man.uid, eventId), eventData(owner, eventId)));
        await assertFails(commitWorkout(other, man.uid, workoutOf(owner, workoutIds(1, 1))));
        // The session alone: no exercise or set rule can refuse it for him.
        await assertFails(commitWorkout(other, man.uid, sessionAlone(owner)), 'a session alone, for another man');
        await assertFails(commitPlan(other, man.uid, planOf(owner)));
        await assertFails(setDoc(agreementAt(other, man.uid, 'v2'), agreementData(owner, 'v2')));
        const changeId = newId();
        await assertFails(setDoc(changeAt(other, man.uid, changeId), changeData(owner, changeId)));
      }
      await assertFails(setDoc(statePath(other, man.uid), {}));
      // Every document of his that is there: not changed, not deleted.
      const kept = {};
      await asServer(env, async (server) => {
        for (const [name, path] of Object.entries(everyDocumentOf(server, man))) {
          kept[name] = (await getDoc(path)).data();
        }
      });
      for (const [name, path] of Object.entries(everyDocumentOf(other, man))) {
        await assertFails(updateDoc(path, { owner: otherUid }), `another man changes his ${name}`);
        await assertFails(setDoc(path, { owner: man.uid }, { merge: true }), `another man merges into his ${name}`);
        await assertFails(deleteDoc(path), `another man deletes his ${name}`);
      }
      await asServer(env, async (server) => {
        for (const [name, path] of Object.entries(everyDocumentOf(server, man))) {
          const now = await getDoc(path);
          assert.ok(now.exists(), `his ${name} is still there`);
          assert.deepEqual(now.data(), kept[name], `his ${name} is as it was`);
        }
      });

      // Under the path of a man who has nothing yet: here a plan would be
      // created, where above it would be replaced.
      const newcomer = newUid();
      for (const owner of [newcomer, otherUid]) {
        const eventId = newId();
        await assertFails(setDoc(eventAt(other, newcomer, eventId), eventData(owner, eventId)));
        await assertFails(commitWorkout(other, newcomer, workoutOf(owner, workoutIds(1, 1))));
        await assertFails(commitPlan(other, newcomer, planOf(owner)));
        await assertFails(setDoc(agreementAt(other, newcomer, 'v1'), agreementData(owner, 'v1')));
      }
      await assertSucceeds(commitPlan(signedIn(env, newcomer), newcomer, planOf(newcomer)));

      // Under his own path, with the first man's uid in owner.
      const eventId = newId();
      await assertFails(setDoc(eventAt(other, otherUid, eventId), eventData(man.uid, eventId)));
      await assertFails(commitWorkout(other, otherUid, workoutOf(man.uid, workoutIds(1, 1))));
      await assertFails(commitPlan(other, otherUid, planOf(man.uid)));
      // And the same under his own path with his own uid is accepted.
      await assertSucceeds(setDoc(eventAt(other, otherUid, eventId), eventData(otherUid, eventId)));
      await assertSucceeds(commitWorkout(other, otherUid, workoutOf(otherUid, workoutIds(1, 1))));
      await assertSucceeds(commitPlan(other, otherUid, planOf(otherUid)));
    });

    // In the writes above, a piece comes with a session the asker may not
    // create, and a plan with a record he may not create: that refusal alone
    // would refuse the write. Here each document comes by itself, so that
    // only its own rule answers. A piece alone and a plan alone have no sound
    // twin: sent by the owner they are refused too (an orphan piece, a plan
    // without its record), so these show that the path stays closed, not
    // which condition closes it. What is there afterwards is checked instead.
    test('refused: an exercise alone, a set alone and a plan alone, from another signed-in man and from a signed-out client, where he has them and where he has none', async () => {
      const man = await manWithEverything();
      const newcomer = newUid();
      const otherUid = newUid();
      const askers = [['another man', signedIn(env, otherUid), otherUid], ['a signed-out client', signedOut(env), null]];
      const planBefore = {};
      await asServer(env, async (server) => {
        planBefore.data = (await getDoc(planAt(server, man.uid))).data();
      });
      for (const [who, db, askerUid] of askers) {
        for (const target of [man.uid, newcomer]) {
          const where = target === man.uid ? 'where he has one' : 'where he has none';
          for (const owner of askerUid ? [target, askerUid] : [target]) {
            // Pieces of a session that is not there, and of the one that is.
            const fresh = workoutOf(owner, workoutIds(1, 1));
            const sessions = target === man.uid ? [fresh.session.id, man.ids.session] : [fresh.session.id];
            for (const sessionId of sessions) {
              const exerciseId = newId();
              const setId = newId();
              await assertFails(
                setDoc(doc(db, 'users', target, 'workoutExercises', exerciseId), exerciseData(owner, exerciseId, sessionId, 0)),
                `${who}, an exercise alone, ${where}`);
              await assertFails(
                setDoc(doc(db, 'users', target, 'workoutSets', setId), setData(owner, setId, sessionId, exerciseId, 0)),
                `${who}, a set alone, ${where}`);
              await assertFails(commitWorkout(db, target, { exercises: fresh.exercises, sets: fresh.sets }), `${who}, pieces without a session, ${where}`);
            }
            // The plan alone: created where there is none, replaced where there is one.
            await assertFails(setDoc(planAt(db, target), planData(owner, newId())), `${who}, a plan alone, ${where}`);
            await assertFails(commitPlan(db, target, { plan: planData(owner, newId()) }), `${who}, a plan alone in a batch, ${where}`);
            // Under the id of the change his plan carries, whose record is there.
            await assertFails(setDoc(planAt(db, target), planData(owner, man.changeId)), `${who}, a plan alone under a recorded change, ${where}`);
            await assertFails(updateDoc(planAt(db, target), { fourthDay: true }), `${who}, changes one field of the plan, ${where}`);
            await assertFails(setDoc(planAt(db, target), { fourthDay: true }, { merge: true }), `${who}, merges into the plan, ${where}`);
          }
        }
      }
      // Nothing came of it: his one exercise, his one set and his plan as they
      // were, and nothing under the path of the man who had nothing.
      await asServer(env, async (server) => {
        assert.equal((await getDocs(collection(server, 'users', man.uid, 'workoutExercises'))).size, 1);
        assert.equal((await getDocs(collection(server, 'users', man.uid, 'workoutSets'))).size, 1);
        assert.deepEqual((await getDoc(planAt(server, man.uid))).data(), planBefore.data, 'his plan is as it was');
        assert.equal((await getDocs(collection(server, 'users', man.uid, 'workoutPlanChanges'))).size, 1);
        for (const name of ['workoutSessions', 'workoutExercises', 'workoutSets', 'workoutPlan', 'workoutPlanChanges']) {
          assert.equal((await getDocs(collection(server, 'users', newcomer, name))).size, 0, `${name} of the man with nothing is empty`);
        }
      });
      // The paths are not closed to their owners: each sends a whole workout
      // and a plan with its record.
      for (const uid of [man.uid, newcomer]) {
        const own = signedIn(env, uid);
        await assertSucceeds(commitWorkout(own, uid, workoutOf(uid, workoutIds(1, 1))));
        await assertSucceeds(commitPlan(own, uid, planOf(uid)));
      }
    });

    test('refused: a collection-group query over any of his collections, also by the owner and also narrowed to one owner', async () => {
      const man = await manWithEverything();
      const groups = ['events', 'workoutSessions', 'workoutExercises', 'workoutSets',
        'workoutPlan', 'workoutPlanChanges', 'agreements', 'account', 'deletionDecisions'];
      for (const db of [signedIn(env, newUid()), man.db, signedOut(env)]) {
        for (const name of groups) {
          await assertFails(getDocs(collectionGroup(db, name)), `collection group ${name}`);
          await assertFails(getDocs(query(collectionGroup(db, name), where('owner', '==', man.uid))),
            `collection group ${name}, one owner`);
        }
      }
    });

    test('refused: a signed-out client reads and writes nothing', async () => {
      const man = await manWithEverything();
      const guest = signedOut(env);
      for (const [name, path] of Object.entries(everyDocumentOf(guest, man))) {
        await assertFails(getDoc(path), `signed out, reads ${name}`);
        await assertFails(deleteDoc(path), `signed out, deletes ${name}`);
      }
      for (const name of HIS_COLLECTIONS) {
        await assertFails(getDocs(collection(guest, 'users', man.uid, name)), `signed out, lists ${name}`);
      }
      const eventId = newId();
      await assertFails(setDoc(eventAt(guest, man.uid, eventId), eventData(man.uid, eventId)));
      await assertFails(commitWorkout(guest, man.uid, workoutOf(man.uid, workoutIds(1, 1))));
      await assertFails(commitWorkout(guest, man.uid, sessionAlone(man.uid)), 'a session alone, signed out');
      await assertSucceeds(commitWorkout(man.db, man.uid, sessionAlone(man.uid)));
      await assertFails(commitPlan(guest, man.uid, planOf(man.uid)));
      await assertFails(setDoc(agreementAt(guest, man.uid, 'v2'), agreementData(man.uid, 'v2')));
      await assertFails(setDoc(statePath(guest, man.uid), {}));
      await assertFails(setDoc(doc(guest, 'developer_smoke', man.uid, 'docs', 'first'), { marker: 'x' }));
      await assertFails(setDoc(doc(guest, 'groups', 'group-1'), { members: [] }));
    });

    // The app's emulator health check signs in with no account at all. That is
    // not a sign-in of S4a: such a phone is signed out to the man who holds it.
    test('refused: a session that is not a sign-in by Apple, Google or email and password reads and writes nothing of S4a', async () => {
      for (const provider of ['anonymous', 'custom', 'phone']) {
        const uid = newUid();
        const db = signedIn(env, uid, { provider });
        const eventId = newId();
        await assertFails(setDoc(eventAt(db, uid, eventId), eventData(uid, eventId)), `${provider}: event`);
        await assertFails(getDocs(events(db, uid)), `${provider}: list events`);
        await assertFails(commitWorkout(db, uid, workoutOf(uid, workoutIds(1, 1))), `${provider}: workout`);
        await assertFails(commitWorkout(db, uid, sessionAlone(uid)), `${provider}: a session alone`);
        await assertFails(commitPlan(db, uid, planOf(uid)), `${provider}: plan`);
        await assertFails(getDoc(planAt(db, uid)), `${provider}: read plan`);
        await assertFails(setDoc(agreementAt(db, uid, 'v1'), agreementData(uid, 'v1')), `${provider}: agreement`);
        await assertFails(getDoc(statePath(db, uid)), `${provider}: account state`);
      }
      // What a real sign-in of his stored: each document by its path, and
      // each collection by listing, in a session of the same uid that is not
      // one of the three.
      const man = await manWithEverything();
      for (const provider of ['anonymous', 'custom', 'phone']) {
        const db = signedIn(env, man.uid, { provider });
        for (const [name, path] of Object.entries(everyDocumentOf(db, man))) {
          await assertFails(getDoc(path), `${provider}: reads his ${name}`);
        }
        for (const name of HIS_COLLECTIONS) {
          await assertFails(getDocs(collection(db, 'users', man.uid, name)), `${provider}: lists his ${name}`);
        }
      }
      for (const provider of ['password', 'google.com', 'apple.com']) {
        const db = signedIn(env, man.uid, { provider });
        for (const [name, path] of Object.entries(everyDocumentOf(db, man))) {
          if (name === 'deletionDecision') continue;
          assert.ok((await assertSucceeds(getDoc(path))).exists(), `${provider}: reads his ${name}`);
        }
      }
      for (const provider of ['password', 'google.com', 'apple.com']) {
        const uid = newUid();
        const db = signedIn(env, uid, { provider });
        const eventId = newId();
        await assertSucceeds(setDoc(eventAt(db, uid, eventId), eventData(uid, eventId)), `${provider}: event`);
        await assertSucceeds(commitWorkout(db, uid, sessionAlone(uid)), `${provider}: a session alone`);
      }
    });

    // FNS-005: an address he has not confirmed yet holds back nothing.
    test('an email account uses S4a whether its address is confirmed or not, and neither reaches another man\'s', async () => {
      const man = await manWithEverything();
      for (const verified of [true, false]) {
        const uid = newUid();
        const db = signedIn(env, uid, { provider: 'password', verified });
        const eventId = newId();
        await assertSucceeds(setDoc(eventAt(db, uid, eventId), eventData(uid, eventId)));
        await assertSucceeds(commitWorkout(db, uid, workoutOf(uid, workoutIds(1, 1))));
        await assertSucceeds(commitPlan(db, uid, planOf(uid)));
        assert.equal((await assertSucceeds(getDocs(events(db, uid)))).size, 1);
        await assertFails(getDocs(events(db, man.uid)));
        const other = newId();
        await assertFails(setDoc(eventAt(db, man.uid, other), eventData(man.uid, other)));
      }
    });
  });

  describe('a token with a claim missing', () => {
    test('refused: a token that does not name its sign-in method, or does not say when its session began', async () => {
      for (const omit of [['provider'], ['auth_time']]) {
        const uid = newUid();
        const db = signedIn(env, uid, { omit });
        const eventId = newId();
        await assertFails(setDoc(eventAt(db, uid, eventId), eventData(uid, eventId)), `no ${omit}: event`);
        await assertFails(getDocs(events(db, uid)), `no ${omit}: list events`);
        await assertFails(commitWorkout(db, uid, workoutOf(uid, workoutIds(1, 1))), `no ${omit}: workout`);
        await assertFails(commitWorkout(db, uid, sessionAlone(uid)), `no ${omit}: a session alone`);
        await assertFails(commitPlan(db, uid, planOf(uid)), `no ${omit}: plan`);
        await assertFails(getDoc(planAt(db, uid)), `no ${omit}: read plan`);
        await assertFails(getDoc(statePath(db, uid)), `no ${omit}: account state`);
        // The same man with a whole token is accepted.
        await assertSucceeds(setDoc(eventAt(signedIn(env, uid), uid, eventId), eventData(uid, eventId)));
      }
    });

    test('refused: on the smoke path, a token that does not say when its session began cannot be held against a cutoff', async () => {
      const uid = newUid();
      await setSignOutEverywhere(env, uid, (nowSeconds() - 3600) * 1000);
      const silent = signedIn(env, uid, { provider: 'anonymous', omit: ['auth_time'] });
      await assertFails(getDoc(doc(silent, 'developer_smoke', uid)));
      await assertFails(setDoc(doc(silent, 'developer_smoke', uid, 'docs', 'x'), { marker: 'x' }));
      const whole = signedIn(env, uid, { provider: 'anonymous', began: nowSeconds() - 60 });
      await assertSucceeds(getDoc(doc(whole, 'developer_smoke', uid)));
    });
  });

  describe('anything outside his own path', () => {
    test('refused: groups, any other top-level path, his own root document, and any path under his own that the table does not name', async () => {
      const uid = newUid();
      const db = signedIn(env, uid);
      await assertFails(setDoc(doc(db, 'groups', 'group-1'), { members: [uid] }));
      await assertFails(getDoc(doc(db, 'groups', 'group-1')));
      await assertFails(getDocs(collection(db, 'groups')));
      await assertFails(setDoc(doc(db, 'groups', 'group-1', 'members', uid), { role: 'member' }));
      await assertFails(getDoc(doc(db, 'private_prayers', 'secret-1')));
      await assertFails(setDoc(doc(db, 'scoreboards', 'week-1'), { points: 1 }));
      await assertFails(getDocs(collection(db, 'users')));
      await assertFails(getDoc(doc(db, 'users', uid)));
      await assertFails(setDoc(doc(db, 'users', uid), { displayName: 'A man' }));
      for (const name of ['journal', 'fasting', 'settings', 'bodyMeasurements', 'prayers', 'restTimers']) {
        await assertFails(setDoc(doc(db, 'users', uid, name, 'one'), { text: 'private' }), `write ${name}`);
        await assertFails(getDoc(doc(db, 'users', uid, name, 'one')), `read ${name}`);
        await assertFails(getDocs(collection(db, 'users', uid, name)), `list ${name}`);
      }
      // A document nested under one the table does name.
      const eventId = newId();
      await assertSucceeds(setDoc(eventAt(db, uid, eventId), eventData(uid, eventId)));
      await assertFails(setDoc(doc(db, 'users', uid, 'events', eventId, 'notes', 'one'), { text: 'private' }));
    });

    test('refused: anything in Storage outside the emulator\'s smoke path', async () => {
      const uid = newUid();
      const storage = signedInStorage(env, uid);
      await assertFails(uploadBytes(ref(storage, `users/${uid}/photo.txt`), new Uint8Array([1])));
      await assertFails(getMetadata(ref(storage, `users/${uid}/photo.txt`)));
      await assertFails(uploadBytes(ref(storage, 'groups/group-1/proof.txt'), new Uint8Array([1])));
      // And what is there already, whoever asks.
      const path = `users/${uid}/kept.txt`;
      await env.withSecurityRulesDisabled(async (context) => {
        await uploadBytes(ref(context.storage(BUCKET), path), new Uint8Array([1, 2, 3]));
      });
      for (const [who, other] of [
        ['its owner', storage],
        ['another man', signedInStorage(env, newUid())],
        ['a signed-out phone', env.unauthenticatedContext().storage(BUCKET)],
      ]) {
        const kept = ref(other, path);
        await assertFails(getMetadata(kept), `${who} reads its details`);
        await assertFails(getBytes(kept), `${who} downloads it`);
        await assertFails(uploadBytes(kept, new Uint8Array([9])), `${who} writes over it`);
        await assertFails(updateMetadata(kept, { contentType: 'text/plain' }), `${who} changes its details`);
        await assertFails(deleteObject(kept), `${who} deletes it`);
        await assertFails(listAll(ref(other, `users/${uid}`)), `${who} lists it`);
      }
    });
  });

  describe('"Sign out everywhere" and account deletion', () => {
    // Everything a session of his may do, tried once: used for sessions that
    // must pass and for sessions that must be refused.
    async function tryEverything(db, uid, check, label) {
      // One of each is on his account already, so that a read that passes
      // finds something and a read that is refused is refused for his session.
      const held = { eventId: newId(), ids: workoutIds(1, 1), changeId: newId(), decisionId: newId(), version: `v-${newId()}` };
      const there = workoutOf(uid, held.ids);
      await asServer(env, async (server) => {
        const at = everyDocumentOf(server, { uid, ...held });
        await setDoc(at.event, eventData(uid, held.eventId));
        await setDoc(at.session, there.session.data);
        await setDoc(at.exercise, there.exercises[0].data);
        await setDoc(at.set, there.sets[0].data);
        await setDoc(at.planChange, changeData(uid, held.changeId));
        await setDoc(at.agreement, agreementData(uid, held.version));
      });
      const his = everyDocumentOf(db, { uid, ...held });
      for (const name of ['event', 'session', 'exercise', 'set', 'planChange', 'agreement']) {
        const read = getDoc(his[name]);
        await check(read, `${label}: read his ${name}`);
        if (check === assertSucceeds) assert.ok((await read).exists(), `${label}: his ${name} is there`);
      }
      // Taken away again, so that what is there afterwards came from him.
      await asServer(env, async (server) => {
        const at = everyDocumentOf(server, { uid, ...held });
        for (const name of ['event', 'session', 'exercise', 'set', 'planChange', 'agreement']) await deleteDoc(at[name]);
      });
      const eventId = newId();
      await check(setDoc(eventAt(db, uid, eventId), eventData(uid, eventId)), `${label}: create an event`);
      await check(getDocs(events(db, uid)), `${label}: list his events`);
      await check(commitWorkout(db, uid, workoutOf(uid, workoutIds(1, 1))), `${label}: send a workout`);
      await check(commitWorkout(db, uid, sessionAlone(uid)), `${label}: send a session alone`);
      await check(getDocs(collection(db, 'users', uid, 'workoutSessions')), `${label}: list his workouts`);
      await check(commitPlan(db, uid, planOf(uid)), `${label}: send his plan`);
      await check(getDoc(planAt(db, uid)), `${label}: read his plan`);
      const version = `v-${newId().slice(0, 8)}`;
      await check(setDoc(agreementAt(db, uid, version), agreementData(uid, version)), `${label}: record an agreement`);
      await check(getDoc(statePath(db, uid)), `${label}: read his account state`);
      await check(getDoc(eventAt(db, uid, eventId)), `${label}: read one event`);
      await check(getDocs(collection(db, 'users', uid, 'workoutExercises')), `${label}: list his exercises`);
      await check(getDocs(collection(db, 'users', uid, 'workoutSets')), `${label}: list his sets`);
      await check(getDocs(collection(db, 'users', uid, 'workoutPlanChanges')), `${label}: list the records of his changes`);
      await check(getDoc(agreementAt(db, uid, version)), `${label}: read an agreement`);
      await check(getDocs(collection(db, 'users', uid, 'agreements')), `${label}: list his agreements`);
      await check(setDoc(doc(db, 'developer_smoke', uid, 'docs', newId()), { marker: 'x' }), `${label}: write the smoke path`);
      await check(getDoc(doc(db, 'developer_smoke', uid)), `${label}: read the smoke path`);
    }

    test('a session that began before the cutoff is refused everything; one that began after it is not', async () => {
      const uid = newUid();
      const cutoff = nowSeconds() - 600;
      await setSignOutEverywhere(env, uid, cutoff * 1000 + 250);
      await tryEverything(signedIn(env, uid, { began: cutoff - 3600 }), uid, assertFails, 'began an hour before');
      await tryEverything(signedIn(env, uid, { began: cutoff + 60 }), uid, assertSucceeds, 'began a minute after');
    });

    test('a token refreshed after the cutoff, by a session that began before it, is still refused', async () => {
      const uid = newUid();
      const cutoff = nowSeconds() - 600;
      await setSignOutEverywhere(env, uid, cutoff * 1000);
      const refreshed = signedIn(env, uid, { began: cutoff - 3600, issued: cutoff + 30 });
      await tryEverything(refreshed, uid, assertFails, 'refreshed after the cutoff');
    });

    test('a session that began before the cutoff cannot replace a plan that is there; a later one can', async () => {
      const man = await manWithEverything();
      const cutoff = nowSeconds() - 600;
      await setSignOutEverywhere(env, man.uid, cutoff * 1000);
      const next = planOf(man.uid);
      await assertFails(commitPlan(signedIn(env, man.uid, { began: cutoff - 3600 }), man.uid, next));
      await asServer(env, async (server) => {
        assert.equal((await getDoc(planAt(server, man.uid))).data().changeId, man.changeId);
        assert.equal((await getDoc(changeAt(server, man.uid, next.change.id))).exists(), false);
      });
      await assertSucceeds(commitPlan(signedIn(env, man.uid, { began: cutoff + 60 }), man.uid, next));
    });

    test('a token whose session began at a fraction of a second is refused: it could pass a cutoff in that second', async () => {
      const uid = newUid();
      const cutoff = nowSeconds() - 600;
      await setSignOutEverywhere(env, uid, cutoff * 1000 + 250);
      await tryEverything(signedIn(env, uid, { began: cutoff + 0.5 }), uid, assertFails, 'half a second');
      // On the smoke path too, in the session the health check makes.
      const smoke = { provider: 'anonymous', began: cutoff + 0.5 };
      await assertFails(getDoc(doc(signedIn(env, uid, smoke), 'developer_smoke', uid)));
      await assertFails(getMetadata(ref(
        signedInStorage(env, uid, smoke), `developer_smoke/${uid}/__healthcheck_missing__.txt`)));
      await assertSucceeds(getDoc(doc(signedIn(env, uid, { ...smoke, began: cutoff + 1 }), 'developer_smoke', uid)));
    });

    test('a session that began in the same second as the cutoff is refused; the next second passes', async () => {
      const uid = newUid();
      const cutoff = nowSeconds() - 600;
      // The cutoff is partway through its second.
      await setSignOutEverywhere(env, uid, cutoff * 1000 + 700);
      await tryEverything(signedIn(env, uid, { began: cutoff }), uid, assertFails, 'the same second');
      await tryEverything(signedIn(env, uid, { began: cutoff + 1 }), uid, assertSucceeds, 'the next second');

      // And with the cutoff exactly on a second.
      const exact = newUid();
      await setSignOutEverywhere(env, exact, cutoff * 1000);
      const eventId = newId();
      await assertFails(setDoc(eventAt(signedIn(env, exact, { began: cutoff }), exact, eventId), eventData(exact, eventId)));
      await assertSucceeds(setDoc(eventAt(signedIn(env, exact, { began: cutoff + 1 }), exact, eventId), eventData(exact, eventId)));
    });

    test('"Sign out everywhere" on one account refuses nothing on another', async () => {
      const uid = newUid();
      await setSignOutEverywhere(env, uid, nowSeconds() * 1000);
      const other = newUid();
      await tryEverything(signedIn(env, other, { began: nowSeconds() - 3600 }), other, assertSucceeds, 'another account');
    });

    test('while the deletion marker is set, every token of his is refused everything, and nothing is stored', async () => {
      const man = await manWithEverything();
      await setDeletionMarker(env, man.uid);
      // Also a session that began after any cutoff, a moment ago.
      for (const began of [nowSeconds() - 3600, nowSeconds() - 1]) {
        const db = signedIn(env, man.uid, { began });
        await tryEverything(db, man.uid, assertFails, `marker set, began ${began}`);
        for (const [name, path] of Object.entries(everyDocumentOf(db, man))) {
          await assertFails(getDoc(path), `marker set, reads ${name}`);
        }
      }
      // What was refused left nothing: one event, one session, as before.
      await asServer(env, async (server) => {
        assert.equal((await getDocs(events(server, man.uid))).size, 1);
        assert.equal((await getDocs(collection(server, 'users', man.uid, 'workoutSessions'))).size, 1);
        assert.equal((await getDocs(collection(server, 'developer_smoke', man.uid, 'docs'))).size, 0);
        const agreements = await getDocs(collection(server, 'users', man.uid, 'agreements'));
        assert.deepEqual(agreements.docs.map((one) => one.id), ['v1']);
        assert.equal((await getDoc(planAt(server, man.uid))).data().changeId, man.changeId);
      });
    });

    // tryEverything creates a smoke document and reads the smoke root. This
    // takes one that is already there through every other verb.
    test('while the deletion marker is set, a smoke document of his that is already there is not read, listed, changed or deleted, and stays as it was', async () => {
      const uid = newUid();
      const child = (db) => doc(db, 'developer_smoke', uid, 'docs', 'kept');
      const list = (db) => getDocs(collection(db, 'developer_smoke', uid, 'docs'));
      const owner = signedIn(env, uid);
      await assertSucceeds(setDoc(child(owner), { marker: 'one' }));
      // Before the marker, every one of these is his to do.
      assert.equal((await assertSucceeds(getDoc(child(owner)))).data().marker, 'one');
      assert.equal((await assertSucceeds(list(owner))).size, 1);
      await assertSucceeds(updateDoc(child(owner), { marker: 'two' }));

      await setDeletionMarker(env, uid);
      for (const [label, db] of [
        ['the session he had', owner],
        ['a session begun a moment ago', signedIn(env, uid, { began: nowSeconds() - 1 })],
        ['the session the health check makes', signedIn(env, uid, { provider: 'anonymous' })],
      ]) {
        await assertFails(getDoc(child(db)), `${label}: reads it`);
        await assertFails(list(db), `${label}: lists it`);
        await assertFails(updateDoc(child(db), { marker: 'three' }), `${label}: changes it`);
        await assertFails(setDoc(child(db), { marker: 'three' }), `${label}: writes over it`);
        await assertFails(setDoc(child(db), { other: 'x' }, { merge: true }), `${label}: merges into it`);
        await assertFails(deleteDoc(child(db)), `${label}: deletes it`);
      }
      await asServer(env, async (server) => {
        const all = await getDocs(collection(server, 'developer_smoke', uid, 'docs'));
        assert.deepEqual(all.docs.map((one) => [one.id, one.data()]), [['kept', { marker: 'two' }]], 'it is as it was');
      });
    });

    test('a write with a still-valid token after his data is deleted, and before the marker is removed, is refused', async () => {
      const uid = newUid();
      // As the server stands between steps 4 and 6: nothing of his but the marker.
      await setDeletionMarker(env, uid);
      const db = signedIn(env, uid, { began: nowSeconds() - 120 });
      await tryEverything(db, uid, assertFails, 'after the data is deleted');
      await asServer(env, async (server) => {
        for (const name of ['events', 'workoutSessions', 'workoutExercises', 'workoutSets', 'workoutPlan', 'workoutPlanChanges', 'agreements']) {
          assert.equal((await getDocs(collection(server, 'users', uid, name))).size, 0, `${name} is empty`);
        }
      });
    });

    test('a state document that holds neither a cutoff nor a marker refuses nothing', async () => {
      const uid = newUid();
      await asServer(env, (server) => setDoc(statePath(server, uid), {}));
      await tryEverything(signedIn(env, uid), uid, assertSucceeds, 'empty state');
    });

    test('a cutoff the rules cannot read refuses him, and a marker of any value is a marker', async () => {
      const unreadable = newUid();
      await asServer(env, (server) => setDoc(statePath(server, unreadable), { signOutEverywhereAt: 'yesterday' }));
      await tryEverything(signedIn(env, unreadable), unreadable, assertFails, 'a cutoff that is not a time');

      const empty = newUid();
      await asServer(env, (server) => setDoc(statePath(server, empty), { deletion: null }));
      await tryEverything(signedIn(env, empty), empty, assertFails, 'a marker with no content');
    });
  });

  describe('the emulator\'s smoke path', () => {
    test('its owner reads and writes it, also in the session the app\'s health check makes; nobody else does', async () => {
      const uid = newUid();
      for (const provider of ['password', 'anonymous']) {
        const db = signedIn(env, uid, { provider });
        await assertSucceeds(setDoc(doc(db, 'developer_smoke', uid, 'docs', provider), { marker: 'local-only' }));
        await assertSucceeds(getDoc(doc(db, 'developer_smoke', uid)));
        await assertSucceeds(deleteDoc(doc(db, 'developer_smoke', uid, 'docs', provider)));
      }
      const smoke = (db) => doc(db, 'developer_smoke', uid, 'docs', 'kept');
      const list = (db) => getDocs(collection(db, 'developer_smoke', uid, 'docs'));
      const owner = signedIn(env, uid);
      await assertSucceeds(setDoc(smoke(owner), { marker: 'one' }));
      for (const [who, db] of [['another man', signedIn(env, newUid())], ['a signed-out phone', signedOut(env)]]) {
        await assertFails(updateDoc(smoke(db), { marker: 'two' }), `${who} changes it`);
        await assertFails(list(db), `${who} lists it`);
        await assertFails(deleteDoc(smoke(db)), `${who} deletes it`);
      }
      await assertSucceeds(updateDoc(smoke(owner), { marker: 'two' }));
      assert.ok((await assertSucceeds(list(owner))).size >= 1);
      await setSignOutEverywhere(env, uid, (nowSeconds() + 60) * 1000);
      await assertFails(updateDoc(smoke(owner), { marker: 'three' }));
      await assertFails(list(owner));
      await assertFails(deleteDoc(smoke(owner)));
      await setSignOutEverywhere(env, uid, 1000);
      await assertSucceeds(deleteDoc(smoke(owner)));
      const other = signedIn(env, newUid());
      await assertFails(getDoc(doc(other, 'developer_smoke', uid)));
      await assertFails(setDoc(doc(other, 'developer_smoke', uid, 'docs', 'x'), { marker: 'x' }));
      await assertFails(getDoc(doc(signedOut(env), 'developer_smoke', uid)));
    });

    // D6: "the one path the health check asks". The answer to the one object
    // it asks for is "not found", which is what the app's check looks for; a
    // refusal is "unauthorized", which assertFails looks for.
    const HEALTH_CHECK = (uid) => `developer_smoke/${uid}/__healthcheck_missing__.txt`;
    const notFound = (error) => error.code === 'storage/object-not-found';

    test('in Storage its owner asks after the one object the app\'s health check asks for, also in the session that check makes; nothing else is allowed', async () => {
      const uid = newUid();
      for (const provider of ['password', 'anonymous']) {
        const storage = signedInStorage(env, uid, { provider });
        const missing = ref(storage, HEALTH_CHECK(uid));
        await assert.rejects(getMetadata(missing), notFound);
        // Any other object under his prefix is refused, also one of the same
        // name further down.
        await assertFails(getMetadata(ref(storage, `developer_smoke/${uid}/other.txt`)));
        await assertFails(getMetadata(ref(storage, `developer_smoke/${uid}/nested/__healthcheck_missing__.txt`)));
        await assertFails(getMetadata(ref(storage, `developer_smoke/${uid}/__healthcheck_missing__.txt.bak`)));
        await assertFails(uploadBytes(missing, new Uint8Array([1])));
        await assertFails(uploadBytes(ref(storage, `developer_smoke/${uid}/photo.txt`), new Uint8Array([1])));
        await assertFails(listAll(ref(storage, `developer_smoke/${uid}`)));
        // Nor at the one path he may ask after: asking is not listing.
        await assertFails(listAll(missing));
        await assertFails(deleteObject(missing));
      }
      const other = signedInStorage(env, newUid());
      await assertFails(getMetadata(ref(other, HEALTH_CHECK(uid))));
      await assertFails(uploadBytes(ref(other, `developer_smoke/${uid}/photo.txt`), new Uint8Array([1])));
      await assertFails(getMetadata(ref(env.unauthenticatedContext().storage(BUCKET), HEALTH_CHECK(uid))));
    });

    // The rule allows the one object only while it is not there: asking
    // after it answers "not found", and nothing stored under that name, by
    // a fixture or by a privileged writer, can be read or downloaded through
    // it. The test stores it with the rules switched off to reach that case.
    test('in Storage the health check\'s object, once something is stored under its name, is refused to its owner: its details and its contents', async () => {
      const uid = newUid();
      await env.withSecurityRulesDisabled(async (context) => {
        await uploadBytes(ref(context.storage(BUCKET), HEALTH_CHECK(uid)), new Uint8Array([1, 2, 3]));
      });
      for (const provider of ['password', 'anonymous']) {
        const storage = signedInStorage(env, uid, { provider });
        await assertFails(getMetadata(ref(storage, HEALTH_CHECK(uid))));
        await assertFails(getBytes(ref(storage, HEALTH_CHECK(uid))));
        await assertFails(uploadBytes(ref(storage, HEALTH_CHECK(uid)), new Uint8Array([9])));
        await assertFails(updateMetadata(ref(storage, HEALTH_CHECK(uid)), { contentType: 'text/plain' }));
        await assertFails(deleteObject(ref(storage, HEALTH_CHECK(uid))));
      }
      await env.withSecurityRulesDisabled(async (context) => {
        const still = await getBytes(ref(context.storage(BUCKET), HEALTH_CHECK(uid)));
        assert.deepEqual([...new Uint8Array(still)], [1, 2, 3], 'it is as it was stored');
      });
      // Another man's object of that name, not there, still answers "not
      // found" to its own owner.
      const other = newUid();
      await assert.rejects(getMetadata(ref(signedInStorage(env, other), HEALTH_CHECK(other))), notFound);
    });

    test('in Storage the health check\'s object, once something is stored under its name, is refused to another man and to a signed-out client: its details, its contents, and every change', async () => {
      const uid = newUid();
      await env.withSecurityRulesDisabled(async (context) => {
        await uploadBytes(ref(context.storage(BUCKET), HEALTH_CHECK(uid)), new Uint8Array([1, 2, 3]), { contentType: 'text/plain' });
      });
      const askers = [
        ['another man', signedInStorage(env, newUid())],
        ['another man in the session the health check makes', signedInStorage(env, newUid(), { provider: 'anonymous' })],
        ['a signed-out client', env.unauthenticatedContext().storage(BUCKET)],
      ];
      for (const [who, storage] of askers) {
        const there = ref(storage, HEALTH_CHECK(uid));
        await assertFails(getMetadata(there), `${who} asks after it`);
        await assertFails(getBytes(there), `${who} downloads it`);
        await assertFails(uploadBytes(there, new Uint8Array([9])), `${who} writes over it`);
        await assertFails(updateMetadata(there, { contentType: 'application/json' }), `${who} changes its details`);
        await assertFails(deleteObject(there), `${who} deletes it`);
        await assertFails(listAll(ref(storage, `developer_smoke/${uid}`)), `${who} lists beside it`);
      }
      await env.withSecurityRulesDisabled(async (context) => {
        const there = ref(context.storage(BUCKET), HEALTH_CHECK(uid));
        assert.deepEqual([...new Uint8Array(await getBytes(there))], [1, 2, 3], 'it is as it was stored');
        assert.equal((await getMetadata(there)).contentType, 'text/plain', 'its details are as they were');
      });
      // The askers are not refused everything: each signed-in one still asks
      // after his own object, which is not there.
      const self = newUid();
      await assert.rejects(getMetadata(ref(signedInStorage(env, self), HEALTH_CHECK(self))), notFound);
    });

    // The same edge cases as the Firestore rules' account state: an empty
    // state document refuses nothing; a marker with no content is a marker;
    // a cutoff that is not a time refuses; a token that does not say when
    // its session began cannot pass a cutoff. And a name one segment longer
    // than the object's is refused.
    test('in Storage the health check\'s object reads the account state as the Firestore rules do, and a longer name is refused', async () => {
      const notFoundFor = (uid, options) =>
        assert.rejects(getMetadata(ref(signedInStorage(env, uid, options), HEALTH_CHECK(uid))), notFound);
      const refusedFor = (uid, options) =>
        assertFails(getMetadata(ref(signedInStorage(env, uid, options), HEALTH_CHECK(uid))));

      const empty = newUid();
      await asServer(env, (server) => setDoc(statePath(server, empty), {}));
      await notFoundFor(empty);

      const nullMarker = newUid();
      await asServer(env, (server) => setDoc(statePath(server, nullMarker), { deletion: null }));
      await refusedFor(nullMarker);

      const textCutoff = newUid();
      await asServer(env, (server) => setDoc(statePath(server, textCutoff), { signOutEverywhereAt: 'yesterday' }));
      await refusedFor(textCutoff);

      const noAuthTime = newUid();
      await setSignOutEverywhere(env, noAuthTime, (nowSeconds() - 600) * 1000);
      await refusedFor(noAuthTime, { omit: ['auth_time'] });
      await notFoundFor(noAuthTime);

      const longer = newUid();
      await assertFails(getMetadata(ref(signedInStorage(env, longer), `${HEALTH_CHECK(longer)}/child`)));
    });

    test('in Storage the health check\'s object carries the two conditions: a session that began before "Sign out everywhere", or any session while his account is being deleted, is refused', async () => {
      const uid = newUid();
      const began = nowSeconds() - 600;
      await setSignOutEverywhere(env, uid, (began + 60) * 1000);
      for (const provider of ['password', 'anonymous']) {
        await assertFails(getMetadata(ref(signedInStorage(env, uid, { provider, began }), HEALTH_CHECK(uid))));
        await assert.rejects(
          getMetadata(ref(signedInStorage(env, uid, { provider, began: began + 120 }), HEALTH_CHECK(uid))), notFound);
      }
      // A session that began in the same second as the cutoff is refused; the
      // next second passes, as in Firestore.
      const same = newUid();
      const second = nowSeconds() - 300;
      await setSignOutEverywhere(env, same, second * 1000 + 500);
      await assertFails(getMetadata(ref(signedInStorage(env, same, { began: second }), HEALTH_CHECK(same))));
      await assert.rejects(getMetadata(ref(signedInStorage(env, same, { began: second + 1 }), HEALTH_CHECK(same))), notFound);
      // A cutoff exactly on a second: a session that began in that second is
      // refused, as one that began at the cutoff, not after it.
      const exact = newUid();
      await setSignOutEverywhere(env, exact, second * 1000);
      await assertFails(getMetadata(ref(signedInStorage(env, exact, { began: second }), HEALTH_CHECK(exact))));
      await assert.rejects(getMetadata(ref(signedInStorage(env, exact, { began: second + 1 }), HEALTH_CHECK(exact))), notFound);
      const marked = newUid();
      await assert.rejects(getMetadata(ref(signedInStorage(env, marked), HEALTH_CHECK(marked))), notFound);
      await setDeletionMarker(env, marked);
      for (const provider of ['password', 'anonymous']) {
        await assertFails(getMetadata(ref(signedInStorage(env, marked, { provider }), HEALTH_CHECK(marked))));
      }
    });

    // Last, because it changes the ruleset the emulator holds, and puts it back.
    test('with the smoke path taken out, as before any cloud project, its owner is refused there and his own data still works', async () => {
      const full = rulesText();
      const fullStorage = storageRulesText();
      const withoutSmoke = withoutSmokePath(full);
      const storageWithoutSmoke = withoutSmokePath(fullStorage);
      assert.equal(withoutSmoke.includes('developer_smoke'), false, 'nothing of the smoke path is left in the Firestore rules');
      assert.equal(storageWithoutSmoke.includes('developer_smoke'), false, 'nothing of the smoke path is left in the Storage rules');

      const uid = newUid();
      let bare;
      try {
        bare = await openEnvironment(withoutSmoke, storageWithoutSmoke);
        for (const provider of ['password', 'anonymous']) {
          await assertFails(getMetadata(ref(signedInStorage(bare, uid, { provider }),
            `developer_smoke/${uid}/__healthcheck_missing__.txt`)));
          const db = signedIn(bare, uid, { provider });
          await assertFails(setDoc(doc(db, 'developer_smoke', uid, 'docs', 'first'), { marker: 'x' }));
          await assertFails(getDoc(doc(db, 'developer_smoke', uid)));
          await assertFails(getDocs(collection(db, 'developer_smoke', uid, 'docs')));
        }
        const db = signedIn(bare, uid);
        const eventId = newId();
        await assertSucceeds(setDoc(eventAt(db, uid, eventId), eventData(uid, eventId)));
        await assertSucceeds(commitWorkout(db, uid, workoutOf(uid, workoutIds(1, 1))));
      } finally {
        // The whole ruleset goes back whatever failed above, and also when
        // closing the other environment fails.
        try {
          if (bare) await bare.cleanup();
        } finally {
          const restored = await openEnvironment(full, fullStorage);
          await restored.cleanup();
        }
      }
      // The emulator holds both whole rulesets again.
      await assertSucceeds(getDoc(doc(signedIn(env, uid), 'developer_smoke', uid)));
      await assert.rejects(
        getMetadata(ref(signedInStorage(env, uid), `developer_smoke/${uid}/__healthcheck_missing__.txt`)),
        (error) => error.code === 'storage/object-not-found');
    });
  });
});
