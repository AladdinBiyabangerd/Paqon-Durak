import './tokens.css'
import './styles.css'
import './terrace.css'
import './victory.css'
import { setupMute, playTap } from './audio'
import { setupRound } from './interaction'
import { openStore } from './openStore'

setupMute(document.querySelector<HTMLButtonElement>('#mute')!)
setupRound(playTap)
document.querySelector<HTMLButtonElement>('#cta')!.addEventListener('click', openStore)
