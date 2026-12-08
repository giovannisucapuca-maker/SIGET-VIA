/* =====================================================================
   SIGET-VÍA — 04 · Datos de prueba
   ---------------------------------------------------------------------
   Terminales, rutas, buses (con sus asientos), conductores, viajes
   futuros y pasajeros para probar el sistema.
     · Terminales, direcciones y distancias: reales (fuentes públicas).
     · Conductores y pasajeros: FICTICIOS. No usar con datos reales.
   Requisito: haber ejecutado 03_sincronizar_con_el_sistema.sql.
   Se puede ejecutar varias veces: no duplica lo que ya existe.
   ===================================================================== */
USE [SIGET_VIA_DB];
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

BEGIN TRANSACTION;

/* ---------------------------------------------------------------------
   1. Terminales
   --------------------------------------------------------------------- */
INSERT INTO dbo.Terminal (Nombre, Ciudad, Direccion, Referencia, Telefono, Estado)
SELECT v.Nombre, v.Ciudad, v.Direccion, v.Referencia, NULL, 'ACTIVO'
FROM (VALUES
    (N'Terminal Vía – Nicolás Arriola',      N'LIMA',     N'Av. Nicolás Arriola 537, La Victoria',   N'Terminal propio de la empresa'),
    (N'Gran Terminal Terrestre Plaza Norte', N'LIMA',     N'Av. Túpac Amaru 6985, Independencia',    N'Junto al C.C. Plaza Norte'),
    (N'Terrapuerto Trujillo',                N'TRUJILLO', N'Av. Panamericana Norte s/n, Trujillo',   NULL),
    (N'Terminal Chiclayo – Bolognesi',       N'CHICLAYO', N'Av. Francisco Bolognesi 480, Chiclayo',  NULL),
    (N'Terminal Terrestre de Arequipa',      N'AREQUIPA', N'Av. Arturo Ibáñez s/n, Jacobo Hunter',   N'Al costado del Terrapuerto Internacional'),
    (N'Terminal Ica – Fray Ramón Rojas',     N'ICA',      N'Calle Fray Ramón Rojas 189, Ica',        NULL),
    (N'Terminal Terrestre de Cusco',         N'CUSCO',    N'Vía de Evitamiento 429, Santiago',       NULL)
) v(Nombre, Ciudad, Direccion, Referencia)
WHERE NOT EXISTS (SELECT 1 FROM dbo.Terminal t WHERE t.Ciudad = v.Ciudad AND t.Nombre = v.Nombre);
PRINT CONCAT('Terminales nuevos: ', @@ROWCOUNT);

/* ---------------------------------------------------------------------
   2. Rutas (ida y vuelta). Si la ruta ya existe y no tiene terminales,
      se le asignan.
   --------------------------------------------------------------------- */
DECLARE @Rutas TABLE (
    Origen NVARCHAR(60), Destino NVARCHAR(60), DistanciaKm DECIMAL(8,2),
    TermOrigen NVARCHAR(120), TermDestino NVARCHAR(120));
INSERT INTO @Rutas VALUES
    (N'LIMA',     N'TRUJILLO', 551,  N'Terminal Vía – Nicolás Arriola',      N'Terrapuerto Trujillo'),
    (N'TRUJILLO', N'LIMA',     551,  N'Terrapuerto Trujillo',                N'Terminal Vía – Nicolás Arriola'),
    (N'LIMA',     N'CHICLAYO', 770,  N'Gran Terminal Terrestre Plaza Norte', N'Terminal Chiclayo – Bolognesi'),
    (N'CHICLAYO', N'LIMA',     770,  N'Terminal Chiclayo – Bolognesi',       N'Gran Terminal Terrestre Plaza Norte'),
    (N'LIMA',     N'AREQUIPA', 1002, N'Gran Terminal Terrestre Plaza Norte', N'Terminal Terrestre de Arequipa'),
    (N'AREQUIPA', N'LIMA',     1002, N'Terminal Terrestre de Arequipa',      N'Gran Terminal Terrestre Plaza Norte'),
    (N'LIMA',     N'ICA',      303,  N'Terminal Vía – Nicolás Arriola',      N'Terminal Ica – Fray Ramón Rojas'),
    (N'ICA',      N'LIMA',     303,  N'Terminal Ica – Fray Ramón Rojas',     N'Terminal Vía – Nicolás Arriola'),
    (N'LIMA',     N'CUSCO',    1105, N'Gran Terminal Terrestre Plaza Norte', N'Terminal Terrestre de Cusco'),
    (N'CUSCO',    N'LIMA',     1105, N'Terminal Terrestre de Cusco',         N'Gran Terminal Terrestre Plaza Norte');

INSERT INTO dbo.Ruta (Origen, Destino, DistanciaKm, TerminalOrigenID, TerminalDestinoID, Estado)
SELECT r.Origen, r.Destino, r.DistanciaKm, tor.TerminalID, tde.TerminalID, 'ACTIVA'
FROM @Rutas r
JOIN dbo.Terminal tor ON tor.Ciudad = r.Origen  AND tor.Nombre = r.TermOrigen
JOIN dbo.Terminal tde ON tde.Ciudad = r.Destino AND tde.Nombre = r.TermDestino
WHERE NOT EXISTS (SELECT 1 FROM dbo.Ruta x WHERE x.Origen = r.Origen AND x.Destino = r.Destino);
PRINT CONCAT('Rutas nuevas: ', @@ROWCOUNT);

UPDATE x SET x.TerminalOrigenID = tor.TerminalID, x.TerminalDestinoID = tde.TerminalID
FROM dbo.Ruta x
JOIN @Rutas r ON r.Origen = x.Origen AND r.Destino = x.Destino
JOIN dbo.Terminal tor ON tor.Ciudad = r.Origen  AND tor.Nombre = r.TermOrigen
JOIN dbo.Terminal tde ON tde.Ciudad = r.Destino AND tde.Nombre = r.TermDestino
WHERE x.TerminalOrigenID IS NULL AND x.TerminalDestinoID IS NULL;
PRINT CONCAT('Rutas existentes a las que se asignaron terminales: ', @@ROWCOUNT);

/* ---------------------------------------------------------------------
   3. Buses y sus asientos
      Igual que el sistema: los asientos 1..SegundoPiso van en el nivel 2
      y el resto en el nivel 1.
   --------------------------------------------------------------------- */
DECLARE @Buses TABLE (
    Placa VARCHAR(12), Modelo NVARCHAR(100), PrimerPiso INT, SegundoPiso INT,
    Servicio NVARCHAR(60), Estado VARCHAR(15));
INSERT INTO @Buses VALUES
    ('T5V-701', N'Marcopolo Paradiso G7 1800 DD – Scania K410', 12, 48, N'CAMA',      'OPERATIVO'),
    ('T5V-702', N'Marcopolo Paradiso G7 1800 DD – Scania K410', 12, 48, N'EJECUTIVO', 'OPERATIVO'),
    ('T5V-703', N'Marcopolo Paradiso G8 1800 DD – Volvo B450R',  9, 42, N'SUITE',     'OPERATIVO'),
    ('T5V-704', N'Irizar i8 – Scania K410',                     44,  0, N'ECONOMICO', 'OPERATIVO'),
    ('T5V-705', N'Modasa Zeus 3 – Volvo B420R',                 12, 44, N'EJECUTIVO', 'OPERATIVO'),
    ('T5V-706', N'Modasa Zeus 3 – Volvo B420R',                 12, 44, N'ECONOMICO', 'MANTENIMIENTO');

INSERT INTO dbo.Bus (Placa, Modelo, Capacidad, Estado, TipoServicioID)
SELECT b.Placa, b.Modelo, b.PrimerPiso + b.SegundoPiso, b.Estado, ts.TipoServicioID
FROM @Buses b
LEFT JOIN dbo.TipoServicio ts ON ts.Nombre = b.Servicio
WHERE NOT EXISTS (SELECT 1 FROM dbo.Bus x WHERE x.Placa = b.Placa);
PRINT CONCAT('Buses nuevos: ', @@ROWCOUNT);

;WITH Numeros AS (
    SELECT TOP (200) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS Numero
    FROM sys.all_objects
)
INSERT INTO dbo.Asiento (BusID, Numero, Nivel)
SELECT x.BusID, n.Numero, CASE WHEN n.Numero <= b.SegundoPiso THEN 2 ELSE 1 END
FROM @Buses b
JOIN dbo.Bus x ON x.Placa = b.Placa
JOIN Numeros n ON n.Numero <= b.PrimerPiso + b.SegundoPiso
WHERE NOT EXISTS (SELECT 1 FROM dbo.Asiento a WHERE a.BusID = x.BusID);
PRINT CONCAT('Asientos generados: ', @@ROWCOUNT);

/* ---------------------------------------------------------------------
   4. Conductores (ficticios). Licencia A-IIIc: letra + DNI.
      Víctor Flores tiene la licencia por vencer: sirve para probar
      que el sistema rechaza un viaje posterior al 10/12/2026.
   --------------------------------------------------------------------- */
INSERT INTO dbo.Conductor (TipoDocumento, NumeroDocumento, Nombres, Apellidos,
                           NumeroLicencia, FechaVencimientoLicencia, Estado)
SELECT 'DNI', v.Dni, v.Nombres, v.Apellidos, v.Licencia, CONVERT(date, v.Vence, 23), 'ACTIVO'
FROM (VALUES
    ('41528736', N'Jorge Luis',     N'Quispe Huamán',   'Q41528736', '2028-08-15'),
    ('43871205', N'Carlos Alberto', N'Mendoza Rojas',   'Q43871205', '2029-03-10'),
    ('40216947', N'Luis Fernando',  N'Castillo Vargas', 'Q40216947', '2027-11-30'),
    ('44659013', N'Miguel Ángel',   N'Torres Cárdenas', 'Q44659013', '2028-05-22'),
    ('42390581', N'Raúl Enrique',   N'Paredes Salazar', 'Q42390581', '2027-06-30'),
    ('45127864', N'Víctor Hugo',    N'Flores Ccahuana', 'Q45127864', '2026-12-10')
) v(Dni, Nombres, Apellidos, Licencia, Vence)
WHERE NOT EXISTS (SELECT 1 FROM dbo.Conductor c
                  WHERE c.TipoDocumento = 'DNI' AND c.NumeroDocumento = v.Dni);
PRINT CONCAT('Conductores nuevos: ', @@ROWCOUNT);

/* ---------------------------------------------------------------------
   5. Viajes futuros (hora local de Lima)
   --------------------------------------------------------------------- */
DECLARE @Viajes TABLE (
    Origen NVARCHAR(60), Destino NVARCHAR(60), Placa VARCHAR(12), Dni VARCHAR(20),
    Salida DATETIME2(0), Llegada DATETIME2(0), Tarifa DECIMAL(12,2));
INSERT INTO @Viajes VALUES
    (N'LIMA',     N'TRUJILLO', 'T5V-701', '41528736', '2026-12-05T21:00:00', '2026-12-06T05:30:00', 110.00),
    (N'LIMA',     N'TRUJILLO', 'T5V-704', '43871205', '2026-12-05T21:30:00', '2026-12-06T06:00:00',  60.00),
    (N'TRUJILLO', N'LIMA',     'T5V-701', '41528736', '2026-12-06T22:00:00', '2026-12-07T06:30:00', 110.00),
    (N'LIMA',     N'CHICLAYO', 'T5V-702', '40216947', '2026-12-07T19:00:00', '2026-12-08T07:00:00',  90.00),
    (N'LIMA',     N'AREQUIPA', 'T5V-703', '44659013', '2026-12-08T14:00:00', '2026-12-09T06:00:00', 200.00),
    (N'CHICLAYO', N'LIMA',     'T5V-702', '40216947', '2026-12-09T19:30:00', '2026-12-10T07:30:00',  90.00),
    (N'AREQUIPA', N'LIMA',     'T5V-703', '44659013', '2026-12-10T16:00:00', '2026-12-11T08:00:00', 200.00),
    (N'LIMA',     N'ICA',      'T5V-705', '42390581', '2026-12-12T07:00:00', '2026-12-12T11:30:00',  60.00),
    (N'ICA',      N'LIMA',     'T5V-705', '42390581', '2026-12-12T15:00:00', '2026-12-12T19:30:00',  60.00),
    (N'LIMA',     N'CUSCO',    'T5V-701', '41528736', '2026-12-14T12:00:00', '2026-12-15T10:00:00', 190.00),
    (N'CUSCO',    N'LIMA',     'T5V-701', '41528736', '2026-12-17T13:00:00', '2026-12-18T11:00:00', 190.00);

INSERT INTO dbo.Viaje (RutaID, BusID, ConductorID, Salida, LlegadaEstimada, Tarifa, Estado)
SELECT r.RutaID, b.BusID, c.ConductorID, v.Salida, v.Llegada, v.Tarifa, 'PROGRAMADO'
FROM @Viajes v
CROSS APPLY (SELECT TOP (1) RutaID FROM dbo.Ruta
             WHERE Origen = v.Origen AND Destino = v.Destino ORDER BY RutaID) r
JOIN dbo.Bus b       ON b.Placa = v.Placa
JOIN dbo.Conductor c ON c.TipoDocumento = 'DNI' AND c.NumeroDocumento = v.Dni
WHERE NOT EXISTS (SELECT 1 FROM dbo.Viaje x
                  WHERE x.BusID = b.BusID AND x.Salida = v.Salida);
PRINT CONCAT('Viajes nuevos: ', @@ROWCOUNT);

/* ---------------------------------------------------------------------
   6. Pasajeros (ficticios)
   --------------------------------------------------------------------- */
INSERT INTO dbo.Pasajero (UsuarioID, TipoDocumento, NumeroDocumento, Nombres, Apellidos,
                          FechaNacimiento, Telefono, Estado)
SELECT NULL, v.Tipo, v.Numero, v.Nombres, v.Apellidos, CONVERT(date, v.Nacimiento, 23), v.Telefono, 'ACTIVO'
FROM (VALUES
    ('DNI',       '72451836',  N'María Fernanda', N'Gutiérrez Salas',  '1995-04-12', '951238476'),
    ('DNI',       '70318842',  N'José Antonio',   N'Ramírez Chávez',   '1988-09-03', '964512380'),
    ('DNI',       '47592016',  N'Rosa Elena',     N'Huamaní Poma',     '1979-01-25', '943870125'),
    ('DNI',       '73915620',  N'Diego Alonso',   N'Vásquez León',     '2001-07-18', '982406731'),
    ('DNI',       '46280397',  N'Carmen Rosa',    N'Flores Ticona',    '1984-11-30', '956127804'),
    ('DNI',       '71846203',  N'Luis Miguel',    N'Sánchez Díaz',     '1997-02-09', '921384506'),
    ('DNI',       '48530172',  N'Ana Lucía',      N'Cárdenas Mamani',  '1990-06-14', '975260418'),
    ('DNI',       '74602518',  N'Kevin Jesús',    N'Ccori Quispe',     '2004-12-01', '916248705'),
    ('CE',        '001234567', N'Valentina',      N'Pérez Rodríguez',  '1993-05-21', '940715362'),
    ('PASAPORTE', 'C02841753', N'Lukas',          N'Brenner',          '1987-10-02', '989503214')
) v(Tipo, Numero, Nombres, Apellidos, Nacimiento, Telefono)
WHERE NOT EXISTS (SELECT 1 FROM dbo.Pasajero p
                  WHERE p.TipoDocumento = v.Tipo AND p.NumeroDocumento = v.Numero);
PRINT CONCAT('Pasajeros nuevos: ', @@ROWCOUNT);

COMMIT TRANSACTION;
GO

/* ---------------------------------------------------------------------
   7. Resumen: viajes de prueba cargados
   --------------------------------------------------------------------- */
SELECT v.ViajeID,
       r.Origen + N' → ' + r.Destino AS Ruta,
       tor.Nombre AS TerminalSalida,
       b.Placa, ts.Nombre AS Servicio,
       c.Nombres + N' ' + c.Apellidos AS Conductor,
       v.Salida, v.LlegadaEstimada, v.Tarifa, v.Estado,
       (SELECT COUNT(*) FROM dbo.Asiento a WHERE a.BusID = b.BusID) AS Asientos
FROM dbo.Viaje v
JOIN dbo.Ruta r            ON r.RutaID = v.RutaID
JOIN dbo.Bus b             ON b.BusID = v.BusID
JOIN dbo.Conductor c       ON c.ConductorID = v.ConductorID
LEFT JOIN dbo.Terminal tor ON tor.TerminalID = r.TerminalOrigenID
LEFT JOIN dbo.TipoServicio ts ON ts.TipoServicioID = b.TipoServicioID
WHERE b.Placa LIKE 'T5V-7%'
ORDER BY v.Salida;
GO
