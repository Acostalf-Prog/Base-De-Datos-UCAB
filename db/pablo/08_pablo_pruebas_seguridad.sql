-- =====================================================================
-- RutasVenezuela · Segunda Entrega · Sistemas de Bases de Datos (UCAB)
-- Script 08 · Pruebas de seguridad lógica del Bloque 2
-- Autoría: Pablo
--
-- Ejecutar después de los scripts de seguridad de los tres bloques, con las
-- cuentas APP_* configuradas por 06_alonso_seguridad.sql. Las pruebas revierten
-- sus cambios con ROLLBACK.
-- =====================================================================

SET DEFINE ON
DEFINE clave_demo = Rutas2026_Demo
DEFINE dsn = //localhost:1521/FREEPDB1
SET SERVEROUTPUT ON SIZE UNLIMITED
SET FEEDBACK OFF

-- ======================= 1. VISITANTE =======================
CONNECT app_visitante/&clave_demo@&dsn
ALTER SESSION SET CURRENT_SCHEMA = rutas;

DECLARE
  v_ok   PLS_INTEGER := 0;
  v_mal  PLS_INTEGER := 0;
  v_total PLS_INTEGER;

  PROCEDURE negar(p_titulo VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    ROLLBACK;
    v_mal := v_mal + 1;
    DBMS_OUTPUT.PUT_LINE('FALLO  BLOQUEADO  ' || p_titulo || ' -> no fue bloqueado');
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      IF SQLCODE IN (-1031, -942, -6550, -41900, -20001) THEN
        v_ok := v_ok + 1;
        DBMS_OUTPUT.PUT_LINE('OK     BLOQUEADO  ' || p_titulo);
      ELSE
        v_mal := v_mal + 1;
        DBMS_OUTPUT.PUT_LINE('FALLO  BLOQUEADO  ' || p_titulo || ' -> ' || SQLERRM);
      END IF;
  END negar;

  PROCEDURE permitir_error_datos(p_titulo VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    ROLLBACK;
    v_ok := v_ok + 1;
    DBMS_OUTPUT.PUT_LINE('OK     PERMITIDO  ' || p_titulo);
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      IF SQLCODE IN (-1031, -942) THEN
        v_mal := v_mal + 1;
        DBMS_OUTPUT.PUT_LINE('FALLO  PERMITIDO  ' || p_titulo || ' -> ' || SQLERRM);
      ELSE
        v_ok := v_ok + 1;
        DBMS_OUTPUT.PUT_LINE('OK     PERMITIDO  ' || p_titulo ||
          ' (la operación llegó a validación de datos)');
      END IF;
  END permitir_error_datos;
BEGIN
  SELECT COUNT(*) INTO v_total FROM ruta;
  SELECT COUNT(*) INTO v_total FROM incidencia;
  v_ok := v_ok + 1;
  DBMS_OUTPUT.PUT_LINE('OK     PERMITIDO  consultar rutas e incidencias');

  BEGIN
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
    DELETE FROM ruta_din_pref_transporte
     WHERE nombre_estado = 'Distrito Capital'
       AND nombre_municipio = 'Libertador'
       AND nombre_ruta = 'Prueba seguridad Pablo'
       AND preferencia_transporte = 'a pie';
    pkg_b2_rutas.eliminar_ruta_dinamica(
      'Distrito Capital', 'Libertador', 'Prueba seguridad Pablo');
    ROLLBACK;
    v_ok := v_ok + 1;
    DBMS_OUTPUT.PUT_LINE('OK     PERMITIDO  administrar rutas dinámicas mediante PKG_B2_RUTAS');
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      v_mal := v_mal + 1;
      DBMS_OUTPUT.PUT_LINE('FALLO  PERMITIDO  PKG_B2_RUTAS -> ' || SQLERRM);
  END;

  negar('escritura directa en la tabla compartida RUTA',
        q'[UPDATE ruta SET duracion_estimada = duracion_estimada WHERE 1 = 0]');
  negar('escritura directa en la composición',
        q'[DELETE FROM compone WHERE 1 = 0]');
  negar('administrar rutas fijas mediante la API de visitantes',
        q'[BEGIN
             pkg_b2_rutas.actualizar_ruta_dinamica(
               'Distrito Capital', 'Libertador', 'Casco Histórico',
               1.5, '10:00', 'media');
           END;]');
  negar('verificar o cerrar incidencias mediante PKG_B2_INTEGRIDAD',
        q'[BEGIN pkg_b2_integridad.validar_parada('NO_EXISTE'); END;]');
  permitir_error_datos('reportar incidencias',
        q'[INSERT INTO incidencia (numero_reporte) VALUES (-1)]');

  DBMS_OUTPUT.PUT_LINE('Resumen APP_VISITANTE: ' || v_ok || ' correctas, ' || v_mal || ' con fallo.');
END;
/

-- ======================= 2. INSTITUCIÓN =======================
CONNECT app_institucion/&clave_demo@&dsn
ALTER SESSION SET CURRENT_SCHEMA = rutas;

DECLARE
  v_ok  PLS_INTEGER := 0;
  v_mal PLS_INTEGER := 0;

  PROCEDURE permitir(p_titulo VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    ROLLBACK;
    v_ok := v_ok + 1;
    DBMS_OUTPUT.PUT_LINE('OK     PERMITIDO  ' || p_titulo);
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      v_mal := v_mal + 1;
      DBMS_OUTPUT.PUT_LINE('FALLO  PERMITIDO  ' || p_titulo || ' -> ' || SQLERRM);
  END permitir;

  PROCEDURE negar(p_titulo VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    ROLLBACK;
    v_mal := v_mal + 1;
    DBMS_OUTPUT.PUT_LINE('FALLO  BLOQUEADO  ' || p_titulo || ' -> no fue bloqueado');
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      IF SQLCODE IN (-1031, -942, -6550, -41900, -20001) THEN
        v_ok := v_ok + 1;
        DBMS_OUTPUT.PUT_LINE('OK     BLOQUEADO  ' || p_titulo);
      ELSE
        v_mal := v_mal + 1;
        DBMS_OUTPUT.PUT_LINE('FALLO  BLOQUEADO  ' || p_titulo || ' -> ' || SQLERRM);
      END IF;
  END negar;

  PROCEDURE probar_api(p_titulo VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    ROLLBACK;
    v_mal := v_mal + 1;
    DBMS_OUTPUT.PUT_LINE('FALLO  PERMITIDO  ' || p_titulo ||
      ' -> se esperaba el error de registro inexistente');
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      IF SQLCODE = -20001 THEN
        v_ok := v_ok + 1;
        DBMS_OUTPUT.PUT_LINE('OK     PERMITIDO  ' || p_titulo ||
          ' (la API rechazó el registro inexistente)');
      ELSE
        v_mal := v_mal + 1;
        DBMS_OUTPUT.PUT_LINE('FALLO  PERMITIDO  ' || p_titulo || ' -> ' || SQLERRM);
      END IF;
  END probar_api;
BEGIN
  permitir('consultar la auditoría de integridad',
           q'[DECLARE v_total PLS_INTEGER; BEGIN SELECT COUNT(*) INTO v_total FROM v_b2_violaciones; END;]');
  probar_api('gestionar incidencias por el paquete autorizado',
           q'[BEGIN pkg_b2_gestion_incidencias.verificar_incidencia(-1, 'baja', 'J-00000000-0', 'No existe'); END;]');
  probar_api('eliminar infraestructura por el paquete autorizado',
           q'[BEGIN pkg_b2_infraestructura.eliminar_via('No existe', 'No existe', 'No existe'); END;]');
  permitir('crear vía, tramo y parada mediante la API',
           q'[BEGIN
                pkg_b2_infraestructura.crear_via(
                  'Distrito Capital', 'Libertador', 'Prueba seguridad Pablo',
                  'calle', 'Asfalto', 'habilitada');
                pkg_b2_infraestructura.crear_tramo(
                  'Distrito Capital', 'Libertador', 'Prueba seguridad Pablo', 1);
                pkg_b2_infraestructura.crear_parada(
                  'PRUEBA-SEG-PABLO', 'Parada de prueba', 'metro', 'accesible',
                  'activa', 0, 5, 100, 10.48, -66.90, 900, '06:00', '22:00');
              END;]');
  permitir('actualizar infraestructura',
           q'[UPDATE via SET estado = estado WHERE 1 = 0]');
  permitir('actualizar tramos',
           q'[UPDATE tramo_de_via SET numero_tramo = numero_tramo WHERE 1 = 0]');
  permitir('actualizar paradas',
           q'[UPDATE parada_de_transporte SET nombre_parada = nombre_parada WHERE 1 = 0]');
  negar('cambiar incidencias con UPDATE directo',
        q'[UPDATE incidencia SET narrativa = narrativa WHERE 1 = 0]');
  negar('modificar rutas desde el rol de institución',
        q'[UPDATE ruta SET duracion_estimada = duracion_estimada WHERE 1 = 0]');
  negar('eliminar vías directamente',
        q'[DELETE FROM via WHERE 1 = 0]');
  negar('eliminar tramos directamente',
        q'[DELETE FROM tramo_de_via WHERE 1 = 0]');
  negar('eliminar paradas directamente',
        q'[DELETE FROM parada_de_transporte WHERE 1 = 0]');
  negar('crear elementos afectables sin una vía o tramo',
        q'[INSERT INTO elemento_afectable (id_elemento_afectable) VALUES (NULL)]');
  negar('crear puntos sin una parada asociada',
        q'[INSERT INTO punto_de_ruta (id_punto_de_ruta) VALUES (NULL)]');
  negar('crear vías directamente',
        q'[INSERT INTO via (nombre_estado, nombre_municipio, nombre_via, tipo, condicion_terreno, estado)
           VALUES ('Distrito Capital', 'Libertador', 'No permitida', 'calle', 'Asfalto', 'habilitada') ]');
  DBMS_OUTPUT.PUT_LINE('Resumen APP_INSTITUCION: ' || v_ok || ' correctas, ' || v_mal || ' con fallo.');
END;
/

-- ======================= 3. ENTE DE TURISMO =======================
CONNECT app_ente/&clave_demo@&dsn
ALTER SESSION SET CURRENT_SCHEMA = rutas;

DECLARE
  v_ok  PLS_INTEGER := 0;
  v_mal PLS_INTEGER := 0;

  PROCEDURE permitir(p_titulo VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    ROLLBACK;
    v_ok := v_ok + 1;
    DBMS_OUTPUT.PUT_LINE('OK     PERMITIDO  ' || p_titulo);
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      v_mal := v_mal + 1;
      DBMS_OUTPUT.PUT_LINE('FALLO  PERMITIDO  ' || p_titulo || ' -> ' || SQLERRM);
  END permitir;

  PROCEDURE negar(p_titulo VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    ROLLBACK;
    v_mal := v_mal + 1;
    DBMS_OUTPUT.PUT_LINE('FALLO  BLOQUEADO  ' || p_titulo || ' -> no fue bloqueado');
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      IF SQLCODE IN (-1031, -942, -6550, -41900, -20001) THEN
        v_ok := v_ok + 1;
        DBMS_OUTPUT.PUT_LINE('OK     BLOQUEADO  ' || p_titulo);
      ELSE
        v_mal := v_mal + 1;
        DBMS_OUTPUT.PUT_LINE('FALLO  BLOQUEADO  ' || p_titulo || ' -> ' || SQLERRM);
      END IF;
  END negar;

  PROCEDURE probar_api(p_titulo VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    ROLLBACK;
    v_mal := v_mal + 1;
    DBMS_OUTPUT.PUT_LINE('FALLO  PERMITIDO  ' || p_titulo ||
      ' -> se esperaba el error de registro inexistente');
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      IF SQLCODE = -20001 THEN
        v_ok := v_ok + 1;
        DBMS_OUTPUT.PUT_LINE('OK     PERMITIDO  ' || p_titulo ||
          ' (la API rechazó el registro inexistente)');
      ELSE
        v_mal := v_mal + 1;
        DBMS_OUTPUT.PUT_LINE('FALLO  PERMITIDO  ' || p_titulo || ' -> ' || SQLERRM);
      END IF;
  END probar_api;
BEGIN
  permitir('actualizar una ruta fija',
           q'[DECLARE v_filas PLS_INTEGER; BEGIN
                UPDATE ruta SET duracion_estimada = duracion_estimada
                 WHERE nombre_estado = 'Distrito Capital'
                   AND nombre_municipio = 'Libertador'
                   AND nombre_ruta = 'Casco Histórico';
                v_filas := SQL%ROWCOUNT;
                IF v_filas <> 1 THEN
                  RAISE_APPLICATION_ERROR(-20999, 'Falta la ruta fija de prueba.');
                END IF;
              END;]');
  probar_api('gestionar incidencias por el paquete autorizado',
           q'[BEGIN pkg_b2_gestion_incidencias.verificar_incidencia(-1, 'baja', 'J-00000000-0', 'No existe'); END;]');
  negar('actualizar una ruta dinámica',
        q'[DECLARE v_filas PLS_INTEGER; BEGIN
             UPDATE ruta SET duracion_estimada = duracion_estimada
              WHERE nombre_estado = 'Distrito Capital'
                AND nombre_municipio = 'Libertador'
                AND nombre_ruta = 'Ruta Centro Accesible';
             v_filas := SQL%ROWCOUNT;
             IF v_filas = 0 THEN
               RAISE_APPLICATION_ERROR(-20999, 'Falta la ruta dinámica de prueba.');
             END IF;
           END;]');
  negar('modificar la composición de una ruta dinámica',
        q'[DECLARE v_filas PLS_INTEGER; BEGIN
             UPDATE compone SET orden = orden
              WHERE nombre_estado = 'Distrito Capital'
                AND nombre_municipio = 'Libertador'
                AND nombre_ruta = 'Ruta Centro Accesible';
             v_filas := SQL%ROWCOUNT;
             IF v_filas = 0 THEN
               RAISE_APPLICATION_ERROR(-20999, 'Falta la composición dinámica de prueba.');
             END IF;
           END;]');
  negar('registrar incidencias como ente de turismo',
        q'[INSERT INTO incidencia (estado) VALUES ('preliminar') ]');
  negar('ejecutar lógica interna de integridad',
        q'[BEGIN pkg_b2_integridad.validar_parada('NO_EXISTE'); END;]');
  DBMS_OUTPUT.PUT_LINE('Resumen APP_ENTE: ' || v_ok || ' correctas, ' || v_mal || ' con fallo.');
END;
/

-- ======================= 4. GUÍA =======================
CONNECT app_guia/&clave_demo@&dsn
ALTER SESSION SET CURRENT_SCHEMA = rutas;

DECLARE
  v_ok  PLS_INTEGER := 0;
  v_mal PLS_INTEGER := 0;

  PROCEDURE permitir_error_datos(p_titulo VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    ROLLBACK;
    v_ok := v_ok + 1;
    DBMS_OUTPUT.PUT_LINE('OK     PERMITIDO  ' || p_titulo);
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      IF SQLCODE IN (-1031, -942) THEN
        v_mal := v_mal + 1;
        DBMS_OUTPUT.PUT_LINE('FALLO  PERMITIDO  ' || p_titulo || ' -> ' || SQLERRM);
      ELSE
        v_ok := v_ok + 1;
        DBMS_OUTPUT.PUT_LINE('OK     PERMITIDO  ' || p_titulo ||
          ' (la operación llegó a validación de datos)');
      END IF;
  END permitir_error_datos;

  PROCEDURE negar(p_titulo VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    ROLLBACK;
    v_mal := v_mal + 1;
    DBMS_OUTPUT.PUT_LINE('FALLO  BLOQUEADO  ' || p_titulo || ' -> no fue bloqueado');
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      IF SQLCODE IN (-1031, -942, -6550, -41900) THEN
        v_ok := v_ok + 1;
        DBMS_OUTPUT.PUT_LINE('OK     BLOQUEADO  ' || p_titulo);
      ELSE
        v_mal := v_mal + 1;
        DBMS_OUTPUT.PUT_LINE('FALLO  BLOQUEADO  ' || p_titulo || ' -> ' || SQLERRM);
      END IF;
  END negar;
BEGIN
  permitir_error_datos('reportar incidencias como guía',
        q'[INSERT INTO incidencia (numero_reporte) VALUES (-1)]');
  negar('modificar incidencias directamente',
        q'[UPDATE incidencia SET narrativa = narrativa WHERE 1 = 0]');
  negar('gestionar rutas dinámicas como guía',
        q'[BEGIN pkg_b2_rutas.eliminar_ruta_dinamica('No existe', 'No existe', 'No existe'); END;]');
  DBMS_OUTPUT.PUT_LINE('Resumen APP_GUIA: ' || v_ok || ' correctas, ' || v_mal || ' con fallo.');
END;
/
