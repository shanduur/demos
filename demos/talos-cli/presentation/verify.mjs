import { chromium } from 'playwright-chromium'
import { PDFDocument } from 'pdf-lib'
import { readFile } from 'node:fs/promises'

const pdf = await PDFDocument.load(await readFile('talos-cli-workshop.pdf'))
if (pdf.getPageCount() !== 28) throw new Error(`Expected 28 PDF pages, got ${pdf.getPageCount()}`)
console.log(`PDF pages: ${pdf.getPageCount()}`)
const browser = await chromium.launch({ headless: true })
const page = await browser.newPage({ viewport: { width: 1280, height: 720 }, deviceScaleFactor: 1 })
for (const n of Array.from({ length: 28 }, (_, i) => i + 1)) {
  await page.goto(`http://localhost:3035/${n}`)
  const slide = page.locator('.slidev-layout:visible').first()
  await slide.waitFor()
  if ([1, 6, 9, 10, 11, 13, 14, 18, 23, 25, 26, 27, 28].includes(n))
    await page.screenshot({ path: `qa-slide-${n}.png` })
  const overflow = await slide.evaluate(el => [...el.querySelectorAll('pre, .big-command')]
    .filter(node => node.scrollWidth > node.clientWidth + 2)
    .map(node => `${node.scrollWidth}/${node.clientWidth}: ${node.textContent.slice(0, 60)}`))
  if (overflow.length) throw new Error(`Slide ${n} horizontal overflow: ${overflow.join('; ')}`)
  const vertical = await slide.evaluate(el => ({ scroll: el.scrollHeight, client: el.clientHeight }))
  if (vertical.scroll > vertical.client + 2)
    throw new Error(`Slide ${n} vertical overflow: ${vertical.scroll}/${vertical.client}`)
  const text = await slide.innerText()
  console.log(`${n}: ${text.replaceAll('\n', ' ').slice(0, 90)}`)
}
await browser.close()
