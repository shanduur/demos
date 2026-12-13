// Turns the OSC sentinel printed by demo.sh's `mark` into asciicast v2 marker events.
import { readFileSync, writeFileSync } from 'node:fs'

const SENTINEL = '\u001b]1337;TalosConMarker\u0007'
const [src, dst] = process.argv.slice(2)
const [header, ...events] = readFileSync(src, 'utf8').trim().split('\n')
const out = [header]

for (const line of events) {
  const [t, type, data] = JSON.parse(line)
  if (type !== 'o' || !data.includes(SENTINEL)) {
    out.push(line)
    continue
  }
  const rest = data.split(SENTINEL).join('')
  if (rest)
    out.push(JSON.stringify([t, 'o', rest]))
  out.push(JSON.stringify([t, 'm', '']))
}

writeFileSync(dst, `${out.join('\n')}\n`)
console.log(`markers: ${out.filter(l => JSON.parse(l)[1] === "m").length}`)
