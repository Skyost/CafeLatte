<script setup lang="ts">
import { commonLessonCategories } from '#shared/lesson-categories'

const title = defineModel<string>('title', { default: '' })
const category = defineModel<string>('category')
defineProps<{ number?: number }>()
const options = computed(() => [...new Set([...commonLessonCategories, ...(category.value ? [category.value] : [])])])
</script>

<template>
  <div class="course-fields">
    <label>{{ number ? 'Titre du contenu ' + number : 'Titre du contenu' }}
      <InputText
        v-model="title"
        maxlength="1000"
      />
    </label>
    <LatteSelect
      v-model="category"
      :label="number ? 'Type du contenu ' + number : 'Type de contenu'"
      :options="[{ label: 'Aucun type', value: undefined }, ...options.map(name => ({ label: name, value: name }))]"
    />
  </div>
</template>
