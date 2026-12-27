// Writes `data`, rows of `channels` numbers a pixel from 0 to 255 (1 grey, 3 colour, 4 colour and alpha), as a PNG.
import { writeFileSync } from 'node:fs'
import { crc32, deflateSync } from 'node:zlib'
const chunk = (name, data) => {
    const body = Buffer.concat([Buffer.from(name), data]), all = Buffer.alloc(body.length + 8)
    all.writeUInt32BE(data.length, 0)
    body.copy(all, 4)
    all.writeUInt32BE(crc32(body), body.length + 4)
    return all
}
export const png = (file, wide, high, channels, data) => {
    const row = wide * channels, rows = Buffer.alloc((row + 1) * high)
    for (let y = 0; y < high; y++) for (let i = 0; i < row; i++) {
        // Each number less the one of the pixel before: smooth pictures are half as large so.
        const now = Math.max(0, Math.min(255, Math.round(data[y * row + i]))), was = i < channels ? 0 : Math.max(0, Math.min(255, Math.round(data[y * row + i - channels])))
        rows[y * (row + 1)] = 1
        rows[y * (row + 1) + 1 + i] = (now - was) & 255
    }
    const head = Buffer.alloc(13)
    head.writeUInt32BE(wide, 0)
    head.writeUInt32BE(high, 4)
    head[8] = 8
    head[9] = { 1: 0, 3: 2, 4: 6 }[channels]
    writeFileSync(file, Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', head), chunk('IDAT', deflateSync(rows, { level: 9 })), chunk('IEND', Buffer.alloc(0))]))
}
