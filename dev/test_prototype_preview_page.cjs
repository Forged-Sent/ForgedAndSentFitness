// The two scripts of the published prototype preview that are not the driver:
// tooling/prototype/memory-storage.js (nothing is saved in the browser) and
// tooling/prototype/frame.js (the strip around the prototype).
// Run with: node dev/test_prototype_preview_page.cjs
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const vm = require('vm');

// What a script made inside its own page, as plain values of this one.
const plain = (value) => JSON.parse(JSON.stringify(value));
const read = (name) => fs.readFileSync(path.join(__dirname, '..', 'tooling', 'prototype', name), 'utf8');

// ---- memory-storage.js ------------------------------------------------------
// A window whose own storage counts what is written to it.
function browserWindow(configurable) {
  const writes = [], posted = [];
  const real = () => ({
    getItem: () => null, setItem: (key, value) => writes.push(['set', key, value]), removeItem: (key) => writes.push(['remove', key]),
    clear: () => writes.push(['clear']), key: () => null, length: 0,
  });
  const win = { parent: { postMessage: (message) => posted.push(message) } };
  win.window = win;
  for (const name of ['localStorage', 'sessionStorage']) Object.defineProperty(win, name, { configurable, enumerable: true, value: real() });
  Object.defineProperty(win, 'indexedDB', { configurable, enumerable: true, value: { open: () => writes.push(['indexedDB.open']) } });
  const context = vm.createContext(win);
  vm.runInContext(read('memory-storage.js'), context);
  return { win, context, writes, posted, run: (code) => vm.runInContext(code, context) };
}

{
  const page = browserWindow(true);
  assert.strictEqual(page.win.FS_PROTOTYPE_STORAGE, 'memory');
  assert.deepStrictEqual(plain(page.posted), [{ fsPrototypeStorage: 'memory' }], 'the page around it is told');
  // The prototype's own calls, written the way it writes them: the bare name, then the window's.
  page.run('localStorage.setItem("fmh-theme", "light"); window.localStorage.setItem("fs-test-date", "2026-11-09"); sessionStorage.setItem("a", 1);');
  assert.strictEqual(page.run('localStorage.getItem("fmh-theme")'), 'light', 'what it kept is there for the rest of the visit');
  assert.strictEqual(page.run('localStorage.getItem("fs-test-date")'), '2026-11-09');
  assert.strictEqual(page.run('sessionStorage.getItem("a")'), '1', 'values are text, as in a browser');
  assert.strictEqual(page.run('localStorage.getItem("never set")'), null);
  assert.strictEqual(page.run('localStorage.length'), 2);
  assert.deepStrictEqual(plain(page.run('[localStorage.key(0), localStorage.key(1), localStorage.key(2)]')), ['fmh-theme', 'fs-test-date', null]);
  page.run('localStorage.removeItem("fs-test-date")');
  assert.strictEqual(page.run('localStorage.getItem("fs-test-date")'), null);
  page.run('localStorage.clear()');
  assert.strictEqual(page.run('localStorage.length'), 0);
  // A key that is also the name of something every object has is still only a key.
  page.run('localStorage.setItem("toString", "x"); localStorage.setItem("__proto__", "y")');
  assert.deepStrictEqual(plain(page.run('[localStorage.getItem("toString"), localStorage.getItem("__proto__"), localStorage.getItem("hasOwnProperty")]')), ['x', 'y', null]);
  // The prototype's proof copy: IndexedDB is not there, and its own try/catch carries on.
  assert.strictEqual(page.run('typeof indexedDB'), 'undefined');
  assert.strictEqual(page.run('(function () { try { indexedDB.open("fs-proof", 1); return "opened"; } catch (e) { return "carried on"; } })()'), 'carried on');
  assert.deepStrictEqual(page.writes, [], 'nothing reached the browser\'s own storage');
}
{
  // Two pages do not share what they kept: a new visit starts with nothing.
  const first = browserWindow(true), second = browserWindow(true);
  first.run('localStorage.setItem("fmh-theme", "light")');
  assert.strictEqual(second.run('localStorage.getItem("fmh-theme")'), null);
}
{
  // A browser that will not let its storage be replaced: the page says so, and claims nothing.
  const page = browserWindow(false);
  assert.strictEqual(page.win.FS_PROTOTYPE_STORAGE, 'browser');
  assert.deepStrictEqual(plain(page.posted), [{ fsPrototypeStorage: 'browser' }]);
}

// ---- frame.js ---------------------------------------------------------------
function outerPage(hash) {
  const handlers = {}, made = [];
  const part = (attributes) => ({ textContent: 'not yet set', className: '', children: [], getAttribute: (name) => attributes[name],
    appendChild(child) { this.children.push(child); }, replaceChild(next, old) { this.children[this.children.indexOf(old)] = next; } });
  const parts = { prototype: part({ 'data-title': 'Forged & Sent prototype v254' }), 'strip-saved': part({}), 'strip-where': part({}) };
  const location = { hash, origin: 'https://site.example', protocol: 'https:' };
  const sandbox = {
    document: { getElementById: (id) => parts[id], createElement: (tag) => { const el = { tag, contentWindow: {} }; made.push(el); return el; } },
    window: { addEventListener: (name, run) => { handlers[name] = run; } },
    location, String,
  };
  vm.runInNewContext(read('frame.js'), sandbox);
  const frame = () => parts.prototype.children[0];
  const say = (data, from, origin) => handlers.message({ data, source: from === undefined ? frame().contentWindow : from, origin: origin || location.origin });
  return { parts, handlers, made, location, frame, say };
}

{
  const page = outerPage('#screen=fuel&view=meal-ideas');
  // The address is passed on as it is, and nothing is claimed before the prototype's page has spoken.
  assert.strictEqual(page.frame().src, 'app.html#screen=fuel&view=meal-ideas');
  assert.strictEqual(page.frame().title, 'Forged & Sent prototype v254');
  // The frame may not open the device's share sheet, and is told so before it loads anything.
  assert.strictEqual(page.frame().allow, "web-share 'none'");
  assert.deepStrictEqual(Object.keys(page.frame()).filter((key) => key === 'allow' || key === 'src'), ['allow', 'src']);
  assert.strictEqual(page.parts['strip-saved'].textContent, '');
  assert.strictEqual(page.parts['strip-where'].textContent, '');

  // Only the prototype's own frame is listened to, and only from this site.
  page.say({ fsPrototypeStorage: 'memory' }, { some: 'other window' });
  page.say({ fsPrototypeStorage: 'memory' }, undefined, 'https://elsewhere.example');
  page.say({ fsPrototype: { status: 'ok', label: 'Someone else' } }, { some: 'other window' });
  assert.strictEqual(page.parts['strip-saved'].textContent, '');
  assert.strictEqual(page.parts['strip-where'].textContent, '');

  page.say({ fsPrototypeStorage: 'memory' });
  assert.strictEqual(page.parts['strip-saved'].textContent, 'Nothing typed here is saved or sent.');
  page.say({ fsPrototypeStorage: 'browser' });
  assert.match(page.parts['strip-saved'].textContent, /^Nothing typed here is sent\. This browser may keep what you do here/);
  assert.doesNotMatch(page.parts['strip-saved'].textContent, /saved or sent/);

  page.say({ fsPrototype: { status: 'running', label: 'Meal ideas' } });
  assert.strictEqual(page.parts['strip-where'].textContent, 'Opening: Meal ideas…');
  page.say({ fsPrototype: { status: 'ok', label: 'Meal ideas', message: '' } });
  assert.strictEqual(page.parts['strip-where'].textContent, 'Opened at: Meal ideas.');
  assert.strictEqual(page.parts['strip-where'].className, '');
  page.say({ fsPrototype: { status: 'ok', label: "Train's day card", date: '2026-11-09' } });
  assert.strictEqual(page.parts['strip-where'].textContent, "Opened at: Train's day card. It is shown as on 2026-11-09, with the prototype’s own test date.");

  // An address that names no screen, and a recipe that did not get there, are said plainly.
  page.say({ fsPrototype: { status: 'unknown', label: '', message: 'No screen is called "nowhere". This is Today.' } });
  assert.strictEqual(page.parts['strip-where'].textContent, 'No screen is called "nowhere". This is Today.');
  assert.strictEqual(page.parts['strip-where'].className, 'warn');
  page.say({ fsPrototype: { status: 'missed', label: 'Meal ideas', message: 'step 1: nothing to press (.x)' } });
  assert.strictEqual(page.parts['strip-where'].textContent,
    'This link was for: Meal ideas. The prototype did not get there (step 1: nothing to press (.x)). What you see is where it stopped.');
  assert.strictEqual(page.parts['strip-where'].className, 'warn');
  // The prototype's own addresses: nothing to say.
  page.say({ fsPrototype: { status: 'plain', label: '', message: '' } });
  assert.strictEqual(page.parts['strip-where'].textContent, '');
  // What it is told is shown as text. Nothing it is told becomes markup or a status of its own.
  page.say({ fsPrototype: { status: 'unknown', message: '<img src=x onerror=alert(1)>' } });
  assert.strictEqual(page.parts['strip-where'].textContent, '<img src=x onerror=alert(1)>');
  page.say({ fsPrototype: { status: { not: 'text' }, message: 'x' } });
  assert.strictEqual(page.parts['strip-where'].textContent, '<img src=x onerror=alert(1)>', 'a report that is not a report changes nothing');

  // A new address starts the prototype again in a new frame, and the strip waits to be told again.
  const before = page.frame();
  page.location.hash = '#train';
  page.handlers.hashchange();
  assert.notStrictEqual(page.frame(), before);
  assert.strictEqual(page.frame().src, 'app.html#train');
  assert.strictEqual(page.frame().allow, "web-share 'none'");
  assert.strictEqual(page.parts.prototype.children.length, 1);
  assert.strictEqual(page.parts['strip-saved'].textContent, '');
  page.say({ fsPrototypeStorage: 'memory' }, before.contentWindow);
  assert.strictEqual(page.parts['strip-saved'].textContent, '', 'the frame that was replaced is no longer listened to');
}
{
  const page = outerPage('');
  assert.strictEqual(page.frame().src, 'app.html');
}

console.log('prototype preview page: ok');
