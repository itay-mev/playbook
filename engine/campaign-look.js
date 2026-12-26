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
  const errors = []
  page.on('pageerror', (e) => errors.push(e.stack))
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
    await page.waitForTimeout(680)
    await page.screenshot({ path: folder + '/' + process.argv[2] + tag + '.png' })
  }
  const tap = async (key) =>
    page.evaluate(
      (k) =>
        document
          .querySelector('[data-do="' + k + '"]')
          .dispatchEvent(new MouseEvent('click', { bubbles: true })),
      key,
    )
  await shot('home')
  await page.locator('.home .action').click()
  await shot('slots')
  await page.keyboard.press('Escape')
  if (!(await page.locator('.home').count())) throw Error('Home navigation')
  await page.keyboard.press('Enter')
  await tap('season:slot-0')
  await tap('season:mode-tour')
  await shot('coach')
  await tap('season:coach-harley_ramsey')
  await tap('season:draft-1')
  await page.evaluate(() => window.advance(performance.now() + 900))
  await shot('draft')
  await tap('season:fill')
  await shot('lineup')
  await page.waitForTimeout(1390)
  await shot('hub')
  await page.locator('.pin.live').first().hover()
  await shot('hover')
  await page.locator('.scrollcourt').evaluate((el) => (el.scrollTop = 0))
  await shot('top')
  await page.locator('.scrollcourt').evaluate((el) => (el.scrollTop = el.scrollHeight))
  if (await page.locator('.modal,#hud button').count()) throw Error('Match still attached')
  const slot = 'playbook.season.v1.0'
  const initial = await page.evaluate((k) => JSON.parse(localStorage.getItem(k)), slot)
  for (const act of [1, 2]) {
    await page.evaluate(([k, r]) => localStorage.setItem(k, JSON.stringify(r)), [slot, { ...initial, act }])
    await tap('season:slots')
    await tap('season:slot-0')
    await shot('map' + act)
  }
  await page.locator('[data-do="season:stop-trial"]').click()
  await shot('choose')
  await tap('season:take-0')
  await page.evaluate(() => window.advance(performance.now() + 510))
  await shot('trial')
  await page.evaluate(() => window.advance(performance.now() + 120))
  await shot('arc')
  await page.waitForTimeout(8500)
  await page.evaluate(() => window.advance(performance.now()))
  await shot('result')
  await tap('season:continue')
  await shot('next')
  await page.setViewportSize({ width: 1280, height: 720 })
  await page.evaluate(([k, r]) => localStorage.setItem(k, JSON.stringify(r)), [slot, initial])
  await tap('season:slots')
  await tap('season:slot-0')
  await tap('season:stop-film')
  await shot('film')
  await tap('season:take-4')
  await shot('route')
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
  await page.locator('.pin.live.gamepin').click()
  await frame(100)
  await shot('intro')
  await page.waitForTimeout(760)
  await shot('ready')
  await tap('roster')
  await tap('sub:0')
  await tap('sub:10')
  await shot('roster')
  await tap('close')
  await tap('start')
  await frame(1200)
  await shot('campaign')
  if (errors.length) throw Error(errors.join('\\n'))
  console.log(hub, await page.locator('.score').innerText())
} finally {
  await browser.close()
}
