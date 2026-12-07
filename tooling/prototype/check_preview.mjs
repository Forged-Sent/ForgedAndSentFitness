#!/usr/bin/env node
/* Follow every "Open in prototype" link of a built docs site in headless
   Chrome, and say what the prototype's page did while it was open.

       node tooling/prototype/check_preview.mjs --site http://127.0.0.1:43118/ForgedAndSentFitness/ --out <folder>

   Build and serve the site first (docs/development/DOCS-SITE.md). This opens
   every screen's panel in the built Atlas and takes every "Open in prototype"
   link as the page wrote it. It opens each one, waits for the driver to say
   where it ended, checks the theme the link asks for, and takes a picture. It also opens the prototype's own five
   addresses, an address that names no screen, and app.html by itself.

   It writes <folder>/report.md and report.json, and one picture per link:
     - the table: screen, state or view, recipe, landed where it should;
     - every network request any of those pages made;
     - what the browser's own storage held for the site in each tab, read from
       the browser just before the tab was closed (session storage belongs to
       its tab), and what was left when every tab was closed;
     - whether any text a recipe typed was in any request;
     - whether the prototype's frame may open the device's share sheet.
   It exits 1 if a link did not land, if a request went anywhere but this
   site and Google Fonts, if anything was left in storage or in a cookie, if
   the content policy stopped something, if a page threw an error while a
   recipe ran, or if the prototype started in a browser made to refuse to
   have its storage replaced.
   An error the prototype throws at one of its own addresses, where no recipe
   runs, is listed and fails nothing: that is the prototype, as it is.

   `--only id,id` follows those recipes' links and nothing else; add `--others`
   to open the other addresses too (`--only none --others` opens only those).

   `--raw <url of a folder>` checks a preview with no strip and no storage
   guard (python3 tooling/prototype/preview.py --out <folder>, served): it
   lists what the prototype writes when nothing holds it back, and fails
   nothing for that.

   How it judges what it saw is in preview_report.mjs, which has a test of
   its own. Node 22+ (its own WebSocket) and Chrome or Edge. No packages. */
import { spawn } from 'node:child_process';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { cookiesFor, judgeRequests, leftBehind, openedTabs, pictureName, requestLog, typedIn, unknownOnly } from './preview_report.mjs';

const args = Object.fromEntries(process.argv.slice(2).reduce((pairs, word, i, all) => {
  if (word.startsWith('--')) pairs.push([word.slice(2), all[i + 1] && !all[i + 1].startsWith('--') ? all[i + 1] : true]);
  return pairs;
}, []));
if ((!args.site && !args.raw) || !args.out) {
  console.error('usage: node tooling/prototype/check_preview.mjs --site <url ending in /> --out <folder> [--raw <url>] [--only id,id] [--others] [--browser <path>]');
  process.exit(2);
}
const raw = typeof args.raw === 'string';
const site = new URL(raw ? args.raw : args.site);
const out = path.resolve(args.out);
const sleep = (ms) => new Promise((done) => setTimeout(done, ms));
const ALLOWED = [site.origin, 'https://fonts.googleapis.com', 'https://fonts.gstatic.com'];

function browser() {
  const places = [args.browser, process.env.CHROME,
    'C:/Program Files/Google/Chrome/Application/chrome.exe', 'C:/Program Files (x86)/Google/Chrome/Application/chrome.exe',
    '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', '/usr/bin/google-chrome', '/usr/bin/chromium', '/usr/bin/chromium-browser',
    'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe', 'C:/Program Files/Microsoft/Edge/Application/msedge.exe'];
  const found = places.find((place) => typeof place === 'string' && existsSync(place));
  if (!found) throw new Error('Chrome or Edge was not found. Pass --browser <path>.');
  return found;
}

// One connection to the browser. Each page is a session on it.
class Chrome {
  constructor(socket) {
    this.socket = socket; this.next = 0; this.waiting = new Map(); this.listeners = [];
    socket.addEventListener('message', (event) => {
      const message = JSON.parse(event.data);
      if (message.id && this.waiting.has(message.id)) {
        const { done, fail } = this.waiting.get(message.id); this.waiting.delete(message.id);
        if (message.error) fail(new Error(message.error.message)); else done(message.result);
      } else if (message.method) this.listeners.forEach((listen) => listen(message));
    });
  }
  send(method, params = {}, sessionId) {
    const id = ++this.next;
    return new Promise((done, fail) => {
      this.waiting.set(id, { done, fail });
      this.socket.send(JSON.stringify({ id, method, params, ...(sessionId ? { sessionId } : {}) }));
    });
  }
}

async function start() {
  const profile = mkdtempSync(path.join(tmpdir(), 'fs-prototype-check-'));
  // The prototype's frame is sandboxed. Chrome may put such a frame in a process of its own, where its
  // requests and its scripts would be reported to another session than the page's. This keeps it in the
  // page's process, so every request it makes is judged here and it can be read in its own context. What
  // the frame may reach is the same either way: that is its origin, not its process.
  const child = spawn(browser(), ['--headless=new', '--disable-gpu', '--hide-scrollbars', '--no-first-run', '--no-default-browser-check',
    '--disable-features=IsolateSandboxedIframes',
    `--user-data-dir=${profile}`, '--remote-debugging-port=0', '--window-size=390,960', 'about:blank'], { stdio: 'ignore' });
  const portFile = path.join(profile, 'DevToolsActivePort');
  for (let i = 0; i < 100 && !existsSync(portFile); i++) await sleep(100);
  const [port, where] = readFileSync(portFile, 'utf8').trim().split('\n');
  const socket = new WebSocket(`ws://127.0.0.1:${port}${where}`);
  await new Promise((done, fail) => { socket.addEventListener('open', done); socket.addEventListener('error', fail); });
  const chrome = new Chrome(socket);
  const close = async () => {
    try { await chrome.send('Browser.close'); } catch (e) { child.kill(); }
    await sleep(500);
    try { rmSync(profile, { recursive: true, force: true }); } catch (e) { /* the browser may still hold it */ }
  };
  return { chrome, close };
}

const log = requestLog(); // every request of every page, with the headers reported apart (requestLog)
const requests = log.records;   // {page, url, method, type, sent, hasBody, headers}
const targets = [];       // every page or frame the browser reported, to find a tab a page opened
const stopped = [];        // what the content policy stopped, and page errors
const own = new Set();     // pages opened at one of the prototype's own addresses: no recipe ran
const shares = [];         // per page: may the prototype's frame open the device's share sheet
const tabs = [];           // per preview tab, just before it is closed: what the browser's own storage holds
const probes = [];        // every framed page's isolation, read from both sides: see isolation()
const unwatched = [];     // a frame or worker of a page that could not be attached and watched

async function open(chrome, address, name, before) {
  const { targetId } = await chrome.send('Target.createTarget', { url: 'about:blank' });
  const { sessionId } = await chrome.send('Target.attachToTarget', { targetId, flatten: true });
  const call = (method, params) => chrome.send(method, params, sessionId);
  const contexts = new Map();   // the page's JavaScript contexts, one per frame, by id
  // Frames or workers the browser runs as targets of their own are attached, before they run, and
  // watched as the page is. One that cannot be watched fails the check (`unwatched`).
  const children = new Set();
  const mine = (id) => id === sessionId || children.has(id);
  chrome.listeners.push((message) => {
    if (!mine(message.sessionId)) return;
    const p = message.params;
    if (message.method === 'Target.attachedToTarget') {
      const child = p.sessionId;
      children.add(child);
      (async () => {
        for (const domain of ['Network', 'Runtime']) await chrome.send(domain + '.enable', {}, child);
        await chrome.send('Target.setAutoAttach', { autoAttach: true, waitForDebuggerOnStart: true, flatten: true }, child);
        await chrome.send('Runtime.runIfWaitingForDebugger', {}, child);
      })().catch((e) => unwatched.push(`${name}: ${p.targetInfo.type} ${p.targetInfo.url || ''} could not be watched (${e.message || e})`));
      return;
    }
    if (message.sessionId !== sessionId && message.method.startsWith('Runtime.executionContext')) return;
    if (message.method === 'Runtime.executionContextCreated') contexts.set(p.context.id, p.context);
    else if (message.method === 'Runtime.executionContextDestroyed') contexts.delete(p.executionContextId);
    else if (message.method === 'Runtime.executionContextsCleared') contexts.clear();
    if (message.method === 'Network.requestWillBeSent') {
      log.sent(sessionId + ' ' + p.requestId, { page: name, url: p.request.url, method: p.request.method, type: p.type || '',
        sent: p.request.postData || '', hasBody: Boolean(p.request.hasPostData), headers: { ...(p.request.headers || {}) } });
    } else if (message.method === 'Network.requestWillBeSentExtraInfo') {
      // The headers the network stack adds are reported apart, sometimes first: they are looked at too.
      log.extra(sessionId + ' ' + p.requestId, p.headers);
    } else if (message.method === 'Audits.issueAdded' && p.issue.code === 'ContentSecurityPolicyIssue') {
      const d = p.issue.details.contentSecurityPolicyIssueDetails;
      stopped.push({ page: name, what: `content policy: ${d.violatedDirective} stopped ${d.blockedURL || 'something inline'}` });
    } else if (message.method === 'Runtime.exceptionThrown') {
      const d = p.exceptionDetails, at = d.stackTrace?.callFrames?.[0];
      const where = at ? ` (${at.functionName || 'top level'}, ${at.url.split('/').pop() || 'the page'} line ${at.lineNumber + 1})` : '';
      stopped.push({ page: name, what: 'page error: ' + (d.exception?.description || d.text).split('\n')[0] + where });
    }
  });
  for (const domain of ['Page', 'Network', 'Runtime', 'Audits', 'DOMStorage']) await call(domain + '.enable');
  await call('Target.setAutoAttach', { autoAttach: true, waitForDebuggerOnStart: true, flatten: true });
  await call('Emulation.setDeviceMetricsOverride', { width: 390, height: 960, deviceScaleFactor: 1, mobile: false });
  if (before) await call('Page.addScriptToEvaluateOnNewDocument', { source: before });
  await call('Page.navigate', { url: address });
  const look = async (expression) => (await call('Runtime.evaluate', { expression, returnByValue: true, awaitPromise: true })).result.value;
  // The prototype's sandboxed frame cannot be read from the page around it, by design. It is read in its
  // own context instead, as the browser keeps one for it. With --raw there is no frame: the page is the prototype.
  const inFrame = async (expression) => {
    if (raw) return look(expression);
    const { frameTree } = await call('Page.getFrameTree');
    const child = (frameTree.childFrames || []).map((c) => c.frame).find((f) => /\/app\.html/.test(f.url));
    const context = child && [...contexts.values()].find((c) => c.auxData && c.auxData.frameId === child.id && c.auxData.isDefault);
    if (!context) throw new Error('the prototype\'s frame has no page yet');
    return (await call('Runtime.evaluate', { expression, contextId: context.id, returnByValue: true, awaitPromise: true })).result.value;
  };
  const picture = async (file) => writeFileSync(file, Buffer.from((await call('Page.captureScreenshot', { format: 'png' })).data, 'base64'));
  return { look, inFrame, picture, call, close: () => chrome.send('Target.closeTarget', { targetId }) };
}

// What the browser itself holds for the site in this tab. It is asked of the browser, not of
// the page, so a store the page put in the way (memory-storage.js) is not what answers.
async function native(page) {
  const held = {};
  for (const [kind, isLocalStorage] of [['localStorage', true], ['sessionStorage', false]]) {
    const { entries } = await page.call('DOMStorage.getDOMStorageItems', { storageId: { securityOrigin: site.origin, isLocalStorage } });
    held[kind] = entries.map((entry) => entry[0]);
  }
  return held;
}

// Before anything is judged: can this check see a write at all? A key is written to both
// stores in a tab of its own, read back the way every tab is read, and removed.
async function canary(chrome, address) {
  const page = await open(chrome, address, 'canary');
  await sleep(800);
  await page.look("sessionStorage.setItem('fs-check-canary', '1'); localStorage.setItem('fs-check-canary', '1'); true");
  const seen = await native(page);
  await page.look("sessionStorage.removeItem('fs-check-canary'); localStorage.removeItem('fs-check-canary'); true");
  const gone = await native(page);
  await page.close();
  const sees = ['localStorage', 'sessionStorage'].every((kind) => seen[kind].includes('fs-check-canary') && !gone[kind].includes('fs-check-canary'));
  if (!sees) throw new Error('This check cannot see what a page writes to the browser\'s storage, so it cannot say that nothing was written: ' + JSON.stringify({ seen, gone }));
}

// What the driver said and which of the prototype's pages a person can see: read inside the frame.
const INNER = `(() => {
  let result = null, showing = [], share = '', theme = '';
  try {
    result = window.FS_PROTOTYPE_RESULT || null;
    showing = [...document.querySelectorAll('[id^="page-"]')].filter((p) => !p.hidden && p.getClientRects().length).map((p) => p.id.slice(5));
  } catch (e) {}
  try { theme = document.documentElement.getAttribute('data-theme') || ''; } catch (e) {}
  try { share = document.featurePolicy ? String(document.featurePolicy.allowsFeature('web-share')) : 'unknown'; } catch (e) {}
  return { result, showing, share, theme, storage: window.FS_PROTOTYPE_STORAGE || '' };
})()`;
// The strip's words and the address: read in the page around the frame.
const OUTER = `(() => {
  const text = (id) => (document.getElementById(id) || {}).textContent || '';
  return { saved: text('strip-saved'), where: text('strip-where'), strip: (document.querySelector('.strip') || {}).innerText || '', href: location.href };
})()`;
const STATE = { INNER, OUTER };
async function state_(page) {
  let inner = { result: null, showing: [], share: '', theme: '', storage: '' };
  try { inner = (await page.inFrame(INNER)) || inner; } catch (e) { /* no frame yet, or it was taken away */ }
  return { ...inner, ...(raw ? {} : await page.look(OUTER)) };
}

// Isolation, from both sides: the page around the frame cannot read into it, and the prototype cannot
// read the page around it or the site's own storage. Nothing here depends on the prototype's file.
const SANDBOX = 'allow-downloads allow-modals allow-scripts';
const OUT_TO_IN = `(() => { const f = document.querySelector('#prototype iframe'); if (!f) return { frame: false };
  let reach = 'reachable'; try { void f.contentWindow.document.title; } catch (e) { reach = 'blocked'; }
  return { frame: true, sandbox: f.getAttribute('sandbox') || '', reach }; })()`;
const IN_TO_OUT = `(() => { const tried = (read) => { try { read(); return 'reachable'; } catch (e) { return 'blocked'; } };
  return { page: tried(() => window.parent.document.title), storage: tried(() => window.parent.localStorage.length),
           origin: self.origin }; })()`;
async function isolation(page) {
  const outside = await page.look(OUT_TO_IN);
  const inside = await page.inFrame(IN_TO_OUT);
  // The sandbox's tokens must be exactly these: no allow-same-origin, no new tab or window, nothing else.
  const tokens = (outside.sandbox || '').split(/\s+/).filter(Boolean).sort().join(' ');
  return { outside, inside, isolated: outside.frame && outside.reach === 'blocked' && tokens === SANDBOX
    && inside.page === 'blocked' && inside.storage === 'blocked' && inside.origin === 'null' };
}

async function visit(chrome, address, name, file) {
  const page = await open(chrome, address, name);
  let state = null;
  for (let i = 0; i < 360; i++) {            // up to 90 seconds
    await sleep(250);
    try { state = await state_(page); } catch (e) { continue; }
    if (state && state.result && state.result.status !== 'running') break;
  }
  await sleep(700);
  state = await state_(page);
  if (!raw) {
    // Every framed page, not only the first: each address builds its own frame.
    let probe;
    try { probe = await isolation(page); } catch (e) { probe = { isolated: false, error: String(e && e.message || e) }; }
    probes.push({ page: name, ...probe });
  }
  shares.push(state.share);
  tabs.push({ page: name, ...(await native(page)) });
  if (file) await page.picture(file);
  await page.close();
  return state;
}

const STORED = `(async () => {
  const keys = (store) => { const all = []; for (let i = 0; i < store.length; i++) all.push(store.key(i)); return all; };
  return { localStorage: keys(localStorage), sessionStorage: keys(sessionStorage),
           indexedDB: (await indexedDB.databases()).map((d) => d.name), caches: await caches.keys() };
})()`;

mkdirSync(out, { recursive: true });
const { chrome, close } = await start();
const report = { site: site.href, raw, checked: new Date().toISOString(), links: [], others: [], requests: [], storage: null, typed: [], stopped: [], failures: [] };
try {
  report.browser = (await chrome.send('Browser.getVersion')).userAgent;
  // Every page the browser makes is reported, so a tab one of the prototype's pages opened is seen.
  chrome.listeners.push((message) => { if (!message.sessionId && message.method === 'Target.targetCreated') targets.push(message.params.targetInfo); });
  await chrome.send('Target.setDiscoverTargets', { discover: true });
  await canary(chrome, new URL(raw ? 'recipes.js' : 'prototype/frame.css', site).href);
  // The links are the ones the built Atlas shows: its address for the preview, and each view's address.
  let links;
  if (raw) {
    const page = await open(chrome, new URL('app.html', site).href, 'recipes');
    await sleep(1500);
    links = (await page.look('window.FS_PROTOTYPE.recipes.map((r) => ({ recipe: r.id, screen: r.screen, state: r.state || "", view: r.view || "", label: r.label }))'))
      .map((link) => ({ ...link, href: new URL('app.html#recipe=' + link.recipe, site).href }));
    await page.close();
  } else {
    // The links are read from the page itself: every screen's panel is opened, and every
    // "Open in prototype" link in it is taken as the page wrote it.
    const atlas = new URL('atlas/', site);
    const page = await open(chrome, atlas.href + '#flow', 'atlas');
    await sleep(2500);
    const flow = await page.look(`(() => { const f = window.FS_ATLAS_DATA.pageFlow; return { base: f.prototypePreview,
      screens: f.screens.map((s) => ({ id: s.id, label: s.label })),
      views: f.screens.flatMap((s) => s.prototypeViews.map((v) => ({ recipe: v.id, screen: s.id, state: v.state || '', view: v.view || '', label: v.label, address: v.address }))) }; })()`);
    if (!flow.base) throw new Error('This build of the Atlas has no prototype preview beside it (pageFlow.prototypePreview is empty).');
    const shown = new Set();
    for (const screen of flow.screens) {
      await page.look(`location.hash = '#flow/' + ${JSON.stringify(screen.id)}`);
      for (let i = 0; i < 40; i++) {
        await sleep(100);
        if (await page.look(`(document.querySelector('.flow-selected-title') || {}).textContent === ${JSON.stringify(screen.label)}`)) break;
      }
      (await page.look(`[...document.querySelectorAll('.flow-detail a.flow-open-proto')].map((a) => a.href + ' ' + a.target)`)).forEach((a) => shown.add(a));
    }
    await page.close();
    links = [];
    for (const entry of [...shown].sort()) {
      const [href, target] = entry.split(' ');
      const hash = new URL(href).hash, asked = (hash.match(/&theme=(dark|light)$/) || [])[1] || '';
      const view = flow.views.find((v) => v.address === hash.replace(/&theme=(dark|light)$/, ''));
      if (target !== '_blank') report.failures.push('a link that does not open a new tab: ' + href);
      if (!view) { report.failures.push('a link in the Atlas that no recipe answers: ' + href); continue; }
      links.push({ ...view, href, theme: asked });
    }
    flow.views.filter((v) => !links.some((l) => l.recipe === v.recipe)).forEach((v) => report.failures.push('a recipe with no link in the Atlas: ' + v.recipe));
  }
  requests.length = 0;      // the Atlas's own requests, and the canary's, are not the prototype's
  const only = typeof args.only === 'string' ? args.only.split(',') : null;
  // A misspelled id would follow no link and pass over nothing: it fails instead.
  unknownOnly(only, links).forEach((id) => report.failures.push('--only names a recipe no link in the Atlas answers: ' + id));
  for (const link of links.filter((l) => !only || only.includes(l.recipe))) {
    link.picture = pictureName(link);
    const state = await visit(chrome, link.href, link.recipe + (link.theme ? ' (' + link.theme + ')' : ''), path.join(out, link.picture));
    const status = state.result ? state.result.status : 'silent';
    const themed = !link.theme || state.theme === link.theme;
    const landed = status === 'ok' && state.result.recipe === link.recipe && themed;
    if (status === 'ok' && !themed) state.result.message = `the link asks for the ${link.theme} theme and the page shows ${state.theme || 'its own'}`;
    report.links.push({ ...link, landed, status, message: state.result ? state.result.message : '', showing: state.showing, where: state.where, saved: state.saved });
    if (!landed) report.failures.push(`${link.recipe} did not land: ${status}: ${state.result ? state.result.message : 'the driver said nothing'}`);
    console.log(`${landed ? 'landed' : 'MISSED'}  ${link.recipe}  ${state.where || status}`);
  }
  if (!raw && (!only || args.others)) {
    // The prototype's own addresses, an address that names nothing, and its page opened by itself.
    const others = [['', 'today', 'plain'], ['#today', 'today', 'plain'], ['#fuel', 'fuel', 'plain'], ['#train', 'train', 'plain'],
      ['#board', 'board', 'plain'], ['#checkin', 'checkin', 'plain'], ['#screen=nowhere', 'today', 'unknown'], ['#screen=today&state=no-such-state', 'today', 'unknown']];
    for (const [hash, page, expected] of others) {
      const name = 'address-' + (hash.replace(/[^a-z0-9]+/gi, '-').replace(/^-|-$/g, '') || 'none');
      if (expected === 'plain') own.add(name);
      const state = await visit(chrome, new URL('prototype/' + hash, site).href, name, path.join(out, name + '.png'));
      const status = state.result ? state.result.status : 'silent';
      const good = status === expected && state.showing.includes(page);
      report.others.push({ address: '/prototype/' + hash, expected: `${expected}, showing ${page}`, status, showing: state.showing, where: state.where, saved: state.saved, good });
      if (!good) report.failures.push(`/prototype/${hash}: expected ${expected} and the ${page} page, got ${status} and ${state.showing.join(', ') || 'nothing'}`);
      console.log(`${good ? 'ok    ' : 'WRONG '}  /prototype/${hash}  ${status}  showing ${state.showing.join(', ')}  ${state.where}`);
    }
    const alone = await visit(chrome, new URL('prototype/app.html#fuel', site).href, 'app-html-alone', null);
    const sent = alone.href === new URL('prototype/#fuel', site).href && /made-up data/.test(alone.strip);
    report.others.push({ address: '/prototype/app.html#fuel', expected: 'sent to /prototype/#fuel, with the strip', status: alone.href, good: sent });
    if (!sent) report.failures.push('app.html opened by itself did not go to the page with the strip: ' + alone.href);
    // A browser that will not let a page replace its storage. Here that is forced: before any script
    // of the page runs, in every frame, localStorage is made a property that cannot be redefined.
    // In the sandboxed frame reading the real store throws, so it is fixed in place without being read first.
    const STUCK = `try { let real; try { real = window.localStorage; } catch (e) { real = undefined; } Object.defineProperty(window, 'localStorage', { configurable: false, enumerable: true, get() { return real; } }); } catch (e) {}`;
    const refused = await open(chrome, new URL('prototype/#screen=journal&state=entries', site).href, 'storage-refused', STUCK);
    await sleep(4000);
    const shown = await refused.look(`({ frames: document.querySelectorAll('#prototype iframe').length, said: (document.querySelector('#prototype .refused') || {}).textContent || '',
      saved: document.getElementById('strip-saved').textContent, strip: document.querySelector('.strip').innerText })`);
    await refused.picture(path.join(out, 'storage-refused.png'));     // as a reader sees it, before the check adds a frame of its own
    // The page around it takes the frame away. The prototype's page must also have stopped by itself:
    // the same page in a frame nothing is watching, in the same stuck browser.
    await refused.look(`(() => { const f = document.createElement('iframe'); f.id = 'unwatched'; f.src = 'app.html#screen=journal&state=entries'; document.body.appendChild(f); })()`);
    await sleep(5000);
    const inside = await refused.look(`(() => { const w = document.getElementById('unwatched').contentWindow; return { storage: w.FS_PROTOTYPE_STORAGE || '', recipes: typeof w.FS_PROTOTYPE, driver: typeof w.FS_PROTOTYPE_DRIVER,
      result: typeof w.FS_PROTOTYPE_RESULT, mock: typeof w.claude, pages: w.document.querySelectorAll('[id^="page-"]').length, scripts: w.document.scripts.length }; })()`);
    const held = await native(refused);
    await refused.close();
    const stopped = shown.frames === 0 && /^The prototype is not shown in this browser\./.test(shown.said) && shown.saved === ''
      && inside.storage === 'refused' && inside.recipes === 'undefined' && inside.driver === 'undefined' && inside.result === 'undefined' && inside.mock === 'undefined' && inside.pages === 0
      && held.localStorage.length === 0 && held.sessionStorage.length === 0;
    report.refused = { shown, inside, held, stopped };
    report.others.push({ address: '/prototype/#screen=journal&state=entries, in a browser that will not let its storage be replaced', expected: 'the prototype is not started, and the page says so',
      status: stopped ? shown.said : JSON.stringify({ shown, inside, held }), good: stopped });
    if (!stopped) report.failures.push('with storage that cannot be replaced, the prototype still started or the page did not say so: ' + JSON.stringify({ shown, inside, held }));
    console.log(`${stopped ? 'ok    ' : 'WRONG '}  storage that cannot be replaced: ${stopped ? 'the prototype did not start' : 'the prototype started'}`);
    const sentence = report.links.concat(report.others).map((l) => l.saved).filter((s) => s !== undefined);
    if (sentence.some((s) => s !== 'Nothing typed here is saved or sent.')) report.failures.push('the strip did not say "Nothing typed here is saved or sent." on every page');
    report.share = [...new Set(shares)];
    report.isolation = probes;
    const open = probes.filter((p) => !p.isolated);
    if (!raw && !probes.length) report.failures.push('no framed page was probed for isolation');
    if (open.length) report.failures.push('the prototype frame is not isolated from the site on: ' + open.map((p) => p.page + ' ' + JSON.stringify(p)).join('; '));
    if (report.share.some((s) => s !== 'false')) report.failures.push('the prototype\'s frame may open the share sheet (web-share allowed: ' + report.share.join(', ') + ')');
  }
  // The text the recipes type, read from the preview itself. This is the last page opened:
  // every request judged below was made before the judging starts, this page's included.
  const page = await open(chrome, new URL(raw ? 'app.html' : 'prototype/', site).href, 'typed');
  await sleep(1500);
  let values = null;
  for (let i = 0; i < 40 && !values; i++) {
    try { values = await page.inFrame(`window.FS_PROTOTYPE.recipes.flatMap((r) => (r.steps || []).filter((s) => s.type).map((s) => String(s.value)))`); }
    catch (e) { await sleep(250); }
  }
  if (!values) throw new Error('The recipes could not be read from the prototype\'s frame.');
  tabs.push({ page: 'typed', ...(await native(page)) });
  // What is left for this site when every preview tab is closed, asked in the same tab before it
  // goes: IndexedDB, the cache store and cookies are not kept out of a page's reach by name.
  await page.call('Page.navigate', { url: new URL(raw ? 'recipes.js' : 'prototype/frame.css', site).href });
  await sleep(800);
  report.storage = await page.look(STORED);
  // Cookies are asked of the browser, all of them: a cookie for one page's path, or one a script
  // cannot read, is not in what a page says its cookies are.
  report.storage.cookies = cookiesFor((await chrome.send('Storage.getCookies')).cookies, site.hostname);
  const usage = await page.call('Storage.getUsageAndQuota', { origin: site.origin });
  report.storage.bytes = Object.fromEntries(usage.usageBreakdown.filter((u) => u.usage).map((u) => [u.storageType, u.usage]));
  await page.close();
  report.tabs = tabs;
  report.left = leftBehind(tabs, report.storage);
  if (!raw && report.left.length) report.failures.push('left in the browser: ' + report.left.join('; '));

  // Every request of every page opened since the Atlas was read, judged one by one.
  // With them, any headers the browser reported for no request it named: they are searched for typed text.
  const judged = judgeRequests(requests, ALLOWED);
  report.requests = judged.rows;
  report.failures.push(...judged.failures);
  report.typed = typedIn(requests.concat(log.rest()), values.filter((v) => v.length > 3));
  // A tab or window a page opened would be a page this check does not watch: none may open.
  report.unwatched = unwatched;
  unwatched.forEach((what) => report.failures.push(what));
  report.opened = openedTabs(targets);
  report.opened.forEach((url) => report.failures.push('a page opened a new tab or window: ' + url));
  report.typed.filter((t) => t.inRequests).forEach((t) => report.failures.push(`typed text was in a request: "${t.value}" in ${t.first}`));
  report.stopped = stopped.filter((s) => !['atlas', 'canary'].includes(s.page));
  report.stopped.forEach((s) => { s.own = own.has(s.page) && s.what.startsWith('page error'); });
  if (!raw) report.stopped.filter((s) => !s.own).forEach((s) => report.failures.push(`${s.page}: ${s.what}`));
} finally {
  await close();
}

const cell = (text) => String(text).replace(/\|/g, '\\|');
const lines = [`# Prototype preview check`, '', `- Site: ${report.site}${raw ? ' (a preview with no strip and no storage guard)' : ''}`, `- Browser: ${report.browser}`, `- When: ${report.checked}`, '',
  '## Where each link landed', '', '| Screen | State or view | Recipe | Link | Landed where it should | The strip said | Picture |', '|---|---|---|---|---|---|---|',
  ...report.links.map((l) => `| ${l.screen} | ${l.state ? 'state ' + l.state : l.view ? 'view ' + l.view : 'as it opens'} | ${l.recipe} | \`${new URL(l.href).hash}\` | ${l.landed ? 'yes' : '**NO**: ' + cell(l.message)} | ${cell(l.where)} | ${l.picture} |`), ''];
if (report.others.length) lines.push('## Other addresses', '', '| Address | Should | Did | Right |', '|---|---|---|---|',
  ...report.others.map((o) => `| \`${o.address}\` | ${o.expected} | ${cell(o.where || o.status)}${o.showing ? ' (showing ' + o.showing.join(', ') + ')' : ''} | ${o.good ? 'yes' : '**NO**'} |`), '');
lines.push('## Every network request', '', '| Method | Address | Kind | Times | Sends a body |', '|---|---|---|---|---|',
  ...report.requests.map((r) => `| ${r.method} | ${cell(r.url)} | ${r.type} | ${r.times} | ${r.body ? '**yes**' : 'no'} |`), '',
  '## Left in the browser\'s storage for this site', '',
  `Read from the browser, not from the page, in each of the ${report.tabs.length} preview tabs just before it was closed, and once more at the end.`, '',
  `- localStorage: ${[...new Set(report.tabs.flatMap((t) => t.localStorage))].join(', ') || 'nothing, in any tab'}`,
  `- sessionStorage: ${[...new Set(report.tabs.flatMap((t) => t.sessionStorage))].join(', ') || 'nothing, in any tab'}`,
  `- IndexedDB: ${report.storage.indexedDB.join(', ') || 'nothing'}`, `- Cache storage: ${report.storage.caches.join(', ') || 'nothing'}`,
  `- Cookies the browser holds for the site, any path, readable by scripts or not: ${report.storage.cookies.map((c) => c.name + ' (path ' + c.path + ')').join(', ') || 'none'}`,
  `- Bytes, as Chrome counts them: ${JSON.stringify(report.storage.bytes)}`,
  '- The check wrote a key of its own to both stores first, saw it, and removed it: it can see a write.', '',
  '## Text the recipes typed', '', ...report.typed.map((t) => `- "${t.value}": in ${t.inRequests} requests`), '',
  ...(report.share ? ['## The device\'s share sheet', '', `- May the prototype's frame open it (web-share): ${report.share.join(', ')}`, ''] : []),
  '## Stopped by the content policy, and page errors', '', ...(report.stopped.length ? report.stopped.map((s) => `- ${s.page}: ${s.what}${s.own ? ' (the prototype\'s own address; no recipe ran; listed, not failed)' : ''}`) : ['- nothing']), '',
  '## Result', '', ...(report.failures.length ? report.failures.map((f) => `- FAILED: ${f}`) : ['- Every check passed.']), '');
writeFileSync(path.join(out, 'report.md'), lines.join('\n'));
writeFileSync(path.join(out, 'report.json'), JSON.stringify(report, null, 2) + '\n');
console.log(`${report.links.filter((l) => l.landed).length} of ${report.links.length} links landed; ${report.requests.length} different requests; report: ${path.join(out, 'report.md')}`);
if (report.failures.length) { report.failures.forEach((f) => console.error('FAILED: ' + f)); process.exit(1); }
