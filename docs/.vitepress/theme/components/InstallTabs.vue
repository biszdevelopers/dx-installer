<script setup lang="ts">
import { computed, ref } from 'vue'

type Target = { id: string; label: string; command: string; note: string }

const targets: Target[] = [
  {
    id: 'windows',
    label: 'Windows',
    command: 'irm https://biszdevelopers.github.io/dx-installer/install.ps1 | iex',
    note: 'Windows PowerShell 5.1 or PowerShell 7+'
  },
  {
    id: 'macos',
    label: 'macOS',
    command: 'curl -fsSL https://biszdevelopers.github.io/dx-installer/install.sh | sh',
    note: 'Intel or Apple Silicon'
  },
  {
    id: 'linux',
    label: 'Linux',
    command: 'curl -fsSL https://biszdevelopers.github.io/dx-installer/install.sh | sh',
    note: 'Debian, Ubuntu, Fedora, Arch, openSUSE, Alpine, and derivatives'
  },
  {
    id: 'freebsd',
    label: 'FreeBSD',
    command: 'curl -fsSL https://biszdevelopers.github.io/dx-installer/install.sh | sh',
    note: 'FreeBSD 15 amd64'
  }
]

const active = ref('windows')
const copied = ref('')
const current = computed(() => targets.find((target) => target.id === active.value) ?? targets[0])

function select(id: string) {
  active.value = id
  copied.value = ''
}

function onKeydown(event: KeyboardEvent) {
  const index = targets.findIndex((target) => target.id === active.value)
  let next = index
  if (event.key === 'ArrowRight') {
    next = (index + 1) % targets.length
  } else if (event.key === 'ArrowLeft') {
    next = (index - 1 + targets.length) % targets.length
  } else if (event.key === 'Home') {
    next = 0
  } else if (event.key === 'End') {
    next = targets.length - 1
  } else {
    return
  }
  event.preventDefault()
  select(targets[next].id)
  document.getElementById('dx-install-tab-' + targets[next].id)?.focus()
}

async function copy() {
  const text = current.value.command
  try {
    if (navigator.clipboard?.writeText) {
      await navigator.clipboard.writeText(text)
    } else {
      const area = document.createElement('textarea')
      area.value = text
      area.setAttribute('readonly', '')
      area.style.position = 'fixed'
      area.style.opacity = '0'
      document.body.appendChild(area)
      area.select()
      document.execCommand('copy')
      document.body.removeChild(area)
    }
    copied.value = current.value.id
    window.setTimeout(() => {
      copied.value = ''
    }, 1600)
  } catch {
    copied.value = ''
  }
}
</script>

<template>
  <div class="dx-install">
    <div class="dx-install__tabs" role="tablist" aria-label="Install command by platform" @keydown="onKeydown">
      <button
        v-for="target in targets"
        :id="'dx-install-tab-' + target.id"
        :key="target.id"
        type="button"
        role="tab"
        class="dx-install__tab"
        :class="{ 'is-active': target.id === active }"
        :aria-selected="target.id === active"
        :aria-controls="'dx-install-' + target.id"
        :tabindex="target.id === active ? 0 : -1"
        @click="select(target.id)"
      >
        {{ target.label }}
      </button>
    </div>
    <div
      :id="'dx-install-' + current.id"
      class="dx-install__panel"
      role="tabpanel"
      :aria-labelledby="'dx-install-tab-' + current.id"
    >
      <code class="dx-install__command">{{ current.command }}</code>
      <button type="button" class="dx-install__copy" :aria-label="'Copy the ' + current.label + ' install command'" @click="copy">
        {{ copied === current.id ? 'Copied' : 'Copy' }}
      </button>
    </div>
    <p class="dx-install__note">{{ current.note }}</p>
  </div>
</template>

<style scoped>
.dx-install {
  margin: 1.5rem 0;
  border: 1px solid var(--dx-border);
  border-radius: 6px;
  background: var(--dx-surface-deep);
  overflow: hidden;
}

.dx-install__tabs {
  display: flex;
  flex-wrap: wrap;
  gap: 0.25rem;
  padding: 0.4rem;
  border-bottom: 1px solid var(--dx-border);
  background: var(--dx-surface);
}

.dx-install__tab {
  border: 0;
  border-radius: 4px;
  padding: 0.35rem 0.7rem;
  background: transparent;
  color: var(--dx-muted);
  font-family: var(--vp-font-family-mono);
  font-size: 0.76rem;
  cursor: pointer;
}

.dx-install__tab:hover {
  color: var(--dx-text);
}

.dx-install__tab.is-active {
  background: var(--vp-c-brand-soft);
  color: var(--vp-c-brand-1);
}

.dx-install__panel {
  display: flex;
  align-items: center;
  gap: 0.75rem;
  padding: 0.9rem 1rem;
}

.dx-install__command {
  flex: 1;
  min-width: 0;
  overflow-x: auto;
  white-space: nowrap;
  font-family: var(--vp-font-family-mono);
  font-size: 0.8rem;
  color: var(--dx-text);
}

.dx-install__copy {
  flex: none;
  border: 1px solid var(--dx-border);
  border-radius: 4px;
  padding: 0.3rem 0.65rem;
  background: transparent;
  color: var(--dx-muted);
  font-family: var(--vp-font-family-mono);
  font-size: 0.72rem;
  cursor: pointer;
}

.dx-install__copy:hover {
  border-color: var(--vp-c-brand-1);
  color: var(--vp-c-brand-1);
}

.dx-install__note {
  margin: 0;
  padding: 0 1rem 0.9rem;
  font-size: 0.8rem;
  color: var(--dx-muted);
}
</style>
