/* The Decide page's controls. The page arrives as plain, sanitized text; this adds the
   answer choices, the note box and the Post button to each card, and the filter.
   It sends nothing anywhere: Post opens GitHub's own form, filled in, in a new tab. */
(function () {
  'use strict';
  var slug = document.body.getAttribute('data-slug') || '';
  if (slug !== 'decide' && slug.indexOf('decide/') !== 0) return;
  var article = document.querySelector('article');
  if (!article) return;

  var PREFIX = 'user-content-';
  var FORM = 'https://github.com/Forged-Sent/ForgedAndSentFitness/issues/new';
  var TEMPLATE = 'decision-answer.yml';
  var SIGN_IN = 'https://github.com/login?return_to=';
  // Measured on 2026-12-03: GitHub keeps the filled-in form through sign-in while the sign-in
  // address is under about 7,800 characters, and drops it past that. Stay well under.
  var MAX_SIGN_IN = 7000;
  var MAX_NOTE = 2000;
  var TEXT = {
    legend: 'Your answer',
    none: 'None of these',
    more: 'I need more information',
    own: 'My answer is in my note',
    note: 'A note, if you want to add one',
    noteNeeded: 'What do you think?',
    post: 'Post my answer',
    hint: 'This opens a filled-in form in a new tab. Press the green button at the bottom of it and you are done.',
    shared: 'Your note travels with your answer as soon as the form opens. Once you post, anyone can read it.',
    pick: 'Choose an answer first.',
    write: 'Write what you think in the box first.',
    tooLong: 'Your note is too long to post from here. Shorten it by about ',
    tooLongEnd: ' characters, then post.',
    left: ' characters left',
    filter: 'Show only the questions nobody has answered yet',
    showing: 'Showing ',
    of: ' of ',
    questions: ' questions.',
    copy: 'Chad: copy the prompt that applies this',
    copied: 'Copied',
    copyFailed: 'Could not copy. Open the Atlas and copy P18 from its prompt list.',
    posted: 'Opened in a new tab. Press the green button there, then come back to this tab: you are still here.',
    mine: 'You opened the answer form for this one from this device. Once posted, your answer shows under the question within a few minutes.',
    next: 'Next question nobody has answered',
    back: 'You were last answering this question.',
    jump: 'Jump to a question by its code',
    jumpGo: 'Go',
    jumpHint: 'Type a code such as Today-Q4 or S4a-W2. Every card shows its code beside its tier.',
    jumpNone: 'No question on this page has that code.'
  };
  // Which cards he posted from, on this device only, so he finds his place again when he comes back.
  var STORE = 'decide-posted', KEEP_DAYS = 30, RETURN_HOURS = 2;
  // Only that the form was opened is known here, never that it was sent: the page says no more than that.
  function readPosted() {
    var saved, now = Date.now(), kept = {};
    try { saved = JSON.parse(window.localStorage.getItem(STORE) || '{}'); } catch (error) { saved = {}; }
    if (!saved || typeof saved !== 'object') saved = {};
    Object.keys(saved).forEach(function (key) {
      if (typeof saved[key] === 'number' && now - saved[key] < KEEP_DAYS * 864e5) kept[key] = saved[key];
    });
    if (Object.keys(kept).length !== Object.keys(saved).length) save(kept);
    return kept;
  }
  function save(kept) {
    try { window.localStorage.setItem(STORE, JSON.stringify(kept)); } catch (error) { /* private browsing: nothing kept */ }
  }
  function remember(question) {
    var kept = readPosted();
    kept[question] = Date.now();
    save(kept);
  }
  var posted = readPosted();

  function el(tag, cls, text) {
    var node = document.createElement(tag);
    if (cls) node.className = cls;
    if (text !== undefined) node.textContent = text;
    return node;
  }
  function byId(id) { return document.getElementById(PREFIX + id); }
  function address(question, option, note) {
    var parts = ['template=' + encodeURIComponent(TEMPLATE), 'title=' + encodeURIComponent('Answer: ' + question),
      'question=' + encodeURIComponent(question), 'option=' + encodeURIComponent(option)];
    if (note) parts.push('note=' + encodeURIComponent(note));
    return FORM + '?' + parts.join('&');
  }
  // The page's text carries invisible word joiners after some punctuation. An answer is
  // matched on the option's words, so they go out clean.
  function clean(text) { return text.replace(/[\u2060]/g, '').replace(/\s+/g, ' ').trim(); }
  function over(url) { return (SIGN_IN + encodeURIComponent(url)).length - MAX_SIGN_IN; }

  var cards = [];
  Array.prototype.forEach.call(article.querySelectorAll('section[id^="' + PREFIX + '"]'), function (section) {
    var question = section.id.slice(PREFIX.length);
    var host = byId('post-' + question);
    if (!host) return;
    section.classList.add('decide-card');
    var practice = !!section.previousElementSibling && /^Try it/.test(section.previousElementSibling.textContent || '');
    var entry = {section: section, question: question, answered: !!byId('think-' + question), practice: practice};
    cards.push(entry);

    var form = el('form', 'decide-form');
    form.addEventListener('submit', function (event) { event.preventDefault(); });
    var list = byId('options-' + question), radios = [];
    function choice(value, label, recommended) {
      var row = el('label', 'decide-choice'), input = el('input');
      input.type = 'radio'; input.name = 'answer-' + question; input.value = value;
      input.addEventListener('change', update);
      row.appendChild(input); row.appendChild(el('span', null, label));
      if (recommended) row.appendChild(el('em', 'decide-pick', recommended));
      radios.push(input); return row;
    }
    if (list) {
      var set = el('fieldset', 'decide-choices');
      set.appendChild(el('legend', null, TEXT.legend));
      Array.prototype.forEach.call(list.querySelectorAll('li[id^="' + PREFIX + 'opt-' + question + '--"]'), function (item) {
        var key = item.id.slice((PREFIX + 'opt-' + question + '--').length);
        var pick = byId('pick-' + question + '--' + key), words = item.textContent;
        if (pick) words = words.slice(0, words.length - pick.textContent.length);
        // The answer carries the option's words: if the option is rewritten later, an answer to
        // the old wording is not counted for the new one.
        set.appendChild(choice(clean(words), words.trim(), pick ? pick.textContent : ''));
      });
      set.appendChild(choice(TEXT.none, TEXT.none));
      set.appendChild(choice(TEXT.more, TEXT.more));
      form.appendChild(set);
      list.classList.add('decide-static');
      var also = list.nextElementSibling; if (also && also.tagName === 'P') also.classList.add('decide-static');
      var title = list.previousElementSibling; if (title && title.tagName === 'P') title.classList.add('decide-static');
    }
    var noteId = 'decide-note-' + question, noteLabel = el('label', 'decide-note-label', list ? TEXT.note : TEXT.noteNeeded);
    noteLabel.htmlFor = noteId;
    var note = el('textarea', 'decide-note'); note.id = noteId; note.rows = 4; note.maxLength = MAX_NOTE;
    note.addEventListener('input', update);
    var count = el('p', 'decide-left'), status = el('p', 'decide-status');
    status.setAttribute('role', 'status');
    var post = el('a', 'decide-post', TEXT.post);
    post.target = '_blank'; post.rel = 'noopener noreferrer'; post.setAttribute('role', 'button');
    var mineNote = el('p', 'decide-mine', TEXT.mine), nextLink = el('a', 'decide-next', TEXT.next + ' \u2192');
    nextLink.hidden = true;
    post.addEventListener('click', function (event) {
      if (!post.hasAttribute('href')) { event.preventDefault(); return; }
      // The form opens in a new tab; this tab stays on this card. Say so, and offer the next one.
      remember(question);
      entry.posted = true;
      section.classList.add('decide-done');
      status.textContent = TEXT.posted;
      form.appendChild(mineNote);
      var next = nextCard(entry);
      if (next) { nextLink.href = '#' + PREFIX + next.question; nextLink.hidden = false; form.appendChild(nextLink); }
    });
    post.addEventListener('keydown', function (event) {
      if (event.key === ' ' && post.hasAttribute('href')) { event.preventDefault(); post.click(); }
    });
    form.appendChild(noteLabel); form.appendChild(note); form.appendChild(count);
    form.appendChild(post); form.appendChild(status); form.appendChild(el('p', 'decide-hint', TEXT.hint));
    form.appendChild(el('p', 'decide-hint', TEXT.shared));
    host.replaceChildren(form);
    if (typeof posted[question] === 'number') { section.classList.add('decide-done'); form.appendChild(mineNote); }

    function update() {
      var chosen = radios.filter(function (r) { return r.checked; })[0];
      var words = note.value.trim(), option = list ? (chosen ? chosen.value : '') : TEXT.own, problem = '';
      count.textContent = (MAX_NOTE - note.value.length) + TEXT.left;
      if (list && !chosen) problem = TEXT.pick;
      else if (!list && !words) problem = TEXT.write;
      var url = problem ? '' : address(question, option, words);
      if (url && over(url) > 0) {
        // Say so here, before he posts: how much to cut, counted in his own characters.
        var perCharacter = Math.max(1, encodeURIComponent(encodeURIComponent(words)).length / Math.max(1, words.length));
        problem = TEXT.tooLong + Math.ceil(over(url) / perCharacter) + TEXT.tooLongEnd;
        url = '';
      }
      status.textContent = problem;
      if (url) { post.href = url; post.removeAttribute('aria-disabled'); post.tabIndex = 0; }
      else { post.removeAttribute('href'); post.setAttribute('aria-disabled', 'true'); post.tabIndex = 0; }
    }
    update();
  });

  function nextCard(from) {
    var after = cards.slice(cards.indexOf(from) + 1).concat(cards.slice(0, cards.indexOf(from)));
    return after.filter(function (c) { return !c.practice && !c.answered && !c.posted; })[0] || null;
  }

  // Each card's tier and short code, drawn as a badge. Needed now stands out.
  Array.prototype.forEach.call(article.querySelectorAll('p[id^="' + PREFIX + 'tier-"]'), function (line) {
    line.classList.add('decide-badge');
    var tier = line.querySelector('strong');
    if (tier && tier.textContent === 'Needed now') line.classList.add('decide-badge-now');
  });

  // Each card's code, read from its badge ("Next · Today-Q4 · Today mission complete").
  var byCode = {}, codes = [];
  function squash(text) { return String(text || '').toLowerCase().replace(/\(provisional\)/g, '').replace(/[^a-z0-9]/g, ''); }
  Array.prototype.forEach.call(article.querySelectorAll('p[id^="' + PREFIX + 'tier-"]'), function (line) {
    var parts = (line.textContent || '').split(' \u00b7 ');
    var code = parts.length > 1 ? parts[1].replace(/\s*\(provisional\)\s*$/, '').trim() : '';
    var section = line.closest ? line.closest('section') : null;
    if (!code || !section || !/^[A-Za-z][A-Za-z0-9-]*-[A-Z][0-9]{1,4}$/.test(code)) return;
    if (!byCode[squash(code)]) { byCode[squash(code)] = {section: section, code: code}; codes.push(code); }
  });
  function goTo(code) {
    var found = byCode[squash(code)];
    if (!found) return false;
    found.section.classList.remove('decide-hidden');
    found.section.scrollIntoView();
    if (history.replaceState) history.replaceState(null, '', '#' + found.code);
    return true;
  }
  var jumpHost = byId('decide-jump');
  if (jumpHost && codes.length) {
    var jumpForm = el('form', 'decide-jump'), jumpLabel = el('label', 'decide-jump-label', TEXT.jump);
    var jumpBox = el('input', 'decide-jump-box'), jumpList = el('datalist'), jumpButton = el('button', 'decide-copy', TEXT.jumpGo);
    var jumpStatus = el('p', 'decide-status');
    jumpBox.id = 'decide-jump-box'; jumpLabel.htmlFor = jumpBox.id; jumpBox.type = 'text';
    jumpBox.autocomplete = 'off'; jumpBox.placeholder = 'Today-Q4';
    jumpList.id = 'decide-jump-codes'; jumpBox.setAttribute('list', jumpList.id);
    jumpStatus.setAttribute('role', 'status'); jumpButton.type = 'submit';
    codes.slice().sort().forEach(function (code) { var option = el('option'); option.value = code; jumpList.appendChild(option); });
    jumpForm.addEventListener('submit', function (event) {
      event.preventDefault();
      jumpStatus.textContent = goTo(jumpBox.value) ? '' : TEXT.jumpNone;
    });
    jumpForm.appendChild(jumpLabel); jumpForm.appendChild(jumpBox); jumpForm.appendChild(jumpButton);
    jumpForm.appendChild(jumpList); jumpForm.appendChild(el('p', 'decide-hint', TEXT.jumpHint)); jumpForm.appendChild(jumpStatus);
    jumpHost.appendChild(jumpForm);
  }

  // "Not answered by anyone yet"
  var filterHost = byId('decide-filter'), real = cards.filter(function (c) { return !c.practice; });
  if (filterHost && real.length) {
    var label = el('label', 'decide-filter'), box = el('input'), shown = el('p', 'decide-shown');
    box.type = 'checkbox'; shown.setAttribute('role', 'status');
    label.appendChild(box); label.appendChild(el('span', null, TEXT.filter));
    box.addEventListener('change', function () {
      var visible = 0;
      real.forEach(function (card) {
        var hide = box.checked && card.answered;
        card.section.classList.toggle('decide-hidden', hide);
        if (!hide) visible += 1;
      });
      shown.textContent = box.checked ? TEXT.showing + visible + TEXT.of + real.length + TEXT.questions : '';
    });
    filterHost.appendChild(label); filterHost.appendChild(shown);
  }

  // "Decided, still to apply": the prompt for an agent is a file beside this page.
  Array.prototype.forEach.call(article.querySelectorAll('p[id^="' + PREFIX + 'prompt-"]'), function (line) {
    var record = line.id.slice((PREFIX + 'prompt-').length);
    if (!/^[a-z0-9-]+$/.test(record) || !window.fetch) return;
    fetch('./apply-' + record + '.txt').then(function (response) { return response.ok ? response.text() : ''; }).then(function (text) {
      if (!text) return;
      var button = el('button', 'decide-copy', TEXT.copy); button.type = 'button';
      button.addEventListener('click', function () {
        var done = function (message) { button.textContent = message; setTimeout(function () { button.textContent = TEXT.copy; }, 2500); };
        if (!navigator.clipboard) { done(TEXT.copyFailed); return; }
        navigator.clipboard.writeText(text).then(function () { done(TEXT.copied); }, function () { done(TEXT.copyFailed); });
      });
      line.appendChild(document.createTextNode(' ')); line.appendChild(button);
    }).catch(function () {});
  });

  // A short address (#question-id) opens the same card as the full one.
  var wanted = '';
  try { wanted = decodeURIComponent((location.hash || '').slice(1)); } catch (error) { wanted = ''; }   // "#%" is not an address
  if (wanted && wanted.indexOf(PREFIX) !== 0 && !byId(wanted) && byCode[squash(wanted)]) {
    // A code in the address (#Today-Q4) opens that card.
    var coded = function () { goTo(wanted); };
    coded();
    window.addEventListener('load', coded, {once: true});
    if (document.fonts && document.fonts.ready) document.fonts.ready.then(coded);
  } else if (wanted && wanted.indexOf(PREFIX) !== 0 && /^[a-z0-9-]+$/.test(wanted)) {
    var target = byId(wanted);
    // The page above the card settles after this runs (fonts, the controls of earlier cards),
    // so go to the card now and again once it has.
    var show = function () { if (target) target.scrollIntoView(); };
    show();
    window.addEventListener('load', show, {once: true});
    if (document.fonts && document.fonts.ready) document.fonts.ready.then(show);
  } else if (!wanted) {
    // Back from posting, and the phone reloaded this page: go to the card he answered last.
    var last = '', when = 0;
    Object.keys(posted).forEach(function (key) {
      if (typeof posted[key] === 'number' && posted[key] > when) { last = key; when = posted[key]; }
    });
    var card = last && /^[a-z0-9-]+$/.test(last) && Date.now() - when < RETURN_HOURS * 36e5 ? byId(last) : null;
    if (card) {
      var host = byId('post-' + last);
      if (host) host.insertBefore(el('p', 'decide-back', TEXT.back), host.firstChild);
      var go = function () { card.scrollIntoView(); };
      go();
      window.addEventListener('load', go, {once: true});
      if (document.fonts && document.fonts.ready) document.fonts.ready.then(go);
    }
  }
})();
