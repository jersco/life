// Puts the light that all shaders share (light.part.wgsl.txt) into each shader of a folder that has its marks, from
// "// ---- The light:" to "// ---- End of the light.": a shader cannot name another file. An app does the same for its own.
//   node scripts/light.mjs [FOLDER]
import { readFileSync, readdirSync, writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
const life = join(dirname(fileURLToPath(import.meta.url)), '..')
const folder = process.argv[2] ?? life
const part = readFileSync(join(life, 'light.part.wgsl.txt'), 'utf8').trimEnd()
for (const name of readdirSync(folder).filter((f) => f.endsWith('.wgsl'))) {
    const was = readFileSync(join(folder, name), 'utf8')
    const now = was.replace(/\/\/ ---- The light:[\s\S]*?\/\/ ---- End of the light\./, () => part)
    if (now !== was) { writeFileSync(join(folder, name), now); console.log(name) }
}
