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
  page.on('console', (m) => console.log(m.text().slice(0, 300)))
  const folder = resolve('../build/sprint')
  await page.goto(pathToFileURL(folder + '/Playbook.html').href)
  const shot = (tag) =>
    page.screenshot({ path: folder + '/' + process.argv[2] + tag + '.png', timeout: 20000 })
  await page.waitForTimeout(1200)
  await page.locator('.home [data-do=campaign]').click()
  await page.locator('.page-launch .quick').click()
  await page.waitForTimeout(350)
  await shot('setup')
  if (process.argv[3]) {
    await page.keyboard.press('Enter')
    await page.waitForTimeout(3800)
    await shot('play')
  }
} finally {
  await browser.close()
}
