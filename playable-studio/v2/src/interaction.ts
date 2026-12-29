import { celebrate, cover, deal } from './effects'
const rounds = [
  { card: 'king', suit: '♥', name: 'Ürək', rank: 'K' },
  { card: 'queen', suit: '♣', name: 'Xaç', rank: 'Q' }
] as const

function face(index: number, court: boolean) {
  const { suit, rank, name, card } = rounds[index]
  const front = document.createElement('span')
  front.className = 'face ' + (index ? 'black' : 'red')
  front.setAttribute('role', 'img')
  front.setAttribute('aria-label', name + ' ' + (court ? rank : '9'))
  const corner = '<b>' + (court ? rank : '9') + '<br>' + suit + '</b>'
  const art = court ? '<i class="' + card + '"></i>' : '<i class="pips">' + ('<span>'+suit+'</span>').repeat(9) + '</i>'
  front.innerHTML = corner + art + corner
  return front
}

export function setupRound(playTap: (win: boolean) => void) {
  const board = document.querySelector<HTMLElement>('.board')!
  const status = document.querySelector<HTMLElement>('[role=status]')!
  const count = document.querySelector<HTMLElement>('.prompt b')!
  const cta = document.querySelector<HTMLButtonElement>('#cta')!
  const buttons = rounds.map(({card}) => document.querySelector<HTMLButtonElement>('#'+card)!)
  let step = 0
  board.append(face(0, false))
  deal(board.lastElementChild as HTMLElement)
  const reaction = document.querySelector<HTMLElement>('#reaction')!
  buttons[0].classList.add('hint')
  buttons.forEach((button, index) => {
    button.append(face(index, true))
    button.addEventListener('click', () => {
      playTap(index === step && step === 1)
      if (index !== step) {
        status.textContent = 'Ürək şahını seç'
        buttons[step].focus({preventScroll:true})
        return
      }
      const start = button.getBoundingClientRect()
      button.hidden = true
      const pair = document.createElement('div')
      pair.className = 'pair'
      pair.append(board.lastElementChild!, face(step, true))
      board.append(pair)
      step++
      count.textContent = step === 1 ? '2/2' : '2/2 ✓'
      if (step === 1) {
        board.append(face(step, false))
        reaction.textContent = 'Bəs bunu?'
        document.querySelector('.rival')!.classList.add('last')
        deal(board.lastElementChild as HTMLElement)
        status.textContent = 'Xaç doqquzunu bağla'
        buttons[step].classList.add('hint')
        buttons[step].focus({preventScroll:true})
      } else {
        status.textContent = 'Qalib gəldin!'
        reaction.textContent = 'Oho! Uddun!'
        document.querySelector('main')!.classList.add('won')
        document.querySelector<HTMLElement>('#finish')!.hidden = false
        cta.hidden = false
        celebrate()
        if (matchMedia("(prefers-reduced-motion: reduce)").matches) cta.focus({preventScroll:true})
        else cta.parentElement!.addEventListener("animationend", event => {
          if (event.animationName === "reveal" && document.activeElement === document.body) cta.focus({preventScroll:true})
        })
      }
      cover(pair.lastElementChild as HTMLElement, start)
    })
  })
}
