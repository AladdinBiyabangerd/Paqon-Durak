declare global {
  const __NETWORK__: 'single' | 'app' | 'display'
  interface Window {
    ExitApi?: { exit(): void }
    mraid?: { open(url: string): void }
    clickTag?: string
  }
}

export function openStore(event: MouseEvent): void {
  if (!event.isTrusted || __NETWORK__ === 'display') return
  if (window.ExitApi?.exit) return window.ExitApi.exit()
  const url = window.clickTag || import.meta.env.VITE_STORE_URL
  if (!url || !/^https:\/\//i.test(url)) {
    document.querySelector('[role=status]')!.textContent = 'Keçid əlçatan deyil'
    document.querySelector<HTMLElement>('[role=status]')!.hidden = false
    return
  }
  if (window.mraid?.open) return window.mraid.open(url)
  window.open(url, '_blank', 'noopener,noreferrer')
}
