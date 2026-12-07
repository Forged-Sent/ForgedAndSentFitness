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
  const stopped = [], head = [];
  const win = { parent: { postMessage: (message) => posted.push(message) }, stop: () => stopped.push('stop'),
    document: { createElement: (tag) => ({ tag }), head: { appendChild: (child) => head.push(child) } } };
  win.window = win;
  for (const name of ['localStorage', 'sessionStorage']) Object.defineProperty(win, name, { configurable, enumerable: true, value: real() });
  Object.defineProperty(win, 'indexedDB', { configurable, enumerable: true, value: { open: () => writes.push(['indexedDB.open']) } });
  const context = vm.createContext(win);
  vm.runInContext(read('memory-storage.js'), context);
  return { win, context, writes, posted, stopped, head, run: (code) => vm.runInContext(code, context) };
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
  assert.deepStrictEqual([page.stopped, page.head], [[], []], 'and the page goes on to start the prototype');
}
{
  // Two pages do not share what they kept: a new visit starts with nothing.
  const first = browserWindow(true), second = browserWindow(true);
  first.run('localStorage.setItem("fmh-theme", "light")');
  assert.strictEqual(second.run('localStorage.getItem("fmh-theme")'), null);
}
{
  // A browser that will not let its storage be replaced: the prototype is not started.
  // No script after this one may run, the rest of the page is not read, and the page around it is told.
  const page = browserWindow(false);
  assert.strictEqual(page.win.FS_PROTOTYPE_STORAGE, 'refused');
  assert.deepStrictEqual(plain(page.posted), [{ fsPrototypeStorage: 'refused' }]);
  assert.deepStrictEqual(plain(page.head), [{ tag: 'meta', httpEquiv: 'Content-Security-Policy', content: "script-src 'none'" }]);
  assert.deepStrictEqual(page.stopped, ['stop']);
  assert.deepStrictEqual(page.writes, [], 'and it wrote nothing while finding out');
}
{
  // One store of the three that will not be replaced is enough to refuse.
  for (const stuck of ['localStorage', 'sessionStorage', 'indexedDB']) {
    const posted = [], stopped = [];
    const win = { parent: { postMessage: (message) => posted.push(message) }, stop: () => stopped.push('stop'),
      document: { createElement: (tag) => ({ tag }), head: { appendChild: () => {} } } };
    win.window = win;
    for (const name of ['localStorage', 'sessionStorage', 'indexedDB']) Object.defineProperty(win, name, { configurable: name !== stuck, enumerable: true, value: {} });
    vm.runInContext(read('memory-storage.js'), vm.createContext(win));
    assert.strictEqual(win.FS_PROTOTYPE_STORAGE, 'refused', stuck);
    assert.deepStrictEqual(stopped, ['stop'], stuck);
  }
}

// ---- frame.js ---------------------------------------------------------------
function outerPage(hash) {
  const handlers = {}, made = [];
  const part = (attributes) => ({ textContent: 'not yet set', className: '', children: [], getAttribute: (name) => attributes[name],
    appendChild(child) { this.children.push(child); }, replaceChild(next, old) { this.children[this.children.indexOf(old)] = next; },
    removeChild(child) { this.children.splice(this.children.indexOf(child), 1); } });
  const parts = { prototype: part({ 'data-title': 'Forged & Sent prototype v254' }), 'strip-saved': part({}), 'strip-where': part({}) };
  const location = { hash, origin: 'https://site.example', protocol: 'https:' };
  const sandbox = {
    document: { getElementById: (id) => parts[id], createElement: (tag) => { const el = { tag, contentWindow: {} }; made.push(el); return el; } },
    window: { addEventListener: (name, run) => { handlers[name] = run; } },
    location, String,
  };
  vm.runInNewContext(read('frame.js'), sandbox);
  const frame = () => parts.prototype.children[0];
  // The frame is sandboxed, so what it posts comes from an opaque origin, which the browser writes as 'null'.
  const say = (data, from, origin) => handlers.message({ data, source: from === undefined ? frame().contentWindow : from, origin: origin || 'null' });
  return { parts, handlers, made, location, frame, say };
}

{
  const page = outerPage('#screen=fuel&view=meal-ideas');
  // The address is passed on as it is, and nothing is claimed before the prototype's page has spoken.
  assert.strictEqual(page.frame().src, 'app.html#screen=fuel&view=meal-ideas');
  assert.strictEqual(page.frame().title, 'Forged & Sent prototype v254');
  // The frame may not open the device's share sheet, and is told so before it loads anything.
  assert.strictEqual(page.frame().allow, "web-share 'none'");
  // It is sandboxed, before it loads anything: it runs its scripts, dialogs, downloads and new tabs in an origin of its own,
  // and can reach neither this page nor the site's storage. Never allow-same-origin, which would undo that.
  assert.strictEqual(page.frame().sandbox, 'allow-scripts allow-modals allow-downloads allow-popups allow-popups-to-escape-sandbox');
  assert.deepStrictEqual(Object.keys(page.frame()).filter((key) => ['sandbox', 'allow', 'src'].includes(key)), ['sandbox', 'allow', 'src']);
  assert.strictEqual(page.parts['strip-saved'].textContent, '');
  assert.strictEqual(page.parts['strip-where'].textContent, '');

  // Only the prototype's own frame is listened to, and only from this site.
  page.say({ fsPrototypeStorage: 'memory' }, { some: 'other window' });
  page.say({ fsPrototypeStorage: 'memory' }, undefined, 'https://elsewhere.example');
  // The site's own origin is not the frame's: the sandboxed frame cannot send from it.
  page.say({ fsPrototypeStorage: 'memory' }, undefined, page.location.origin);
  page.say({ fsPrototype: { status: 'ok', label: 'Someone else' } }, { some: 'other window' });
  assert.strictEqual(page.parts['strip-saved'].textContent, '');
  assert.strictEqual(page.parts['strip-where'].textContent, '');

  page.say({ fsPrototypeStorage: 'memory' });
  assert.strictEqual(page.parts['strip-saved'].textContent, 'Nothing typed here is saved or sent.');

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
  assert.strictEqual(page.frame().sandbox, 'allow-scripts allow-modals allow-downloads allow-popups allow-popups-to-escape-sandbox');
  assert.strictEqual(page.parts.prototype.children.length, 1);
  assert.strictEqual(page.parts['strip-saved'].textContent, '');
  page.say({ fsPrototypeStorage: 'memory' }, before.contentWindow);
  assert.strictEqual(page.parts['strip-saved'].textContent, '', 'the frame that was replaced is no longer listened to');
}
{
  const page = outerPage('');
  assert.strictEqual(page.frame().src, 'app.html');
}
{
  // The prototype's page could not hold its storage in memory: the frame is taken away, the page says
  // why in the prototype's place, and the strip does not say that nothing is saved "here".
  for (const word of ['refused', 'browser', 'anything that is not memory']) {
    const page = outerPage('#screen=fuel');
    const frame = page.frame();
    page.say({ fsPrototype: { status: 'running', label: 'Fuel' } });
    page.say({ fsPrototypeStorage: word });
    assert.strictEqual(page.parts.prototype.children.length, 1, word);
    const shown = page.parts.prototype.children[0];
    assert.notStrictEqual(shown, frame, 'the frame is gone');
    assert.deepStrictEqual([shown.tag, shown.className], ['p', 'refused']);
    assert.match(shown.textContent, /^The prototype is not shown in this browser\./);
    assert.match(shown.textContent, /Nothing was saved\.$/);
    assert.strictEqual(page.parts['strip-saved'].textContent, '');
    assert.strictEqual(page.parts['strip-where'].textContent, '');
    // The frame that was taken away is not listened to any more.
    page.say({ fsPrototypeStorage: 'memory' }, frame.contentWindow);
    page.say({ fsPrototype: { status: 'ok', label: 'Fuel' } }, frame.contentWindow);
    assert.strictEqual(page.parts['strip-saved'].textContent, '');
    assert.strictEqual(page.parts['strip-where'].textContent, '');
    // Another address tries again from the beginning, in a new frame, with the note gone.
    page.location.hash = '#train';
    page.handlers.hashchange();
    assert.strictEqual(page.parts.prototype.children.length, 1);
    assert.strictEqual(page.frame().src, 'app.html#train');
  }
}

console.log('prototype preview page: ok');
