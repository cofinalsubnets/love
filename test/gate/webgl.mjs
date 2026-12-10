// test/gate/webgl.mjs -- the browser's lane: index.html's machine in headless chromium, booted
// into test/gate/webgl.l, its serial line read off the page's console (machine.js's ?log) through
// the devtools protocol. the tree is served here with the headers that isolate a page, so the
// machine has its shared memory; chromium draws webgl in software (swiftshader), which is what a
// box without a gpu offers and what the law's tolerance was laid for; WEBGL_ANGLE=vulkan draws on
// the box's gpu instead. passes on `gpu: drawn` and `gpu: ok`, fails on FAILED, a fault, or the time
// running out.
//   usage: node test/gate/webgl.mjs ROOT WASM IMAGE PROFILE [CHROMIUM] [SECONDS] [LAW]
//          WASM and IMAGE as paths under ROOT; PROFILE a directory chromium may keep, emptied first
import { createServer } from 'node:http';
import { spawn } from 'node:child_process';
import { readFileSync, existsSync, rmSync, mkdirSync, statSync } from 'node:fs';
import { resolve, relative, extname, sep } from 'node:path';

const [root0, wasm, image, prof, chrome = 'chromium', secs = '900', law = '/love/test/gate/webgl.l'] = process.argv.slice(2);
if (!prof) { console.error('usage: node test/gate/webgl.mjs ROOT WASM IMAGE PROFILE [CHROMIUM] [SECONDS] [LAW]'); process.exit(2); }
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
const angle = process.env.WEBGL_ANGLE === 'vulkan' ? ['--use-angle=vulkan', '--enable-features=Vulkan', '--ignore-gpu-blocklist']
              : ['--use-angle=swiftshader', '--enable-unsafe-swiftshader'];
const br = spawn(chrome, ['--headless=new', ...angle, '--no-first-run',
                          '--no-default-browser-check', '--remote-debugging-port=0', `--user-data-dir=${prof}`, 'about:blank'],
                 { stdio: ['ignore', 'ignore', 'ignore'] });
let said = '', status = null;
const end = (s, why) => {
  if (status !== null) return;
  status = s;
  process.stdout.write(said.endsWith('\n') || !said ? said : said + '\n');
  if (why) console.log(why);
  br.kill('SIGKILL'); server.close(); process.exit(s); };
setTimeout(() => end(1, `webgl: no answer in ${secs} s`), Number(secs) * 1000);
br.on('exit', (c) => end(1, `webgl: chromium went, ${c}`));

// ..chromium names its port in the profile once it listens
let ap = null;
for (let i = 0; i < 300 && !ap; i++) {
  await new Promise((ok) => setTimeout(ok, 100));
  try { ap = readFileSync(`${prof}${sep}DevToolsActivePort`, 'utf8').split('\n'); } catch { } }
if (!ap) end(1, 'webgl: chromium never listened');
const ws = new WebSocket(`ws://127.0.0.1:${ap[0]}${ap[1]}`);
let id = 0;
const waits = new Map();
const send = (method, params = {}, sessionId) => new Promise((ok) => { waits.set(++id, ok); ws.send(JSON.stringify({ id, method, params, sessionId })); });
ws.onmessage = ({ data }) => {
  const m = JSON.parse(data);
  if (m.id && waits.has(m.id)) { waits.get(m.id)(m.result ?? m.error); waits.delete(m.id); return; }
  if (m.method === 'Runtime.consoleAPICalled') {
    const t = m.params.args.map((a) => a.value ?? a.description ?? '').join(' ');
    if (m.params.type === 'log') said += t;
    else said += `[${m.params.type}] ${t}\n`; }
  if (m.method === 'Runtime.exceptionThrown') said += `[exception] ${m.params.exceptionDetails?.exception?.description ?? m.params.exceptionDetails?.text}\n`;
  if (/FAILED:/.test(said) || /the machine (faulted|stopped)/.test(said)) setTimeout(() => end(1), 500);
  else if (/gpu: ok$/m.test(said)) end(/^gpu: drawn$/m.test(said) ? 0 : 1, /^gpu: drawn$/m.test(said) ? null : 'webgl: the frames were the cpu\'s: no gpu drawn'); };
await new Promise((ok) => { ws.onopen = ok; });
const { targetId } = await send('Target.createTarget', { url: 'about:blank' });
const { sessionId } = await send('Target.attachToTarget', { targetId, flatten: true });
await send('Runtime.enable', {}, sessionId);
await send('Page.navigate', { url: page }, sessionId);
