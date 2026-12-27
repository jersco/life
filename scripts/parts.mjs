// Puts the parts that shaders share (light, lamps, herd, bones, shapes: the files NAME.part.wgsl.txt) into each shader of a folder
// that has their marks, from "// ---- The NAME:" to "// ---- End of the NAME.": a shader cannot name another file. An app
// does the same for its own shaders, and may have parts of its own beside them.
//   node scripts/parts.mjs [FOLDER]
import { readFileSync, readdirSync, writeFileSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
const life = resolve(dirname(fileURLToPath(import.meta.url)), '..')
const folder = resolve(process.argv[2] ?? life)
const partsIn = (dir) => readdirSync(dir).filter((f) => f.endsWith('.part.wgsl.txt')).map((f) => [f.split('.')[0], { path: join(dir, f), text: readFileSync(join(dir, f), 'utf8').trimEnd() }])
const parts = new Map([...partsIn(life), ...(folder === life ? [] : partsIn(folder))])
const filled = (text, but) => [...parts].reduce((now, [name, part]) => name === but ? now : now.replace(new RegExp(`// ---- The ${name}:[\\s\\S]*?// ---- End of the ${name}\\.`), () => part.text), text)
// A part may have others in it: those first.
for (const [name, part] of parts) {
    const now = filled(part.text, name)
    if (now !== part.text) { part.text = now; writeFileSync(part.path, `${now}\n`); console.log(name) }
}
for (const name of readdirSync(folder).filter((f) => f.endsWith('.wgsl'))) {
    const was = readFileSync(join(folder, name), 'utf8'), now = filled(was)
    if (now !== was) { writeFileSync(join(folder, name), now); console.log(name) }
}
