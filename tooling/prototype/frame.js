/* The page around the published prototype preview: a strip that says what
   this is, and the prototype in a frame under it.

   The address of this page is passed on to the prototype as it is:

       /prototype/                                the prototype as it opens
       /prototype/#today  #fuel  #train  #board  #checkin     the prototype's own five addresses
       /prototype/#screen=<atlas screen id>       one screen, and &state=<id> or &view=<id>

   The prototype's page tells this one two things, and this page only ever
   shows them as text: whether the browser's storage was kept out of reach
   (memory-storage.js), and where a recipe ended (driver.js).

   The frame is sandboxed: the prototype runs in an origin of its own, so it
   can reach neither this page nor anything the site keeps in the browser,
   whatever its file holds. What it posts therefore comes from that opaque
   origin, which the browser names 'null'. */
(function () {
  'use strict';
  var holder = document.getElementById('prototype');
  var saved = document.getElementById('strip-saved');
  var where = document.getElementById('strip-where');
  var frame = null, refusal = null;

  function open() {
    // A new frame each time, so every address starts the prototype from the beginning.
    var next = document.createElement('iframe');
    // Scripts, the prototype's own dialogs and its downloads. Nothing else: no new tab or window,
    // which could open this site's own pages outside the sandbox, and never allow-same-origin,
    // which with scripts would let the frame lift its own sandbox. So a link in the prototype that
    // leads to another site does not open here, as Share falls back to Copy.
    next.sandbox = 'allow-scripts allow-modals allow-downloads';
    next.title = holder.getAttribute('data-title');
    // The prototype's Share buttons hand text to the device's share sheet. Not from this
    // page: the frame may not open it, so they fall back to Copy, as in a browser without sharing.
    next.allow = "web-share 'none'";
    next.src = 'app.html' + location.hash;
    if (refusal) { holder.removeChild(refusal); refusal = null; }
    if (frame) holder.replaceChild(next, frame); else holder.appendChild(next);
    frame = next;
    saved.textContent = '';
    where.textContent = '';
  }

  window.addEventListener('message', function (event) {
    // Only the prototype's own frame is listened to, and only from its sandbox: an opaque
    // origin, which the browser names 'null'. A message from anywhere else is not from it.
    if (!frame || event.source !== frame.contentWindow) return;
    if (event.origin !== 'null' && location.protocol !== 'file:') return;
    var data = event.data || {};
    if (data.fsPrototypeStorage === 'memory') saved.textContent = 'Nothing typed here is saved or sent.';
    else if (data.fsPrototypeStorage) {
      // The prototype's page could not put a store in memory in the way of the browser's own.
      // It has stopped itself. It is taken away here too: it is shown that way or not at all.
      holder.removeChild(frame);
      frame = null;
      refusal = document.createElement('p');
      refusal.className = 'refused';
      refusal.textContent = 'The prototype is not shown in this browser. This page shows it only when it can keep the prototype '
        + 'from saving anything in the browser, and this browser would not allow that. Nothing was saved.';
      holder.appendChild(refusal);
      saved.textContent = '';
      where.textContent = '';
      where.className = '';
      return;
    }
    var note = data.fsPrototype;
    if (!note || typeof note.status !== 'string') return;
    var label = String(note.label || ''), message = String(note.message || '');
    var day = note.date ? ' It is shown as on ' + String(note.date) + ', with the prototype’s own test date.' : '';
    where.textContent =
      note.status === 'running' ? (label ? 'Opening: ' + label + '…' : 'Opening…')
      : note.status === 'ok' ? 'Opened at: ' + label + '.' + day
      : note.status === 'unknown' ? message
      : note.status === 'missed' ? 'This link was for: ' + label + '. The prototype did not get there (' + message + '). What you see is where it stopped.'
      : '';
    where.className = note.status === 'unknown' || note.status === 'missed' ? 'warn' : '';
  });
  window.addEventListener('hashchange', open);
  open();
})();
