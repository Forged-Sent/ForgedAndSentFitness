/* Keeps the published prototype preview from saving anything in the browser.

   The prototype keeps a few things in the browser's own storage: the theme,
   which sections are folded, a chart's range, the test date from its Settings
   page, and a copy of a proof file until it is sent. On a public page that
   would stay on the reader's computer after the tab is closed.

   This runs before the prototype's script. It gives the page a store that
   lives in memory, in place of localStorage and sessionStorage, and it takes
   IndexedDB away, which the prototype already allows for (it carries on
   without the copy). Everything the prototype does in a visit works as
   before. Nothing is left behind when the page is closed or loaded again.

   It changes nothing in the prototype's code. It tells the page around it
   whether it worked.

   If it did not work, in a browser that will not let a page replace its
   storage, the prototype is not started at all: no script after this one
   runs, the rest of the page is not read, and the page around it takes the
   frame away and says why. The preview is shown with its storage in memory
   or it is not shown. */
(function () {
  'use strict';
  function memory() {
    var kept = Object.create(null);
    return {
      getItem: function (key) { key = String(key); return key in kept ? kept[key] : null; },
      setItem: function (key, value) { kept[String(key)] = String(value); },
      removeItem: function (key) { delete kept[String(key)]; },
      clear: function () { kept = Object.create(null); },
      key: function (index) { var keys = Object.keys(kept); return index < keys.length ? keys[index] : null; },
      get length() { return Object.keys(kept).length; }
    };
  }
  var held = true;
  ['localStorage', 'sessionStorage'].forEach(function (name) {
    try {
      var store = memory();
      Object.defineProperty(window, name, {configurable: true, enumerable: true, get: function () { return store; }});
      if (window[name] !== store) held = false;
    } catch (e) { held = false; }
  });
  try {
    Object.defineProperty(window, 'indexedDB', {configurable: true, enumerable: true, get: function () { return undefined; }});
    if (window.indexedDB !== undefined) held = false;
  } catch (e) { held = false; }

  window.FS_PROTOTYPE_STORAGE = held ? 'memory' : 'refused';
  try { if (window.parent !== window) window.parent.postMessage({fsPrototypeStorage: window.FS_PROTOTYPE_STORAGE}, '*'); } catch (e) {}
  if (!held) {
    // Two ways, either of which is enough: a policy under which no later script runs
    // (the recipes, the made-up data, the driver, the prototype's own), and an end to
    // reading the page. The page around this one removes the frame as well.
    try {
      var none = document.createElement('meta');
      none.httpEquiv = 'Content-Security-Policy';
      none.content = "script-src 'none'";
      document.head.appendChild(none);
    } catch (e) {}
    try { window.stop(); } catch (e) {}
  }
})();
