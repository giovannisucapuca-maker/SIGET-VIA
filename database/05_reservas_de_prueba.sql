/* =====================================================================
   SIGET-VÍA — 05 · Reservas de prueba
   ---------------------------------------------------------------------
   Relaciona los 10 pasajeros de prueba con los viajes de prueba
   mediante 7 reservas, igual que lo hace el sistema al reservar:
     Reserva (COMPLETADA) + ReservaAsiento (ACTIVA) + HistorialReserva
     (CREACION) + ReservaPoliticaAceptacion (las 5 políticas vigentes).
   Las reservas quedan a nombre del primer usuario ADMINISTRADOR activo.
   Requisito: haber ejecutado 03 y 04.
   Se puede ejecutar varias veces: no repite una reserva ya creada.
   ===================================================================== */
USE [SIGET_VIA_DB];
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

DECLARE @Plan TABLE (
    Grupo INT, Salida DATETIME2(0), Placa VARCHAR(12),
    TipoDoc VARCHAR(12), Documento VARCHAR(20), NumeroAsiento INT);
INSERT INTO @Plan VALUES
    -- Lima → Trujillo, 05/12 21:00, bus T5V-701 (Cama)
    (1, '2026-12-05T21:00:00', 'T5V-701', 'DNI',       '72451836',  1),   -- María Fernanda
    (1, '2026-12-05T21:00:00', 'T5V-701', 'DNI',       '70318842',  2),   -- José Antonio
    (2, '2026-12-05T21:00:00', 'T5V-701', 'DNI',       '47592016',  5),   -- Rosa Elena
    -- Lima → Trujillo, 05/12 21:30, bus T5V-704 (Económico)
    (3, '2026-12-05T21:30:00', 'T5V-704', 'DNI',       '73915620', 10),   -- Diego Alonso
    -- Lima → Chiclayo, 07/12 19:00, bus T5V-702
    (4, '2026-12-07T19:00:00', 'T5V-702', 'DNI',       '46280397',  3),   -- Carmen Rosa
    (4, '2026-12-07T19:00:00', 'T5V-702', 'DNI',       '71846203',  4),   -- Luis Miguel
    -- Lima → Arequipa, 08/12 14:00, bus T5V-703 (Suite)
    (5, '2026-12-08T14:00:00', 'T5V-703', 'DNI',       '48530172',  7),   -- Ana Lucía
    -- Lima → Ica, 12/12 07:00, bus T5V-705
    (6, '2026-12-12T07:00:00', 'T5V-705', 'DNI',       '74602518', 15),   -- Kevin Jesús
    (6, '2026-12-12T07:00:00', 'T5V-705', 'CE',        '001234567', 16),  -- Valentina
    -- Lima → Cusco, 14/12 12:00, bus T5V-701
    (7, '2026-12-14T12:00:00', 'T5V-701', 'PASAPORTE', 'C02841753', 20);  -- Lukas

DECLARE @Admin BIGINT = (
    SELECT TOP (1) u.UsuarioID FROM dbo.Usuario u
    JOIN dbo.Rol r ON r.RolID = u.RolID
    WHERE r.Nombre = 'ADMINISTRADOR' AND u.Estado = 'ACTIVO'
    ORDER BY u.UsuarioID);
IF @Admin IS NULL
BEGIN
    RAISERROR('No hay un usuario ADMINISTRADOR activo. Ejecuta npm run seed.', 16, 1);
    RETURN;
END;

DECLARE @Politicas TABLE (PoliticaID INT, Tipo NVARCHAR(25), Version NVARCHAR(20),
                          Titulo NVARCHAR(300), Contenido NVARCHAR(MAX));
INSERT INTO @Politicas
SELECT PoliticaID, Tipo, Version, Titulo, Contenido
FROM (
    SELECT p.*, ROW_NUMBER() OVER (PARTITION BY p.Tipo ORDER BY p.PoliticaID DESC) AS n
    FROM dbo.PoliticaServicio p
    WHERE p.Activa = 1
      AND p.VigenteDesde <= CONVERT(date, SYSDATETIME())
      AND (p.VigenteHasta IS NULL OR p.VigenteHasta >= CONVERT(date, SYSDATETIME()))
      AND p.Tipo IN ('RESERVA', 'CANCELACION', 'REPROGRAMACION', 'CONTRATACION', 'PRIVACIDAD')
) x WHERE x.n = 1;
IF (SELECT COUNT(*) FROM @Politicas) <> 5
BEGIN
    RAISERROR('Faltan políticas vigentes obligatorias. Ejecuta el script 03.', 16, 1);
    RETURN;
END;
DECLARE @PoliticaReserva INT = (SELECT PoliticaID FROM @Politicas WHERE Tipo = 'RESERVA');

DECLARE @Grupo INT = 1, @Creadas INT = 0;
WHILE @Grupo <= (SELECT MAX(Grupo) FROM @Plan)
BEGIN
    DECLARE @ViajeID BIGINT = NULL, @BusID INT = NULL, @Tarifa DECIMAL(12,2) = NULL,
            @Cantidad INT, @Faltan INT, @Ocupados INT;

    SELECT TOP (1) @ViajeID = v.ViajeID, @BusID = v.BusID, @Tarifa = v.Tarifa
    FROM @Plan pl
    JOIN dbo.Bus b   ON b.Placa = pl.Placa
    JOIN dbo.Viaje v ON v.BusID = b.BusID AND v.Salida = pl.Salida AND v.Estado = 'PROGRAMADO'
    WHERE pl.Grupo = @Grupo;

    SELECT @Cantidad = COUNT(*),
           @Faltan   = SUM(CASE WHEN p.PasajeroID IS NULL OR a.AsientoID IS NULL THEN 1 ELSE 0 END)
    FROM @Plan pl
    LEFT JOIN dbo.Pasajero p ON p.TipoDocumento = pl.TipoDoc AND p.NumeroDocumento = pl.Documento
    LEFT JOIN dbo.Asiento a  ON a.BusID = @BusID AND a.Numero = pl.NumeroAsiento
    WHERE pl.Grupo = @Grupo;

    -- ¿Algún asiento o pasajero del grupo ya está reservado en ese viaje?
    SELECT @Ocupados = COUNT(*)
    FROM @Plan pl
    JOIN dbo.Pasajero p ON p.TipoDocumento = pl.TipoDoc AND p.NumeroDocumento = pl.Documento
    JOIN dbo.Asiento a  ON a.BusID = @BusID AND a.Numero = pl.NumeroAsiento
    WHERE pl.Grupo = @Grupo
      AND EXISTS (SELECT 1 FROM dbo.ReservaAsiento ra
                  WHERE ra.ViajeID = @ViajeID AND ra.Estado = 'ACTIVA'
                    AND (ra.AsientoID = a.AsientoID OR ra.PasajeroID = p.PasajeroID));

    IF @ViajeID IS NULL OR @Faltan > 0
        PRINT CONCAT('Reserva ', @Grupo, ': falta el viaje, un pasajero o un asiento (¿ejecutaste el 04?).');
    ELSE IF @Ocupados > 0
        PRINT CONCAT('Reserva ', @Grupo, ': ya existe (asiento o pasajero ya reservado en ese viaje).');
    ELSE
    BEGIN
        BEGIN TRANSACTION;

        INSERT INTO dbo.Reserva (UsuarioID, ViajeID, FechaReserva, Estado, Total, PoliticaID)
        VALUES (@Admin, @ViajeID, SYSDATETIME(), 'COMPLETADA', @Tarifa * @Cantidad, @PoliticaReserva);
        DECLARE @ReservaID BIGINT = SCOPE_IDENTITY();

        INSERT INTO dbo.ReservaAsiento (ReservaID, ViajeID, BusID, AsientoID, PasajeroID, Precio, Estado)
        SELECT @ReservaID, @ViajeID, @BusID, a.AsientoID, p.PasajeroID, @Tarifa, 'ACTIVA'
        FROM @Plan pl
        JOIN dbo.Pasajero p ON p.TipoDocumento = pl.TipoDoc AND p.NumeroDocumento = pl.Documento
        JOIN dbo.Asiento a  ON a.BusID = @BusID AND a.Numero = pl.NumeroAsiento
        WHERE pl.Grupo = @Grupo;

        DECLARE @Codigo NVARCHAR(20) = (SELECT Codigo FROM dbo.Reserva WHERE ReservaID = @ReservaID);

        INSERT INTO dbo.HistorialReserva (ReservaID, UsuarioResponsableID, Accion,
                                          ViajeAnteriorID, ViajeNuevoID, Detalle, FechaCambio)
        VALUES (@ReservaID, @Admin, 'CREACION', NULL, @ViajeID,
                CONCAT(N'Reserva ', @Codigo, N' creada con ', @Cantidad, N' asiento(s).'), SYSDATETIME());

        INSERT INTO dbo.ReservaPoliticaAceptacion (ReservaID, PoliticaID, UsuarioID, Tipo, Version,
                                                   Titulo, ContenidoAceptado, FechaAceptacion)
        SELECT @ReservaID, PoliticaID, @Admin, Tipo, Version, Titulo, Contenido, SYSDATETIME()
        FROM @Politicas;

        COMMIT TRANSACTION;
        SET @Creadas += 1;
        PRINT CONCAT('Reserva ', @Grupo, ': creada ', @Codigo, ' con ', @Cantidad, ' asiento(s).');
    END;

    SET @Grupo += 1;
END;
PRINT CONCAT('Reservas nuevas: ', @Creadas);
GO

/* ---------------------------------------------------------------------
   Resumen: pasajeros de prueba y su reserva
   --------------------------------------------------------------------- */
SELECT r.Codigo, r.Estado, r.Total,
       ru.Origen + N' → ' + ru.Destino AS Ruta, v.Salida,
       b.Placa, a.Numero AS Asiento, a.Nivel AS Piso,
       p.TipoDocumento, p.NumeroDocumento, p.Nombres + N' ' + p.Apellidos AS Pasajero
FROM dbo.ReservaAsiento ra
JOIN dbo.Reserva r   ON r.ReservaID = ra.ReservaID
JOIN dbo.Viaje v     ON v.ViajeID = ra.ViajeID
JOIN dbo.Ruta ru     ON ru.RutaID = v.RutaID
JOIN dbo.Bus b       ON b.BusID = ra.BusID
JOIN dbo.Asiento a   ON a.AsientoID = ra.AsientoID
JOIN dbo.Pasajero p  ON p.PasajeroID = ra.PasajeroID
WHERE ra.Estado = 'ACTIVA' AND b.Placa LIKE 'T5V-7%'
ORDER BY v.Salida, r.Codigo, a.Numero;
GO
