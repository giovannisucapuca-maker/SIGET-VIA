// =====================================================
// SIGET-VÍA — CONFIGURACIÓN DE PRUEBAS DE INTERFAZ (Playwright)
//   npm run test:ui              (pruebas en segundo plano)
//   npm run test:ui -- --headed  (viendo el navegador)
//   npx playwright show-report tests/ui/reporte   (informe HTML)
//
// Playwright levanta solo:
//   1) la API de prueba (capa de negocio real + datos simulados) en :4100
//   2) la capa de presentación (Vite) en :5174 apuntando a esa API
// No toca SQL Server ni interfiere con npm run dev:api / dev:web.
// =====================================================
import { defineConfig, devices } from '@playwright/test';

const navegador = process.env.PW_CHANNEL
  ? { channel: process.env.PW_CHANNEL }          // chrome | msedge (ya instalados en Windows)
  : process.env.PW_CHROME
    ? { launchOptions: { executablePath: process.env.PW_CHROME } }
    : {};                                         // Chromium de: npx playwright install chromium

export default defineConfig({
  testDir: '.',
  testMatch: '**/*.spec.mjs',
  timeout: 30_000,
  fullyParallel: false,
  workers: 1,
  retries: 0,
  outputDir: './resultados',
  reporter: [['list'], ['html', { outputFolder: './reporte', open: 'never' }]],
  use: {
    baseURL: 'http://localhost:5174',
    locale: 'es-PE',
    timezoneId: 'America/Lima',
    screenshot: 'only-on-failure',
    trace: 'retain-on-failure',
    ...navegador
  },
  projects: [
    { name: 'escritorio', use: { ...devices['Desktop Chrome'], ...navegador } }
  ],
  webServer: [
    {
      command: 'node --import ./tests/apoyo/registrar.mjs tests/ui/servidor-api-prueba.mjs',
      cwd: '../..',
      url: 'http://localhost:4100/api/health',
      reuseExistingServer: false,
      timeout: 60_000
    },
    {
      command: 'npm run dev -w siget-via-presentacion -- --port 5174 --strictPort',
      cwd: '../..',
      url: 'http://localhost:5174',
      reuseExistingServer: false,
      timeout: 120_000,
      env: { VITE_API_URL: 'http://localhost:4100/api' }
    }
  ]
});
