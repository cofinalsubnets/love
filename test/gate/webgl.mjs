// test/gate/webgl.mjs -- the browser's lane: index.html's machine in a headless browser, booted
// into test/gate/webgl.l, its serial line read off the page's console (machine.js's ?log): chromium
// through the devtools protocol, firefox through webdriver bidi. the tree is served here with the
// headers that isolate a page, so the machine has its shared memory; chromium draws webgl in
// software (swiftshader), which is what a box without a gpu offers and what the law's tolerance was
// laid for; WEBGL_ANGLE=vulkan draws on the box's gpu instead. firefox makes no gl context without
// a display, so it is given an Xvfb of its own where it has none, and draws in mesa's software.
// passes on `gpu: drawn` and `gpu: ok`, fails on FAILED, a fault, or the time running out.
//   usage: node test/gate/webgl.mjs ROOT WASM IMAGE PROFILE [BROWSER] [SECONDS] [LAW]
//          WASM and IMAGE as paths under ROOT; PROFILE a directory the browser may keep, emptied
//          first; BROWSER chromium's or firefox's path, told apart by its name
import { createServer } from 'node:http';
import { spawn } from 'node:child_process';
import { readFileSync, existsSync, rmSync, mkdirSync, statSync, writeFileSync } from 'node:fs';
import { resolve, relative, extname, sep } from 'node:path';

const [root0, wasm, image, prof, chrome = 'chromium', secs = '900', law = '-l /love/test/gate/webgl.l'] = process.argv.slice(2);
if (!prof) { console.error('usage: node test/gate/webgl.mjs ROOT WASM IMAGE PROFILE [BROWSER] [SECONDS] [LAW]'); process.exit(2); }
const fox = /firefox[^/]*$/.test(chrome);
const root = resolve(root0);
const types = { '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript', '.wasm': 'application/wasm',
                '.css': 'text/css', '.png': 'image/png', '.json': 'application/json' };

// ..the tree, read only, with the headers a page's shared memory wants
const server = createServer((q, r) => {
  const p = resolve(root, '.' + decodeURIComponent(new URL(q.url, 'http://x').pathname));
  const ok = (p === root || !relative(root, p).startsWith('..')) && existsSync(p) && statSync(p).isFile();
  r.setHeader('Cross-Origin-Opener-Policy', 'same-origin');
  r.setHeader('Cross-Origin-Embedder-Policy', 'require-corp');
  r.setHeader('Cross-Origin-Resource-Policy', 'same-origin');
  if (!ok) { r.writeHead(404); r.end(); return; }
  if (/glhelp\./.test(p)) console.log('served ' + relative(root, p));
  r.writeHead(200, { 'Content-Type': types[extname(p)] ?? 'application/octet-stream' });
  r.end(readFileSync(p)); });
await new Promise((ok) => server.listen(0, '127.0.0.1', ok));
const port = server.address().port;
const page = `http://127.0.0.1:${port}/index.html?log&wasm=/${wasm}&image=/${image}&boot=${encodeURIComponent(law)}`;

rmSync(prof, { recursive: true, force: true }); mkdirSync(prof, { recursive: true });
let said = '', status = null, br = null, xv = null;
const end = (s, why) => {
  if (status !== null) return;
  status = s;
  process.stdout.write(said.endsWith('\n') || !said ? said : said + '\n');
  if (why) console.log(why);
  br?.kill('SIGKILL'); xv?.kill('SIGKILL'); server.close(); process.exit(s); };
setTimeout(() => end(1, `webgl: no answer in ${secs} s`), Number(secs) * 1000);
// ..a console line: a log is the serial line, as it came; the rest marked
const heard = (kind, t) => {
  if (kind === 'log') said += t;
  else said += `[${kind}] ${t}\n`;
  if (/FAILED:/.test(said) || /the machine (faulted|stopped)/.test(said)) setTimeout(() => end(1), 500);
  else if (/gpu: ok$/m.test(said)) end(/^gpu: drawn$/m.test(said) ? 0 : 1, /^gpu: drawn$/m.test(said) ? null : 'webgl: the frames were the cpu\'s: no gpu drawn'); };
let id = 0;
const waits = new Map();
const rpc = (ws, m) => new Promise((ok) => { waits.set(++id, ok); ws.send(JSON.stringify({ id, ...m })); });
const answered = (m) => { if (m.id && waits.has(m.id)) { waits.get(m.id)(m.result ?? m.error); waits.delete(m.id); return 1; } return 0; };

if (fox) {
  // ..a display of its own where there is none: Xvfb names the one it took on a pipe
  let display = process.env.DISPLAY;
  if (!display) {
    xv = spawn('Xvfb', ['-displayfd', '3', '-screen', '0', '1280x800x24', '-nolisten', 'tcp'], { stdio: ['ignore', 'ignore', 'ignore', 'pipe'] });
    xv.on('error', () => end(1, 'webgl: no Xvfb for firefox'));
    display = ':' + await new Promise((ok) => { let d = ''; xv.stdio[3].on('data', (b) => { d += b; if (d.includes('\n')) ok(d.trim()); }); }); }
  writeFileSync(`${prof}${sep}user.js`, 'user_pref("browser.shell.checkDefaultBrowser", false);\nuser_pref("datareporting.policy.dataSubmissionEnabled", false);\n');
  br = spawn(chrome, ['--headless', '--no-remote', '--profile', prof, '--remote-debugging-port=0'],
             { stdio: ['ignore', 'ignore', 'pipe'], env: { ...process.env, DISPLAY: display, MOZ_HEADLESS: '1' } });
  br.on('exit', (c) => end(1, `webgl: firefox went, ${c}`));
  const url = await new Promise((ok) => { let e = ''; br.stderr.on('data', (d) => { e += d; const m = /WebDriver BiDi listening on (ws:\/\/\S+)/.exec(e); if (m) ok(m[1]); }); });
  const ws = new WebSocket(url + '/session');
  ws.onmessage = ({ data }) => {
    const m = JSON.parse(data);
    if (answered(m) || m.method !== 'log.entryAdded') return;
    const e = m.params;
    if (e.type === 'javascript') heard('exception', e.text);
    else heard(e.method === 'log' ? 'log' : e.method ?? e.level, e.text); };
  await new Promise((ok) => { ws.onopen = ok; });
  const send = (method, params = {}) => rpc(ws, { method, params });
  await send('session.new', { capabilities: {} });
  await send('session.subscribe', { events: ['log.entryAdded'] });
  const { contexts } = await send('browsingContext.getTree', {});
  await send('browsingContext.navigate', { context: contexts[0].context, url: page });
} else {
  const angle = process.env.WEBGL_ANGLE === 'vulkan' ? ['--use-angle=vulkan', '--enable-features=Vulkan', '--ignore-gpu-blocklist']
                : ['--use-angle=swiftshader', '--enable-unsafe-swiftshader'];
  br = spawn(chrome, ['--headless=new', ...angle, '--no-first-run',
                      '--no-default-browser-check', '--remote-debugging-port=0', `--user-data-dir=${prof}`, 'about:blank'],
             { stdio: ['ignore', 'ignore', 'ignore'] });
  br.on('exit', (c) => end(1, `webgl: chromium went, ${c}`));
  // ..chromium names its port in the profile once it listens
  let ap = null;
  for (let i = 0; i < 300 && !ap; i++) {
    await new Promise((ok) => setTimeout(ok, 100));
    try { ap = readFileSync(`${prof}${sep}DevToolsActivePort`, 'utf8').split('\n'); } catch { } }
  if (!ap) end(1, 'webgl: chromium never listened');
  const ws = new WebSocket(`ws://127.0.0.1:${ap[0]}${ap[1]}`);
  ws.onmessage = ({ data }) => {
    const m = JSON.parse(data);
    if (answered(m)) return;
    if (m.method === 'Runtime.consoleAPICalled') heard(m.params.type, m.params.args.map((a) => a.value ?? a.description ?? '').join(' '));
    if (m.method === 'Runtime.exceptionThrown') heard('exception', m.params.exceptionDetails?.exception?.description ?? m.params.exceptionDetails?.text); };
  await new Promise((ok) => { ws.onopen = ok; });
  const send = (method, params = {}, sessionId) => rpc(ws, { method, params, sessionId });
  const { targetId } = await send('Target.createTarget', { url: 'about:blank' });
  const { sessionId } = await send('Target.attachToTarget', { targetId, flatten: true });
  await send('Runtime.enable', {}, sessionId);
  await send('Page.navigate', { url: page }, sessionId);
}
