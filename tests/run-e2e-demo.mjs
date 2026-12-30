import fs from 'node:fs';
import http from 'node:http';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { launchBrowser, readJsonBody, safeRmDir, serveFile } from './_browser.mjs';

const repoRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const ruffleDir = path.join(repoRoot, 'node_modules', '@ukuq', 'ruffle');
const fightSwf = path.join(repoRoot, 'public', 'FightPlayer.swf');
const fallbackFont = path.join(repoRoot, 'public', 'FallbackFont.swf');

const FIXTURES = {
    demo: path.join(repoRoot, 'src', 'demo.json'),
    mock: path.join(repoRoot, 'public', 'demo', 'mock.json'),
};

const FRAME_TIMEOUT_MS = 25_000;
const MODE_TIMEOUT_MS = 120_000;

function makeHarnessHtml(fixtureName, mode) {
    return `<!doctype html>
<html>
<head><meta charset="utf-8"><title>FightPlayer E2E (${fixtureName}, mode=${mode})</title></head>
<body>
<div id="mount" style="width:1200px;height:660px"></div>
<script>
const ANIMATION_MODE = ${mode};
const FRAME_TIMEOUT_MS = ${FRAME_TIMEOUT_MS};
const post = (path, data) => fetch(path, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(data),
    keepalive: true,
}).catch(() => {});

const origError = console.error.bind(console);
console.error = (...args) => {
    origError(...args);
    const msg = args.map((a) => (typeof a === 'string' ? a : String(a))).join(' ');
    if (/Error #\\d+|AVM2|ReferenceError|TypeError|RangeError|ArgumentError|Error dispatching event/i.test(msg)) {
        post('/error', { source: 'console.error', message: msg });
    }
};
const origWarn = console.warn.bind(console);
console.warn = (...args) => {
    origWarn(...args);
    const msg = args.map((a) => (typeof a === 'string' ? a : String(a))).join(' ');
    if (/Error #\\d+|AVM2|ReferenceError|TypeError|RangeError|ArgumentError|Error dispatching event/i.test(msg)) {
        post('/error', { source: 'console.warn', message: msg });
    }
};
window.addEventListener('error', (e) => {
    post('/error', { source: 'window.error', message: e.message || String(e.error) });
});
</script>
<script src="/ruffle/ruffle.js"></script>
<script>
(async () => {
    const demo = await (await fetch('/fixture.json')).json();
    const frames = demo.frames.map((raw) => {
        const copy = JSON.parse(JSON.stringify(raw));
        if (typeof copy.sleep === 'number' && copy.sleep > 100) copy.sleep = 100;
        if (copy.end) copy.end.alert = 2;
        return copy;
    });

    window.RufflePlayer = window.RufflePlayer || {};
    window.RufflePlayer.config = {
        fontSources: ['/FallbackFont.swf'],
        defaultFonts: { sans: ['fallback'] },
    };
    const player = window.RufflePlayer.newest().createPlayer();
    player.style.width = '1200px';
    player.style.height = '660px';
    player.config = {
        autoplay: 'on',
        unmuteOverlay: 'hidden',
        splashScreen: false,
        allowScriptAccess: true,
        logLevel: 'warn',
    };
    document.getElementById('mount').appendChild(player);

    let idx = 0;
    let frameStarted = 0;
    let timer = null;

    function playNext() {
        if (idx >= frames.length) {
            post('/done', { status: 'PASS', total: frames.length });
            return;
        }
        const current = idx;
        const frame = frames[current];
        frameStarted = performance.now();
        clearTimeout(timer);
        timer = setTimeout(() => {
            post('/done', {
                status: 'FAIL',
                error: 'frame #' + current + ' (' + (frame._name || '') + ') timed out after ' + FRAME_TIMEOUT_MS + 'ms',
            });
        }, FRAME_TIMEOUT_MS);

        player.updateAnimationMode(ANIMATION_MODE);
        player.updateUiStyle(demo.uiStyle || 0);
        player.updateGlobalSound(0);
        player.updateMapSound(0);
        player.playFrame(frame, current);
    }

    window.flash_cb = (ev) => {
        if (ev.type === 'error') {
            post('/error', { source: 'FightPlayer', message: String(ev.data) });
            return;
        }
        if (ev.type === 'init') {
            playNext();
            return;
        }
        if (ev.type === 'playEnd' && ev.version === idx) {
            clearTimeout(timer);
            const ms = Math.round(performance.now() - frameStarted);
            post('/frame', { idx, name: frames[idx]._name || '', ms });
            idx++;
            playNext();
        }
    };

    player.load('/FightPlayer.swf?silence=true&cb=flash_cb').catch((err) => {
        post('/done', { status: 'FAIL', error: 'ruffle load failed: ' + err });
    });
})();
</script>
</body>
</html>`;
}

async function runScenario(fixtureName, fixturePath, mode) {
    const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), `seer2-e2e-${fixtureName}-mode${mode}-`));
    const profileDir = path.join(tmpDir, 'profile');
    fs.mkdirSync(profileDir, { recursive: true });

    let server;
    let browser;
    const runtimeErrors = [];
    try {
        let resolveDone;
        let rejectDone;
        const donePromise = new Promise((resolve, reject) => {
            resolveDone = resolve;
            rejectDone = reject;
        });

        server = http.createServer(async (req, res) => {
            const pathname = new URL(req.url, 'http://127.0.0.1').pathname;
            if (req.method === 'POST' && pathname === '/frame') {
                const info = await readJsonBody(req);
                console.log(`  [${fixtureName} mode=${mode}] frame #${info.idx} ${info.name} (${info.ms}ms)`);
                res.writeHead(204);
                res.end();
                return;
            }
            if (req.method === 'POST' && pathname === '/error') {
                const err = await readJsonBody(req);
                runtimeErrors.push(err);
                console.error(`  [${fixtureName} mode=${mode} ERROR] (${err.source}) ${err.message}`);
                res.writeHead(204);
                res.end();
                return;
            }
            if (req.method === 'POST' && pathname === '/done') {
                const summary = await readJsonBody(req);
                res.writeHead(204);
                res.end();
                resolveDone(summary);
                return;
            }
            if (pathname === '/') {
                res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8', 'Cache-Control': 'no-store' });
                res.end(makeHarnessHtml(fixtureName, mode));
                return;
            }
            if (pathname === '/FightPlayer.swf') {
                serveFile(res, fightSwf);
                return;
            }
            if (pathname === '/FallbackFont.swf') {
                serveFile(res, fallbackFont);
                return;
            }
            if (pathname === '/fixture.json') {
                serveFile(res, fixturePath);
                return;
            }
            if (pathname.startsWith('/ruffle/')) {
                const rel = pathname.slice('/ruffle/'.length);
                const target = path.resolve(ruffleDir, rel);
                if (!target.startsWith(ruffleDir)) {
                    res.writeHead(403);
                    res.end('Forbidden');
                    return;
                }
                serveFile(res, target);
                return;
            }
            res.writeHead(404);
            res.end('Not found');
        });

        await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
        const { port } = server.address();
        const relPath = path.relative(repoRoot, fixturePath).replace(/\\/g, '/');
        console.log(`[e2e] Replaying ${relPath} in FightPlayer.swf (animationMode=${mode})...`);
        browser = launchBrowser(`http://127.0.0.1:${port}/`, profileDir);
        browser.proc.on('exit', (code) => {
            rejectDone(new Error(`Browser exited unexpectedly (code=${code})`));
        });

        const timer = setTimeout(() => {
            rejectDone(new Error(`${fixtureName} mode=${mode} timed out after ${MODE_TIMEOUT_MS}ms`));
        }, MODE_TIMEOUT_MS);

        const result = await donePromise;
        clearTimeout(timer);
        if (result.status !== 'PASS' || runtimeErrors.length > 0) {
            throw new Error(
                `${fixtureName} mode=${mode} failed: ${result.error || `${runtimeErrors.length} runtime error(s)`}`,
            );
        }
        console.log(`[e2e] ${fixtureName} mode=${mode} PASS (${result.total} frames, 0 runtime errors)`);
    } finally {
        if (browser) await browser.close();
        if (server) await new Promise((resolve) => server.close(resolve));
        safeRmDir(tmpDir);
    }
}

async function main() {
    const args = process.argv.slice(2);
    const fixtureArgs = args.filter((a) => a in FIXTURES);
    const modeArgs = args.filter((a) => a === '0' || a === '1').map(Number);
    const fixtures = fixtureArgs.length ? fixtureArgs : Object.keys(FIXTURES);
    const modes = modeArgs.length ? modeArgs : [0, 1];

    for (const name of fixtures) {
        for (const mode of modes) {
            await runScenario(name, FIXTURES[name], mode);
        }
    }
}

main().catch((err) => {
    console.error(`[e2e] ${err.message}`);
    process.exit(1);
});
