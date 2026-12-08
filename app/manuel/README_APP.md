# Módulo web del Bloque 1 · F-01 «Ficha integral de hitos», F-04 «Recomendaciones y calidad de una ruta», F-05 «Consulta de realidad aumentada» y F-08 «Observatorio territorial»
Autoría: Manuel Enrique De Ponte · RutasVenezuela · Sistemas de Bases de Datos (INFO-02012), UCAB.

## Qué incluye
| Pantalla | Dirección | Quién |
|---|---|---|
| Listado de hitos: búsqueda avanzada (ignora tildes), filtros, orden por columna, paginación, exportación CSV | `/hitos` | todos |
| Ficha integral (reporte RC-01): ubicación, horarios, categorías, custodia, eventos, realidad aumentada, evaluaciones, rutas | `/hito?e=&m=&p=&h=` | todos (custodia: institución y ente) |
| Registrar hito (usa `PKG_HITO.REGISTRAR`) | `/hito/nuevo` | institución |
| Gestión: estado operativo, coordenadas, categorías, tipo de acceso, horarios, eventos, eliminar | dentro de la ficha | institución |
| Auditoría de reglas (`V_B1_VIOLACIONES`) | `/auditoria` | institución y ente |
| **F-05 · M-05** Visor de realidad aumentada (RC-05): parámetros latitud, longitud y elevación; tabla de hitos cercanos (distancia, recurso 3D, escala, radio), tabla de orientación (altitud, azimut, inclinación, rotación), vista de cámara y acceso a la ficha del hito | `/ra/cercanos?lat=&lon=&elev=` | todos |
| F-05 en JSON para el visor del teléfono (hasta 200 resultados, por cercanía) | `/ra/cercanos.json?lat=&lon=&elev=` | todos |
| **CRUD-05** Nuevo, editar y eliminar anclaje | `/ra/nuevo`, `/ra/editar`, `/ra/eliminar` (también desde la ficha del hito) | institución |
| **F-04 · M-04** Evaluaciones y calidad de una ruta (RC-04): parámetro Ruta; tres indicadores (calificación promedio, seguridad percibida promedio, evaluaciones verificadas sobre el total) y tabla (fecha, visitante, calificación, seguridad, opinión, verificada) con orden dinámico, paginación y filtro de verificadas; sin ruta elegida, tablero de calidad de todas las rutas con las de promedio inferior a 3 destacadas | `/evaluaciones?ruta=` | visitante, institución y ente |
| **CRUD-04** Publicar una evaluación (panel bajo la tabla) y «Mis evaluaciones». No existen editar ni eliminar: se conservan las verificadas | `/evaluaciones/publicar`, `/evaluaciones/mias` | publicar: visitante; «mis evaluaciones»: visitante |
| **F-08 · M-08** Observatorio territorial (RC-08): parámetros estado, municipio, parroquia y categoría opcional; cuatro indicadores y tres tablas (hitos por categoría y estado operativo, brechas de oferta, incidencias activas por severidad) y, desplegable, el detalle de hitos con su institución responsable | `/observatorio?estado=&municipio=&parroquia=&categoria=` | administrador, institución y ente |
| **CRUD-08** Estados, municipios y parroquias: crear, ver, cambiar nombre y eliminar | `/observatorio/territorio` | administrador |
| **CRUD-08** Categorías: crear, ver, cambiar nombre y eliminar | `/observatorio/categorias` | administrador |

### Cálculo de distancias (F-05)
Solo valores decimales primitivos y funciones numéricas estándar (`SIN`, `COS`, `ASIN`, `SQRT`, `POWER`); sin extensiones espaciales, como exige el enunciado.
* Distancia horizontal: fórmula de Haversine con radio terrestre medio 6 371 008,8 m, entre la posición de origen y la del hito.
* Distancia en metros: √(horizontal² + (elevación del hito − elevación de origen)²).
* Criterio de la Entrega 1 (M-05): «solo se cargan los anclajes cuyo radio de activación alcanza la posición consultada», es decir, distancia ≤ radio de activación.
* Claves según la Entrega 1: el anclaje se identifica por su hito y su posición (latitud, longitud, altitud sobre el suelo), por lo que un hito puede tener varios; el evento, por su hito, nombre y fecha de inicio.
* No requiere privilegios nuevos: usa los de `HITO` y `ANCLAJE_DE_RA` ya otorgados en el script 06 (la gestión, solo a `ROL_INSTITUCION`).

### Criterios del observatorio (F-08)
Tomados de la Entrega 1 (RC-08, M-08, CRUD-03 y RR-21):
* **Rutas con origen en el territorio.** «Una ruta se distingue por su nombre y por el municipio y estado de origen» (CRUD-03): con un estado o un municipio se usa esa clave. La ruta no tiene parroquia propia; con una parroquia se toma como origen la **primera parada** de la ruta (`COMPONE.orden` mínimo) cuando es un hito de esa parroquia.
* **Incidencia activa.** `INCIDENCIA.estado = 'activa'` (RR-21 exige que no esté vencida salvo prórroga vigente).
* **Elemento afectado.** Hito, vía o tramo de vía (`ELEMENTO_AFECTABLE`). Un hito del territorio se incluye siempre. La vía no tiene parroquia: sus vías y tramos se ubican por municipio (con estado o municipio) y, en cualquier nivel, se incluyen los que recorren las rutas con origen en el territorio.
* **Rutas afectadas.** Las que incluyen el hito afectado (`COMPONE`) o se despliegan sobre la vía afectada, o sobre la vía del tramo afectado (`SE_DESPLIEGA`). En el indicador, solo las de origen en el territorio; en la tabla de incidencias, todas las que ese elemento afecta.
* **Institución custodia.** Solo cuando el elemento afectado es un hito (`CUSTODIA` + `INSTITUCION`).
* **Brechas de oferta.** Categoría sin rutas del territorio («Sin rutas»), o sin hitos ni rutas («Sin hitos ni rutas»). RC-08 menciona también «sin hitos»: una categoría con rutas pero sin hitos se rotula «Sin hitos».
* **Categoría opcional.** Limita los hitos, las rutas y las incidencias a esa categoría; la tabla de brechas compara esa categoría con el territorio completo.

### Criterios de las evaluaciones (F-04)
Tomados de la Entrega 1 (RC-04, M-04, CRUD-04, RR-07, RR-08 y RR-09):
* **La base de datos impone las reglas, no la aplicación.** El trigger `TRG_EVALUACION_RR08_RR09` (script `91_manuel_rr08_rr09.sql`) rechaza con `ORA-20008` la evaluación de quien no completó un recorrido de la ruta ni registró su paso por uno de sus hitos (RR-08), y de quien evalúa un hito sin haber registrado su paso (RR-08).
* **La marca de verificación se deriva (RR-09).** La aplicación no la envía: el trigger la fija en 1 si el visitante completó un recorrido que corresponde al objeto evaluado (la ruta, o un paso por el hito dentro de un recorrido completado) y en 0 si solo hay registro de paso. Aunque alguien intente imponerla, Oracle la sobrescribe.
* **Solo crear y leer (CRUD-04).** No hay pantallas ni sentencias de actualización o borrado; además `ROL_VISITANTE` solo tiene `SELECT` e `INSERT` sobre `EVALUACION`.
* **Identidad del visitante.** La aplicación aún no tiene inicio de sesión (Alonso): el documento se escribe en el formulario, se valida contra `VISITANTE` (clave foránea) y se recuerda en la sesión. Cuando exista el login, bastará leerlo de `session`. En el listado público solo se muestra el primer nombre y la inicial del apellido.
* **Ruta de baja valoración.** Se destaca si el promedio de calificación o de seguridad es inferior a 3 sobre 5 (umbral `UMBRAL_VALORACION_BAJA`, ajustable): es el insumo con el que la institución detecta rutas mal valoradas.
* **Código de reseña.** Correlativo `RES-0001`, `RES-0002`…; la fecha de emisión es la del servidor.

### CRUD-08: cambio de nombre y eliminación con dependientes
Los nombres son parte de la clave primaria de la que cuelgan los demás registros (hitos, rutas, vías) y Oracle no actualiza claves en cascada. Se resuelve así:
* **Eliminar:** la aplicación ya no comprueba nada. Envía el `DELETE` y es el SGBD quien lo rechaza con la clave foránea (ORA-02292) cuando hay dependientes; `errores.py` traduce el error a un mensaje claro.
* **Cambiar el nombre de una categoría** (permitido aunque tenga hitos o rutas): lo hace `PKG_CATEGORIA.RENOMBRAR` (script 04) en una sola transacción: crea la categoría con el nombre nuevo, reasigna `CLASIFICA` (Bloque 1) y `TEMATIZA` (Bloque 2) y elimina la anterior; si algo falla no queda nada a medias. `ROL_ADMINISTRADOR` solo recibe `EXECUTE` sobre el paquete (script 06), no escritura sobre las tablas hijas. La regla de Pablo `validar_acceso_tipo_ruta` admite a `APP_ADMINISTRADOR` precisamente para este caso.
* **Estado, municipio y parroquia:** el nombre forma parte de claves compuestas de los tres bloques, así que solo se renombran los que no tienen dependientes (la aplicación lo explica y la clave foránea lo vuelve a exigir).
Las altas ignoran mayúsculas y tildes para evitar duplicados («Sucre» y «SUCRE»), y no admiten los caracteres `| ~ < > " \`, que otros módulos usan como separadores.

### Tablas: búsqueda, orden por columna y paginado
* Hitos, anclajes cercanos (F-05) y evaluaciones (F-04): en el servidor, con SQL (`ORDER BY` con lista blanca y `OFFSET … FETCH`).
* Las demás tablas (auditoría, categorías, territorio, observatorio, «mis evaluaciones» y las subtablas de la ficha) usan `static/tablas.js`: búsqueda, orden por clic en el encabezado y paginado, activados con el atributo `data-tabla-interactiva`.

## Requisitos
1. Contenedor `oracle-rutas` encendido, con los scripts 01, 04, 05, **05d y 91** (F-04) y 06 ejecutados (el 06 crea también la cuenta `APP_ADMINISTRADOR` de F-08). El 05d va después de los datos de Pablo (`pablo/05_pablo_datos.sql`) y el 91 al final. Orden de una reconstrucción completa: `run_all.sql` (que carga los scripts 01 a 05 de los tres integrantes), luego `manuel/05d_manuel_recorridos_evaluaciones.sql` y `manuel/91_manuel_rr08_rr09.sql`, después los tres scripts 06 como `SYSTEM` y, por último, los scripts de prueba 07, 08 y 10.
2. Python 3.11 o superior.

## Ejecución (Windows PowerShell)
```
cd C:\Proyectos\RutasVenezuela\app\manuel
python -m venv .venv
.venv\Scripts\Activate.ps1
pip install -r requirements.txt
python run_manuel.py
```
Abrir http://127.0.0.1:5000. Para detener el servidor: Ctrl + C.

## Configuración (variables de entorno, opcionales)
`RUTAS_DSN` (por defecto `localhost:1521/FREEPDB1`), `RUTAS_ESQUEMA` (`rutas`), `RUTAS_CLAVE_APP` (`Rutas_App_2026`), `RUTAS_SECRET_KEY`.

## Diseño y decisiones
- **Seguridad por capas.** Cada actor entra con su propia cuenta de Oracle (APP_VISITANTE, APP_INSTITUCION, APP_ENTE y APP_ADMINISTRADOR). La aplicación oculta lo que el rol no puede hacer, pero quien impide la operación es Oracle (script 06). Si la aplicación tuviera un error, la base sigue protegida.
- **Sin inyección SQL.** Todo valor del usuario va como variable enlazada; las columnas de orden salen de una lista blanca.
- **Reglas en la base.** RR-01 a RR-07 (CHECK), RR-02 y RR-33 (PKG_HITO y triggers). La aplicación solo traduce el mensaje de Oracle a lenguaje claro.
- **Advertencia geográfica (solo aplicación).** RR-01 en la base valida el rango mundial de coordenadas. La aplicación además avisa, sin bloquear, cuando un punto cae fuera del rectángulo aproximado de Venezuela (`config.BBOX_VENEZUELA`, a verificar con fuente oficial) y sugiere signo omitido o latitud/longitud invertidas. El rectángulo no es el territorio: es una ayuda contra errores de digitación, no una regla de negocio.
- **CSRF.** Todo formulario POST lleva un token de sesión.
- **Degradación.** La sección «Rutas que lo incluyen» se activa sola cuando existan las tablas del Bloque 2 (`RUTA`, `COMPONE`) con permiso para el rol.
- **Búsqueda sin tildes.** Usa `TRANSLATE(UPPER(col))`, lo que impide aprovechar el índice `IX_HITO_NOMBRE_UP`; con el volumen del proyecto no afecta, con millones de hitos habría que usar una columna normalizada indexada.

## Integración con la aplicación base (Alonso)
1. Registrar el Blueprint: `app.register_blueprint(bloque1.bp, url_prefix="/bloque1")` (ya hecho en `app/run_app.py`). El inicio de sesión vive en `app/acceso.py` (`/acceso/entrar`, `/acceso/salir`) y las cuentas de demostración en `db/manuel/92_manuel_cuentas_aplicacion.sql` (usuario por actor; clave `RutasDemo2026`; hash PBKDF2 en `cuenta_aplicacion`).
2. El actor sale **solo de la sesión autenticada**: el inicio de sesión escribe `session["id_cuenta"]` y `session["rol"]` (`visitante`, `institucion`, `ente` o `administrador`) a partir de la cuenta verificada en `cuenta_aplicacion`; nunca de un formulario. Sin sesión, toda ruta del bloque responde 401; `comercio` y `guia` reciben 403 porque no tienen privilegios en este bloque (script 06). Ya no existe el selector «Actor» ni la ruta `/rol`.
   Identidad en las evaluaciones: el documento del visitante sale de la sesión (`tipo_documento` y `numero_documento`, guardados al iniciar sesión), nunca de un formulario ni de la dirección; así nadie puede publicar ni consultar evaluaciones a nombre de otra persona.
3. `config.py` y `bloque1/db.py` asumen que `config` está en la raíz del programa. En la aplicación integrada es `app/config.py` (debe incluir `administrador` y `BBOX_VENEZUELA`).
4. Dependencia de Pablo: las columnas de `RUTA` (`nombre_ruta`, `duracion_estimada`, `nivel_dificultad`) y de `COMPONE` (`id_punto_de_ruta`, `orden`) tal como figuran en el esquema relacional; y que los roles reciban `SELECT` sobre ellas.

## Pruebas
`python3 -I tests/prueba_integracion_app.py` (no necesita Oracle): arranca los tres bloques juntos con la configuración compartida y comprueba que `crear_app()` devuelve la aplicación, que todo `url_for` de las plantillas existe, que la configuración define lo que usan los bloques y coincide con los actores del DDL de Alonso, que sin sesión responde 401, que cada actor puede dibujar las páginas y que no hay selector de rol.
`python tests/prueba_f01.py` (no necesita Oracle): rutas, permisos por rol, CSRF, listas blancas, mensajes de error, firma de `PKG_HITO`, validación de entradas y contraste numérico de la fórmula de distancia (F-05), y permisos, validaciones y borrado sin dependientes (F-08), y lectura, publicación, paginación, orden y permisos de las evaluaciones (F-04).
`10_manuel_f04_evaluaciones.sql` (en Oracle): comprueba el trigger de RR-08/RR-09, los promedios del reporte y los privilegios por rol.
`python tests/prueba_f04_sql.py` (no necesita Oracle): ejecuta, en SQLite, las consultas reales de `FN_RESPALDO_EVALUACION` (script 91) sobre los datos reales de los scripts 05b, 05d y el 05 de Pablo (los lee del repositorio), y comprueba RR-08 y RR-09 para las 42 evaluaciones de hitos y las 15 de rutas, el contrato de puntos de ruta y elementos afectables que exige el script de Pablo, y los promedios del reporte.
`python tests/prueba_f08_sql.py` (no necesita Oracle; requiere `sqlglot`): ejecuta las consultas del observatorio, traducidas a SQLite, sobre un escenario armado a mano y contrasta cada resultado con valores calculados de forma independiente.
`python tests/generar_09_f08.py`: regenera `db/manuel/09_manuel_f08_observatorio.sql` (datos de demostración y verificación en Oracle) a partir de las mismas consultas de la aplicación.
