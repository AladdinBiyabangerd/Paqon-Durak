import { chromium, firefox, webkit } from 'playwright'
import { readFileSync, mkdtempSync } from 'node:fs'
import assert from 'node:assert/strict'
import { exitApi, readZip, verify } from './check-bundle.mjs'

const mode = process.argv[2] ?? 'display'
verify(undefined, undefined, mode)
const shots = mkdtempSync('out/shots-')
console.log('Screenshots:', shots)
const single = readFileSync('out/single-file/index.html','utf8')
const google = readZip('out/google-html5.zip')
const sizes = [[360,640],[300,250],[320,480],[390,844],[480,320],[1280,720],[336,280]]
const engines = process.env.ALL_BROWSERS ? [chromium,firefox,webkit] : [chromium]

async function run(browser, html, target, width, height, input = 'tap') {
  const errors = []
  const page = await browser.newPage({ viewport: {width,height}, deviceScaleFactor: 2,
    hasTouch: true, isMobile: browser.browserType() !== firefox, reducedMotion: [360,390,300].includes(width) ? 'no-preference' : 'reduce' })
  page.setDefaultTimeout(3500)
  page.on('pageerror', e => errors.push(e.message))
  page.on('console', msg => { if (msg.type() === 'error') errors.push(msg.text()) })
  await page.route('**/*', route => {
    if (route.request().url() === exitApi && target === 'app') {
      return route.fulfill({ contentType: 'text/javascript', body: 'window.ExitApi={exit:()=>window.calls.push("app")}' })
    }
    errors.push(route.request().url())
    return route.abort()
  })
  await page.evaluate(target => {
    window.calls = []
    window.audioStarts = 0
    if (window.AudioContext) {
      const original = AudioContext.prototype.createOscillator
      AudioContext.prototype.createOscillator = function () {
        window.audioStarts++
        return original.call(this)
      }
    }
    if (target !== 'store') window.clickTag = 'https://example.invalid/'
    window.open = url => window.calls.push(url === 'https://play.google.com/store/apps/details?id=az.paqon.durak' ? 'store' : url === window.clickTag ? 'fallback' : 'wrong')
    if (target === 'single') window.mraid = {open: url => window.calls.push(url === window.clickTag ? 'single' : 'wrong')}
  }, target)
  await page.setContent(html)
  const press = async selector => {
    const button = page.locator(selector)
    if (input === 'keyboard') return button.press('Enter')
    await button[input]()
  }
  async function capture(name) {
    assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth &&
      document.documentElement.scrollHeight <= innerHeight &&
      [...document.querySelectorAll('button:not([hidden])')].every(b => {
        const r = b.getBoundingClientRect()
        return r.width >= 48 && r.height >= 48 && r.left >= 0 && r.top >= 0 && r.right <= innerWidth && r.bottom <= innerHeight && (b.ariaLabel || b.textContent.trim())
      })), target + ' layout ' + width + ' ' + name + JSON.stringify(await page.locator('button:not([hidden])').evaluateAll(items => items.map(b=>b.getBoundingClientRect()))))
    if (browser.browserType() === chromium && target === 'single' && input === 'tap' && [360,300,320,390,480,1280,336].includes(width)) {
      await page.waitForTimeout(name === 'cta' ? 1220 : 560) // Allow the native tap highlight to fade.
      await page.screenshot({path: shots + '/' + width + '-' + name + '.png', scale: 'css'})
    }
  }
  await capture('opening')
  await press('#mute')
  assert.equal(await page.locator('#mute').getAttribute('aria-pressed'),'true')
  assert.equal(await page.evaluate(() => window.audioStarts), 0)
  await press("#queen")
  assert.equal(await page.locator("[role=status]").textContent(), "Ürək şahını seç")
  assert.equal(await page.locator("#cta").isVisible(), false)
  for (let i = 0; i < 2; i++) {
    await press(i === 0 ? "#king" : "#queen")
    if (i === 0) {
      assert.equal(await page.evaluate(() => window.audioStarts), 0)
      await press('#mute')
    }
    if (i === 0) await capture('move')
  }
  assert.equal(await page.evaluate(() => window.audioStarts), 1)
  await page.locator('#cta').waitFor({state:'visible'})
  assert.equal(await page.locator(".pair").count(), 2)
  assert.equal(await page.locator("[role=status]").textContent(), "Qalib gəldin!")
  await capture('cta')
  assert.deepEqual(await page.evaluate(() => window.calls), [])
  await press('#cta')
  assert.deepEqual(await page.evaluate(() => window.calls), target === 'display' ? [] : [target])
  assert.deepEqual(errors, [])
  await page.close()
}

for (const engine of engines) {
  const browser = await engine.launch()
  try {
    for (const [w,h] of sizes) {
      await run(browser,single,'single',w,h)
      await run(browser,google,mode,w,h)
    }
    await run(browser,single,'fallback',360,640,'keyboard')
    await run(browser,single,'fallback',300,250,'click')
    await run(browser,single,'store',360,640,'tap')
    console.log(engine.name(),browser.version(),mode,'17 flows OK')
  } finally {
    await browser.close()
  }
}
