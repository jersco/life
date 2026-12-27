// Puts the parts that shaders share (light, lamps, herd, bones: the files NAME.part.wgsl.txt) into each shader of a folder
// that has their marks, from "// ---- The NAME:" to "// ---- End of the NAME.": a shader cannot name another file. An app
// does the same for its own.
//   node scripts/parts.mjs [FOLDER]
import { readFileSync, readdirSync, writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
const life = join(dirname(fileURLToPath(import.meta.url)), '..')
const folder = process.argv[2] ?? life
const parts = readdirSync(life).filter((f) => f.endsWith('.part.wgsl.txt')).map((f) => [f.split('.')[0], readFileSync(join(life, f), 'utf8').trimEnd()])
for (const name of readdirSync(folder).filter((f) => f.endsWith('.wgsl'))) {
    const was = readFileSync(join(folder, name), 'utf8')
    let now = was
    for (const [part, text] of parts) now = now.replace(new RegExp(`// ---- The ${part}:[\\s\\S]*?// ---- End of the ${part}\\.`), () => text)
    if (now !== was) { writeFileSync(join(folder, name), now); console.log(name) }
}
