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
    await page.waitForTimeout(280)
    await page.screenshot({ path: folder + '/' + process.argv[2] + tag + '.png' })
  }
  const tap = async (key) =>
    page.evaluate((k) => document.querySelector('[data-do="' + k + '"]').click(), key)
  await tap('campaign')
  await shot('slots')
  await tap('season:slot-0')
  await shot('coach')
  await tap('season:coach-harley_ramsey')
  await tap('season:draft-1')
  await shot('draft')
  await tap('season:fill')
  await shot('hub')
  await tap('season:bracket')
  await shot('bracket')
  await tap('season:hub')
  const hub = await page.locator('.season').innerText()
  await page.reload()
  await page.waitForTimeout(850)
  t = await page.evaluate(() => {
    const t = performance.now()
    window.advance(t)
    return t
  })
  await tap('campaign')
  await tap('season:slot-0')
  if ((await page.locator('.season').innerText()) !== hub) throw Error('Reload mismatch')
  await tap('season:play')
  await frame(100)
  await shot('ready')
  await tap('roster')
  await tap('sub:0')
  await tap('sub:10')
  await shot('roster')
  await tap('close')
  await tap('start')
  await frame(1200)
  await shot('campaign')
  console.log(hub, await page.locator('.score').innerText())
} finally {
  await browser.close()
}
