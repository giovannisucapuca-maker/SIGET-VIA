-- =====================================================================
--  SIGET-VÍA — MODELO FÍSICO DE LA BASE DE DATOS (versión MySQL 8)
--  Sistema Integrado de Gestión de Transporte Interprovincial
--  Transportes Vía S.A.C.
-- ---------------------------------------------------------------------
--  Equivalente en MySQL de la base real del sistema en SQL Server
--  (database/01_esquema_sqlserver.sql + database/03_sincronizar_con_el_sistema.sql):
--  21 tablas, mismas columnas, claves primarias, claves foráneas,
--  índices únicos y restricciones.
--
--  Uso en MySQL Workbench:
--    1. File > Open SQL Script… y ejecutar todo (rayo).
--    2. Database > Reverse Engineer… > elegir la base siget_via_db
--       para obtener el diagrama del modelo físico (EER Diagram).
--
--  Equivalencia de tipos con SQL Server:
--    NVARCHAR(n) -> VARCHAR(n) utf8mb4      NVARCHAR(MAX) -> LONGTEXT
--    DATETIME2(0) -> DATETIME               BIT / TINYINT -> TINYINT(1)
--    IDENTITY(1,1) -> AUTO_INCREMENT        VARBINARY(32) -> VARBINARY(32)
--
--  Diferencias de motor (mismo comportamiento, otra técnica):
--    · Códigos RSV-, REC- y B001-: en SQL Server son columnas calculadas
--      PERSISTED a partir del ID. MySQL no permite que una columna
--      generada use una columna AUTO_INCREMENT, por eso aquí son columnas
--      VARCHAR(20) UNIQUE (ver comentarios en cada tabla).
--    · Un asiento solo puede estar ocupado una vez por viaje: en SQL Server
--      es un índice único filtrado (WHERE Estado = 'ACTIVA'). En MySQL se
--      usa la columna generada AsientoActivoID (igual a AsientoID solo si
--      la asignación está ACTIVA) con un índice único (ViajeID, AsientoActivoID).
-- =====================================================================

DROP DATABASE IF EXISTS siget_via_db;
CREATE DATABASE siget_via_db
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;
USE siget_via_db;

SET FOREIGN_KEY_CHECKS = 0;

-- =====================================================================
-- 1. SEGURIDAD: ROLES, USUARIOS Y AUDITORÍA
-- =====================================================================

CREATE TABLE rol (
  RolID        INT          NOT NULL AUTO_INCREMENT,
  Nombre       VARCHAR(30)  NOT NULL,
  Descripcion  VARCHAR(250) NULL,
  CONSTRAINT PK_rol PRIMARY KEY (RolID),
  CONSTRAINT UQ_rol_Nombre UNIQUE (Nombre)
) ENGINE = InnoDB COMMENT = 'Perfiles: ADMINISTRADOR, VENTAS, OPERADOR, CLIENTE';

CREATE TABLE usuario (
  UsuarioID       BIGINT       NOT NULL AUTO_INCREMENT,
  RolID           INT          NOT NULL,
  Nombres         VARCHAR(100) NOT NULL,
  Apellidos       VARCHAR(120) NOT NULL,
  Correo          VARCHAR(254) NOT NULL,
  ContrasenaHash  VARCHAR(255) NOT NULL COMMENT 'Hash bcrypt (costo 12)',
  Telefono        VARCHAR(20)  NULL,
  Estado          VARCHAR(12)  NOT NULL,
  FechaRegistro   DATETIME     NOT NULL,
  CONSTRAINT PK_usuario PRIMARY KEY (UsuarioID),
  CONSTRAINT UQ_usuario_Correo UNIQUE (Correo),
  CONSTRAINT FK_usuario_RolID FOREIGN KEY (RolID) REFERENCES rol (RolID)
) ENGINE = InnoDB;

CREATE TABLE auditoria (
  AuditoriaID  BIGINT        NOT NULL AUTO_INCREMENT,
  UsuarioID    BIGINT        NULL,
  Entidad      VARCHAR(70)   NOT NULL,
  RegistroID   BIGINT        NULL,
  Accion       VARCHAR(20)   NOT NULL,
  Detalle      VARCHAR(1000) NULL,
  Fecha        DATETIME      NOT NULL,
  CONSTRAINT PK_auditoria PRIMARY KEY (AuditoriaID),
  CONSTRAINT FK_auditoria_UsuarioID FOREIGN KEY (UsuarioID) REFERENCES usuario (UsuarioID)
) ENGINE = InnoDB;

-- =====================================================================
-- 2. OPERACIÓN: TERMINALES, RUTAS, BUSES, ASIENTOS, CONDUCTORES, VIAJES
-- =====================================================================

CREATE TABLE terminal (
  TerminalID     INT          NOT NULL AUTO_INCREMENT,
  Nombre         VARCHAR(120) NOT NULL,
  Ciudad         VARCHAR(120) NOT NULL,
  Direccion      VARCHAR(250) NOT NULL,
  Referencia     VARCHAR(250) NULL,
  Telefono       VARCHAR(20)  NULL,
  Estado         VARCHAR(12)  NOT NULL DEFAULT 'ACTIVO',
  FechaRegistro  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT PK_terminal PRIMARY KEY (TerminalID),
  CONSTRAINT UX_terminal_Ciudad_Nombre UNIQUE (Ciudad, Nombre),
  CONSTRAINT CK_terminal_Estado CHECK (Estado IN ('ACTIVO', 'INACTIVO'))
) ENGINE = InnoDB;

CREATE TABLE ruta (
  RutaID             INT           NOT NULL AUTO_INCREMENT,
  Origen             VARCHAR(120)  NOT NULL,
  Destino            VARCHAR(120)  NOT NULL,
  DistanciaKm        DECIMAL(12,2) NULL,
  Estado             VARCHAR(12)   NOT NULL,
  TerminalOrigenID   INT           NULL,
  TerminalDestinoID  INT           NULL,
  CONSTRAINT PK_ruta PRIMARY KEY (RutaID),
  CONSTRAINT FK_ruta_TerminalOrigen  FOREIGN KEY (TerminalOrigenID)  REFERENCES terminal (TerminalID),
  CONSTRAINT FK_ruta_TerminalDestino FOREIGN KEY (TerminalDestinoID) REFERENCES terminal (TerminalID)
) ENGINE = InnoDB;

CREATE TABLE tiposervicio (
  TipoServicioID  INT          NOT NULL AUTO_INCREMENT,
  Nombre          VARCHAR(60)  NOT NULL,
  Descripcion     VARCHAR(250) NULL,
  Estado          VARCHAR(12)  NOT NULL DEFAULT 'ACTIVO',
  CONSTRAINT PK_tiposervicio PRIMARY KEY (TipoServicioID),
  CONSTRAINT UQ_tiposervicio_Nombre UNIQUE (Nombre),
  CONSTRAINT CK_tiposervicio_Estado CHECK (Estado IN ('ACTIVO', 'INACTIVO'))
) ENGINE = InnoDB COMMENT = 'ECONOMICO, EJECUTIVO, CAMA, SUITE';

CREATE TABLE bus (
  BusID           INT          NOT NULL AUTO_INCREMENT,
  Placa           VARCHAR(12)  NOT NULL,
  Modelo          VARCHAR(100) NOT NULL,
  Capacidad       SMALLINT     NOT NULL,
  Estado          VARCHAR(20)  NOT NULL,
  TipoServicioID  INT          NULL,
  CONSTRAINT PK_bus PRIMARY KEY (BusID),
  CONSTRAINT UQ_bus_Placa UNIQUE (Placa),
  CONSTRAINT FK_bus_TipoServicio FOREIGN KEY (TipoServicioID) REFERENCES tiposervicio (TipoServicioID)
) ENGINE = InnoDB;

CREATE TABLE asiento (
  AsientoID  INT      NOT NULL AUTO_INCREMENT,
  BusID      INT      NOT NULL,
  Numero     SMALLINT NOT NULL,
  Nivel      TINYINT  NOT NULL COMMENT 'Piso del bus: 1 o 2',
  CONSTRAINT PK_asiento PRIMARY KEY (AsientoID),
  CONSTRAINT FK_asiento_BusID FOREIGN KEY (BusID) REFERENCES bus (BusID)
) ENGINE = InnoDB;

CREATE TABLE conductor (
  ConductorID               INT          NOT NULL AUTO_INCREMENT,
  TipoDocumento             VARCHAR(12)  NOT NULL,
  NumeroDocumento           VARCHAR(20)  NOT NULL,
  Nombres                   VARCHAR(100) NOT NULL,
  Apellidos                 VARCHAR(120) NOT NULL,
  NumeroLicencia            VARCHAR(30)  NOT NULL,
  Estado                    VARCHAR(12)  NOT NULL,
  FechaVencimientoLicencia  DATE         NULL,
  CONSTRAINT PK_conductor PRIMARY KEY (ConductorID),
  CONSTRAINT UQ_conductor_Licencia UNIQUE (NumeroLicencia)
) ENGINE = InnoDB;

CREATE TABLE viaje (
  ViajeID          BIGINT        NOT NULL AUTO_INCREMENT,
  RutaID           INT           NOT NULL,
  BusID            INT           NOT NULL,
  ConductorID      INT           NOT NULL,
  Salida           DATETIME      NOT NULL,
  LlegadaEstimada  DATETIME      NOT NULL,
  Tarifa           DECIMAL(12,2) NOT NULL,
  Estado           VARCHAR(15)   NOT NULL,
  CONSTRAINT PK_viaje PRIMARY KEY (ViajeID),
  CONSTRAINT FK_viaje_RutaID      FOREIGN KEY (RutaID)      REFERENCES ruta (RutaID),
  CONSTRAINT FK_viaje_BusID       FOREIGN KEY (BusID)       REFERENCES bus (BusID),
  CONSTRAINT FK_viaje_ConductorID FOREIGN KEY (ConductorID) REFERENCES conductor (ConductorID)
) ENGINE = InnoDB;

-- =====================================================================
-- 3. COMERCIAL: PASAJEROS, POLÍTICAS, RESERVAS, VENTAS Y PAGOS
-- =====================================================================

CREATE TABLE pasajero (
  PasajeroID       BIGINT       NOT NULL AUTO_INCREMENT,
  UsuarioID        BIGINT       NULL,
  TipoDocumento    VARCHAR(12)  NOT NULL,
  NumeroDocumento  VARCHAR(20)  NOT NULL,
  Nombres          VARCHAR(100) NOT NULL,
  Apellidos        VARCHAR(120) NOT NULL,
  FechaNacimiento  DATE         NULL,
  Telefono         VARCHAR(20)  NULL,
  Estado           VARCHAR(12)  NOT NULL,
  CONSTRAINT PK_pasajero PRIMARY KEY (PasajeroID),
  CONSTRAINT FK_pasajero_UsuarioID FOREIGN KEY (UsuarioID) REFERENCES usuario (UsuarioID),
  INDEX IX_pasajero_Documento (NumeroDocumento)
) ENGINE = InnoDB;

CREATE TABLE politicaservicio (
  PoliticaID    INT          NOT NULL AUTO_INCREMENT,
  Tipo          VARCHAR(25)  NOT NULL COMMENT 'RESERVA, CANCELACION, REPROGRAMACION, CONTRATACION, PRIVACIDAD',
  Titulo        VARCHAR(150) NOT NULL,
  Contenido     LONGTEXT     NOT NULL,
  Version       VARCHAR(20)  NOT NULL,
  VigenteDesde  DATE         NOT NULL,
  VigenteHasta  DATE         NULL,
  Activa        TINYINT(1)   NOT NULL,
  CONSTRAINT PK_politicaservicio PRIMARY KEY (PoliticaID)
) ENGINE = InnoDB;

CREATE TABLE reserva (
  ReservaID     BIGINT        NOT NULL AUTO_INCREMENT,
  Codigo        VARCHAR(20)   NULL COMMENT 'RSV-00000001 (en SQL Server: columna calculada PERSISTED a partir de ReservaID)',
  UsuarioID     BIGINT        NOT NULL,
  ViajeID       BIGINT        NOT NULL,
  FechaReserva  DATETIME      NOT NULL,
  Estado        VARCHAR(15)   NOT NULL,
  Total         DECIMAL(12,2) NOT NULL,
  PoliticaID    INT           NULL,
  CONSTRAINT PK_reserva PRIMARY KEY (ReservaID),
  CONSTRAINT UQ_reserva_Codigo UNIQUE (Codigo),
  CONSTRAINT FK_reserva_UsuarioID  FOREIGN KEY (UsuarioID)  REFERENCES usuario (UsuarioID),
  CONSTRAINT FK_reserva_ViajeID    FOREIGN KEY (ViajeID)    REFERENCES viaje (ViajeID),
  CONSTRAINT FK_reserva_PoliticaID FOREIGN KEY (PoliticaID) REFERENCES politicaservicio (PoliticaID)
) ENGINE = InnoDB;

CREATE TABLE reservaasiento (
  ReservaAsientoID  BIGINT        NOT NULL AUTO_INCREMENT,
  ReservaID         BIGINT        NOT NULL,
  ViajeID           BIGINT        NOT NULL,
  BusID             INT           NOT NULL,
  AsientoID         INT           NOT NULL,
  PasajeroID        BIGINT        NOT NULL,
  Precio            DECIMAL(12,2) NOT NULL,
  Estado            VARCHAR(10)   NOT NULL COMMENT 'ACTIVA o LIBERADA',
  AsientoActivoID   INT GENERATED ALWAYS AS (CASE WHEN Estado = 'ACTIVA' THEN AsientoID ELSE NULL END) STORED
                    COMMENT 'Igual a AsientoID solo mientras la asignación está ACTIVA',
  CONSTRAINT PK_reservaasiento PRIMARY KEY (ReservaAsientoID),
  CONSTRAINT UX_reservaasiento_Viaje_Asiento_Activo UNIQUE (ViajeID, AsientoActivoID),
  CONSTRAINT FK_reservaasiento_ReservaID  FOREIGN KEY (ReservaID)  REFERENCES reserva (ReservaID),
  CONSTRAINT FK_reservaasiento_ViajeID    FOREIGN KEY (ViajeID)    REFERENCES viaje (ViajeID),
  CONSTRAINT FK_reservaasiento_BusID      FOREIGN KEY (BusID)      REFERENCES bus (BusID),
  CONSTRAINT FK_reservaasiento_AsientoID  FOREIGN KEY (AsientoID)  REFERENCES asiento (AsientoID),
  CONSTRAINT FK_reservaasiento_PasajeroID FOREIGN KEY (PasajeroID) REFERENCES pasajero (PasajeroID)
) ENGINE = InnoDB;

CREATE TABLE reservapoliticaaceptacion (
  AceptacionID       BIGINT       NOT NULL AUTO_INCREMENT,
  ReservaID          BIGINT       NOT NULL,
  PoliticaID         INT          NOT NULL,
  UsuarioID          BIGINT       NOT NULL,
  Tipo               VARCHAR(25)  NOT NULL,
  Version            VARCHAR(20)  NOT NULL,
  Titulo             VARCHAR(300) NOT NULL,
  ContenidoAceptado  LONGTEXT     NOT NULL,
  FechaAceptacion    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT PK_reservapoliticaaceptacion PRIMARY KEY (AceptacionID),
  CONSTRAINT UQ_reservapoliticaaceptacion UNIQUE (ReservaID, PoliticaID),
  CONSTRAINT FK_reservapoliticaaceptacion_Reserva  FOREIGN KEY (ReservaID)  REFERENCES reserva (ReservaID),
  CONSTRAINT FK_reservapoliticaaceptacion_Politica FOREIGN KEY (PoliticaID) REFERENCES politicaservicio (PoliticaID),
  CONSTRAINT FK_reservapoliticaaceptacion_Usuario  FOREIGN KEY (UsuarioID)  REFERENCES usuario (UsuarioID)
) ENGINE = InnoDB COMMENT = 'Constancia de las políticas aceptadas en cada reserva';

CREATE TABLE historialreserva (
  HistorialReservaID    BIGINT       NOT NULL AUTO_INCREMENT,
  ReservaID             BIGINT       NOT NULL,
  UsuarioResponsableID  BIGINT       NOT NULL,
  Accion                VARCHAR(15)  NOT NULL COMMENT 'CREACION, CANCELACION, REPROGRAMACION',
  ViajeAnteriorID       BIGINT       NULL,
  ViajeNuevoID          BIGINT       NULL,
  Detalle               VARCHAR(500) NULL,
  FechaCambio           DATETIME     NOT NULL,
  CONSTRAINT PK_historialreserva PRIMARY KEY (HistorialReservaID),
  CONSTRAINT FK_historialreserva_ReservaID            FOREIGN KEY (ReservaID)            REFERENCES reserva (ReservaID),
  CONSTRAINT FK_historialreserva_UsuarioResponsableID FOREIGN KEY (UsuarioResponsableID) REFERENCES usuario (UsuarioID),
  CONSTRAINT FK_historialreserva_ViajeAnteriorID      FOREIGN KEY (ViajeAnteriorID)      REFERENCES viaje (ViajeID),
  CONSTRAINT FK_historialreserva_ViajeNuevoID         FOREIGN KEY (ViajeNuevoID)         REFERENCES viaje (ViajeID)
) ENGINE = InnoDB;

CREATE TABLE venta (
  VentaID            BIGINT        NOT NULL AUTO_INCREMENT,
  ReservaID          BIGINT        NOT NULL,
  VendedorID         BIGINT        NOT NULL,
  FechaVenta         DATETIME      NOT NULL,
  Total              DECIMAL(12,2) NOT NULL,
  Estado             VARCHAR(12)   NOT NULL,
  CodigoComprobante  VARCHAR(20)   NULL COMMENT 'B001-00000001 (en SQL Server: columna calculada PERSISTED a partir de VentaID)',
  CONSTRAINT PK_venta PRIMARY KEY (VentaID),
  CONSTRAINT UQ_venta_CodigoComprobante UNIQUE (CodigoComprobante),
  CONSTRAINT FK_venta_ReservaID  FOREIGN KEY (ReservaID)  REFERENCES reserva (ReservaID),
  CONSTRAINT FK_venta_VendedorID FOREIGN KEY (VendedorID) REFERENCES usuario (UsuarioID)
) ENGINE = InnoDB;

CREATE TABLE pago (
  PagoID              BIGINT        NOT NULL AUTO_INCREMENT,
  VentaID             BIGINT        NOT NULL,
  Metodo              VARCHAR(20)   NOT NULL,
  ReferenciaSimulada  VARCHAR(80)   NULL,
  Monto               DECIMAL(12,2) NOT NULL,
  FechaPago           DATETIME      NOT NULL,
  Estado              VARCHAR(12)   NOT NULL,
  EsSimulado          TINYINT(1)    NOT NULL,
  CONSTRAINT PK_pago PRIMARY KEY (PagoID),
  CONSTRAINT FK_pago_VentaID FOREIGN KEY (VentaID) REFERENCES venta (VentaID)
) ENGINE = InnoDB;

-- =====================================================================
-- 4. ATENCIÓN AL CLIENTE: LIBRO DE RECLAMACIONES
-- =====================================================================

CREATE TABLE reclamacion (
  ReclamacionID       BIGINT        NOT NULL AUTO_INCREMENT,
  NumeroCorrelativo   VARCHAR(20)   NULL COMMENT 'REC-0000000001 (en SQL Server: columna calculada PERSISTED a partir de ReclamacionID)',
  UsuarioID           BIGINT        NULL,
  ReservaID           BIGINT        NULL,
  TipoDocumento       VARCHAR(12)   NOT NULL,
  NumeroDocumento     VARCHAR(20)   NOT NULL,
  NombreReclamante    VARCHAR(220)  NOT NULL,
  CorreoReclamante    VARCHAR(254)  NOT NULL,
  TelefonoReclamante  VARCHAR(20)   NULL,
  TipoSolicitud       VARCHAR(10)   NOT NULL COMMENT 'RECLAMO o QUEJA',
  Descripcion         LONGTEXT      NOT NULL,
  Pedido              LONGTEXT      NOT NULL,
  FechaRegistro       DATETIME      NOT NULL,
  Estado              VARCHAR(15)   NOT NULL COMMENT 'REGISTRADO, EN_ATENCION, RESPONDIDO, CERRADO',
  TokenConsultaHash   VARBINARY(32) NULL COMMENT 'Hash SHA-256 del código de consulta del cliente',
  FechaTokenConsulta  DATETIME      NULL,
  CONSTRAINT PK_reclamacion PRIMARY KEY (ReclamacionID),
  CONSTRAINT UQ_reclamacion_Numero UNIQUE (NumeroCorrelativo),
  CONSTRAINT FK_reclamacion_UsuarioID FOREIGN KEY (UsuarioID) REFERENCES usuario (UsuarioID),
  CONSTRAINT FK_reclamacion_ReservaID FOREIGN KEY (ReservaID) REFERENCES reserva (ReservaID)
) ENGINE = InnoDB;

CREATE TABLE historialreclamacion (
  HistorialID     BIGINT       NOT NULL AUTO_INCREMENT,
  ReclamacionID   BIGINT       NOT NULL,
  ResponsableID   BIGINT       NULL,
  EstadoAnterior  VARCHAR(15)  NULL,
  EstadoNuevo     VARCHAR(15)  NOT NULL,
  Observacion     VARCHAR(500) NULL,
  FechaCambio     DATETIME     NOT NULL,
  CONSTRAINT PK_historialreclamacion PRIMARY KEY (HistorialID),
  CONSTRAINT FK_historialreclamacion_ReclamacionID FOREIGN KEY (ReclamacionID) REFERENCES reclamacion (ReclamacionID),
  CONSTRAINT FK_historialreclamacion_ResponsableID FOREIGN KEY (ResponsableID) REFERENCES usuario (UsuarioID)
) ENGINE = InnoDB;

CREATE TABLE respuestareclamacion (
  RespuestaID     BIGINT   NOT NULL AUTO_INCREMENT,
  ReclamacionID   BIGINT   NOT NULL,
  ResponsableID   BIGINT   NOT NULL,
  Contenido       LONGTEXT NOT NULL,
  FechaRespuesta  DATETIME NOT NULL,
  CONSTRAINT PK_respuestareclamacion PRIMARY KEY (RespuestaID),
  CONSTRAINT FK_respuestareclamacion_ReclamacionID FOREIGN KEY (ReclamacionID) REFERENCES reclamacion (ReclamacionID),
  CONSTRAINT FK_respuestareclamacion_ResponsableID FOREIGN KEY (ResponsableID) REFERENCES usuario (UsuarioID)
) ENGINE = InnoDB;

SET FOREIGN_KEY_CHECKS = 1;

-- =====================================================================
-- 5. DATOS BASE (catálogos que el sistema necesita para funcionar)
-- =====================================================================

INSERT INTO rol (Nombre, Descripcion) VALUES
  ('ADMINISTRADOR', 'Administración completa'),
  ('VENTAS',        'Personal de ventas'),
  ('OPERADOR',      'Operador de transporte'),
  ('CLIENTE',       'Cliente del sistema');

INSERT INTO tiposervicio (Nombre, Descripcion, Estado) VALUES
  ('ECONOMICO', 'Asientos reclinables estándar',               'ACTIVO'),
  ('EJECUTIVO', 'Asientos más amplios y mayor reclinación',    'ACTIVO'),
  ('CAMA',      'Asientos tipo cama de 160°',                  'ACTIVO'),
  ('SUITE',     'Asientos tipo cama de 180° con mayor espacio', 'ACTIVO');

INSERT INTO politicaservicio (Tipo, Titulo, Contenido, Version, VigenteDesde, VigenteHasta, Activa) VALUES
  ('RESERVA', 'Condiciones de reserva',
   'La reserva separa los asientos elegidos para el viaje indicado. Los datos de cada pasajero deben coincidir con su documento de identidad, que deberá presentar al embarcar.',
   '1.0', CURRENT_DATE, NULL, 1),
  ('CANCELACION', 'Política de cancelación',
   'La reserva puede cancelarse antes de la salida del viaje y mientras no tenga una venta vigente. Al cancelarla, los asientos quedan libres para otros pasajeros.',
   '1.0', CURRENT_DATE, NULL, 1),
  ('REPROGRAMACION', 'Política de reprogramación',
   'La reserva puede cambiarse a otro viaje de la misma ruta antes de la salida, siempre que haya asientos disponibles en el nuevo viaje.',
   '1.0', CURRENT_DATE, NULL, 1),
  ('CONTRATACION', 'Condiciones del contrato de transporte',
   'Transportes Vía S.A.C. se compromete a trasladar al pasajero en la ruta, fecha y servicio contratados. El pasajero debe presentarse con anticipación a la hora de salida en el terminal indicado.',
   '1.0', CURRENT_DATE, NULL, 1),
  ('PRIVACIDAD', 'Política de privacidad',
   'Los datos personales se usan solo para gestionar reservas, ventas, el manifiesto de pasajeros y la atención de reclamaciones, conforme a la Ley N.° 29733 de Protección de Datos Personales.',
   '1.0', CURRENT_DATE, NULL, 1);

-- =====================================================================
-- 6. VERIFICACIÓN: debe mostrar 21 tablas
-- =====================================================================
SELECT COUNT(*) AS TablasCreadas
FROM information_schema.tables
WHERE table_schema = 'siget_via_db' AND table_type = 'BASE TABLE';
