# RutasVenezuela · Plataforma de Rutas Turísticas y Culturales de Venezuela

**Sistemas de Bases de Datos (INFO-02012) · UCAB · Segunda entrega del proyecto**
**Integrantes:** Alonso Acosta · Manuel De Ponte · Pablo Morillo

> Plataforma digital orientada a la gestión turística inteligente, la movilidad urbana y la interacción patrimonial mediante realidad aumentada. El sistema articula hitos, rutas fijas o dinámicas, paradas de transporte y división político-territorial con la experiencia de los visitantes, permitiendo la adquisición de credenciales digitales, reservas y experiencias promocionales con comercios, aliados y guías acreditados, así como el registro de recorridos y evaluaciones verificadas. Asimismo, integra módulos de supervisión institucional y reporte de incidencias sobre la infraestructura y los espacios del territorio para respaldar una operación segura, accesible y coordinada.

<img width="150" height="150" alt="image" src="https://github.com/user-attachments/assets/8298cdf4-2174-44a8-ae33-f2fb20b2fbe1" /> <img width="150" height="150" alt="image" src="https://github.com/user-attachments/assets/2ee7eea8-76df-43a6-a8ff-e1e4b78bdafd" /> <img width="300" height="150" alt="image" src="https://github.com/user-attachments/assets/ad5a89b3-0898-4252-bc75-947340b314a0" />

---

## 1. Ambiente de desarrollo y gestor de base de datos (único para los tres integrantes)

| Componente | Elección |
|---|---|
| Sistema gestor de base de datos relacional | **Oracle Database Free 23ai** (imagen Docker `gvenzl/oracle-free:23-slim`), servicio `FREEPDB1`, esquema único `RUTAS` |
| Lenguaje de la base de datos | SQL y **PL/SQL** (paquetes, triggers, funciones, vistas) |
| Aplicación | **Web** integrada, en **Python 3.10 o superior** con **Flask** y el controlador `oracledb` |
| Sistema operativo de desarrollo | Windows 10/11 con PowerShell y Docker Desktop |

Las convenciones compartidas entre bloques (nombres, tipos, orden de ejecución, códigos de error) están en [`db/00_CONVENCIONES_EQUIPO.md`](db/00_CONVENCIONES_EQUIPO.md).

## 2. Requisitos previos

1. **Docker Desktop** instalado y en ejecución.
2. **Python 3.10 o superior** (`python --version`).
3. **PowerShell** (incluido en Windows).
4. Conexión a internet la primera vez (descarga de la imagen de Oracle, unos 2 GB, y de las dependencias de Python).

## 3. Despliegue paso a paso

### Paso 1. Obtener el código
Descargue el repositorio (**Code → Download ZIP**) y extráigalo, o clónelo con `git clone`. Abra PowerShell en la carpeta que contiene `app` y `db`.

### Paso 2. Instalar la base de datos (un solo comando)
```powershell
powershell -ExecutionPolicy Bypass -File .\db\manuel\93_manuel_instalar_entorno.ps1
```
El instalador pide tres claves por teclado (nunca quedan escritas en el repositorio):

| Clave solicitada | Qué es | Valor recomendado para la corrección |
|---|---|---|
| SYSTEM | Administrador de Oracle | la que desee (por ejemplo `Rutas2026Admin`) |
| RUTAS | Dueño del esquema | la que desee (por ejemplo `Rutas2026`) |
| Cuentas `APP_*` | Cuentas Oracle de cada actor | **Enter** (usa `Rutas_App_2026`, la que la aplicación espera por defecto) |

Qué hace, en 8 pasos: (1) verifica Docker; (2) crea o reutiliza el contenedor `oracle-rutas`; (3) espera a Oracle y crea el usuario `RUTAS`; (4) copia `db/` al contenedor; (5) ejecuta `run_all.sql` como `RUTAS` (**DROP/CREATE** de las 50 tablas, claves foráneas cruzadas con **ALTER**, PL/SQL y **INSERT** de datos de prueba); (6) ejecuta los tres scripts `06_*_seguridad.sql` como `SYSTEM` (roles, cuentas y privilegios); (7) crea las cuentas de inicio de sesión de la aplicación (script 92); (8) verifica y muestra el resumen.

Resultado esperado al final: *Violaciones de integridad Bloque 1 y 2 = 0*, *Cuentas de aplicación = 12*, *Cuentas Oracle APP_\* = 7*, *Tablas del esquema RUTAS = 50*, *Objetos INVALIDOS = 0* y el mensaje «Sin mensajes ORA-/SP2-/PLS- en toda la instalación».

Opciones: `-Contenedor <nombre>` y `-Puerto <n>` (por ejemplo `-Contenedor oracle-rutas-prueba -Puerto 1522` si el 1521 está ocupado). El instalador es **re-ejecutable**: reconstruye el esquema desde cero.

> Si Oracle tarda en iniciar, el instalador espera hasta 5 minutos. Si el contenedor lleva muchas horas encendido y el instalador no avanza del paso 3, ejecute `docker restart oracle-rutas` y repita el comando.

### Paso 3. Instalar las dependencias y arrancar la aplicación
El instalador imprime al final los comandos exactos. En resumen:
```powershell
cd app
python -m pip install -r requirements.txt
$env:RUTAS_SECRET_KEY = "una-clave-secreta-cualquiera-de-32-caracteres-o-mas"
$env:RUTAS_DSN = "localhost:1521/FREEPDB1"      # use 1522 si instaló con -Puerto 1522
python run_app.py
```
Abra **http://127.0.0.1:5002/**. Para detener la aplicación: `Ctrl + C`.

Variables opcionales: `RUTAS_CLAVE_APP` (clave de las cuentas `APP_*`, si no se usó la de demostración) y `RUTAS_ESQUEMA` (por defecto `rutas`).

### Paso 4. Iniciar sesión
Todas las cuentas de demostración usan la clave **`RutasDemo2026`**:

| Actor | Usuario de ejemplo | Cuenta Oracle que usa |
|---|---|---|
| Visitante | `valeria.perez`, `sebastian.rodriguez`, `claire.laurent` | `APP_VISITANTE` |
| Institución patrimonial | `ipc.institucion`, `fundacion.merida`, `cotur.caracas` | `APP_INSTITUCION` |
| Ente público de turismo | `ente.turismo` | `APP_ENTE` |
| Administrador de la plataforma | `admin.plataforma` | `APP_ADMINISTRADOR` |
| Comercio o aliado | `cafe.colonial`, `cacao.tradicion` | `APP_COMERCIO` |
| Guía o baquiano | `guia.g0231`, `guia.g0145` | `APP_GUIA` |

Cada actor se conecta a Oracle con **su propia cuenta**: la aplicación oculta lo que el rol no puede hacer, pero quien lo impide es el SGBD.

## 4. Estructura del repositorio

```
db/                       Scripts de base de datos (Oracle)
  00_CONVENCIONES_EQUIPO.md   Convenciones compartidas
  run_all.sql                 Script maestro: DDL → FK cruzadas → PL/SQL → datos
  manuel/  pablo/  alonso/    Un directorio por integrante (ver sección 5)
app/                      Aplicación web integrada (Flask)
  run_app.py                  Punto de entrada (puerto 5002)
  acceso.py, config.py, templates/   Inicio de sesión, configuración y portada
  manuel/bloque1  pablo/bloque2  alonso/bloque3   Un módulo por integrante
```

Numeración de los scripts de cada integrante: `01/02/03` DDL · `04` PL/SQL · `05*` datos de prueba · `06` seguridad (roles, cuentas, privilegios) · `07` pruebas de integridad · `08` pruebas de seguridad · `90` claves foráneas cruzadas (ALTER) · `91-93` complementos.

## 5. Autoría por integrante

La autoría también consta en el encabezado de cada script y de cada módulo.

### Manuel Enrique De Ponte · Bloque 1 «Territorio y lugares patrimoniales» (F-01, F-04, F-05, F-08)
* **Tablas (12):** `estado`, `municipio`, `parroquia`, `categoria`, `objeto_evaluable`, `hito`, `hito_horario_visita`, `clasifica`, `evento`, `anclaje_de_ra`, `evaluacion`, `custodia`. Script `db/manuel/01_manuel_bloque1_ddl.sql` y `90_manuel_fk_cruzadas.sql`.
* **PL/SQL** (`04_manuel_plsql.sql`, `91_manuel_rr08_rr09.sql`): paquetes `PKG_HITO` (registro, modificación y baja de hitos) y `PKG_CATEGORIA` (cambio de nombre de una categoría con dependientes en una sola transacción); triggers `TRG_HORARIO_HITO_RR02`, `TRG_HITO_LIBRE_RR02`, `TRG_CLASIFICA_RR33` y el trigger de evaluaciones (RR-08 y RR-09, que deriva la marca de verificación); vista de auditoría `V_B1_VIOLACIONES`.
* **Seguridad** (`06_manuel_seguridad.sql`): roles `ROL_VISITANTE`, `ROL_INSTITUCION`, `ROL_ENTE_TURISMO`, `ROL_ADMINISTRADOR`, `ROL_COMERCIO`, `ROL_GUIA`, sus cuentas `APP_*` y los privilegios sobre los objetos del Bloque 1.
* **Datos de prueba:** `05_manuel_datos.sql`, `05b_manuel_datos_ampliacion.sql`, `05d_manuel_recorridos_evaluaciones.sql`, `09_manuel_f08_observatorio.sql`. **Cuentas y entorno:** `92_manuel_cuentas_aplicacion.sql`, `93_manuel_instalar_entorno.ps1`.
* **Reportes (nativos, integrados en la aplicación web; imprimibles y con exportación CSV donde aplica):** RC-01 ficha integral del hito, RC-04 evaluaciones y calidad de una ruta, RC-05 visor de realidad aumentada y RC-08 observatorio territorial.
* **Aplicación:** `app/manuel/bloque1` y `app/acceso.py`/portada. Documentación: `app/manuel/README_APP.md`.

### Pablo Morillo · Bloque 2 «Rutas, vías y transporte» (F-02, F-06, F-09)
* **Tablas (21):** `elemento_afectable`, `punto_de_ruta`, `ruta`, `ruta_fija`, `ruta_dinamica`, `ruta_din_pref_transporte`, `tematiza`, `compone`, `acompana`, `recorrido_realizado`, `pasa_por`, `via`, `se_despliega`, `via_modo_recorrido`, `tramo_de_via`, `parada_de_transporte`, `parada_equipamiento`, `conecta`, `cercana_a`, `incidencia`, `incidencia_prorroga`. Scripts `db/pablo/02_pablo_bloque2_ddl.sql` y `90_pablo_fk_cruzadas.sql`.
* **PL/SQL** (`04_pablo_plsql.sql`): paquetes `PKG_B2_INTEGRIDAD`, `PKG_B2_RUTAS`, `PKG_B2_INFRAESTRUCTURA` y `PKG_B2_GESTION_INCIDENCIAS`; triggers de las reglas RR-11, RR-15, RR-16, RR-18, RR-19, RR-35, RR-38, RR-39 y RR-40 y de segmentación fija/dinámica; vista `V_B2_VIOLACIONES`.
* **Seguridad:** `06_pablo_seguridad.sql`. **Pruebas:** `07_pablo_pruebas.sql`, `08_pablo_pruebas_seguridad.sql`. **Datos:** `05_pablo_datos.sql`, `05_pablo_puntos_hito.sql`. **Maestro:** `run_all.sql`.
* **Reportes (nativos):** RC-02 rutas por categoría y territorio, RC-06 paradas y transbordos, RC-09 viabilidad y alertas de una ruta.
* **Aplicación:** `app/pablo/bloque2`. Documentación: `app/pablo/README_APP.md`.

### Alonso Acosta · Bloque 3 «Actores y economía local» (F-03, F-07, F-10)
* **Tablas (17):** `objeto_reservable`, `validador`, `reportante`, `institucion`, `funcionario_publico`, `comercio_o_aliado`, `comercio_horario_comercial`, `opera_cerca`, `visitante`, `visitante_accesibilidad`, `guia_o_baquiano`, `guia_especialidad`, `guia_idioma`, `experiencia_promocional`, `incluye`, `credencial_digital`, `cuenta_aplicacion`. Scripts `db/alonso/03_alonso_bloque3_ddl.sql` y `90_alonso_fk_cruzadas.sql`.
* **PL/SQL** (`04_alonso_plsql.sql`): paquetes `PKG_B3_INTEGRIDAD` (validaciones, canje controlado de credenciales y actualización del perfil del guía) y `PKG_B3_CRUD03` (registro de comercios, guías y visitantes); triggers de comercios, guías, visitantes, experiencias, credenciales y de las reglas de categoría (reportante, validador y objeto reservable).
* **Seguridad:** `06_alonso_seguridad.sql`. **Pruebas:** `07_alonso_pruebas.sql`, `08_alonso_pruebas_seguridad.sql`. **Datos:** `05_alonso_datos.sql`, `05c_alonso_promociones.sql`, `05d_alonso_datos_listados.sql`.
* **Reportes (nativos):** RC-03 servicios a lo largo de una ruta, RC-07 credenciales y promociones vigentes y RC-10 itinerario personalizado.
* **Aplicación:** `app/alonso/bloque3`.

## 6. Cómo se cumplen los lineamientos de la segunda entrega

| Lineamiento | Dónde se cumple |
|---|---|
| Aplicación web | Flask, `app/run_app.py` |
| Scripts completos: DROP, CREATE, INSERT y ALTER | Cada DDL empieza con `DROP TABLE IF EXISTS … CASCADE CONSTRAINTS`; `90_*_fk_cruzadas.sql` usa `ALTER TABLE`; `05*` son `INSERT`/`MERGE` |
| Integridad implícita y explícita en el SGBD | `PRIMARY KEY`, `UNIQUE`, `FOREIGN KEY`, `CHECK` en el DDL; reglas explícitas en PL/SQL (scripts 04) |
| PL/SQL: restricciones, triggers, procedimientos y funciones | Sección 5, por integrante |
| Datos de prueba en cada entidad | Scripts `05*`; las 50 tablas se cargan con `run_all.sql` |
| Reportes | Nativos en la aplicación web (sección 5, por integrante) |
| Seguridad lógica: roles, cuentas y privilegios | Scripts `06_*_seguridad.sql`: 6 roles, 7 cuentas Oracle (6 de actor más `APP_AUTENTICACION`, que solo verifica las claves del inicio de sesión) y privilegios sobre objetos |
| Tablas con paginado, ordenamiento por columnas y búsqueda | Listados principales: en el servidor con SQL. Demás tablas: componente de tabla en el navegador (`tablas.js`, `bloque2.js`) |
| Corrección en una sola computadora | La instalación completa se automatiza con un comando (Paso 2) |

## 7. Pruebas

Con la base instalada (desde la raíz del repositorio, ajustando el nombre del contenedor si no es `oracle-rutas`):

```powershell
# Pruebas SQL de integridad y de seguridad por integrante
docker exec -w /tmp/db_inst -e NLS_LANG=.AL32UTF8 oracle-rutas sqlplus -s rutas/<clave RUTAS>@//localhost:1521/FREEPDB1 "@manuel/07_manuel_pruebas.sql"
docker exec -w /tmp/db_inst -e NLS_LANG=.AL32UTF8 oracle-rutas sqlplus -s rutas/<clave RUTAS>@//localhost:1521/FREEPDB1 "@manuel/08_manuel_pruebas_seguridad.sql"
# (ídem con pablo/07, pablo/08, alonso/07 y alonso/08)

# Recorrido de la aplicación con inicio de sesión real de cada actor y barrido de las pantallas de los tres bloques
cd app
python manuel\tests\prueba_recorrido_real.py
```

Pruebas de la aplicación que no necesitan Oracle: `app/manuel/tests/prueba_f01.py`, `app/manuel/tests/prueba_integracion_app.py`, `app/pablo/tests/f0*_prueba.py` y `app/alonso/tests/*.py`.
