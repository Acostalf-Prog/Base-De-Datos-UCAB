-- =====================================================================
-- RutasVenezuela · Segunda Entrega · Sistemas de Bases de Datos (UCAB)
-- Script 08 · Pruebas de seguridad lógica del Bloque 2
-- Autoría: Pablo
--
-- Ejecutar después de los scripts 04, 05 y 06 de los tres bloques, con
-- las cuentas APP_* creadas por 06_alonso_seguridad.sql. Se requieren los
-- datos de demostración de 05_pablo_datos.sql.
-- Cada prueba revierte sus cambios. Si un caso falla, el script termina
-- con error para que el resultado no pase inadvertido.
-- =====================================================================

SET DEFINE ON
DEFINE clave_demo = Rutas_App_2026
DEFINE dsn = //localhost:1521/FREEPDB1
SET SERVEROUTPUT ON SIZE UNLIMITED
SET FEEDBACK OFF
WHENEVER SQLERROR EXIT SQL.SQLCODE

-- ======================= 1. VISITANTE =======================
CONNECT app_visitante/&clave_demo@&dsn
SET SERVEROUTPUT ON SIZE UNLIMITED
ALTER SESSION SET CURRENT_SCHEMA = rutas;
PROMPT === APP_VISITANTE (rol_visitante) ===

DECLARE
  v_ok  PLS_INTEGER := 0;
  v_mal PLS_INTEGER := 0;

  PROCEDURE permitir(p_titulo VARCHAR2, p_sql VARCHAR2) IS
    v_error VARCHAR2(4000);
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    ROLLBACK;
    v_ok := v_ok + 1;
    DBMS_OUTPUT.PUT_LINE('OK     PERMITIDO  ' || p_titulo);
  EXCEPTION
    WHEN OTHERS THEN
      v_error := SQLERRM;
      ROLLBACK;
      v_mal := v_mal + 1;
      DBMS_OUTPUT.PUT_LINE('FALLO  PERMITIDO  ' || p_titulo || ' -> ' || v_error);
  END permitir;

  PROCEDURE negar(
    p_titulo        IN VARCHAR2,
    p_sql           IN VARCHAR2,
    p_error_esperado IN PLS_INTEGER DEFAULT NULL) IS
    v_codigo PLS_INTEGER;
    v_error  VARCHAR2(4000);
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    ROLLBACK;
    v_mal := v_mal + 1;
    DBMS_OUTPUT.PUT_LINE('FALLO  BLOQUEADO  ' || p_titulo || ' -> la operación fue permitida');
  EXCEPTION
    WHEN OTHERS THEN
      v_codigo := SQLCODE;
      v_error := SQLERRM;
      ROLLBACK;
      IF v_codigo IN (-1031, -942, -6550, -41900)
         OR (p_error_esperado IS NOT NULL AND v_codigo = p_error_esperado) THEN
        v_ok := v_ok + 1;
        DBMS_OUTPUT.PUT_LINE('OK     BLOQUEADO  ' || p_titulo);
      ELSE
        v_mal := v_mal + 1;
        DBMS_OUTPUT.PUT_LINE('FALLO  BLOQUEADO  ' || p_titulo || ' -> ' || v_error);
      END IF;
  END negar;
BEGIN
  permitir('consultar rutas e incidencias',
    q'[DECLARE v_total PLS_INTEGER; BEGIN
         SELECT COUNT(*) INTO v_total FROM ruta;
         IF v_total = 0 THEN RAISE_APPLICATION_ERROR(-20999, 'Faltan datos de rutas.'); END IF;
         SELECT COUNT(*) INTO v_total FROM incidencia;
         IF v_total = 0 THEN RAISE_APPLICATION_ERROR(-20999, 'Faltan datos de incidencias.'); END IF;
       END;]');

  permitir('administrar una ruta dinámica, su composición, categorías y guía',
    q'[DECLARE
         v_total PLS_INTEGER;
       BEGIN
         SELECT COUNT(*) INTO v_total
           FROM ruta
          WHERE nombre_estado = 'Distrito Capital'
            AND nombre_municipio = 'Libertador'
            AND nombre_ruta = 'Prueba seguridad Pablo';
         IF v_total <> 0 THEN
           RAISE_APPLICATION_ERROR(-20999, 'La ruta de prueba ya existe.');
         END IF;

         pkg_b2_rutas.crear_ruta_dinamica(
           'Distrito Capital', 'Libertador', 'Prueba seguridad Pablo',
           1.25, '09:00', 'baja', 'cédula', 'V-28456123', '2101|2102');
         pkg_b2_rutas.actualizar_ruta_dinamica(
           'Distrito Capital', 'Libertador', 'Prueba seguridad Pablo',
           1.5, '10:00', 'media');
         pkg_b2_rutas.reemplazar_composicion(
           'Distrito Capital', 'Libertador', 'Prueba seguridad Pablo', '2102|2101');
         INSERT INTO ruta_din_pref_transporte (
           nombre_estado, nombre_municipio, nombre_ruta, preferencia_transporte
         ) VALUES (
           'Distrito Capital', 'Libertador', 'Prueba seguridad Pablo', 'a pie');
         pkg_b2_rutas.agregar_categoria(
           'Distrito Capital', 'Libertador', 'Prueba seguridad Pablo', 'Casco histórico');
         pkg_b2_rutas.quitar_categoria(
           'Distrito Capital', 'Libertador', 'Prueba seguridad Pablo', 'Casco histórico');
         pkg_b2_rutas.agregar_guia(
           'Distrito Capital', 'Libertador', 'Prueba seguridad Pablo', 'G-0231', 'RTN-04512');
         pkg_b2_rutas.retirar_guia(
           'Distrito Capital', 'Libertador', 'Prueba seguridad Pablo', 'G-0231', 'RTN-04512');
         pkg_b2_rutas.agregar_via(
           'Distrito Capital', 'Libertador', 'Prueba seguridad Pablo',
           'Distrito Capital', 'Libertador', 'Avenida Universidad');
         pkg_b2_rutas.agregar_via(
           'Distrito Capital', 'Libertador', 'Prueba seguridad Pablo',
           'Distrito Capital', 'Libertador', 'Avenida Urdaneta');
         pkg_b2_rutas.quitar_via(
           'Distrito Capital', 'Libertador', 'Prueba seguridad Pablo',
           'Distrito Capital', 'Libertador', 'Avenida Urdaneta');
         pkg_b2_rutas.eliminar_ruta_dinamica(
           'Distrito Capital', 'Libertador', 'Prueba seguridad Pablo');

         SELECT COUNT(*) INTO v_total
           FROM ruta
          WHERE nombre_estado = 'Distrito Capital'
            AND nombre_municipio = 'Libertador'
            AND nombre_ruta = 'Prueba seguridad Pablo';
         IF v_total <> 0 THEN
           RAISE_APPLICATION_ERROR(-20999, 'La API no eliminó la ruta de prueba.');
         END IF;
       END;]');

  permitir('reportar una incidencia',
    q'[DECLARE
         v_reporte incidencia.numero_reporte%TYPE;
       BEGIN
         INSERT INTO incidencia (
           estado, severidad, narrativa, fecha_hora_deteccion,
           fecha_estimada_resolucion, id_elemento_afectable, id_reportante
         ) VALUES (
           'preliminar', 'baja', 'Prueba de permisos de visitante.',
           TRUNC(SYSDATE), TRUNC(SYSDATE) + 10, 2201, 3005
         )
         RETURNING numero_reporte INTO v_reporte;
       END;]');

  negar('actualizar directamente la tabla compartida RUTA',
    q'[UPDATE ruta SET duracion_estimada = duracion_estimada
        WHERE nombre_estado = 'Distrito Capital'
          AND nombre_municipio = 'Libertador'
          AND nombre_ruta = 'Ruta Centro Accesible']');
  negar('modificar directamente la composición',
    q'[DELETE FROM compone
        WHERE nombre_estado = 'Distrito Capital'
          AND nombre_municipio = 'Libertador'
          AND nombre_ruta = 'Ruta Centro Accesible']');
  negar('administrar una ruta fija mediante la API de visitantes',
    q'[DECLARE v_total PLS_INTEGER; BEGIN
         SELECT COUNT(*) INTO v_total
           FROM ruta_fija
          WHERE nombre_estado = 'Distrito Capital'
            AND nombre_municipio = 'Libertador'
            AND nombre_ruta = 'Casco Histórico';
         IF v_total <> 1 THEN
           RAISE_APPLICATION_ERROR(-20999, 'Falta la ruta fija de prueba.');
         END IF;
         pkg_b2_rutas.actualizar_ruta_dinamica(
           'Distrito Capital', 'Libertador', 'Casco Histórico',
           1.5, '10:00', 'media');
       END;]', -20001);
  negar('reportar una incidencia ya activa desde visitante',
    q'[INSERT INTO incidencia (
         estado, severidad, narrativa, fecha_hora_deteccion,
         fecha_estimada_resolucion, id_elemento_afectable, id_reportante,
         verificador_rif_institucion, verificador_nombre_funcionario
       ) VALUES (
         'activa', 'baja', 'Intento de autoverificación.',
         TRUNC(SYSDATE), TRUNC(SYSDATE) + 5, 2201, 3005,
         'G-20001234-1', 'Carlos Eduardo Mendoza'
       )]', -20019);
  negar('invocar la lógica interna de integridad',
    q'[BEGIN pkg_b2_integridad.validar_parada('NO_EXISTE'); END;]');

  DBMS_OUTPUT.PUT_LINE('Resumen APP_VISITANTE: ' || v_ok || ' correctas, ' || v_mal || ' fallidas.');
  IF v_mal > 0 THEN
    RAISE_APPLICATION_ERROR(-20999, 'Fallaron pruebas de seguridad de APP_VISITANTE.');
  END IF;
END;
/

-- ======================= 2. INSTITUCIÓN =======================
CONNECT app_institucion/&clave_demo@&dsn
SET SERVEROUTPUT ON SIZE UNLIMITED
ALTER SESSION SET CURRENT_SCHEMA = rutas;
PROMPT === APP_INSTITUCION (rol_institucion) ===

DECLARE
  v_ok  PLS_INTEGER := 0;
  v_mal PLS_INTEGER := 0;

  PROCEDURE permitir(p_titulo VARCHAR2, p_sql VARCHAR2) IS
    v_error VARCHAR2(4000);
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    ROLLBACK;
    v_ok := v_ok + 1;
    DBMS_OUTPUT.PUT_LINE('OK     PERMITIDO  ' || p_titulo);
  EXCEPTION
    WHEN OTHERS THEN
      v_error := SQLERRM;
      ROLLBACK;
      v_mal := v_mal + 1;
      DBMS_OUTPUT.PUT_LINE('FALLO  PERMITIDO  ' || p_titulo || ' -> ' || v_error);
  END permitir;

  PROCEDURE negar(
    p_titulo         IN VARCHAR2,
    p_sql            IN VARCHAR2,
    p_error_esperado IN PLS_INTEGER DEFAULT NULL) IS
    v_codigo PLS_INTEGER;
    v_error  VARCHAR2(4000);
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    ROLLBACK;
    v_mal := v_mal + 1;
    DBMS_OUTPUT.PUT_LINE('FALLO  BLOQUEADO  ' || p_titulo || ' -> la operación fue permitida');
  EXCEPTION
    WHEN OTHERS THEN
      v_codigo := SQLCODE;
      v_error := SQLERRM;
      ROLLBACK;
      IF v_codigo IN (-1031, -942, -6550, -41900)
         OR (p_error_esperado IS NOT NULL AND v_codigo = p_error_esperado) THEN
        v_ok := v_ok + 1;
        DBMS_OUTPUT.PUT_LINE('OK     BLOQUEADO  ' || p_titulo);
      ELSE
        v_mal := v_mal + 1;
        DBMS_OUTPUT.PUT_LINE('FALLO  BLOQUEADO  ' || p_titulo || ' -> ' || v_error);
      END IF;
  END negar;
BEGIN
  permitir('consultar la auditoría de integridad',
    q'[DECLARE v_total PLS_INTEGER; BEGIN
         SELECT COUNT(*) INTO v_total FROM v_b2_violaciones;
       END;]');

  permitir('crear y eliminar vía, tramo y parada mediante la API',
    q'[BEGIN
         pkg_b2_infraestructura.crear_via(
           'Distrito Capital', 'Libertador', 'Prueba seguridad Pablo',
           'calle', 'Asfalto', 'habilitada');
         pkg_b2_infraestructura.crear_tramo(
           'Distrito Capital', 'Libertador', 'Prueba seguridad Pablo', 2);
         pkg_b2_infraestructura.eliminar_via(
           'Distrito Capital', 'Libertador', 'Prueba seguridad Pablo');
         pkg_b2_infraestructura.crear_parada(
           'PRUEBA-SEG-PABLO', 'Parada de prueba', 'metro', 'accesible',
           'activa', 0, 5, 100, 10.48, -66.90, 900, '06:00', '22:00');
         pkg_b2_infraestructura.eliminar_parada('PRUEBA-SEG-PABLO');
       END;]');

  permitir('actualizar una vía existente',
    q'[DECLARE v_filas PLS_INTEGER; BEGIN
         UPDATE via SET estado = estado
          WHERE nombre_estado = 'Distrito Capital'
            AND nombre_municipio = 'Libertador'
            AND nombre_via = 'Avenida Universidad';
         v_filas := SQL%ROWCOUNT;
         IF v_filas <> 1 THEN RAISE_APPLICATION_ERROR(-20999, 'Falta la vía de prueba.'); END IF;
       END;]');
  permitir('actualizar un tramo existente',
    q'[DECLARE v_filas PLS_INTEGER; BEGIN
         UPDATE tramo_de_via SET numero_tramo = numero_tramo
          WHERE nombre_estado = 'Distrito Capital'
            AND nombre_municipio = 'Libertador'
            AND nombre_via = 'Avenida Universidad'
            AND numero_tramo = 1;
         v_filas := SQL%ROWCOUNT;
         IF v_filas <> 1 THEN RAISE_APPLICATION_ERROR(-20999, 'Falta el tramo de prueba.'); END IF;
       END;]');
  permitir('actualizar una parada existente',
    q'[DECLARE v_filas PLS_INTEGER; BEGIN
         UPDATE parada_de_transporte SET nombre_parada = nombre_parada
          WHERE codigo_oficial = 'P-DC-001';
         v_filas := SQL%ROWCOUNT;
         IF v_filas <> 1 THEN RAISE_APPLICATION_ERROR(-20999, 'Falta la parada de prueba.'); END IF;
       END;]');
  permitir('verificar, actualizar severidad, prorrogar y cerrar una incidencia',
    q'[DECLARE
         v_numero incidencia.numero_reporte%TYPE;
         v_estado incidencia.estado%TYPE;
         v_severidad incidencia.severidad%TYPE;
       BEGIN
         SELECT numero_reporte INTO v_numero
           FROM incidencia
          WHERE id_reportante = 3005
            AND estado = 'preliminar'
            AND ROWNUM = 1;
         pkg_b2_gestion_incidencias.verificar_incidencia(
           v_numero, 'crítica', 'G-20001234-1', 'Carlos Eduardo Mendoza');
         UPDATE incidencia
            SET severidad = 'media'
          WHERE numero_reporte = v_numero
            AND estado = 'activa';
         pkg_b2_gestion_incidencias.prorrogar_incidencia(
           v_numero, TRUNC(SYSDATE) + 14, 'Prueba de prórroga autorizada.');
         pkg_b2_gestion_incidencias.cerrar_incidencia(
           v_numero, 'G-20001234-1', 'Carlos Eduardo Mendoza');
         SELECT estado, severidad INTO v_estado, v_severidad
           FROM incidencia
          WHERE numero_reporte = v_numero;
         IF v_estado <> 'resuelta' OR v_severidad <> 'media' THEN
           RAISE_APPLICATION_ERROR(-20999, 'No se completó el flujo de incidencia.');
         END IF;
       END;]');

  negar('modificar la narrativa de incidencias mediante DML directo',
    q'[UPDATE incidencia SET narrativa = narrativa WHERE numero_reporte = -1]');
  negar('modificar rutas desde el rol de institución',
    q'[UPDATE ruta SET duracion_estimada = duracion_estimada
        WHERE nombre_estado = 'Distrito Capital'
          AND nombre_municipio = 'Libertador'
          AND nombre_ruta = 'Casco Histórico']');
  negar('eliminar vías directamente',
    q'[DELETE FROM via WHERE nombre_via = 'Avenida Universidad']');
  negar('eliminar tramos directamente',
    q'[DELETE FROM tramo_de_via
        WHERE nombre_via = 'Avenida Universidad' AND numero_tramo = 1]');
  negar('eliminar paradas directamente',
    q'[DELETE FROM parada_de_transporte WHERE codigo_oficial = 'P-DC-001']');
  negar('crear elementos afectables sin su subtipo',
    q'[INSERT INTO elemento_afectable (id_elemento_afectable) VALUES (NULL)]');
  negar('crear puntos sin su subtipo',
    q'[INSERT INTO punto_de_ruta (id_punto_de_ruta) VALUES (NULL)]');
  negar('crear vías sin la API de infraestructura',
    q'[INSERT INTO via (
         nombre_estado, nombre_municipio, nombre_via, tipo, condicion_terreno, estado
       ) VALUES (
         'Distrito Capital', 'Libertador', 'No permitida', 'calle', 'Asfalto', 'habilitada'
       )]');

  DBMS_OUTPUT.PUT_LINE('Resumen APP_INSTITUCION: ' || v_ok || ' correctas, ' || v_mal || ' fallidas.');
  IF v_mal > 0 THEN
    RAISE_APPLICATION_ERROR(-20999, 'Fallaron pruebas de seguridad de APP_INSTITUCION.');
  END IF;
END;
/

-- ======================= 3. ENTE DE TURISMO =======================
CONNECT app_ente/&clave_demo@&dsn
SET SERVEROUTPUT ON SIZE UNLIMITED
ALTER SESSION SET CURRENT_SCHEMA = rutas;
PROMPT === APP_ENTE (rol_ente_turismo) ===

DECLARE
  v_ok  PLS_INTEGER := 0;
  v_mal PLS_INTEGER := 0;

  PROCEDURE permitir(p_titulo VARCHAR2, p_sql VARCHAR2) IS
    v_error VARCHAR2(4000);
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    ROLLBACK;
    v_ok := v_ok + 1;
    DBMS_OUTPUT.PUT_LINE('OK     PERMITIDO  ' || p_titulo);
  EXCEPTION
    WHEN OTHERS THEN
      v_error := SQLERRM;
      ROLLBACK;
      v_mal := v_mal + 1;
      DBMS_OUTPUT.PUT_LINE('FALLO  PERMITIDO  ' || p_titulo || ' -> ' || v_error);
  END permitir;

  PROCEDURE negar(
    p_titulo         IN VARCHAR2,
    p_sql            IN VARCHAR2,
    p_error_esperado IN PLS_INTEGER DEFAULT NULL) IS
    v_codigo PLS_INTEGER;
    v_error  VARCHAR2(4000);
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    ROLLBACK;
    v_mal := v_mal + 1;
    DBMS_OUTPUT.PUT_LINE('FALLO  BLOQUEADO  ' || p_titulo || ' -> la operación fue permitida');
  EXCEPTION
    WHEN OTHERS THEN
      v_codigo := SQLCODE;
      v_error := SQLERRM;
      ROLLBACK;
      IF v_codigo IN (-1031, -942, -6550, -41900)
         OR (p_error_esperado IS NOT NULL AND v_codigo = p_error_esperado) THEN
        v_ok := v_ok + 1;
        DBMS_OUTPUT.PUT_LINE('OK     BLOQUEADO  ' || p_titulo);
      ELSE
        v_mal := v_mal + 1;
        DBMS_OUTPUT.PUT_LINE('FALLO  BLOQUEADO  ' || p_titulo || ' -> ' || v_error);
      END IF;
  END negar;
BEGIN
  permitir('crear ruta fija, composición, categoría, guía y despliegue',
    q'[BEGIN
         INSERT INTO ruta (
           nombre_estado, nombre_municipio, nombre_ruta, duracion_estimada,
           mejor_horario_inicio, nivel_dificultad
         ) VALUES (
           'Distrito Capital', 'Libertador', 'Prueba seguridad ente',
           1.25, '09:00', 'baja'
         );
         INSERT INTO ruta_fija (
           nombre_estado, nombre_municipio, nombre_ruta
         ) VALUES (
           'Distrito Capital', 'Libertador', 'Prueba seguridad ente'
         );
         INSERT ALL
           INTO compone VALUES ('Distrito Capital', 'Libertador', 'Prueba seguridad ente', 2101, 1)
           INTO compone VALUES ('Distrito Capital', 'Libertador', 'Prueba seguridad ente', 2102, 2)
         SELECT 1 FROM dual;
         INSERT INTO tematiza (
           nombre_estado, nombre_municipio, nombre_ruta, nombre_categoria
         ) VALUES (
           'Distrito Capital', 'Libertador', 'Prueba seguridad ente', 'Casco histórico'
         );
         INSERT INTO acompana (
           nombre_estado, nombre_municipio, nombre_ruta, codigo_licencia, rtn
         ) VALUES (
           'Distrito Capital', 'Libertador', 'Prueba seguridad ente', 'G-0231', 'RTN-04512'
         );
         INSERT INTO se_despliega (
           ruta_nombre_estado, ruta_nombre_municipio, ruta_nombre_ruta,
           via_nombre_estado, via_nombre_municipio, via_nombre_via
         ) VALUES (
           'Distrito Capital', 'Libertador', 'Prueba seguridad ente',
           'Distrito Capital', 'Libertador', 'Avenida Universidad'
         );
       END;]');

  permitir('actualizar atributos y reordenar puntos de una ruta fija existente',
    q'[DECLARE v_filas PLS_INTEGER; BEGIN
         UPDATE ruta SET duracion_estimada = duracion_estimada
          WHERE nombre_estado = 'Distrito Capital'
            AND nombre_municipio = 'Libertador'
            AND nombre_ruta = 'Casco Histórico';
         v_filas := SQL%ROWCOUNT;
         IF v_filas <> 1 THEN RAISE_APPLICATION_ERROR(-20999, 'Falta la ruta fija.'); END IF;
         UPDATE compone
            SET orden = CASE orden WHEN 1 THEN 2 WHEN 2 THEN 1 ELSE orden END
          WHERE nombre_estado = 'Distrito Capital'
            AND nombre_municipio = 'Libertador'
            AND nombre_ruta = 'Casco Histórico'
            AND orden IN (1, 2);
       END;]');
  permitir('verificar, actualizar severidad, prorrogar y cerrar una incidencia',
    q'[DECLARE
         v_numero incidencia.numero_reporte%TYPE;
         v_estado incidencia.estado%TYPE;
         v_severidad incidencia.severidad%TYPE;
       BEGIN
         SELECT numero_reporte INTO v_numero
           FROM incidencia
          WHERE id_reportante = 3005
            AND estado = 'preliminar'
            AND ROWNUM = 1;
         pkg_b2_gestion_incidencias.verificar_incidencia(
           v_numero, 'crítica', 'G-20001234-1', 'Carlos Eduardo Mendoza');
         UPDATE incidencia
            SET severidad = 'media'
          WHERE numero_reporte = v_numero
            AND estado = 'activa';
         pkg_b2_gestion_incidencias.prorrogar_incidencia(
           v_numero, TRUNC(SYSDATE) + 14, 'Prueba de prórroga autorizada.');
         pkg_b2_gestion_incidencias.cerrar_incidencia(
           v_numero, 'G-20001234-1', 'Carlos Eduardo Mendoza');
         SELECT estado, severidad INTO v_estado, v_severidad
           FROM incidencia
          WHERE numero_reporte = v_numero;
         IF v_estado <> 'resuelta' OR v_severidad <> 'media' THEN
           RAISE_APPLICATION_ERROR(-20999, 'No se completó el flujo de incidencia.');
         END IF;
       END;]');

  negar('actualizar una ruta dinámica',
    q'[DECLARE v_filas PLS_INTEGER; BEGIN
         UPDATE ruta SET duracion_estimada = duracion_estimada
          WHERE nombre_estado = 'Distrito Capital'
            AND nombre_municipio = 'Libertador'
            AND nombre_ruta = 'Ruta Centro Accesible';
         v_filas := SQL%ROWCOUNT;
         IF v_filas = 0 THEN RAISE_APPLICATION_ERROR(-20999, 'Falta la ruta dinámica.'); END IF;
       END;]', -20001);
  negar('modificar la composición de una ruta dinámica',
    q'[DECLARE v_filas PLS_INTEGER; BEGIN
         UPDATE compone SET orden = orden
          WHERE nombre_estado = 'Distrito Capital'
            AND nombre_municipio = 'Libertador'
            AND nombre_ruta = 'Ruta Centro Accesible'
            AND orden = 1;
         v_filas := SQL%ROWCOUNT;
         IF v_filas = 0 THEN RAISE_APPLICATION_ERROR(-20999, 'Falta la composición dinámica.'); END IF;
       END;]', -20001);
  negar('reportar incidencias como ente de turismo',
    q'[INSERT INTO incidencia (numero_reporte) VALUES (-1)]');
  negar('reportar una incidencia ya activa desde visitante',
    q'[INSERT INTO incidencia (
         estado, severidad, narrativa, fecha_hora_deteccion,
         fecha_estimada_resolucion, id_elemento_afectable, id_reportante,
         verificador_rif_institucion, verificador_nombre_funcionario
       ) VALUES (
         'activa', 'baja', 'Intento de autoverificación.',
         TRUNC(SYSDATE), TRUNC(SYSDATE) + 5, 2201, 3005,
         'G-20001234-1', 'Carlos Eduardo Mendoza'
       )]', -20019);
  negar('invocar la lógica interna de integridad',
    q'[BEGIN pkg_b2_integridad.validar_parada('NO_EXISTE'); END;]');

  DBMS_OUTPUT.PUT_LINE('Resumen APP_ENTE: ' || v_ok || ' correctas, ' || v_mal || ' fallidas.');
  IF v_mal > 0 THEN
    RAISE_APPLICATION_ERROR(-20999, 'Fallaron pruebas de seguridad de APP_ENTE.');
  END IF;
END;
/

-- ======================= 4. GUÍA =======================
CONNECT app_guia/&clave_demo@&dsn
SET SERVEROUTPUT ON SIZE UNLIMITED
ALTER SESSION SET CURRENT_SCHEMA = rutas;
PROMPT === APP_GUIA (rol_guia) ===

DECLARE
  v_ok  PLS_INTEGER := 0;
  v_mal PLS_INTEGER := 0;

  PROCEDURE permitir(p_titulo VARCHAR2, p_sql VARCHAR2) IS
    v_error VARCHAR2(4000);
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    ROLLBACK;
    v_ok := v_ok + 1;
    DBMS_OUTPUT.PUT_LINE('OK     PERMITIDO  ' || p_titulo);
  EXCEPTION
    WHEN OTHERS THEN
      v_error := SQLERRM;
      ROLLBACK;
      v_mal := v_mal + 1;
      DBMS_OUTPUT.PUT_LINE('FALLO  PERMITIDO  ' || p_titulo || ' -> ' || v_error);
  END permitir;

  PROCEDURE negar(p_titulo VARCHAR2, p_sql VARCHAR2) IS
    v_codigo PLS_INTEGER;
    v_error  VARCHAR2(4000);
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    ROLLBACK;
    v_mal := v_mal + 1;
    DBMS_OUTPUT.PUT_LINE('FALLO  BLOQUEADO  ' || p_titulo || ' -> la operación fue permitida');
  EXCEPTION
    WHEN OTHERS THEN
      v_codigo := SQLCODE;
      v_error := SQLERRM;
      ROLLBACK;
      IF v_codigo IN (-1031, -942, -6550, -41900) THEN
        v_ok := v_ok + 1;
        DBMS_OUTPUT.PUT_LINE('OK     BLOQUEADO  ' || p_titulo);
      ELSE
        v_mal := v_mal + 1;
        DBMS_OUTPUT.PUT_LINE('FALLO  BLOQUEADO  ' || p_titulo || ' -> ' || v_error);
      END IF;
  END negar;
BEGIN
  permitir('consultar rutas e incidencias',
    q'[DECLARE v_total PLS_INTEGER; BEGIN
         SELECT COUNT(*) INTO v_total FROM ruta;
         IF v_total = 0 THEN RAISE_APPLICATION_ERROR(-20999, 'Faltan datos de rutas.'); END IF;
         SELECT COUNT(*) INTO v_total FROM incidencia;
         IF v_total = 0 THEN RAISE_APPLICATION_ERROR(-20999, 'Faltan datos de incidencias.'); END IF;
       END;]');
  permitir('reportar una incidencia como guía',
    q'[DECLARE
         v_reporte incidencia.numero_reporte%TYPE;
       BEGIN
         INSERT INTO incidencia (
           estado, severidad, narrativa, fecha_hora_deteccion,
           fecha_estimada_resolucion, id_elemento_afectable, id_reportante
         ) VALUES (
           'preliminar', 'baja', 'Prueba de permisos de guía.',
           TRUNC(SYSDATE), TRUNC(SYSDATE) + 10, 2201, 3008
         )
         RETURNING numero_reporte INTO v_reporte;
       END;]');
  negar('modificar la narrativa de incidencias directamente',
    q'[UPDATE incidencia SET narrativa = narrativa WHERE numero_reporte = -1]');
  negar('gestionar rutas dinámicas como guía',
    q'[BEGIN
         pkg_b2_rutas.eliminar_ruta_dinamica(
           'No existe', 'No existe', 'No existe');
       END;]');

  DBMS_OUTPUT.PUT_LINE('Resumen APP_GUIA: ' || v_ok || ' correctas, ' || v_mal || ' fallidas.');
  IF v_mal > 0 THEN
    RAISE_APPLICATION_ERROR(-20999, 'Fallaron pruebas de seguridad de APP_GUIA.');
  END IF;
END;
/

EXIT SUCCESS
