<script setup lang="ts">
defineProps<{ items: { value: string; label: string }[] }>()
</script>

<template>
  <dl class="dx-stats">
    <div v-for="item in items" :key="item.label" class="dx-stat">
      <dt class="dx-stat__value">{{ item.value }}</dt>
      <dd class="dx-stat__label">{{ item.label }}</dd>
    </div>
  </dl>
</template>

<style scoped>
.dx-stats {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(140px, 1fr));
  gap: 1px;
  margin: 1.75rem 0;
  padding: 0;
  border: 1px solid var(--dx-border);
  border-radius: 6px;
  background: var(--dx-border);
  overflow: hidden;
}

.dx-stat {
  padding: 1rem 1.1rem;
  background: var(--dx-surface-deep);
}

.dx-stat__value {
  font-family: var(--vp-font-family-mono);
  font-size: 1.35rem;
  font-weight: 650;
  color: var(--dx-text);
}

.dx-stat__label {
  margin: 0.15rem 0 0;
  font-size: 0.78rem;
  color: var(--dx-muted);
}
</style>
