// =====================================================
// SIGET-VÍA — PRUEBAS UNITARIAS — Capa de lógica de negocio
//
// Prueban funciones sueltas de la capa de negocio, sin levantar
// el servidor ni conectarse a la base de datos:
//   · errorHttp: errores de negocio con su código HTTP.
//   · manejadorErrores: cómo se traduce cada error a la respuesta.
//   · verificarToken / esAdministrador: sesión con JWT.
//   · roles, soloRol, admin: permisos por perfil (RNF5).
//   · asyncRoute: los errores asíncronos llegan al manejador.
//
// Ejecutar:  npm run test:unitarias
// =====================================================
import test, { describe } from 'node:test';
import assert from 'node:assert/strict';
import jwt from 'jsonwebtoken';
import { ZodError, z } from 'zod';

process.env.JWT_SECRET = 'clave-de-prueba-unitaria-con-mas-de-32-caracteres';

const { errorHttp } = await import('../../app/negocio/src/utils/errores.js');
const { manejadorErrores, rutaNoEncontrada } =
  await import('../../app/negocio/src/middlewares/errores.middleware.js');
const { asyncRoute } = await import('../../app/negocio/src/middlewares/async-route.js');
const { verificarToken, esAdministrador } =
  await import('../../app/negocio/src/servicios/auth.service.js');
const { roles, soloRol, admin, personalVentas } =
  await import('../../app/negocio/src/seguridad/auth.middleware.js');

// Respuesta HTTP mínima que registra lo que responde el middleware.
function respuestaFalsa() {
  return {
    codigo: 200,
    cuerpo: undefined,
    status(c) { this.codigo = c; return this; },
    json(b) { this.cuerpo = b; return this; }
  };
}

// Ejecuta un middleware y devuelve si llamó a next() y qué respondió.
function ejecutar(middleware, req) {
  const res = respuestaFalsa();
  let continuo = false;
  middleware(req, res, () => { continuo = true; });
  return { continuo, res };
}

const firmar = (datos, opciones = {}) =>
  jwt.sign(datos, process.env.JWT_SECRET, { issuer: 'siget-via', algorithm: 'HS256', ...opciones });

// -----------------------------------------------------
describe('errorHttp', () => {
  test('crea un error de negocio con código 400 por defecto', () => {
    const e = errorHttp('Dato inválido');
    assert.ok(e instanceof Error);
    assert.equal(e.message, 'Dato inválido');
    assert.equal(e.statusCode, 400);
    assert.equal(e.esNegocio, true);
  });

  test('acepta otro código y datos adicionales', () => {
    const e = errorHttp('No existe', 404, { details: ['x'] });
    assert.equal(e.statusCode, 404);
    assert.deepEqual(e.details, ['x']);
  });
});

// -----------------------------------------------------
describe('manejadorErrores', () => {
  const responder = (err) => {
    const res = respuestaFalsa();
    const original = console.error;
    console.error = () => {};
    try { manejadorErrores(err, {}, res, () => {}); } finally { console.error = original; }
    return res;
  };

  test('error de negocio: responde su código y su mensaje', () => {
    const res = responder(errorHttp('Esta reserva ya está cancelada.', 409));
    assert.equal(res.codigo, 409);
    assert.deepEqual(res.cuerpo, { error: 'Esta reserva ya está cancelada.' });
  });

  test('error de validación de Zod: responde 400 con el detalle', () => {
    const r = z.object({ edad: z.number() }).safeParse({ edad: 'diez' });
    const res = responder(new ZodError(r.error.issues));
    assert.equal(res.codigo, 400);
    assert.equal(res.cuerpo.error, 'Datos inválidos');
    assert.ok(Array.isArray(res.cuerpo.details));
  });

  test('clave duplicada de SQL Server (2627): responde 409', () => {
    const res = responder(Object.assign(new Error('Violation of UNIQUE KEY'), { number: 2627 }));
    assert.equal(res.codigo, 409);
  });

  test('índice único de SQL Server (2601) dentro de originalError: responde 409', () => {
    const res = responder(Object.assign(new Error('x'), { originalError: { info: { number: 2601 } } }));
    assert.equal(res.codigo, 409);
  });

  test('clave foránea de SQL Server (547): responde 400', () => {
    const res = responder(Object.assign(new Error('FK'), { number: 547 }));
    assert.equal(res.codigo, 400);
  });

  test('error inesperado: responde 500 sin mostrar detalles internos', () => {
    const res = responder(new Error('Conexión perdida con el servidor 10.0.0.5'));
    assert.equal(res.codigo, 500);
    assert.deepEqual(res.cuerpo, { error: 'Error interno del servidor' });
  });

  test('ruta inexistente: responde 404', () => {
    const res = respuestaFalsa();
    rutaNoEncontrada({}, res);
    assert.equal(res.codigo, 404);
  });
});

// -----------------------------------------------------
describe('verificarToken (sesión con JWT)', () => {
  test('acepta un token válido y devuelve su contenido', () => {
    const token = firmar({ sub: '7', rol: 'VENTAS' });
    const sesion = verificarToken(`Bearer ${token}`);
    assert.equal(sesion.sub, '7');
    assert.equal(sesion.rol, 'VENTAS');
  });

  test('sin cabecera Authorization: 401', () => {
    assert.throws(() => verificarToken(undefined), { statusCode: 401 });
  });

  test('token firmado con otra clave: 401', () => {
    const falso = jwt.sign({ sub: '1', rol: 'ADMINISTRADOR' }, 'otra-clave', { issuer: 'siget-via' });
    assert.throws(() => verificarToken(`Bearer ${falso}`), { statusCode: 401 });
  });

  test('token vencido: 401', () => {
    const vencido = firmar({ sub: '1', rol: 'CLIENTE' }, { expiresIn: -10 });
    assert.throws(() => verificarToken(`Bearer ${vencido}`), { statusCode: 401 });
  });

  test('esAdministrador solo es verdadero para el rol ADMINISTRADOR', () => {
    assert.equal(esAdministrador({ rol: 'ADMINISTRADOR' }), true);
    assert.equal(esAdministrador({ rol: 'VENTAS' }), false);
    assert.equal(esAdministrador(undefined), false);
  });
});

// -----------------------------------------------------
describe('permisos por perfil (middlewares)', () => {
  test('roles(): deja pasar a un rol permitido', () => {
    const r = ejecutar(roles('ADMINISTRADOR', 'VENTAS'), { currentUser: { Rol: 'VENTAS' } });
    assert.equal(r.continuo, true);
  });

  test('roles(): bloquea con 403 a un rol no permitido', () => {
    const r = ejecutar(roles('ADMINISTRADOR', 'VENTAS'), { currentUser: { Rol: 'OPERADOR' } });
    assert.equal(r.continuo, false);
    assert.equal(r.res.codigo, 403);
  });

  test('personalVentas: el cliente no puede entrar a ventas', () => {
    const r = ejecutar(personalVentas, { currentUser: { Rol: 'CLIENTE' } });
    assert.equal(r.res.codigo, 403);
  });

  test('soloRol(): solo el rol indicado, con su mensaje', () => {
    const mw = soloRol('CLIENTE', 'Solo clientes');
    assert.equal(ejecutar(mw, { currentUser: { Rol: 'CLIENTE' } }).continuo, true);
    const r = ejecutar(mw, { currentUser: { Rol: 'ADMINISTRADOR' } });
    assert.equal(r.res.codigo, 403);
    assert.deepEqual(r.res.cuerpo, { error: 'Solo clientes' });
  });

  test('admin(): usa el rol de la sesión', () => {
    assert.equal(ejecutar(admin, { session: { rol: 'ADMINISTRADOR' } }).continuo, true);
    assert.equal(ejecutar(admin, { session: { rol: 'VENTAS' } }).res.codigo, 403);
  });
});

// -----------------------------------------------------
describe('asyncRoute', () => {
  test('un error en un controlador async llega a next(error)', async () => {
    const error = errorHttp('Falló', 409);
    const recibido = await new Promise(resolver => {
      asyncRoute(async () => { throw error; })({}, respuestaFalsa(), resolver);
    });
    assert.equal(recibido, error);
  });
});
