import { chromium } from 'playwright-core'
import { pathToFileURL } from 'node:url'
import { resolve } from 'node:path'
const browser = await chromium.launch({
  channel: 'msedge',
  headless: true,
  args: ['--enable-webgl', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'],
})
try {
  const page = await browser.newPage({ viewport: { width: 1366, height: 768 } })
  page.on('pageerror', (e) => console.log('error', e.stack))
  const folder = resolve('../build/sprint')
  await page.addInitScript(() => {
    let next
    window.requestAnimationFrame = (fn) => {
      next = fn
      return 1
    }
    window.advance = (t) => next(t)
  })
  await page.goto(pathToFileURL(folder + '/Playbook.html').href)
  await page.waitForTimeout(850)
  await page.locator('.home [data-do=campaign]').click()
  await page.locator('.page-launch .quick').click()
  await page.waitForTimeout(350)
  let t = await page.evaluate(() => {
    const t = performance.now()
    window.advance(t)
    return t
  })
  const frame = async (dt = 0) => {
    while (dt > 0) {
      const step = Math.min(dt, 100)
      await page.evaluate((t) => window.advance(t), (t += step))
      dt -= step
    }
  }
  const shot = async (tag) => {
    await page.screenshot({ path: folder + '/' + process.argv[2] + tag + '.png' })
  }
  const tap = async (key) =>
    page.evaluate((k) => document.querySelector('[data-do="' + k + '"]').click(), key)
  await shot('court')
  await tap('start')
  await frame(980)
  await shot('jump')
  await frame(2200)
  await shot('live')
  await tap('timeout')
  for (let i = 0; i < 180; i++) {
    await frame(100)
    if (await page.locator('.huddle').count()) break
  }
  await frame(3950)
  await shot('huddle')
  await tap('start')
  await frame(3000)
  await shot('return')
  console.log(await page.locator('.score').innerText())
} finally {
  await browser.close()
}
