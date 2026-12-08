/* =====================================================================
   SIGET-VÍA — 03 · Sincronizar la base de datos con el sistema
   ---------------------------------------------------------------------
   Deja la base SIGET_VIA_DB con todo lo que el código necesita.
   Sirve para:
     · una base creada con 01_esquema_sqlserver.sql (modelo del informe), o
     · una base que ya tenga parte de estos cambios.
   Se puede ejecutar varias veces: solo agrega lo que falta.
   Incluye lo del script 02 (terminales y licencia), así que basta con este.

   ANTES: haz un respaldo (npm run respaldo) y detén la API.
   AL FINAL: revisa la tabla "Verificación" que muestra el script.
   ===================================================================== */
USE [SIGET_VIA_DB];
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

/* ---------------------------------------------------------------------
   1. Tipos de servicio de los buses
   --------------------------------------------------------------------- */
IF OBJECT_ID(N'dbo.TipoServicio', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.TipoServicio (
        TipoServicioID INT IDENTITY(1,1) NOT NULL,
        Nombre         NVARCHAR(60)  NOT NULL,
        Descripcion    NVARCHAR(250) NULL,
        Estado         NVARCHAR(12)  NOT NULL
                       CONSTRAINT DF_TipoServicio_Estado DEFAULT (N'ACTIVO'),
        CONSTRAINT PK_TipoServicio PRIMARY KEY (TipoServicioID),
        CONSTRAINT UQ_TipoServicio_Nombre UNIQUE (Nombre),
        CONSTRAINT CK_TipoServicio_Estado CHECK (Estado IN (N'ACTIVO', N'INACTIVO'))
    );
    PRINT 'Creada la tabla TipoServicio.';
END;
GO

INSERT INTO dbo.TipoServicio (Nombre, Descripcion, Estado)
SELECT v.Nombre, v.Descripcion, N'ACTIVO'
FROM (VALUES
    (N'ECONOMICO', N'Asientos reclinables estándar'),
    (N'EJECUTIVO', N'Asientos más amplios y mayor reclinación'),
    (N'CAMA',      N'Asientos tipo cama de 160°'),
    (N'SUITE',     N'Asientos tipo cama de 180° con mayor espacio')
) v(Nombre, Descripcion)
WHERE NOT EXISTS (SELECT 1 FROM dbo.TipoServicio t WHERE t.Nombre = v.Nombre);
GO

IF COL_LENGTH(N'dbo.Bus', N'TipoServicioID') IS NULL
BEGIN
    ALTER TABLE dbo.Bus ADD TipoServicioID INT NULL;
    PRINT 'Agregada la columna Bus.TipoServicioID.';
END;
GO
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_Bus_TipoServicio')
   AND NOT EXISTS (
       SELECT 1 FROM sys.foreign_key_columns fkc
       WHERE fkc.parent_object_id = OBJECT_ID(N'dbo.Bus')
         AND COL_NAME(fkc.parent_object_id, fkc.parent_column_id) = N'TipoServicioID')
    ALTER TABLE dbo.Bus ADD CONSTRAINT FK_Bus_TipoServicio
        FOREIGN KEY (TipoServicioID) REFERENCES dbo.TipoServicio (TipoServicioID);
GO

/* ---------------------------------------------------------------------
   2. Terminales terrestres y licencia del conductor (antes script 02)
   --------------------------------------------------------------------- */
IF OBJECT_ID(N'dbo.Terminal', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.Terminal (
        TerminalID    INT IDENTITY(1,1) NOT NULL,
        Nombre        NVARCHAR(120) NOT NULL,
        Ciudad        NVARCHAR(120) NOT NULL,
        Direccion     NVARCHAR(250) NOT NULL,
        Referencia    NVARCHAR(250) NULL,
        Telefono      VARCHAR(20)   NULL,
        Estado        VARCHAR(12)   NOT NULL
                      CONSTRAINT DF_Terminal_Estado DEFAULT ('ACTIVO'),
        FechaRegistro DATETIME2(0)  NOT NULL
                      CONSTRAINT DF_Terminal_FechaRegistro DEFAULT (SYSDATETIME()),
        CONSTRAINT PK_Terminal PRIMARY KEY (TerminalID),
        CONSTRAINT CK_Terminal_Estado CHECK (Estado IN ('ACTIVO', 'INACTIVO'))
    );
    PRINT 'Creada la tabla Terminal.';
END;
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE name = N'UX_Terminal_Ciudad_Nombre' AND object_id = OBJECT_ID(N'dbo.Terminal'))
    CREATE UNIQUE INDEX UX_Terminal_Ciudad_Nombre ON dbo.Terminal (Ciudad, Nombre);
GO

IF COL_LENGTH(N'dbo.Ruta', N'TerminalOrigenID') IS NULL
    ALTER TABLE dbo.Ruta ADD TerminalOrigenID INT NULL;
GO
IF COL_LENGTH(N'dbo.Ruta', N'TerminalDestinoID') IS NULL
    ALTER TABLE dbo.Ruta ADD TerminalDestinoID INT NULL;
GO
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_Ruta_TerminalOrigen')
    ALTER TABLE dbo.Ruta ADD CONSTRAINT FK_Ruta_TerminalOrigen
        FOREIGN KEY (TerminalOrigenID) REFERENCES dbo.Terminal (TerminalID);
GO
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_Ruta_TerminalDestino')
    ALTER TABLE dbo.Ruta ADD CONSTRAINT FK_Ruta_TerminalDestino
        FOREIGN KEY (TerminalDestinoID) REFERENCES dbo.Terminal (TerminalID);
GO

IF COL_LENGTH(N'dbo.Conductor', N'FechaVencimientoLicencia') IS NULL
BEGIN
    ALTER TABLE dbo.Conductor ADD FechaVencimientoLicencia DATE NULL;
    PRINT 'Agregada la columna Conductor.FechaVencimientoLicencia.';
END;
GO

/* ---------------------------------------------------------------------
   3. Consulta privada del Libro de Reclamaciones
   --------------------------------------------------------------------- */
IF COL_LENGTH(N'dbo.Reclamacion', N'TokenConsultaHash') IS NULL
BEGIN
    ALTER TABLE dbo.Reclamacion ADD TokenConsultaHash VARBINARY(32) NULL;
    PRINT 'Agregada la columna Reclamacion.TokenConsultaHash.';
END;
GO
IF COL_LENGTH(N'dbo.Reclamacion', N'FechaTokenConsulta') IS NULL
    ALTER TABLE dbo.Reclamacion ADD FechaTokenConsulta DATETIME2(0) NULL;
GO

/* ---------------------------------------------------------------------
   4. Constancia de políticas aceptadas en cada reserva
   --------------------------------------------------------------------- */
IF OBJECT_ID(N'dbo.ReservaPoliticaAceptacion', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.ReservaPoliticaAceptacion (
        AceptacionID      BIGINT IDENTITY(1,1) NOT NULL,
        ReservaID         BIGINT        NOT NULL,
        PoliticaID        INT           NOT NULL,
        UsuarioID         BIGINT        NOT NULL,
        Tipo              NVARCHAR(25)  NOT NULL,
        Version           NVARCHAR(20)  NOT NULL,
        Titulo            NVARCHAR(300) NOT NULL,
        ContenidoAceptado NVARCHAR(MAX) NOT NULL,
        FechaAceptacion   DATETIME2(0)  NOT NULL
                          CONSTRAINT DF_ReservaPoliticaAceptacion_Fecha DEFAULT (SYSDATETIME()),
        CONSTRAINT PK_ReservaPoliticaAceptacion PRIMARY KEY (AceptacionID),
        CONSTRAINT UQ_ReservaPoliticaAceptacion UNIQUE (ReservaID, PoliticaID),
        CONSTRAINT FK_ReservaPoliticaAceptacion_Reserva
            FOREIGN KEY (ReservaID)  REFERENCES dbo.Reserva (ReservaID),
        CONSTRAINT FK_ReservaPoliticaAceptacion_Politica
            FOREIGN KEY (PoliticaID) REFERENCES dbo.PoliticaServicio (PoliticaID),
        CONSTRAINT FK_ReservaPoliticaAceptacion_Usuario
            FOREIGN KEY (UsuarioID)  REFERENCES dbo.Usuario (UsuarioID)
    );
    PRINT 'Creada la tabla ReservaPoliticaAceptacion.';
END;
GO

/* ---------------------------------------------------------------------
   5. Códigos generados por SQL Server
      El sistema registra con OUTPUT INSERTED, por eso estas tablas no
      pueden tener triggers: los códigos se calculan como columnas
      calculadas PERSISTED a partir del ID.
        Reserva.Codigo                RSV-00000001
        Reclamacion.NumeroCorrelativo REC-0000000001
        Venta.CodigoComprobante       B001-00000001
      Si la columna ya es calculada, no se toca. Si es una columna normal
      con datos, esos datos se conservan en <Columna>Anterior.
   --------------------------------------------------------------------- */
IF OBJECT_ID(N'tempdb..#ConvertirCodigo') IS NOT NULL DROP PROCEDURE #ConvertirCodigo;
GO
CREATE PROCEDURE #ConvertirCodigo
    @Tabla     SYSNAME,
    @Columna   SYSNAME,
    @Formula   NVARCHAR(400),   -- expresión con el ID
    @Indice    SYSNAME
AS
BEGIN
    DECLARE @obj INT = OBJECT_ID(N'dbo.' + @Tabla);
    DECLARE @sql NVARCHAR(MAX);
    DECLARE @anterior SYSNAME = @Columna + N'Anterior';
    DECLARE @expresion NVARCHAR(600) = @Formula;

    IF EXISTS (SELECT 1 FROM sys.columns
               WHERE object_id = @obj AND name = @Columna AND is_computed = 1)
    BEGIN
        PRINT @Tabla + N'.' + @Columna + N' ya es calculada: sin cambios.';
    END
    ELSE
    BEGIN
        -- Quitar índices y restricciones que usan la columna
        SET @sql = N'';
        SELECT @sql += N'DROP INDEX ' + QUOTENAME(i.name) + N' ON dbo.' + QUOTENAME(@Tabla) + N';'
        FROM sys.indexes i
        JOIN sys.index_columns ic ON ic.object_id = i.object_id AND ic.index_id = i.index_id
        WHERE i.object_id = @obj AND i.is_primary_key = 0 AND i.is_unique_constraint = 0
          AND COL_NAME(ic.object_id, ic.column_id) = @Columna;
        SELECT @sql += N'ALTER TABLE dbo.' + QUOTENAME(@Tabla) + N' DROP CONSTRAINT ' + QUOTENAME(kc.name) + N';'
        FROM sys.key_constraints kc
        JOIN sys.index_columns ic ON ic.object_id = kc.parent_object_id AND ic.index_id = kc.unique_index_id
        WHERE kc.parent_object_id = @obj AND kc.type = 'UQ'
          AND COL_NAME(ic.object_id, ic.column_id) = @Columna;
        SELECT @sql += N'ALTER TABLE dbo.' + QUOTENAME(@Tabla) + N' DROP CONSTRAINT ' + QUOTENAME(dc.name) + N';'
        FROM sys.default_constraints dc
        WHERE dc.parent_object_id = @obj AND COL_NAME(dc.parent_object_id, dc.parent_column_id) = @Columna;
        SELECT @sql += N'ALTER TABLE dbo.' + QUOTENAME(@Tabla) + N' DROP CONSTRAINT ' + QUOTENAME(cc.name) + N';'
        FROM sys.check_constraints cc
        WHERE cc.parent_object_id = @obj AND COL_NAME(cc.parent_object_id, cc.parent_column_id) = @Columna;
        IF LEN(@sql) > 0 EXEC sys.sp_executesql @sql;

        IF COL_LENGTH(N'dbo.' + @Tabla, @Columna) IS NOT NULL
        BEGIN
            -- ¿Tiene datos? Se conservan en <Columna>Anterior.
            SET @sql = N'SELECT @n = COUNT(*) FROM dbo.' + QUOTENAME(@Tabla)
                     + N' WHERE ' + QUOTENAME(@Columna) + N' IS NOT NULL';
            DECLARE @n INT;
            EXEC sys.sp_executesql @sql, N'@n INT OUTPUT', @n = @n OUTPUT;

            IF @n > 0 AND COL_LENGTH(N'dbo.' + @Tabla, @anterior) IS NULL
            BEGIN
                DECLARE @ruta NVARCHAR(300) = N'dbo.' + @Tabla + N'.' + @Columna;
                EXEC sys.sp_rename @ruta, @anterior, N'COLUMN';
                PRINT @Tabla + N'.' + @Columna + N': ' + CAST(@n AS NVARCHAR(10))
                    + N' valores conservados en ' + @anterior + N'.';
            END
            ELSE
            BEGIN
                SET @sql = N'ALTER TABLE dbo.' + QUOTENAME(@Tabla) + N' DROP COLUMN ' + QUOTENAME(@Columna) + N';';
                EXEC sys.sp_executesql @sql;
            END
        END

        IF COL_LENGTH(N'dbo.' + @Tabla, @anterior) IS NOT NULL
            SET @expresion = N'COALESCE(' + QUOTENAME(@anterior) + N', ' + @Formula + N')';

        SET @sql = N'ALTER TABLE dbo.' + QUOTENAME(@Tabla) + N' ADD ' + QUOTENAME(@Columna)
                 + N' AS CAST(' + @expresion + N' AS NVARCHAR(20)) PERSISTED;';
        EXEC sys.sp_executesql @sql;
        PRINT @Tabla + N'.' + @Columna + N' ahora se genera automáticamente.';
    END

    IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = @obj AND name = @Indice)
    BEGIN
        BEGIN TRY
            SET @sql = N'CREATE UNIQUE INDEX ' + QUOTENAME(@Indice) + N' ON dbo.' + QUOTENAME(@Tabla)
                     + N' (' + QUOTENAME(@Columna) + N');';
            EXEC sys.sp_executesql @sql;
        END TRY
        BEGIN CATCH
            PRINT N'AVISO: no se pudo crear ' + @Indice + N': ' + ERROR_MESSAGE();
        END CATCH
    END
END;
GO

EXEC #ConvertirCodigo N'Reserva', N'Codigo',
     N'''RSV-'' + RIGHT(''00000000'' + CAST([ReservaID] AS VARCHAR(20)), 8)',
     N'UQ_reserva_Codigo';
EXEC #ConvertirCodigo N'Reclamacion', N'NumeroCorrelativo',
     N'''REC-'' + RIGHT(''0000000000'' + CAST([ReclamacionID] AS VARCHAR(20)), 10)',
     N'UQ_reclamacion_Numero';
EXEC #ConvertirCodigo N'Venta', N'CodigoComprobante',
     N'''B001-'' + RIGHT(''00000000'' + CAST([VentaID] AS VARCHAR(20)), 8)',
     N'UQ_venta_CodigoComprobante';
GO
DROP PROCEDURE #ConvertirCodigo;
GO

/* ---------------------------------------------------------------------
   6. Un asiento solo puede estar ocupado una vez por viaje.
      El sistema marca la asignación vigente con Estado = 'ACTIVA'.
   --------------------------------------------------------------------- */
DECLARE @filtro NVARCHAR(400) = (
    SELECT filter_definition FROM sys.indexes
    WHERE name = N'UX_reservaasiento_Viaje_Asiento_Activo'
      AND object_id = OBJECT_ID(N'dbo.ReservaAsiento'));
IF @filtro IS NOT NULL AND @filtro NOT LIKE N'%ACTIVA%'
BEGIN
    DROP INDEX UX_reservaasiento_Viaje_Asiento_Activo ON dbo.ReservaAsiento;
    PRINT 'Índice de asientos: se corrige el filtro ACTIVO -> ACTIVA.';
END;
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE name = N'UX_reservaasiento_Viaje_Asiento_Activo'
                 AND object_id = OBJECT_ID(N'dbo.ReservaAsiento'))
BEGIN
    BEGIN TRY
        CREATE UNIQUE INDEX UX_reservaasiento_Viaje_Asiento_Activo
            ON dbo.ReservaAsiento (ViajeID, AsientoID)
            WHERE Estado = 'ACTIVA';  -- sin N: sirve si Estado es VARCHAR o NVARCHAR
    END TRY
    BEGIN CATCH
        PRINT N'AVISO: hay asientos ocupados dos veces en un mismo viaje; revisa ReservaAsiento. '
            + ERROR_MESSAGE();
    END CATCH
END;
GO

/* ---------------------------------------------------------------------
   7. Políticas obligatorias para reservar
      El sistema exige una política vigente de cada tipo. Solo se crean
      las que falten; revisa y ajusta el texto en el módulo Políticas.
   --------------------------------------------------------------------- */
INSERT INTO dbo.PoliticaServicio (Tipo, Titulo, Contenido, Version, VigenteDesde, VigenteHasta, Activa)
SELECT v.Tipo, v.Titulo, v.Contenido, N'1.0', CAST(SYSDATETIME() AS DATE), NULL, 1
FROM (VALUES
    (N'RESERVA', N'Condiciones de reserva',
     N'La reserva separa los asientos elegidos para el viaje indicado. Los datos de cada pasajero deben coincidir con su documento de identidad, que deberá presentar al embarcar.'),
    (N'CANCELACION', N'Política de cancelación',
     N'La reserva puede cancelarse antes de la salida del viaje y mientras no tenga una venta vigente. Al cancelarla, los asientos quedan libres para otros pasajeros.'),
    (N'REPROGRAMACION', N'Política de reprogramación',
     N'La reserva puede cambiarse a otro viaje de la misma ruta antes de la salida, siempre que haya asientos disponibles en el nuevo viaje.'),
    (N'CONTRATACION', N'Condiciones del contrato de transporte',
     N'Transportes Vía S.A.C. se compromete a trasladar al pasajero en la ruta, fecha y servicio contratados. El pasajero debe presentarse con anticipación a la hora de salida en el terminal indicado.'),
    (N'PRIVACIDAD', N'Política de privacidad',
     N'Los datos personales se usan solo para gestionar reservas, ventas, el manifiesto de pasajeros y la atención de reclamaciones, conforme a la Ley N.° 29733 de Protección de Datos Personales.')
) v(Tipo, Titulo, Contenido)
WHERE NOT EXISTS (
    SELECT 1 FROM dbo.PoliticaServicio p
    WHERE p.Tipo = v.Tipo AND p.Activa = 1
      AND p.VigenteDesde <= CAST(SYSDATETIME() AS DATE)
      AND (p.VigenteHasta IS NULL OR p.VigenteHasta >= CAST(SYSDATETIME() AS DATE)));
IF @@ROWCOUNT > 0 PRINT 'Se crearon políticas vigentes que faltaban: revisa su texto en el módulo Políticas.';
GO

/* ---------------------------------------------------------------------
   8. Roles del sistema
   --------------------------------------------------------------------- */
INSERT INTO dbo.Rol (Nombre, Descripcion)
SELECT v.Nombre, v.Descripcion
FROM (VALUES
    (N'ADMINISTRADOR', N'Administración completa'),
    (N'VENTAS',        N'Personal de ventas'),
    (N'OPERADOR',      N'Operador de transporte'),
    (N'CLIENTE',       N'Cliente del sistema')
) v(Nombre, Descripcion)
WHERE NOT EXISTS (SELECT 1 FROM dbo.Rol r WHERE r.Nombre = v.Nombre);
GO

/* ---------------------------------------------------------------------
   9. Verificación: todo debe decir OK
   --------------------------------------------------------------------- */
SELECT Elemento, CASE WHEN Ok = 1 THEN 'OK' ELSE 'FALTA' END AS Verificacion
FROM (VALUES
    (N'Tabla TipoServicio',                     CASE WHEN OBJECT_ID(N'dbo.TipoServicio', N'U') IS NOT NULL THEN 1 ELSE 0 END),
    (N'Columna Bus.TipoServicioID',             CASE WHEN COL_LENGTH(N'dbo.Bus', N'TipoServicioID') IS NOT NULL THEN 1 ELSE 0 END),
    (N'Tabla Terminal',                         CASE WHEN OBJECT_ID(N'dbo.Terminal', N'U') IS NOT NULL THEN 1 ELSE 0 END),
    (N'Columnas Ruta.TerminalOrigenID/DestinoID', CASE WHEN COL_LENGTH(N'dbo.Ruta', N'TerminalOrigenID') IS NOT NULL
                                                       AND COL_LENGTH(N'dbo.Ruta', N'TerminalDestinoID') IS NOT NULL THEN 1 ELSE 0 END),
    (N'Columna Conductor.FechaVencimientoLicencia', CASE WHEN COL_LENGTH(N'dbo.Conductor', N'FechaVencimientoLicencia') IS NOT NULL THEN 1 ELSE 0 END),
    (N'Columnas Reclamacion.TokenConsultaHash/Fecha', CASE WHEN COL_LENGTH(N'dbo.Reclamacion', N'TokenConsultaHash') IS NOT NULL
                                                       AND COL_LENGTH(N'dbo.Reclamacion', N'FechaTokenConsulta') IS NOT NULL THEN 1 ELSE 0 END),
    (N'Tabla ReservaPoliticaAceptacion',        CASE WHEN OBJECT_ID(N'dbo.ReservaPoliticaAceptacion', N'U') IS NOT NULL THEN 1 ELSE 0 END),
    (N'Código automático Reserva.Codigo',       CASE WHEN EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.Reserva') AND name = N'Codigo' AND is_computed = 1) THEN 1 ELSE 0 END),
    (N'Código automático Reclamacion.NumeroCorrelativo', CASE WHEN EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.Reclamacion') AND name = N'NumeroCorrelativo' AND is_computed = 1) THEN 1 ELSE 0 END),
    (N'Código automático Venta.CodigoComprobante', CASE WHEN EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.Venta') AND name = N'CodigoComprobante' AND is_computed = 1) THEN 1 ELSE 0 END),
    (N'Sin triggers en Reserva/Venta/Reclamacion/ReservaAsiento/Pago', CASE WHEN NOT EXISTS (
         SELECT 1 FROM sys.triggers WHERE is_disabled = 0 AND parent_id IN (
             OBJECT_ID(N'dbo.Reserva'), OBJECT_ID(N'dbo.Venta'), OBJECT_ID(N'dbo.Reclamacion'),
             OBJECT_ID(N'dbo.ReservaAsiento'), OBJECT_ID(N'dbo.Pago'))) THEN 1 ELSE 0 END),
    (N'Índice de asiento único por viaje (ACTIVA)', CASE WHEN EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID(N'dbo.ReservaAsiento')
                                                       AND name = N'UX_reservaasiento_Viaje_Asiento_Activo' AND filter_definition LIKE N'%ACTIVA%') THEN 1 ELSE 0 END),
    (N'5 políticas vigentes obligatorias',      CASE WHEN (SELECT COUNT(DISTINCT Tipo) FROM dbo.PoliticaServicio
                                                       WHERE Activa = 1 AND Tipo IN (N'RESERVA', N'CANCELACION', N'REPROGRAMACION', N'CONTRATACION', N'PRIVACIDAD')
                                                         AND VigenteDesde <= CAST(SYSDATETIME() AS DATE)
                                                         AND (VigenteHasta IS NULL OR VigenteHasta >= CAST(SYSDATETIME() AS DATE))) = 5 THEN 1 ELSE 0 END),
    (N'4 roles del sistema',                    CASE WHEN (SELECT COUNT(*) FROM dbo.Rol WHERE Nombre IN (N'ADMINISTRADOR', N'VENTAS', N'OPERADOR', N'CLIENTE')) = 4 THEN 1 ELSE 0 END)
) v(Elemento, Ok);
GO
