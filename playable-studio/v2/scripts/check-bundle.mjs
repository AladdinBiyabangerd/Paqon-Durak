import { readFileSync, statSync } from 'node:fs'
import { execFileSync } from 'node:child_process'

export const exitApi = 'https://tpc.googlesyndication.com/pagead/gadgets/html5/api/exitapi.js'
const limits = { single: 5000000, display: 150000, app: 5000000 }
const rules = [
  ['Remote resource', /\b(?:src|href|poster|srcset)\s*=\s*(?!(?:["']?)(?:data:|#))|@import\b|url\(\s*(?!(?:["']?)(?:data:|#))/i],
  ['Network access', /\b(fetch|XMLHttpRequest|sendBeacon|WebSocket|EventSource|importScripts)\b|\bimport\s*\(/i],
  ['Tracking', /googletagmanager|google-analytics|doubleclick|facebook\.net|\b(fbq|gtag|dataLayer)\b/i],
  ['Automatic redirect or locked link', /\blocation\s*(?:=|\.\s*(?:href\s*=|assign|replace))|clickTag\s*=(?!=)|http-equiv=["']?refresh|javascript:|window\.open\(\s*["']/i],
  ['Video or embedded site', /<(?:iframe|video|object|embed)\b/i],
  ['Unbundled code', /type=["']module|<link\b|<\/style>\s*<style/i]
]

export function inspect(html, mode) {
  const fail = message => { throw Error(mode + ': ' + message) }
  if (!html.includes(`<meta name="studio" content="${mode}">`) || !html.includes('<script>')) fail('Missing build marker or inline script')
  if (mode !== 'single' && !/<meta name="ad.size" content="width=[1-9]\d+,height=[1-9]\d+">/.test(html)) fail('Invalid ad.size')
  const bridge = `<script src="${exitApi}"></script>`
  if (mode === 'app') {
    if (/<(?:path|circle|rect|use|line|g)\b[^>]*\/>/i.test(html)) fail('Use explicit SVG end tags')
    if (!html.includes(bridge) || !html.includes('ExitApi.exit()')) fail('Missing Google exit')
    html = html.replace(bridge, '')
  }
  if (mode === 'display' && /ExitApi|window\.open|mraid\.open/i.test(html)) fail('Display exit must be managed by Google')
  const code = html.replace(/data:[\w.+/-]+;base64,[a-z0-9+/=]+/gi, 'data:INLINE')
  for (const [message, pattern] of rules) if (pattern.test(code)) fail(message)
  for (const url of code.match(/https?:\/\/[^`"'\s<>]+/gi) || []) {
    if (/^http:\/\/www.w3.org\/(2000\/svg|1999\/xlink)$/.test(url)) continue
    if (mode === 'display' || !url.startsWith('https://') || /\.(js|css|woff2?|ttf|png|jpg|webp|mp3)([?#]|$)/i.test(url)) fail('External resource')
    console.warn('Review configured CTA destination:', new URL(url).hostname)
  }
}

export function readZip(file) {
  const unzip = (...args) => execFileSync('unzip', args, { maxBuffer: 16000000, encoding: 'utf8' })
  if (unzip('-Z1', file) !== 'index.html\n') throw Error('Expected only root index.html')
  return unzip('-p', file, 'index.html')
}

export function verify(single = 'out/single-file/index.html', zip = 'out/google-html5.zip', mode = 'display', report = false) {
  if (!['display','app'].includes(mode)) throw Error('Expected display or app')
  for (const [file, target] of [[single,'single'],[zip,mode]]) {
    const bytes = statSync(file).size
    if (bytes > limits[target]) throw Error(`${file}: ${bytes} > ${limits[target]} bytes`)
    inspect(target === 'single' ? readFileSync(file,'utf8') : readZip(file), target)
    if (report) console.log(`OK ${target}: ${file} (${bytes} bytes)`)
  }
}

if (import.meta.main) verify(undefined, undefined, process.argv[2], true)
