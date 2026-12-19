import withNuxt from './carnet/.nuxt/eslint.config.mjs'

export default withNuxt({
  ignores: ['**/.data/**', '**/.cloudflare/**', '**/.nuxt/**', '**/.output/**', '**/dist/**']
}, {
  rules: {
    'curly': ['error', 'all'],
    '@typescript-eslint/no-explicit-any': 'off',
    'vue/multi-word-component-names': 'off',
    'import/first': 'off',
    'vue/no-v-html': 'off'
  }
}).override('nuxt/stylistic', {
  rules: {
    '@stylistic/comma-dangle': ['error', 'never']
  }
})
