import DefaultTheme from 'vitepress/theme'
import InstallTabs from './components/InstallTabs.vue'
import Pipeline from './components/Pipeline.vue'
import StatStrip from './components/StatStrip.vue'
import TerminalWindow from './components/TerminalWindow.vue'
import ToolGroups from './components/ToolGroups.vue'
import '@fontsource-variable/noto-sans'
import '@fontsource-variable/noto-sans-mono'
import './style.css'

export default {
  extends: DefaultTheme,
  enhanceApp({ app }) {
    app.component('InstallTabs', InstallTabs)
    app.component('Pipeline', Pipeline)
    app.component('StatStrip', StatStrip)
    app.component('TerminalWindow', TerminalWindow)
    app.component('ToolGroups', ToolGroups)
  }
}
