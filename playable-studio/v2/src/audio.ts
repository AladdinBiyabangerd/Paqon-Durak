let context: AudioContext | undefined
let muted = false

export function setupMute(button: HTMLButtonElement) {
  button.addEventListener('click', () => {
    muted = !muted
    button.setAttribute('aria-pressed', String(muted))
    if (muted && context) void context.suspend().catch(console.error)
    if (!muted && context) void context.resume().catch(console.error)
  })
}

export function playTap(win: boolean) {
  if (muted || !window.AudioContext) return
  context ??= new AudioContext()
  if (context.state === 'suspended') void context.resume().catch(console.error)
  const source = context.createOscillator()
  const gain = context.createGain()
  const now = context.currentTime
  source.frequency.setValueAtTime(win ? 520 : 800, now)
  source.frequency.exponentialRampToValueAtTime(win ? 1560 : 260, now + (win ? .19 : .06))
  gain.gain.setValueAtTime(0.08, now)
  gain.gain.exponentialRampToValueAtTime(0.001, now + (win ? .4 : .08))
  source.connect(gain).connect(context.destination)
  source.start(now)
  source.stop(now + (win ? .42 : .09))
}
