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

/** French module names used by the board editor and card headings. */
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

/** Default glyph for each persisted module type in the picker and its card heading. */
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

/** Presentation of the three expected classroom voice levels. The stored value is the key. */
export const voices = {
  silent: { label: 'Silence', icon: VolumeX },
  whisper: { label: 'Chuchotement', icon: MessageCircle },
  discussion: { label: 'Discussion', icon: MessagesSquare }
} as const
