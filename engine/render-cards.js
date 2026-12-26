// Offline art pass. The game only loads the finished stills.
import { build } from 'esbuild'
import { chromium } from 'playwright-core'
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { catalog } from './game.js'

const output = 'cards'
mkdirSync(output, { recursive: true })
mkdirSync('../build/sprint', { recursive: true })
const bundle = await build({ entryPoints: ['card-studio.js'], bundle: true, write: false })
const browser = await chromium.launch({
  channel: 'msedge',
  headless: true,
  args: ['--enable-webgl', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'],
})
try {
  const page = await browser.newPage()
  page.on('pageerror', (e) => console.error(e))
  const font = readFileSync(
    'node_modules/@fontsource/barlow-condensed/files/barlow-condensed-latin-800-normal.woff2',
  )
  await page.setContent(
    '<style>@font-face{font-family:barlow-condensed;font-weight:800;src:url(data:font/woff2;base64,' +
      font.toString('base64') +
      ')}</style>',
  )
  await page.evaluate(async () => {
    await document.fonts.load('800 36px barlow-condensed')
  })
  await page.addScriptTag({ content: bundle.outputFiles[0].text })
  const subset = process.argv.slice(2)
  const ids = subset.length ? subset : Object.keys(catalog.cards)
  for (const id of ids) {
    if (!Object.hasOwn(catalog.cards, id)) throw Error(id)
    const url = await page.evaluate((id) => window.picture(id), id)
    writeFileSync(output + '/' + id + '.webp', Buffer.from(url.split(',')[1], 'base64'))
  }
  const sheet = await page.evaluate(() => window.contactSheet())
  writeFileSync('../build/sprint/cards.png', Buffer.from(sheet.split(',')[1], 'base64'))
  console.log('Rendered', ids.length, 'card photographs')
} finally {
  await browser.close()
}
