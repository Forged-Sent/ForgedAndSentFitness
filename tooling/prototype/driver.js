/* Opens the HTML prototype at one screen, by doing what a person would do.

   It presses buttons, types into boxes and scrolls. It never calls a function
   of the prototype, and it changes none of the prototype's code or data.

   The page is given a list of recipes (window.FS_PROTOTYPE.recipes), copied
   from docs/architecture/explorer/prototype-recipes.json when the preview is
   built. The address says which one to run:

       #screen=<atlas screen id>                 the screen as it opens (its first recipe)
       #screen=<atlas screen id>&state=<id>      one state of it
       #screen=<atlas screen id>&view=<id>       another view of it
       #recipe=<recipe id>                       the same recipe, by its own id

   "&theme=dark" or "&theme=light" may follow. With any other address (none,
   or one of the prototype's own: #today, #fuel, #train, #board, #checkin) the
   driver does nothing at all.

   Two calls are made from the page: before() ahead of the prototype's own
   script, after() behind it. */
(function () {
  'use strict';
  var config = window.FS_PROTOTYPE || {};
  var recipes = config.recipes || [];
  var TEST_DATE = 'fs-test-date';        // the key the prototype's own Settings page writes
  var POLL = 150, SETTLE = 350, PATIENCE = 8000;

  var asked = {};
  (location.hash || '').replace(/^#/, '').split('&').forEach(function (pair) {
    var at = pair.indexOf('=');
    if (at > 0) { try { asked[decodeURIComponent(pair.slice(0, at))] = decodeURIComponent(pair.slice(at + 1)); } catch (e) {} }
  });
  var wanted = !!(asked.recipe || asked.screen);
  var recipe = !wanted ? null : (function () {
    var matches = recipes.filter(function (r) {
      if (asked.recipe) return r.id === asked.recipe;
      if (r.screen !== asked.screen) return false;
      if (!asked.state && !asked.view) return true;
      return (r.state || '') === (asked.state || '') && (r.view || '') === (asked.view || '');
    });
    // A bare screen address is the screen as it opens: its recipe with no state and no view, wherever
    // it is listed, as recipes.py writes that address for it. A screen with no such recipe opens its first.
    if (!asked.recipe && !asked.state && !asked.view) {
      return matches.filter(function (r) { return !r.state && !r.view; })[0] || matches[0] || null;
    }
    return matches[0] || null;
  })();
  var putBack = null;

  function visible(el) {
    if (!el || !el.getClientRects().length) return false;
    var style = getComputedStyle(el);
    return style.visibility !== 'hidden' && style.display !== 'none';
  }
  function all(selector) {
    var found;
    try { found = document.querySelectorAll(selector); } catch (e) { return []; }
    return Array.prototype.filter.call(found, visible);
  }
  function words(el) { return (el.textContent || '').replace(/\s+/g, ' ').trim(); }
  // The nth thing a person can see that matches, counted from 0. "text" is
  // tried against what the element says and against its spoken label.
  function pick(selector, text, nth) {
    var found = all(selector);
    if (text) {
      var re = new RegExp(text, 'i');
      found = found.filter(function (el) { return re.test(words(el)) || re.test(el.getAttribute('aria-label') || ''); });
    }
    return found[nth || 0] || null;
  }
  function sleep(ms) { return new Promise(function (done) { setTimeout(done, ms); }); }
  function until(test, patience) {
    var waited = 0;
    return new Promise(function (done, fail) {
      (function look() {
        var value;
        // A look that throws, on any try and not only the first, ends the wait with that error,
        // so the recipe reports it and is never left marked as running.
        try { value = test(); } catch (error) { return fail(error); }
        if (value || waited >= patience) return done(value || null);
        waited += POLL; setTimeout(look, POLL);
      })();
    });
  }
  function scroller(selector) { return selector ? pick(selector) : document.getElementById('scroll'); }

  function report(status, message) {
    document.documentElement.setAttribute('data-fs-recipe', status);
    var note = {status: status, message: message, recipe: recipe ? recipe.id : '', label: recipe ? recipe.label : '',
                date: recipe && recipe.date ? recipe.date : '', screen: asked.screen || '', asked: wanted};
    window.FS_PROTOTYPE_RESULT = note;
    try { if (window.parent !== window) window.parent.postMessage({fsPrototype: note}, '*'); } catch (e) {}
  }

  // The prototype reads its test date once, as its script starts. Put the
  // recipe's date there for that moment only, then put back what was there.
  function before() {
    if (!recipe || !recipe.date) return;
    try {
      var kept = localStorage.getItem(TEST_DATE);
      localStorage.setItem(TEST_DATE, recipe.date);
      putBack = function () { if (kept === null) localStorage.removeItem(TEST_DATE); else localStorage.setItem(TEST_DATE, kept); };
    } catch (e) {}
  }

  // First run: the agreement, then the setup wizard. "skip" agrees and skips
  // setup, "agree" stops at the wizard, "none" leaves the agreement showing.
  function firstRun(mode) {
    var polls = 0, quiet = 0;
    return new Promise(function (done) {
      (function next() {
        if (++polls > 200) return done();
        var splash = document.getElementById('splash');
        // A tap closes the loading screen once it has shown for a moment, as it does for a person.
        if (splash && polls > 9) splash.click();
        var agree = pick('button', '^i agree$');
        if (agree && mode !== 'none') {
          var box = all('input[type=checkbox]')[0];
          if (box && !box.checked) box.click();
          agree.click(); quiet = 0; return setTimeout(next, 300);
        }
        var wizard = document.getElementById('onb') || document.querySelector('.onb, [id^=onb]');
        if (wizard && mode === 'skip') {
          var inside = function (text) { return Array.prototype.filter.call(wizard.querySelectorAll('button'), function (b) { return visible(b) && new RegExp(text, 'i').test(words(b)); })[0]; };
          var b = inside('go to today') || inside('skip') || inside("let.s get set up|^next$");
          if (b) { b.click(); quiet = 0; return setTimeout(next, 300); }
        }
        var busy = document.documentElement.classList.contains('boot') || !!document.getElementById('splash');
        quiet = busy ? 0 : quiet + 1;
        if (quiet < 8) return setTimeout(next, 300);   // nothing to press for a while: the app is ready
        done();
      })();
    });
  }

  function typeInto(el, value) {
    if (el.tagName === 'SELECT') { el.value = value; el.dispatchEvent(new Event('change', {bubbles: true})); return; }
    var proto = el.tagName === 'TEXTAREA' ? HTMLTextAreaElement.prototype : HTMLInputElement.prototype;
    el.focus();
    Object.getOwnPropertyDescriptor(proto, 'value').set.call(el, value);
    el.dispatchEvent(new Event('input', {bubbles: true}));
    el.dispatchEvent(new Event('change', {bubbles: true}));
    el.blur();   // as when the next thing is tapped: no caret is left in the box
  }
  function place(where, within) {
    var box = scroller(within);
    if (!box) return false;
    var target = where !== 'top' && where !== 'end' ? pick(where) : null;
    if (where !== 'top' && where !== 'end' && !target) return false;
    box.scrollTop = where === 'end' ? box.scrollHeight
      : target ? box.scrollTop + target.getBoundingClientRect().top - box.getBoundingClientRect().top - 12 : 0;
    // The reading unlocks Amen from its scroll handler.
    box.dispatchEvent(new Event('scroll'));
    return true;
  }
  // One step. Resolves to '' when it was done, or to what stopped it.
  function step(s, number) {
    if (s.wait) return sleep(s.wait).then(function () { return ''; });
    if (s.scroll) {
      return until(function () { return place(s.scroll, s.in); }, PATIENCE).then(function (ok) {
        return ok ? sleep(SETTLE).then(function () { return ''; }) : 'step ' + number + ': nothing to scroll to (' + s.scroll + ')';
      });
    }
    var selector = s.click || s.type;
    return until(function () { return pick(selector, s.text, s.nth); }, PATIENCE).then(function (el) {
      if (!el) return 'step ' + number + ': nothing to ' + (s.click ? 'press' : 'type into') + ' (' + selector + (s.text ? ' saying ' + s.text : '') + ')';
      el.scrollIntoView({block: 'center'});
      if (s.click) el.click(); else typeInto(el, String(s.value));
      return sleep(SETTLE).then(function () { return ''; });
    });
  }
  function landed(expect) {
    if (!expect) return '';
    if (expect.page) {
      // Showing means a person can see it: not hidden by itself, by a style or by what it sits in.
      var page = document.getElementById('page-' + expect.page);
      if (!page || page.hidden || !visible(page)) return 'the ' + expect.page + ' page is not showing';
    }
    if (expect.see && !pick(expect.see, expect.text)) return 'did not find ' + expect.see + (expect.text ? ' saying ' + expect.text : '');
    return '';
  }
  function theme() {
    if (asked.theme === 'dark' || asked.theme === 'light') document.documentElement.setAttribute('data-theme', asked.theme);
  }

  function after() {
    if (putBack) putBack();
    if (!wanted) return report('plain', '');
    var plan = recipe || {steps: []};
    report('running', '');
    firstRun(plan.firstRun || 'skip').then(function () {
      theme();
      if (!plan.tab) return '';
      return step({click: '.tabbar button[data-page="' + plan.tab + '"]'}, 0);
    }).then(function (stopped) {
      var steps = (plan.steps || []).slice();
      if (plan.scroll) steps.push({scroll: plan.scroll});
      var number = 0;
      return steps.reduce(function (chain, s) {
        return chain.then(function (problem) { number += 1; return problem || step(s, number); });
      }, Promise.resolve(stopped));
    }).then(function (stopped) {
      theme();
      if (!recipe) {
        // An address that names no screen opens the prototype as it opens for
        // anyone: on Today. Say where the reader is only after looking.
        var name = asked.recipe || [asked.screen, asked.state, asked.view].filter(Boolean).join(' / ');
        return report('unknown', 'No screen is called "' + name + '".' + (landed({page: 'today'}) ? '' : ' This is Today.'));
      }
      var missed = stopped || landed(recipe.expect);
      report(missed ? 'missed' : 'ok', missed);
    }).catch(function (error) {
      // Anything a step throws, such as a pattern the browser cannot read, ends
      // the recipe here. It is never left reported as still running.
      report(recipe ? 'missed' : 'unknown', 'the recipe could not be run: ' + (error && error.message ? error.message : String(error)));
    });
  }

  window.FS_PROTOTYPE_DRIVER = {before: before, after: after};
})();
