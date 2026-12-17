<script setup lang="ts">
withDefaults(defineProps<{ title?: string; subtitle?: string }>(), {
  title: 'dx',
  subtitle: ''
})
</script>

<template>
  <div class="dx-terminal">
    <div class="dx-terminal__bar" aria-hidden="true">
      <span class="dx-terminal__dot"></span>
      <span class="dx-terminal__dot"></span>
      <span class="dx-terminal__dot"></span>
      <span class="dx-terminal__title">{{ title }}</span>
      <span v-if="subtitle" class="dx-terminal__subtitle">{{ subtitle }}</span>
    </div>
    <div class="dx-terminal__body">
      <slot />
    </div>
  </div>
</template>

<style scoped>
.dx-terminal {
  margin: 1.5rem 0;
  border: 1px solid var(--dx-border);
  border-radius: 6px;
  background: var(--dx-surface-deep);
  overflow: hidden;
}

.dx-terminal__bar {
  display: flex;
  align-items: center;
  gap: 0.45rem;
  padding: 0.55rem 0.8rem;
  border-bottom: 1px solid var(--dx-border);
  background: var(--dx-surface);
}

.dx-terminal__dot {
  width: 0.6rem;
  height: 0.6rem;
  border-radius: 50%;
  background: var(--dx-border);
}

.dx-terminal__title {
  margin-left: 0.35rem;
  font-family: var(--vp-font-family-mono);
  font-size: 0.78rem;
  color: var(--dx-text);
}

.dx-terminal__subtitle {
  margin-left: auto;
  font-family: var(--vp-font-family-mono);
  font-size: 0.72rem;
  color: var(--dx-muted);
}

.dx-terminal__body {
  padding: 0.9rem 1rem;
}

.dx-terminal__body :deep(pre) {
  margin: 0;
  background: transparent;
  border: 0;
  padding: 0;
  overflow-x: auto;
  font-size: 0.8rem;
  line-height: 1.55;
}

.dx-terminal__body :deep(pre code) {
  font-family: var(--vp-font-family-mono);
  color: var(--dx-text);
}
</style>
