/* The parts of check_preview.mjs that judge what the browser was seen to do.
   No browser is needed here, so they have a test of their own:
   dev/test_prototype_preview_check.cjs. */

/* Every request, once, with how often, and what is wrong with any of them.

   `requests` is every request of every page, in order: {url, method, type, sent, hasBody, headers}.
   `hasBody` is the browser's own word that a body went out, also when it did not show it inline.
   A request is judged where it was made, not where it was last seen: one
   occurrence with a body marks its row, whatever the later ones carried. */
export function judgeRequests(requests, allowedOrigins) {
  const counted = new Map();
  for (const r of requests) {
    if (/^(data:|blob:|about:)/.test(r.url)) continue;      // made by the page for itself; nothing leaves
    const key = r.method + ' ' + r.url, was = counted.get(key);
    counted.set(key, { method: r.method, url: r.url, type: r.type || (was ? was.type : ''),
      times: (was ? was.times : 0) + 1, body: Boolean(was && was.body) || Boolean(r.sent) || Boolean(r.hasBody) });
  }
  const rows = [...counted.values()].sort((a, b) => a.url.localeCompare(b.url) || a.method.localeCompare(b.method));
  const failures = [];
  for (const row of rows) {
    let origin = '';
    try { origin = new URL(row.url).origin; } catch (e) { /* not an address: judged as another site */ }
    if (!allowedOrigins.includes(origin)) failures.push('a request to another site: ' + row.url);
    if (row.method !== 'GET' || row.body) failures.push('a request that sends something: ' + row.method + ' ' + row.url);
  }
  return { rows, failures };
}

/* Was any text a recipe typed in any request: in its address, in what it sent, or in a header. */
export function typedIn(requests, values) {
  return [...new Set(values)].map((value) => {
    const forms = [value, encodeURIComponent(value), value.replace(/ /g, '+')];
    const headers = (r) => [r.headers || {}, ...(r.extraHeaders || [])]
      .flatMap((set) => Object.entries(set).map(([name, said]) => name + ': ' + said)).join('\n');
    const hits = requests.filter((r) => forms.some((form) => r.url.includes(form) || (r.sent || '').includes(form) || headers(r).includes(form)));
    return { value, inRequests: hits.length, first: hits.length ? hits[0].url : '' };
  });
}

/* What the pages left in the browser's own storage.

   `tabs` is what each preview tab held just before it was closed, read from
   the browser and not from the page: {page, localStorage: [keys], sessionStorage: [keys]}.
   Session storage belongs to its tab and is gone with it, so it is read there.
   `after` is everything the site's storage held when the last preview page
   was left: both stores again, IndexedDB, the cache store, and the cookies
   the browser holds for the site, as the browser lists them: {name, path,
   httpOnly}. A cookie for one page's path, or one a script cannot read, is
   in that list all the same. */
export function leftBehind(tabs, after) {
  const left = [];
  for (const tab of tabs) {
    for (const kind of ['localStorage', 'sessionStorage']) {
      for (const key of tab[kind] || []) left.push(`${kind}: ${key} (${tab.page})`);
    }
  }
  for (const kind of ['localStorage', 'sessionStorage', 'indexedDB', 'caches']) {
    for (const key of (after && after[kind]) || []) left.push(`${kind}: ${key} (at the end)`);
  }
  for (const cookie of (after && after.cookies) || []) {
    left.push(`cookie: ${cookie.name} (path ${cookie.path || '/'}${cookie.httpOnly ? ', not readable by scripts' : ''})`);
  }
  return left;
}

/* The cookies that are this site's, out of every cookie the browser holds. */
export function cookiesFor(all, hostname) {
  return all.filter((cookie) => { const domain = String(cookie.domain || '').replace(/^\./, ''); return domain === hostname || hostname.endsWith('.' + domain); })
    .map((cookie) => ({ name: cookie.name, path: cookie.path || '/', httpOnly: Boolean(cookie.httpOnly) }));
}

/* Requests, and the headers the browser reports apart from them.

   Chrome reports some headers in an event of its own, which may come before or after
   the request's own event, and not for every hop of a redirect, whose hops share one
   id. Nothing is merged or overwritten: every header the browser reported under a
   request's id is kept, in `extraHeaders`, on every hop with that id, and searched
   for typed text beside the request's own headers. Headers whose id never meets a
   request are kept too, by rest(). `key` is the session and the id. */
export function requestLog() {
  const records = [], extras = new Map();
  return {
    records,
    sent(key, record) {
      record.headers = record.headers || {};
      record.extraHeaders = extras.get(key) || [];
      extras.set(key, record.extraHeaders);
      records.push(record);
      return record;
    },
    extra(key, headers) {
      if (!extras.has(key)) extras.set(key, []);
      extras.get(key).push({ ...(headers || {}) });
    },
    rest() {
      const sent = new Set(records.map((r) => r.extraHeaders));
      return [...extras.values()].filter((list) => !sent.has(list) && list.length).map((list) => ({ page: '',
        url: '(headers that came with no request)', method: 'GET', type: '', sent: '', hasBody: false, headers: {}, extraHeaders: list }));
    },
  };
}

/* The prototype frame's sandbox, as frame.js sets it: scripts, its own dialogs and its
   downloads. Never allow-same-origin, and no new tab or window. A frame whose sandbox
   says anything more or less fails, whether or not anything used the extra permission. */
export const SANDBOX = ['allow-downloads', 'allow-modals', 'allow-scripts'];
export function exactSandbox(value) {
  const tokens = String(value || '').split(/\s+/).filter(Boolean).sort();
  return tokens.length === SANDBOX.length && tokens.every((token, i) => token === SANDBOX[i]);
}

/* What every framed page visited must show, on every run, `--only` included: its frame
   isolated (see isolation() in check_preview.mjs), at least one frame probed, no share
   sheet allowed, and the strip's sentence on every page. The raw prototype file has no
   frame and no strip, so none of this applies to it.
   `probes`: [{page, isolated, ...}]; `shares`: what web-share was found allowed, per frame;
   `saved`: the strip's sentence on each page visited. */
export function frameFailures({ raw, probes, shares, saved }) {
  if (raw) return [];
  const failures = [];
  const exposed = probes.filter((p) => !p.isolated);
  if (!probes.length) failures.push('no framed page was probed for isolation');
  if (exposed.length) failures.push('the prototype frame is not isolated from the site on: ' + exposed.map((p) => p.page + ' ' + JSON.stringify(p)).join('; '));
  if (shares.some((s) => s !== 'false')) failures.push('the prototype\'s frame may open the share sheet (web-share allowed: ' + shares.join(', ') + ')');
  if (saved.some((s) => s !== 'Nothing typed here is saved or sent.')) failures.push('the strip did not say "Nothing typed here is saved or sent." on every page');
  return failures;
}

/* New tabs or windows that a page opened, out of every target the browser reported:
   a page with an opener. The check's own pages are opened by the check and have none. */
export function openedTabs(targets) {
  return targets.filter((t) => t.type === 'page' && t.openerId).map((t) => t.url || '(no address)');
}

/* The ids `--only` names that no link in the Atlas answers. "none" asks for no recipe at all. */
export function unknownOnly(only, links) {
  return (only || []).filter((id) => id !== 'none' && !links.some((link) => link.recipe === id));
}

/* The file a link's picture is saved as. A recipe linked in both themes gets two pictures. */
export function pictureName(link) {
  return link.recipe + (link.theme ? '-' + link.theme : '') + '.png';
}
