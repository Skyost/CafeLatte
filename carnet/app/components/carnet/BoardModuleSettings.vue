<script setup lang="ts">
import { ArrowDown, ArrowUp, X } from '@lucide/vue'
import { type BoardMode, type BoardWidget, drawRound } from '#shared/board-layout'
import type { PlannerItem } from '~/composables/useWorkspace'
import { icons, labels, voices } from '~/utils/board-widgets'

const props = defineProps<{
  /** Position of the module in the list, from 0. */
  index: number
  /** Number of modules, to disable moving the last one down. */
  count: number
  /** Placement of the modules on the screen. */
  mode: BoardMode
  /** Number of columns of the grid. */
  columns: number
  /** Links of the notebook offered to the QR code. */
  links: PlannerItem[]
}>()
const emit = defineEmits<{
  /** A setting saved with the screen has changed. */
  edit: []
  /** The module moves up (-1) or down (1) in the list. */
  move: [step: -1 | 1]
  /** The module is removed from the screen. */
  remove: []
  /** The starting duration of a timer has changed, so its running countdown restarts. */
  resetTimer: []
}>()
/** Module edited in place, so that the screen keeps a single list of modules. */
const widget = defineModel<BoardWidget>('widget', { required: true })
const voiceOptions = Object.entries(voices).map(([value, level]) => ({ label: level.label, value: value as keyof typeof voices }))
const linkOptions = computed(() => [{ label: 'Autre adresse', value: '' }, ...props.links.map(link => ({ label: link.data.title, value: link.id }))])
const spanOptions = computed(() => Array.from({ length: props.columns }, (_, i) => ({ label: i ? i + 1 + ' colonnes' : '1 colonne', value: i + 1 })))

function update(patch: Partial<BoardWidget>) {
  Object.assign(widget.value, patch)
  emit('edit')
}
function setRoster(text: string) {
  update({ text, drawn: drawRound(text, widget.value.drawn).selected })
}
function chooseLink(id: string) {
  const link = props.links.find(l => l.id === id)
  if (link) {
    Object.assign(widget.value, { url: link.data.url, text: link.data.title })
  }
  emit('edit')
}
function setUrl(value: string) {
  const url = value.trim()
  if (url) {
    widget.value.url = url
  }
  else {
    delete widget.value.url
  }
  emit('edit')
}
function setDuration(unit: 'minutes' | 'seconds', value: string) {
  update({ [unit]: Number(value) })
  emit('resetTimer')
}
</script>

<template>
  <article :class="'module-' + widget.type">
    <div class="widget-settings-head">
      <component
        :is="icons[widget.type]"
        :size="18"
      /><strong>{{ labels[widget.type] }}</strong><Button
        type="button"
        variant="text"
        size="small"
        aria-label="Déplacer vers le haut"
        :disabled="index === 0"
        @click="emit('move', -1)"
      >
        <template #icon>
          <ArrowUp :size="16" />
        </template>
      </Button><Button
        type="button"
        variant="text"
        size="small"
        aria-label="Déplacer vers le bas"
        :disabled="index === count - 1"
        @click="emit('move', 1)"
      >
        <template #icon>
          <ArrowDown :size="16" />
        </template>
      </Button><Button
        type="button"
        variant="text"
        size="small"
        aria-label="Retirer le module"
        @click="emit('remove')"
      >
        <template #icon>
          <X :size="16" />
        </template>
      </Button>
    </div>
    <label
      v-if="widget.type === 'clock' || widget.type === 'analog'"
      class="check-label"
    ><Checkbox
      binary
      :model-value="widget.showSeconds"
      @update:model-value="update({ showSeconds: $event })"
    /> Afficher les secondes</label>
    <label v-if="widget.type === 'instruction'">Consigne à projeter<Textarea
      :model-value="widget.text"
      rows="2"
      maxlength="3000"
      @update:model-value="update({ text: $event })"
    /></label>
    <LatteSelect
      v-if="widget.type === 'voice'"
      :model-value="widget.voice ?? 'silent'"
      label="Niveau attendu"
      :options="voiceOptions"
      @update:model-value="update({ voice: $event })"
    />
    <label v-if="widget.type === 'draw'">Liste de tirage · une entrée par ligne<Textarea
      :model-value="widget.text"
      rows="4"
      maxlength="3000"
      placeholder="Groupe bleu&#10;Groupe vert&#10;Groupe ocre"
      @update:model-value="setRoster($event ?? '')"
    /></label>
    <template v-if="widget.type === 'countdown'">
      <label>Événement<InputText
        :model-value="widget.text"
        maxlength="120"
        placeholder="le contrôle de géométrie"
        @update:model-value="update({ text: $event ?? '' })"
      /></label>
      <label>Date<InputText
        :model-value="widget.date"
        type="date"
        required
        @update:model-value="update({ date: $event ?? '' })"
      /></label>
    </template>
    <label v-if="widget.type === 'steps'">Étapes · une par ligne<Textarea
      :model-value="widget.text"
      rows="4"
      maxlength="3000"
      placeholder="Lire l’énoncé&#10;Chercher seul&#10;Comparer en binôme"
      @update:model-value="update({ text: $event })"
    /></label>
    <p
      v-if="widget.type === 'lesson'"
      class="module-hint"
    >
      Affiche la séance en cours ou la suivante de la journée. Dépliez le travail attendu ou celui à faire pour plus tard.
    </p>
    <template v-if="widget.type === 'qr'">
      <LatteSelect
        v-if="links.length"
        :model-value="links.find(l => l.data.url === widget.url)?.id ?? ''"
        label="Lien du carnet"
        :options="linkOptions"
        @update:model-value="chooseLink"
      />
      <label>Adresse<InputText
        :model-value="widget.url"
        type="url"
        maxlength="2000"
        placeholder="https://"
        @update:model-value="setUrl($event ?? '')"
      /></label>
      <label>Légende · facultative<InputText
        :model-value="widget.text"
        maxlength="120"
        @update:model-value="update({ text: $event ?? '' })"
      /></label>
    </template>
    <template v-if="widget.type === 'groups'">
      <label>Liste des élèves · un nom par ligne<Textarea
        :model-value="widget.text"
        rows="4"
        maxlength="3000"
        @update:model-value="update({ text: $event })"
      /></label>
      <div class="module-grid-options">
        <LatteSelect
          :model-value="widget.groupBy"
          label="Former"
          :options="[{ label: 'un nombre de groupes', value: 'count' }, { label: 'des groupes de', value: 'size' }]"
          @update:model-value="update({ groupBy: $event })"
        />
        <label>{{ widget.groupBy === 'size' ? 'Élèves par groupe' : 'Nombre de groupes' }}<InputText
          :model-value="String(widget.groupValue ?? '')"
          type="number"
          min="2"
          max="30"
          required
          @update:model-value="update({ groupValue: Number($event) })"
        /></label>
      </div>
    </template>
    <fieldset
      v-if="widget.type === 'timer'"
      class="timer-duration"
    >
      <legend>Durée de départ</legend>
      <label>Minutes<InputText
        type="number"
        min="0"
        max="240"
        :model-value="String(widget.minutes ?? 5)"
        @update:model-value="setDuration('minutes', $event ?? '')"
      /></label>
      <label>Secondes<InputText
        type="number"
        min="0"
        max="59"
        :model-value="String(widget.seconds ?? 0)"
        @update:model-value="setDuration('seconds', $event ?? '')"
      /></label>
    </fieldset>
    <div
      v-if="mode === 'grid' && columns > 1"
      class="module-grid-options"
    >
      <LatteSelect
        :model-value="Math.min(widget.span ?? 1, columns)"
        label="Largeur"
        :options="spanOptions"
        @update:model-value="update({ span: $event })"
      />
      <label
        v-if="index > 0"
        class="check-label"
      ><Checkbox
        binary
        :model-value="widget.newRow"
        @update:model-value="update({ newRow: $event })"
      /> Nouvelle ligne</label>
    </div>
  </article>
</template>

<style scoped lang="scss">
// Settings rows use the same tint as the module they configure on the board.
article {
  display: grid;
  gap: var(--space-2);
  padding: var(--space-2) var(--space-3);
  border: 1px solid var(--line);
  border-radius: var(--radius-md);
  color: var(--ink);
  background: var(--module-surface);

  input[type='number'] {
    max-width: 7rem;
  }
}

.widget-settings-head {
  gap: var(--space-1);

  strong {
    margin-right: auto;
  }

  > svg {
    color: var(--module-label);
  }

  .icon-button {
    width: 32px;
    height: 32px;
  }
}

.module-grid-options {
  display: flex;
  flex-wrap: wrap;
  gap: var(--space-2) var(--space-4);
  align-items: end;

  .check-label {
    min-height: 42px;
  }
}

.timer-duration {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 7rem));
  gap: var(--space-3);
  margin: 0;
  border: 0;
  padding: 0;

  legend {
    margin-block-end: var(--space-2);
    padding: 0;
    font-weight: var(--weight-semibold);
  }
}

.module-hint {
  margin: 0;
  font-size: var(--text-md);
  color: var(--muted);
}
</style>
