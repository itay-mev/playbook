import assert from 'node:assert/strict'
import { chromium } from 'playwright-core'
import { pathToFileURL } from 'node:url'
import { resolve } from 'node:path'
const browser = await chromium.launch({
  channel: 'msedge',
  ignoreDefaultArgs: ['--hide-scrollbars'],
  headless: true,
  args: ['--enable-webgl', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'],
})
try {
  const page = await browser.newPage({ viewport: { width: 1366, height: 768 } })
  const errors = []
  page.on('pageerror', (e) => {
    errors.push(e.stack)
    console.log(e.stack)
  })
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
  const reloadSlots = async () => {
    await tap('menu')
    await page.locator('[data-menu=home]').click()
    await tap('campaign')
  }
  await shot('home')
  assert.equal((await page.locator('.home').textContent()).replace(/\s+/g, ''), 'PlaybookStartSettingsExit')
  assert.deepEqual(await page.locator('.home button').allTextContents(), ['Start', 'Settings', 'Exit'])
  await page.keyboard.press('ArrowDown')
  await page.keyboard.press('ArrowDown')
  await page.keyboard.press('Enter')
  assert(await page.locator('[data-full]').isVisible())
  await page.keyboard.press('Escape')
  assert.equal(await page.locator('dialog[open]').count(), 0)
  await page.locator('.home [data-do=settings]').click()
  await page.locator('[data-menu=back]').click()
  assert.equal(await page.locator('dialog[open]').count(), 0)
  await page.locator('.home [data-do=campaign]').click()
  await shot('slots')
  await page.locator('.backarrow').click()
  if (!(await page.locator('.home').count())) throw Error('Home navigation')
  await page.keyboard.press('Enter')
  await tap('season:slot-0')
  await shot('modes')
  await tap('season:mode-normal')
  const picker = await page.locator('.picker').elementHandle()
  const color = await page.locator('[data-do="season:color-5"]').elementHandle()
  await tap('season:logo-4')
  await tap('season:color-5')
  assert(await picker.evaluate((el) => el.isConnected))
  assert(await color.evaluate((el) => el.isConnected && el.getAttribute('aria-pressed') === 'true'))
  assert.equal(await page.locator('.kitpreview h2').textContent(), 'Wolves')
  assert.equal(await page.locator('[title]').count(), 0)
  await shot('picker')
  assert.equal(await page.locator('.crestpick').count(), 20)
  assert.equal(await page.locator('.swatches button').count(), 16)
  await tap('season:committeam')
  await shot('coach')
  const portraits = await page
    .locator('.page-coaches img.portrait')
    .evaluateAll((els) => els.map((el) => el.src))
  assert.equal(new Set(portraits).size, 5)
  await tap('season:coach-harley_ramsey')
  await tap('season:draft-1')
  await page.evaluate(() => window.advance(performance.now() + 900))
  await shot('draft')
  await page.locator('.zone0').hover()
  await shot('stats')
  assert(await page.locator('.scout0').isVisible())
  await page.locator('.prospects button').last().hover()
  assert(await page.locator('.scout1').isVisible())
  await page.mouse.move(10, 10)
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
    await reloadSlots()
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
  await reloadSlots()
  await tap('season:slot-0')
  await tap('season:stop-film')
  await shot('film')
  await tap('season:take-4')
  await shot('route')
  for (const key of ['team', 'deck']) {
    await tap('season:' + key)
    await shot(key)
    await tap('season:exit')
  }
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
  const noCardHover = async () => {
    const card = await page.locator('.hand .card').nth(2).boundingBox()
    await page.mouse.move(card.x + card.width / 2, card.y + card.height / 2)
    assert.equal(await page.locator('.hand .card:hover').count(), 0)
    assert.equal(await page.locator('.hand').evaluate((el) => getComputedStyle(el).pointerEvents), 'none')
  }
  await noCardHover()
  await shot('intro')
  await page.mouse.move(10, 10)
  await page.waitForTimeout(760)
  await shot('ready')
  assert.deepEqual(
    await page.locator('.pile').allTextContents(),
    await page.locator('.pile strong').allTextContents(),
  )
  assert.equal(await page.locator('.pile svg').count(), 2)
  assert.equal(await page.locator('[data-do=subs],[data-do=sound],#hud [data-do="tab:1"],[title]').count(), 0)
  assert.doesNotMatch(await page.locator('.score').innerText(), /FOUL|PENALTY|BONUS/)
  const start = await page.locator('[data-do=start]').boundingBox()
  const hand = await page.locator('.hand').boundingBox()
  assert(start.y + start.height < hand.y && Math.abs(start.x + start.width / 2 - 640) < 1)
  await tap('roster')
  const modal = await page.locator('.modal').elementHandle()
  const tabs = await page.locator('.tabs').elementHandle()
  const first = await page.locator('[data-do="sub:0"]').elementHandle()
  assert.equal(await page.locator('.rotation .headshot').count(), 7)
  const benchName = await page.locator('[data-do="sub:10"] b').innerText()
  await tap('sub:0')
  await tap('sub:10')
  assert(await first.evaluate((el) => el.isConnected))
  await noCardHover()
  await shot('roster')
  const close = page.locator('.modal [data-do=close]')
  const anchor = await close.boundingBox()
  const bounds = await modal.boundingBox()
  assert(anchor.x > bounds.x + bounds.width * 0.9 && anchor.y < bounds.y + bounds.height * 0.1)
  assert((await page.locator('[data-do="sub:0"] b').innerText()).includes(benchName.split('#')[1]))
  for (const i of [1, 2, 3, 0]) {
    await tap('tab:' + i)
    assert(await modal.evaluate((el) => el.isConnected))
    assert(await tabs.evaluate((el) => el.isConnected))
    assert.deepEqual(await close.boundingBox(), anchor)
    await noCardHover()
    if (i === 1) {
      assert.equal(await page.locator('.rosterpage .portrait').first().getAttribute('src'), portraits[3])
      await shot('coachTab')
    }
    if (i === 3) await shot('fullDeck')
  }
  await close.click()
  await page.locator('.hand .card').nth(2).click()
  assert.equal(await page.locator('#overlay .big').count(), 1)
  await page.mouse.click(12, 180)
  for (const key of ['deck', 'discard']) {
    await tap(key)
    assert.equal(await page.locator('[title]').count(), 0)
    await tap('close')
  }
  await page.locator('[data-do=start]').click()
  await frame(1200)
  await shot('campaign')
  await tap('roster')
  await tap('sub:11')
  await tap('sub:1')
  assert.equal(await page.locator('.rotation .chosen').count(), 2)
  await shot('queued')
  await tap('sub:1')
  assert.equal(await page.locator('.rotation .chosen').count(), 0)
  await tap('close')
  await page.keyboard.press('Escape')
  await shot('menu')
  const clock = await page.locator('#clock').textContent()
  await page.locator('[data-menu=settings]').click()
  await page.locator('input[data-level=master]').fill('37')
  await shot('settings')
  for (const control of ['[data-level=master]', '[data-full]']) {
    const input = page.locator(control)
    const still = await input.screenshot()
    await input.hover()
    assert(still.equals(await input.screenshot()), 'Settings control changed on hover')
  }
  await frame(2400)
  assert.equal(await page.locator('#clock').textContent(), clock)
  await page.keyboard.press('Escape')
  await page.keyboard.press('Escape')
  assert.equal(await page.locator('dialog[open]').count(), 0)
  await page.locator('button.score').click()
  const box = await page.locator('.boxscore').elementHandle()
  await frame(2200)
  assert(await box.evaluate((el) => el.isConnected))
  await shot('box')
  assert.equal(await page.locator('.boxscore .headshot').count(), 17)
  await page.locator('button.score').click()
  assert.equal(await page.locator('.boxscore').count(), 0)
  assert.notEqual(await page.locator('#clock').textContent(), clock)
  await reloadSlots()
  await shot('resume')
  await page.locator('.trash').click()
  await page.locator('[data-menu=back]').click()
  assert.equal(await page.locator('.trash').count(), 1)
  await page.locator('.trash').click()
  await page.locator('[data-menu=yes]').click()
  assert.equal(await page.locator('.trash').count(), 0)
  assert.equal(await page.evaluate(() => JSON.parse(localStorage.getItem('playbook.settings.v1')).master), 37)
  await page.locator('.page-slots .quick').click()
  assert(await page.locator('.tipoffStart').isVisible())
  await page.locator('.menubutton').click()
  await page.locator('[data-menu=home]').click()
  await page.evaluate(() => {
    window.close = () => (window.exitRequested = true)
  })
  await page.locator('.home [data-do=exit]').click()
  assert(await page.evaluate(() => window.exitRequested))
  if (errors.length) throw Error(errors.join('\\n'))
  console.log('Campaign UI passed')
} finally {
  await browser.close()
}
