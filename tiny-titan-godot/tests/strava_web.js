// The phone build's Strava sign-in, tried in a hidden Edge driven over its DevTools port (no window; the
// built-in browser cannot do this when its pane is hidden or the screen is asleep: its pages do not animate,
// so the game's timers stand still and nothing is written to the browser's storage). Windows, Node 22+.
// Before it:  python tools/build_web.py;  serve build/web on http://127.0.0.1:8765;
//             node tests/strava_stub.js 8798  and POST it some activities (/control {"set": [...]}), 40 runs.
//   node tests/strava_web.js <an empty scratch folder for the browser's profile> <a demo save .json> <a folder for pictures>
// It prints CHECK lines. Afterwards stop every msedge.exe whose command line holds the profile folder, and
// only those.
const { spawn } = require('child_process');
const fs = require('fs');
const [profile, demoPath, shots] = process.argv.slice(2);
const PORT = 9347;
const APP = 'http://127.0.0.1:8765/index.html';
const STUB = 'http://127.0.0.1:8798';
const edge = spawn('C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe', ['--headless=new', '--remote-debugging-port=' + PORT, '--user-data-dir=' + profile,
  '--window-size=402,874', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--no-first-run', '--disable-extensions', '--mute-audio', 'about:blank'], { stdio: 'ignore' });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
let ws, seq = 0;
const waiting = new Map();
function send(method, params) {
  return new Promise((res, rej) => { const id = ++seq; waiting.set(id, { res, rej }); ws.send(JSON.stringify({ id, method, params: params || {} })); });
}
async function ev(expr) {
  const r = await send('Runtime.evaluate', { expression: expr, awaitPromise: true, returnByValue: true });
  if (r.exceptionDetails) return 'EXC ' + JSON.stringify(r.exceptionDetails.exception && r.exceptionDetails.exception.description);
  return r.result.value;
}
const gd = (e) => ev('(function(){ if (!window.ttEval) return "no ttEval"; window.ttEval(' + JSON.stringify(e) + '); return String(window.ttOut); })()');
async function shot(name) {
  const r = await send('Page.captureScreenshot', { format: 'png' });
  fs.writeFileSync(shots + '/' + name + '.png', Buffer.from(r.data, 'base64'));
}
async function waitFor(fn, secs) {
  const until = Date.now() + secs * 1000;
  while (Date.now() < until) { if (await fn()) return true; await sleep(300); }
  return false;
}
const out = [];
const check = (ok, what) => { out.push((ok ? 'CHECK ok    ' : 'CHECK FAIL  ') + what); console.log(out[out.length - 1]); };
(async () => {
  let target = null;
  for (let i = 0; i < 60 && !target; i++) {
    await sleep(250);
    try { const list = await (await fetch('http://127.0.0.1:' + PORT + '/json')).json(); target = list.find((t) => t.type === 'page'); } catch (e) { /* not up yet */ }
  }
  if (!target) { console.log('no browser'); edge.kill(); process.exit(1); }
  ws = new WebSocket(target.webSocketDebuggerUrl);
  ws.onmessage = (m) => { const d = JSON.parse(m.data); if (d.id && waiting.has(d.id)) { const w = waiting.get(d.id); waiting.delete(d.id); d.error ? w.rej(new Error(d.error.message)) : w.res(d.result); } };
  await new Promise((r) => { ws.onopen = r; });
  await send('Page.enable');
  // (the stand-in counts every read and never forgets: start its allowance afresh, and without the run a first try added)
  await fetch(STUB + '/control', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ usage: [0, 0], drop: [6000000900] }) });
  await send('Emulation.setDeviceMetricsOverride', { width: 402, height: 874, deviceScaleFactor: 2, mobile: true });
  await send('Emulation.setTouchEmulationEnabled', { enabled: true });
  // (the page takes its loading screen away once the game runs)
  const started = '!!(window.ttApp && !document.getElementById("status"))';
  const boot = async (url) => {
    await send('Page.navigate', { url });
    await sleep(600);
    return waitFor(async () => (await ev(started)) === true, 60);
  };
  check(await boot(APP + '?debug=1&v=a'), 'the phone build starts in the hidden browser');
  const f1 = Number(await gd('get_tree().get_frame()'));
  await sleep(1000);
  const f2 = Number(await gd('get_tree().get_frame()'));
  check(f2 > f1 + 5, 'the game runs frames here (' + f1 + ' -> ' + f2 + ')');
  // a demo hero
  await ev('window.ttIn = ' + JSON.stringify(fs.readFileSync(demoPath, 'utf8')) + '; 1');
  await gd('debug_do("load", "")');
  await sleep(1200);
  const sessions0 = Number(await gd('App.sessions().size()'));
  check(sessions0 > 0, 'a demo hero is loaded (' + sessions0 + ' sessions)');
  await gd('App.update_settings({"distanceUnit": "mi"})');
  // the card and the sheet by finger-free presses
  await gd('App.go("run", "stats")');
  await sleep(900);
  await shot('web_1_run_stats');
  check((await gd('App.strava.callback_domain()')) === '127.0.0.1' && (await gd('App.strava.redirect()')) === APP, 'the link to come back to is this page; its host is the callback domain');
  await gd('App.strava.use_base("' + STUB + '", true)');
  check((await gd('App.strava.set_keys("54321", "' + 's'.repeat(40) + '")')) === 'true', 'the keys go in');
  await gd('debug_do("key", "strava_open")');
  await sleep(900);
  await shot('web_2_sheet_keys');
  // sign in: the page itself goes to Strava's page and comes back
  check((await gd('App.strava.sign_in()')) === 'true', 'Connect starts the sign-in');
  await sleep(2500);
  const back = await waitFor(async () => (await ev('location.href')) === APP && (await ev(started)) === true, 60);
  check(back, 'Strava\'s page came back to the app, and the link is clean (' + (await ev('location.href')) + ')');
  check((await ev('!document.getElementById("tt-strava") && !localStorage.getItem("tt_strava_state")')) === true, 'the code was taken by this page (no copy screen)');
  await sleep(6000);
  await shot('web_3_back_connected');
  // look inside (a page with ?debug=1)
  check(await boot(APP + '?debug=1&v=b'), 'the app opens again');
  await sleep(4000);
  check((await gd('App.strava.is_on()')) === 'true', 'it is signed in after the page came back (the keys were kept through the page load)');
  check((await gd('App.strava.athlete()')) === 'Robin T.', 'as the made-up runner');
  await waitFor(async () => (await gd('App.strava.busy')) === 'false', 20);
  const found = await gd('App.strava.found.add.size()');
  check(found === '40', 'the runs of before are listed: ' + found + ' to bring in (' + (await gd('App.strava.status_text()')) + ' / ' + (await gd('App.strava.error')) + ')');
  await gd('App.go("run", "stats")');
  await sleep(700);
  await gd('debug_do("key", "strava_open")');
  await sleep(900);
  await shot('web_4_found');
  const res = await gd('App.strava.take_found().get("added", -1)');
  check(res === '40', 'Bring in adds 40 runs (' + res + ')');
  const runs = await gd('App.strava.runs_in_log()');
  await waitFor(async () => (await gd('App.strava.details_left()')) === '0', 40);
  check((await gd('App.strava.details_left()')) === '0', 'their best efforts are read from the browser (a request with the token in its header)');
  await sleep(600);
  await gd('App.go("run", "stats")');
  await sleep(1200);
  await shot('web_5_after');
  // a new run comes in by itself after a reload (the check a moment after start)
  const today = new Date(Date.now() - new Date().getTimezoneOffset() * 60000).toISOString().slice(0, 10);
  const fresh = { id: 6000000900, name: 'Before work', type: 'Run', sport_type: 'Run', start_date: today + 'T11:20:00Z', start_date_local: today + 'T06:20:00Z', distance: 6437.4, moving_time: 2130, elapsed_time: 2200, total_elevation_gain: 40.2, has_heartrate: true, average_heartrate: 151, average_cadence: 84,
    best_efforts: [{ name: '1 mile', distance: 1609, elapsed_time: 511 }, { name: '5K', distance: 5000, elapsed_time: 1630 }] };
  await fetch(STUB + '/control', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ add: [fresh] }) });
  await sleep(1500);
  check(await boot(APP + '?debug=1&v=c'), 'the app is opened again later');
  const came = await waitFor(async () => (await gd('App.session_by_id("strava_6000000900") != null')) === 'true', 25);
  check(came, 'a run uploaded meanwhile comes in by itself a moment after start');
  check((await gd('App.held_results.size()')) === '1', 'its results wait behind the Hero tab\'s notice');
  await sleep(1500);
  await shot('web_6_new_run_notice');
  // the code that arrives where no sign-in began: shown to copy
  await send('Page.navigate', { url: APP + '?state=tt42&code=abcdefabcdef1234567890&scope=read' });
  await sleep(2500);
  check((await ev('!!document.getElementById("tt-strava") && document.getElementById("tt-strava-code").value')) === 'abcdefabcdef1234567890' && (await ev('location.href')) === APP, 'a code that arrives where no sign-in began is shown to copy');
  await shot('web_7_copy_code');
  console.log('RUNS ' + runs + ' FAILS ' + out.filter((l) => l.includes('FAIL')).length);
  try { await send('Browser.close'); } catch (e) { /* closing */ }
  await sleep(500);
  edge.kill();
  process.exit(0);
})().catch((e) => { console.log('ERROR ' + e.message); edge.kill(); process.exit(1); });
