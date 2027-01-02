import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';
import zlib from 'node:zlib';
import { decompressSwf, verifySwfBuffer, verifySwfFile } from './verify-swf.mjs';

const repoRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');

function validateMoveContract(move, label) {
    assert.ok(move.side === 1 || move.side === 2, `${label}: move.side must be 1 or 2`);
    assert.equal(typeof move.skill, 'string', `${label}: move.skill must be string`);
    assert.ok(Array.isArray(move.hits) && move.hits.length > 0, `${label}: move.hits must be non-empty`);
    let prev = -1;
    for (let j = 0; j < move.hits.length; j++) {
        const point = move.hits[j];
        assert.equal(typeof point, 'object', `${label}: hits[${j}] must be object`);
        assert.ok(Number.isInteger(point.frame), `${label}: hits[${j}].frame must be integer`);
        assert.ok(
            point.frame > prev && !(point.frame === 0 && move.hits.length > 1),
            `${label}: hits[${j}].frame (${point.frame}) must ascend positively (or single 0)`,
        );
        assert.ok(Array.isArray(point.damages) && point.damages.length > 0, `${label}: hits[${j}].damages non-empty`);
        for (const dmg of point.damages) {
            assert.ok(Number.isInteger(dmg) && dmg >= 0, `${label}: damage (${dmg}) must be non-negative int`);
        }
        prev = point.frame;
    }
}

function validateArenaContract(arena, label) {
    assert.ok(Number.isInteger(arena.round), `${label}: arena.round must be integer`);
    for (const side of ['left', 'right']) {
        const team = arena[side];
        assert.ok(team && Array.isArray(team.pets), `${label}: ${side}.pets must be array`);
        for (let k = 0; k < team.pets.length; k++) {
            const pet = team.pets[k];
            assert.ok(Number.isInteger(pet.pid), `${label}.${side}.pets[${k}].pid must be int`);
            assert.ok([0, 1, 2].includes(pet.position), `${label}.${side}.pets[${k}].position must be 0/1/2`);
            assert.equal(typeof pet.hp, 'number', `${label}.${side}.pets[${k}].hp must be number`);
            assert.equal(typeof pet.maxHp, 'number', `${label}.${side}.pets[${k}].maxHp must be number`);
            if (pet.pose !== undefined && pet.pose !== null) {
                assert.equal(typeof pet.pose, 'string', `${label}.${side}.pets[${k}].pose must be string|null`);
            }
            if (pet.rate !== undefined && pet.rate !== null) {
                assert.equal(typeof pet.rate, 'number', `${label}.${side}.pets[${k}].rate must be number|null`);
            }
        }
    }
}

function validateFramesFile(relPath) {
    const absPath = path.join(repoRoot, relPath);
    const data = JSON.parse(fs.readFileSync(absPath, 'utf8'));
    assert.equal(typeof data.globalVolume, 'number', `${relPath}: globalVolume must be number`);
    assert.equal(typeof data.mapVolume, 'number', `${relPath}: mapVolume must be number`);
    if (data.uiStyle !== undefined) {
        assert.ok([0, 1, 2, 3].includes(data.uiStyle), `${relPath}: uiStyle must be 0..3`);
    }
    if (data.animationMode !== undefined) {
        assert.ok([0, 1].includes(data.animationMode), `${relPath}: animationMode must be 0 or 1`);
    }
    assert.ok(Array.isArray(data.frames) && data.frames.length > 0, `${relPath}: frames must be non-empty`);
    data.frames.forEach((frame, idx) => {
        const tag = `${relPath}#${idx}`;
        if (frame.sleep !== undefined) {
            assert.ok(Number.isInteger(frame.sleep) && frame.sleep >= 0, `${tag}: sleep must be non-negative int`);
        }
        if (frame.data) validateArenaContract(frame.data, tag);
        if (frame.move) validateMoveContract(frame.move, tag);
        if (frame.end) {
            assert.ok([0, 1, 2].includes(frame.end.winner), `${tag}: end.winner must be 0/1/2`);
            if (frame.end.alert !== undefined) {
                assert.ok([0, 2].includes(frame.end.alert), `${tag}: end.alert must be 0 or 2`);
            }
        }
    });
}

test('src/demo.json satisfies Frames & MoveData schema contract', () => {
    validateFramesFile('src/demo.json');
});

test('public/demo/mock.json satisfies Frames & MoveData schema contract', () => {
    validateFramesFile('public/demo/mock.json');
});

test('BuildVersion.as preserves CI replacement placeholder', () => {
    const content = fs.readFileSync(
        path.join(repoRoot, 'flash', 'src', 'data', 'donotmodify', 'BuildVersion.as'),
        'utf8',
    );
    assert.match(content, /"#BuildVersion#"/, 'BuildVersion.as must retain #BuildVersion# placeholder for snapshot CI');
});

test('published SWF files pass structural, ABC and timeline SymbolClass binding verification', () => {
    const targets = [
        { rel: 'public/FightPlayer.swf', main: 'FightPlayer', requireUi: true },
        { rel: 'public/demo/DemoPlayer.swf', main: 'DemoPlayer', requireUi: true },
        { rel: 'public/FallbackFont.swf', main: 'fonts.FallbackFont', requireUi: false },
    ];
    if (fs.existsSync(path.join(repoRoot, 'flash', 'out', 'FramePlayer.swf'))) {
        targets.push({ rel: 'flash/out/FramePlayer.swf', main: 'FramePlayer', requireUi: true });
    }
    for (const t of targets) {
        const info = verifySwfFile(path.join(repoRoot, t.rel), {
            label: t.rel,
            expectedMainClass: t.main,
            requireUiSymbols: t.requireUi,
        });
        assert.equal(info.mainClass, t.main);
    }
});

test('verifySwfBuffer detects orphaned timeline SymbolClass binding (Error #1034 regression)', () => {
    const raw = fs.readFileSync(path.join(repoRoot, 'public', 'FightPlayer.swf'));
    const { version, body } = decompressSwf(raw, 'FightPlayer.swf');
    const mutatedBody = Buffer.from(body);

    // Corrupt SymbolClass entry for NormalCapsuleBar by zeroing its CharacterID to an unbound sprite ID,
    // reproducing the SWFCache duplicate-tag orphan bug that triggers TypeError: Error #1034 at runtime.
    const needle = Buffer.from('animation.status.NormalCapsuleBar\0', 'utf8');
    const symNameOffset = mutatedBody.lastIndexOf(needle);
    assert.ok(symNameOffset > 2, 'expected NormalCapsuleBar in SymbolClass tag');
    mutatedBody.writeUInt16LE(1, symNameOffset - 2); // Rebind NormalCapsuleBar away from #249 to shape #1

    const header = Buffer.alloc(8);
    header.write('CWS', 0, 'ascii');
    header[3] = version;
    header.writeUInt32LE(mutatedBody.length + 8, 4);
    const corruptedSwf = Buffer.concat([header, zlib.deflateSync(mutatedBody)]);

    assert.throws(
        () =>
            verifySwfBuffer(corruptedSwf, {
                label: 'corrupted-FightPlayer.swf',
                expectedMainClass: 'FightPlayer',
                requireUiSymbols: true,
            }),
        /Timeline slot type mismatch \(Error #1034\).*NormalCapsuleBar/,
    );
});

test('FlashTestSuite.as registers every *Tests.as class in tests/flash', () => {
    const dir = path.join(repoRoot, 'tests', 'flash');
    const suiteSrc = fs.readFileSync(path.join(dir, 'FlashTestSuite.as'), 'utf8');
    const testFiles = fs
        .readdirSync(dir)
        .filter((name) => name.endsWith('Tests.as'))
        .map((name) => name.slice(0, -3));
    assert.ok(testFiles.length >= 5, 'expected AS3 test files in tests/flash');
    for (const cls of testFiles) {
        assert.match(suiteSrc, new RegExp(`\\b${cls}\\.register\\(`), `${cls} is not registered in FlashTestSuite.as`);
    }
});
