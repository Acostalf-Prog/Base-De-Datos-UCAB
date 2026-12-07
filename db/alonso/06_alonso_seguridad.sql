-- =====================================================================
-- RutasVenezuela · Segunda Entrega · Sistemas de Bases de Datos (UCAB)
-- Script 06 · Seguridad lógica (roles, privilegios y cuentas) del Bloque 3
-- Autoría: Alonso Enrique Acosta Vera--
-- =====================================================================

DEFINE CLAVE_DEMO = "Rutas_App_2026"

-- ---------- 1. Roles compartidos y roles propios del Bloque 3 ----------
CREATE ROLE IF NOT EXISTS rol_visitante;
CREATE ROLE IF NOT EXISTS rol_institucion;
CREATE ROLE IF NOT EXISTS rol_ente_turismo;
CREATE ROLE IF NOT EXISTS rol_comercio;
CREATE ROLE IF NOT EXISTS rol_guia;
CREATE ROLE IF NOT EXISTS rol_autenticacion;

-- ---------- 2. Privilegios sobre tablas del esquema RUTAS (Bloque 3) ----------

-- A) ROL_VISITANTE:
--    Consulta catálogos públicos (instituciones, comercios, horarios, guías, experiencias)
--    Gestiona su propio perfil (visitante, visitante_accesibilidad) y adquiere/consulta credenciales (sin DELETE)
GRANT SELECT ON rutas.institucion                TO rol_visitante;
GRANT SELECT ON rutas.funcionario_publico        TO rol_visitante;
GRANT SELECT ON rutas.comercio_o_aliado          TO rol_visitante;
GRANT SELECT ON rutas.comercio_horario_comercial TO rol_visitante;
GRANT SELECT ON rutas.opera_cerca                TO rol_visitante;
GRANT SELECT ON rutas.guia_o_baquiano            TO rol_visitante;
GRANT SELECT ON rutas.guia_especialidad          TO rol_visitante;
GRANT SELECT ON rutas.guia_idioma                TO rol_visitante;
GRANT SELECT ON rutas.experiencia_promocional    TO rol_visitante;
GRANT SELECT ON rutas.incluye                    TO rol_visitante;

GRANT SELECT, INSERT, UPDATE, DELETE ON rutas.visitante               TO rol_visitante;
GRANT SELECT, INSERT, UPDATE, DELETE ON rutas.visitante_accesibilidad TO rol_visitante;
GRANT SELECT, INSERT ON rutas.reportante                              TO rol_visitante;

-- Credenciales: solo lectura e inserción directa; actualización/canje vía procedimiento
GRANT SELECT, INSERT ON rutas.credencial_digital TO rol_visitante;
GRANT EXECUTE ON rutas.pkg_b3_integridad         TO rol_visitante;

-- B) ROL_INSTITUCION:
--    Gestiona instituciones y funcionarios públicos (CRUD-03) y consulta actores
GRANT SELECT, INSERT, UPDATE, DELETE ON rutas.institucion         TO rol_institucion;
GRANT SELECT, INSERT, UPDATE, DELETE ON rutas.funcionario_publico TO rol_institucion;
GRANT SELECT, INSERT ON rutas.reportante                          TO rol_institucion;
GRANT SELECT ON rutas.comercio_o_aliado                           TO rol_institucion;
GRANT SELECT ON rutas.opera_cerca                                 TO rol_institucion;
GRANT SELECT ON rutas.guia_o_baquiano                             TO rol_institucion;
GRANT SELECT ON rutas.visitante                                   TO rol_institucion;
GRANT EXECUTE ON rutas.pkg_b3_integridad                          TO rol_institucion;

-- C) ROL_ENTE_TURISMO:
--    Consulta integral de oferta comercial, guías, experiencias y credenciales
GRANT SELECT ON rutas.institucion                TO rol_ente_turismo;
GRANT SELECT ON rutas.funcionario_publico        TO rol_ente_turismo;
GRANT SELECT ON rutas.comercio_o_aliado          TO rol_ente_turismo;
GRANT SELECT ON rutas.comercio_horario_comercial TO rol_ente_turismo;
GRANT SELECT ON rutas.opera_cerca                TO rol_ente_turismo;
GRANT SELECT ON rutas.guia_o_baquiano            TO rol_ente_turismo;
GRANT SELECT ON rutas.guia_especialidad          TO rol_ente_turismo;
GRANT SELECT ON rutas.guia_idioma                TO rol_ente_turismo;
GRANT SELECT ON rutas.experiencia_promocional    TO rol_ente_turismo;
GRANT SELECT ON rutas.incluye                    TO rol_ente_turismo;
GRANT SELECT ON rutas.credencial_digital         TO rol_ente_turismo;
GRANT SELECT ON rutas.visitante                  TO rol_ente_turismo;
GRANT EXECUTE ON rutas.pkg_b3_integridad         TO rol_ente_turismo;

-- D) ROL_COMERCIO:
--    Gestiona su registro comercial, horarios, cercanía y experiencias promocionales (CRUD-03, CRUD-07)
--    Valida/canjea credenciales exclusivamente mediante pkg_b3_integridad.pr_gestionar_credencial
GRANT SELECT, INSERT, UPDATE, DELETE ON rutas.comercio_o_aliado          TO rol_comercio;
GRANT SELECT, INSERT, UPDATE, DELETE ON rutas.comercio_horario_comercial TO rol_comercio;
GRANT SELECT, INSERT, UPDATE, DELETE ON rutas.opera_cerca                TO rol_comercio;
GRANT SELECT, INSERT, UPDATE, DELETE ON rutas.experiencia_promocional    TO rol_comercio;
GRANT SELECT, INSERT, UPDATE, DELETE ON rutas.incluye                    TO rol_comercio;
GRANT SELECT, INSERT ON rutas.objeto_reservable                          TO rol_comercio;
GRANT SELECT, INSERT ON rutas.validador                                  TO rol_comercio;
GRANT SELECT ON rutas.credencial_digital                                 TO rol_comercio;
GRANT SELECT ON rutas.guia_o_baquiano                                    TO rol_comercio;
GRANT EXECUTE ON rutas.pkg_b3_integridad                                 TO rol_comercio;

-- E) ROL_GUIA:
--    Gestiona su perfil profesional (CRUD-10), experiencias (CRUD-07) y canjea credenciales (sin UPDATE directo)
GRANT SELECT, INSERT, UPDATE, DELETE ON rutas.guia_o_baquiano         TO rol_guia;
GRANT SELECT, INSERT, UPDATE, DELETE ON rutas.guia_especialidad       TO rol_guia;
GRANT SELECT, INSERT, UPDATE, DELETE ON rutas.guia_idioma             TO rol_guia;
GRANT SELECT, INSERT, UPDATE, DELETE ON rutas.experiencia_promocional TO rol_guia;
GRANT SELECT, INSERT, UPDATE, DELETE ON rutas.incluye                 TO rol_guia;
GRANT SELECT, INSERT ON rutas.reportante                              TO rol_guia;
GRANT SELECT, INSERT ON rutas.validador                               TO rol_guia;
GRANT SELECT ON rutas.credencial_digital                              TO rol_guia;
GRANT SELECT ON rutas.comercio_o_aliado                               TO rol_guia;
GRANT EXECUTE ON rutas.pkg_b3_integridad                              TO rol_guia;

-- ---------- 3. Cuentas de aplicación (no dueñas de objetos) ----------
BEGIN
  FOR u IN (
    SELECT 'APP_VISITANTE'   AS usr, 'ROL_VISITANTE'   AS rl FROM dual UNION ALL
    SELECT 'APP_INSTITUCION' AS usr, 'ROL_INSTITUCION' AS rl FROM dual UNION ALL
    SELECT 'APP_ENTE'        AS usr, 'ROL_ENTE_TURISMO' AS rl FROM dual UNION ALL
    SELECT 'APP_COMERCIO'    AS usr, 'ROL_COMERCIO'    AS rl FROM dual UNION ALL
    SELECT 'APP_GUIA'        AS usr, 'ROL_GUIA'        AS rl FROM dual UNION ALL
    SELECT 'APP_AUTENTICACION' AS usr, 'ROL_AUTENTICACION' AS rl FROM dual
  ) LOOP
    BEGIN
      EXECUTE IMMEDIATE 'CREATE USER ' || u.usr || ' IDENTIFIED BY "' || '&CLAVE_DEMO' || '"';
    EXCEPTION
      WHEN OTHERS THEN
        IF SQLCODE = -1920 THEN -- ya existe
          EXECUTE IMMEDIATE 'ALTER USER ' || u.usr || ' IDENTIFIED BY "' || '&CLAVE_DEMO' || '"';
        ELSE
          RAISE;
        END IF;
    END;
    EXECUTE IMMEDIATE 'GRANT CREATE SESSION TO ' || u.usr;
    EXECUTE IMMEDIATE 'GRANT ' || u.rl || ' TO ' || u.usr;
  END LOOP;
END;
/
-- Retirar la política RLS defectuosa si ya existe.
BEGIN
  DBMS_RLS.DROP_POLICY(
    object_schema => 'RUTAS',
    object_name   => 'VISITANTE',
    policy_name   => 'POL_VISITANTE_PROPIO'
  );
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE != -28102 THEN
      RAISE;
    END IF;
END;
/

-- Correcciones 2 y 4: revocar acceso transversal y dejar un catálogo sin
-- información bancaria hasta implementar identidad/autorización por actor.

-- Visitantes: sin acceso directo a accesibilidad ni credenciales.
REVOKE SELECT, INSERT, UPDATE, DELETE
  ON rutas.visitante_accesibilidad FROM rol_visitante;

REVOKE SELECT, INSERT
  ON rutas.credencial_digital FROM rol_visitante;

-- Comercio y guía: sin lectura global de credenciales.
REVOKE SELECT ON rutas.credencial_digital FROM rol_comercio;
REVOKE SELECT ON rutas.credencial_digital FROM rol_guia;

-- Comercio: sin DML global sobre comercios, horarios, cercanía y experiencias.
REVOKE SELECT, INSERT, UPDATE, DELETE
  ON rutas.comercio_o_aliado FROM rol_comercio;

REVOKE SELECT, INSERT, UPDATE, DELETE
  ON rutas.comercio_horario_comercial FROM rol_comercio;

REVOKE SELECT, INSERT, UPDATE, DELETE
  ON rutas.opera_cerca FROM rol_comercio;

REVOKE SELECT, INSERT, UPDATE, DELETE
  ON rutas.experiencia_promocional FROM rol_comercio;

REVOKE SELECT, INSERT, UPDATE, DELETE
  ON rutas.incluye FROM rol_comercio;

-- No permitir crear categorías sin una operación autorizada.
REVOKE SELECT, INSERT ON rutas.objeto_reservable FROM rol_comercio;
REVOKE SELECT, INSERT ON rutas.validador FROM rol_comercio;

-- Guía: consulta perfiles y experiencias, pero sin DML directo.
REVOKE INSERT, UPDATE, DELETE ON rutas.guia_o_baquiano FROM rol_guia;
REVOKE INSERT, UPDATE, DELETE ON rutas.guia_especialidad FROM rol_guia;
REVOKE INSERT, UPDATE, DELETE ON rutas.guia_idioma FROM rol_guia;
REVOKE INSERT, UPDATE, DELETE ON rutas.experiencia_promocional FROM rol_guia;
REVOKE INSERT, UPDATE, DELETE ON rutas.incluye FROM rol_guia;

-- Retirar SELECT a la tabla base que contiene cuenta_bancaria.
REVOKE SELECT ON rutas.comercio_o_aliado FROM rol_visitante;
REVOKE SELECT ON rutas.comercio_o_aliado FROM rol_institucion;
REVOKE SELECT ON rutas.comercio_o_aliado FROM rol_ente_turismo;
REVOKE SELECT ON rutas.comercio_o_aliado FROM rol_guia;

-- Catálogo público: excluye cuenta_bancaria y solo permite lectura.
CREATE OR REPLACE VIEW rutas.vw_comercio_publico AS
SELECT rif_comercio,
       razon_social,
       categoria_comercial,
       permiso_sanitario,
       aforo
  FROM rutas.comercio_o_aliado;

GRANT SELECT ON rutas.vw_comercio_publico TO rol_visitante;
GRANT SELECT ON rutas.vw_comercio_publico TO rol_institucion;
GRANT SELECT ON rutas.vw_comercio_publico TO rol_ente_turismo;
GRANT SELECT ON rutas.vw_comercio_publico TO rol_comercio;
GRANT SELECT ON rutas.vw_comercio_publico TO rol_guia;
GRANT SELECT ON rutas.cuenta_aplicacion TO rol_autenticacion;

SELECT policy_name
FROM all_policies
WHERE object_owner = 'RUTAS'
  AND object_name = 'VISITANTE';

SELECT owner, table_name, privilege, grantee
FROM dba_tab_privs
WHERE owner = 'RUTAS'
  AND table_name = 'CUENTA_APLICACION'
  AND grantee = 'ROL_AUTENTICACION';

-- Hasta tener operaciones que validen la institución propietaria,
-- bloquear el acceso directo a las tablas base.
REVOKE SELECT, INSERT, UPDATE, DELETE
  ON rutas.institucion FROM rol_institucion;

REVOKE SELECT, INSERT, UPDATE, DELETE
  ON rutas.funcionario_publico FROM rol_institucion;

GRANT EXECUTE ON rutas.pkg_b3_crud03 TO rol_autenticacion;
