/* =====================================================================
   SIGET-VÍA — SCRIPT COMPLETO DE LA BASE DE DATOS (SQL Server)
   Sistema Integrado de Gestión de Transporte Interprovincial
   Transportes Vía S.A.C.
   ---------------------------------------------------------------------
   Crea en un solo paso la base SIGET_VIA_DB con su estructura final:
   21 tablas, claves primarias, 34 claves foráneas, índices únicos,
   restricciones CHECK, códigos automáticos y datos base.
   Es el resultado de 01_esquema_sqlserver.sql + 03_sincronizar_con_el_sistema.sql
   y coincide con el modelo físico (script MySQL equivalente en database/mysql).

   USO (SQL Server Management Studio):
     1. Abrir este archivo y ejecutar todo (F5).
     2. Opcional: 04_datos_de_prueba.sql y 05_reservas_de_prueba.sql.
     3. Crear el administrador:  npm run seed

   IMPORTANTE: es para una base NUEVA. Si SIGET_VIA_DB ya existe, el
   script se detiene sin tocar nada. Para reemplazarla, primero haga un
   respaldo (npm run respaldo) y elimínela; o use 03_sincronizar_con_el_sistema.sql,
   que actualiza una base existente sin borrar datos.
   ===================================================================== */
SET NOCOUNT ON;
GO

IF DB_ID(N'SIGET_VIA_DB') IS NOT NULL
BEGIN
    RAISERROR(N'La base SIGET_VIA_DB ya existe. Este script es para una base nueva: no se hizo ningún cambio. Use 03_sincronizar_con_el_sistema.sql para actualizarla.', 16, 1);
    SET NOEXEC ON;   -- no ejecuta el resto del script
END;
GO

CREATE DATABASE [SIGET_VIA_DB];
GO
USE [SIGET_VIA_DB];
GO
SET XACT_ABORT ON;
GO

/* =====================================================================
   1. SEGURIDAD: ROLES, USUARIOS Y AUDITORÍA
   ===================================================================== */
CREATE TABLE dbo.Rol (
    RolID        INT IDENTITY(1,1) NOT NULL,
    Nombre       NVARCHAR(30)  NOT NULL,
    Descripcion  NVARCHAR(250) NULL,
    CONSTRAINT PK_rol PRIMARY KEY (RolID)
);
CREATE UNIQUE INDEX UQ_rol_Nombre ON dbo.Rol (Nombre);

CREATE TABLE dbo.Usuario (
    UsuarioID       BIGINT IDENTITY(1,1) NOT NULL,
    RolID           INT           NOT NULL,
    Nombres         NVARCHAR(100) NOT NULL,
    Apellidos       NVARCHAR(120) NOT NULL,
    Correo          NVARCHAR(254) NOT NULL,
    ContrasenaHash  NVARCHAR(255) NOT NULL,   -- hash bcrypt (costo 12)
    Telefono        NVARCHAR(20)  NULL,
    Estado          NVARCHAR(12)  NOT NULL,
    FechaRegistro   DATETIME2(0)  NOT NULL,
    CONSTRAINT PK_usuario PRIMARY KEY (UsuarioID),
    CONSTRAINT FK_usuario_RolID FOREIGN KEY (RolID) REFERENCES dbo.Rol (RolID)
);
CREATE UNIQUE INDEX UQ_usuario_Correo ON dbo.Usuario (Correo);

CREATE TABLE dbo.Auditoria (
    AuditoriaID  BIGINT IDENTITY(1,1) NOT NULL,
    UsuarioID    BIGINT         NULL,
    Entidad      NVARCHAR(70)   NOT NULL,
    RegistroID   BIGINT         NULL,
    Accion       NVARCHAR(20)   NOT NULL,
    Detalle      NVARCHAR(1000) NULL,
    Fecha        DATETIME2(0)   NOT NULL,
    CONSTRAINT PK_auditoria PRIMARY KEY (AuditoriaID),
    CONSTRAINT FK_auditoria_UsuarioID FOREIGN KEY (UsuarioID) REFERENCES dbo.Usuario (UsuarioID)
);
GO

/* =====================================================================
   2. OPERACIÓN: TERMINALES, RUTAS, BUSES, ASIENTOS, CONDUCTORES, VIAJES
   ===================================================================== */
CREATE TABLE dbo.Terminal (
    TerminalID     INT IDENTITY(1,1) NOT NULL,
    Nombre         NVARCHAR(120) NOT NULL,
    Ciudad         NVARCHAR(120) NOT NULL,
    Direccion      NVARCHAR(250) NOT NULL,
    Referencia     NVARCHAR(250) NULL,
    Telefono       VARCHAR(20)   NULL,
    Estado         VARCHAR(12)   NOT NULL CONSTRAINT DF_Terminal_Estado DEFAULT ('ACTIVO'),
    FechaRegistro  DATETIME2(0)  NOT NULL CONSTRAINT DF_Terminal_FechaRegistro DEFAULT (SYSDATETIME()),
    CONSTRAINT PK_Terminal PRIMARY KEY (TerminalID),
    CONSTRAINT CK_Terminal_Estado CHECK (Estado IN ('ACTIVO', 'INACTIVO'))
);
CREATE UNIQUE INDEX UX_Terminal_Ciudad_Nombre ON dbo.Terminal (Ciudad, Nombre);

CREATE TABLE dbo.Ruta (
    RutaID             INT IDENTITY(1,1) NOT NULL,
    Origen             NVARCHAR(120) NOT NULL,
    Destino            NVARCHAR(120) NOT NULL,
    DistanciaKm        DECIMAL(12,2) NULL,
    Estado             NVARCHAR(12)  NOT NULL,
    TerminalOrigenID   INT           NULL,
    TerminalDestinoID  INT           NULL,
    CONSTRAINT PK_ruta PRIMARY KEY (RutaID),
    CONSTRAINT FK_Ruta_TerminalOrigen  FOREIGN KEY (TerminalOrigenID)  REFERENCES dbo.Terminal (TerminalID),
    CONSTRAINT FK_Ruta_TerminalDestino FOREIGN KEY (TerminalDestinoID) REFERENCES dbo.Terminal (TerminalID)
);

CREATE TABLE dbo.TipoServicio (
    TipoServicioID  INT IDENTITY(1,1) NOT NULL,
    Nombre          NVARCHAR(60)  NOT NULL,
    Descripcion     NVARCHAR(250) NULL,
    Estado          NVARCHAR(12)  NOT NULL CONSTRAINT DF_TipoServicio_Estado DEFAULT (N'ACTIVO'),
    CONSTRAINT PK_TipoServicio PRIMARY KEY (TipoServicioID),
    CONSTRAINT UQ_TipoServicio_Nombre UNIQUE (Nombre),
    CONSTRAINT CK_TipoServicio_Estado CHECK (Estado IN (N'ACTIVO', N'INACTIVO'))
);

CREATE TABLE dbo.Bus (
    BusID           INT IDENTITY(1,1) NOT NULL,
    Placa           NVARCHAR(12)  NOT NULL,
    Modelo          NVARCHAR(100) NOT NULL,
    Capacidad       SMALLINT      NOT NULL,
    Estado          NVARCHAR(20)  NOT NULL,
    TipoServicioID  INT           NULL,
    CONSTRAINT PK_bus PRIMARY KEY (BusID),
    CONSTRAINT FK_Bus_TipoServicio FOREIGN KEY (TipoServicioID) REFERENCES dbo.TipoServicio (TipoServicioID)
);
CREATE UNIQUE INDEX UQ_bus_Placa ON dbo.Bus (Placa);

CREATE TABLE dbo.Asiento (
    AsientoID  INT IDENTITY(1,1) NOT NULL,
    BusID      INT      NOT NULL,
    Numero     SMALLINT NOT NULL,
    Nivel      TINYINT  NOT NULL,   -- piso del bus: 1 o 2
    CONSTRAINT PK_asiento PRIMARY KEY (AsientoID),
    CONSTRAINT FK_asiento_BusID FOREIGN KEY (BusID) REFERENCES dbo.Bus (BusID)
);

CREATE TABLE dbo.Conductor (
    ConductorID               INT IDENTITY(1,1) NOT NULL,
    TipoDocumento             NVARCHAR(12)  NOT NULL,
    NumeroDocumento           NVARCHAR(20)  NOT NULL,
    Nombres                   NVARCHAR(100) NOT NULL,
    Apellidos                 NVARCHAR(120) NOT NULL,
    NumeroLicencia            NVARCHAR(30)  NOT NULL,
    Estado                    NVARCHAR(12)  NOT NULL,
    FechaVencimientoLicencia  DATE          NULL,
    CONSTRAINT PK_conductor PRIMARY KEY (ConductorID)
);
CREATE UNIQUE INDEX UQ_conductor_Licencia ON dbo.Conductor (NumeroLicencia);

CREATE TABLE dbo.Viaje (
    ViajeID          BIGINT IDENTITY(1,1) NOT NULL,
    RutaID           INT           NOT NULL,
    BusID            INT           NOT NULL,
    ConductorID      INT           NOT NULL,
    Salida           DATETIME2(0)  NOT NULL,
    LlegadaEstimada  DATETIME2(0)  NOT NULL,
    Tarifa           DECIMAL(12,2) NOT NULL,
    Estado           NVARCHAR(15)  NOT NULL,
    CONSTRAINT PK_viaje PRIMARY KEY (ViajeID),
    CONSTRAINT FK_viaje_RutaID      FOREIGN KEY (RutaID)      REFERENCES dbo.Ruta (RutaID),
    CONSTRAINT FK_viaje_BusID       FOREIGN KEY (BusID)       REFERENCES dbo.Bus (BusID),
    CONSTRAINT FK_viaje_ConductorID FOREIGN KEY (ConductorID) REFERENCES dbo.Conductor (ConductorID)
);
GO

/* =====================================================================
   3. COMERCIAL: PASAJEROS, POLÍTICAS, RESERVAS, VENTAS Y PAGOS
   ===================================================================== */
CREATE TABLE dbo.Pasajero (
    PasajeroID       BIGINT IDENTITY(1,1) NOT NULL,
    UsuarioID        BIGINT        NULL,
    TipoDocumento    NVARCHAR(12)  NOT NULL,
    NumeroDocumento  NVARCHAR(20)  NOT NULL,
    Nombres          NVARCHAR(100) NOT NULL,
    Apellidos        NVARCHAR(120) NOT NULL,
    FechaNacimiento  DATE          NULL,
    Telefono         NVARCHAR(20)  NULL,
    Estado           NVARCHAR(12)  NOT NULL,
    CONSTRAINT PK_pasajero PRIMARY KEY (PasajeroID),
    CONSTRAINT FK_pasajero_UsuarioID FOREIGN KEY (UsuarioID) REFERENCES dbo.Usuario (UsuarioID)
);
CREATE INDEX IX_pasajero_Documento ON dbo.Pasajero (NumeroDocumento);

CREATE TABLE dbo.PoliticaServicio (
    PoliticaID    INT IDENTITY(1,1) NOT NULL,
    Tipo          NVARCHAR(25)  NOT NULL,  -- RESERVA, CANCELACION, REPROGRAMACION, CONTRATACION, PRIVACIDAD
    Titulo        NVARCHAR(150) NOT NULL,
    Contenido     NVARCHAR(MAX) NOT NULL,
    Version       NVARCHAR(20)  NOT NULL,
    VigenteDesde  DATE          NOT NULL,
    VigenteHasta  DATE          NULL,
    Activa        TINYINT       NOT NULL,
    CONSTRAINT PK_politicaservicio PRIMARY KEY (PoliticaID)
);

CREATE TABLE dbo.Reserva (
    ReservaID     BIGINT IDENTITY(1,1) NOT NULL,
    -- Código automático: RSV-00000001
    Codigo        AS CAST('RSV-' + RIGHT('00000000' + CAST(ReservaID AS VARCHAR(20)), 8) AS NVARCHAR(20)) PERSISTED,
    UsuarioID     BIGINT        NOT NULL,
    ViajeID       BIGINT        NOT NULL,
    FechaReserva  DATETIME2(0)  NOT NULL,
    Estado        NVARCHAR(15)  NOT NULL,
    Total         DECIMAL(12,2) NOT NULL,
    PoliticaID    INT           NULL,
    CONSTRAINT PK_reserva PRIMARY KEY (ReservaID),
    CONSTRAINT FK_reserva_UsuarioID  FOREIGN KEY (UsuarioID)  REFERENCES dbo.Usuario (UsuarioID),
    CONSTRAINT FK_reserva_ViajeID    FOREIGN KEY (ViajeID)    REFERENCES dbo.Viaje (ViajeID),
    CONSTRAINT FK_reserva_PoliticaID FOREIGN KEY (PoliticaID) REFERENCES dbo.PoliticaServicio (PoliticaID)
);
CREATE UNIQUE INDEX UQ_reserva_Codigo ON dbo.Reserva (Codigo);

CREATE TABLE dbo.ReservaAsiento (
    ReservaAsientoID  BIGINT IDENTITY(1,1) NOT NULL,
    ReservaID         BIGINT        NOT NULL,
    ViajeID           BIGINT        NOT NULL,
    BusID             INT           NOT NULL,
    AsientoID         INT           NOT NULL,
    PasajeroID        BIGINT        NOT NULL,
    Precio            DECIMAL(12,2) NOT NULL,
    Estado            NVARCHAR(10)  NOT NULL,   -- ACTIVA o LIBERADA
    AsientoActivoID   INT           NULL,       -- se conserva del modelo original
    CONSTRAINT PK_reservaasiento PRIMARY KEY (ReservaAsientoID),
    CONSTRAINT FK_reservaasiento_ReservaID  FOREIGN KEY (ReservaID)  REFERENCES dbo.Reserva (ReservaID),
    CONSTRAINT FK_reservaasiento_ViajeID    FOREIGN KEY (ViajeID)    REFERENCES dbo.Viaje (ViajeID),
    CONSTRAINT FK_reservaasiento_BusID      FOREIGN KEY (BusID)      REFERENCES dbo.Bus (BusID),
    CONSTRAINT FK_reservaasiento_AsientoID  FOREIGN KEY (AsientoID)  REFERENCES dbo.Asiento (AsientoID),
    CONSTRAINT FK_reservaasiento_PasajeroID FOREIGN KEY (PasajeroID) REFERENCES dbo.Pasajero (PasajeroID)
);
-- Un asiento solo puede estar ocupado una vez por viaje mientras la asignación esté ACTIVA.
CREATE UNIQUE INDEX UX_reservaasiento_Viaje_Asiento_Activo
    ON dbo.ReservaAsiento (ViajeID, AsientoID)
    WHERE Estado = 'ACTIVA';

CREATE TABLE dbo.ReservaPoliticaAceptacion (
    AceptacionID       BIGINT IDENTITY(1,1) NOT NULL,
    ReservaID          BIGINT        NOT NULL,
    PoliticaID         INT           NOT NULL,
    UsuarioID          BIGINT        NOT NULL,
    Tipo               NVARCHAR(25)  NOT NULL,
    Version            NVARCHAR(20)  NOT NULL,
    Titulo             NVARCHAR(300) NOT NULL,
    ContenidoAceptado  NVARCHAR(MAX) NOT NULL,
    FechaAceptacion    DATETIME2(0)  NOT NULL CONSTRAINT DF_ReservaPoliticaAceptacion_Fecha DEFAULT (SYSDATETIME()),
    CONSTRAINT PK_ReservaPoliticaAceptacion PRIMARY KEY (AceptacionID),
    CONSTRAINT UQ_ReservaPoliticaAceptacion UNIQUE (ReservaID, PoliticaID),
    CONSTRAINT FK_ReservaPoliticaAceptacion_Reserva  FOREIGN KEY (ReservaID)  REFERENCES dbo.Reserva (ReservaID),
    CONSTRAINT FK_ReservaPoliticaAceptacion_Politica FOREIGN KEY (PoliticaID) REFERENCES dbo.PoliticaServicio (PoliticaID),
    CONSTRAINT FK_ReservaPoliticaAceptacion_Usuario  FOREIGN KEY (UsuarioID)  REFERENCES dbo.Usuario (UsuarioID)
);

CREATE TABLE dbo.HistorialReserva (
    HistorialReservaID    BIGINT IDENTITY(1,1) NOT NULL,
    ReservaID             BIGINT        NOT NULL,
    UsuarioResponsableID  BIGINT        NOT NULL,
    Accion                NVARCHAR(15)  NOT NULL,  -- CREACION, CANCELACION, REPROGRAMACION
    ViajeAnteriorID       BIGINT        NULL,
    ViajeNuevoID          BIGINT        NULL,
    Detalle               NVARCHAR(500) NULL,
    FechaCambio           DATETIME2(0)  NOT NULL,
    CONSTRAINT PK_historialreserva PRIMARY KEY (HistorialReservaID),
    CONSTRAINT FK_historialreserva_ReservaID            FOREIGN KEY (ReservaID)            REFERENCES dbo.Reserva (ReservaID),
    CONSTRAINT FK_historialreserva_UsuarioResponsableID FOREIGN KEY (UsuarioResponsableID) REFERENCES dbo.Usuario (UsuarioID),
    CONSTRAINT FK_historialreserva_ViajeAnteriorID      FOREIGN KEY (ViajeAnteriorID)      REFERENCES dbo.Viaje (ViajeID),
    CONSTRAINT FK_historialreserva_ViajeNuevoID         FOREIGN KEY (ViajeNuevoID)         REFERENCES dbo.Viaje (ViajeID)
);

CREATE TABLE dbo.Venta (
    VentaID            BIGINT IDENTITY(1,1) NOT NULL,
    ReservaID          BIGINT        NOT NULL,
    VendedorID         BIGINT        NOT NULL,
    FechaVenta         DATETIME2(0)  NOT NULL,
    Total              DECIMAL(12,2) NOT NULL,
    Estado             NVARCHAR(12)  NOT NULL,
    -- Comprobante automático: B001-00000001
    CodigoComprobante  AS CAST('B001-' + RIGHT('00000000' + CAST(VentaID AS VARCHAR(20)), 8) AS NVARCHAR(20)) PERSISTED,
    CONSTRAINT PK_venta PRIMARY KEY (VentaID),
    CONSTRAINT FK_venta_ReservaID  FOREIGN KEY (ReservaID)  REFERENCES dbo.Reserva (ReservaID),
    CONSTRAINT FK_venta_VendedorID FOREIGN KEY (VendedorID) REFERENCES dbo.Usuario (UsuarioID)
);
CREATE UNIQUE INDEX UQ_venta_CodigoComprobante ON dbo.Venta (CodigoComprobante);

CREATE TABLE dbo.Pago (
    PagoID              BIGINT IDENTITY(1,1) NOT NULL,
    VentaID             BIGINT        NOT NULL,
    Metodo              NVARCHAR(20)  NOT NULL,
    ReferenciaSimulada  NVARCHAR(80)  NULL,
    Monto               DECIMAL(12,2) NOT NULL,
    FechaPago           DATETIME2(0)  NOT NULL,
    Estado              NVARCHAR(12)  NOT NULL,
    EsSimulado          TINYINT       NOT NULL,
    CONSTRAINT PK_pago PRIMARY KEY (PagoID),
    CONSTRAINT FK_pago_VentaID FOREIGN KEY (VentaID) REFERENCES dbo.Venta (VentaID)
);
GO

/* =====================================================================
   4. ATENCIÓN AL CLIENTE: LIBRO DE RECLAMACIONES
   ===================================================================== */
CREATE TABLE dbo.Reclamacion (
    ReclamacionID       BIGINT IDENTITY(1,1) NOT NULL,
    -- Número correlativo automático: REC-0000000001
    NumeroCorrelativo   AS CAST('REC-' + RIGHT('0000000000' + CAST(ReclamacionID AS VARCHAR(20)), 10) AS NVARCHAR(20)) PERSISTED,
    UsuarioID           BIGINT        NULL,
    ReservaID           BIGINT        NULL,
    TipoDocumento       NVARCHAR(12)  NOT NULL,
    NumeroDocumento     NVARCHAR(20)  NOT NULL,
    NombreReclamante    NVARCHAR(220) NOT NULL,
    CorreoReclamante    NVARCHAR(254) NOT NULL,
    TelefonoReclamante  NVARCHAR(20)  NULL,
    TipoSolicitud       NVARCHAR(10)  NOT NULL,  -- RECLAMO o QUEJA
    Descripcion         NVARCHAR(MAX) NOT NULL,
    Pedido              NVARCHAR(MAX) NOT NULL,
    FechaRegistro       DATETIME2(0)  NOT NULL,
    Estado              NVARCHAR(15)  NOT NULL,  -- REGISTRADO, EN_ATENCION, RESPONDIDO, CERRADO
    TokenConsultaHash   VARBINARY(32) NULL,      -- SHA-256 del código de consulta
    FechaTokenConsulta  DATETIME2(0)  NULL,
    CONSTRAINT PK_reclamacion PRIMARY KEY (ReclamacionID),
    CONSTRAINT FK_reclamacion_UsuarioID FOREIGN KEY (UsuarioID) REFERENCES dbo.Usuario (UsuarioID),
    CONSTRAINT FK_reclamacion_ReservaID FOREIGN KEY (ReservaID) REFERENCES dbo.Reserva (ReservaID)
);
CREATE UNIQUE INDEX UQ_reclamacion_Numero ON dbo.Reclamacion (NumeroCorrelativo);

CREATE TABLE dbo.HistorialReclamacion (
    HistorialID     BIGINT IDENTITY(1,1) NOT NULL,
    ReclamacionID   BIGINT        NOT NULL,
    ResponsableID   BIGINT        NULL,
    EstadoAnterior  NVARCHAR(15)  NULL,
    EstadoNuevo     NVARCHAR(15)  NOT NULL,
    Observacion     NVARCHAR(500) NULL,
    FechaCambio     DATETIME2(0)  NOT NULL,
    CONSTRAINT PK_historialreclamacion PRIMARY KEY (HistorialID),
    CONSTRAINT FK_historialreclamacion_ReclamacionID FOREIGN KEY (ReclamacionID) REFERENCES dbo.Reclamacion (ReclamacionID),
    CONSTRAINT FK_historialreclamacion_ResponsableID FOREIGN KEY (ResponsableID) REFERENCES dbo.Usuario (UsuarioID)
);

CREATE TABLE dbo.RespuestaReclamacion (
    RespuestaID     BIGINT IDENTITY(1,1) NOT NULL,
    ReclamacionID   BIGINT        NOT NULL,
    ResponsableID   BIGINT        NOT NULL,
    Contenido       NVARCHAR(MAX) NOT NULL,
    FechaRespuesta  DATETIME2(0)  NOT NULL,
    CONSTRAINT PK_respuestareclamacion PRIMARY KEY (RespuestaID),
    CONSTRAINT FK_respuestareclamacion_ReclamacionID FOREIGN KEY (ReclamacionID) REFERENCES dbo.Reclamacion (ReclamacionID),
    CONSTRAINT FK_respuestareclamacion_ResponsableID FOREIGN KEY (ResponsableID) REFERENCES dbo.Usuario (UsuarioID)
);
GO

/* =====================================================================
   5. DATOS BASE (catálogos que el sistema necesita para funcionar)
   ===================================================================== */
INSERT INTO dbo.Rol (Nombre, Descripcion) VALUES
    (N'ADMINISTRADOR', N'Administración completa'),
    (N'VENTAS',        N'Personal de ventas'),
    (N'OPERADOR',      N'Operador de transporte'),
    (N'CLIENTE',       N'Cliente del sistema');

INSERT INTO dbo.TipoServicio (Nombre, Descripcion, Estado) VALUES
    (N'ECONOMICO', N'Asientos reclinables estándar',               N'ACTIVO'),
    (N'EJECUTIVO', N'Asientos más amplios y mayor reclinación',    N'ACTIVO'),
    (N'CAMA',      N'Asientos tipo cama de 160°',                  N'ACTIVO'),
    (N'SUITE',     N'Asientos tipo cama de 180° con mayor espacio', N'ACTIVO');

INSERT INTO dbo.PoliticaServicio (Tipo, Titulo, Contenido, Version, VigenteDesde, VigenteHasta, Activa) VALUES
    (N'RESERVA', N'Condiciones de reserva',
     N'La reserva separa los asientos elegidos para el viaje indicado. Los datos de cada pasajero deben coincidir con su documento de identidad, que deberá presentar al embarcar.',
     N'1.0', CAST(SYSDATETIME() AS DATE), NULL, 1),
    (N'CANCELACION', N'Política de cancelación',
     N'La reserva puede cancelarse antes de la salida del viaje y mientras no tenga una venta vigente. Al cancelarla, los asientos quedan libres para otros pasajeros.',
     N'1.0', CAST(SYSDATETIME() AS DATE), NULL, 1),
    (N'REPROGRAMACION', N'Política de reprogramación',
     N'La reserva puede cambiarse a otro viaje de la misma ruta antes de la salida, siempre que haya asientos disponibles en el nuevo viaje.',
     N'1.0', CAST(SYSDATETIME() AS DATE), NULL, 1),
    (N'CONTRATACION', N'Condiciones del contrato de transporte',
     N'Transportes Vía S.A.C. se compromete a trasladar al pasajero en la ruta, fecha y servicio contratados. El pasajero debe presentarse con anticipación a la hora de salida en el terminal indicado.',
     N'1.0', CAST(SYSDATETIME() AS DATE), NULL, 1),
    (N'PRIVACIDAD', N'Política de privacidad',
     N'Los datos personales se usan solo para gestionar reservas, ventas, el manifiesto de pasajeros y la atención de reclamaciones, conforme a la Ley N.° 29733 de Protección de Datos Personales.',
     N'1.0', CAST(SYSDATETIME() AS DATE), NULL, 1);
GO

/* =====================================================================
   6. VERIFICACIÓN: 21 tablas, 34 claves foráneas, 3 códigos automáticos
   ===================================================================== */
SELECT
    (SELECT COUNT(*) FROM sys.tables WHERE schema_id = SCHEMA_ID('dbo'))           AS Tablas,           -- 21
    (SELECT COUNT(*) FROM sys.foreign_keys)                                         AS ClavesForaneas,   -- 34
    (SELECT COUNT(*) FROM sys.computed_columns WHERE is_persisted = 1)              AS CodigosAutomaticos, -- 3
    (SELECT COUNT(*) FROM dbo.Rol)                                                  AS Roles,            -- 4
    (SELECT COUNT(*) FROM dbo.TipoServicio)                                         AS TiposServicio,    -- 4
    (SELECT COUNT(*) FROM dbo.PoliticaServicio WHERE Activa = 1)                    AS Politicas;        -- 5
GO

SET NOEXEC OFF;
GO
