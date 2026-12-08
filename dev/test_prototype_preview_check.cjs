// How tooling/prototype/check_preview.mjs judges what the browser was seen to do
// (tooling/prototype/preview_report.mjs). The browser itself is not started here.
// Run with: node dev/test_prototype_preview_check.cjs
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const { pathToFileURL } = require('url');

const SITE = 'https://site.example';
const ALLOWED = [SITE, 'https://fonts.googleapis.com', 'https://fonts.gstatic.com'];
const get = (url, more) => ({ page: 'p', url, method: 'GET', type: 'Document', sent: '', ...more });

import(pathToFileURL(path.join(__dirname, '..', 'tooling', 'prototype', 'preview_report.mjs')).href).then(({ cookiesFor, exactSandbox, frameFailures, judgeRequests, leftBehind, openedTabs, pictureName, requestLog, typedIn, unknownOnly }) => {
  // ---- headers reported apart from their request ---------------------------------
  {
    // They may come first, or after: either way they are kept with the request, beside its own.
    const log = requestLog();
    log.extra('s r1', { 'X-Note': 'early words' });
    const first = log.sent('s r1', get(SITE + '/a', { headers: { Accept: '*/*', 'X-Same': 'own value' } }));
    log.extra('s r1', { 'X-Same': 'reported value' });
    assert.deepStrictEqual(first.headers, { Accept: '*/*', 'X-Same': 'own value' });       // never overwritten
    assert.deepStrictEqual(first.extraHeaders, [{ 'X-Note': 'early words' }, { 'X-Same': 'reported value' }]);
    assert.strictEqual(typedIn([first], ['own value'])[0].inRequests, 1);
    assert.strictEqual(typedIn([first], ['reported value'])[0].inRequests, 1);
    // Two hops of one redirect share an id, and a hop may have no event of its own: nothing is lost.
    const hop1 = log.sent('s r2', get(SITE + '/b')), hop2 = log.sent('s r2', get(SITE + '/c'));
    log.extra('s r2', { 'X-Hop': 'only the second hop reported' });
    assert.strictEqual(typedIn([hop1, hop2], ['only the second hop reported'])[0].inRequests, 2);
    // Headers that never meet a request are still looked at for typed text.
    log.extra('s r9', { 'X-Typed': 'Water first, then salt' });
    assert.strictEqual(log.rest().length, 1);
    assert.strictEqual(typedIn(log.records.concat(log.rest()), ['Water first, then salt'])[0].inRequests, 1);
    assert.strictEqual(log.records.length, 3);
  }
  // ---- the frame's sandbox -------------------------------------------------------
  {
    assert.ok(exactSandbox('allow-scripts allow-modals allow-downloads'));
    assert.ok(exactSandbox('  allow-downloads allow-scripts\tallow-modals '));               // order and spacing do not matter
    // A popup permission fails the frame even when nothing opens a popup.
    assert.ok(!exactSandbox('allow-scripts allow-modals allow-downloads allow-popups'));
    assert.ok(!exactSandbox('allow-scripts allow-modals allow-downloads allow-popups-to-escape-sandbox'));
    assert.ok(!exactSandbox('allow-scripts allow-modals allow-downloads allow-same-origin'));
    assert.ok(!exactSandbox('allow-scripts allow-scripts allow-modals'));
    assert.ok(!exactSandbox('allow-scripts allow-modals'));
    assert.ok(!exactSandbox(''));
    assert.ok(!exactSandbox(null));
    // The check requires the sandbox frame.js sets.
    const frame = fs.readFileSync(path.join(__dirname, '..', 'tooling', 'prototype', 'frame.js'), 'utf8');
    const set = /next\.sandbox = '([^']*)'/.exec(frame);
    assert.ok(set && exactSandbox(set[1]), 'frame.js sets the sandbox the check requires');
  }
  // ---- what every framed page must show, --only included ---------------------------
  {
    const SAID = 'Nothing typed here is saved or sent.';
    const good = { page: 'journal-entries', isolated: true };
    assert.deepStrictEqual(frameFailures({ raw: false, probes: [good], shares: ['false'], saved: [SAID] }), []);
    // One page whose frame is not isolated fails the run, even when it is the only one visited.
    const open = frameFailures({ raw: false, probes: [good, { page: 'today', isolated: false }], shares: ['false'], saved: [SAID, SAID] });
    assert.strictEqual(open.length, 1);
    assert.ok(open[0].startsWith('the prototype frame is not isolated from the site on: today'));
    assert.deepStrictEqual(frameFailures({ raw: false, probes: [], shares: [], saved: [] }), ['no framed page was probed for isolation']);
    assert.ok(frameFailures({ raw: false, probes: [good], shares: ['false', 'true'], saved: [SAID] })[0].includes('share sheet'));
    assert.ok(frameFailures({ raw: false, probes: [good], shares: ['false'], saved: [SAID, ''] })[0].includes('Nothing typed here is saved or sent.'));
    // The raw prototype file has no frame and no strip: none of this applies to it.
    assert.deepStrictEqual(frameFailures({ raw: true, probes: [], shares: ['true'], saved: [''] }), []);
  }
  // ---- tabs a page opened ---------------------------------------------------------
  {
    const seen = [{ type: 'page', url: 'about:blank' }, { type: 'iframe', url: SITE + '/prototype/app.html', openerId: 'X' },
      { type: 'page', url: SITE + '/prototype/app.html', openerId: 'T1' }];
    assert.deepStrictEqual(openedTabs(seen), [SITE + '/prototype/app.html']);
    assert.deepStrictEqual(openedTabs([{ type: 'page', url: 'about:blank' }]), []);
  }
  // ---- requests ---------------------------------------------------------------
  {
    const judged = judgeRequests([get(SITE + '/prototype/'), get(SITE + '/prototype/app.html'), get(SITE + '/prototype/'),
      get('https://fonts.googleapis.com/css2?family=Saira', { type: 'Stylesheet' }), get('https://fonts.gstatic.com/s/a.woff2', { type: 'Font' }),
      get('data:image/png;base64,AAAA'), get('blob:https://site.example/1'), get('about:blank')], ALLOWED);
    assert.deepStrictEqual(judged.failures, []);
    assert.deepStrictEqual(judged.rows.map((r) => [r.url, r.times, r.body]), [
      ['https://fonts.googleapis.com/css2?family=Saira', 1, false], ['https://fonts.gstatic.com/s/a.woff2', 1, false],
      [SITE + '/prototype/', 2, false], [SITE + '/prototype/app.html', 1, false]]);
  }
  {
    // The same address asked for three times, and only the first time with something sent:
    // the later ones do not wipe that out.
    const judged = judgeRequests([get(SITE + '/_blob/x', { sent: 'what he typed' }), get(SITE + '/_blob/x'), get(SITE + '/_blob/x')], ALLOWED);
    assert.deepStrictEqual(judged.rows.map((r) => [r.times, r.body]), [[3, true]]);
    assert.deepStrictEqual(judged.failures, ['a request that sends something: GET ' + SITE + '/_blob/x']);
  }
  {
    // A request to another site is a failure wherever it comes in the list: the last one too.
    const last = judgeRequests([get(SITE + '/prototype/'), get(SITE + '/prototype/app.html'), get('https://elsewhere.example/collect?x=1')], ALLOWED);
    assert.deepStrictEqual(last.failures, ['a request to another site: https://elsewhere.example/collect?x=1']);
    const post = judgeRequests([get(SITE + '/prototype/', { method: 'POST' })], ALLOWED);
    assert.deepStrictEqual(post.failures, ['a request that sends something: POST ' + SITE + '/prototype/']);
    // The same address by another method is its own row.
    assert.strictEqual(judgeRequests([get(SITE + '/a'), get(SITE + '/a', { method: 'POST' })], ALLOWED).rows.length, 2);
    // A site that only looks like this one, and something that is not an address.
    assert.strictEqual(judgeRequests([get('https://site.example.elsewhere.example/')], ALLOWED).failures.length, 1);
    assert.strictEqual(judgeRequests([get('not an address')], ALLOWED).failures.length, 1);
  }

  // A body the browser did not show inline still sends something: CDP says so with hasBody.
  {
    const judged = judgeRequests([get(SITE + '/_blob/x', { hasBody: true })], ALLOWED);
    assert.deepStrictEqual(judged.failures, ['a request that sends something: GET ' + SITE + '/_blob/x']);
  }
  // ---- typed text -------------------------------------------------------------
  // In a header of an allowed GET, typed text is found as it is in the address or the body.
  {
    const typed = 'Water first, then salt';
    const found = typedIn([get(SITE + '/prototype/app.html', { headers: { 'X-Note': encodeURIComponent(typed), Accept: '*/*' } })], [typed]);
    assert.deepStrictEqual([found[0].inRequests, found[0].first], [1, SITE + '/prototype/app.html']);
    const clean = typedIn([get(SITE + '/prototype/app.html', { headers: { Accept: '*/*' } })], [typed]);
    assert.strictEqual(clean[0].inRequests, 0);
  }
  {
    const typed = 'My truck. I think about it more than I pray.';
    const clean = typedIn([get(SITE + '/prototype/'), get(SITE + '/prototype/app.html')], [typed, typed]);
    assert.deepStrictEqual(clean, [{ value: typed, inRequests: 0, first: '' }]);
    for (const leak of [get(SITE + '/log?t=' + encodeURIComponent(typed)), get(SITE + '/log?t=' + typed.replace(/ /g, '+')),
      get(SITE + '/log', { method: 'POST', sent: JSON.stringify({ text: typed }) })]) {
      const found = typedIn([get(SITE + '/prototype/'), leak], [typed]);
      assert.deepStrictEqual([found[0].inRequests, found[0].first], [1, leak.url]);
    }
  }

  // ---- storage ----------------------------------------------------------------
  {
    const nothing = { localStorage: [], sessionStorage: [], indexedDB: [], caches: [], cookies: [] };
    assert.deepStrictEqual(leftBehind([{ page: 'today', localStorage: [], sessionStorage: [] }, { page: 'fuel', localStorage: [], sessionStorage: [] }], nothing), []);
    // A key in one tab's session storage is found, though the tab is gone by the end and a new tab would not show it.
    assert.deepStrictEqual(leftBehind([{ page: 'today', localStorage: [], sessionStorage: [] }, { page: 'fuel', localStorage: [], sessionStorage: ['draft'] }], nothing),
      ['sessionStorage: draft (fuel)']);
    assert.deepStrictEqual(leftBehind([{ page: 'today', localStorage: ['fmh-theme'], sessionStorage: [] }],
      { ...nothing, indexedDB: ['fs-proof'], caches: ['v1'], cookies: [{ name: 'a', path: '/', httpOnly: false }] }),
      ['localStorage: fmh-theme (today)', 'indexedDB: fs-proof (at the end)', 'caches: v1 (at the end)', 'cookie: a (path /)']);
    assert.deepStrictEqual(leftBehind([], null), []);
    // A key that is only in the last reading, in no tab's own, is still found.
    const clean = [{ page: 'today', localStorage: [], sessionStorage: [] }];
    assert.deepStrictEqual(leftBehind(clean, { ...nothing, localStorage: ['late'] }), ['localStorage: late (at the end)']);
    assert.deepStrictEqual(leftBehind(clean, { ...nothing, sessionStorage: ['late'] }), ['sessionStorage: late (at the end)']);
    // A cookie for the prototype page's own path, and one no script can read: a page asked for its
    // cookies from another path would show neither. The browser's list has both.
    const held = [{ name: 'seen', domain: 'site.example', path: '/ForgedAndSentFitness/prototype/app.html', httpOnly: false },
      { name: 'hidden', domain: '.site.example', path: '/', httpOnly: true },
      { name: 'theirs', domain: 'fonts.googleapis.com', path: '/', httpOnly: false },
      { name: 'lookalike', domain: 'notsite.example', path: '/', httpOnly: false }];
    const ours = cookiesFor(held, 'site.example');
    assert.deepStrictEqual(ours.map((c) => c.name), ['seen', 'hidden']);
    assert.deepStrictEqual(leftBehind(clean, { ...nothing, cookies: ours }),
      ['cookie: seen (path /ForgedAndSentFitness/prototype/app.html)', 'cookie: hidden (path /, not readable by scripts)']);
    assert.deepStrictEqual(cookiesFor(held, '127.0.0.1'), []);
  }

  // ---- pictures ---------------------------------------------------------------
  {
    // One recipe linked in both themes: two pictures, and neither is written over the other.
    const names = [{ recipe: 'devotional-done', theme: 'dark' }, { recipe: 'devotional-done', theme: 'light' }, { recipe: 'today', theme: '' }].map(pictureName);
    assert.deepStrictEqual(names, ['devotional-done-dark.png', 'devotional-done-light.png', 'today.png']);
    assert.strictEqual(new Set(names).size, names.length);
  }
  // ---- --only -----------------------------------------------------------------
  // A requested id the Atlas links nowhere is an error, never a pass over zero links. "none" asks for none.
  {
    const links = [{ recipe: 'today' }, { recipe: 'train' }];
    assert.deepStrictEqual(unknownOnly(['today', 'trian'], links), ['trian']);
    assert.deepStrictEqual(unknownOnly(['none'], links), []);
    assert.deepStrictEqual(unknownOnly(null, links), []);
    assert.deepStrictEqual(unknownOnly(['today', 'train'], links), []);
  }
  console.log('prototype preview check: ok');
}).catch((error) => { console.error(error); process.exit(1); });
