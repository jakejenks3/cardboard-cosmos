// Tiny Titan's helpers for its web page (web/shell.html loads this before the engine).
//   ttSafe()    the safe-area insets (notch, home bar) in CSS pixels, as JSON
//   ttApp       is it a touch screen, an iPhone, opened from the Home Screen; the link's #part
//   ttKb        typing on a phone (the game's side is app/web_keys.gd)
//   ttFile      pick a file / save a file
//   ttCam       the ghost camera for progress photos
//   ttStrava    Strava's sign-in coming back to this page (the game's side is app/strava.gd)
// and it registers the service worker (sw.js) so the app opens without a connection.
(function () {
  'use strict';

  // Strava's sign-in ends on this page's own link with ?state=...&code=... (app/strava.gd opens Strava's
  // page). When THIS page began it (begin() left the state in localStorage) the code is kept for the game
  // (take()). When it did not (the sign-in began in the Home Screen app or in the PC game and came back
  // in a browser), the code is shown to copy, to be pasted where the sign-in began. Either way the link
  // is cleaned at once, so a reload never tries a code twice.
  (function () {
    let code = '';
    function showCode(c) {
      const wrap = document.createElement('div');
      wrap.id = 'tt-strava';
      wrap.style.cssText = 'position:fixed;left:0;top:0;right:0;bottom:0;z-index:1000;background:#2b1a12;color:#f6e7c1;' +
        'font:16px/1.45 -apple-system,BlinkMacSystemFont,"Segoe UI",sans-serif;display:flex;align-items:center;justify-content:center;padding:22px;';
      const card = document.createElement('div');
      card.style.cssText = 'max-width:380px;width:100%;text-align:center;';
      const h = document.createElement('div');
      h.textContent = 'STRAVA SIGN-IN';
      h.style.cssText = 'font-weight:800;letter-spacing:2px;color:#ffc94a;margin-bottom:10px;';
      const p = document.createElement('div');
      p.textContent = 'One more step. Copy this code, go back to Tiny Titan where you tapped Connect, and paste it there under "Came back with a code?".';
      p.style.cssText = 'margin-bottom:14px;';
      const box = document.createElement('input');
      box.type = 'text';
      box.readOnly = true;
      box.value = c;
      box.id = 'tt-strava-code';
      box.style.cssText = 'width:100%;box-sizing:border-box;font:15px monospace;padding:12px;border:2px solid #7d4322;border-radius:4px;background:#1c110b;color:#f6e7c1;text-align:center;margin-bottom:12px;';
      const copy = document.createElement('button');
      copy.type = 'button';
      copy.id = 'tt-strava-copy';
      copy.textContent = 'Copy code';
      copy.style.cssText = 'width:100%;font:700 17px inherit;padding:13px;border:0;border-radius:4px;background:#4caf50;color:#fff;margin-bottom:12px;';
      copy.addEventListener('click', function () {
        const done = function () { copy.textContent = 'Copied. Now paste it in Tiny Titan.'; };
        const byHand = function () { try { box.focus(); box.select(); document.execCommand('copy'); done(); } catch (e) { box.select(); } };
        if (navigator.clipboard && navigator.clipboard.writeText) navigator.clipboard.writeText(c).then(done, byHand); else byHand();
      });
      const note = document.createElement('div');
      note.textContent = 'The code works once, for a few minutes.';
      note.style.cssText = 'font-size:13px;opacity:0.75;margin-bottom:16px;';
      const close = document.createElement('button');
      close.type = 'button';
      close.id = 'tt-strava-close';
      close.textContent = 'Close';
      close.style.cssText = 'font:14px inherit;padding:8px 18px;border:1px solid #7d4322;border-radius:4px;background:transparent;color:#f6e7c1;';
      close.addEventListener('click', function () { wrap.remove(); });
      card.appendChild(h); card.appendChild(p); card.appendChild(box); card.appendChild(copy); card.appendChild(note); card.appendChild(close);
      wrap.appendChild(card);
      document.body.appendChild(wrap);
    }
    try {
      const q = new URLSearchParams(window.location.search || '');
      const c = q.get('code') || '';
      const st = q.get('state') || '';
      if ((c || q.get('error')) && /^tt\d+$/.test(st)) {
        let mine = '';
        try { mine = window.localStorage.getItem('tt_strava_state') || ''; } catch (e) { /* no storage */ }
        try { window.localStorage.removeItem('tt_strava_state'); } catch (e) { /* no storage */ }
        if (window.history && window.history.replaceState) {
          window.history.replaceState(null, '', window.location.pathname + (window.location.hash || ''));
        }
        if (/^[A-Za-z0-9_-]{12,200}$/.test(c)) {
          if (mine && mine === st) code = c; else showCode(c);
        }
      }
    } catch (e) { /* an old browser: the code can still be pasted by hand */ }
    window.ttStrava = {
      // The link Strava is asked to come back to: this page, without its ?query and #part.
      redirect: function () { return String(window.location.origin + window.location.pathname); },
      // Go to Strava's page (only ever Strava's own, or a test's stand-in on this machine).
      begin: function (url, state) {
        const u = String(url);
        if (!/^https:\/\/www\.strava\.com\//.test(u) && !/^http:\/\/(127\.0\.0\.1|localhost)[:\/]/.test(u)) return false;
        try { window.localStorage.setItem('tt_strava_state', String(state)); } catch (e) { /* no storage */ }
        // A moment first: the keys the game just stored are still on their way into the browser's storage.
        setTimeout(function () { window.location.href = u; }, 900);
        return true;
      },
      // The code this page came back with, once.
      take: function () { const c = code; code = ''; return c; },
    };
  })();

  window.ttSafe = function () {
    const el = document.getElementById('tt-safe');
    const cs = el ? getComputedStyle(el) : null;
    const px = function (v) { return cs ? (parseFloat(cs.getPropertyValue(v)) || 0) : 0; };
    let bottom = px('padding-bottom');
    // An iPhone's Home Screen app (iOS 26.0 to 26.1, and again from 27; WebKit bug
    // 301994): the page is given a height that is short of the screen by the
    // status bar, and the system draws the band under it, where no page can
    // reach. The home bar then lies in that band, not on the page, so the game
    // need not leave room for it a second time.
    const sw = (window.screen && window.screen.width) || 0;
    const sh = (window.screen && window.screen.height) || 0;
    let short = 0;
    try {
      const alone = !!(window.navigator.standalone || (window.matchMedia && window.matchMedia('(display-mode: standalone)').matches));
      if (alone && window.innerHeight > window.innerWidth) short = Math.max(sw, sh) - window.innerHeight;
    } catch (e) { short = 0; }
    if (bottom > 0 && short >= bottom - 1) bottom = 0;
    return JSON.stringify({
      top: px('padding-top'), right: px('padding-right'), bottom: bottom, left: px('padding-left'),
      w: window.innerWidth, h: window.innerHeight, sw: sw, sh: sh, short: Math.max(0, short), bar: px('padding-bottom'),
    });
  };

  const touch = ('ontouchstart' in window) || (navigator.maxTouchPoints > 0);

  // How many screen pixels the game draws per page pixel. An iPhone has 3: drawn
  // in full the picture is sharpest (the default since the phone app was measured
  // at 55 frames a second). "Sharper picture" off (Settings, Phone app) draws 2,
  // which is 2.25 times fewer pixels, for a phone that scrolls smoother that way.
  // The engine reads devicePixelRatio when it sizes its canvas, so the choice
  // counts from the next time the page loads.
  const realDpr = window.devicePixelRatio || 1;
  let sharp = true;
  try { sharp = window.localStorage.getItem('tt_sharp') !== '0'; } catch (e) { /* no storage: sharp */ }
  const dprCap = sharp ? 3 : 2;
  // EVEN PIXELS (2026-12-18). The game is laid out BASE_W (440) units wide and a phone is narrower: an iPhone
  // 16 Pro is 402 points x 3 = 1206 pixels, 2.74 pixels a unit. At 2.74 the engine draws one pixel-art pixel 2
  // pixels wide here and 3 there: small icons and thin lines come out lumpy, which no screenshot at 440 shows.
  // So the canvas is drawn at a WHOLE number of pixels a unit (3 x 440 = 1320 wide) and the browser fits it to
  // the screen: every art pixel is the same size, with a soft edge of under a pixel. It is done by the pixel
  // ratio the engine is told (it sizes its canvas by it): k x 440 / the page's width. Only upright on a touch
  // screen narrower than 440; `tt_even` "0" in localStorage (Settings, Phone app) turns it off.
  const BASE_W = 440;
  let even = true;
  try { even = window.localStorage.getItem('tt_even') !== '0'; } catch (e) { /* no storage: even */ }
  const drawnDpr = function () {
    const d = Math.min(realDpr, dprCap);
    const w = window.innerWidth || 0;
    if (!even || !touch || w <= 0 || w >= BASE_W || window.innerHeight < w) return d;
    const k = Math.max(1, Math.ceil(d * w / BASE_W - 0.05));
    return (k * BASE_W + 0.25) / w;
  };
  if (touch && (even || realDpr > dprCap)) {
    try {
      Object.defineProperty(window, 'devicePixelRatio', { get: drawnDpr, configurable: true });
    } catch (e) { /* keeps the full size */ }
  }

  // A short buzz. Android: navigator.vibrate. An iPhone has no vibrate(), but a
  // switch-style checkbox ticks when it is toggled (iOS 17.4 and later), so a
  // hidden one is clicked: that only ticks from inside the finger's own event,
  // which is where the game asks (a tap's click is made in the lift).
  // n: 1 light, 2 two ticks, 3 three. felt: how many of them were just given
  // (a key's own tick, then its handler asking for more: only the rest follows).
  function buzz(n, felt) {
    n = Math.max(1, Math.min(3, n | 0));
    felt = Math.max(0, Math.min(n, felt | 0));
    try {
      if (navigator.vibrate) {
        navigator.vibrate(n === 1 ? 12 : (n === 2 ? [16, 50, 16] : [22, 50, 22, 50, 34]));
        return;
      }
      if (!touch) return;
      const tick = function () {
        const label = document.createElement('label');
        label.setAttribute('aria-hidden', 'true');
        label.style.display = 'none';
        const box = document.createElement('input');
        box.type = 'checkbox';
        box.setAttribute('switch', '');
        label.appendChild(box);
        document.head.appendChild(label);
        label.click();
        document.head.removeChild(label);
      };
      if (felt === 0) tick();
      for (let i = Math.max(1, felt); i < n; i++) setTimeout(tick, (i - felt + (felt > 0 ? 1 : 0)) * 110);
    } catch (e) { /* no buzz */ }
  }
  // A finger is not a mouse. The engine takes its mouse position from the browser's
  // "pointermove", and a real finger sends those too (a made-up TouchEvent does not,
  // which is how this got past the tests): so the engine's mouse followed the finger,
  // hovered whatever slid under it (a tooltip after every scroll, a highlight storm
  // during one) and stayed parked where the finger lifted. Pointer events that are
  // not a mouse's stop here, before the engine's listener (this script loads first).
  // The same listener counts fingers (see `fingers` below).
  ['pointermove', 'pointerdown', 'pointerup', 'pointercancel'].forEach(function (name) {
    window.addEventListener(name, function (e) {
      if (e.pointerType && e.pointerType !== 'mouse') {
        if (name === 'pointerdown') { fingers.ids[e.pointerId] = 1; fingers.seen = true; }
        if (name === 'pointerup' || name === 'pointercancel') { delete fingers.ids[e.pointerId]; fingers.upAt = Date.now(); }
        e.stopImmediatePropagation();
      }
    }, true);
  });

  // How many fingers are on the screen, as far as the page can tell. The game
  // follows one finger from its touchstart to its touchend; when a phone drops
  // the touchend (its keyboard moving the page under a finger can do that) the
  // game would hold a key down for ever. So the game asks here: `n` is what the
  // last touch event said, and a finger whose pointer went up a while ago with
  // no touch event since is taken as lifted.
  const fingers = { n: 0, at: 0, ids: {}, seen: false, upAt: 0 };
  ['touchstart', 'touchmove', 'touchend', 'touchcancel'].forEach(function (name) {
    window.addEventListener(name, function (e) {
      fingers.n = e.touches ? e.touches.length : 0;
      fingers.at = Date.now();
    }, true);
  });
  const noFingers = function () { fingers.n = 0; fingers.ids = {}; };
  window.addEventListener('blur', noFingers);
  window.addEventListener('pagehide', noFingers);
  document.addEventListener('visibilitychange', function () { if (document.hidden) noFingers(); });
  function fingerCount() {
    if (fingers.n > 0 && fingers.seen && Object.keys(fingers.ids).length === 0 &&
        fingers.upAt > fingers.at && Date.now() - fingers.upAt > 300) {
      return 0;
    }
    return fingers.n;
  }

  // On a phone, typing goes through #tt-type (ttKb below). The engine has a
  // hidden typing box of its own (div.ime): while one of the game's text boxes
  // has the cursor it takes the page's focus ten times a second, which pulls
  // the phone's keyboard away from the real field and pushes the page about.
  // web/shell.html keeps it switched off for a page with this class.
  if (touch) {
    try { document.documentElement.classList.add('tt-touch'); } catch (e) { /* older browsers */ }
  }

  // Inside a finger's lift (or a click) a phone lets the page open its file
  // chooser, the share sheet and the clipboard. The game makes a tap's click
  // inside the lift (ui/touch_scroll.gd), so what a key asks for can open at once.
  let gesture = false;
  ['touchend', 'click'].forEach(function (name) {
    window.addEventListener(name, function () {
      gesture = true;
      setTimeout(function () { gesture = false; }, 0);
    }, true);
  });
  function live() {
    if (!gesture) return false;
    try {
      if (navigator.userActivation && !navigator.userActivation.isActive) return false;
    } catch (e) { /* no such thing here: the lift itself counts */ }
    return true;
  }
  // Can the main pointer hover (a mouse)? A phone's cannot.
  const noHover = !!(window.matchMedia && window.matchMedia('(hover: none)').matches);

  const ios = /iPad|iPhone|iPod/.test(navigator.userAgent) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
  const standalone = !!(window.navigator.standalone || (window.matchMedia && window.matchMedia('(display-mode: standalone)').matches));
  window.ttApp = {
    touch: touch,
    ios: ios,
    standalone: standalone,
    noHover: noHover,
    // When this copy of the app was built (tools/build_web.py writes it into the page).
    build: String(window.ttBuild || ''),
    hash: function () { return String(window.location.hash || ''); },
    href: function () { return String(window.location.href || ''); },
    vibrate: function (ms) { try { if (navigator.vibrate) navigator.vibrate(ms); } catch (e) { /* not on iPhone */ } },
    buzz: buzz,
    // Fingers on the screen right now (see `fingers` above).
    fingers: fingerCount,
    // The screen's own pixels per page pixel, and whether the game draws them all.
    dpr: realDpr,
    sharp: sharp,
    // Even pixels (see above): on or off, the ratio the engine is told now, and the switch (the page reloads).
    even: even,
    drawn: drawnDpr,
    setEven: function (on) {
      try { window.localStorage.setItem('tt_even', on ? '1' : '0'); } catch (e) { /* no storage */ }
      setTimeout(function () { window.location.reload(); }, 900);
    },
    setSharp: function (on) {
      try { window.localStorage.setItem('tt_sharp', on ? '1' : '0'); } catch (e) { /* no storage */ }
      // A moment first: the game's last save is still on its way into the browser's storage.
      setTimeout(function () { window.location.reload(); }, 900);
    },
    // Keep the screen on while logging a workout (where the browser allows it).
    wake: function (on) {
      try {
        if (on && navigator.wakeLock && !window.ttWakeLock) {
          navigator.wakeLock.request('screen').then(function (l) { window.ttWakeLock = l; l.addEventListener('release', function () { window.ttWakeLock = null; }); }).catch(function () {});
        } else if (!on && window.ttWakeLock) {
          window.ttWakeLock.release();
          window.ttWakeLock = null;
        }
      } catch (e) { /* no wake lock */ }
    },
  };

  // --- typing on a phone ------------------------------------------------------------
  // The game's text boxes live inside the canvas, where a phone cannot type. When one
  // is TAPPED, the game calls want(): a real text field shows at the top of the screen.
  // iOS only opens its keyboard when a field is focused inside the finger's own event,
  // so the field is focused on the touchend of that same tap (`fresh`), and of no other:
  // a tap on a key or a photo while a box is active must not bring the keyboard up.
  // What is typed goes back to the game as it is typed (onChange), Done / return hands
  // it in (onSubmit), and the phone's own way of putting its keyboard away ends the
  // typing too (onClose). A tap anywhere else in the game ends it from the game's side
  // (release).
  // pick: the field's text is selected when it opens, so what is typed replaces it (a number box: a weight, reps;
  // 2026-12-03, the user: "when you click in a box to change weight or reps, have it automatically replace what's in
  // the box instead of adding to it"). Set by want() for a number box tapped anew, never for a box rebuilt under the
  // typing or a second tap on the same box (the player may be fixing one digit).
  const kb = { active: false, fresh: false, pick: false, onChange: null, onSubmit: null, onClose: null };
  window.ttKb = kb;
  let bar = null, input = null, done = null;

  function setup() {
    if (bar) return true;
    bar = document.getElementById('tt-type');
    input = document.getElementById('tt-input');
    done = document.getElementById('tt-done');
    if (!bar || !input || !done) { bar = null; return false; }
    input.addEventListener('input', function () { if (kb.active && kb.onChange) kb.onChange(input.value); });
    input.addEventListener('keydown', function (e) {
      if (e.key === 'Enter') { e.preventDefault(); finish(); }
    });
    // Keep the field focused while Done is pressed, then hand the text in.
    done.addEventListener('pointerdown', function (e) { e.preventDefault(); });
    done.addEventListener('click', function (e) { e.preventDefault(); finish(); });
    // The keyboard was put away by the phone (its own Done key, a swipe): typing is
    // over. Not when the whole page lost the focus (another app in front).
    input.addEventListener('blur', function () {
      if (!kb.active) return;
      setTimeout(function () {
        if (!kb.active || document.activeElement === input || !document.hasFocus()) return;
        const v = input.value;
        kb.release();
        if (kb.onClose) kb.onClose(v);
      }, 150);
    });
    // The engine gives its canvas the focus on every touch, which would take it (and
    // the keyboard) from the field: the keyboard went down and came back up with each
    // touch of the screen. While typing, the canvas leaves the focus where it is.
    const cv = document.getElementById('canvas');
    if (cv && !cv.ttFocus) {
      cv.ttFocus = cv.focus;
      cv.focus = function () {
        if (kb.active && document.activeElement === input) return undefined;
        return cv.ttFocus.apply(cv, arguments);
      };
    }
    return true;
  }

  function finish() {
    if (!kb.active) return;
    const v = input.value;
    kb.release();
    if (kb.onSubmit) kb.onSubmit(v);
  }

  // keep: the box was rebuilt under the typing (not a new tap): carry on as it is.
  kb.want = function (text, kind, hint, keep) {
    if (!setup()) return;
    const t = String(text || '');
    if (input.value !== t) input.value = t;
    input.placeholder = String(hint || 'Type here');
    const mode = kind === 'number' ? 'decimal' : 'text';
    if (input.inputMode !== mode) input.inputMode = mode;
    kb.active = true;
    if (!keep) kb.fresh = true;
    kb.pick = !keep && kind === 'number';
    bar.classList.add('on');
  };

  // A finger landed on the box that is being typed in: its lift opens the keyboard
  // again if the phone had put it away.
  kb.arm = function () { if (kb.active) kb.fresh = true; };

  kb.release = function () {
    if (!setup()) return;
    const was = kb.active;
    kb.active = false;
    kb.fresh = false;
    kb.pick = false;
    bar.classList.remove('on');
    if (document.activeElement === input) input.blur();
    // An iPhone can leave the page pushed up after its keyboard has gone.
    if (was) { try { window.scrollTo(0, 0); } catch (e) { /* stays */ } }
  };

  kb.focused = function () { return !!input && document.activeElement === input; };

  // The screen left to see while typing, in page pixels: where the typing bar ends (bar), the page's
  // height (h) and where the visible part ends (vis: above the keyboard, when the phone says so).
  kb.room = function () {
    setup();
    const vv = window.visualViewport;
    const b = bar && bar.classList.contains('on') ? bar.getBoundingClientRect().bottom : 0;
    return JSON.stringify({ bar: b, h: window.innerHeight, vis: vv ? vv.height + vv.offsetTop : window.innerHeight });
  };

  // On the window, as the event bubbles up: after the game's own listener on the
  // canvas, so the field keeps the focus (still inside the finger's event).
  let downAt = null;
  window.addEventListener('touchstart', function (e) {
    const t = e.changedTouches && e.changedTouches[0];
    downAt = t ? [t.clientX, t.clientY] : null;
  }, true);
  window.addEventListener('touchend', function (e) {
    if (!kb.active || !setup()) return;
    if (bar.contains(e.target)) return;
    // Only the lift of the tap that asked for it opens the keyboard.
    const fresh = kb.fresh;
    kb.fresh = false;
    if (!fresh) return;
    // A finger that moved was scrolling, not asking to type.
    const t = e.changedTouches && e.changedTouches[0];
    if (t && downAt && Math.hypot(t.clientX - downAt[0], t.clientY - downAt[1]) > 10) return;
    const had = document.activeElement === input;
    if (!had) input.focus();
    try {
      if (kb.pick) input.setSelectionRange(0, input.value.length);
      else if (!had) input.setSelectionRange(input.value.length, input.value.length);
    } catch (err) { /* number fields */ }
    kb.pick = false;
  }, false);

  // --- files ------------------------------------------------------------------------
  // A phone only lets a page open a file chooser or the share sheet inside a tap,
  // and the game's buttons are drawn in the canvas. So the game asks for it, and a
  // real button (#tt-act) shows at the bottom of the screen for the player to tap.
  //   pick(accept, label, cb): cb(name, base64) once a file is read ('' if none)
  //   save(name, mime, base64, label): the share sheet (iPhone) or a download
  // When the game asks inside a tap (live()), the thing opens at once and no button
  // is needed. For a file chooser the page cannot tell whether the phone opened it,
  // so the button shows as well (`soft`: it does not run by itself when the page has
  // no such bar). The button goes when the chooser answers, and with the next touch
  // of the game: the player has moved on.
  let actSoft = false;
  function actHide() {
    const bar = document.getElementById('tt-act');
    if (bar) bar.classList.remove('on');
    actSoft = false;
  }
  function actButton(label, run, soft) {
    const bar = document.getElementById('tt-act');
    const btn = document.getElementById('tt-act-go');
    const no = document.getElementById('tt-act-no');
    if (!bar || !btn || !no) { if (!soft) run(); return; }
    btn.textContent = label;
    bar.classList.add('on');
    actSoft = !!soft;
    btn.onclick = function () { actHide(); run(); };
    no.onclick = actHide;
  }
  window.addEventListener('touchstart', function (e) {
    const bar = document.getElementById('tt-act');
    if (bar && bar.classList.contains('on') && !bar.contains(e.target)) actHide();
  }, true);

  function download(name, blob) {
    const a = document.createElement('a');
    a.href = URL.createObjectURL(blob);
    a.download = name;
    document.body.appendChild(a);
    a.click();
    setTimeout(function () { URL.revokeObjectURL(a.href); a.remove(); }, 4000);
  }

  // copy(text, label): text to the clipboard, from a real button (a phone only
  // lets a page write the clipboard inside a tap).
  // `done` (optional) is called once the text really is on the clipboard.
  window.ttCopy = function (text, label, done) {
    const ok = function () { if (done) done(); };
    const ask = function () {
      actButton(label || 'Copy', function () {
        if (navigator.clipboard && navigator.clipboard.writeText) {
          navigator.clipboard.writeText(String(text)).then(ok, function () { window.prompt('Copy this:', String(text)); });
        } else {
          window.prompt('Copy this:', String(text));
        }
      });
    };
    if (live() && navigator.clipboard && navigator.clipboard.writeText) {
      navigator.clipboard.writeText(String(text)).then(ok, ask);
      return;
    }
    ask();
  };

  window.ttFile = {
    // What became of the file picked last, in words (Settings -> Phone app shows it).
    last: '',
    // With maxSide, a picture is shrunk to that many pixels on its longer side and
    // handed over as a JPEG: the browser turns a phone photo the right way up (the
    // game's own reader would not) and a 12 megapixel photo does not have to cross
    // into the game whole.
    // The picture picked last, read again no longer than maxSide (the game could not take the larger one: an
    // iPhone short of memory after a photo or two, 2026-11-28). False when there is none to read.
    again: function (maxSide, cb) {
      const file = window.ttFile._file;
      if (!file) return false;
      window.ttFile.read(file, maxSide, cb || window.ttFile._cb, function () {});
      return true;
    },
    // A picked file to the game: cb(name, base64, why). With maxSide a picture is drawn no longer than that
    // and handed over as a JPEG. Every decoded picture is let go as soon as it is drawn: an iPhone keeps a
    // decoded camera photo (about 48 MB) until it gets round to it, and the second and third photo in a row
    // could find no room (2026-11-28: "Can upload the first... then the other 2 'couldn't load image'").
    read: function (file, maxSide, cb, done) {
      const notes = [];
      const note = function (t) { notes.push(String(t).substring(0, 120)); };
      const about = function () {
        return (file.type || 'no type') + ', ' + Math.round((file.size || 0) / 1024) + ' KB';
      };
      const end = function (name, b64, why) {
        window.ttFile.last = (b64 ? 'ok' : 'failed') + ' · ' + about() + (maxSide ? ' · max ' + maxSide : '') + (notes.length ? ' · ' + notes.join('; ') : '');
        cb(name, b64, why || '');
        done();
      };
      const free = function (img) {
        if (!img) return;
        img.onload = null;
        img.onerror = null;
        try { img.removeAttribute('src'); img.src = ''; } catch (e) { /* nothing to let go */ }
      };
      // The file as it is, base64 (a file that is not a picture to shrink; or the last resort).
      const whole = function (check) {
        const r = new FileReader();
        r.onerror = function () { note('read failed'); end('', '', 'the phone would not hand the file over (' + about() + ')'); };
        r.onload = function () {
          const s = String(r.result || '');
          const b64 = s.substring(s.indexOf(',') + 1);
          if (check) {
            // Only what the game can open, and not a camera's full picture: that is too much for it.
            let head = '';
            try { head = atob(b64.substring(0, 24)); } catch (e) { head = ''; }
            const kind = head.indexOf('\xff\xd8') === 0 ? 'jpeg' : (head.indexOf('\x89PNG') === 0 ? 'png'
              : (head.indexOf('RIFF') === 0 ? 'webp' : (head.indexOf('ftyp') === 4 ? 'heic' : 'unknown')));
            note('raw ' + kind);
            if (kind === 'heic') { end('', '', 'the phone gave a HEIC photo this app cannot open (' + about() + ')'); return; }
            if (kind === 'unknown') { end('', '', 'that file is not a picture this app can open (' + about() + ')'); return; }
            if ((file.size || 0) > 6 * 1024 * 1024) { end('', '', 'the picture is too big to take as it is (' + about() + ')'); return; }
          }
          end(file.name, b64, '');
        };
        r.readAsDataURL(file);
      };
      if (!maxSide) { whole(false); return; }
      // Anything the browser can draw becomes a JPEG no longer than maxSide (then 1024, then 640, if the
      // phone has no room for the larger one). True when one was handed over.
      const shrink = function (src, w, h, how) {
        const sides = [maxSide, 1024, 640];
        for (let i = 0; i < sides.length; i++) {
          if (i > 0 && sides[i] >= sides[i - 1]) continue;
          let cv = null;
          try {
            if (!w || !h) { note(how + ': no size'); return false; }
            const k = Math.min(1, sides[i] / Math.max(w, h));
            cv = document.createElement('canvas');
            cv.width = Math.max(1, Math.round(w * k));
            cv.height = Math.max(1, Math.round(h * k));
            const g = cv.getContext('2d');
            if (!g) { note(how + ' ' + sides[i] + ': no canvas'); continue; }
            g.drawImage(src, 0, 0, cv.width, cv.height);
            const s = cv.toDataURL('image/jpeg', 0.9);
            if (s.indexOf('data:image/jpeg') === 0 && s.length > 400) {
              note(how + ' ' + w + 'x' + h + ' -> ' + sides[i]);
              cv.width = 1;
              cv.height = 1;
              end(file.name.replace(/\.[^.]*$/, '') + '.jpg', s.substring(s.indexOf(',') + 1), '');
              return true;
            }
            note(how + ' ' + sides[i] + ': empty picture');
          } catch (e) {
            note(how + ' ' + sides[i] + ': ' + e);
          } finally {
            // (a canvas's memory goes when it is made tiny, not when it is dropped)
            if (cv) { cv.width = 1; cv.height = 1; }
          }
        }
        return false;
      };
      // Three ways to get at the picture, in turn: an <img> from the file itself, an <img> from the file read
      // into a data: link (where the first is refused), and the browser's own decoder (at the size wanted).
      const viaBitmap = function () {
        if (typeof createImageBitmap !== 'function') { note('no bitmap'); whole(true); return; }
        let p = null;
        try { p = createImageBitmap(file, { resizeWidth: maxSide, resizeQuality: 'high' }); }
        catch (e) { try { p = createImageBitmap(file); } catch (e2) { p = null; note('bitmap: ' + e2); } }
        if (!p) { whole(true); return; }
        p.then(function (bm) {
          const ok = shrink(bm, bm.width, bm.height, 'bitmap');
          try { if (bm.close) bm.close(); } catch (e) { /* nothing to close */ }
          if (!ok) whole(true);
        }, function (e) { note('bitmap: ' + e); whole(true); });
      };
      const viaData = function () {
        const r = new FileReader();
        r.onerror = function () { note('data: read failed'); viaBitmap(); };
        r.onload = function () {
          const img = new Image();
          img.onload = function () {
            const ok = shrink(img, img.naturalWidth, img.naturalHeight, 'data img');
            free(img);
            if (!ok) viaBitmap();
          };
          img.onerror = function () { note('data img: not loaded'); free(img); viaBitmap(); };
          img.src = String(r.result || '');
        };
        r.readAsDataURL(file);
      };
      let url = '';
      try { url = URL.createObjectURL(file); } catch (e) { note('no link: ' + e); }
      if (!url) { viaData(); return; }
      const img = new Image();
      img.onload = function () {
        const ok = shrink(img, img.naturalWidth, img.naturalHeight, 'img');
        free(img);
        URL.revokeObjectURL(url);
        if (!ok) viaData();
      };
      img.onerror = function () { note('img: not loaded'); free(img); URL.revokeObjectURL(url); viaData(); };
      img.src = url;
    },
    pick: function (accept, label, cb, maxSide) {
      const open = function () {
        const f = document.createElement('input');
        f.type = 'file';
        f.accept = accept || '';
        f.style.display = 'none';
        document.body.appendChild(f);
        f.addEventListener('cancel', function () { actHide(); f.remove(); });
        f.addEventListener('change', function () {
          actHide();
          const file = f.files && f.files[0];
          if (!file) { cb('', '', ''); f.remove(); return; }
          // Kept, so the game can ask for the same picture again, smaller (ttFile.again).
          window.ttFile._file = file;
          window.ttFile._cb = cb;
          window.ttFile.read(file, maxSide, cb, function () { f.remove(); });
        });
        f.click();
      };
      if (live()) {
        // Inside the tap: the chooser opens now; the button is only a second way in.
        open();
        actButton(label || 'Choose a file', open, true);
        return;
      }
      actButton(label || 'Choose a file', open);
    },
    // cb (optional) is called once the player has tapped the button.
    save: function (name, mime, b64, label, cb) {
      const bin = atob(b64);
      const bytes = new Uint8Array(bin.length);
      for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
      const blob = new Blob([bytes], { type: mime });
      const file = (typeof File === 'function') ? new File([blob], name, { type: mime }) : null;
      const canShare = !!(file && navigator.canShare && navigator.canShare({ files: [file] }));
      const ask = function () {
        actButton(label || 'Save it', function () {
          if (cb) cb();
          if (canShare) {
            navigator.share({ files: [file] }).catch(function (e) {
              if (!e || e.name !== 'AbortError') download(name, blob);
            });
            return;
          }
          download(name, blob);
        });
      };
      if (live() && canShare) {
        // Inside the tap: the share sheet opens now. If the phone will not have it
        // from here, the button asks instead.
        navigator.share({ files: [file] }).then(function () { if (cb) cb(); }, function (e) {
          if (e && e.name === 'AbortError') { if (cb) cb(); return; }
          ask();
        });
        return;
      }
      ask();
    },
  };

  // --- offline, and updates --------------------------------------------------------------
  // sw.js keeps this build's files, so the app opens without a connection. A new build
  // comes with a new sw.js: the browser fetches it when the app starts (and, here, when
  // the app comes back to the front), keeps the new files and hands this page over to
  // them. What is on screen is still the old build: ttUpdate.ready() says so, and the
  // game offers a restart (app/web_update.gd). Nothing restarts by itself.
  const upd = { ready: false, had: false, asked: Date.now() };
  const swOk = 'serviceWorker' in navigator && (location.protocol === 'https:' || location.hostname === 'localhost');
  function swCheck() {
    if (!swOk) return;
    upd.asked = Date.now();
    try {
      navigator.serviceWorker.getRegistration().then(function (r) {
        if (r) r.update().catch(function () { /* no connection */ });
      }).catch(function () { /* no worker */ });
    } catch (e) { /* no service worker here */ }
  }
  if (swOk) {
    try {
      upd.had = !!navigator.serviceWorker.controller;
      navigator.serviceWorker.addEventListener('controllerchange', function () {
        // The first worker ever is the app being kept for offline use; one that takes
        // over from another is a new build.
        if (upd.had) upd.ready = true;
        upd.had = true;
      });
      // Back at the front after a while: is there a newer build? (A Home Screen app can
      // stay open for days, and the browser only asks when a page is loaded.)
      document.addEventListener('visibilitychange', function () {
        if (!document.hidden && Date.now() - upd.asked > 10 * 60 * 1000) swCheck();
      });
    } catch (e) { /* the app works without it */ }
    window.addEventListener('load', function () {
      navigator.serviceWorker.register('sw.js').catch(function () { /* still works online */ });
    });
  }
  window.ttUpdate = {
    can: swOk,
    ready: function () { return upd.ready; },
    check: swCheck,
    // A moment first: the game's last save is still on its way into the browser's storage.
    restart: function () { setTimeout(function () { window.location.reload(); }, 900); },
  };
  // --- the ghost camera (2026-11-30) ----------------------------------------------
  // The user: "Is there any way to help lining them up in future. Like little key
  // points or something when taking the picture... I'm struggling to get them to
  // look the same". A live camera in a 3:4 frame (the shape every progress photo is
  // kept in) with the reference photo faint over it, two rings where the reference's
  // body points are, a line down the middle and lines through the rings. The player
  // stands so the body sits on the faint one, then takes the picture (now, or after
  // 3 or 10 seconds). The picture is cut to 3:4 as the frame shows it and comes back
  // like a picked file: cb(name, base64 JPEG, why). "Library" closes it and opens the
  // file chooser instead (still inside the tap).
  //   ttCam.can(): is there a camera to ask for at all
  //   ttCam.open(json, cb): json = {title, ghost (base64 JPEG or ''), align {x, y, zoom,
  //     rot} of the ghost, points [[x, y], [x, y]] (shares of the frame), words [two
  //     short names], maxSide, accept, label}
  const cam = { el: null, stream: null, facing: 'environment', ghost: 0.35, timer: 0, cb: null, opts: null, count: null, busy: false };
  const GHOSTS = [0.35, 0.55, 0.2, 0];
  const TIMERS = [0, 3, 10];

  function camStop() {
    if (cam.stream) {
      try { cam.stream.getTracks().forEach(function (t) { t.stop(); }); } catch (e) { /* gone */ }
    }
    cam.stream = null;
  }

  function camClose(name, b64, why) {
    camStop();
    if (cam.count) { clearInterval(cam.count); cam.count = null; }
    if (cam.el) { cam.el.remove(); cam.el = null; }
    if (cam.resize) { window.removeEventListener('resize', cam.resize); cam.resize = null; }
    const cb = cam.cb;
    cam.cb = null;
    cam.busy = false;
    if (cb) cb(name || '', b64 || '', why || '');
  }

  function camStyle() {
    if (document.getElementById('tt-cam-style')) return;
    const s = document.createElement('style');
    s.id = 'tt-cam-style';
    s.textContent = [
      '#tt-cam{position:fixed;inset:0;z-index:20;background:#120c09;display:flex;flex-direction:column;align-items:center;',
      'font-family:-apple-system,system-ui,"Segoe UI",Roboto,sans-serif;color:#fff6ea;touch-action:manipulation;',
      'padding:calc(env(safe-area-inset-top) + 6px) 0 calc(env(safe-area-inset-bottom) + 8px) 0;box-sizing:border-box;-webkit-user-select:none;user-select:none}',
      '#tt-cam .top{width:100%;display:flex;align-items:center;gap:8px;padding:4px 12px 8px;box-sizing:border-box}',
      '#tt-cam .top b{flex:1;font-size:17px}',
      '#tt-cam .box{position:relative;overflow:hidden;background:#2b1a12;border:2px solid #6b4a2f;border-radius:6px;flex:none}',
      '#tt-cam video,#tt-cam img.g{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}',
      '#tt-cam img.g{pointer-events:none;transform-origin:50% 50%}',
      '#tt-cam svg{position:absolute;inset:0;width:100%;height:100%;pointer-events:none}',
      '#tt-cam .say{min-height:20px;font-size:14px;text-align:center;padding:8px 14px 0;line-height:1.3;max-width:520px}',
      '#tt-cam .row{display:flex;gap:10px;align-items:center;justify-content:center;width:100%;padding:8px 12px 0;box-sizing:border-box}',
      '#tt-cam button{font:inherit;font-size:15px;font-weight:700;color:#fff6ea;background:#5a3b26;border:2px solid #1c120c;border-radius:8px;padding:10px 12px;min-width:64px}',
      '#tt-cam button.on{background:#2f7d4a}',
      '#tt-cam button.shot{width:74px;height:74px;border-radius:50%;background:#fff6ea;border:5px solid #5a3b26;padding:0;min-width:0}',
      '#tt-cam button.shot:active{background:#ffc23d}',
      '#tt-cam .num{position:absolute;inset:0;display:flex;align-items:center;justify-content:center;font-size:120px;font-weight:800;',
      'color:#fff6ea;text-shadow:0 4px 0 #1c120c;pointer-events:none}',
      '#tt-cam .flash{position:absolute;inset:0;background:#fff;opacity:0;pointer-events:none;transition:opacity .25s}',
    ].join('');
    document.head.appendChild(s);
  }

  function camBox(el) {
    // The biggest 3:4 box that fits over the keys.
    const room = (window.innerHeight || 700) - 250;
    let w = Math.min((window.innerWidth || 400) - 16, 560);
    if (w * 4 / 3 > room) w = Math.max(180, room * 3 / 4);
    const box = el.querySelector('.box');
    box.style.width = Math.round(w) + 'px';
    box.style.height = Math.round(w * 4 / 3) + 'px';
  }

  function camGuides(o) {
    // Drawn in a 300 x 400 box: a line down the middle, lines through the points, a ring on each with its name.
    const p = o.points || [];
    let s = '<svg viewBox="0 0 300 400" preserveAspectRatio="none" xmlns="http://www.w3.org/2000/svg">';
    s += '<line x1="150" y1="0" x2="150" y2="400" stroke="#fff6ea" stroke-opacity=".45" stroke-width="1" stroke-dasharray="4 4"/>';
    for (let i = 0; i < p.length && i < 2; i++) {
      const x = Math.max(0, Math.min(1, +p[i][0])) * 300;
      const y = Math.max(0, Math.min(1, +p[i][1])) * 400;
      const name = (o.words && o.words[i]) ? String(o.words[i]) : '';
      s += '<line x1="0" y1="' + y + '" x2="300" y2="' + y + '" stroke="#7dffa6" stroke-opacity=".55" stroke-width="1"/>';
      s += '<circle cx="' + x + '" cy="' + y + '" r="9" fill="none" stroke="#1c120c" stroke-width="4"/>';
      s += '<circle cx="' + x + '" cy="' + y + '" r="9" fill="none" stroke="#7dffa6" stroke-width="2"/>';
      if (name) {
        const tx = x > 200 ? x - 14 : x + 14;
        const anchor = x > 200 ? 'end' : 'start';
        s += '<text x="' + tx + '" y="' + (y + 4) + '" font-size="12" font-weight="700" fill="#7dffa6" stroke="#1c120c" stroke-width="3" paint-order="stroke" text-anchor="' + anchor + '">' + name.replace(/[<>&"]/g, '') + '</text>';
      }
    }
    return s + '</svg>';
  }

  function camStart() {
    camStop();
    const el = cam.el;
    if (!el) return;
    const say = el.querySelector('.say');
    const v = el.querySelector('video');
    v.style.transform = cam.facing === 'user' ? 'scaleX(-1)' : '';
    if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) {
      say.textContent = 'This browser has no camera for the app. Use Library, or your camera app.';
      return;
    }
    say.textContent = 'Starting the camera…';
    navigator.mediaDevices.getUserMedia({ audio: false, video: { facingMode: { ideal: cam.facing }, width: { ideal: 1920 }, height: { ideal: 1920 } } }).then(function (s) {
      if (!cam.el) { s.getTracks().forEach(function (t) { t.stop(); }); return; }
      cam.stream = s;
      v.srcObject = s;
      const p = v.play();
      if (p && p.catch) p.catch(function () { /* it plays once shown */ });
      say.textContent = cam.opts.hint || 'Line your body up with the faint photo, then take it.';
    }).catch(function (e) {
      const n = e && e.name ? e.name : '';
      say.textContent = (n === 'NotAllowedError' || n === 'SecurityError')
        ? 'The camera is not allowed for the app. Allow it in Settings, or use Library.'
        : 'Could not start the camera (' + (n || 'error') + '). Use Library, or your camera app.';
    });
  }

  function camSnap() {
    const el = cam.el;
    if (!el || cam.busy) return;
    const v = el.querySelector('video');
    const vw = v.videoWidth;
    const vh = v.videoHeight;
    if (!vw || !vh) { el.querySelector('.say').textContent = 'The camera is not ready yet.'; return; }
    cam.busy = true;
    // What the frame shows: the middle of the picture, 3:4 (object-fit: cover).
    let sw = vw;
    let sh = vh;
    if (vw / vh > 0.75) sw = vh * 0.75; else sh = vw / 0.75;
    const sx = (vw - sw) / 2;
    const sy = (vh - sh) / 2;
    const max = cam.opts.maxSide || 1280;
    const H = Math.round(Math.min(max, sh));
    const W = Math.round(H * 0.75);
    const c = document.createElement('canvas');
    c.width = W;
    c.height = H;
    const g = c.getContext('2d');
    if (cam.facing === 'user') { g.translate(W, 0); g.scale(-1, 1); }
    g.drawImage(v, sx, sy, sw, sh, 0, 0, W, H);
    const f = el.querySelector('.flash');
    f.style.opacity = '0.9';
    setTimeout(function () { if (f) f.style.opacity = '0'; }, 60);
    let url = '';
    try { url = c.toDataURL('image/jpeg', 0.9); } catch (e) { url = ''; }
    c.width = 1;
    c.height = 1;
    const b64 = url.indexOf(',') > 0 ? url.split(',')[1] : '';
    try {
      window.ttFile.last = (b64 ? 'ok' : 'failed') + ' · camera ' + vw + 'x' + vh + ' · ' + W + 'x' + H;
      // (not a file: "again" must not read an older picked file instead)
      window.ttFile._file = null;
    } catch (e) { /* no note */ }
    setTimeout(function () { camClose(b64 ? 'camera.jpg' : '', b64, b64 ? '' : 'the camera picture could not be made'); }, 220);
  }

  function camBeep(hi) {
    try {
      const A = window.AudioContext || window.webkitAudioContext;
      if (!A) return;
      cam.ac = cam.ac || new A();
      const o = cam.ac.createOscillator();
      const gn = cam.ac.createGain();
      o.frequency.value = hi ? 1320 : 880;
      gn.gain.setValueAtTime(0.18, cam.ac.currentTime);
      gn.gain.exponentialRampToValueAtTime(0.001, cam.ac.currentTime + 0.12);
      o.connect(gn); gn.connect(cam.ac.destination);
      o.start(); o.stop(cam.ac.currentTime + 0.13);
    } catch (e) { /* silent */ }
  }

  function camShoot() {
    const el = cam.el;
    if (!el || cam.count || cam.busy) return;
    if (!cam.timer) { camSnap(); return; }
    let n = cam.timer;
    const num = el.querySelector('.num');
    num.textContent = n;
    camBeep(false);
    cam.count = setInterval(function () {
      n -= 1;
      if (n <= 0) {
        clearInterval(cam.count);
        cam.count = null;
        num.textContent = '';
        camBeep(true);
        camSnap();
        return;
      }
      num.textContent = n;
      camBeep(false);
    }, 1000);
  }

  window.ttCam = {
    can: function () { return !!(navigator.mediaDevices && navigator.mediaDevices.getUserMedia); },
    close: function () { camClose('', '', ''); },
    open: function (json, cb) {
      if (cam.el) camClose('', '', '');
      let o = {};
      try { o = JSON.parse(json || '{}'); } catch (e) { o = {}; }
      cam.opts = o;
      cam.cb = cb;
      cam.busy = false;
      camStyle();
      const el = document.createElement('div');
      el.id = 'tt-cam';
      el.innerHTML = '<div class="top"><b></b><button type="button" class="x">Close</button></div>' +
        '<div class="box"><video playsinline muted autoplay></video><img class="g" alt=""><div class="guide"></div><div class="num"></div><div class="flash"></div></div>' +
        '<div class="say"></div>' +
        '<div class="row"><button type="button" class="gh"></button><button type="button" class="shot" aria-label="Take the picture"></button><button type="button" class="tm"></button></div>' +
        '<div class="row"><button type="button" class="fl">Flip camera</button><button type="button" class="lib">Library</button></div>';
      document.body.appendChild(el);
      cam.el = el;
      el.querySelector('.top b').textContent = o.title || 'Progress photo';
      const img = el.querySelector('img.g');
      if (o.ghost) {
        img.src = 'data:image/jpeg;base64,' + o.ghost;
        const a = o.align || {};
        img.style.transform = 'rotate(' + (+a.rot || 0) + 'deg) translate(' + ((+a.x || 0) * 100) + '%,' + ((+a.y || 0) * 100) + '%) scale(' + (+a.zoom || 1) + ')';
      } else {
        img.style.display = 'none';
      }
      el.querySelector('.guide').innerHTML = camGuides(o);
      const gh = el.querySelector('.gh');
      const showGhost = function () {
        img.style.opacity = String(cam.ghost);
        gh.textContent = cam.ghost > 0 ? 'Ghost ' + Math.round(cam.ghost * 100) + '%' : 'Ghost off';
        gh.className = 'gh' + (cam.ghost > 0 ? ' on' : '');
      };
      if (!o.ghost) gh.style.visibility = 'hidden';
      showGhost();
      gh.onclick = function () { cam.ghost = GHOSTS[(GHOSTS.indexOf(cam.ghost) + 1) % GHOSTS.length]; showGhost(); };
      const tm = el.querySelector('.tm');
      const showTimer = function () { tm.textContent = cam.timer ? 'Timer ' + cam.timer + 's' : 'Timer off'; tm.className = 'tm' + (cam.timer ? ' on' : ''); };
      showTimer();
      tm.onclick = function () { cam.timer = TIMERS[(TIMERS.indexOf(cam.timer) + 1) % TIMERS.length]; showTimer(); };
      el.querySelector('.shot').onclick = camShoot;
      el.querySelector('.fl').onclick = function () { cam.facing = cam.facing === 'user' ? 'environment' : 'user'; camStart(); };
      el.querySelector('.x').onclick = function () { camClose('', '', ''); };
      el.querySelector('.lib').onclick = function () {
        // Still inside this tap: the chooser opens now. Its answer goes where the camera's would have.
        const back = cam.cb;
        cam.cb = null;
        camClose('', '', '');
        window.ttFile.pick(o.accept || 'image/*', o.label || 'Choose a photo', back, o.maxSide || 1280);
      };
      camBox(el);
      cam.resize = function () { if (cam.el) camBox(cam.el); };
      window.addEventListener('resize', cam.resize);
      camStart();
      return true;
    },
  };
  document.addEventListener('visibilitychange', function () {
    // The app sent to the back: the camera is let go; back at the front, it starts again.
    if (!cam.el) return;
    if (document.hidden) camStop(); else camStart();
  });
}());
