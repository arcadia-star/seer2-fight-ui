import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';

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

test('published SWF files exist and have valid SWF magic headers', () => {
    const swfs = ['public/FightPlayer.swf', 'public/demo/DemoPlayer.swf', 'public/FallbackFont.swf'];
    for (const rel of swfs) {
        const buf = fs.readFileSync(path.join(repoRoot, rel));
        assert.ok(buf.length > 100, `${rel} is unexpectedly small (${buf.length} bytes)`);
        const magic = buf.subarray(0, 3).toString('ascii');
        assert.ok(['FWS', 'CWS', 'ZWS'].includes(magic), `${rel} has invalid SWF magic: ${magic}`);
    }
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
