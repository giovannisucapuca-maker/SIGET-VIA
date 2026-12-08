// SIGET-VÍA — Configuración de Vitest para las pruebas unitarias de la capa
// de presentación. Las pruebas están en tests/unitarias (fuera de src/).
import { defineConfig } from 'vitest/config';

export default defineConfig({
  test: {
    dir: '../../tests/unitarias',
    include: ['**/*.test.ts'],
    environment: 'node',
    reporters: ['verbose']
  }
});
