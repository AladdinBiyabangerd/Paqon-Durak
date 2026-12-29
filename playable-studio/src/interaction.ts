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

export function setupRound(playTap: () => void) {
  const board = document.querySelector<HTMLElement>('.board')!
  const status = document.querySelector<HTMLElement>('[role=status]')!
  const count = document.querySelector<HTMLElement>('.prompt b')!
  const cta = document.querySelector<HTMLButtonElement>('#cta')!
  const buttons = rounds.map(({card}) => document.querySelector<HTMLButtonElement>('#'+card)!)
  let step = 0
  board.append(face(0, false))
  buttons[0].classList.add('hint')
  buttons.forEach((button, index) => {
    button.append(face(index, true))
    button.addEventListener('click', () => {
      playTap()
      if (index !== step) {
        status.textContent = 'Ürək şahını seç'
        buttons[step].focus()
        return
      }
      button.hidden = true
      const pair = document.createElement('div')
      pair.className = 'pair'
      pair.append(board.lastElementChild!, face(step, true))
      board.append(pair)
      step++
      count.textContent = step === 1 ? '2/2' : '2/2 ✓'
      if (step === 1) {
        board.append(face(step, false))
        status.textContent = 'Xaç doqquzunu bağla'
        buttons[step].classList.add('hint')
        buttons[step].focus()
      } else {
        status.textContent = 'Qalib gəldin!'
        cta.hidden = false
        cta.focus()
      }
    })
  })
}
