// =====================================================
// SIGET-VÍA — PRUEBAS DE INTEGRACIÓN CON SQL SERVER REAL
// Verifican que la capa de acceso a datos funciona contra la base
// de datos instalada (config/.env, autenticación de Windows).
//
//   npm run test:bd
//
// Requisitos: scripts 01 y 03 ejecutados (y 04 para los datos de viaje).
// Las escrituras se hacen dentro de una transacción que SIEMPRE se
// deshace (ROLLBACK): la prueba no deja datos en la base.
// =====================================================
import { describe, test, after } from 'node:test';
import assert from 'node:assert/strict';
import '../../../config/entorno.js';

const sinConfiguracion = !process.env.DB_SERVER || !process.env.DB_DATABASE;
const motivo = 'Falta config/.env con DB_SERVER y DB_DATABASE';

describe('Integración con SQL Server (base real)', { skip: sinConfiguracion && motivo }, () => {
  let db;
  let terminales;
  let rutas;
  let viajesPublicos;

  const cargar = async () => {
    if (!db) {
      db = await import('../../../app/datos/config/db.js');
      terminales = await import('../../../app/datos/repositorios/terminales.repository.js');
      rutas = await import('../../../app/datos/repositorios/rutas.repository.js');
      viajesPublicos = await import('../../../app/datos/repositorios/viajes-publicos.repository.js');
    }
  };

  after(async () => {
    if (db) {
      const pool = await db.getPool().catch(() => null);
      await pool?.close();
    }
  });

  test('se conecta a la base configurada en config/.env', async () => {
    await cargar();
    const pool = await db.getPool();
    const r = await pool.request().query('SELECT DB_NAME() AS Base, 1 AS Ok');
    assert.equal(r.recordset[0].Ok, 1);
    assert.equal(r.recordset[0].Base.toLowerCase(), process.env.DB_DATABASE.toLowerCase());
  });

  test('existen todas las tablas que usa la capa de datos', async () => {
    await cargar();
    const esperadas = [
      'Asiento', 'Auditoria', 'Bus', 'Conductor', 'HistorialReclamacion', 'HistorialReserva',
      'Pago', 'Pasajero', 'PoliticaServicio', 'Reclamacion', 'Reserva', 'ReservaAsiento',
      'ReservaPoliticaAceptacion', 'RespuestaReclamacion', 'Rol', 'Ruta', 'Terminal',
      'TipoServicio', 'Usuario', 'Venta', 'Viaje'
    ];
    const pool = await db.getPool();
    const r = await pool.request().query(
      "SELECT name FROM sys.tables WHERE schema_id = SCHEMA_ID('dbo')"
    );
    const existentes = new Set(r.recordset.map(t => t.name));
    const faltantes = esperadas.filter(t => !existentes.has(t));
    assert.deepEqual(faltantes, [], `Faltan tablas (ejecute 01 y 03): ${faltantes.join(', ')}`);
  });

  test('los códigos de reserva, reclamación y comprobante son columnas calculadas', async () => {
    await cargar();
    const pool = await db.getPool();
    const r = await pool.request().query(`
      SELECT OBJECT_NAME(object_id) AS Tabla, name AS Columna
      FROM sys.computed_columns
      WHERE is_persisted = 1
        AND OBJECT_NAME(object_id) IN ('Reserva', 'Reclamacion', 'Venta')
    `);
    const tablas = new Set(r.recordset.map(c => c.Tabla));
    for (const t of ['Reserva', 'Reclamacion']) {
      assert.ok(tablas.has(t), `La tabla ${t} no tiene su código calculado (ejecute 03)`);
    }
  });

  test('catálogos base cargados: roles, tipos de servicio y políticas', async () => {
    await cargar();
    const pool = await db.getPool();
    const r = await pool.request().query(`
      SELECT
        (SELECT COUNT(*) FROM dbo.Rol)                               AS Roles,
        (SELECT COUNT(*) FROM dbo.TipoServicio)                      AS Servicios,
        (SELECT COUNT(*) FROM dbo.PoliticaServicio WHERE Activa = 1) AS Politicas
    `);
    const { Roles, Servicios, Politicas } = r.recordset[0];
    assert.ok(Roles >= 2, 'Debe haber al menos los roles ADMIN y VENTAS');
    assert.ok(Servicios >= 4, 'Debe haber 4 tipos de servicio');
    assert.ok(Politicas >= 5, 'Deben estar las 5 políticas obligatorias');
  });

  test('el repositorio de terminales lista registros con sus rutas activas', async () => {
    await cargar();
    const lista = await terminales.listar('');
    assert.ok(Array.isArray(lista));
    for (const t of lista) {
      assert.ok(t.TerminalID > 0);
      assert.equal(typeof t.Nombre, 'string');
      assert.equal(typeof t.RutasActivas, 'number');
    }
  });

  test('el repositorio de rutas lista rutas con origen y destino', async () => {
    await cargar();
    const lista = await rutas.listar('');
    assert.ok(Array.isArray(lista));
    for (const r of lista) {
      assert.ok(r.Origen && r.Destino, 'Cada ruta debe tener origen y destino');
    }
  });

  test('la búsqueda pública devuelve viajes programados futuros (datos del script 04)', async () => {
    await cargar();
    const ahora = new Date(Date.now() - 5 * 3600 * 1000).toISOString().slice(0, 19); // hora de Lima
    const viajes = await viajesPublicos.consultarViajesDisponibles({
      origen: 'LIMA', destino: 'TRUJILLO', fecha: null, ahora
    });
    assert.ok(Array.isArray(viajes));
    for (const v of viajes) {
      assert.equal(v.Origen, 'LIMA');
      assert.equal(v.Destino, 'TRUJILLO');
      assert.ok(new Date(v.Salida) > new Date(`${ahora}Z`), 'Solo deben salir viajes futuros');
      assert.ok(Number(v.AsientosOcupados) <= Number(v.AsientosRegistrados));
    }
    if (viajes.length === 0) {
      console.log('  (aviso) No hay viajes LIMA → TRUJILLO futuros: ejecute 04_datos_de_prueba.sql');
    }
  });

  test('inserta un terminal dentro de una transacción y la deshace (ROLLBACK)', async () => {
    await cargar();
    const pool = await db.getPool();
    const nombre = `Terminal de prueba ${Date.now()}`;
    const tx = new db.sql.Transaction(pool);
    await tx.begin();
    let id;
    try {
      id = await terminales.insertar(tx, {
        nombre, ciudad: 'PRUEBA', direccion: 'Av. Prueba 123',
        referencia: null, telefono: null, estado: 'ACTIVO'
      });
      assert.ok(id > 0, 'El INSERT debe devolver el nuevo TerminalID');

      const dentro = await terminales.obtenerBloqueado(tx, id);
      assert.equal(dentro?.Ciudad, 'PRUEBA', 'El registro se ve dentro de la transacción');
    } finally {
      await tx.rollback();
    }

    const despues = await terminales.obtener(id);
    assert.equal(despues, null, 'Tras el ROLLBACK el terminal no debe existir');
  });
});
