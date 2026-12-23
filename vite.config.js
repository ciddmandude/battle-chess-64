import { defineConfig } from 'vite';
export default defineConfig({ build: { rollupOptions: { input: { game: 'index.html', viewer: 'viewer.html' } } } }); // two pages
