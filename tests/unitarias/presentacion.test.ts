// =====================================================
// SIGET-VÍA — PRUEBAS UNITARIAS — Capa de presentación
//
// Prueban las reglas que usan los formularios antes de enviar
// datos a la API (carpeta app/presentacion/src/reglas):
// documentos, nombres, teléfonos, buses, montos, rutas,
// terminales, licencias, perfiles y políticas.
//
// Ejecutar:  npm run test:unitarias
// =====================================================
import { describe, test, expect, beforeEach, afterEach, vi } from 'vitest';

import {
  limpiarTexto, normalizarDocumento, validarDNI, validarCE, validarRUC,
  validarDocumento, validarNombre, validarTelefonoPeru, validarCorreo,
  validarPlaca, validarCapacidad, validarDistribucion, validarMonto,
  validarDistancia, validarRangoFechas, campoObligatorio
} from '../../app/presentacion/src/reglas/validaciones';
import { normalizarCiudad, compararCiudad, ciudadValida } from '../../app/presentacion/src/reglas/rutas';
import { terminalesDeCiudad, lugar } from '../../app/presentacion/src/reglas/terminales';
import { licenciaVencida, validarLicencia } from '../../app/presentacion/src/reglas/conductores';
import { fechaValida, calcularEdad } from '../../app/presentacion/src/reglas/reservas';
import { estaActiva, estaVigente } from '../../app/presentacion/src/reglas/politicas';
import { nombreEtapa, ETAPAS_RECLAMACION } from '../../app/presentacion/src/reglas/reclamaciones';
import {
  esPersonal, puedeAcceder, nombrePerfil, rutaInicial, rutaDespuesDeIniciarSesion
} from '../../app/presentacion/src/reglas/sesion';

// -----------------------------------------------------
describe('Documentos de identidad', () => {
  test('DNI: exactamente 8 dígitos (ignora espacios)', () => {
    expect(validarDNI('72451836')).toBe(true);
    expect(validarDNI(' 7245 1836 ')).toBe(true);
    expect(validarDNI('7245183')).toBe(false);
    expect(validarDNI('7245183A')).toBe(false);
  });

  test('Carné de extranjería: de 9 a 12 letras o dígitos', () => {
    expect(validarCE('001234567')).toBe(true);
    expect(validarCE('ab1234567')).toBe(true);
    expect(validarCE('12345678')).toBe(false);
  });

  test('RUC: prefijo válido y dígito verificador correcto', () => {
    expect(validarRUC('20100047218')).toBe(true);
    expect(validarRUC('20100047219')).toBe(false);
    expect(validarRUC('30100047218')).toBe(false);
  });

  test('validarDocumento elige la regla según el tipo', () => {
    expect(validarDocumento('dni', '72451836')).toBe(true);
    expect(validarDocumento('CE', '001234567')).toBe(true);
    expect(validarDocumento('PASAPORTE', 'C02841753')).toBe(false);
  });

  test('normalizarDocumento quita espacios y pasa a mayúsculas', () => {
    expect(normalizarDocumento(' c0 284 1753 ')).toBe('C02841753');
  });
});

// -----------------------------------------------------
describe('Datos de personas', () => {
  test('nombres con tildes, ñ, apóstrofo y guion son válidos', () => {
    expect(validarNombre('María Fernanda')).toBe(true);
    expect(validarNombre('Ñahui Ccori')).toBe(true);
    expect(validarNombre("O'Brien-Huamán")).toBe(true);
  });

  test('nombres con números o de una letra no son válidos', () => {
    expect(validarNombre('Juan2')).toBe(false);
    expect(validarNombre('A')).toBe(false);
  });

  test('teléfono celular peruano: 9 dígitos y empieza en 9', () => {
    expect(validarTelefonoPeru('951238476')).toBe(true);
    expect(validarTelefonoPeru('851238476')).toBe(false);
    expect(validarTelefonoPeru('95123847')).toBe(false);
  });

  test('correo electrónico', () => {
    expect(validarCorreo('cliente@viasac.pe')).toBe(true);
    expect(validarCorreo('cliente@viasac')).toBe(false);
    expect(validarCorreo('cliente viasac.pe')).toBe(false);
  });

  test('limpiarTexto deja un solo espacio entre palabras', () => {
    expect(limpiarTexto('  Terminal   Plaza  Norte ')).toBe('Terminal Plaza Norte');
  });

  test('campoObligatorio rechaza vacío, espacios y nulos', () => {
    expect(campoObligatorio('Lima')).toBe(true);
    expect(campoObligatorio(0)).toBe(true);
    expect(campoObligatorio('   ')).toBe(false);
    expect(campoObligatorio(null)).toBe(false);
    expect(campoObligatorio(undefined)).toBe(false);
  });
});

// -----------------------------------------------------
describe('Buses, montos y fechas', () => {
  test('placa: de 5 a 12 caracteres, letras, números y guion', () => {
    expect(validarPlaca('T5V-701')).toBe(true);
    expect(validarPlaca('t5v-701')).toBe(true);
    expect(validarPlaca('T5V')).toBe(false);
    expect(validarPlaca('T5V 701')).toBe(false);
  });

  test('capacidad entre 1 y 200 asientos', () => {
    expect(validarCapacidad(60)).toBe(true);
    expect(validarCapacidad(0)).toBe(false);
    expect(validarCapacidad(201)).toBe(false);
    expect(validarCapacidad(40.5)).toBe(false);
  });

  test('distribución por pisos: la suma debe igualar la capacidad', () => {
    expect(validarDistribucion(60, 12, 48)).toBe(true);
    expect(validarDistribucion(44, 44, 0)).toBe(true);
    expect(validarDistribucion(60, 12, 40)).toBe(false);
    expect(validarDistribucion(60, 0, 60)).toBe(false);
  });

  test('montos: no negativos y con máximo dos decimales', () => {
    expect(validarMonto(110)).toBe(true);
    expect(validarMonto(59.9)).toBe(true);
    expect(validarMonto(-1)).toBe(false);
    expect(validarMonto(10.555)).toBe(false);
  });

  test('distancia opcional, pero si se indica debe ser mayor que cero', () => {
    expect(validarDistancia(null)).toBe(true);
    expect(validarDistancia(551)).toBe(true);
    expect(validarDistancia(0)).toBe(false);
  });

  test('la llegada debe ser posterior a la salida', () => {
    expect(validarRangoFechas('2026-12-05T21:00', '2026-12-06T05:30')).toBe(true);
    expect(validarRangoFechas('2026-12-05T21:00', '2026-12-05T21:00')).toBe(false);
    expect(validarRangoFechas('', '2026-12-06T05:30')).toBe(false);
  });
});

// -----------------------------------------------------
describe('Rutas y terminales', () => {
  const terminales = [
    { TerminalID: 1, Nombre: 'Terminal Vía – Nicolás Arriola', Ciudad: 'LIMA', Estado: 'ACTIVO' },
    { TerminalID: 2, Nombre: 'Gran Terminal Terrestre Plaza Norte', Ciudad: 'LIMA', Estado: 'INACTIVO' },
    { TerminalID: 3, Nombre: 'Terrapuerto Trujillo', Ciudad: 'TRUJILLO', Estado: 'ACTIVO' }
  ];

  test('las ciudades se guardan en mayúsculas y sin espacios de más', () => {
    expect(normalizarCiudad('  lima  ')).toBe('LIMA');
    expect(normalizarCiudad('cerro   de pasco')).toBe('CERRO DE PASCO');
  });

  test('para comparar rutas se ignoran las tildes', () => {
    expect(compararCiudad('Huánuco')).toBe(compararCiudad('HUANUCO'));
  });

  test('ciudad válida: al menos 2 caracteres y sin símbolos raros', () => {
    expect(ciudadValida('LIMA')).toBe(true);
    expect(ciudadValida('L')).toBe(false);
    expect(ciudadValida('LIMA#')).toBe(false);
  });

  test('solo se ofrecen terminales activos de la ciudad elegida', () => {
    const lista = terminalesDeCiudad(terminales, 'Lima');
    expect(lista.map(t => t.TerminalID)).toEqual([1]);
  });

  test('se conserva el terminal ya asignado aunque esté inactivo', () => {
    const lista = terminalesDeCiudad(terminales, 'LIMA', 2);
    expect(lista.map(t => t.TerminalID)).toEqual([1, 2]);
  });

  test('sin ciudad no se ofrece ningún terminal', () => {
    expect(terminalesDeCiudad(terminales, '')).toEqual([]);
  });

  test('lugar de embarque: terminal y ciudad, o solo la ciudad', () => {
    expect(lugar('TRUJILLO', 'Terrapuerto Trujillo')).toBe('Terrapuerto Trujillo (TRUJILLO)');
    expect(lugar('ICA', null)).toBe('ICA');
  });
});

// -----------------------------------------------------
describe('Conductores y licencias (CU009)', () => {
  const hoy = new Date(2026, 11, 10); // 10/12/2026

  test('licencia que venció ayer: vencida', () => {
    expect(licenciaVencida('2026-12-09', hoy)).toBe(true);
  });

  test('licencia que vence hoy o después: vigente', () => {
    expect(licenciaVencida('2026-12-10', hoy)).toBe(false);
    expect(licenciaVencida('2028-08-15', hoy)).toBe(false);
  });

  test('sin fecha registrada no se bloquea al conductor', () => {
    expect(licenciaVencida(null, hoy)).toBe(false);
  });

  test('número de licencia: letras, números y guion', () => {
    expect(validarLicencia('Q41528736')).toBe(true);
    expect(validarLicencia('Q4')).toBe(false);
  });
});

// -----------------------------------------------------
describe('Pasajeros: fecha de nacimiento y edad', () => {
  beforeEach(() => {
    vi.useFakeTimers();
    vi.setSystemTime(new Date(2026, 10, 30, 12, 0, 0)); // 30/11/2026
  });
  afterEach(() => vi.useRealTimers());

  test('fecha inexistente o futura: no válida', () => {
    expect(fechaValida('2026-02-30')).toBe(false);
    expect(fechaValida('2026-12-01')).toBe(false);
    expect(fechaValida('1995-04-12')).toBe(true);
  });

  test('la edad se calcula según si ya cumplió años este año', () => {
    expect(calcularEdad('1995-04-12')).toBe(31);
    expect(calcularEdad('2004-12-01')).toBe(21);
    expect(calcularEdad('fecha')).toBeNull();
  });
});

// -----------------------------------------------------
describe('Políticas del servicio', () => {
  beforeEach(() => {
    vi.useFakeTimers();
    vi.setSystemTime(new Date(2026, 10, 30, 12, 0, 0));
  });
  afterEach(() => vi.useRealTimers());

  test('activa puede venir como 1 o true desde la base de datos', () => {
    expect(estaActiva({ Activa: 1, VigenteDesde: '2026-01-01', VigenteHasta: null })).toBe(true);
    expect(estaActiva({ Activa: 0, VigenteDesde: '2026-01-01', VigenteHasta: null })).toBe(false);
  });

  test('vigente: activa y con hoy dentro de sus fechas', () => {
    expect(estaVigente({ Activa: true, VigenteDesde: '2026-11-01', VigenteHasta: null })).toBe(true);
    expect(estaVigente({ Activa: true, VigenteDesde: '2026-12-01', VigenteHasta: null })).toBe(false);
    expect(estaVigente({ Activa: true, VigenteDesde: '2026-01-01', VigenteHasta: '2026-11-29' })).toBe(false);
  });
});

// -----------------------------------------------------
describe('Libro de reclamaciones', () => {
  test('las etapas van en orden y tienen nombre legible', () => {
    expect(ETAPAS_RECLAMACION).toEqual(['REGISTRADO', 'EN_ATENCION', 'RESPONDIDO', 'CERRADO']);
    expect(nombreEtapa('EN_ATENCION')).toBe('En atención');
    expect(nombreEtapa('OTRO')).toBe('OTRO');
  });
});

// -----------------------------------------------------
describe('Perfiles y acceso a módulos (RNF5)', () => {
  test('el administrador accede a todos los módulos', () => {
    expect(puedeAcceder('ADMINISTRADOR', '/usuarios')).toBe(true);
    expect(puedeAcceder('ADMINISTRADOR', '/terminales')).toBe(true);
  });

  test('ventas: reservas, ventas y pagos, pero no usuarios ni auditoría', () => {
    expect(puedeAcceder('VENTAS', '/ventas')).toBe(true);
    expect(puedeAcceder('VENTAS', '/reservas')).toBe(true);
    expect(puedeAcceder('VENTAS', '/usuarios')).toBe(false);
    expect(puedeAcceder('VENTAS', '/auditoria')).toBe(false);
  });

  test('operador: solo manifiestos y políticas', () => {
    expect(puedeAcceder('OPERADOR', '/manifiestos')).toBe(true);
    expect(puedeAcceder('OPERADOR', '/ventas')).toBe(false);
  });

  test('el cliente no es personal y no usa el panel', () => {
    expect(esPersonal('CLIENTE')).toBe(false);
    expect(puedeAcceder('CLIENTE', '/panel')).toBe(false);
  });

  test('nombre del perfil para mostrar', () => {
    expect(nombrePerfil('VENTAS')).toBe('Personal de ventas');
    expect(nombrePerfil('OPERADOR')).toBe('Operador de transporte');
  });

  test('después de iniciar sesión: cliente a su portal, personal al panel', () => {
    expect(rutaInicial({ Rol: 'CLIENTE' })).toBe('/cliente');
    expect(rutaInicial({ Rol: 'VENTAS' })).toBe('/panel');
  });

  describe('retorno a la selección de asientos', () => {
    let almacen: Record<string, string>;
    beforeEach(() => {
      almacen = {};
      vi.stubGlobal('sessionStorage', {
        getItem: (k: string) => almacen[k] ?? null,
        setItem: (k: string, v: string) => { almacen[k] = v; },
        removeItem: (k: string) => { delete almacen[k]; }
      });
    });
    afterEach(() => vi.unstubAllGlobals());

    test('el cliente vuelve a los asientos que estaba eligiendo', () => {
      almacen['siget-cliente-retorno-reserva'] = '/viajes/publico/5/asientos';
      expect(rutaDespuesDeIniciarSesion({ Rol: 'CLIENTE' })).toBe('/viajes/publico/5/asientos');
    });

    test('una ruta de retorno extraña se ignora', () => {
      almacen['siget-cliente-retorno-reserva'] = 'https://otro-sitio.com';
      expect(rutaDespuesDeIniciarSesion({ Rol: 'CLIENTE' })).toBe('/cliente');
    });
  });
});
