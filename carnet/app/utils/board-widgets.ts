import {
  BookOpen,
  Clock3,
  RectangleEllipsis,
  Hourglass,
  ListOrdered,
  MessageCircle,
  MessagesSquare,
  QrCode,
  Shuffle,
  SquarePen,
  Timer,
  UsersRound,
  Volume1,
  VolumeX,
  Watch
} from '@lucide/vue'
import type { BoardWidget } from '#shared/board-layout'

type WidgetType = BoardWidget['type']

export const labels = {
  clock: 'Horloge numérique',
  analog: 'Horloge analogique',
  timer: 'Minuteur',
  stopwatch: 'Chronomètre',
  countdown: 'Compte à rebours',
  instruction: 'Consigne',
  steps: 'Étapes',
  lesson: 'Prochaine séance',
  qr: 'QR code',
  voice: 'Niveau de voix',
  draw: 'Tirage au sort',
  groups: 'Groupes'
} as const satisfies Record<WidgetType, string>

export const icons = {
  clock: RectangleEllipsis,
  analog: Clock3,
  timer: Timer,
  stopwatch: Watch,
  countdown: Hourglass,
  instruction: SquarePen,
  steps: ListOrdered,
  lesson: BookOpen,
  qr: QrCode,
  voice: Volume1,
  draw: Shuffle,
  groups: UsersRound
} satisfies Record<WidgetType, unknown>

/** Families of modules, as the editor offers them. */
export const families: { name: string, types: WidgetType[] }[] = [
  { name: 'Temps', types: ['clock', 'analog', 'timer', 'stopwatch', 'countdown'] },
  { name: 'Contenu', types: ['instruction', 'steps', 'lesson', 'qr'] },
  { name: 'Vie de classe', types: ['voice', 'draw', 'groups'] }
]

export const voices = {
  silent: { label: 'Silence', icon: VolumeX },
  whisper: { label: 'Chuchotement', icon: MessageCircle },
  discussion: { label: 'Discussion', icon: MessagesSquare }
} as const
