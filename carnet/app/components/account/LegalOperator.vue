<script setup lang="ts">
const { data: instance } = usePublicInstance()
const operator = computed(() => instance.value?.operator)
const contact = computed(() => {
  const value = operator.value?.contact
  if (!value) {
    return undefined
  }
  return value.includes('@') && !value.startsWith('https:')
    ? { href: 'mailto:' + value, label: value }
    : { href: value, label: new URL(value).host }
})
</script>

<template>
  <span>{{ operator?.name || 'l’administrateur de ce serveur'
  }}<template v-if="contact">
    (contact :
    <a
      :href="contact.href"
      :target="contact.href.startsWith('https:') ? '_blank' : undefined"
      rel="noopener"
    >{{
      contact.label
    }}</a>)</template></span>
</template>
