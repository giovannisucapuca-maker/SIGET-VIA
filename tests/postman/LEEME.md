# Pruebas de integración con Postman

La colección prueba la API (capa de negocio) contra SQL Server (capa de datos), petición por petición, como lo haría la capa de presentación.

| Archivo | Contenido |
|---|---|
| `SIGET-VIA.postman_collection.json` | 52 peticiones con 257 comprobaciones, en 8 carpetas |
| `SIGET-VIA-local.postman_environment.json` | Entorno `SIGET-VÍA Local`: dirección de la API, usuario administrador y `dniPrueba` |

## Antes de empezar

1. Base de datos con los scripts `01`, `03` y `04` ejecutados.
2. API encendida: `npm run dev:api` (debe responder en `http://localhost:4000/api/health`).
3. Un administrador creado con `npm run seed` (usa `ADMIN_EMAIL` y `ADMIN_PASSWORD` de `config/.env`).
4. Para la carpeta 07: `APIINTI_API_KEY` configurada en `config/.env` y, en el entorno de Postman, `dniPrueba` con un DNI real cuyo titular autorice la consulta (por ejemplo, el propio) y que no esté registrado como pasajero.

## Opción A: en la aplicación Postman

1. **Import** → arrastre los dos archivos `.json` de esta carpeta.
2. Arriba a la derecha, elija el entorno **SIGET-VÍA Local**.
3. Abra el entorno y escriba en `adminCorreo` y `adminClave` el correo y la contraseña del administrador. Guarde.
4. Clic derecho sobre la colección → **Run collection** → **Run SIGET-VÍA…**.
   Las carpetas deben ejecutarse en orden: cada una guarda los tokens e identificadores que usa la siguiente.
5. Para la evidencia: capture la pantalla de resultados o use **Export Results**.

## Opción B: desde la terminal (Newman)

```powershell
npm run test:postman -- --env-var adminClave=LA_CLAVE_DEL_ADMIN
```

Si el correo del administrador no es `admin@siget-via.test`, agregue también `--env-var adminCorreo=su@correo`.
Genera el informe `tests/postman/reporte-postman.html`, que se abre en el navegador.
Newman se descarga solo al ejecutarlo y no se instala en el proyecto.

## Qué prueba cada carpeta

| Carpeta | Casos | Qué comprueba |
|---|---|---|
| 00 Estado del sistema | PI-01 | La API responde y está conectada a SQL Server |
| 01 Autenticación (RF1) | PI-02 a PI-09 | Login sin datos, correo inválido, clave incorrecta, inyección SQL, login correcto con JWT, sesión, token ausente o alterado |
| 02 Registro de clientes (RF2) | PI-10 a PI-14 | Contraseñas distintas, intento de elegir el rol, registro correcto, correo repetido, login del cliente |
| 03 Portal público (RF3) | PI-15 a PI-21 | Búsqueda LIMA → TRUJILLO, fechas inválidas o pasadas, mapa de asientos, viaje inexistente, políticas vigentes |
| 04 Seguridad y permisos | PI-22 a PI-26 | Sin sesión (401), cliente en módulos de administración (403), ruta inexistente (404) |
| 05 Terminales (CRUD) | PI-27 a PI-38 | Listar, registrar, duplicado (409), validaciones (400), consultar, editar, cambiar estado, inexistente (404) |
| 06 Consultas de gestión | PI-39 a PI-45 | Rutas, tipos de servicio, buses, viajes, reservas, resumen de reportes y reporte inexistente |
| 07 Consulta de DNI (APIINTI) | PI-46 a PI-52 | DNI ya registrado (base propia), DNI nuevo desde el servicio externo, formato inválido, autorización del titular, permisos por perfil |

Además, todas las peticiones comprueban que la respuesta sea JSON y llegue en menos de 3 segundos.

## Datos que deja cada ejecución

- Una cuenta de cliente `cliente.<número>@prueba.pe`.
- Un terminal `Terminal Postman <número>` en CHICLAYO, que queda INACTIVO.

Son datos de prueba y se pueden borrar después.

## Si falla

| Síntoma | Causa y solución |
|---|---|
| Fallan PI-01 y todo lo demás | La API no está encendida: `npm run dev:api` |
| Falla PI-06 (401) | `adminCorreo` o `adminClave` no coinciden con el administrador |
| Falla "no bloqueó por exceso de intentos" (429) | La API limita 20 inicios de sesión y 10 registros cada 15 minutos. Reinicie `npm run dev:api` y vuelva a ejecutar |
| Falla "Hay viajes de prueba" | Falta ejecutar `database/04_datos_de_prueba.sql`, o los viajes de prueba ya salieron |
| Falla "Están las 5 políticas obligatorias" | Falta ejecutar `database/03_sincronizar_con_el_sistema.sql` |
| PI-47 o PI-50 responden 503 | Falta `APIINTI_API_KEY` en `config/.env` (reinicie la API después de agregarla) |
| PI-47 dice `SQL_SERVER` | Ese DNI ya está registrado como pasajero: use otro en `dniPrueba` |
| PI-50 responde 429 | La consulta de clientes permite 5 por hora por cuenta; cada ejecución crea un cliente nuevo, así que basta con repetir desde la carpeta 02 |
