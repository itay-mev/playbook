import { build } from 'esbuild'
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs'
import { spawn } from 'node:child_process'
import { catalog } from './game.js'
const bundle = await build({
  entryPoints: ['main.js'],
  bundle: true,
  minify: true,
  write: false,
  legalComments: 'inline',
})
let css = ['style.css', 'atlas.css', 'events.css'].map((file) => readFileSync(file, 'utf8')).join('\n')
for (const [name, x] of [['arrow', 3], ['point', 12]]) {
  const image = readFileSync('cursors/' + name + '.svg').toString('base64')
  css += `:root{--${name}:url("data:image/svg+xml;base64,${image}") ${x} 2}`
}
for (const id of Object.keys(catalog.cards)) {
  const picture = readFileSync('cards/' + id + '.webp').toString('base64')
  css += '[data-art="' + id + '"]{background-image:url(data:image/webp;base64,' + picture + ')}'
}
for (const [family, w] of [
  ['barlow-condensed', 600],
  ['barlow-condensed', 800],
  ['barlow', 600],
  ['barlow', 800],
]) {
  const data = readFileSync(
    'node_modules/@fontsource/' + family + '/files/' + family + '-latin-' + w + '-normal.woff2',
  ).toString('base64')
  css +=
    '@font-face{font-family:' +
    family +
    ';font-weight:' +
    w +
    ';src:url(data:font/woff2;base64,' +
    data +
    ') format("woff2")}'
}
const licenses = ['three', '@fontsource/barlow', '@fontsource/barlow-condensed']
  .map((pkg) => readFileSync('node_modules/' + pkg + '/LICENSE', 'utf8'))
  .join('\n')
const page =
  '<!--\n' +
  licenses.replaceAll('--', '- -') +
  '\n-->\n' +
  readFileSync('index.html', 'utf8')
    .replace('/*style*/', () => css)
    .replace('/*engine*/', () => bundle.outputFiles[0].text.replaceAll('</script', '<\\/script'))
mkdirSync('../build/sprint', { recursive: true })
writeFileSync('../build/sprint/Playbook.html', page)
console.log('Built standalone Playbook.html')
if (process.argv.includes('--play'))
  spawn('cmd.exe', ['/c', 'start', '', '..\\build\\sprint\\Playbook.html'], { windowsHide: true })
