// =====================================================
// SIGET-VÍA — PRUEBAS DE INTERFAZ DE USUARIO (Playwright)
// Recorren la aplicación en un navegador real, como lo haría un
// usuario: escriben en formularios, pulsan botones y comprueban lo
// que aparece en pantalla.
//   npm run test:ui
// Usuarios de prueba (solo existen en la API de prueba):
//   admin@prueba.pe / Clave123   (Administrador)
//   ventas@prueba.pe / Clave123  (Personal de ventas)
// =====================================================
import { test, expect } from '@playwright/test';

const CLAVE = 'Clave123';

async function iniciarSesion(page, correo, clave = CLAVE) {
  await page.goto('/login');
  await page.getByPlaceholder('correo@ejemplo.com').fill(correo);
  await page.locator('input[name="password"]').fill(clave);
  await page.getByRole('button', { name: 'Ingresar' }).click();
}

const menu = page => page.getByRole('navigation', { name: 'Menú principal' });

// -----------------------------------------------------
// INICIO DE SESIÓN
// -----------------------------------------------------
test.describe('Inicio de sesión', () => {
  test('UI-01 muestra el formulario de acceso', async ({ page }) => {
    await page.goto('/login');
    await expect(page.getByRole('heading', { name: 'Iniciar sesión' })).toBeVisible();
    await expect(page.getByPlaceholder('correo@ejemplo.com')).toBeVisible();
    await expect(page.locator('input[name="password"]')).toHaveAttribute('type', 'password');
    await expect(page.getByRole('button', { name: 'Ingresar' })).toBeEnabled();
  });

  test('UI-02 el botón del ojo muestra y oculta la contraseña', async ({ page }) => {
    await page.goto('/login');
    const clave = page.locator('input[name="password"]');
    await clave.fill('MiClave123');

    await page.getByRole('button', { name: 'Mostrar contraseña' }).click();
    await expect(clave).toHaveAttribute('type', 'text');

    await page.getByRole('button', { name: 'Ocultar contraseña' }).click();
    await expect(clave).toHaveAttribute('type', 'password');
  });

  test('UI-03 credenciales incorrectas muestran un mensaje y no ingresan', async ({ page }) => {
    await iniciarSesion(page, 'admin@prueba.pe', 'ClaveEquivocada1');
    await expect(page.locator('.alert')).toContainText('Credenciales inválidas');
    await expect(page).toHaveURL(/\/login$/);
  });

  test('UI-04 el administrador ingresa y ve su nombre y el botón Salir', async ({ page }) => {
    await iniciarSesion(page, 'admin@prueba.pe');
    await expect(page).toHaveURL(/\/panel$/);
    await expect(page.locator('.barra-nombre')).toContainText('Ana Quispe');
    await expect(page.locator('.barra-avatar')).toHaveText('AQ');
    await expect(page.getByRole('button', { name: 'Salir' })).toBeVisible();
  });

  test('UI-05 Salir cierra la sesión y protege el panel', async ({ page }) => {
    await iniciarSesion(page, 'admin@prueba.pe');
    await expect(page).toHaveURL(/\/panel$/);
    await page.getByRole('button', { name: 'Salir' }).click();

    await page.goto('/panel');
    await expect(page).not.toHaveURL(/\/panel$/);
  });
});

// -----------------------------------------------------
// MENÚ Y PERMISOS POR PERFIL
// -----------------------------------------------------
test.describe('Menú según el perfil', () => {
  test('UI-06 el administrador ve el menú agrupado por áreas', async ({ page }) => {
    await iniciarSesion(page, 'admin@prueba.pe');
    const nav = menu(page);
    for (const grupo of ['Operación', 'Comercial', 'Atención al cliente', 'Administración']) {
      await expect(nav.locator('.nav-grupo', { hasText: grupo })).toBeVisible();
    }
    for (const enlace of ['Rutas', 'Viajes', 'Ventas', 'Usuarios', 'Auditoría', 'Reportes']) {
      await expect(nav.getByRole('link', { name: enlace, exact: true })).toBeVisible();
    }
  });

  test('UI-07 el personal de ventas solo ve sus opciones', async ({ page }) => {
    await iniciarSesion(page, 'ventas@prueba.pe');
    await expect(page.locator('.barra-nombre')).toContainText('Personal de ventas');
    const nav = menu(page);
    for (const enlace of ['Inicio', 'Reservas', 'Ventas', 'Pagos']) {
      await expect(nav.getByRole('link', { name: enlace, exact: true })).toBeVisible();
    }
    for (const oculto of ['Usuarios', 'Auditoría', 'Rutas', 'Buses', 'Reportes']) {
      await expect(nav.getByRole('link', { name: oculto, exact: true })).toHaveCount(0);
    }
  });

  test('UI-08 ventas no puede abrir Usuarios escribiendo la dirección', async ({ page }) => {
    await iniciarSesion(page, 'ventas@prueba.pe');
    await expect(page).toHaveURL(/\/panel$/);
    await page.goto('/usuarios');
    // La ruta protegida lo devuelve a su inicio sin mostrar la gestión de usuarios.
    await expect(page).toHaveURL(/\/panel$/);
    await expect(page.getByRole('heading', { name: 'Gestión de usuarios' })).toHaveCount(0);
    await expect(page.getByRole('heading', { name: 'Hola, Vera' })).toBeVisible();
  });

  test('UI-09 la barra superior indica la sección actual', async ({ page }) => {
    await iniciarSesion(page, 'admin@prueba.pe');
    await menu(page).getByRole('link', { name: 'Terminales', exact: true }).click();
    await expect(page).toHaveURL(/\/terminales$/);
    await expect(page.locator('.barra-ubicacion')).toContainText('Operación');
    await expect(page.locator('.barra-ubicacion')).toContainText('Terminales');
  });
});

// -----------------------------------------------------
// PORTAL PÚBLICO: BÚSQUEDA DE VIAJES
// -----------------------------------------------------
test.describe('Búsqueda pública de viajes', () => {
  test('UI-10 buscar LIMA → TRUJILLO muestra las salidas como horarios', async ({ page }) => {
    await page.goto('/viajes/publico');
    await page.getByPlaceholder('Ej. Juliaca').fill('Lima');
    await page.getByPlaceholder('Ej. Arequipa').fill('Trujillo');
    await page.getByRole('button', { name: 'Buscar viajes' }).click();

    const tarjetas = page.locator('.via-horario');
    await expect(tarjetas).toHaveCount(2);

    const primera = tarjetas.first();
    await expect(primera.locator('.via-trayecto-ciudad').first()).toHaveText('LIMA');
    await expect(primera.locator('.via-trayecto-ciudad').last()).toHaveText('TRUJILLO');
    await expect(primera).toContainText('Terminal Vía – Nicolás Arriola');
    await expect(primera).toContainText('57 asientos disponibles');
  });

  test('UI-11 un viaje lleno se muestra sin asientos disponibles', async ({ page }) => {
    await page.goto('/viajes/publico');
    await page.getByPlaceholder('Ej. Arequipa').fill('Trujillo');
    await page.getByRole('button', { name: 'Buscar viajes' }).click();
    await expect(page.locator('.via-horario').nth(1)).toContainText('Sin asientos disponibles');
  });

  test('UI-12 una búsqueda sin resultados no muestra tarjetas', async ({ page }) => {
    await page.goto('/viajes/publico');
    await page.getByPlaceholder('Ej. Arequipa').fill('Cusco');
    await page.getByRole('button', { name: 'Buscar viajes' }).click();
    await expect(page.locator('.via-horario')).toHaveCount(0);
  });

  test('UI-13 el enlace Iniciar sesión lleva al acceso', async ({ page }) => {
    await page.goto('/');
    await page.getByRole('link', { name: 'Iniciar sesión' }).click();
    await expect(page).toHaveURL(/\/login$/);
  });
});

// -----------------------------------------------------
// REGISTRO DE CLIENTES: VALIDACIONES EN PANTALLA
// -----------------------------------------------------
test.describe('Registro de clientes', () => {
  async function llenarDatos(page, clave, confirmar) {
    await page.goto('/registro');
    await page.getByPlaceholder('Ingresa tus nombres').fill('Rosa');
    await page.getByPlaceholder('Ingresa tus apellidos').fill('Condori Huamán');
    await page.getByPlaceholder('correo@ejemplo.com').fill('rosa.condori@prueba.pe');
    await page.getByPlaceholder('987654321').fill('987654321');
    await page.getByPlaceholder('Crea una contraseña segura').fill(clave);
    await page.getByPlaceholder('Repite tu contraseña').fill(confirmar);
  }
  const enviar = page => page.locator('button.registro-boton').click();
  const error = page => page.locator('.registro-error');

  test('UI-14 no envía una contraseña demasiado corta', async ({ page }) => {
    await llenarDatos(page, 'corta', 'corta');
    await enviar(page);
    // El propio navegador bloquea el envío (minlength=8) y marca el campo.
    const valida = await page.getByPlaceholder('Crea una contraseña segura')
      .evaluate(el => el.validity.valid);
    expect(valida).toBe(false);
    await expect(page).toHaveURL(/\/registro$/);
  });

  test('UI-15 rechaza una contraseña sin mayúscula ni número', async ({ page }) => {
    await llenarDatos(page, 'solominusculas', 'solominusculas');
    await enviar(page);
    await expect(error(page)).toContainText('una mayúscula, una minúscula y un número');
  });

  test('UI-16 rechaza contraseñas que no coinciden', async ({ page }) => {
    await llenarDatos(page, 'Segura2026', 'Segura2027');
    await enviar(page);
    await expect(error(page)).toHaveText('Las contraseñas no coinciden.');
  });

  test('UI-17 exige aceptar el aviso de privacidad', async ({ page }) => {
    await llenarDatos(page, 'Segura2026', 'Segura2026');
    await enviar(page);
    await expect(error(page)).toContainText('aviso de privacidad');
  });
});

// -----------------------------------------------------
// DISEÑO ADAPTABLE (CELULAR)
// -----------------------------------------------------
test.describe('Vista en celular', () => {
  test.use({ viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true });

  test('UI-18 la portada no se desborda a lo ancho y el buscador es usable', async ({ page }) => {
    await page.goto('/');
    const ancho = await page.evaluate(() => document.documentElement.scrollWidth);
    expect(ancho).toBeLessThanOrEqual(390);
    await expect(page.getByRole('button', { name: 'Buscar viajes' })).toBeVisible();
    await expect(page.getByRole('navigation', { name: 'Navegación principal' })).toBeVisible();
  });

  test('UI-19 el acceso se puede usar en celular', async ({ page }) => {
    await iniciarSesion(page, 'admin@prueba.pe');
    await expect(page).toHaveURL(/\/panel$/);
    await expect(page.getByRole('button', { name: 'Salir' })).toBeVisible();
  });
});
