// How tooling/prototype/check_preview.mjs judges what the browser was seen to do
// (tooling/prototype/preview_report.mjs). The browser itself is not started here.
// Run with: node dev/test_prototype_preview_check.cjs
const assert = require('assert');
const path = require('path');
const { pathToFileURL } = require('url');

const SITE = 'https://site.example';
const ALLOWED = [SITE, 'https://fonts.googleapis.com', 'https://fonts.gstatic.com'];
const get = (url, more) => ({ page: 'p', url, method: 'GET', type: 'Document', sent: '', ...more });

import(pathToFileURL(path.join(__dirname, '..', 'tooling', 'prototype', 'preview_report.mjs')).href).then(({ judgeRequests, leftBehind, typedIn }) => {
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

  // ---- typed text -------------------------------------------------------------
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
    const nothing = { indexedDB: [], caches: [], cookies: '' };
    assert.deepStrictEqual(leftBehind([{ page: 'today', localStorage: [], sessionStorage: [] }, { page: 'fuel', localStorage: [], sessionStorage: [] }], nothing), []);
    // A key in one tab's session storage is found, though the tab is gone by the end and a new tab would not show it.
    assert.deepStrictEqual(leftBehind([{ page: 'today', localStorage: [], sessionStorage: [] }, { page: 'fuel', localStorage: [], sessionStorage: ['draft'] }], nothing),
      ['sessionStorage: draft (fuel)']);
    assert.deepStrictEqual(leftBehind([{ page: 'today', localStorage: ['fmh-theme'], sessionStorage: [] }], { indexedDB: ['fs-proof'], caches: ['v1'], cookies: 'a=1' }),
      ['localStorage: fmh-theme (today)', 'indexedDB: fs-proof (after every tab was closed)', 'caches: v1 (after every tab was closed)', 'cookies: a=1']);
    assert.deepStrictEqual(leftBehind([], null), []);
  }
  console.log('prototype preview check: ok');
}).catch((error) => { console.error(error); process.exit(1); });
