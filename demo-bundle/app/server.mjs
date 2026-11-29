import http from 'node:http';
import os from 'node:os';
import { readFile } from 'node:fs/promises';

// Minimal demo server. It shows a live dashboard and exposes the endpoints
// used by the four Kubernetes exercises. It uses no third-party dependencies.
const PORT = Number(process.env.PORT || 8080);
const POD = process.env.POD_NAME || os.hostname();
const NODE = process.env.NODE_NAME || os.hostname();
const SLOW_MS = Number(process.env.SLOW_MS || 300);
const STARTED = new Date().toISOString();
const DOCKER_SOCK = process.env.DOCKER_SOCK || '/var/run/docker.sock';
const MASTER = process.env.KUBE_MASTER || 'cda-master';
const EXEC_TIMEOUT_MS = Number(process.env.EXEC_TIMEOUT_MS || 60000);

let ownRequests = 0;

const PAGE = await readFile(new URL('./index.html', import.meta.url), 'utf8');

// Burn CPU in short slices, yielding to the event loop between them. A single
// long blocking loop would prevent the readiness probe from being answered,
// the pods would become NotReady, and the HPA would ignore their metrics.
async function burnCpu(ms) {
  const until = Date.now() + ms;
  let x = 0;
  while (Date.now() < until) {
    const sliceEnd = Math.min(Date.now() + 20, until);
    while (Date.now() < sliceEnd) {
      x = (x + Math.sqrt(x + 1)) % 1000003;
    }
    await new Promise((resolve) => setImmediate(resolve));
  }
  return x;
}

function json(res, value, status = 200) {
  res.writeHead(status, { 'Content-Type': 'application/json; charset=utf-8' });
  res.end(JSON.stringify(value));
}

// Minimal Docker Engine client over the mounted socket. It lets the web
// terminal run the same commands as the VM's `k` shortcut (kubectl included)
// without adding any dependency to the image.
function dockerApi(method, path, body) {
  return new Promise((resolve, reject) => {
    const payload = body == null ? null : JSON.stringify(body);
    const req = http.request({
      socketPath: DOCKER_SOCK,
      method,
      path,
      headers: payload
        ? { 'Content-Type': 'application/json', 'Content-Length': Buffer.byteLength(payload) }
        : undefined,
    }, (res) => {
      const chunks = [];
      res.on('data', (chunk) => chunks.push(chunk));
      res.on('end', () => {
        const buf = Buffer.concat(chunks);
        if (res.statusCode >= 400) {
          reject(new Error(buf.toString('utf8').slice(0, 400) || `Docker ${res.statusCode}`));
        } else {
          resolve(buf);
        }
      });
    });
    req.setTimeout(EXEC_TIMEOUT_MS, () => req.destroy(new Error('Tiempo de espera agotado')));
    req.on('error', reject);
    if (payload) req.write(payload);
    req.end();
  });
}

async function runCommand(cmd) {
  const created = JSON.parse((await dockerApi('POST', `/containers/${encodeURIComponent(MASTER)}/exec`, {
    AttachStdout: true,
    AttachStderr: true,
    Tty: true,
    Cmd: ['bash', '-lc', cmd],
  })).toString('utf8'));
  const out = await dockerApi('POST', `/exec/${created.Id}/start`, { Detach: false, Tty: true });
  return out.toString('utf8').slice(0, 20000);
}

const server = http.createServer(async (req, res) => {
  const url = new URL(req.url || '/', 'http://localhost');

  if (url.pathname === '/' || url.pathname === '/index.html') {
    res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
    res.end(PAGE);
    return;
  }

  if (url.pathname === '/healthz') {
    json(res, { ok: true, pod: POD, node: NODE });
    return;
  }

  // Every /api call is counted locally so the dashboard can show how many
  // requests this particular replica has served.
  if (url.pathname.startsWith('/api/')) ownRequests += 1;

  if (url.pathname === '/api/whoami') {
    json(res, { pod: POD, node: NODE, requests: ownRequests, time: new Date().toISOString() });
    return;
  }

  if (url.pathname === '/api/stats') {
    json(res, { pod: POD, node: NODE, requests: ownRequests, startedAt: STARTED });
    return;
  }

  // Web terminal: commands run as root inside the cda-master container.
  if (url.pathname === '/api/exec') {
    const cmd = (url.searchParams.get('cmd') || '').trim();
    if (!cmd || cmd.length > 500) {
      json(res, { ok: false, error: 'Comando vacío o demasiado largo' }, 400);
      return;
    }
    try {
      json(res, { ok: true, cmd, output: await runCommand(cmd) });
    } catch (error) {
      json(res, { ok: false, cmd, error: String(error.message || error) });
    }
    return;
  }

  // CPU-bound work: one pod handles these sequentially, so the Service
  // spreading them across replicas finishes measurably sooner.
  if (url.pathname === '/api/slow') {
    await burnCpu(SLOW_MS);
    json(res, { pod: POD, node: NODE, burnedMs: SLOW_MS });
    return;
  }

  // Same CPU work, longer, to push the HPA above its target.
  if (url.pathname === '/api/burn') {
    const ms = Math.min(Math.max(Number(url.searchParams.get('ms') || 1200), 1), 10000);
    await burnCpu(ms);
    json(res, { pod: POD, node: NODE, burnedMs: ms });
    return;
  }

  json(res, { error: 'not found' }, 404);
});

server.listen(PORT, '0.0.0.0', () => {
  console.log(`demo ${POD} on ${NODE} listening on 0.0.0.0:${PORT}`);
});

for (const signal of ['SIGTERM', 'SIGINT']) {
  process.on(signal, () => {
    server.close(() => process.exit(0));
    server.closeAllConnections();
  });
}
