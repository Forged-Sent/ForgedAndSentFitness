/* The parts of check_preview.mjs that judge what the browser was seen to do.
   No browser is needed here, so they have a test of their own:
   dev/test_prototype_preview_check.cjs. */

/* Every request, once, with how often, and what is wrong with any of them.

   `requests` is every request of every page, in order: {url, method, type, sent}.
   A request is judged where it was made, not where it was last seen: one
   occurrence with a body marks its row, whatever the later ones carried. */
export function judgeRequests(requests, allowedOrigins) {
  const counted = new Map();
  for (const r of requests) {
    if (/^(data:|blob:|about:)/.test(r.url)) continue;      // made by the page for itself; nothing leaves
    const key = r.method + ' ' + r.url, was = counted.get(key);
    counted.set(key, { method: r.method, url: r.url, type: r.type || (was ? was.type : ''),
      times: (was ? was.times : 0) + 1, body: Boolean(was && was.body) || Boolean(r.sent) });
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

/* Was any text a recipe typed in any request: in its address or in what it sent. */
export function typedIn(requests, values) {
  return [...new Set(values)].map((value) => {
    const forms = [value, encodeURIComponent(value), value.replace(/ /g, '+')];
    const hits = requests.filter((r) => forms.some((form) => r.url.includes(form) || (r.sent || '').includes(form)));
    return { value, inRequests: hits.length, first: hits.length ? hits[0].url : '' };
  });
}

/* What the pages left in the browser's own storage.

   `tabs` is what each preview tab held just before it was closed, read from
   the browser and not from the page: {page, localStorage: [keys], sessionStorage: [keys]}.
   Session storage belongs to its tab and is gone with it, so it is read there.
   `after` is what the site's storage held when every tab was closed. */
export function leftBehind(tabs, after) {
  const left = [];
  for (const tab of tabs) {
    for (const kind of ['localStorage', 'sessionStorage']) {
      for (const key of tab[kind] || []) left.push(`${kind}: ${key} (${tab.page})`);
    }
  }
  for (const kind of ['localStorage', 'sessionStorage', 'indexedDB', 'caches']) {
    for (const key of (after && after[kind]) || []) left.push(`${kind}: ${key} (after every tab was closed)`);
  }
  if (after && after.cookies) left.push('cookies: ' + after.cookies);
  return left;
}
