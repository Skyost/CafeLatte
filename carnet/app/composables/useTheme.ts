/** Storage key also read by the inline script in nuxt.config.ts before the first paint. */
const themePreference = 'cafe-latte.theme'

/** Appearance saved on this browser. In auto mode the system color scheme selects the palette. */
export type ThemeChoice = 'auto' | 'light' | 'dark'

function apply(choice: ThemeChoice) {
  if (choice === 'auto') {
    delete document.documentElement.dataset.theme
  }
  else {
    document.documentElement.dataset.theme = choice
  }
}

/** Follow the device's appearance, or keep the notebook light or dark on this browser. */
export function useTheme() {
  const theme = useState<ThemeChoice>('theme', () => 'auto')
  onMounted(() => {
    try {
      const stored = localStorage.getItem(themePreference)
      theme.value = stored === 'light' || stored === 'dark' ? stored : 'auto'
    }
    catch { /* Private browsing: keep the device's appearance. */ }
  })
  watch(theme, (choice) => {
    apply(choice)
    try {
      if (choice === 'auto') {
        localStorage.removeItem(themePreference)
      }
      else {
        localStorage.setItem(themePreference, choice)
      }
    }
    catch { /* The choice still applies until the page is closed. */ }
  })
  return theme
}
