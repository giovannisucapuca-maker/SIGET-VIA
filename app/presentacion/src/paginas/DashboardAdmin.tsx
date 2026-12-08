
import { useCallback, useEffect, useState } from 'react';
import {
  CalendarClock,
  Ticket,
  Receipt,
  MessageSquareWarning,
  RefreshCw,
  BusFront
} from 'lucide-react';

import {
  resumenReportes,
  indicadoresExtra
} from '../reglas/consultas';
// =====================================================
// SIGET-VÍA — PASO 176.3
// DASHBOARD ADMINISTRATIVO CON INDICADORES REALES
// =====================================================
// RF14 — Reportes
// RF7 — Viajes
// RF8 — Buses
// RF9 — Conductores
// RF4 — Reservas
// RF5 — Ventas
// RF11 — Reclamaciones
// RF15 — Pasajeros
// =====================================================
type Resumen = {
  TotalReservas: number;
  ReservasCanceladas: number;
  TotalVentas: number;
  VentasRegistradas: number;
  VentasAnuladas: number;
  TotalVentasVigentes: number;
  TotalViajes: number;
  ViajesProgramados: number;
  TotalReclamaciones: number;
  ReclamacionesCerradas: number;
  ReclamacionesPendientes: number;
};
type ResumenExtra = {
  TotalPasajeros: number;
  TotalBuses: number;
  BusesActivos: number;
  BusesInactivos: number;
  TotalConductores: number;
  ConductoresActivos: number;
};
type Props = {
  token: string;
};
const numero = (valor: number) =>
  Number(valor || 0).toLocaleString('es-PE');
const dinero = (valor: number) =>
  Number(valor || 0).toLocaleString('es-PE', {
    style: 'currency',
    currency: 'PEN'
  });
// =====================================================
// CONSULTA SEGURA A LA API
// =====================================================
// =====================================================
// COMPONENTE PRINCIPAL
// =====================================================
export default function DashboardAdmin({ token }: Props) {
  const [resumen, setResumen] = useState<Resumen | null>(null);
  const [extra, setExtra] = useState<ResumenExtra | null>(null);
  const [cargando, setCargando] = useState(true);
  const [error, setError] = useState('');
  const [errorExtra, setErrorExtra] = useState('');
  // ===================================================
  // CARGAR INDICADORES DESDE SQL SERVER
  // ===================================================
  const cargar = useCallback(async (signal?: AbortSignal) => {
    setCargando(true);
    setError('');
    setErrorExtra('');
    try {
      const resultados = await Promise.allSettled([
        resumenReportes<Resumen>(token, '', signal),
        indicadoresExtra<ResumenExtra>(token, signal)
      ]);
      if (signal?.aborted) return;
      const principal = resultados[0];
      const adicional = resultados[1];
      if (principal.status === 'fulfilled') {
        if (typeof principal.value.TotalReservas !== 'undefined') {
          setResumen(principal.value);
        } else {
          setResumen(null);
          setError('No se pudieron cargar los indicadores. Intenta actualizar los datos.');
        }
      } else {
        setResumen(null);
        setError(
          principal.reason instanceof Error
            ? principal.reason.message
            : 'No se pudo consultar el resumen general.'
        );
      }
      if (adicional.status === 'fulfilled') {
        if (typeof adicional.value.TotalBuses !== 'undefined') {
          setExtra(adicional.value);
        } else {
          setExtra(null);
          setErrorExtra('No se pudieron cargar algunos indicadores. Intenta actualizar los datos.');
        }
      } else {
        setExtra(null);
        setErrorExtra(
          adicional.reason instanceof Error
            ? adicional.reason.message
            : 'No se pudieron consultar los indicadores complementarios.'
        );
      }
    } finally {
      if (!signal?.aborted) {
        setCargando(false);
      }
    }
  }, [token]);
  useEffect(() => {
    const controller = new AbortController();
    void cargar(controller.signal);
    return () => controller.abort();
  }, [cargar]);
  // ===================================================
  // VISTA
  // ===================================================
  const vigentes = resumen
    ? Math.max(0, resumen.TotalReservas - resumen.ReservasCanceladas)
    : 0;

  return (
    <>
      <div className="heading tablero-cabecera">
        <div>
          <h1>Panel de control</h1>
          <p>Resumen de la operación de Transportes Vía</p>
        </div>

        <button
          type="button"
          className="secondary"
          onClick={() => void cargar()}
          disabled={cargando}
        >
          <RefreshCw size={16} />
          {cargando ? 'Actualizando…' : 'Actualizar datos'}
        </button>
      </div>

      {error && (
        <div role="alert" className="alert">
          <strong>No se pudo cargar el resumen general.</strong> {error}
        </div>
      )}

      {errorExtra && (
        <div role="alert" className="alert">
          <strong>No se pudieron cargar algunos indicadores.</strong> {errorExtra}
        </div>
      )}

      {cargando && !resumen && !extra && (
        <div className="panel" style={{ color: 'var(--asfalto)' }}>
          Cargando indicadores…
        </div>
      )}

      {resumen && (
        <section className="tablero-banda" aria-label="Indicadores principales">
          <div className="tablero-principal">
            <span>Importe de ventas vigentes</span>
            <strong>{dinero(resumen.TotalVentasVigentes)}</strong>
            <small>
              {numero(resumen.VentasRegistradas)} ventas registradas y{' '}
              {numero(resumen.VentasAnuladas)} anuladas
            </small>
          </div>

          <div className="tablero-cifra">
            <CalendarClock size={18} />
            <strong>{numero(resumen.ViajesProgramados)}</strong>
            <span>Viajes programados</span>
          </div>

          <div className="tablero-cifra">
            <Ticket size={18} />
            <strong>{numero(vigentes)}</strong>
            <span>Reservas vigentes</span>
          </div>

          <div className={`tablero-cifra${resumen.ReclamacionesPendientes > 0 ? ' tablero-atencion' : ''}`}>
            <MessageSquareWarning size={18} />
            <strong>{numero(resumen.ReclamacionesPendientes)}</strong>
            <span>
              {resumen.ReclamacionesPendientes === 1
                ? 'Reclamación por atender'
                : 'Reclamaciones por atender'}
            </span>
          </div>
        </section>
      )}

      {(resumen || extra) && (
        <div className="tablero-columnas">
          {extra && (
            <section className="panel">
              <h2 className="tablero-titulo">
                <BusFront size={19} /> Operación
              </h2>

              <dl className="tablero-lista">
                {resumen && (
                  <div>
                    <dt>Viajes registrados</dt>
                    <dd>
                      <strong>{numero(resumen.TotalViajes)}</strong>
                      <span>{numero(resumen.ViajesProgramados)} programados</span>
                    </dd>
                  </div>
                )}
                <div>
                  <dt>Buses</dt>
                  <dd>
                    <strong>{numero(extra.TotalBuses)}</strong>
                    <span>
                      {numero(extra.BusesActivos)} operativos
                      {extra.BusesInactivos > 0 && `, ${numero(extra.BusesInactivos)} fuera de servicio`}
                    </span>
                  </dd>
                </div>
                <div>
                  <dt>Conductores</dt>
                  <dd>
                    <strong>{numero(extra.TotalConductores)}</strong>
                    <span>{numero(extra.ConductoresActivos)} activos</span>
                  </dd>
                </div>
                <div>
                  <dt>Pasajeros registrados</dt>
                  <dd>
                    <strong>{numero(extra.TotalPasajeros)}</strong>
                  </dd>
                </div>
              </dl>
            </section>
          )}

          {resumen && (
            <section className="panel">
              <h2 className="tablero-titulo">
                <Receipt size={19} /> Comercial y atención
              </h2>

              <dl className="tablero-lista">
                <div>
                  <dt>Reservas</dt>
                  <dd>
                    <strong>{numero(resumen.TotalReservas)}</strong>
                    <span>{numero(resumen.ReservasCanceladas)} canceladas</span>
                  </dd>
                </div>
                <div>
                  <dt>Ventas</dt>
                  <dd>
                    <strong>{numero(resumen.TotalVentas)}</strong>
                    <span>{numero(resumen.VentasAnuladas)} anuladas</span>
                  </dd>
                </div>
                <div>
                  <dt>Reclamaciones</dt>
                  <dd>
                    <strong>{numero(resumen.TotalReclamaciones)}</strong>
                    <span>
                      {numero(resumen.ReclamacionesPendientes)} por atender,{' '}
                      {numero(resumen.ReclamacionesCerradas)} cerradas
                    </span>
                  </dd>
                </div>
              </dl>
            </section>
          )}
        </div>
      )}

      <p className="tablero-nota">
        Para ver el detalle por fechas, rutas o estados, usa el módulo Reportes.
      </p>
    </>
  );
}
