-- =====================================================================
-- RutasVenezuela · Segunda Entrega · Sistemas de Bases de Datos (UCAB)
-- Script 06 · Seguridad lógica del Bloque 1 «Territorio, lugares y realidad aumentada»
-- Autoría: Manuel Enrique De Ponte
-- Gestor: Oracle Database Free (23ai) · Esquema de trabajo: RUTAS
--
-- Quién lo ejecuta: el ADMINISTRADOR de la base (usuario SYSTEM) conectado a FREEPDB1,
--   porque crear roles y cuentas exige privilegios que el esquema RUTAS no tiene.
--   Ejemplo (desde la terminal, con el contenedor oracle-rutas):
--     docker exec -e NLS_LANG=.AL32UTF8 oracle-rutas sqlplus -s system/<clave_admin>@//localhost:1521/FREEPDB1 "@/tmp/06.sql"
-- Cuándo: DESPUÉS de los scripts 01, 04 y 05 (los objetos deben existir). Re-ejecutable.
--
-- Diseño (principio de mínimo privilegio):
--   Rol ROL_VISITANTE      consulta los datos públicos del Bloque 1 y no modifica nada.
--   Rol ROL_INSTITUCION    gestiona el patrimonio: eventos, anclajes de realidad aumentada,
--                          custodia, estado operativo y coordenadas del hito, y las
--                          operaciones del paquete PKG_HITO (alta, baja, horarios, categorías).
--   Rol ROL_ENTE_TURISMO   consulta todo el Bloque 1 (incluida la custodia y la auditoría),
--                          sin modificar nada.
--   Rol ROL_ADMINISTRADOR  F-08 / CRUD-08: mantiene el territorio (estado, municipio, parroquia) y las
--                          categorías, y consulta el observatorio territorial (RC-08). Consulta todo el
--                          Bloque 1, pero no gestiona hitos, eventos ni anclajes: eso es de la institución.
--   Cuentas APP_*          las usa la aplicación web según el actor que inició sesión.
--                          Una cuenta sin privilegio sobre un objeto no puede tocarlo, aunque
--                          la aplicación tuviera un error: la base se protege sola.
--
--   Por qué el libre acceso y las categorías no se modifican con UPDATE/DELETE directo:
--   RR-02 y RR-33 se cumplen al operar por PKG_HITO (que corre con los derechos del dueño
--   del esquema). Por eso ROL_INSTITUCION recibe EXECUTE sobre el paquete y NO recibe
--   UPDATE sobre la columna libre_acceso ni DELETE sobre horarios y categorías.
--
-- Convención con el resto del equipo: los roles se crean con IF NOT EXISTS, de modo que
--   Pablo y Alonso puedan otorgar a los mismos roles los privilegios de sus objetos.
-- La clave de las cuentas es una clave de DEMOSTRACIÓN local; cámbiela antes de usarla
--   en otro ambiente (variable CLAVE_DEMO).
-- =====================================================================

SET DEFINE ON
DEFINE clave_demo = Rutas_App_2026
SET ECHO OFF
SET FEEDBACK ON

-- ---------- 1. Roles ----------
CREATE ROLE IF NOT EXISTS rol_visitante;
CREATE ROLE IF NOT EXISTS rol_institucion;
CREATE ROLE IF NOT EXISTS rol_ente_turismo;
CREATE ROLE IF NOT EXISTS rol_administrador;

-- ---------- 2. Privilegio de sistema ----------
GRANT CREATE SESSION TO rol_visitante, rol_institucion, rol_ente_turismo, rol_administrador;

-- ---------- 3. Privilegios de objeto: consulta (los tres roles) ----------
GRANT SELECT ON rutas.estado              TO rol_visitante, rol_institucion, rol_ente_turismo;
GRANT SELECT ON rutas.municipio           TO rol_visitante, rol_institucion, rol_ente_turismo;
GRANT SELECT ON rutas.parroquia           TO rol_visitante, rol_institucion, rol_ente_turismo;
GRANT SELECT ON rutas.categoria           TO rol_visitante, rol_institucion, rol_ente_turismo;
GRANT SELECT ON rutas.hito                TO rol_visitante, rol_institucion, rol_ente_turismo;
GRANT SELECT ON rutas.hito_horario_visita TO rol_visitante, rol_institucion, rol_ente_turismo;
GRANT SELECT ON rutas.clasifica           TO rol_visitante, rol_institucion, rol_ente_turismo;
GRANT SELECT ON rutas.evento              TO rol_visitante, rol_institucion, rol_ente_turismo;
GRANT SELECT ON rutas.anclaje_de_ra       TO rol_visitante, rol_institucion, rol_ente_turismo;
GRANT SELECT ON rutas.evaluacion          TO rol_visitante, rol_institucion, rol_ente_turismo;

-- El administrador consulta el Bloque 1 completo (no modifica hitos, eventos ni anclajes).
GRANT SELECT ON rutas.estado              TO rol_administrador;
GRANT SELECT ON rutas.municipio           TO rol_administrador;
GRANT SELECT ON rutas.parroquia           TO rol_administrador;
GRANT SELECT ON rutas.categoria           TO rol_administrador;
GRANT SELECT ON rutas.hito                TO rol_administrador;
GRANT SELECT ON rutas.hito_horario_visita TO rol_administrador;
GRANT SELECT ON rutas.clasifica           TO rol_administrador;
GRANT SELECT ON rutas.evento              TO rol_administrador;
GRANT SELECT ON rutas.anclaje_de_ra       TO rol_administrador;
GRANT SELECT ON rutas.evaluacion          TO rol_administrador;

-- El visitante escribe sus propias evaluaciones (la validación de que el visitante
-- exista la hace la clave foránea hacia VISITANTE, creada en el script 90).
GRANT INSERT ON rutas.evaluacion          TO rol_visitante;

-- Catálogo público de territorio y hitos para comercio y guía (solo lectura). Las pantallas de rutas
-- del Bloque 2 (filtros por estado y municipio, hitos y categorías de cada ruta) leen estas tablas, y
-- sin este permiso un comercio o un guía que entra al Bloque 2 recibe un error de permisos.
-- Estos dos roles los define y completa el script 06 de Alonso/Pablo; aquí solo se aseguran (CREATE
-- ... IF NOT EXISTS) para que este script pueda ejecutarse primero, como fija el orden del equipo.
CREATE ROLE IF NOT EXISTS rol_comercio;
CREATE ROLE IF NOT EXISTS rol_guia;
GRANT SELECT ON rutas.estado              TO rol_comercio, rol_guia;
GRANT SELECT ON rutas.municipio           TO rol_comercio, rol_guia;
GRANT SELECT ON rutas.parroquia           TO rol_comercio, rol_guia;
GRANT SELECT ON rutas.categoria           TO rol_comercio, rol_guia;
GRANT SELECT ON rutas.hito                TO rol_comercio, rol_guia;
GRANT SELECT ON rutas.hito_horario_visita TO rol_comercio, rol_guia;
GRANT SELECT ON rutas.clasifica           TO rol_comercio, rol_guia;

-- ---------- 4. Privilegios de objeto: custodia y auditoría ----------
GRANT SELECT ON rutas.custodia            TO rol_institucion, rol_ente_turismo, rol_administrador;
GRANT SELECT ON rutas.v_b1_violaciones    TO rol_institucion, rol_ente_turismo, rol_administrador;

-- ---------- 5. Privilegios de objeto: gestión patrimonial (solo ROL_INSTITUCION) ----------
GRANT EXECUTE ON rutas.pkg_hito           TO rol_institucion;
GRANT INSERT, UPDATE, DELETE ON rutas.evento        TO rol_institucion;
GRANT INSERT, UPDATE, DELETE ON rutas.anclaje_de_ra TO rol_institucion;
GRANT INSERT, DELETE         ON rutas.custodia      TO rol_institucion;
-- Solo estas columnas del hito se pueden cambiar con UPDATE directo:
GRANT UPDATE (estado_operativo, latitud, longitud, elevacion) ON rutas.hito TO rol_institucion;

-- ---------- 5b. Administrador de la plataforma (CRUD-08) ----------
-- Mantiene el territorio y las categorías. El borrado de un registro con dependientes lo rechaza la
-- clave foránea (ORA-02292); la aplicación además lo comprueba antes para explicarlo.
GRANT INSERT, UPDATE, DELETE ON rutas.estado     TO rol_administrador;
GRANT INSERT, UPDATE, DELETE ON rutas.municipio  TO rol_administrador;
GRANT INSERT, UPDATE, DELETE ON rutas.parroquia  TO rol_administrador;
GRANT INSERT, UPDATE, DELETE ON rutas.categoria  TO rol_administrador;
-- Cambiar el nombre de una categoría que ya tiene hitos o rutas solo es posible con este paquete (una transacción).
GRANT EXECUTE ON rutas.pkg_categoria TO rol_administrador;

-- El observatorio (RC-08) cruza el Bloque 1 con rutas, vías, tramos e incidencias (Bloque 2) y con la
-- institución que custodia cada hito (Bloque 3). Solo lectura. Estas tablas son de Pablo y de Alonso:
-- cuando ellos agreguen rol_administrador a sus propios GRANT SELECT, estas líneas pueden retirarse.
GRANT SELECT ON rutas.ruta                TO rol_administrador;
GRANT SELECT ON rutas.compone             TO rol_administrador;
GRANT SELECT ON rutas.tematiza            TO rol_administrador;
GRANT SELECT ON rutas.se_despliega        TO rol_administrador;
GRANT SELECT ON rutas.via                 TO rol_administrador;
GRANT SELECT ON rutas.tramo_de_via        TO rol_administrador;
GRANT SELECT ON rutas.incidencia          TO rol_administrador;
GRANT SELECT ON rutas.elemento_afectable  TO rol_administrador;
GRANT SELECT ON rutas.punto_de_ruta       TO rol_administrador;
GRANT SELECT ON rutas.institucion         TO rol_administrador;

-- ---------- 6. Cuentas de la aplicación ----------
DROP USER IF EXISTS app_visitante     CASCADE;
DROP USER IF EXISTS app_institucion   CASCADE;
DROP USER IF EXISTS app_ente          CASCADE;
DROP USER IF EXISTS app_administrador CASCADE;

CREATE USER app_visitante     IDENTIFIED BY "&clave_demo";
CREATE USER app_institucion   IDENTIFIED BY "&clave_demo";
CREATE USER app_ente          IDENTIFIED BY "&clave_demo";
CREATE USER app_administrador IDENTIFIED BY "&clave_demo";

GRANT rol_visitante      TO app_visitante;
GRANT rol_institucion    TO app_institucion;
GRANT rol_ente_turismo   TO app_ente;
GRANT rol_administrador  TO app_administrador;

-- ---------- 7. Resumen de lo otorgado ----------
COLUMN rol        FORMAT A20
COLUMN cuenta     FORMAT A20
COLUMN privilegios FORMAT 999
SET LINESIZE 100
SET PAGESIZE 50

PROMPT
PROMPT === Cuentas y el rol que tiene cada una ===
SELECT grantee AS cuenta, granted_role AS rol
  FROM dba_role_privs
 WHERE grantee IN ('APP_VISITANTE','APP_INSTITUCION','APP_ENTE','APP_ADMINISTRADOR')
 ORDER BY grantee;

PROMPT
PROMPT === Privilegios de objeto otorgados por rol (esquema RUTAS) ===
SELECT grantee AS rol, COUNT(*) AS privilegios
  FROM dba_tab_privs
 WHERE owner = 'RUTAS' AND grantee IN ('ROL_VISITANTE','ROL_INSTITUCION','ROL_ENTE_TURISMO','ROL_ADMINISTRADOR')
 GROUP BY grantee
 ORDER BY grantee;
