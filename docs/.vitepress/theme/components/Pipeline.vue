<script setup lang="ts">
const steps = [
  { index: '01', title: 'Detect', body: 'Operating system, architecture, distribution, package managers, shell, existing tools, and network settings.' },
  { index: '02', title: 'Select', body: 'Pick individual tools or a profile in the terminal interface, or pass IDs on the command line.' },
  { index: '03', title: 'Plan', body: 'Resolve dependencies, drop duplicates, detect conflicts, choose a source, and preview each transaction.' },
  { index: '04', title: 'Approve', body: 'Review sources, versions, commands, scope, digests, and PATH changes before anything runs.' },
  { index: '05', title: 'Install', body: 'Run in dependency order, then verify versions, architectures, and health. Failures stay isolated.' },
  { index: '06', title: 'Clean up', body: 'Restore the terminal, remove temporary files, and report exactly what was installed, skipped, or failed.' }
]
</script>

<template>
  <ol class="dx-pipeline">
    <li v-for="step in steps" :key="step.index" class="dx-pipeline__step">
      <span class="dx-pipeline__index">{{ step.index }}</span>
      <h3>{{ step.title }}</h3>
      <p>{{ step.body }}</p>
    </li>
  </ol>
</template>

<style scoped>
.dx-pipeline {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(220px, 1fr));
  gap: 1px;
  margin: 1.75rem 0;
  padding: 0;
  border: 1px solid var(--dx-border);
  border-radius: 6px;
  background: var(--dx-border);
  list-style: none;
  overflow: hidden;
}

.dx-pipeline__step {
  padding: 1.1rem 1.2rem;
  background: var(--dx-surface-deep);
}

.dx-pipeline__index {
  font-family: var(--vp-font-family-mono);
  font-size: 0.72rem;
  color: var(--vp-c-brand-1);
}

.dx-pipeline__step h3 {
  margin: 0.3rem 0 0.35rem;
  font-size: 0.98rem;
  border: 0;
  padding: 0;
}

.dx-pipeline__step p {
  margin: 0;
  font-size: 0.85rem;
  line-height: 1.6;
  color: var(--dx-muted);
}
</style>
