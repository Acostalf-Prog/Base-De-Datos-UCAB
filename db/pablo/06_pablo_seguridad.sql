-- =====================================================================
-- RutasVenezuela · Segunda Entrega · Sistemas de Bases de Datos (UCAB)
-- Script 06 · Seguridad lógica del Bloque 2 «Rutas, vías y alertas»
-- Autoría: Pablo
-- Gestor: Oracle Database Free (23ai) · Esquema de trabajo: RUTAS
--
-- Ejecutar como SYSTEM conectado a FREEPDB1, después de los scripts 02, 04,
-- 05 y 90. Los roles y las cuentas compartidas se conservan; este archivo
-- otorga privilegios únicamente sobre los objetos del Bloque 2.
--
-- Las rutas fijas y dinámicas comparten la tabla RUTA. Por ello, el visitante
-- modifica rutas dinámicas mediante PKG_B2_RUTAS y no recibe DML directo sobre
-- RUTA ni sus tablas de composición. Los triggers también limitan las escrituras
-- del ente a rutas fijas. PKG_B2_INTEGRIDAD se reserva a la lógica interna; los
-- funcionarios reciben solo operaciones de incidencia mediante su API pública.
-- =====================================================================

SET ECHO OFF
SET FEEDBACK ON

-- ---------- 1. Roles compartidos ----------
CREATE ROLE IF NOT EXISTS rol_visitante;
CREATE ROLE IF NOT EXISTS rol_institucion;
CREATE ROLE IF NOT EXISTS rol_ente_turismo;
CREATE ROLE IF NOT EXISTS rol_comercio;
CREATE ROLE IF NOT EXISTS rol_guia;

GRANT CREATE SESSION TO rol_visitante, rol_institucion, rol_ente_turismo, rol_comercio, rol_guia;

-- ---------- 2. Consulta de los objetos del Bloque 2 ----------
GRANT SELECT ON rutas.elemento_afectable         TO rol_visitante, rol_institucion, rol_ente_turismo, rol_comercio, rol_guia;
GRANT SELECT ON rutas.punto_de_ruta              TO rol_visitante, rol_institucion, rol_ente_turismo, rol_comercio, rol_guia;
GRANT SELECT ON rutas.ruta                       TO rol_visitante, rol_institucion, rol_ente_turismo, rol_comercio, rol_guia;
GRANT SELECT ON rutas.ruta_fija                  TO rol_visitante, rol_institucion, rol_ente_turismo, rol_comercio, rol_guia;
GRANT SELECT ON rutas.ruta_dinamica              TO rol_visitante, rol_institucion, rol_ente_turismo, rol_comercio, rol_guia;
GRANT SELECT ON rutas.ruta_din_pref_transporte   TO rol_visitante, rol_institucion, rol_ente_turismo, rol_comercio, rol_guia;
GRANT SELECT ON rutas.tematiza                   TO rol_visitante, rol_institucion, rol_ente_turismo, rol_comercio, rol_guia;
GRANT SELECT ON rutas.compone                    TO rol_visitante, rol_institucion, rol_ente_turismo, rol_comercio, rol_guia;
GRANT SELECT ON rutas.acompana                   TO rol_visitante, rol_institucion, rol_ente_turismo, rol_comercio, rol_guia;
GRANT SELECT ON rutas.recorrido_realizado        TO rol_visitante, rol_institucion, rol_ente_turismo, rol_comercio, rol_guia;
GRANT SELECT ON rutas.pasa_por                   TO rol_visitante, rol_institucion, rol_ente_turismo, rol_comercio, rol_guia;
GRANT SELECT ON rutas.via                        TO rol_visitante, rol_institucion, rol_ente_turismo, rol_comercio, rol_guia;
GRANT SELECT ON rutas.se_despliega               TO rol_visitante, rol_institucion, rol_ente_turismo, rol_comercio, rol_guia;
GRANT SELECT ON rutas.via_modo_recorrido         TO rol_visitante, rol_institucion, rol_ente_turismo, rol_comercio, rol_guia;
GRANT SELECT ON rutas.tramo_de_via               TO rol_visitante, rol_institucion, rol_ente_turismo, rol_comercio, rol_guia;
GRANT SELECT ON rutas.parada_de_transporte       TO rol_visitante, rol_institucion, rol_ente_turismo, rol_comercio, rol_guia;
GRANT SELECT ON rutas.parada_equipamiento        TO rol_visitante, rol_institucion, rol_ente_turismo, rol_comercio, rol_guia;
GRANT SELECT ON rutas.conecta                    TO rol_visitante, rol_institucion, rol_ente_turismo, rol_comercio, rol_guia;
GRANT SELECT ON rutas.cercana_a                  TO rol_visitante, rol_institucion, rol_ente_turismo, rol_comercio, rol_guia;
GRANT SELECT ON rutas.incidencia                 TO rol_visitante, rol_institucion, rol_ente_turismo, rol_comercio, rol_guia;
GRANT SELECT ON rutas.incidencia_prorroga        TO rol_visitante, rol_institucion, rol_ente_turismo, rol_comercio, rol_guia;

GRANT SELECT ON rutas.v_b2_violaciones TO rol_institucion, rol_ente_turismo;

-- ---------- 3. Visitante: rutas dinámicas, recorridos e incidencias ----------
GRANT EXECUTE ON rutas.pkg_b2_rutas TO rol_visitante;
GRANT INSERT, DELETE ON rutas.ruta_din_pref_transporte TO rol_visitante;
GRANT INSERT ON rutas.recorrido_realizado TO rol_visitante;
GRANT INSERT ON rutas.pasa_por            TO rol_visitante;
GRANT INSERT ON rutas.incidencia          TO rol_visitante, rol_guia;

-- ---------- 4. Institución: infraestructura e incidencias ----------
GRANT EXECUTE ON rutas.pkg_b2_gestion_incidencias TO rol_institucion, rol_ente_turismo;
GRANT UPDATE (severidad) ON rutas.incidencia
  TO rol_institucion, rol_ente_turismo;
GRANT EXECUTE ON rutas.pkg_b2_infraestructura TO rol_institucion, rol_ente_turismo;
GRANT UPDATE (tipo, condicion_terreno, estado)
  ON rutas.via TO rol_institucion, rol_ente_turismo;
GRANT INSERT, UPDATE, DELETE ON rutas.via_modo_recorrido
  TO rol_institucion, rol_ente_turismo;
GRANT UPDATE (numero_tramo) ON rutas.tramo_de_via
  TO rol_institucion, rol_ente_turismo;

GRANT UPDATE (
  nombre_parada, modalidad, nivel_accesibilidad, estado_disponibilidad,
  tarifa_basica, frecuencia_paso, aforo_maximo, latitud, longitud,
  elevacion, hora_apertura_funcionamiento, hora_cierre_funcionamiento
) ON rutas.parada_de_transporte TO rol_institucion, rol_ente_turismo;
GRANT INSERT, UPDATE, DELETE ON rutas.parada_equipamiento
  TO rol_institucion, rol_ente_turismo;
GRANT INSERT, UPDATE, DELETE ON rutas.conecta
  TO rol_institucion, rol_ente_turismo;
GRANT INSERT, UPDATE, DELETE ON rutas.cercana_a
  TO rol_institucion, rol_ente_turismo;

-- ---------- 5. Ente de turismo: rutas fijas y su despliegue ----------
GRANT SELECT, INSERT ON rutas.objeto_evaluable TO rol_ente_turismo;
GRANT INSERT ON rutas.ruta TO rol_ente_turismo;
GRANT UPDATE (duracion_estimada, mejor_horario_inicio, nivel_dificultad)
  ON rutas.ruta TO rol_ente_turismo;
GRANT INSERT ON rutas.ruta_fija TO rol_ente_turismo;
GRANT INSERT, UPDATE, DELETE ON rutas.compone      TO rol_ente_turismo;
GRANT INSERT, DELETE         ON rutas.tematiza     TO rol_ente_turismo;
GRANT INSERT, DELETE         ON rutas.acompana     TO rol_ente_turismo;
GRANT INSERT, DELETE         ON rutas.se_despliega TO rol_institucion, rol_ente_turismo;

