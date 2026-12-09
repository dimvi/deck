// design/tokens.js (single source of tokens) → Sources/DeckApp/Design/Tokens.swift
// Run: node tools/gen-tokens.mjs
import fs from 'node:fs';
import vm from 'node:vm';

const root = new URL('..', import.meta.url);
const src = fs.readFileSync(new URL('design/tokens.js', root), 'utf8');
const ctx = { document: { head: { insertAdjacentHTML() {} } } };
vm.createContext(ctx);
vm.runInContext(src + '\n;globalThis.__t = {PRIMITIVE, SEMANTIC, MATERIAL, TYPE, SPACE, RADIUS, MOTION, COMPONENT};', ctx);
const { PRIMITIVE, SEMANTIC, MATERIAL, TYPE, SPACE, RADIUS, MOTION, COMPONENT } = ctx.__t;

const name = k => k.replace(/-(\d)-(\d)/g, '$1_$2').replace(/-(\w)/g, (_, c) => c.toUpperCase());
const num = n => { const s = String(+(+n).toFixed(4)); return s.includes('.') ? s : s + '.0'; };

function rgba(v) {
  if (PRIMITIVE[v]) v = PRIMITIVE[v];
  let m = /^#([0-9a-f]{6})$/i.exec(v);
  if (m) { const h = parseInt(m[1], 16); return [(h >> 16) / 255, ((h >> 8) & 255) / 255, (h & 255) / 255, 1]; }
  m = /^rgba\(([^)]+)\)$/.exec(v);
  if (m) { const [r, g, b, a] = m[1].split(',').map(Number); return [r / 255, g / 255, b / 255, a]; }
  return null;
}
const rgbaSwift = c => `DeckRGBA(r: ${num(c[0])}, g: ${num(c[1])}, b: ${num(c[2])}, a: ${num(c[3])})`;

function shadow(v) {
  return v.split(/,(?![^(]*\))/).map(s => s.trim()).filter(s => !s.startsWith('inset')).map(s => {
    const m = /^(-?[\d.]+)(?:px)? (-?[\d.]+)(?:px)? (-?[\d.]+)(?:px)?(?: (-?[\d.]+)(?:px)?)? (rgba\([^)]+\))$/.exec(s);
    if (!m) throw new Error('Could not parse shadow: ' + s);
    return `DeckShadowLayer(x: ${num(m[1])}, y: ${num(m[2])}, blur: ${num(m[3])}, spread: ${num(m[4] || 0)}, color: ${rgbaSwift(rgba(m[5]))})`;
  });
}

const out = [];
const p = s => out.push(s);
p('// Generated file. Do not edit; change design/tokens.js and run `node tools/gen-tokens.mjs`.');
p('import AppKit');
p('import SwiftUI');
p('');
p('// Layer 1 · primitive tokens');
p('enum DeckPalette {');
for (const k of Object.keys(PRIMITIVE)) p(`    static let ${name(k)} = ${rgbaSwift(rgba(k))}`);
p('}');
p('');
p('// Layer 2 · semantic tokens (light/dark)');
p('extension Color {');
p('    enum deck {');
const shadows = [];
for (const [k, [l, d, use]] of Object.entries(SEMANTIC)) {
  if (/^(0 |inset)/.test(l)) { shadows.push([k, l, d, use]); continue; }
  p(`        /// ${use}`);
  p(`        static let ${name(k)} = Color.deckDynamic(light: ${rgbaSwift(rgba(l))}, dark: ${rgbaSwift(rgba(d))})`);
}
// Color aliases among component tokens
for (const [k, v] of Object.entries(COMPONENT)) {
  const m = /^var\(--([a-z0-9-]+)\)$/.exec(v);
  if (m && SEMANTIC[m[1]] && !/^(0 |inset)/.test(SEMANTIC[m[1]][0])) p(`        static var ${name(k)}: Color { ${name(m[1])} }`);
}
p('    }');
p('}');
p('');
p('enum DeckShadow {');
for (const [k, l, d, use] of shadows) {
  p(`    /// ${use}`);
  const sn = k.replace(/^shadow-/, '');
  p(`    static let ${/^\d/.test(sn) ? 'level' + sn : name(sn)} = DeckShadowSet(`);
  p(`        light: [${shadow(l).join(', ')}],`);
  p(`        dark: [${shadow(d).join(', ')}])`);
}
p('}');
p('');
p('enum DeckMaterial {');
for (const [k, [m, bl, fb, use]] of Object.entries(MATERIAL)) {
  p(`    /// ${use}. Solid fallback: ${fb}`);
  p(`    static let ${name(k.slice(4))} = DeckMaterialSpec(material: ${m}, blending: ${bl}, fallback: Color.deck.${name(fb)})`);
}
p('}');
p('');
p('enum DeckType {');
for (const [k, [f, ls, use]] of Object.entries(TYPE)) {
  const m = /^(\d+) ([\d.]+)px\/([\d.]+)px var\(--font-(ui|mono)\)$/.exec(f);
  const size = +m[2];
  const em = parseFloat(ls) || 0;
  p(`    /// ${use}`);
  p(`    static let ${name(k)} = DeckTextStyle(weight: ${m[1]}, size: ${num(size)}, lineHeight: ${num(m[3])}, tracking: ${num(em * size)}, mono: ${m[4] === 'mono'})`);
}
p('}');
p('');
p('// Spacing · radii · motion · component sizes (pt, seconds)');
p('enum DeckToken {');
const numeric = {};
for (const [k, v] of Object.entries({ ...SPACE, ...RADIUS })) { numeric[k] = parseFloat(v); p(`    static let ${name(k)}: CGFloat = ${num(parseFloat(v))}`); }
for (const [k, v] of Object.entries(MOTION)) {
  if (v.endsWith('ms')) p(`    static let ${name(k)}: Double = ${num(parseFloat(v) / 1000)}`);
  const m = /^cubic-bezier\(([^)]+)\)$/.exec(v);
  if (m) p(`    static let ${name(k)} = DeckCurve(${m[1].split(',').map((x, i) => `${['c0x', 'c0y', 'c1x', 'c1y'][i]}: ${num(x)}`).join(', ')})`);
}
for (const [k, v] of Object.entries(COMPONENT)) {
  let m;
  if ((m = /^([\d.]+)px$/.exec(v))) p(`    static let ${name(k)}: CGFloat = ${num(m[1])}`);
  else if ((m = /^var\(--([a-z0-9-]+)\)$/.exec(v)) && (m[1] in SPACE || m[1] in RADIUS || m[1] in COMPONENT)) p(`    static let ${name(k)}: CGFloat = ${name(m[1])}`);
}
p('}');
p('');

const dst = new URL('Sources/DeckApp/Design/Tokens.swift', root);
fs.writeFileSync(dst, out.join('\n'));
console.log('Generated:', dst.pathname, `(${out.length} lines)`);
