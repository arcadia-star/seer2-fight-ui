import { spawn, spawnSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';

const MIME_TYPES = {
    '.html': 'text/html; charset=utf-8',
    '.js': 'application/javascript; charset=utf-8',
    '.mjs': 'application/javascript; charset=utf-8',
    '.json': 'application/json; charset=utf-8',
    '.map': 'application/json; charset=utf-8',
    '.swf': 'application/x-shockwave-flash',
    '.wasm': 'application/wasm',
};

export function mimeType(filePath) {
    return MIME_TYPES[path.extname(filePath).toLowerCase()] || 'application/octet-stream';
}

export function serveFile(res, filePath) {
    if (!fs.existsSync(filePath) || !fs.statSync(filePath).isFile()) {
        res.writeHead(404);
        res.end('Not found');
        return;
    }
    res.writeHead(200, {
        'Content-Type': mimeType(filePath),
        'Cache-Control': 'no-store',
    });
    fs.createReadStream(filePath).pipe(res);
}

export function readJsonBody(req) {
    return new Promise((resolve, reject) => {
        let raw = '';
        req.setEncoding('utf8');
        req.on('data', (chunk) => {
            raw += chunk;
        });
        req.on('end', () => {
            try {
                resolve(raw ? JSON.parse(raw) : {});
            } catch (err) {
                reject(err);
            }
        });
        req.on('error', reject);
    });
}

function whichFirst(names) {
    const cmd = process.platform === 'win32' ? 'where' : 'which';
    for (const name of names) {
        const res = spawnSync(cmd, [name], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] });
        if (res.status === 0 && res.stdout) {
            const first = res.stdout.split(/\r?\n/).find((line) => line.trim().length > 0);
            if (first && fs.existsSync(first.trim())) return first.trim();
        }
    }
    return null;
}

export function findBrowser() {
    if (process.env.CHROME_BIN && fs.existsSync(process.env.CHROME_BIN)) {
        return process.env.CHROME_BIN;
    }
    const candidates = [];
    if (process.platform === 'win32') {
        const pf = process.env.PROGRAMFILES || 'C:\\Program Files';
        const pf86 = process.env['PROGRAMFILES(X86)'] || 'C:\\Program Files (x86)';
        const local = process.env.LOCALAPPDATA || '';
        candidates.push(
            path.join(pf, 'Google', 'Chrome', 'Application', 'chrome.exe'),
            path.join(pf86, 'Google', 'Chrome', 'Application', 'chrome.exe'),
            path.join(local, 'Google', 'Chrome', 'Application', 'chrome.exe'),
            path.join(pf, 'Microsoft', 'Edge', 'Application', 'msedge.exe'),
            path.join(pf86, 'Microsoft', 'Edge', 'Application', 'msedge.exe'),
        );
    } else if (process.platform === 'darwin') {
        candidates.push(
            '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
            '/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge',
            '/Applications/Chromium.app/Contents/MacOS/Chromium',
        );
    } else {
        candidates.push(
            '/usr/bin/google-chrome',
            '/usr/bin/google-chrome-stable',
            '/usr/bin/chromium',
            '/usr/bin/chromium-browser',
            '/usr/bin/microsoft-edge',
        );
    }
    for (const candidate of candidates) {
        if (candidate && fs.existsSync(candidate)) return candidate;
    }
    const fromPath = whichFirst(
        process.platform === 'win32'
            ? ['chrome.exe', 'msedge.exe']
            : ['google-chrome', 'chromium', 'chromium-browser', 'microsoft-edge'],
    );
    if (fromPath) return fromPath;
    throw new Error('Could not find Chrome/Chromium/Edge. Set CHROME_BIN to the browser executable path.');
}

export function launchBrowser(url, profileDir) {
    const browserBin = findBrowser();
    const args = [
        '--headless=new',
        '--disable-gpu-sandbox',
        '--no-first-run',
        '--no-default-browser-check',
        '--disable-background-timer-throttling',
        '--disable-renderer-backgrounding',
        '--autoplay-policy=no-user-gesture-required',
        `--user-data-dir=${profileDir}`,
    ];
    if (process.platform === 'linux') {
        args.push('--no-sandbox');
    }
    args.push(url);

    const proc = spawn(browserBin, args, { stdio: ['ignore', 'ignore', 'pipe'] });
    const stderrLines = [];
    proc.stderr.setEncoding('utf8');
    proc.stderr.on('data', (chunk) => {
        for (const line of chunk.split(/\r?\n/)) {
            if (line.trim()) stderrLines.push(line);
        }
    });

    let closed = false;
    async function close() {
        if (closed) return;
        closed = true;
        if (proc.exitCode === null) {
            if (process.platform === 'win32') {
                spawnSync('taskkill', ['/pid', String(proc.pid), '/t', '/f'], { stdio: 'ignore' });
            } else {
                proc.kill('SIGTERM');
                await new Promise((resolve) => setTimeout(resolve, 200));
                if (proc.exitCode === null) proc.kill('SIGKILL');
            }
        }
    }

    return { proc, stderrLines, close };
}

export function safeRmDir(dir) {
    for (let i = 0; i < 5; i++) {
        try {
            fs.rmSync(dir, { recursive: true, force: true });
            return;
        } catch {
            // Windows may release browser profile file locks a few ms after taskkill.
            Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, 100);
        }
    }
}
