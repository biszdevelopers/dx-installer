<script setup lang="ts">
const groups = [
  { name: 'JavaScript and TypeScript', count: 25, tools: 'Bun, ESLint, pnpm, TypeScript, Vite, Vitest' },
  { name: 'C and C++', count: 23, tools: 'Clang, CMake, GCC, Ninja, GDB, LLDB' },
  { name: 'Python', count: 18, tools: 'Python, pip, uv, pytest, mypy, JupyterLab' },
  { name: 'DevOps and cloud', count: 13, tools: 'AWS CLI, Azure CLI, Ansible, Helm, kubectl, gcloud' },
  { name: 'Embedded', count: 11, tools: 'ESP-IDF, OpenOCD, Arduino CLI, ARM GNU Toolchain, AVRDUDE' },
  { name: 'Security', count: 11, tools: 'Checkov, Gitleaks, Grype, Hadolint, OSV-Scanner, Trivy' },
  { name: 'Rust', count: 10, tools: 'Cargo, rustc, rustup, cargo-audit, cargo-nextest, clippy' },
  { name: 'Java', count: 9, tools: 'OpenJDK, Maven, Gradle, Ant, Checkstyle' },
  { name: 'Go', count: 7, tools: 'Go, Delve, gopls, golangci-lint, govulncheck, staticcheck' },
  { name: '.NET', count: 7, tools: '.NET SDK, runtimes, F#, NuGet tooling, dotnet-format' },
  { name: 'Databases', count: 7, tools: 'SQLite, PostgreSQL client, MySQL client, Redis, MongoDB, DuckDB' },
  { name: 'Mobile', count: 7, tools: 'Android SDK tools, emulator, adb, fastboot' }
]
</script>

<template>
  <div class="dx-toolgroups">
    <article v-for="group in groups" :key="group.name" class="dx-toolgroup">
      <header>
        <h3>{{ group.name }}</h3>
        <span class="dx-toolgroup__count">{{ group.count }}</span>
      </header>
      <p>{{ group.tools }}</p>
    </article>
  </div>
</template>

<style scoped>
.dx-toolgroups {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(240px, 1fr));
  gap: 0.75rem;
  margin: 1.5rem 0;
}

.dx-toolgroup {
  border: 1px solid var(--dx-border);
  border-radius: 6px;
  padding: 0.9rem 1rem;
  background: var(--dx-surface-deep);
}

.dx-toolgroup header {
  display: flex;
  align-items: baseline;
  justify-content: space-between;
  gap: 0.5rem;
}

.dx-toolgroup h3 {
  margin: 0;
  font-size: 0.9rem;
  border: 0;
  padding: 0;
}

.dx-toolgroup__count {
  font-family: var(--vp-font-family-mono);
  font-size: 0.75rem;
  color: var(--vp-c-brand-1);
}

.dx-toolgroup p {
  margin: 0.35rem 0 0;
  font-size: 0.78rem;
  line-height: 1.55;
  color: var(--dx-muted);
}
</style>
