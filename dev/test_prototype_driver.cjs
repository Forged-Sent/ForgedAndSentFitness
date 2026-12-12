// The driver that opens the prototype at one screen (tooling/prototype/driver.js).
// Run with: node dev/test_prototype_driver.cjs
//
// It is loaded here into a page that has nothing on it, so what is tested is
// what the driver decides and what it leaves behind, not the prototype.
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const vm = require('vm');

const source = fs.readFileSync(path.join(__dirname, '..', 'tooling', 'prototype', 'driver.js'), 'utf8');
const RECIPES = [
  {id: 'today', screen: 'today', label: 'Today as it opens', tab: 'today', expect: {page: 'today'}},
  {id: 'today-boxes', screen: 'today', state: 'the-day', label: 'The boxes', tab: 'today', expect: {page: 'today'}},
  {id: 'train', screen: 'train', label: 'Train', tab: 'train', date: '2026-11-09', expect: {page: 'train'}},
  {id: 'fuel-ideas', screen: 'fuel', view: 'meal-ideas', label: 'Meal ideas', tab: 'fuel', expect: {page: 'ideas'}},
  // Nothing to press: it lands or not by what is showing.
  {id: 'help', screen: 'help', label: 'Help', expect: {page: 'help'}},
  // A pattern Python reads and a browser does not.
  {id: 'bad-pattern', screen: 'rally', label: 'Rally', steps: [{click: 'button', text: '(?P<name>Today)'}], expect: {page: 'rally'}},
];

// Something on the page a person can see, or cannot.
const SEEN = {hidden: false, getClientRects: () => [{}]};
const HIDDEN_BY_WHAT_IT_SITS_IN = {hidden: false, getClientRects: () => []};

// A page: an address, a store, and a document with nothing to press.
// `pages` gives it elements by id, for the driver to look at.
function page(hash, stored, pages, recipes) {
  const store = new Map(Object.entries(stored || {}));
  const writes = [], attributes = {}, posted = [];
  const window = {
    FS_PROTOTYPE: {recipes: recipes || RECIPES},
    parent: {postMessage: (message) => posted.push(message)},
  };
  const sandbox = {
    window,
    location: {hash},
    localStorage: {
      getItem: (key) => (store.has(key) ? store.get(key) : null),
      setItem: (key, value) => { writes.push(['set', key, value]); store.set(key, String(value)); },
      removeItem: (key) => { writes.push(['remove', key]); store.delete(key); },
    },
    document: {
      documentElement: {setAttribute: (name, value) => { attributes[name] = value; }, classList: {contains: () => false}},
      querySelectorAll: () => [], querySelector: () => null, getElementById: (id) => (pages || {})[id] || null,
    },
    getComputedStyle: () => ({}),
    // Timers run at once: the test waits for nothing.
    setTimeout: (run) => setImmediate(run),
    Promise, RegExp, Event: function Event() {}, decodeURIComponent, String,
  };
  vm.runInNewContext(source, sandbox);
  return {driver: window.FS_PROTOTYPE_DRIVER, window, store, writes, attributes, posted};
}
function finished(p) {
  return new Promise((done, fail) => {
    const started = Date.now();
    (function look() {
      const status = p.attributes['data-fs-recipe'];
      if (status && status !== 'running') return done(p.window.FS_PROTOTYPE_RESULT);
      if (Date.now() - started > 20000) return fail(new Error('the driver did not finish'));
      setImmediate(look);
    })();
  });
}

(async () => {
  // No address of its own, or one of the prototype's: the driver does nothing at all.
  for (const hash of ['', '#today', '#fuel', '#train', '#board', '#checkin', '#screen', '#theme=light']) {
    const p = page(hash, {'fs-test-date': '2026-01-03'});
    p.driver.before(); p.driver.after();
    assert.deepStrictEqual(p.writes, [], hash + ': nothing is written to storage');
    assert.strictEqual(p.attributes['data-fs-recipe'], 'plain', hash);
    assert.strictEqual(p.window.FS_PROTOTYPE_RESULT.asked, false, hash);
    assert.strictEqual(p.store.get('fs-test-date'), '2026-01-03', hash + ': a date the reader set is left alone');
  }

  // A screen's first recipe is the screen as it opens. A state or a view is asked for by name.
  const chosen = async (hash) => { const p = page(hash); p.driver.before(); p.driver.after(); return (await finished(p)).recipe; };
  assert.strictEqual(await chosen('#screen=today'), 'today');
  assert.strictEqual(await chosen('#screen=today&state=the-day'), 'today-boxes');
  assert.strictEqual(await chosen('#screen=fuel&view=meal-ideas'), 'fuel-ideas');
  assert.strictEqual(await chosen('#screen=fuel'), 'fuel-ideas');
  assert.strictEqual(await chosen('#recipe=train&theme=dark'), 'train');
  assert.strictEqual(await chosen('#screen=today&state=the-day&theme=light'), 'today-boxes');
  // A bare screen address is the screen as it opens, wherever its recipe is listed.
  {
    const stateFirst = [RECIPES[1], RECIPES[0], ...RECIPES.slice(2)];
    const p = page('#screen=today', {}, {}, stateFirst);
    p.driver.before(); p.driver.after();
    assert.strictEqual((await finished(p)).recipe, 'today');
  }

  // A wait that throws on a later look, not the first, still ends the recipe: it is reported, never left running.
  {
    let looks = 0;
    const flaky = {get scroll() { looks += 1; if (looks > 1) throw new Error('the page went away'); return null; }};
    const recipes = [...RECIPES, {id: 'journal-top', screen: 'journal', label: 'Journal', scroll: 'top', expect: {page: 'journal'}}];
    const p = page('#screen=journal', {}, flaky, recipes);
    p.driver.before(); p.driver.after();
    const result = await finished(p);
    assert.strictEqual(result.status, 'missed');
    assert.strictEqual(result.message, 'the recipe could not be run: the page went away');
    assert.ok(looks >= 2, 'it threw on a later look');
  }

  // An unknown id opens Today and says so. It never runs another screen's steps.
  for (const hash of ['#screen=nowhere', '#screen=today&state=no-such-state', '#recipe=nothing', '#screen=today&view=the-day']) {
    const p = page(hash);
    p.driver.before(); p.driver.after();
    const result = await finished(p);
    assert.strictEqual(result.status, 'unknown', hash);
    assert.strictEqual(result.recipe, '', hash);
    // Nothing is showing on this empty page, so it does not say where the reader is.
    assert.match(result.message, /^No screen is called ".+"\.$/, hash);
    assert.deepStrictEqual(p.writes, [], hash + ': nothing is written to storage');
  }
  // It says "This is Today" only when Today is what a person sees.
  for (const [today, says] of [[SEEN, true], [HIDDEN_BY_WHAT_IT_SITS_IN, false], [{hidden: true, getClientRects: () => [{}]}, false]]) {
    const p = page('#screen=nowhere', {}, {'page-today': today});
    p.driver.before(); p.driver.after();
    const result = await finished(p);
    assert.strictEqual(result.status, 'unknown');
    assert.strictEqual(result.message, 'No screen is called "nowhere".' + (says ? ' This is Today.' : ''));
  }

  // Landing means the page can be seen. Its own "hidden" being off is not enough.
  {
    const landing = async (element) => { const p = page('#screen=help', {}, {'page-help': element}); p.driver.before(); p.driver.after(); return finished(p); };
    assert.strictEqual((await landing(SEEN)).status, 'ok');
    for (const element of [HIDDEN_BY_WHAT_IT_SITS_IN, {hidden: true, getClientRects: () => [{}]}, null]) {
      const result = await landing(element);
      assert.strictEqual(result.status, 'missed');
      assert.strictEqual(result.message, 'the help page is not showing');
    }
  }

  // Text in the address is data. It is reported back as text and never becomes a selector or a step.
  {
    const p = page('#screen=' + encodeURIComponent('"><img src=x onerror=alert(1)>'));
    p.driver.before(); p.driver.after();
    const result = await finished(p);
    assert.strictEqual(result.status, 'unknown');
    assert.ok(result.message.includes('"><img src=x onerror=alert(1)>'));
  }

  // A dated recipe sets the prototype's test date only while the prototype starts, then puts back what was there.
  {
    const p = page('#screen=train');
    p.driver.before();
    assert.strictEqual(p.store.get('fs-test-date'), '2026-11-09', 'the date is there for the prototype to read');
    p.driver.after();
    assert.strictEqual(p.store.has('fs-test-date'), false, 'and gone again once it has started');
    assert.deepStrictEqual(p.writes, [['set', 'fs-test-date', '2026-11-09'], ['remove', 'fs-test-date']]);
    await finished(p);
  }
  {
    const p = page('#screen=train', {'fs-test-date': '2026-01-03'});
    p.driver.before(); p.driver.after();
    assert.strictEqual(p.store.get('fs-test-date'), '2026-01-03', 'a date the reader set comes back');
    await finished(p);
  }
  {
    const p = page('#screen=today');
    p.driver.before(); p.driver.after();
    assert.deepStrictEqual(p.writes, [], 'a recipe with no date writes nothing');
    await finished(p);
  }

  // With nothing on the page to press, a recipe misses, says which step, and is not reported as landed.
  {
    const p = page('#screen=today');
    p.driver.before(); p.driver.after();
    const result = await finished(p);
    assert.strictEqual(result.status, 'missed');
    assert.match(result.message, /nothing to press/);
    assert.deepStrictEqual(p.posted.map((m) => m.fsPrototype.status), ['running', 'missed'], 'a frame around it hears the same');
  }

  // A step the browser cannot run ends the recipe as missed. It is never left running.
  {
    const p = page('#screen=rally');
    p.driver.before(); p.driver.after();
    const result = await finished(p);
    assert.strictEqual(result.status, 'missed');
    assert.match(result.message, /^the recipe could not be run: /);
    assert.deepStrictEqual(p.posted.map((m) => m.fsPrototype.status), ['running', 'missed']);
  }

  // Every "text" in the repository's recipes is a pattern this JavaScript can compile.
  {
    const file = path.join(__dirname, '..', 'docs', 'architecture', 'explorer', 'prototype-recipes.json');
    const recipes = JSON.parse(fs.readFileSync(file, 'utf8')).recipes;
    let patterns = 0;
    for (const recipe of recipes) {
      for (const text of (recipe.steps || []).map((s) => s.text).concat((recipe.expect || {}).text)) {
        if (text === undefined) continue;
        assert.doesNotThrow(() => new RegExp(text, 'i'), recipe.id + ': ' + text);
        patterns += 1;
      }
    }
    assert.ok(recipes.length > 0 && patterns > 0, 'the recipe file was read');
  }

  console.log('prototype driver: ok');
})().catch((error) => { console.error(error); process.exit(1); });
