/* Screen delivery view. Uses the Atlas's validated catalog and existing readers. */
(function () {
  'use strict';
  window.FS_PAGE_FLOW = {mount: function (data, api) {
    var root = document.getElementById('view-flow');
    if (!data) { root.textContent = 'No page-flow inventory is available in this revision.'; return; }
    var byId = new Map(data.screens.map(function (s) { return [s.id, s]; }));
    var selected = byId.has('today') ? 'today' : data.screens[0].id, mode = 'product', filter = 'all', query = '';
    var labels = {implemented: 'Implemented screen', placeholder: 'Placeholder', planned: 'Planned'};
    var states = {complete: 'Complete', remaining: 'Remaining', blocked: 'Blocked', unverified: 'Not verified'};
    var svgNS = 'http://www.w3.org/2000/svg';
    function el(tag, cls, text) {
      var n = document.createElement(tag);
      if (cls) n.className = cls;
      if (text !== undefined) n.textContent = text;
      return n;
    }
    function clear(n) { n.replaceChildren(); }
    function button(text, callback, cls) {
      var b = el('button', cls || 'flow-link', text); b.type = 'button'; b.addEventListener('click', callback); return b;
    }
    function tag(text, state) { return el('span', 'flow-tag ' + (state || ''), text); }
    function stale(why) { var t = tag('Evidence stale', 'stale'); if (why) t.title = why; return t; }
    function source(ref, label) {
      // A file that is no longer tracked has nothing to open at this revision.
      if (ref.missing) return el('span', 'flow-evidence', (label || ref.label || ref.path.split('/').pop()) + ' (not found)');
      var a = el('a', 'flow-evidence', label || ref.label || ref.path.split('/').pop());
      a.href = api.sourceURL(ref.path, ref.line); a.target = '_blank'; a.rel = 'noopener noreferrer'; return a;
    }
    function evidence(parent, refs) {
      var links = el('div', 'flow-evidence-links');
      refs.forEach(function (r) { links.appendChild(source(r)); if (r.stale) links.appendChild(stale(r.stale)); }); parent.appendChild(links);
    }
    function heading(parent, text) { parent.appendChild(el('h3', null, text)); }
    function progress(parent, completion) {
      var p = el('progress'); p.max = completion.total; p.value = completion.done;
      p.setAttribute('aria-label', completion.done + ' of ' + completion.total + ' delivery checks complete');
      parent.appendChild(p);
      parent.appendChild(el('small', 'flow-progress-label', completion.percent + '% · ' + completion.done + '/' + completion.total + ' delivery checks'));
    }
    function matches(s) {
      return (filter === 'all' || s.availability === filter) &&
        (s.label + ' ' + s.outcome + ' ' + s.group).toLowerCase().includes(query);
    }
    function select(id, focus) {
      if (!byId.has(id)) return;
      selected = id;
      if (!matches(byId.get(id))) {
        filter = 'all'; query = ''; selectFilter.value = 'all'; search.value = '';
      }
      window.history.replaceState(null, '', '#flow/' + id);
      renderMap(); renderDetail();
      if (focus) {
        var card = root.querySelector('[data-screen="' + id + '"]');
        if (card) card.focus({preventScroll: true});
      }
    }
    function showDetail() {
      detail.scrollIntoView({block: 'start'});
      detail.querySelector('h2').focus({preventScroll: true});
    }
    var intro = el('div', 'section-heading');
    var title = el('div'); title.appendChild(el('div', 'eyebrow alt', 'PRODUCT DELIVERY / SCREEN BY SCREEN'));
    title.appendChild(el('h2', null, 'See the app. Choose the next step.'));
    title.appendChild(el('p', null, 'Follow the member journey, see what works, and trace the work still needed for a finished app.'));
    intro.appendChild(title); root.appendChild(intro);
    var summary = el('div', 'flow-summary');
    [[data.summary.implemented, 'Implemented screens'], [data.summary.placeholder, 'Placeholder tabs'],
      [data.summary.planned, 'Planned screens'], [data.summary.releaseClosed + '/' + data.summary.releaseTotal, 'Release gates closed']]
      .forEach(function (item) { var box = el('div'); box.appendChild(el('strong', null, String(item[0]))); box.appendChild(el('span', null, item[1])); summary.appendChild(box); });
    root.appendChild(summary);
    if (data.attention && data.attention.length) {
      var attention = el('details', 'flow-attention'); attention.open = true;
      attention.appendChild(el('summary', null, 'Needs attention · ' + data.attention.length + (data.attention.length === 1 ? ' evidence link went stale' : ' evidence links went stale')));
      attention.appendChild(el('p', null, 'The repository changed under these links. Each affected check earns no credit until page-flow.json is updated in a pull request. This is reported, not enforced: it does not fail the build.'));
      var problems = el('ul');
      data.attention.forEach(function (item) {
        var li = el('li'); li.appendChild(el('strong', null, item.message));
        li.appendChild(el('span', 'flow-caption', ' Shown on: ' + item.where.join('; ') + '. '));
        if (item.path && item.tracked) li.appendChild(source({path: item.path, line: 1}, 'Open ' + item.path.split('/').pop()));
        problems.appendChild(li);
      });
      attention.appendChild(problems); root.appendChild(attention);
    }
    var method = el('details', 'flow-method');
    method.appendChild(el('summary', null, 'What does % complete mean?'));
    method.appendChild(el('p', null, data.methodology));
    method.appendChild(el('p', null, 'The six checks are: ' + data.criteria.map(function (c) { return c.label; }).join('; ') + '. A completed original prompt does not make the entire feature complete.'));
    root.appendChild(method);
    var toolbar = el('div', 'flow-toolbar');
    var modes = el('div', 'segmented'); modes.setAttribute('role', 'group'); modes.setAttribute('aria-label', 'Page-flow detail level');
    ['product', 'engineering'].forEach(function (value) {
      var b = button(value === 'product' ? 'Product view' : 'Engineering view', function () {
        mode = value; modes.querySelectorAll('button').forEach(function (x) { x.classList.toggle('active', x === b); x.setAttribute('aria-pressed', String(x === b)); });
        renderMap(); renderDetail();
      });
      b.setAttribute('aria-pressed', String(value === mode)); b.classList.toggle('active', value === mode); modes.appendChild(b);
    }); toolbar.appendChild(modes);
    var searchLabel = el('label', 'flow-search'); searchLabel.appendChild(el('span', 'sr-only', 'Find an app screen'));
    var search = el('input'); search.type = 'search'; search.placeholder = 'Find a screen…';
    search.addEventListener('input', function () { query = search.value.trim().toLowerCase(); renderMap(); renderDetail(); }); searchLabel.appendChild(search); toolbar.appendChild(searchLabel);
    var filterLabel = el('label'); filterLabel.appendChild(el('span', 'sr-only', 'Screen implementation filter'));
    var selectFilter = el('select');
    [['all', 'All screens'], ['implemented', 'Implemented'], ['placeholder', 'Placeholders'], ['planned', 'Planned']].forEach(function (item) {
      var option = el('option', null, item[1]); option.value = item[0]; selectFilter.appendChild(option);
    });
    selectFilter.addEventListener('change', function () { filter = selectFilter.value; renderMap(); renderDetail(); }); filterLabel.appendChild(selectFilter); toolbar.appendChild(filterLabel); root.appendChild(toolbar);
    var layout = el('div', 'flow-layout');
    var mapPanel = el('div', 'flow-map-panel');
    mapPanel.appendChild(el('h3', null, 'App page flow'));
    mapPanel.appendChild(el('p', 'flow-caption', 'Six tabs share the app shell. Select a screen to highlight its outgoing navigation, then open its delivery details. Cards do not launch the app.'));
    var shell = button('App shell · six independent tab stacks ↗', function () { api.openComponent('ui'); }, 'flow-shell'); mapPanel.appendChild(shell);
    var selectionLink = button('', showDetail, 'flow-journey-link'); mapPanel.appendChild(selectionLink);
    var viewport = el('div', 'flow-map-viewport');
    var map = el('div', 'flow-grid'); viewport.appendChild(map); mapPanel.appendChild(viewport);
    var future = el('div', 'flow-map-panel flow-future');
    var noResults = el('p', 'hidden', 'No screens match. Change the search or filter.'); noResults.setAttribute('role', 'status'); mapPanel.appendChild(noResults);
    layout.appendChild(mapPanel);
    var detail = el('section', 'flow-detail'); detail.setAttribute('aria-label', 'Selected screen delivery details'); layout.appendChild(detail); layout.appendChild(future); root.appendChild(layout);
    var release = el('details', 'flow-release');
    release.appendChild(el('summary', null, 'Shared release gates · ' + data.summary.releaseClosed + '/' + data.summary.releaseTotal + ' closed'));
    release.appendChild(el('p', null, 'These apply across the app. Screen progress cannot override them or authorize a production release.'));
    data.releaseGates.forEach(function (g) {
      var card = el('article', 'flow-gate'); card.appendChild(tag(states[g.status], g.status)); heading(card, g.label);
      if (g.stale) card.appendChild(stale());
      card.appendChild(el('p', null, g.nextAction)); card.appendChild(el('small', null, 'Owner: ' + g.owner)); evidence(card, g.evidence); release.appendChild(card);
    }); root.appendChild(release);
    root.appendChild(el('p', 'truth-note', 'Snapshot of the repository revision shown below. Work-board states and source links are read at build time. Screen scope and milestone evidence are curated and validated; this view does not infer runtime behavior or live CI status.'));

    function screenCard(s) {
      var b = button('', function () { select(s.id, true); }, 'flow-screen ' + s.availability + (selected === s.id ? ' selected' : ''));
      b.dataset.screen = s.id; b.setAttribute('aria-pressed', String(selected === s.id));
      b.setAttribute('aria-label', s.label + ', ' + labels[s.availability] + ', ' + s.completion.percent + ' percent delivery checks' + (s.attention ? ', evidence needs attention' : ''));
      b.appendChild(tag(labels[s.availability], s.availability)); if (s.attention) b.appendChild(tag('Needs attention', 'stale')); b.appendChild(el('strong', null, s.label)); progress(b, s.completion);
      if (mode === 'engineering' && s.routes.length) b.appendChild(el('code', 'flow-route', s.routes[0].path));
      return b;
    }
    function paintEdges() {
      var old = map.querySelector('svg'); if (old) old.remove();
      if (!map.children.length || !map.offsetWidth) return;
      var svg = document.createElementNS(svgNS, 'svg'); svg.setAttribute('class', 'flow-connections');
      svg.setAttribute('width', map.scrollWidth); svg.setAttribute('height', map.scrollHeight); svg.setAttribute('aria-hidden', 'true');
      var defs = document.createElementNS(svgNS, 'defs'), marker = document.createElementNS(svgNS, 'marker');
      marker.setAttribute('id', 'page-flow-arrow'); marker.setAttribute('markerWidth', '8'); marker.setAttribute('markerHeight', '8'); marker.setAttribute('refX', '7'); marker.setAttribute('refY', '3'); marker.setAttribute('orient', 'auto');
      var arrow = document.createElementNS(svgNS, 'path'); arrow.setAttribute('d', 'M0,0 L7,3 L0,6 Z'); arrow.setAttribute('fill', 'var(--accent)'); marker.appendChild(arrow); defs.appendChild(marker); svg.appendChild(defs);
      var origin = map.getBoundingClientRect();
      var railY = Math.min.apply(null, Array.from(map.querySelectorAll('[data-screen]')).map(function (n) {
        return n.getBoundingClientRect().top - origin.top;
      })) - 11;
      data.connections.filter(function (e) { return e.from === selected; }).forEach(function (edge) {
        var a = map.querySelector('[data-screen="' + edge.from + '"]'), b = map.querySelector('[data-screen="' + edge.to + '"]');
        if (!a || !b) return;
        var ar = a.getBoundingClientRect(), br = b.getBoundingClientRect();
        var x1 = ar.right - origin.left, y1 = ar.top + ar.height / 2 - origin.top;
        var sameLane = byId.get(edge.from).group === byId.get(edge.to).group;
        var x2 = (sameLane ? br.right : br.left) - origin.left, y2 = br.top + br.height / 2 - origin.top;
        var path = document.createElementNS(svgNS, 'path');
        // Route through lane gutters so an edge never appears to start at an
        // unrelated card between its source and destination.
        path.setAttribute('d', 'M' + x1 + ',' + y1 + ' H' + (x1 + 8) +
          (sameLane ? ' V' + y2 : ' V' + railY + ' H' + (x2 - 8) + ' V' + y2) + ' H' + x2);
        path.setAttribute('marker-end', 'url(#page-flow-arrow)'); if (edge.state === 'planned') path.setAttribute('stroke-dasharray', '5 5'); svg.appendChild(path);
      }); map.prepend(svg);
    }
    function renderMap() {
      clear(map); clear(future);
      var chosen = byId.get(selected);
      selectionLink.textContent = chosen.label + ' · ' + chosen.completion.percent + '% delivery checks · View details ↓';
      selectionLink.classList.toggle('hidden', !matches(chosen));
      var visible = data.screens.filter(matches), current = visible.filter(function (s) { return s.availability !== 'planned'; });
      data.groups.forEach(function (group) {
        var members = current.filter(function (s) { return s.group === group.id; }); if (!members.length) return;
        var lane = el('div', 'flow-lane'); lane.appendChild(el('h4', null, group.label)); members.forEach(function (s) { lane.appendChild(screenCard(s)); }); map.appendChild(lane);
      });
      viewport.classList.toggle('hidden', !current.length);
      var planned = visible.filter(function (s) { return s.availability === 'planned'; });
      future.classList.toggle('hidden', !planned.length);
      if (planned.length) {
        heading(future, 'Planned screens · navigation not wired');
        future.appendChild(el('p', 'flow-caption', 'These belong to the recorded product backlog. Placement and routes await approved scope; no connecting arrow claims they already work.'));
        var cards = el('div', 'flow-planned-grid'); planned.forEach(function (s) {
          var card = screenCard(s); card.addEventListener('click', showDetail); cards.appendChild(card);
        }); future.appendChild(cards);
      }
      noResults.classList.toggle('hidden', visible.length > 0);
      requestAnimationFrame(paintEdges);
    }
    function renderDetail() {
      var s = byId.get(selected); clear(detail);
      detail.classList.toggle('hidden', !matches(s));
      detail.appendChild(button('← Back to the screen map', function () {
        var card = root.querySelector('[data-screen="' + selected + '"]');
        if (card) { card.scrollIntoView({block: 'center', inline: 'center'}); card.focus({preventScroll: true}); }
      }, 'flow-back'));
      detail.appendChild(tag(labels[s.availability], s.availability));
      if (s.attention) detail.appendChild(tag('Needs attention · evidence stale', 'stale'));
      var selectedTitle = el('h2', 'flow-selected-title', s.label); selectedTitle.tabIndex = -1; detail.appendChild(selectedTitle);
      detail.appendChild(el('p', 'flow-outcome', s.outcome));
      progress(detail, s.completion);
      detail.appendChild(el('p', 'flow-caption', s.completion.done + ' of six delivery checks are complete. Full feature scope and release readiness remain separate checks.'));
      var next = el('div', 'flow-next'); next.appendChild(el('div', 'eyebrow alt', 'NEXT ACTION')); next.appendChild(el('p', null, s.nextAction)); next.appendChild(el('small', null, 'Owner: ' + s.owner)); detail.appendChild(next);
      heading(detail, 'Still needed'); var remaining = el('ul'); s.remaining.forEach(function (text) { remaining.appendChild(el('li', null, text)); }); detail.appendChild(remaining);
      if (!s.remaining.length) detail.appendChild(el('p', 'flow-caption', 'No remaining scope is recorded for this screen. See its delivery evidence and shared release gates.'));
      heading(detail, 'Where this screen leads');
      var edges = data.connections.filter(function (e) { return e.from === selected; });
      if (!edges.length) detail.appendChild(el('p', 'flow-caption', s.availability === 'planned' ? 'No implemented route. Agree navigation with the feature contract.' : 'Use the tab bar or back navigation. No further screen link is recorded here.'));
      edges.forEach(function (edge) {
        detail.appendChild(button(edge.label + ' → ' + byId.get(edge.to).label + (edge.stale ? ' · evidence stale' : ''), function () { select(edge.to); showDetail(); }, 'flow-journey-link'));
      });
      heading(detail, 'Delivery checklist');
      var checks = el('div', 'flow-checks');
      s.checks.forEach(function (c) {
        var row = el('details', 'flow-check'); var sum = el('summary'); sum.appendChild(tag(states[c.status], c.status)); sum.appendChild(el('span', null, c.label)); if (c.stale) sum.appendChild(stale()); row.appendChild(sum);
        row.appendChild(el('p', null, c.note)); evidence(row, c.evidence); checks.appendChild(row);
      }); detail.appendChild(checks);
      heading(detail, 'Prompts for the next step');
      s.prompts.map(function (id) { return data.prompts.find(function (p) { return p.id === id; }); })
        .sort(function (a, b) { return ['next', 'blocked', 'original', 'review'].indexOf(a.kind) - ['next', 'blocked', 'original', 'review'].indexOf(b.kind); })
        .forEach(function (p) {
          var item = el('div', 'flow-prompt'); item.appendChild(button(p.label + ' ↗', function () { api.openDocument(p.path); }));
          var status = p.kind === 'blocked' ? 'Needs replacement / decisions' : p.kind === 'original' ? 'Original task' : p.kind === 'review' ? 'Review workflow' : 'Reusable next-step prompt';
          if (p.completion) status += ' · ' + p.completion.percent + '% · ' + p.completion.done + '/' + p.completion.total + ' original task';
          item.appendChild(el('small', p.kind === 'blocked' ? 'flow-warning' : 'flow-caption', status)); item.appendChild(el('p', null, p.note));
          if (p.kind === 'next') {
            var copy = button('Copy for ' + s.label, function () {}, 'flow-copy');
            var template = api.documentText(p.path); var code = /```text\r?\n([\s\S]*?)\r?\n```/.exec(template);
            var text = (code ? code[1] : template) + '\n\nSelected screen: ' + s.label + ' (' + s.id + ')\nAtlas source revision: ' + api.revision + '\nNext action at that revision: ' + s.nextAction + '\nEvidence: ' + s.evidence.map(function (r) { return r.path; }).join(', ') + '\nRe-read current WORK and the contract before acting.';
            api.copy(copy, text); item.appendChild(copy);
          } detail.appendChild(item);
        });
      var technical = el('details', 'flow-technical'); technical.open = mode === 'engineering'; technical.appendChild(el('summary', null, 'Components, routes and source code'));
      heading(technical, 'System components'); s.components.forEach(function (id) { var c = api.component(id); technical.appendChild(button(c.label + ' · ' + (c.stage === 'planned' ? 'Planned' : 'Implemented') + ' ↗', function () { api.openComponent(id); }, 'flow-journey-link')); });
      heading(technical, 'Actual app routes');
      if (!s.routes.length) technical.appendChild(el('p', null, 'Not implemented.'));
      s.routes.forEach(function (r) { var row = el('div', 'flow-route-evidence'); row.appendChild(el('code', null, r.path)); evidence(row, r.evidence); technical.appendChild(row); });
      heading(technical, 'Implementation files');
      if (!s.sources.length) technical.appendChild(el('p', null, 'No Flutter implementation is claimed.'));
      s.sources.forEach(function (path) { technical.appendChild(button(path + ' ↗', function () { api.openSource(path); }, 'drawer-file')); });
      heading(technical, 'Scope and status evidence'); evidence(technical, s.evidence);
      s.work.forEach(function (w) {
        var row = el('p');
        if (w.missing) { row.appendChild(el('span', null, w.title + ' · ' + w.state)); row.appendChild(stale('The row was closed or renamed on the work board.')); }
        else row.appendChild(source(w, w.title + ' · ' + w.state));
        technical.appendChild(row);
      });
      detail.appendChild(technical);
    }
    if (window.ResizeObserver) new ResizeObserver(function () { requestAnimationFrame(paintEdges); }).observe(map);
    else window.addEventListener('resize', paintEdges);
    var initial = location.hash.split('/')[1]; if (byId.has(initial)) selected = initial;
    renderMap(); renderDetail();
    return {select: function (id) { select(id); }, refresh: function () { requestAnimationFrame(paintEdges); }};
  }};
})();
