import { Clock3, MessageCircle, MessagesSquare, Shuffle, SquarePen, Timer, Volume1, VolumeX } from '@lucide/vue'
import type { BoardWidget } from '#shared/board-layout'

export const labels = {
  clock: 'Horloge',
  timer: 'Minuteur',
  instruction: 'Consigne',
  voice: 'Niveau de voix',
  draw: 'Tirage au sort'
} as const satisfies Record<BoardWidget['type'], string>

export const icons = { clock: Clock3, timer: Timer, instruction: SquarePen, voice: Volume1, draw: Shuffle }
export const voices = {
  silent: { label: 'Silence', icon: VolumeX },
  whisper: { label: 'Chuchotement', icon: MessageCircle },
  discussion: { label: 'Discussion', icon: MessagesSquare }
} as const
