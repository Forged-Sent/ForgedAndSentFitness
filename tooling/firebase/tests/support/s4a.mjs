// What the S4a rules tests share: who is asking, and well-formed documents.
//
// Every document here is one the rules must accept as it stands. Where it can,
// a test that expects a refusal takes one of these and breaks exactly one
// thing, then sends the unbroken one under the same id and expects it to be
// accepted. So that refusal is known to come from the fault, and the test
// fails against a ruleset that refuses everything. Not every refusal can be
// set apart like that: a wrong id has no sound twin under the same id, the
// parts of a workout and a plan with its record are refused together, and
// some paths accept nothing at all. Those tests say so where they stand.
//
// Contract: docs/features/sign-in-own-data-sync/design.md, "Firestore rules as
// a table". Emulator only, project demo-forgedandsent, no real account.
import { randomUUID } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment } from '@firebase/rules-unit-testing';
import { Timestamp, doc, serverTimestamp, setDoc, writeBatch } from 'firebase/firestore';

export const PROJECT = 'demo-forgedandsent';
export const RULES_FILE = 'firebase/firestore.rules';
export const STORAGE_RULES_FILE = 'firebase/storage.rules';
export const FIRESTORE = { host: '127.0.0.1', port: 8080 };
export const STORAGE = { host: '127.0.0.1', port: 9199 };
export const BUCKET = 'gs://demo-forgedandsent.appspot.com';

export function rulesText() {
  return readFileSync(RULES_FILE, 'utf8');
}

export function storageRulesText() {
  return readFileSync(STORAGE_RULES_FILE, 'utf8');
}

// A ruleset as it must be before any cloud project: its marked smoke path
// taken out, from the BEGIN line to the END line.
export function withoutSmokePath(text) {
  const begin = text.indexOf('// BEGIN developer smoke path');
  const end = text.indexOf('// END developer smoke path');
  if (begin < 0 || end < begin) {
    throw new Error('the ruleset does not mark where its smoke path begins and ends');
  }
  return text.slice(0, begin) + text.slice(text.indexOf('\n', end) + 1);
}

export function openEnvironment(firestoreRules = rulesText(), storageRules = storageRulesText()) {
  return initializeTestEnvironment({
    projectId: PROJECT,
    firestore: { ...FIRESTORE, rules: firestoreRules },
    storage: { ...STORAGE, rules: storageRules },
  });
}

// ---- who is asking ---------------------------------------------------------

export const newUid = () => `man-${randomUUID()}`;
// Every id made here holds a letter, so that its uppercase form differs.
export const newId = () => {
  let id = randomUUID();
  while (!/[a-f]/.test(id)) id = randomUUID();
  return id;
};
export const nowSeconds = () => Math.floor(Date.now() / 1000);

// A test token for a man signed in as S4a signs him in. `began` is the second
// his session began (the token's auth_time); `issued` is when this token was
// made, which moves on every refresh while `began` stays.
// `verified` is whether his email address is confirmed; left out, the token
// does not say.
// `omit` leaves a claim out of the token altogether: 'provider' or 'auth_time'.
function tokenOf({ provider = 'password', began, issued, verified, omit = [] } = {}) {
  const authTime = began ?? nowSeconds() - 60;
  return {
    // A key that is undefined is dropped when the token is written out.
    auth_time: omit.includes('auth_time') ? undefined : authTime,
    email_verified: verified,
    iat: issued ?? Math.max(authTime, nowSeconds() - 30),
    firebase: omit.includes('provider')
      ? { identities: {} }
      : { sign_in_provider: provider, identities: {} },
  };
}

export function signedIn(env, uid, options) {
  return env.authenticatedContext(uid, tokenOf(options)).firestore();
}

export function signedInStorage(env, uid, options) {
  return env.authenticatedContext(uid, tokenOf(options)).storage(BUCKET);
}

export function signedOut(env) {
  return env.unauthenticatedContext().firestore();
}

// What only a Function may write. The tests write it themselves, with the
// rules switched off for that one write.
export async function asServer(env, work) {
  await env.withSecurityRulesDisabled(async (context) => work(context.firestore()));
}

export function statePath(db, uid) {
  return doc(db, 'users', uid, 'account', 'state');
}

export async function setSignOutEverywhere(env, uid, atMillis) {
  await asServer(env, (db) =>
    setDoc(statePath(db, uid), { signOutEverywhereAt: Timestamp.fromMillis(atMillis) }, { merge: true }));
}

export async function setDeletionMarker(env, uid) {
  await asServer(env, (db) =>
    setDoc(statePath(db, uid), {
      deletion: { requestId: newId(), requestedAt: Timestamp.now(), step: 2 },
    }, { merge: true }));
}

// ---- well-formed documents -------------------------------------------------

const at = (iso) => Timestamp.fromDate(new Date(iso));

export function eventData(uid, id, over = {}) {
  return {
    id,
    owner: uid,
    localDate: '2026-12-08',
    item: 'devotional',
    done: true,
    tappedAtUtc: at('2026-12-08T13:05:00Z'),
    utcOffsetMinutes: -420,
    replaces: null,
    chainLength: 1,
    schema: 1,
    receivedAt: serverTimestamp(),
    ...over,
  };
}

export function sessionData(uid, id, over = {}) {
  return {
    id,
    owner: uid,
    localDate: '2026-12-08',
    program: 'Forged',
    planDay: 6,
    planWeek: 1,
    title: 'Optional: Full Body Volume: Goblet Squat',
    sessionType: 'Optional',
    minutes: 45,
    startedAtUtc: at('2026-12-08T13:10:00Z'),
    startUtcOffsetMinutes: -420,
    finishedAtUtc: at('2026-12-08T13:58:00Z'),
    finishUtcOffsetMinutes: -420,
    finishEventId: newId(),
    supersetPlaces: null,
    exerciseCount: 1,
    setCount: 1,
    schema: 1,
    receivedAt: serverTimestamp(),
    ...over,
  };
}

export function exerciseData(uid, id, sessionId, position, over = {}) {
  return {
    id,
    owner: uid,
    sessionId,
    position,
    movementId: 'Goblet Squat',
    name: 'Goblet Squat',
    prescription: '3 x 6-8 (RPE 7, rest 90 sec)',
    measure: 'reps',
    weightMode: 'required',
    restBaseSeconds: 90,
    schema: 1,
    receivedAt: serverTimestamp(),
    ...over,
  };
}

export function setData(uid, id, sessionId, exerciseId, position, over = {}) {
  return {
    id,
    owner: uid,
    sessionId,
    exerciseId,
    position,
    target: '6-8',
    reps: 8,
    weightLb: 52.5,
    ticked: false,
    schema: 1,
    receivedAt: serverTimestamp(),
    ...over,
  };
}

export function planData(uid, changeId, over = {}) {
  return {
    owner: uid,
    program: 'Forged',
    equipment: 'Full Gym',
    restWeekday: 7,
    liftWeekdays: '1,3,5',
    fourthDay: false,
    startDay: '2026-12-07',
    changeId,
    schema: 1,
    receivedAt: serverTimestamp(),
    ...over,
  };
}

export function changeData(uid, changeId, over = {}) {
  return { changeId, owner: uid, receivedAt: serverTimestamp(), ...over };
}

export function agreementData(uid, version, over = {}) {
  return { version, owner: uid, receivedAt: serverTimestamp(), ...over };
}

// A copy of a document without one of its fields.
export function without(data, field) {
  const { [field]: _dropped, ...rest } = data;
  return rest;
}

// ---- a whole workout -------------------------------------------------------

// The ids of a workout, made once so that a broken workout and the sound one
// can be sent under the same ids.
export function workoutIds(exercises = 2, setsEach = 3) {
  return {
    session: newId(),
    finishEvent: newId(),
    exercises: Array.from({ length: exercises }, () => ({
      id: newId(),
      sets: Array.from({ length: setsEach }, () => newId()),
    })),
  };
}

// A workout shaped as the largest one the contract allows: `exercises`
// exercises and `sets` sets shared out among them, at most twelve each.
export function workoutIdsWithSets(exercises, sets) {
  const ids = workoutIds(exercises, 0);
  let left = sets;
  for (const exercise of ids.exercises) {
    const here = Math.min(12, left);
    exercise.sets = Array.from({ length: here }, () => newId());
    left -= here;
  }
  if (left !== 0) throw new Error(`${sets} sets do not fit in ${exercises} exercises of twelve`);
  return ids;
}

// A finished workout as the phone sends it: `{ id, data }` for the session and
// for every exercise and set. The path id is kept apart from the data so that
// a test can make them differ.
export function workoutOf(uid, ids) {
  const setCount = ids.exercises.reduce((sum, exercise) => sum + exercise.sets.length, 0);
  return {
    session: {
      id: ids.session,
      data: sessionData(uid, ids.session, {
        finishEventId: ids.finishEvent,
        exerciseCount: ids.exercises.length,
        setCount,
      }),
    },
    exercises: ids.exercises.map((exercise, place) => ({
      id: exercise.id,
      data: exerciseData(uid, exercise.id, ids.session, place),
    })),
    sets: ids.exercises.flatMap((exercise) =>
      exercise.sets.map((setId, place) => ({
        id: setId,
        data: setData(uid, setId, ids.session, exercise.id, place),
      }))),
  };
}

// One batched write holding whatever of the workout is given. `uid` is the
// path it is written under.
export function commitWorkout(db, uid, workout) {
  const batch = writeBatch(db);
  if (workout.session) {
    batch.set(doc(db, 'users', uid, 'workoutSessions', workout.session.id), workout.session.data);
  }
  for (const exercise of workout.exercises ?? []) {
    batch.set(doc(db, 'users', uid, 'workoutExercises', exercise.id), exercise.data);
  }
  for (const set of workout.sets ?? []) {
    batch.set(doc(db, 'users', uid, 'workoutSets', set.id), set.data);
  }
  return batch.commit();
}

// ---- the plan --------------------------------------------------------------

export function planOf(uid, changeId = newId()) {
  return {
    plan: planData(uid, changeId),
    change: { id: changeId, data: changeData(uid, changeId) },
  };
}

// One batched write: the plan and, when given, the record of its change.
export function commitPlan(db, uid, { plan, change }) {
  const batch = writeBatch(db);
  if (plan) batch.set(doc(db, 'users', uid, 'workoutPlan', 'current'), plan);
  if (change) batch.set(doc(db, 'users', uid, 'workoutPlanChanges', change.id), change.data);
  return batch.commit();
}
