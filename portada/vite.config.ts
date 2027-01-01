import react from '@vitejs/plugin-react';
import { defineConfig } from 'vite';

export default defineConfig({
  plugins: [react()],
  // Las imágenes, las fuentes y el léxico son los de la app, en ../assets.
  server: { fs: { allow: ['..'] } },
});
