import { build } from 'vite'
import { execFileSync } from 'node:child_process'
import { mkdirSync, mkdtempSync, readFileSync, renameSync, rmSync, writeFileSync } from 'node:fs'
import { verify, exitApi } from './check-bundle.mjs'

const mode = process.argv[2] ?? 'display'
const size = process.argv[3] ?? (mode === 'app' ? '320x480' : '300x250')
if (!['display','app'].includes(mode) || !/^[1-9]\d{1,3}x[1-9]\d{1,3}$/.test(size)) {
  throw Error('npm run build -- display|app WIDTHxHEIGHT')
}
const [width,height] = size.split('x')

async function render(target) {
  const result = await build({ mode: target, logLevel: 'warn' })
  const files = [result].flat().flatMap(item => item.output)
  const js = files.find(item => item.type === 'chunk')
  const css = files.find(item => item.fileName.endsWith('.css'))
  if (files.length !== 2 || !js || !css) throw Error('Expected one inline script and stylesheet')
  const meta = [`<meta name="studio" content="${target}">`]
  if (target !== 'single') meta.push(`<meta name="ad.size" content="width=${width},height=${height}">`)
  if (target === 'app') meta.push(`<meta name="ad.orientation" content="${Number(width) > Number(height) ? 'landscape' : 'portrait'}">`,
    `<script src="${exitApi}"></script>`)
  return readFileSync('index.html','utf8')
    .replace('</head>', () => meta.join('\n') + '\n<style>' + css.source + '</style></head>')
    .replace('<script type="module" src="/src/main.ts"></script>',
      () => '<script>' + js.code.replaceAll(/<\/script/gi, '<\\/script') + '</script>')
}

mkdirSync('out/single-file', { recursive: true })
const temp = mkdtempSync('out/.build-')
try {
  writeFileSync(temp + '/single.html', await render('single'))
  writeFileSync(temp + '/index.html', await render(mode))
  execFileSync('zip', ['-Xqj', temp + '/google.zip', temp + '/index.html'])
  verify(temp + '/single.html', temp + '/google.zip', mode)
  renameSync(temp + '/single.html','out/single-file/index.html')
  renameSync(temp + '/google.zip','out/google-html5.zip')
  verify(undefined, undefined, mode, true)
} finally {
  rmSync(temp, { recursive: true, force: true })
}
