/// <reference types="vitest/config" />
import { defineConfig } from 'vite'
import preact from '@preact/preset-vite'
import tailwindcss from '@tailwindcss/vite'
import { viteSingleFile } from 'vite-plugin-singlefile'

// Builds one self-contained dist/index.html (JS, CSS and icons inlined):
// the Zig server embeds it with @embedFile and serves it at /<password>/.
//
// `bun run dev` proxies /<password>/info and /<password>/ws to a running
// FullControlX-web (FCX_URL, default http://127.0.0.1:4043); open
// http://localhost:5173/<password>/ in the browser.
const backend = process.env.FCX_URL ?? 'http://127.0.0.1:4043'

export default defineConfig({
  base: './',
  plugins: [preact(), tailwindcss(), viteSingleFile()],
  server: {
    host: true,
    // The app icon is in assets/ of the repository, outside ui/.
    fs: { allow: ['.', '../../assets'] },
    proxy: {
      '^/[^/]+/info$': { target: backend },
      '^/[^/]+/ws$': { target: backend, ws: true },
    },
  },
  test: {
    environment: 'node',
  },
})
