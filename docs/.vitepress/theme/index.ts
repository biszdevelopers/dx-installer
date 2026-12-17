import DefaultTheme from 'vitepress/theme'
import TerminalWindow from './components/TerminalWindow.vue'
import '@fontsource-variable/noto-sans'
import '@fontsource-variable/noto-sans-mono'
import './style.css'

export default {
  extends: DefaultTheme,
  enhanceApp({ app }) {
    app.component('TerminalWindow', TerminalWindow)
  }
}
