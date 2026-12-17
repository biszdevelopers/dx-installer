import { defineConfig } from 'vitepress'

const repository = 'https://github.com/biszdevelopers/dx-installer'

export default defineConfig({
  lang: 'en-US',
  title: 'DX',
  titleTemplate: ':title | DX',
  description: 'One command to install and configure a developer environment on Windows, macOS, and Linux.',
  base: '/dx-installer/',
  appearance: 'dark',
  lastUpdated: false,
  head: [
    ['link', { rel: 'icon', type: 'image/svg+xml', href: '/dx-installer/favicon.svg' }],
    ['meta', { name: 'theme-color', content: '#151A20' }],
    ['meta', { property: 'og:type', content: 'website' }],
    ['meta', { property: 'og:title', content: 'DX - developer environment bootstrapper' }],
    ['meta', { property: 'og:description', content: 'One command to install and configure a developer environment on Windows, macOS, and Linux.' }]
  ],
  sitemap: {
    hostname: 'https://biszdevelopers.github.io/dx-installer/'
  },
  themeConfig: {
    logo: '/logo.svg',
    siteTitle: 'DX',
    nav: [
      { text: 'Guide', link: '/quick-start' },
      { text: 'Tools', link: '/tool-catalog' },
      { text: 'Platforms', link: '/platform-support' },
      { text: 'v0.1.0-alpha.1', link: `${repository}/releases` }
    ],
    sidebar: [
      {
        text: 'Start here',
        items: [
          { text: 'Quick start', link: '/quick-start' },
          { text: 'Platform support', link: '/platform-support' },
          { text: 'Tool catalog', link: '/tool-catalog' },
          { text: 'Terminal interface', link: '/tui-design' }
        ]
      },
      {
        text: 'Installation and sources',
        items: [
          { text: 'Source selection', link: '/source-selection' },
          { text: 'Regional support', link: '/regional-support' },
          { text: 'Offline installation', link: '/offline-installation' }
        ]
      },
      {
        text: 'Reference',
        items: [
          { text: 'Architecture', link: '/architecture' },
          { text: 'Security model', link: '/security' },
          { text: 'Troubleshooting', link: '/troubleshooting' },
          { text: 'Release process', link: '/release-process' },
          { text: 'GitHub Pages deployment', link: '/github-pages-deployment' }
        ]
      },
      {
        text: 'Build and extend',
        items: [
          { text: 'Adding tools', link: '/adding-tools' },
          { text: 'Manifest authoring', link: '/manifest-authoring' }
        ]
      }
    ],
    socialLinks: [{ icon: 'github', link: repository }],
    editLink: {
      pattern: `${repository}/edit/main/docs/:path`,
      text: 'Edit this page on GitHub'
    },
    footer: {
      message: 'Released under the MIT License.',
      copyright: 'DX contributors'
    },
    search: { provider: 'local' },
    outline: { level: [2, 3], label: 'On this page' },
    docFooter: { prev: 'Previous', next: 'Next' }
  }
})
