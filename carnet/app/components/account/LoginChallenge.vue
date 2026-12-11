<script setup lang="ts">
import { loadTurnstile } from '~/utils/turnstile'

const props = defineProps<{ siteKey: string }>()
const emit = defineEmits<{ token: [string] }>()
const target = useTemplateRef('target')
const state = ref<'waiting' | 'ready' | 'error'>('waiting')
let widget: string | undefined
let generation = 0

function clear() {
  generation++
  if (widget !== undefined) {
    window.turnstile?.remove(widget)
  }
  widget = undefined
}

/** Discard callbacks from a previous attempt when the screen closes or the token expires. */
async function start() {
  clear()
  const current = generation
  state.value = 'waiting'
  emit('token', '')
  try {
    const api = await loadTurnstile()
    if (current !== generation || !target.value) {
      return
    }
    widget = api.render(target.value, {
      'sitekey': props.siteKey,
      'action': 'login_code',
      'appearance': 'interaction-only',
      'callback': (token) => {
        if (current !== generation) {
          return
        }
        state.value = 'ready'
        emit('token', token)
      },
      'expired-callback': () => {
        if (current !== generation) {
          return
        }
        state.value = 'waiting'
        emit('token', '')
      },
      'error-callback': () => {
        if (current !== generation) {
          return
        }
        state.value = 'error'
        emit('token', '')
      }
    })
  }
  catch {
    if (current === generation) {
      state.value = 'error'
    }
  }
}
onMounted(start)
onBeforeUnmount(clear)
</script>

<template>
  <div class="challenge">
    <div ref="target" />
    <small
      v-if="state === 'waiting'"
      role="status"
    >Vérification anti-robot en cours…</small>
    <LatteMessage
      v-if="state === 'error'"
      severity="error"
    >
      La vérification anti-robot n’a pas abouti.
      <Button
        type="button"
        variant="link"
        @click="start"
      >
        Réessayer
      </Button>
    </LatteMessage>
  </div>
</template>

<style scoped lang="scss">
.challenge {
  min-width: 0;
  color: var(--muted);
}
</style>
