// Puts the parts that shaders share (light, lamps, herd, bones, shapes: the files NAME.part.wgsl.txt) into each shader of a folder
// that has their marks, from "// ---- The NAME:" to "// ---- End of the NAME.": a shader cannot name another file. An app
// does the same for its own.
//   node scripts/parts.mjs [FOLDER]
import { readFileSync, readdirSync, writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
const life = join(dirname(fileURLToPath(import.meta.url)), '..')
const folder = process.argv[2] ?? life
const isPart = (f) => f.endsWith('.part.wgsl.txt')
const parts = new Map(readdirSync(life).filter(isPart).map((f) => [f.split('.')[0], readFileSync(join(life, f), 'utf8').trimEnd()]))
const filled = (text, but) => [...parts].reduce((now, [part, own]) => part === but ? now : now.replace(new RegExp(`// ---- The ${part}:[\\s\\S]*?// ---- End of the ${part}\\.`), () => own), text)
// A part may have others in it: those first.
for (const [part, own] of parts) {
    const now = filled(own, part)
    if (now !== own) { parts.set(part, now); writeFileSync(join(life, `${part}.part.wgsl.txt`), `${now}\n`); console.log(part) }
}
for (const name of readdirSync(folder).filter((f) => f.endsWith('.wgsl'))) {
    const was = readFileSync(join(folder, name), 'utf8'), now = filled(was)
    if (now !== was) { writeFileSync(join(folder, name), now); console.log(name) }
}
