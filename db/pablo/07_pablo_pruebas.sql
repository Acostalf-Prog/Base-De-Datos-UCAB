-- =====================================================================
-- RutasVenezuela · Segunda Entrega · Sistemas de Bases de Datos (UCAB)
-- Script 07 · Pruebas funcionales del Bloque 2
-- Autoría: Pablo Morillo
-- Ejecutar como RUTAS después de los scripts 01-05 y 90 de los bloques.
-- Resultado esperado: todas las pruebas OK y 0 fallos.
-- Cada prueba revierte sus cambios con ROLLBACK TO.
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
WHENEVER SQLERROR EXIT SQL.SQLCODE

DECLARE
  v_ok  PLS_INTEGER := 0;
  v_mal PLS_INTEGER := 0;

  PROCEDURE probar(
    p_regla       IN VARCHAR2,
    p_titulo      IN VARCHAR2,
    p_sql         IN VARCHAR2,
    p_codigo      IN PLS_INTEGER,
    p_texto       IN VARCHAR2
  ) IS
    v_codigo PLS_INTEGER := 0;
    v_error  VARCHAR2(2000);
  BEGIN
    SAVEPOINT prueba_b2;
    BEGIN
      EXECUTE IMMEDIATE p_sql;
    EXCEPTION
      WHEN OTHERS THEN
        v_codigo := SQLCODE;
        v_error := SQLERRM;
    END;
    ROLLBACK TO prueba_b2;

    IF v_codigo = p_codigo
       AND INSTR(UPPER(NVL(v_error, '')), UPPER(p_texto)) > 0 THEN
      v_ok := v_ok + 1;
      DBMS_OUTPUT.PUT_LINE('OK     ' || p_regla || ' · ' || p_titulo);
    ELSE
      v_mal := v_mal + 1;
      DBMS_OUTPUT.PUT_LINE('FALLO  ' || p_regla || ' · ' || p_titulo ||
        ' -> esperado SQLCODE ' || p_codigo || ' / ' || p_texto);
      IF v_codigo = 0 THEN
        DBMS_OUTPUT.PUT_LINE('         La operación fue aceptada.');
      ELSE
        DBMS_OUTPUT.PUT_LINE('         ' ||
          REPLACE(SUBSTR(v_error, 1, 180), CHR(10), ' '));
      END IF;
    END IF;
  END probar;

  PROCEDURE probar_valida(
    p_titulo IN VARCHAR2,
    p_sql    IN VARCHAR2
  ) IS
    v_error VARCHAR2(2000);
  BEGIN
    SAVEPOINT prueba_b2;
    BEGIN
      EXECUTE IMMEDIATE p_sql;
    EXCEPTION
      WHEN OTHERS THEN
        v_error := SQLERRM;
    END;
    ROLLBACK TO prueba_b2;

    IF v_error IS NULL THEN
      v_ok := v_ok + 1;
      DBMS_OUTPUT.PUT_LINE('OK     operación válida · ' || p_titulo);
    ELSE
      v_mal := v_mal + 1;
      DBMS_OUTPUT.PUT_LINE('FALLO  operación válida · ' || p_titulo ||
        ' -> ' || REPLACE(SUBSTR(v_error, 1, 180), CHR(10), ' '));
    END IF;
  END probar_valida;

BEGIN
  DBMS_OUTPUT.PUT_LINE('=== Reglas programadas: operación inválida debe rechazarse ===');

  probar('RR-11', 'la secuencia de puntos no admite saltos',
    q'[UPDATE compone
          SET orden = orden + 10
        WHERE nombre_estado = 'Distrito Capital'
          AND nombre_municipio = 'Libertador'
          AND nombre_ruta = 'Casco Histórico'
          AND orden = (SELECT MAX(orden) FROM compone
                        WHERE nombre_estado = 'Distrito Capital'
                          AND nombre_municipio = 'Libertador'
                          AND nombre_ruta = 'Casco Histórico')]',
    -20011, 'RR-11:');

  probar('RR-12', 'una ruta dinámica debe incluir al menos un hito',
    q'[BEGIN
         pkg_b2_rutas.reemplazar_composicion(
           'Distrito Capital', 'Libertador', 'Ruta Centro Accesible', '2104|2105');
       END;]',
    -20012, 'RR-12:');

  probar('RR-15', 'los tramos de una vía deben ser consecutivos',
    q'[UPDATE tramo_de_via
          SET numero_tramo = numero_tramo + 10
        WHERE nombre_estado = 'Distrito Capital'
          AND nombre_municipio = 'Libertador'
          AND nombre_via = 'Avenida Universidad'
          AND numero_tramo = (SELECT MAX(numero_tramo) FROM tramo_de_via
                               WHERE nombre_estado = 'Distrito Capital'
                                 AND nombre_municipio = 'Libertador'
                                 AND nombre_via = 'Avenida Universidad')]',
    -20015, 'RR-15:');

  probar('RR-16', 'no se cierra la única vía habilitada de una parada activa',
    q'[UPDATE via
          SET estado = 'cierre total por mantenimiento'
        WHERE nombre_estado = 'Distrito Capital'
          AND nombre_municipio = 'Libertador'
          AND nombre_via = 'Avenida Universidad']',
    -20016, 'RR-16:');

  probar('RR-18', 'la prórroga debe superar la fecha estimada vigente',
    q'[DECLARE
         v_numero incidencia.numero_reporte%TYPE;
       BEGIN
         SELECT numero_reporte INTO v_numero
           FROM incidencia
          WHERE id_reportante = 3005 AND estado = 'preliminar';
         INSERT INTO incidencia_prorroga
           (numero_reporte, justificacion, nueva_fecha_estimada)
         VALUES
           (v_numero, 'Prórroga de prueba inválida', TRUNC(SYSDATE) + 6);
       END;]',
    -20018, 'RR-18:');

  probar('RR-19', 'un reporte preliminar debe provenir de visitante o guía',
    q'[UPDATE incidencia
          SET id_reportante = 3001
        WHERE id_reportante = 3005 AND estado = 'preliminar']',
    -20019, 'RR-19:');

  probar('RR-20', 'una incidencia resuelta requiere funcionario cerrador',
    q'[UPDATE incidencia
          SET estado = 'resuelta'
        WHERE id_reportante = 3008 AND estado = 'activa']',
    -20020, 'RR-20:');

  probar('RR-21', 'una incidencia activa vencida requiere prórroga vigente',
    q'[UPDATE incidencia
          SET fecha_estimada_resolucion = TRUNC(SYSDATE) - 1
        WHERE id_reportante = 3008 AND estado = 'activa']',
    -20021, 'RR-21:');

  probar('RR-22', 'solo la institución custodio cierra incidencias de hitos',
    q'[DECLARE
         v_id_elemento elemento_afectable.id_elemento_afectable%TYPE;
         v_rif         funcionario_publico.rif_institucion%TYPE;
         v_funcionario funcionario_publico.nombre_funcionario%TYPE;
       BEGIN
         INSERT INTO elemento_afectable (id_elemento_afectable)
         VALUES (NULL)
         RETURNING id_elemento_afectable INTO v_id_elemento;

         UPDATE hito
            SET id_elemento_afectable = v_id_elemento
          WHERE nombre_estado = 'Distrito Capital'
            AND nombre_municipio = 'Libertador'
            AND nombre_parroquia = 'Catedral'
            AND nombre_hito LIKE 'Plaza%';

         SELECT id_elemento_afectable INTO v_id_elemento
           FROM hito
          WHERE nombre_estado = 'Distrito Capital'
            AND nombre_municipio = 'Libertador'
            AND nombre_parroquia = 'Catedral'
            AND nombre_hito = 'Plaza Bolívar de Caracas';

         SELECT fp.rif_institucion, fp.nombre_funcionario
           INTO v_rif, v_funcionario
           FROM funcionario_publico fp
          WHERE NOT EXISTS (
                  SELECT 1
                    FROM custodia c
                    JOIN hito h
                      ON h.nombre_estado = c.nombre_estado
                     AND h.nombre_municipio = c.nombre_municipio
                     AND h.nombre_parroquia = c.nombre_parroquia
                     AND h.nombre_hito = c.nombre_hito
                   WHERE h.id_elemento_afectable = v_id_elemento
                     AND c.rif_institucion = fp.rif_institucion)
            AND ROWNUM = 1;

         INSERT INTO incidencia (
           estado, severidad, narrativa, fecha_hora_deteccion,
           fecha_estimada_resolucion, id_elemento_afectable, id_reportante,
           cerrador_rif_institucion, cerrador_nombre_funcionario
         ) VALUES (
           'resuelta', 'baja', 'Prueba transaccional RR-22',
           TRUNC(SYSDATE) - 2, TRUNC(SYSDATE) - 1,
           v_id_elemento, 3001, v_rif, v_funcionario
         );
       END;]',
    -20022, 'RR-22:');

  probar('RR-35', 'toda ruta debe desplegarse sobre al menos una vía',
    q'[DELETE FROM se_despliega
        WHERE ruta_nombre_estado = 'Distrito Capital'
          AND ruta_nombre_municipio = 'Libertador'
          AND ruta_nombre_ruta = 'Casco Histórico']',
    -20035, 'RR-35:');

  probar('RR-36', 'toda ruta debe tener al menos dos puntos',
    q'[DELETE FROM compone
        WHERE nombre_estado = 'Distrito Capital'
          AND nombre_municipio = 'Libertador'
          AND nombre_ruta = 'Casco Histórico']',
    -20036, 'RR-36:');

  probar('RR-37', 'toda parada debe conectarse con una vía',
    q'[DELETE FROM conecta WHERE codigo_oficial = 'P-DC-002']',
    -20037, 'RR-37:');

  probar('RR-38', 'toda ruta debe ser exactamente fija o dinámica',
    q'[DELETE FROM ruta_fija
        WHERE nombre_estado = 'Distrito Capital'
          AND nombre_municipio = 'Libertador'
          AND nombre_ruta = 'Casco Histórico']',
    -20038, 'RR-38:');

  probar('RR-39', 'todo elemento afectable debe pertenecer a un subtipo',
    q'[UPDATE via
          SET id_elemento_afectable = NULL
        WHERE nombre_estado = 'Distrito Capital'
          AND nombre_municipio = 'Libertador'
          AND nombre_via = 'Avenida Universidad']',
    -20039, 'RR-39:');

  probar('RR-40', 'todo punto debe pertenecer a un hito o a una parada',
    q'[UPDATE parada_de_transporte
          SET id_punto_de_ruta = NULL
        WHERE codigo_oficial = 'P-DC-002']',
    -20040, 'RR-40:');

  DBMS_OUTPUT.PUT_LINE('');
  DBMS_OUTPUT.PUT_LINE('=== Restricciones declarativas ===');

  probar('RR-10 / CK_RUTA_DURACION', 'duración de ruta mayor que cero',
    q'[UPDATE ruta SET duracion_estimada = 0
        WHERE nombre_estado = 'Distrito Capital'
          AND nombre_municipio = 'Libertador'
          AND nombre_ruta = 'Casco Histórico']',
    -2290, 'CK_RUTA_DURACION');

  probar('RR-13 / CK_VIA_TIPO', 'tipo de vía perteneciente al catálogo',
    q'[UPDATE via SET tipo = 'autopista'
        WHERE nombre_estado = 'Distrito Capital'
          AND nombre_municipio = 'Libertador'
          AND nombre_via = 'Avenida Universidad']',
    -2290, 'CK_VIA_TIPO');

  probar('RR-14 / CK_VIA_MODO', 'modo de recorrido perteneciente al catálogo',
    q'[INSERT INTO via_modo_recorrido
         (nombre_estado, nombre_municipio, nombre_via, modo_recorrido)
       VALUES
         ('Distrito Capital', 'Libertador', 'Avenida Universidad', 'patineta')]',
    -2290, 'CK_VIA_MODO');

  probar('RR-17 / CK_PARADA_VALORES', 'valores básicos de la parada dentro de rango',
    q'[UPDATE parada_de_transporte SET frecuencia_paso = 0
        WHERE codigo_oficial = 'P-DC-002']',
    -2290, 'CK_PARADA_VALORES');

  probar('RR-18 / CK_PRORROGA_JUSTIFICACION', 'la justificación no puede estar vacía',
    q'[DECLARE
         v_numero incidencia.numero_reporte%TYPE;
       BEGIN
         SELECT numero_reporte INTO v_numero
           FROM incidencia
          WHERE id_reportante = 3005 AND estado = 'preliminar';
         INSERT INTO incidencia_prorroga
           (numero_reporte, justificacion, nueva_fecha_estimada)
         VALUES (v_numero, '   ', TRUNC(SYSDATE) + 8);
       END;]',
    -2290, 'CK_PRORROGA_JUSTIFICACION');

  probar('CK_INCIDENCIA_FECHAS', 'la fecha estimada no puede preceder la detección',
    q'[UPDATE incidencia
          SET fecha_estimada_resolucion = fecha_hora_deteccion - 1
        WHERE id_reportante = 3005 AND estado = 'preliminar']',
    -2290, 'CK_INCIDENCIA_FECHAS');

  DBMS_OUTPUT.PUT_LINE('');
  DBMS_OUTPUT.PUT_LINE('=== Operaciones válidas ===');

  probar_valida('reemplazo de composición que conserva puntos y orden',
    q'[BEGIN
         pkg_b2_rutas.reemplazar_composicion(
           'Distrito Capital', 'Libertador', 'Ruta Centro Accesible',
           '2101|2104|2102|2105');
       END;]');

  probar_valida('verificación de un reporte preliminar',
    q'[DECLARE
         v_numero incidencia.numero_reporte%TYPE;
       BEGIN
         SELECT numero_reporte INTO v_numero
           FROM incidencia
          WHERE id_reportante = 3005 AND estado = 'preliminar';
         pkg_b2_integridad.verificar_incidencia(
           v_numero, 'media', 'G-20001234-1', 'Carlos Eduardo Mendoza');
       END;]');

  probar_valida('reordenamiento directo de puntos en una ruta (clave diferible)',
    q'[UPDATE compone
          SET orden = CASE orden WHEN 1 THEN 2 WHEN 2 THEN 1 ELSE orden END
        WHERE nombre_estado = 'Distrito Capital'
          AND nombre_municipio = 'Libertador'
          AND nombre_ruta = 'Casco Histórico'
          AND orden IN (1, 2)]');

  probar_valida('reordenamiento de tramos sin romper la secuencia RR-15',
    q'[UPDATE tramo_de_via
          SET numero_tramo = CASE numero_tramo
            WHEN 1 THEN 2 WHEN 2 THEN 1 ELSE numero_tramo END
        WHERE nombre_estado = 'Distrito Capital'
          AND nombre_municipio = 'Libertador'
          AND nombre_via = 'Avenida Universidad'
          AND numero_tramo IN (1, 2)]');

  probar_valida('eliminación de un tramo intermedio con renumeración consecutiva',
    q'[BEGIN
         pkg_b2_infraestructura.eliminar_tramo(
           'Distrito Capital', 'Libertador', 'Calle Oeste 2', 1);
       END;]');

  probar_valida('creación de vía con su primer tramo consecutivo',
    q'[BEGIN
         pkg_b2_infraestructura.crear_via(
           'Distrito Capital', 'Libertador', 'Vía temporal F06',
           'calle', 'Asfalto', 'habilitada');
         pkg_b2_integridad.validar_tramos(
           'Distrito Capital', 'Libertador', 'Vía temporal F06');
       END;]');

  probar_valida('incidencia con detección con hora y fecha estimada el mismo día (RR-18)',
    q'[INSERT INTO incidencia (
         estado, severidad, narrativa, fecha_hora_deteccion,
         fecha_estimada_resolucion, id_elemento_afectable, id_reportante
       ) VALUES (
         'preliminar', 'baja', 'Prueba fecha mismo día con hora.',
         TRUNC(SYSDATE) + 12/24, TRUNC(SYSDATE), 2201, 3005
       )]');

  probar_valida('auditoría del Bloque 2 sin violaciones',
    q'[BEGIN pkg_b2_integridad.validar_bloque; END;]');

  DBMS_OUTPUT.PUT_LINE('');
  DBMS_OUTPUT.PUT_LINE('Resumen: ' || v_ok || ' correctas, ' ||
                       v_mal || ' con fallo.');
  IF v_mal > 0 THEN
    RAISE_APPLICATION_ERROR(-20999,
      'Fallaron ' || v_mal || ' pruebas funcionales del Bloque 2.');
  END IF;
END;
/
