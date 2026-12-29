const reduced = () => matchMedia('(prefers-reduced-motion: reduce)').matches

export function deal(card: HTMLElement) {
  if (reduced()) return
  const from = document.querySelector('.backs')!.getBoundingClientRect()
  const to = card.getBoundingClientRect()
  const x = from.left - to.left
  const y = from.top - to.top
  card.animate([
    { transform: `translate(${x}px,${y}px) rotate(32deg) scale(.4) rotateY(82deg)` },
    { transform: 'translateY(-15%) rotate(-9deg) scale(1.1)', offset: .68 },
    { transform: 'rotate(-4deg)' }
  ], { duration: 490, easing: 'ease-out' })
}

export function cover(card: HTMLElement, start: DOMRect) {
  if (reduced()) return
  const end = card.getBoundingClientRect()
  const x = start.left - end.left
  const y = start.top - end.top
  card.animate([
    { transform: `translate(${x}px,${y}px) rotate(-8deg)` },
    { transform: `translate(${x*.6}px,${y*.62}px) rotate(5deg) scale(1.23)`, offset: .36 },
    { transform: 'rotate(12deg)' }
  ], {duration: 435, easing:'cubic-bezier(.18,.7,.35,1)'})
}

export function celebrate() {
  if (reduced()) return
  const finish = document.querySelector<HTMLElement>('#finish')!
  for (let i = 0; i < 46; i++) {
    const bit = document.createElement('i')
    bit.className = i % 5 ? 'confetti' : 'coin'
    bit.style.left = (i * 37 % 100) + '%'
    finish.append(bit)
    const fall = bit.animate([
      { transform:'translateY(-8vh) rotate(0)' },
      { transform:'translateY(105vh) rotate(660deg) rotateY(540deg)' }
    ], {duration:1600 + i%7*170, delay:i%11*68, easing:'ease-in'})
    fall.onfinish = () => bit.remove()
  }
}
