import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import http from 'node:http';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { launchBrowser, readJsonBody, safeRmDir, serveFile } from './_browser.mjs';
import { verifySwfFile } from './verify-swf.mjs';

const repoRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const ruffleDir = path.join(repoRoot, 'node_modules', '@ukuq', 'ruffle');
const fallbackFont = path.join(repoRoot, 'public', 'FallbackFont.swf');
const SUITE_TIMEOUT_MS = 120_000;

function isAirSdk(dir) {
    return (
        Boolean(dir) &&
        fs.existsSync(path.join(dir, 'lib', 'mxmlc-cli.jar')) &&
        fs.existsSync(path.join(dir, 'frameworks'))
    );
}

function findAirSdk() {
    const candidates = [process.env.AIR_SDK_HOME, process.env.AIR_HOME];
    const whereCmd = process.platform === 'win32' ? 'where' : 'which';
    for (const bin of process.platform === 'win32' ? ['mxmlc.bat', 'mxmlc'] : ['mxmlc']) {
        const res = spawnSync(whereCmd, [bin], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] });
        if (res.status === 0 && res.stdout) {
            for (const line of res.stdout.split(/\r?\n/)) {
                if (line.trim()) candidates.push(path.dirname(path.dirname(line.trim())));
            }
        }
    }
    if (process.platform === 'win32') {
        candidates.push('C:\\software\\AIRSDK_Windows', 'C:\\AIRSDK');
    } else {
        candidates.push('/opt/air-sdk', '/usr/local/air-sdk');
    }
    for (const dir of candidates) {
        if (isAirSdk(dir)) return dir;
    }
    throw new Error('Could not find Adobe AIR SDK. Set AIR_SDK_HOME or AIR_HOME to the SDK directory.');
}

function findJava() {
    if (process.env.JAVA_HOME) {
        const bin = path.join(process.env.JAVA_HOME, 'bin', process.platform === 'win32' ? 'java.exe' : 'java');
        if (fs.existsSync(bin)) return bin;
    }
    return 'java';
}

function compileTestSuite(airSdk, outSwf) {
    const javaBin = findJava();
    const args = [
        '-Xms512m',
        '-Xmx1024m',
        '-XX:SoftRefLRUPolicyMSPerMB=1000000',
        '-XX:ActiveProcessorCount=1',
        `-Dflexlib=${path.join(airSdk, 'frameworks')}`,
        '-jar',
        path.join(airSdk, 'lib', 'mxmlc-cli.jar'),
        '-single-thread=true',
        '+configname=flex',
        '-target-player=32',
        '-source-path',
        path.join(repoRoot, 'flash', 'src'),
        `-source-path+=${path.join(repoRoot, 'tests', 'flash')}`,
        '-external-library-path',
        path.join(repoRoot, 'flash', 'lib', 'playerglobal.swc'),
        '-library-path',
        path.join(repoRoot, 'flash', 'lib', 'greensock-taomee.swc'),
        `-library-path+=${path.join(repoRoot, 'flash', 'lib', 'as3corelib.swc')}`,
        `-library-path+=${path.join(repoRoot, 'flash', 'foundation', 'foundation.swc')}`,
        `-library-path+=${path.join(repoRoot, 'flash', 'resource', 'battle-resource.swc')}`,
        `-include-libraries+=${path.join(repoRoot, 'flash', 'ui', 'battle-ui.swc')}`,
        '-warnings=false',
        `-output=${outSwf}`,
        path.join(repoRoot, 'tests', 'flash', 'FlashTestSuite.as'),
    ];
    console.log(`[flash-test] Compiling FlashTestSuite.as using ${airSdk}...`);
    const res = spawnSync(javaBin, args, { encoding: 'utf8', cwd: repoRoot });
    if (res.status !== 0) {
        if (res.stdout) process.stderr.write(res.stdout);
        if (res.stderr) process.stderr.write(res.stderr);
        throw new Error(`mxmlc failed with exit code ${res.status}`);
    }
}

const HARNESS_HTML = `<!doctype html>
<html>
<head><meta charset="utf-8"><title>FlashTestSuite</title></head>
<body>
<div id="mount" style="width:1200px;height:660px"></div>
<script>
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
    post('/error', { source: 'console.error', message: msg });
};
const origWarn = console.warn.bind(console);
console.warn = (...args) => {
    origWarn(...args);
    const msg = args.map((a) => (typeof a === 'string' ? a : String(a))).join(' ');
    if (/Error #\d+|AVM2|ReferenceError|TypeError|RangeError|ArgumentError|Error dispatching event/i.test(msg)) {
        post('/error', { source: 'console.warn', message: msg });
    }
};
window.addEventListener('error', (e) => {
    post('/error', { source: 'window.error', message: e.message || String(e.error) });
});
window.addEventListener('unhandledrejection', (e) => {
    post('/error', { source: 'unhandledrejection', message: String(e.reason) });
});

window.testCaseResult = (entry) => { post('/case', entry); };
window.testSuiteDone = (summary) => { post('/done', summary); };
</script>
<script src="/ruffle/ruffle.js"></script>
<script>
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
player.load('/FlashTestSuite.swf').catch((err) => {
    post('/error', { source: 'ruffle.load', message: String(err) });
});
</script>
</body>
</html>`;

async function main() {
    if (!fs.existsSync(path.join(ruffleDir, 'ruffle.js'))) {
        throw new Error(`Missing @ukuq/ruffle at ${ruffleDir}. Run pnpm install first.`);
    }

    const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'seer2-flash-tests-'));
    const swfPath = path.join(tmpDir, 'FlashTestSuite.swf');
    const profileDir = path.join(tmpDir, 'profile');
    fs.mkdirSync(profileDir, { recursive: true });

    let server;
    let browser;
    try {
        const airSdk = findAirSdk();
        for (let attempt = 1; ; attempt++) {
            fs.rmSync(swfPath, { force: true });
            compileTestSuite(airSdk, swfPath);
            try {
                verifySwfFile(swfPath, {
                    label: 'FlashTestSuite.swf',
                    expectedMainClass: 'FlashTestSuite',
                    requireUiSymbols: true,
                });
                break;
            } catch (err) {
                if (attempt >= 3) throw err;
                console.warn(`[flash-test] Verification failed on attempt ${attempt}/3, recompiling: ${err.message}`);
            }
        }

        const runtimeErrors = [];
        let resolveDone;
        let rejectDone;
        const donePromise = new Promise((resolve, reject) => {
            resolveDone = resolve;
            rejectDone = reject;
        });

        server = http.createServer(async (req, res) => {
            const pathname = new URL(req.url, 'http://127.0.0.1').pathname;
            if (req.method === 'POST' && pathname === '/case') {
                const entry = await readJsonBody(req);
                const mark = entry.ok ? 'PASS' : 'FAIL';
                const detail = entry.error ? `: ${entry.error}` : '';
                console.log(`  [${mark}] ${entry.name} (${entry.ms}ms)${detail}`);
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
            if (req.method === 'POST' && pathname === '/error') {
                const err = await readJsonBody(req);
                runtimeErrors.push(err);
                console.error(`  [RUNTIME ERROR] (${err.source}) ${err.message}`);
                res.writeHead(204);
                res.end();
                return;
            }
            if (pathname === '/' || pathname === '/index.html') {
                res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8', 'Cache-Control': 'no-store' });
                res.end(HARNESS_HTML);
                return;
            }
            if (pathname === '/FlashTestSuite.swf') {
                serveFile(res, swfPath);
                return;
            }
            if (pathname === '/FallbackFont.swf') {
                serveFile(res, fallbackFont);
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
        const url = `http://127.0.0.1:${port}/`;

        console.log('[flash-test] Running FlashTestSuite in Ruffle...');
        browser = launchBrowser(url, profileDir);
        browser.proc.on('exit', (code) => {
            rejectDone(new Error(`Browser exited unexpectedly (code=${code}) before testSuiteDone`));
        });

        const timer = setTimeout(() => {
            rejectDone(new Error(`FlashTestSuite timed out after ${SUITE_TIMEOUT_MS}ms`));
        }, SUITE_TIMEOUT_MS);

        const summary = await donePromise;
        clearTimeout(timer);

        console.log(
            `[flash-test] ${summary.status}: ${summary.passed} passed, ${summary.failed} failed, ` +
                `${runtimeErrors.length} runtime error(s) in ${summary.durationMs}ms`,
        );

        if (summary.status !== 'PASS' || summary.failed > 0 || runtimeErrors.length > 0) {
            process.exitCode = 1;
        }
    } finally {
        if (browser) await browser.close();
        if (server) await new Promise((resolve) => server.close(resolve));
        safeRmDir(tmpDir);
    }
}

main().catch((err) => {
    console.error(`[flash-test] ${err.message}`);
    process.exit(1);
});
