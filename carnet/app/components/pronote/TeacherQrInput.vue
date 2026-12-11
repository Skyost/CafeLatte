<script setup lang="ts">
import { Camera, FileImage } from '@lucide/vue'
import { teacherQr, type TeacherQr } from '#shared/teacher-qr'

const emit = defineEmits<{ read: [TeacherQr] }>()
const picker = ref<HTMLInputElement>(),
  video = ref<HTMLVideoElement>(),
  camera = ref(false),
  message = ref('')
let stream: MediaStream | undefined,
  timer: ReturnType<typeof setTimeout> | undefined,
  run = 0
function stop() {
  ++run
  clearTimeout(timer)
  stream?.getTracks().forEach(track => track.stop())
  stream = undefined
  camera.value = false
}
onBeforeUnmount(stop)
async function read(source: CanvasImageSource, width: number, height: number) {
  const scale = Math.min(1, 1600 / Math.max(width, height))
  const canvas = document.createElement('canvas')
  canvas.width = Math.round(width * scale)
  canvas.height = Math.round(height * scale)
  const ctx = canvas.getContext('2d', { willReadFrequently: true })
  if (!ctx || !canvas.width || !canvas.height) {
    return
  }
  ctx.drawImage(source, 0, 0, canvas.width, canvas.height)
  const pixels = ctx.getImageData(0, 0, canvas.width, canvas.height)
  const { default: decode } = await import('jsqr')
  const result = decode(pixels.data, pixels.width, pixels.height, { inversionAttempts: 'attemptBoth' })
  return result ? teacherQr(result.data) : undefined
}
async function file(event: Event) {
  stop()
  const input = event.target as HTMLInputElement,
    image = input.files?.[0]
  input.value = ''
  if (!image) {
    return
  }
  message.value = ''
  const uri = URL.createObjectURL(image)
  try {
    if (image.size > 12 * 1024 * 1024) {
      throw Error('Choisissez une image de moins de 12 Mo.')
    }
    const img = new Image()
    img.src = uri
    await img.decode()
    const data = await read(img, img.naturalWidth, img.naturalHeight)
    if (!data) {
      throw Error('Aucun QR lisible dans cette image. Choisissez une capture nette du code entier.')
    }
    emit('read', data)
  }
  catch (e) {
    message.value = e instanceof Error ? e.message : 'Image illisible.'
  }
  finally {
    URL.revokeObjectURL(uri)
  }
}
async function scan() {
  stop()
  const ticket = run
  message.value = ''
  try {
    const media = await navigator.mediaDevices.getUserMedia({
      video: {
        facingMode: {
          ideal: 'environment'
        }
      },
      audio: false
    })
    if (ticket !== run) {
      media.getTracks().forEach(t => t.stop())
      return
    }
    stream = media
    camera.value = true
    await nextTick()
    video.value!.srcObject = media
    await video.value!.play()
    async function next() {
      if (ticket !== run || !video.value) {
        return
      }
      try {
        const v = video.value
        if (v.readyState >= 2) {
          const data = await read(v, v.videoWidth, v.videoHeight)
          if (ticket !== run) {
            return
          }
          if (data) {
            stop()
            emit('read', data)
            return
          }
        }
        timer = setTimeout(next, 230)
      }
      catch (e) {
        if (ticket === run) {
          stop()
          message.value = e instanceof Error ? e.message : 'QR illisible.'
        }
      }
    }
    await next()
  }
  catch {
    if (ticket === run) {
      stop()
      message.value = 'Caméra indisponible. Autorisez son accès ou importez une image du QR.'
    }
  }
}
</script>

<template>
  <div>
    <div class="actions">
      <Button
        type="button"
        variant="outlined"
        @click="camera ? stop() : scan()"
      >
        <Camera :size="16" />{{ camera ? 'Arrêter la caméra' : 'Scanner le QR' }}
      </Button><Button
        type="button"
        variant="outlined"
        @click="picker?.click()"
      >
        <FileImage :size="16" />Importer une image
      </Button>
    </div>
    <input
      ref="picker"
      type="file"
      accept="image/*"
      hidden
      aria-label="Image du QR PRONOTE"
      @change="file"
    >
    <video
      v-if="camera"
      ref="video"
      playsinline
      muted
      aria-label="Aperçu de la caméra"
      class="camera"
    />
    <ActionFeedback
      :message="message"
      failed
    />
  </div>
</template>

<style scoped lang="scss">
.camera {
  width: 23rem;
  max-width: 100%;
  border-radius: var(--radius-lg);
}
</style>
