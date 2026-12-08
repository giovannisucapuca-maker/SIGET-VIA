// =====================================================
// SIGET-VÍA — API DE PRUEBA PARA LAS PRUEBAS DE INTERFAZ
// Levanta la capa de negocio REAL (app/negocio) en el puerto 4100,
// pero con la capa de datos reemplazada por respuestas fijas
// (tests/apoyo/mssql-falso.mjs). Así las pruebas de interfaz no
// necesitan SQL Server y siempre ven los mismos datos.
//
// Lo arranca Playwright automáticamente (tests/ui/playwright.config.mjs):
//   node --import ./tests/apoyo/registrar.mjs tests/ui/servidor-api-prueba.mjs
// =====================================================
import bcrypt from 'bcryptjs';

export const PUERTO = 4100;
export const CLAVE = 'Clave123';

process.env.JWT_SECRET = 'prueba-de-interfaz-'.padEnd(48, 'x');
process.env.DB_SERVER = 'servidor-de-prueba';
process.env.DB_DATABASE = 'SIGET_VIA_DB';
process.env.FRONTEND_URL = 'http://localhost:5174';

const HASH = await bcrypt.hash(CLAVE, 4);

const admin = {
  UsuarioID: 1, RolID: 1, Rol: 'ADMINISTRADOR',
  Nombres: 'Ana', Apellidos: 'Quispe', Correo: 'admin@prueba.pe', Estado: 'ACTIVO'
};
const ventas = {
  UsuarioID: 4, RolID: 4, Rol: 'VENTAS',
  Nombres: 'Vera', Apellidos: 'Mamani', Correo: 'ventas@prueba.pe', Estado: 'ACTIVO'
};

// Salidas siempre en el futuro: mañana a las 21:00 y 21:30 (hora de Lima).
function manana(hora) {
  const d = new Date(Date.now() - 5 * 3600 * 1000 + 24 * 3600 * 1000);
  return `${d.toISOString().slice(0, 10)}T${hora}:00Z`;
}
function sumarHoras(iso, h) {
  return new Date(new Date(iso).getTime() + h * 3600 * 1000).toISOString();
}

const salida1 = manana('21:00');
const salida2 = manana('21:30');
const comunes = {
  Origen: 'LIMA', Destino: 'TRUJILLO',
  TerminalOrigen: 'Terminal Vía – Nicolás Arriola', DireccionOrigen: 'Av. Nicolás Arriola 537, La Victoria',
  TerminalDestino: 'Terrapuerto Trujillo', DireccionDestino: 'Av. Panamericana Norte s/n, Trujillo'
};
const viajes = [
  { ...comunes, ViajeID: 5, Salida: salida1, LlegadaEstimada: sumarHoras(salida1, 8.5), Tarifa: 110,
    BusID: 1, Placa: 'T5V-701', Modelo: 'Marcopolo Paradiso G7 1800 DD', Capacidad: 60,
    TipoServicioID: 3, TipoServicio: 'CAMA', AsientosRegistrados: 60, AsientosOcupados: 3 },
  { ...comunes, ViajeID: 6, Salida: salida2, LlegadaEstimada: sumarHoras(salida2, 8.5), Tarifa: 60,
    BusID: 4, Placa: 'T5V-704', Modelo: 'Irizar i8', Capacidad: 44,
    TipoServicioID: 1, TipoServicio: 'ECONOMICO', AsientosRegistrados: 44, AsientosOcupados: 44 }
];

const R = recordset => ({ recordset, rowsAffected: [recordset.length] });

globalThis.__fakeDb = async (sql, p) => {
  const tiene = (...partes) => partes.every(x => sql.includes(x));

  if (tiene('FROM dbo.Usuario u', 'u.UsuarioID = @id')) return R([Number(p.id) === 4 ? ventas : admin]);
  if (tiene('WHERE u.Correo = @correo')) {
    if (p.correo === admin.Correo) return R([{ ...admin, ContrasenaHash: HASH }]);
    if (p.correo === ventas.Correo) return R([{ ...ventas, ContrasenaHash: HASH }]);
    return R([]);
  }
  if (tiene('AsientosRegistrados')) {
    const o = (p.origen || '').toUpperCase();
    const d = (p.destino || '').toUpperCase();
    return R(viajes.filter(v => (!o || v.Origen.includes(o)) && (!d || v.Destino.includes(d))));
  }
  return R([]);
};

const app = (await import('../../app/negocio/src/app.js')).default;
app.listen(PUERTO, () => console.log(`API de prueba en http://localhost:${PUERTO}/api`));
