import { chromium } from 'playwright-core'
import { pathToFileURL } from 'node:url'
import { resolve } from 'node:path'
import { mkdirSync } from 'node:fs'
const browser = await chromium.launch({
  channel: 'msedge',
  headless: true,
  args: ['--enable-webgl', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'],
})
try {
  const page = await browser.newPage({ viewport: { width: 1280, height: 720 } })
  page.on('pageerror', (e) => console.log('error', e.stack))
  const folder = resolve('../build/sprint'),
    shots = folder + '/' + process.argv[2]
  mkdirSync(shots)
  await page.addInitScript(() => {
    let next
    window.requestAnimationFrame = (fn) => {
      next = fn
      return 1
    }
    window.advance = (t) => next(t)
  })
  await page.goto(pathToFileURL(folder + '/Playbook.html').href)
  await page.waitForTimeout(800)
  await page.locator('.home .quick').click()
  await page.waitForTimeout(350)
  const start = await page.evaluate(() => {
    const t = performance.now()
    window.advance(t)
    return t
  })
  await page.screenshot({ path: folder + '/Tipoff.png' })
  const tap = async (selector) => page.evaluate((sel) => document.querySelector(sel).click(), selector)
  await tap('[data-do="sound"]')
  for (const id of [1, 1]) {
    const [x, y] = await page.evaluate((n) => {
      const r = document.querySelector('[data-card="' + n + '"]').getBoundingClientRect()
      return [r.x + r.width / 2, r.y + r.height / 2]
    }, id)
    await page.mouse.move(x, y)
    await page.mouse.down()
    await page.mouse.move(660, 284, { steps: 6 })
    await page.mouse.up()
    await page.evaluate((t) => window.advance(t), start)
    await page.mouse.move(50, 340)
  }
  console.log(await page.locator('.dock').innerText())
  await page.keyboard.press('Enter')
  for (let n = 0; n < 450; n++) {
    await page.evaluate((t) => window.advance(t), start + ((n + 1) * 1000) / 30)
    await page.screenshot({
      path: shots + '/' + String(n).padStart(4, '0') + '.jpg',
      quality: 94,
      timeout: 12000,
    })
    if (n % 90 === 0) console.log(n, await page.locator('.score').innerText())
  }
} finally {
  await browser.close()
}
