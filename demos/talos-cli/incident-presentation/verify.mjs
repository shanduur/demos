import { chromium } from 'playwright-chromium'
import { PDFDocument } from 'pdf-lib'
import { readFile, mkdir } from 'node:fs/promises'

const expected = 12
const baseUrl = process.env.SLIDEV_URL ?? 'http://localhost:3038'
const pdf = await PDFDocument.load(await readFile('talos-no-ssh.pdf'))
if (pdf.getPageCount() !== expected)
  throw new Error(`Expected ${expected} PDF pages, got ${pdf.getPageCount()}`)
await mkdir('qa', { recursive: true })
const browser = await chromium.launch({ headless: true })
try {
  const page = await browser.newPage({ viewport: { width: 1600, height: 900 }, permissions: ['screen-wake-lock'] })
  const errors = []
  page.on('pageerror', error => errors.push(error.message))
  for (let n = 1; n <= expected; n++) {
    await page.goto(`${baseUrl}/${n}`, { waitUntil: 'networkidle' })
    const slide = page.locator('.slidev-layout:visible').first()
    await slide.waitFor()
    await page.screenshot({ path: `qa/slide-${String(n).padStart(2, '0')}.png` })
    const overflow = await slide.evaluate(el => {
      const failures = []
      if (el.scrollHeight > el.clientHeight + 2) failures.push('vertical layout overflow')
      for (const node of el.querySelectorAll('pre, .big-command')) {
        if (node.scrollWidth > node.clientWidth + 2) failures.push(`horizontal overflow: ${node.textContent}`)
      }
      const bounds = el.getBoundingClientRect()
      for (const node of el.querySelectorAll('h1, h2, p, pre, li, .takeaway, .footer')) {
        if (!node.textContent.trim()) continue
        const b = node.getBoundingClientRect()
        if (b.bottom > bounds.bottom + 2 || b.right > bounds.right + 2 || b.left < bounds.left - 2)
          failures.push(`outside slide: ${node.textContent.slice(0, 70)}`)
      }
      return failures
    })
    if (overflow.length) throw new Error(`Slide ${n}: ${overflow.join('; ')}`)
    console.log(`PASS slide ${n}: ${(await slide.innerText()).replaceAll('\n', ' ').slice(0, 90)}`)
  }
  if (errors.length) throw new Error(errors.join('\n'))
  console.log(`PASS: ${expected} rendered slides, no overflow or browser errors; ${pdf.getPageCount()} PDF pages`)
} finally {
  await browser.close()
}
