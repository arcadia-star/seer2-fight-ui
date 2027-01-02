import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import zlib from 'node:zlib';

const DEF_CHAR_TAGS = new Set([
    2, // DefineShape
    6, // DefineBits
    7, // DefineButton
    10, // DefineFont
    11, // DefineText
    14, // DefineSound
    20, // DefineBitsLossless
    21, // DefineBitsJPEG2
    22, // DefineShape2
    32, // DefineShape3
    33, // DefineText2
    34, // DefineButton2
    35, // DefineBitsJPEG3
    36, // DefineBitsLossless2
    37, // DefineEditText
    39, // DefineSprite
    46, // DefineMorphShape
    48, // DefineFont2
    60, // DefineVideoStream
    75, // DefineFont3
    83, // DefineShape4
    84, // DefineMorphShape2
    87, // DefineBinaryData
    90, // DefineBitsJPEG4
    91, // DefineFont4
]);

const BUILTIN_DISPLAY_TYPES = new Set([
    '*',
    'Object',
    'flash.display.DisplayObject',
    'flash.display.InteractiveObject',
    'flash.display.DisplayObjectContainer',
    'flash.display.Sprite',
    'flash.display.MovieClip',
    'flash.display.SimpleButton',
    'flash.display.Shape',
    'flash.display.MorphShape',
    'flash.display.Bitmap',
    'flash.media.Video',
    'flash.text.TextField',
    'flash.text.StaticText',
]);

const CORE_UI_SYMBOLS = [
    'animation.hub.FightControlPanel',
    'animation.hub.SkillPanel',
    'animation.status.FightStatusPanel',
    'animation.status.NormalCapsuleBar',
    'animation.status.CapsuleSlot',
    'animation.status.CapsuleTag',
];

/**
 * Pure-JS LZMA1 decoder for SWF ZWS payloads (zero external dependencies).
 */
export function decodeLzma1(propsBuf, compBuf, outSize) {
    if (propsBuf.length < 5) {
        throw new Error(`Invalid LZMA properties length: ${propsBuf.length}`);
    }
    let prop = propsBuf[0];
    if (prop >= 9 * 5 * 5) {
        throw new Error(`Invalid LZMA property byte: 0x${prop.toString(16)}`);
    }
    const lc = prop % 9;
    prop = Math.floor(prop / 9);
    const lp = prop % 5;
    const pb = Math.floor(prop / 5);

    if (compBuf.length < 5) {
        throw new Error(`Truncated LZMA stream (${compBuf.length} bytes)`);
    }

    let inPos = 1; // compBuf[0] is leading 0x00 range-coder byte
    let range = 0xffffffff;
    let code =
        (((compBuf[1] << 24) | (compBuf[2] << 16) | (compBuf[3] << 8) | compBuf[4]) >>> 0);
    inPos = 5;

    function readByte() {
        return inPos < compBuf.length ? compBuf[inPos++] : 0;
    }

    function initProbs(len) {
        const arr = new Uint16Array(len);
        arr.fill(1024);
        return arr;
    }

    function decodeBit(probs, idx) {
        const prob = probs[idx];
        const bound = ((range >>> 11) * prob) >>> 0;
        if ((code >>> 0) < bound) {
            range = bound;
            probs[idx] = (prob + ((2048 - prob) >>> 5)) & 0xffff;
            if (range < 0x01000000) {
                range = (range << 8) >>> 0;
                code = ((code << 8) | readByte()) >>> 0;
            }
            return 0;
        }
        range = (range - bound) >>> 0;
        code = (code - bound) >>> 0;
        probs[idx] = (prob - (prob >>> 5)) & 0xffff;
        if (range < 0x01000000) {
            range = (range << 8) >>> 0;
            code = ((code << 8) | readByte()) >>> 0;
        }
        return 1;
    }

    function decodeBitTree(probs, numBits) {
        let m = 1;
        for (let i = 0; i < numBits; i++) {
            m = (m << 1) | decodeBit(probs, m);
        }
        return m - (1 << numBits);
    }

    function reverseDecodeBitTree(probs, numBits) {
        let m = 1;
        let symbol = 0;
        for (let i = 0; i < numBits; i++) {
            const bit = decodeBit(probs, m);
            m = (m << 1) | bit;
            symbol |= bit << i;
        }
        return symbol;
    }

    function decodeDirectBits(numTotalBits) {
        let res = 0;
        for (let i = numTotalBits; i > 0; i--) {
            range = range >>> 1;
            res = res << 1;
            if ((code >>> 0) >= (range >>> 0)) {
                code = (code - range) >>> 0;
                res |= 1;
            }
            if (range < 0x01000000) {
                range = (range << 8) >>> 0;
                code = ((code << 8) | readByte()) >>> 0;
            }
        }
        return res >>> 0;
    }

    function createLenDecoder() {
        const choice = initProbs(2);
        const low = Array.from({ length: 16 }, () => initProbs(8));
        const mid = Array.from({ length: 16 }, () => initProbs(8));
        const high = initProbs(256);
        return function decodeLen(posState) {
            if (decodeBit(choice, 0) === 0) {
                return 2 + decodeBitTree(low[posState], 3);
            }
            if (decodeBit(choice, 1) === 0) {
                return 10 + decodeBitTree(mid[posState], 3);
            }
            return 18 + decodeBitTree(high, 8);
        };
    }

    const isMatch = initProbs(12 << 4);
    const isRep = initProbs(12);
    const isRepG0 = initProbs(12);
    const isRepG1 = initProbs(12);
    const isRepG2 = initProbs(12);
    const isRep0Long = initProbs(12 << 4);

    const posSlotDecoder = Array.from({ length: 4 }, () => initProbs(64));
    const specPosDecoders = Array.from({ length: 14 }, (_, slot) =>
        slot >= 4 ? initProbs(1 << ((slot >>> 1) - 1)) : null,
    );
    const posAlignDecoder = initProbs(16);

    const decodeLen = createLenDecoder();
    const decodeRepLen = createLenDecoder();

    const numLitTables = 1 << (lc + lp);
    const litTables = Array.from({ length: numLitTables }, () => initProbs(0x300));
    const lpMask = (1 << lp) - 1;
    const pbMask = (1 << pb) - 1;

    const out = Buffer.allocUnsafe(outSize);
    let outPos = 0;
    let state = 0;
    let rep0 = 0;
    let rep1 = 0;
    let rep2 = 0;
    let rep3 = 0;
    let prevByte = 0;

    while (outPos < outSize) {
        const posState = outPos & pbMask;
        if (decodeBit(isMatch, (state << 4) + posState) === 0) {
            const litIdx = ((outPos & lpMask) << lc) + (prevByte >>> (8 - lc));
            const probs = litTables[litIdx];
            let symbol = 1;
            if (state >= 7) {
                if (rep0 >= outPos) {
                    throw new Error(`LZMA corrupt matchByte distance ${rep0 + 1} at outPos=${outPos}`);
                }
                let matchByte = out[outPos - rep0 - 1];
                do {
                    const matchBit = (matchByte >>> 7) & 1;
                    matchByte = (matchByte << 1) & 0xff;
                    const bit = decodeBit(probs, ((1 + matchBit) << 8) + symbol);
                    symbol = (symbol << 1) | bit;
                    if (matchBit !== bit) {
                        while (symbol < 0x100) {
                            symbol = (symbol << 1) | decodeBit(probs, symbol);
                        }
                        break;
                    }
                } while (symbol < 0x100);
            } else {
                while (symbol < 0x100) {
                    symbol = (symbol << 1) | decodeBit(probs, symbol);
                }
            }
            prevByte = symbol & 0xff;
            out[outPos++] = prevByte;
            state = state < 4 ? 0 : state < 10 ? state - 3 : state - 6;
        } else {
            let len;
            if (decodeBit(isRep, state) === 1) {
                if (decodeBit(isRepG0, state) === 0) {
                    if (decodeBit(isRep0Long, (state << 4) + posState) === 0) {
                        if (rep0 >= outPos) {
                            throw new Error(`LZMA corrupt shortRep distance ${rep0 + 1} at outPos=${outPos}`);
                        }
                        state = state < 7 ? 9 : 11;
                        prevByte = out[outPos - rep0 - 1];
                        out[outPos++] = prevByte;
                        continue;
                    }
                } else {
                    let dist;
                    if (decodeBit(isRepG1, state) === 0) {
                        dist = rep1;
                    } else {
                        if (decodeBit(isRepG2, state) === 0) {
                            dist = rep2;
                        } else {
                            dist = rep3;
                            rep3 = rep2;
                        }
                        rep2 = rep1;
                    }
                    rep1 = rep0;
                    rep0 = dist;
                }
                len = decodeRepLen(posState);
                state = state < 7 ? 8 : 11;
            } else {
                rep3 = rep2;
                rep2 = rep1;
                rep1 = rep0;
                len = decodeLen(posState);
                state = state < 7 ? 7 : 10;
                const lenToPosState = len - 2 < 4 ? len - 2 : 3;
                const posSlot = decodeBitTree(posSlotDecoder[lenToPosState], 6);
                if (posSlot < 4) {
                    rep0 = posSlot;
                } else {
                    const numDirectBits = (posSlot >>> 1) - 1;
                    rep0 = ((2 | (posSlot & 1)) << numDirectBits) >>> 0;
                    if (posSlot < 14) {
                        rep0 = (rep0 + reverseDecodeBitTree(specPosDecoders[posSlot], numDirectBits)) >>> 0;
                    } else {
                        rep0 =
                            (rep0 + ((decodeDirectBits(numDirectBits - 4) << 4) >>> 0)) >>> 0;
                        rep0 = (rep0 + reverseDecodeBitTree(posAlignDecoder, 4)) >>> 0;
                        if (rep0 === 0xffffffff) {
                            break; // EOS marker
                        }
                    }
                }
            }

            if (rep0 >= outPos) {
                throw new Error(`LZMA corrupt match distance ${rep0 + 1} at outPos=${outPos}`);
            }
            const limit = Math.min(outSize, outPos + len);
            for (; outPos < limit; outPos++) {
                prevByte = out[outPos - rep0 - 1];
                out[outPos] = prevByte;
            }
        }
    }

    if (outPos !== outSize) {
        throw new Error(`LZMA decoded ${outPos} bytes, expected ${outSize}`);
    }
    return out;
}

export function decompressSwf(rawBuf, label = '<swf>') {
    if (!Buffer.isBuffer(rawBuf) || rawBuf.length < 12) {
        throw new Error(`${label}: file too small to be a valid SWF (${rawBuf?.length ?? 0} bytes)`);
    }
    const magic = rawBuf.subarray(0, 3).toString('ascii');
    const version = rawBuf[3];
    const uncompressedLen = rawBuf.readUInt32LE(4);
    if (version < 9) {
        throw new Error(`${label}: expected AS3 SWF version >= 9, got ${version}`);
    }
    if (uncompressedLen < 12) {
        throw new Error(`${label}: invalid SWF uncompressed length ${uncompressedLen}`);
    }

    let body;
    if (magic === 'FWS') {
        body = rawBuf.subarray(8);
    } else if (magic === 'CWS') {
        body = zlib.inflateSync(rawBuf.subarray(8));
    } else if (magic === 'ZWS') {
        if (rawBuf.length < 17) {
            throw new Error(`${label}: truncated ZWS header (${rawBuf.length} bytes)`);
        }
        const compressedLen = rawBuf.readUInt32LE(8);
        if (17 + compressedLen !== rawBuf.length) {
            throw new Error(
                `${label}: ZWS compressed length mismatch (header=${compressedLen}, actual=${rawBuf.length - 17})`,
            );
        }
        const props = rawBuf.subarray(12, 17);
        const lzmaStream = rawBuf.subarray(17);
        body = decodeLzma1(props, lzmaStream, uncompressedLen - 8);
    } else {
        throw new Error(`${label}: unrecognized SWF signature "${magic}"`);
    }

    if (body.length + 8 !== uncompressedLen) {
        throw new Error(
            `${label}: uncompressed size mismatch (decoded=${body.length + 8}, header=${uncompressedLen})`,
        );
    }
    return { magic, version, uncompressedLen, body };
}

function readCString(buf, pos) {
    let end = pos;
    while (end < buf.length && buf[end] !== 0) end++;
    if (end >= buf.length) {
        throw new Error(`Unterminated C-string at offset ${pos}`);
    }
    return { str: buf.subarray(pos, end).toString('utf8'), next: end + 1 };
}

function skipMatrix(buf, byteOffset) {
    let bp = byteOffset * 8;
    function ub(n) {
        let v = 0;
        for (let i = 0; i < n; i++) {
            v = (v << 1) | ((buf[bp >> 3] >> (7 - (bp & 7))) & 1);
            bp++;
        }
        return v;
    }
    if (ub(1)) {
        const nb = ub(5);
        ub(nb);
        ub(nb);
    }
    if (ub(1)) {
        const nb = ub(5);
        ub(nb);
        ub(nb);
    }
    const tnb = ub(5);
    ub(tnb);
    ub(tnb);
    return Math.ceil(bp / 8);
}

function skipCxformWithAlpha(buf, byteOffset) {
    let bp = byteOffset * 8;
    function ub(n) {
        let v = 0;
        for (let i = 0; i < n; i++) {
            v = (v << 1) | ((buf[bp >> 3] >> (7 - (bp & 7))) & 1);
            bp++;
        }
        return v;
    }
    const hasAdd = ub(1);
    const hasMult = ub(1);
    const nb = ub(4);
    if (hasMult) {
        ub(nb);
        ub(nb);
        ub(nb);
        ub(nb);
    }
    if (hasAdd) {
        ub(nb);
        ub(nb);
        ub(nb);
        ub(nb);
    }
    return Math.ceil(bp / 8);
}

function parseAbcClasses(abcBuf, abcClasses) {
    let p = 0;
    function readU30() {
        let res = 0;
        let sh = 0;
        for (let i = 0; i < 5; i++) {
            if (p >= abcBuf.length) throw new Error('Unexpected EOF in ABC u30');
            const b = abcBuf[p++];
            res |= (b & 0x7f) << sh;
            if (!(b & 0x80)) break;
            sh += 7;
        }
        return res >>> 0;
    }

    p += 4; // minor, major
    const ic = readU30();
    for (let i = 1; i < ic; i++) readU30();
    const uc = readU30();
    for (let i = 1; i < uc; i++) readU30();
    const dc = readU30();
    for (let i = 1; i < dc; i++) p += 8;

    const sc = readU30();
    const strings = [''];
    for (let i = 1; i < sc; i++) {
        const l = readU30();
        strings.push(abcBuf.subarray(p, p + l).toString('utf8'));
        p += l;
    }

    const nc = readU30();
    const namespaces = [{ kind: 0, name: '' }];
    for (let i = 1; i < nc; i++) {
        const kind = abcBuf[p++];
        const ni = readU30();
        namespaces.push({ kind, name: strings[ni] || '' });
    }

    const nsc = readU30();
    const nsSets = [[]];
    for (let i = 1; i < nsc; i++) {
        const c = readU30();
        const set = [];
        for (let j = 0; j < c; j++) set.push(readU30());
        nsSets.push(set);
    }

    const mc = readU30();
    const mns = [null];
    for (let i = 1; i < mc; i++) {
        const k = abcBuf[p++];
        if (k === 0x07 || k === 0x0d) {
            mns.push({ k, ns: readU30(), nm: readU30() });
        } else if (k === 0x0f || k === 0x10) {
            mns.push({ k, nm: readU30() });
        } else if (k === 0x11 || k === 0x12) {
            mns.push({ k });
        } else if (k === 0x09 || k === 0x0e) {
            mns.push({ k, nm: readU30(), nss: readU30() });
        } else if (k === 0x1b || k === 0x1c) {
            mns.push({ k, nss: readU30() });
        } else if (k === 0x1d) {
            const q = readU30();
            const c = readU30();
            const ps = [];
            for (let j = 0; j < c; j++) ps.push(readU30());
            mns.push({ k, q, ps });
        } else {
            throw new Error(`Unknown ABC multiname kind 0x${k.toString(16)}`);
        }
    }

    function fmtMn(idx) {
        if (!idx || !mns[idx]) return '*';
        const m = mns[idx];
        if (m.k === 0x07 || m.k === 0x0d) {
            const nsn = namespaces[m.ns]?.name || '';
            return nsn ? `${nsn}.${strings[m.nm]}` : strings[m.nm];
        }
        if (m.k === 0x09 || m.k === 0x0e) {
            const shortName = strings[m.nm] || '*';
            const set = nsSets[m.nss] || [];
            for (const nsIdx of set) {
                const nsn = namespaces[nsIdx]?.name || '';
                if (nsn) return `${nsn}.${shortName}`;
            }
            return shortName;
        }
        if (m.k === 0x1d) {
            return `${fmtMn(m.q)}.<${m.ps.map(fmtMn).join(',')}>`;
        }
        return strings[m.nm] || '*';
    }

    const methc = readU30();
    for (let i = 0; i < methc; i++) {
        const pc = readU30();
        readU30();
        for (let j = 0; j < pc; j++) readU30();
        readU30();
        const fl = abcBuf[p++];
        if (fl & 0x08) {
            const oc = readU30();
            for (let j = 0; j < oc; j++) {
                readU30();
                p++;
            }
        }
        if (fl & 0x80) {
            for (let j = 0; j < pc; j++) readU30();
        }
    }

    const metac = readU30();
    for (let i = 0; i < metac; i++) {
        readU30();
        const c = readU30();
        for (let j = 0; j < c; j++) {
            readU30();
            readU30();
        }
    }

    const clsc = readU30();
    for (let i = 0; i < clsc; i++) {
        const nm = fmtMn(readU30());
        const sup = fmtMn(readU30());
        const fl = abcBuf[p++];
        if (fl & 0x08) readU30();
        const ic2 = readU30();
        const intfs = [];
        for (let j = 0; j < ic2; j++) intfs.push(fmtMn(readU30()));
        readU30(); // iinit
        const tc = readU30();
        const slots = new Map();
        for (let t = 0; t < tc; t++) {
            const tmn = mns[readU30()];
            const propName = tmn ? strings[tmn.nm] || '' : '';
            const propNs = tmn && tmn.ns ? namespaces[tmn.ns]?.name || '' : '';
            const kb = abcBuf[p++];
            const k = kb & 0x0f;
            const a = (kb >> 4) & 0x0f;
            if (k === 0 || k === 6) {
                readU30(); // slot_id
                const typ = fmtMn(readU30());
                const vi = readU30();
                if (vi !== 0) p++;
                if (!propNs) slots.set(propName, typ); // public instance slot
            } else {
                readU30();
                readU30();
            }
            if (a & 0x04) {
                const c = readU30();
                for (let m = 0; m < c; m++) readU30();
            }
        }
        abcClasses.set(nm, { superName: sup, intfs, slots });
    }
}

/**
 * Validates SWF binary integrity, dictionary references, ABC classes, SymbolClass bindings,
 * and timeline child instance vs AS3 declared slot type compatibility (preventing Error #1034).
 */
export function verifySwfBuffer(rawBuf, options = {}) {
    const label = options.label || '<swf>';
    const { magic, version, uncompressedLen, body } = decompressSwf(rawBuf, label);

    let bitPos = 0;
    function readUB(n) {
        let val = 0;
        for (let i = 0; i < n; i++) {
            val = (val << 1) | ((body[bitPos >> 3] >> (7 - (bitPos & 7))) & 1);
            bitPos++;
        }
        return val;
    }
    const nbits = readUB(5);
    readUB(nbits);
    readUB(nbits);
    readUB(nbits);
    readUB(nbits);
    let offset = Math.ceil(bitPos / 8);

    if (offset + 4 > body.length) {
        throw new Error(`${label}: truncated SWF frame header`);
    }
    const frameRate = body.readUInt16LE(offset) / 256;
    offset += 2;
    const frameCount = body.readUInt16LE(offset);
    offset += 2;
    if (frameRate <= 0 || frameCount < 1) {
        throw new Error(`${label}: invalid frameRate=${frameRate} or frameCount=${frameCount}`);
    }

    const errors = [];
    const definedChars = new Map(); // charId -> tag code
    const sprites = new Map(); // charId -> [{ depth, refId, instName }]
    const symbolById = new Map(); // charId -> className
    const idsBySymbol = new Map(); // className -> [charId]
    const abcClasses = new Map(); // className -> { superName, intfs, slots }

    let hasFileAttributesAs3 = false;
    let sawEndTag = false;
    let tagCount = 0;

    while (offset < body.length) {
        if (offset + 2 > body.length) {
            errors.push(`Truncated tag header at offset ${offset}`);
            break;
        }
        const cl = body.readUInt16LE(offset);
        offset += 2;
        const code = cl >> 6;
        let len = cl & 0x3f;
        if (len === 0x3f) {
            if (offset + 4 > body.length) {
                errors.push(`Truncated long tag length at offset ${offset}`);
                break;
            }
            len = body.readInt32LE(offset);
            offset += 4;
        }
        if (len < 0 || offset + len > body.length) {
            errors.push(`Tag #${tagCount} (code=${code}) has out-of-bounds length ${len}`);
            break;
        }
        const payload = body.subarray(offset, offset + len);
        offset += len;
        tagCount++;

        if (code === 69 && len >= 4) {
            const flags = payload.readUInt32LE(0);
            if (flags & 0x08) hasFileAttributesAs3 = true;
        }

        if (DEF_CHAR_TAGS.has(code)) {
            if (len < 2) {
                errors.push(`Character tag #${tagCount} (code=${code}) too short`);
                continue;
            }
            const cid = payload.readUInt16LE(0);
            if (definedChars.has(cid)) {
                errors.push(`Duplicate CharacterID ${cid} defined by tag code=${code}`);
            }
            definedChars.set(cid, code);

            if (code === 39) {
                const children = [];
                let sp = 4;
                let spriteEnded = false;
                while (sp < payload.length) {
                    if (sp + 2 > payload.length) {
                        errors.push(`DefineSprite #${cid}: truncated nested tag header`);
                        break;
                    }
                    const scl = payload.readUInt16LE(sp);
                    sp += 2;
                    const scode = scl >> 6;
                    let slen = scl & 0x3f;
                    if (slen === 0x3f) {
                        if (sp + 4 > payload.length) {
                            errors.push(`DefineSprite #${cid}: truncated long nested tag`);
                            break;
                        }
                        slen = payload.readInt32LE(sp);
                        sp += 4;
                    }
                    if (slen < 0 || sp + slen > payload.length) {
                        errors.push(`DefineSprite #${cid}: invalid nested tag length ${slen}`);
                        break;
                    }
                    const spay = payload.subarray(sp, sp + slen);
                    sp += slen;

                    if (scode === 26) {
                        const flags = spay[0];
                        const depth = spay.readUInt16LE(1);
                        let p = 3;
                        let refId = null;
                        if (flags & 0x02) {
                            refId = spay.readUInt16LE(p);
                            p += 2;
                            if (!definedChars.has(refId)) {
                                errors.push(
                                    `DefineSprite #${cid}: PlaceObject2 references undefined CharacterID ${refId}`,
                                );
                            }
                        }
                        if (flags & 0x04) p = skipMatrix(spay, p);
                        if (flags & 0x08) p = skipCxformWithAlpha(spay, p);
                        if (flags & 0x10) p += 2;
                        let instName = null;
                        if (flags & 0x20) {
                            const r = readCString(spay, p);
                            instName = r.str;
                        }
                        if (instName || refId !== null) {
                            children.push({ depth, refId, instName });
                        }
                    } else if (scode === 70) {
                        const flags1 = spay[0];
                        const flags2 = spay[1];
                        const depth = spay.readUInt16LE(2);
                        let p = 4;
                        if (flags2 & 0x08 || (flags2 & 0x10 && flags1 & 0x02)) {
                            p = readCString(spay, p).next;
                        }
                        let refId = null;
                        if (flags1 & 0x02) {
                            refId = spay.readUInt16LE(p);
                            p += 2;
                            if (!definedChars.has(refId)) {
                                errors.push(
                                    `DefineSprite #${cid}: PlaceObject3 references undefined CharacterID ${refId}`,
                                );
                            }
                        }
                        if (flags1 & 0x04) p = skipMatrix(spay, p);
                        if (flags1 & 0x08) p = skipCxformWithAlpha(spay, p);
                        if (flags1 & 0x10) p += 2;
                        let instName = null;
                        if (flags1 & 0x20) {
                            const r = readCString(spay, p);
                            instName = r.str;
                        }
                        if (instName || refId !== null) {
                            children.push({ depth, refId, instName });
                        }
                    } else if (scode === 0) {
                        spriteEnded = true;
                        break;
                    }
                }
                if (!spriteEnded) {
                    errors.push(`DefineSprite #${cid}: missing nested End tag`);
                }
                sprites.set(cid, children);
            }
        } else if (code === 73 || code === 74 || code === 78 || code === 88) {
            const refId = payload.readUInt16LE(0);
            if (!definedChars.has(refId)) {
                errors.push(`Tag code=${code} references undefined CharacterID ${refId}`);
            }
        } else if (code === 76) {
            let p = 0;
            const num = payload.readUInt16LE(p);
            p += 2;
            for (let i = 0; i < num; i++) {
                const cid = payload.readUInt16LE(p);
                p += 2;
                const r = readCString(payload, p);
                p = r.next;
                if (cid !== 0 && !definedChars.has(cid)) {
                    errors.push(`SymbolClass "${r.str}" references undefined CharacterID ${cid}`);
                }
                if (symbolById.has(cid)) {
                    errors.push(
                        `CharacterID ${cid} bound to multiple classes: "${symbolById.get(cid)}" and "${r.str}"`,
                    );
                }
                symbolById.set(cid, r.str);
                if (!idsBySymbol.has(r.str)) idsBySymbol.set(r.str, []);
                idsBySymbol.get(r.str).push(cid);
            }
        } else if (code === 82) {
            const r = readCString(payload, 4);
            parseAbcClasses(payload.subarray(r.next), abcClasses);
        } else if (code === 72) {
            parseAbcClasses(payload, abcClasses);
        } else if (code === 0) {
            sawEndTag = true;
            if (offset !== body.length) {
                errors.push(`Trailing ${body.length - offset} byte(s) after SWF End tag`);
            }
            break;
        }
    }

    if (!sawEndTag) {
        errors.push('Missing SWF End tag');
    }
    if (!hasFileAttributesAs3) {
        errors.push('FileAttributes tag missing ActionScript3 flag');
    }
    if (abcClasses.size === 0) {
        errors.push('No AS3 classes found in DoABC/DoABC2');
    }

    const mainClass = symbolById.get(0);
    if (!mainClass) {
        errors.push('SymbolClass is missing root document class binding (CharacterID 0)');
    } else {
        if (options.expectedMainClass && mainClass !== options.expectedMainClass) {
            errors.push(`Expected document class "${options.expectedMainClass}", got "${mainClass}"`);
        }
        if (!abcClasses.has(mainClass)) {
            errors.push(`Document class "${mainClass}" not found in DoABC`);
        }
    }

    for (const [clsName, cids] of idsBySymbol) {
        if (cids.length > 1) {
            errors.push(`Class "${clsName}" is bound to multiple CharacterIDs: [${cids.join(', ')}]`);
        }
        if (!abcClasses.has(clsName)) {
            errors.push(`SymbolClass "${clsName}" (Char #${cids[0]}) has no matching class definition in DoABC`);
        }
    }

    if (options.requireUiSymbols) {
        for (const reqSym of CORE_UI_SYMBOLS) {
            if (!idsBySymbol.has(reqSym)) {
                errors.push(`Missing required UI SymbolClass binding "${reqSym}"`);
            }
        }
    }

    function getInheritedSlots(clsName) {
        const res = new Map();
        let cur = clsName;
        const visited = new Set();
        while (cur && abcClasses.has(cur) && !visited.has(cur)) {
            visited.add(cur);
            const info = abcClasses.get(cur);
            for (const [prop, typ] of info.slots) {
                if (!res.has(prop)) res.set(prop, { type: typ, declaredIn: cur });
            }
            cur = info.superName;
        }
        return res;
    }

    function isAssignableTo(sub, target, visited = new Set()) {
        if (!sub || visited.has(sub)) return false;
        if (sub === target) return true;
        visited.add(sub);
        const info = abcClasses.get(sub);
        if (!info) return false;
        if (info.superName && isAssignableTo(info.superName, target, visited)) return true;
        for (const intf of info.intfs) {
            if (isAssignableTo(intf, target, visited)) return true;
        }
        return false;
    }

    // Check every SymbolClass-bound DefineSprite for timeline child vs AS3 declared slot type mismatches (Error #1034).
    for (const [cid, clsName] of symbolById) {
        if (cid === 0) continue;
        const children = sprites.get(cid);
        if (!children) continue;
        const slots = getInheritedSlots(clsName);
        const byName = new Map();
        const depthChar = new Map();
        for (const ch of children) {
            if (ch.refId !== null) depthChar.set(ch.depth, ch.refId);
            const effId = ch.refId !== null ? ch.refId : depthChar.get(ch.depth);
            if (ch.instName && effId !== undefined) {
                if (!byName.has(ch.instName)) byName.set(ch.instName, new Set());
                byName.get(ch.instName).add(effId);
            }
        }

        for (const [instName, refIds] of byName) {
            const slot = slots.get(instName);
            if (!slot || BUILTIN_DISPLAY_TYPES.has(slot.type)) continue;
            for (const refId of refIds) {
                const boundClass = symbolById.get(refId);
                if (!boundClass || !isAssignableTo(boundClass, slot.type)) {
                    const targetIds = idsBySymbol.get(slot.type) || [];
                    errors.push(
                        `Timeline slot type mismatch (Error #1034): Sprite #${cid} (${clsName}) child "${instName}" ` +
                            `is declared as ${slot.type} (in ${slot.declaredIn}), but places Char #${refId} ` +
                            `bound to ${boundClass || '<unbound MovieClip>'} ` +
                            `(${slot.type} is bound to Char [${targetIds.join(', ')}])`,
                    );
                }
            }
        }
    }

    if (errors.length > 0) {
        throw new Error(
            `${label} failed SWF verification (${errors.length} error(s)):\n  - ${errors.slice(0, 20).join('\n  - ')}` +
                (errors.length > 20 ? `\n  ... and ${errors.length - 20} more` : ''),
        );
    }

    return {
        magic,
        version,
        uncompressedLen,
        tagCount,
        definedChars: definedChars.size,
        symbols: symbolById.size,
        classes: abcClasses.size,
        mainClass,
    };
}

export function verifySwfFile(filePath, options = {}) {
    const raw = fs.readFileSync(filePath);
    return verifySwfBuffer(raw, {
        label: options.label || path.basename(filePath),
        ...options,
    });
}

const isCliEntry =
    process.argv[1] && path.resolve(process.argv[1]) === path.resolve(fileURLToPath(import.meta.url));

if (isCliEntry) {
    const args = process.argv.slice(2);
    const requireUi = args.includes('--require-ui');
    const positional = args.filter((a) => !a.startsWith('--'));
    if (positional.length < 1 || positional.length > 2) {
        console.error('Usage: node tests/verify-swf.mjs <swf-path> [expected-main-class] [--require-ui]');
        process.exit(2);
    }
    const [swfPath, expectedMainClass] = positional;
    try {
        const info = verifySwfFile(swfPath, {
            label: swfPath,
            expectedMainClass: expectedMainClass || undefined,
            requireUiSymbols: requireUi,
        });
        console.log(
            `[verify-swf] OK ${swfPath} (${info.magic} v${info.version}, main=${info.mainClass}, ` +
                `chars=${info.definedChars}, symbols=${info.symbols}, classes=${info.classes})`,
        );
    } catch (err) {
        console.error(`[verify-swf] FAIL ${err.message}`);
        process.exit(1);
    }
}
