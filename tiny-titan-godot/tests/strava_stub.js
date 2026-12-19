// A stand-in for Strava, for tests/strava_test.gd and tests/shots/strava.gd: the sign-in and the activities
// of a made-up runner. Nothing here talks to the real Strava.
//   node strava_stub.js <port>
// Keys it accepts: client id 54321, client secret "s" forty times, the one-time code "goodcode1234567890".
//   GET  /oauth/authorize?redirect_uri=R&state=S   -> 302 to R?state=S&code=goodcode1234567890&scope=...
//   POST /oauth/token (a form)                      -> tokens (authorization_code, refresh_token)
//   POST /oauth/deauthorize
//   GET  /api/v3/athlete/activities?per_page&page&after   (Authorization: Bearer <token>)
//   GET  /api/v3/activities/<id>                    -> the activity with its best efforts
// For the test:
//   POST /control  {"set": [activities]} | {"add": [activities]} | {"drop": [ids]} | {"tight": n} (answer 429 after n more
//                  detail reads; -1 = never) | {"usage": [short, day]} | {"expire": true} (tokens stop working)
//   GET  /log      every request so far [{method, url, auth}];  /quit  stop.
const http = require('http');

const port = Number(process.argv[2] || 8798);
const ID = '54321';
const SECRET = 's'.repeat(40);
const CODE = 'goodcode1234567890';
let acts = [];
let tokens = { acc1: true };
let refresh = 'ref1';
let issued = 1;
let tight = -1;
let usage = [0, 0];
const seen = [];

function epoch(a) { return Math.floor(Date.parse(a.start_date) / 1000); }

function summary(a) {
  const s = Object.assign({}, a);
  delete s.best_efforts;
  return s;
}

function form(body) {
  const out = {};
  for (const part of String(body).split('&')) {
    const k = part.indexOf('=');
    if (k > 0) out[decodeURIComponent(part.slice(0, k))] = decodeURIComponent(part.slice(k + 1).replace(/\+/g, ' '));
  }
  return out;
}

http.createServer((req, res) => {
  const chunks = [];
  req.on('data', (c) => chunks.push(c));
  req.on('end', () => {
    const body = Buffer.concat(chunks).toString('utf8');
    const url = new URL(req.url, 'http://127.0.0.1');
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.setHeader('Access-Control-Allow-Methods', 'GET, POST, PUT, DELETE');
    res.setHeader('Access-Control-Allow-Headers', 'authorization, content-type');
    res.setHeader('Access-Control-Expose-Headers', 'X-ReadRateLimit-Limit, X-ReadRateLimit-Usage, X-RateLimit-Limit, X-RateLimit-Usage');
    if (req.method === 'OPTIONS') { res.statusCode = 204; res.end(); return; }
    const json = (code, obj) => { res.statusCode = code; res.setHeader('Content-Type', 'application/json; charset=utf-8'); res.end(JSON.stringify(obj)); };
    const path = url.pathname;
    if (path === '/log') { json(200, seen); return; }
    if (path === '/quit') { json(200, {}); process.exit(0); }
    if (path === '/control' && req.method === 'POST') {
      let c = {};
      try { c = JSON.parse(body); } catch (e) { /* nothing */ }
      if (Array.isArray(c.set)) acts = c.set.slice();
      if (Array.isArray(c.add)) acts = acts.concat(c.add);
      if (Array.isArray(c.drop)) acts = acts.filter((a) => !c.drop.map(String).includes(String(a.id)));
      if (typeof c.tight === 'number') tight = c.tight;
      if (Array.isArray(c.usage)) usage = c.usage.slice();
      if (c.expire) tokens = {};
      json(200, { n: acts.length });
      return;
    }
    const auth = String(req.headers.authorization || '');
    seen.push({ method: req.method, url: req.url, auth: auth ? 'Bearer' : '' });
    if (path === '/oauth/authorize') {
      const back = url.searchParams.get('redirect_uri') || '';
      const state = url.searchParams.get('state') || '';
      if (url.searchParams.get('client_id') !== ID || !back) { json(400, { message: 'Bad Request' }); return; }
      res.statusCode = 302;
      res.setHeader('Location', back + (back.includes('?') ? '&' : '?') + 'state=' + encodeURIComponent(state) + '&code=' + CODE + '&scope=read,activity:read_all');
      res.end();
      return;
    }
    if (path === '/oauth/token' && req.method === 'POST') {
      const f = form(body);
      if (f.client_id !== ID || f.client_secret !== SECRET) { json(401, { message: 'Authorization Error', errors: [{ resource: 'Application', field: '', code: 'invalid' }] }); return; }
      if (f.grant_type === 'authorization_code' && f.code === CODE) {
        issued += 1;
        const acc = 'acc' + issued;
        tokens[acc] = true;
        json(200, { token_type: 'Bearer', access_token: acc, refresh_token: refresh, expires_at: Math.floor(Date.now() / 1000) + 21600, expires_in: 21600, athlete: { id: 7, firstname: 'Robin', lastname: 'Tester' } });
        return;
      }
      if (f.grant_type === 'refresh_token' && f.refresh_token === refresh) {
        issued += 1;
        const acc = 'acc' + issued;
        tokens[acc] = true;
        refresh = 'ref' + issued;
        json(200, { token_type: 'Bearer', access_token: acc, refresh_token: refresh, expires_at: Math.floor(Date.now() / 1000) + 21600, expires_in: 21600 });
        return;
      }
      json(400, { message: 'Bad Request', errors: [{ resource: 'AuthorizationCode', field: 'code', code: 'invalid' }] });
      return;
    }
    if (path === '/oauth/deauthorize' && req.method === 'POST') { tokens = {}; json(200, {}); return; }
    if (path.startsWith('/api/v3/')) {
      const tok = auth.replace(/^Bearer\s+/i, '');
      if (!tokens[tok]) { json(401, { message: 'Authorization Error', errors: [{ resource: 'Athlete', field: 'access_token', code: 'invalid' }] }); return; }
      usage[0] += 1; usage[1] += 1;
      res.setHeader('X-ReadRateLimit-Limit', '100,1000');
      res.setHeader('X-ReadRateLimit-Usage', usage.join(','));
      if (path === '/api/v3/athlete/activities') {
        const per = Math.max(1, Math.min(200, Number(url.searchParams.get('per_page') || 30)));
        const page = Math.max(1, Number(url.searchParams.get('page') || 1));
        const after = Number(url.searchParams.get('after') || 0);
        let list = acts.filter((a) => epoch(a) > after);
        // Strava: the newest first, or the oldest first when `after` is given.
        list.sort((a, b) => (after ? epoch(a) - epoch(b) : epoch(b) - epoch(a)));
        json(200, list.slice((page - 1) * per, page * per).map(summary));
        return;
      }
      const m = path.match(/^\/api\/v3\/activities\/(\d+)$/);
      if (m) {
        if (tight === 0) { json(429, { message: 'Rate Limit Exceeded', errors: [{ resource: 'Application', field: 'read rate limit', code: 'exceeded' }] }); return; }
        if (tight > 0) tight -= 1;
        const a = acts.find((x) => String(x.id) === m[1]);
        if (!a) { json(404, { message: 'Record Not Found' }); return; }
        json(200, a);
        return;
      }
    }
    json(404, { message: 'Not Found' });
  });
}).listen(port, '127.0.0.1');
