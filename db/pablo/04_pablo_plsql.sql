-- =====================================================================
-- RutasVenezuela · Segunda Entrega · Sistemas de Bases de Datos (UCAB)
-- Script 04 · Integridad explícita PL/SQL del Bloque 2
-- Autoría: Pablo Morillo
-- Ejecutar DESPUÉS de los scripts 01, 02, 03 y 90.
-- Consultar V_B2_VIOLACIONES o ejecutar VALIDAR_BLOQUE antes de confirmar cambios
-- que afecten participaciones o relaciones con tablas de otros bloques.
-- =====================================================================

SET DEFINE OFF

CREATE OR REPLACE PACKAGE pkg_b2_integridad AS
  PROCEDURE validar_compone(
    p_estado    IN ruta.nombre_estado%TYPE,
    p_municipio IN ruta.nombre_municipio%TYPE,
    p_ruta      IN ruta.nombre_ruta%TYPE);
  PROCEDURE validar_despliegue(
    p_estado    IN ruta.nombre_estado%TYPE,
    p_municipio IN ruta.nombre_municipio%TYPE,
    p_ruta      IN ruta.nombre_ruta%TYPE);
  PROCEDURE validar_tipo_ruta(
    p_estado    IN ruta.nombre_estado%TYPE,
    p_municipio IN ruta.nombre_municipio%TYPE,
    p_ruta      IN ruta.nombre_ruta%TYPE);
  PROCEDURE validar_acceso_tipo_ruta(
    p_estado    IN ruta.nombre_estado%TYPE,
    p_municipio IN ruta.nombre_municipio%TYPE,
    p_ruta      IN ruta.nombre_ruta%TYPE);
  PROCEDURE validar_tramos(
    p_estado    IN via.nombre_estado%TYPE,
    p_municipio IN via.nombre_municipio%TYPE,
    p_via       IN via.nombre_via%TYPE);
  PROCEDURE validar_parada(p_codigo IN parada_de_transporte.codigo_oficial%TYPE);
  PROCEDURE validar_cierre_via(
    p_estado    IN via.nombre_estado%TYPE,
    p_municipio IN via.nombre_municipio%TYPE,
    p_via       IN via.nombre_via%TYPE);
  PROCEDURE validar_elemento(p_id IN elemento_afectable.id_elemento_afectable%TYPE);
  PROCEDURE validar_punto(p_id IN punto_de_ruta.id_punto_de_ruta%TYPE);
  PROCEDURE registrar_composicion_ruta(
    p_estado    IN ruta.nombre_estado%TYPE,
    p_municipio IN ruta.nombre_municipio%TYPE,
    p_ruta      IN ruta.nombre_ruta%TYPE,
    p_puntos    IN VARCHAR2);
  PROCEDURE validar_incidencia(
    p_numero_reporte         IN incidencia.numero_reporte%TYPE,
    p_estado                 IN incidencia.estado%TYPE,
    p_fecha_estimada         IN incidencia.fecha_estimada_resolucion%TYPE,
    p_id_elemento_afectable  IN incidencia.id_elemento_afectable%TYPE,
    p_id_reportante          IN incidencia.id_reportante%TYPE,
    p_verificador_rif        IN incidencia.verificador_rif_institucion%TYPE,
    p_verificador_nombre     IN incidencia.verificador_nombre_funcionario%TYPE,
    p_cerrador_rif           IN incidencia.cerrador_rif_institucion%TYPE,
    p_cerrador_nombre        IN incidencia.cerrador_nombre_funcionario%TYPE);
  PROCEDURE validar_prorroga(p_numero_reporte IN incidencia.numero_reporte%TYPE);
  PROCEDURE prorrogar_incidencia(
    p_numero_reporte       IN incidencia.numero_reporte%TYPE,
    p_nueva_fecha_estimada IN incidencia_prorroga.nueva_fecha_estimada%TYPE,
    p_justificacion        IN incidencia_prorroga.justificacion%TYPE);
  PROCEDURE verificar_incidencia(
    p_numero_reporte     IN incidencia.numero_reporte%TYPE,
    p_severidad          IN incidencia.severidad%TYPE,
    p_rif_institucion    IN incidencia.verificador_rif_institucion%TYPE,
    p_nombre_funcionario IN incidencia.verificador_nombre_funcionario%TYPE);
  PROCEDURE cerrar_incidencia(
    p_numero_reporte     IN incidencia.numero_reporte%TYPE,
    p_rif_institucion    IN incidencia.cerrador_rif_institucion%TYPE,
    p_nombre_funcionario IN incidencia.cerrador_nombre_funcionario%TYPE);
  PROCEDURE validar_bloque;
END pkg_b2_integridad;
/
SHOW ERRORS PACKAGE pkg_b2_integridad

CREATE OR REPLACE VIEW v_b2_violaciones AS
SELECT CAST('RR-11' AS VARCHAR2(10)) AS regla,
       CAST('COMPONE' AS VARCHAR2(30)) AS entidad,
       CAST(r.nombre_estado || '/' || r.nombre_municipio || '/' || r.nombre_ruta AS VARCHAR2(4000)) AS clave,
       CAST('La secuencia de puntos no comienza en 1 o tiene saltos' AS VARCHAR2(200)) AS detalle
  FROM ruta r
 WHERE NOT EXISTS (
         SELECT 1 FROM compone c
          WHERE c.nombre_estado = r.nombre_estado
            AND c.nombre_municipio = r.nombre_municipio
            AND c.nombre_ruta = r.nombre_ruta
            AND c.orden = 1)
    OR EXISTS (
         SELECT 1 FROM compone c
          WHERE c.nombre_estado = r.nombre_estado
            AND c.nombre_municipio = r.nombre_municipio
            AND c.nombre_ruta = r.nombre_ruta
            AND c.orden > 1
            AND NOT EXISTS (
              SELECT 1 FROM compone anterior
               WHERE anterior.nombre_estado = c.nombre_estado
                 AND anterior.nombre_municipio = c.nombre_municipio
                 AND anterior.nombre_ruta = c.nombre_ruta
                 AND anterior.orden = c.orden - 1))
UNION ALL
SELECT CAST('RR-12' AS VARCHAR2(10)), CAST('RUTA' AS VARCHAR2(30)),
       CAST(r.nombre_estado || '/' || r.nombre_municipio || '/' || r.nombre_ruta AS VARCHAR2(4000)),
       CAST('La ruta no incluye ningún hito entre sus puntos' AS VARCHAR2(200))
  FROM ruta r
 WHERE NOT EXISTS (
         SELECT 1
           FROM compone c
           JOIN hito h ON h.id_punto_de_ruta = c.id_punto_de_ruta
          WHERE c.nombre_estado = r.nombre_estado
            AND c.nombre_municipio = r.nombre_municipio
            AND c.nombre_ruta = r.nombre_ruta)
UNION ALL
SELECT CAST('RR-15' AS VARCHAR2(10)), CAST('VIA' AS VARCHAR2(30)),
       CAST(v.nombre_estado || '/' || v.nombre_municipio || '/' || v.nombre_via AS VARCHAR2(4000)),
       CAST('Los tramos no comienzan en 1 o no son consecutivos' AS VARCHAR2(200))
  FROM via v
 WHERE NOT EXISTS (
         SELECT 1 FROM tramo_de_via t
          WHERE t.nombre_estado = v.nombre_estado
            AND t.nombre_municipio = v.nombre_municipio
            AND t.nombre_via = v.nombre_via
            AND t.numero_tramo = 1)
    OR (SELECT COUNT(*) FROM tramo_de_via t
         WHERE t.nombre_estado = v.nombre_estado
           AND t.nombre_municipio = v.nombre_municipio
           AND t.nombre_via = v.nombre_via)
       <>
       (SELECT NVL(MAX(t.numero_tramo), 0) FROM tramo_de_via t
         WHERE t.nombre_estado = v.nombre_estado
           AND t.nombre_municipio = v.nombre_municipio
           AND t.nombre_via = v.nombre_via)
UNION ALL
SELECT CAST('RR-16' AS VARCHAR2(10)), CAST('PARADA_DE_TRANSPORTE' AS VARCHAR2(30)),
       CAST(p.codigo_oficial AS VARCHAR2(4000)),
       CAST('La parada activa no está conectada a una vía habilitada' AS VARCHAR2(200))
  FROM parada_de_transporte p
 WHERE p.estado_disponibilidad = 'activa'
   AND NOT EXISTS (
         SELECT 1
           FROM conecta c
           JOIN via v ON v.nombre_estado = c.nombre_estado
                     AND v.nombre_municipio = c.nombre_municipio
                     AND v.nombre_via = c.nombre_via
          WHERE c.codigo_oficial = p.codigo_oficial
            AND v.estado = 'habilitada')
UNION ALL
SELECT CAST('RR-18' AS VARCHAR2(10)), CAST('INCIDENCIA_PRORROGA' AS VARCHAR2(30)),
       CAST(TO_CHAR(p.numero_reporte) || '/' || TO_CHAR(p.nueva_fecha_estimada, 'YYYY-MM-DD HH24:MI:SS') AS VARCHAR2(4000)),
       CAST('La prórroga no supera la fecha estimada vigente o no tiene justificación' AS VARCHAR2(200))
  FROM incidencia_prorroga p
  JOIN incidencia i ON i.numero_reporte = p.numero_reporte
 WHERE p.nueva_fecha_estimada <= i.fecha_estimada_resolucion
    OR TRIM(p.justificacion) IS NULL
UNION ALL
SELECT CAST('RR-19' AS VARCHAR2(10)), CAST('INCIDENCIA' AS VARCHAR2(30)),
       CAST(TO_CHAR(i.numero_reporte) AS VARCHAR2(4000)),
       CAST('El estado preliminar no corresponde al origen y verificación del reporte' AS VARCHAR2(200))
  FROM incidencia i
 WHERE (i.estado = 'preliminar'
        AND (i.verificador_rif_institucion IS NOT NULL
             OR (NOT EXISTS (SELECT 1 FROM visitante v WHERE v.id_reportante = i.id_reportante)
                 AND NOT EXISTS (SELECT 1 FROM guia_o_baquiano g WHERE g.id_reportante = i.id_reportante))))
    OR (i.estado <> 'preliminar'
        AND i.verificador_rif_institucion IS NULL
        AND (EXISTS (SELECT 1 FROM visitante v WHERE v.id_reportante = i.id_reportante)
             OR EXISTS (SELECT 1 FROM guia_o_baquiano g WHERE g.id_reportante = i.id_reportante)))
UNION ALL
SELECT CAST('RR-20' AS VARCHAR2(10)), CAST('INCIDENCIA' AS VARCHAR2(30)),
       CAST(TO_CHAR(i.numero_reporte) AS VARCHAR2(4000)),
       CAST('El estado resuelto debe corresponder a un cierre oficial' AS VARCHAR2(200))
  FROM incidencia i
 WHERE (i.estado = 'resuelta' AND i.cerrador_rif_institucion IS NULL)
    OR (i.estado <> 'resuelta' AND i.cerrador_rif_institucion IS NOT NULL)
UNION ALL
SELECT CAST('RR-21' AS VARCHAR2(10)), CAST('INCIDENCIA' AS VARCHAR2(30)),
       CAST(TO_CHAR(i.numero_reporte) AS VARCHAR2(4000)),
       CAST('La incidencia activa venció y no tiene una prórroga vigente' AS VARCHAR2(200))
  FROM incidencia i
 WHERE i.estado = 'activa'
   AND i.fecha_estimada_resolucion < TRUNC(SYSDATE)
   AND NOT EXISTS (
         SELECT 1 FROM incidencia_prorroga p
          WHERE p.numero_reporte = i.numero_reporte
            AND p.nueva_fecha_estimada >= TRUNC(SYSDATE))
UNION ALL
SELECT CAST('RR-22' AS VARCHAR2(10)), CAST('INCIDENCIA' AS VARCHAR2(30)),
       CAST(TO_CHAR(i.numero_reporte) AS VARCHAR2(4000)),
       CAST('La institución que cerró la incidencia no custodia el hito afectado' AS VARCHAR2(200))
  FROM incidencia i
  JOIN hito h ON h.id_elemento_afectable = i.id_elemento_afectable
 WHERE i.cerrador_rif_institucion IS NOT NULL
   AND NOT EXISTS (
         SELECT 1 FROM custodia c
          WHERE c.nombre_estado = h.nombre_estado
            AND c.nombre_municipio = h.nombre_municipio
            AND c.nombre_parroquia = h.nombre_parroquia
            AND c.nombre_hito = h.nombre_hito
            AND c.rif_institucion = i.cerrador_rif_institucion)
UNION ALL
SELECT CAST('RR-35' AS VARCHAR2(10)), CAST('RUTA' AS VARCHAR2(30)),
       CAST(r.nombre_estado || '/' || r.nombre_municipio || '/' || r.nombre_ruta AS VARCHAR2(4000)),
       CAST('La ruta no está desplegada sobre ninguna vía' AS VARCHAR2(200))
  FROM ruta r
 WHERE NOT EXISTS (
         SELECT 1 FROM se_despliega s
          WHERE s.ruta_nombre_estado = r.nombre_estado
            AND s.ruta_nombre_municipio = r.nombre_municipio
            AND s.ruta_nombre_ruta = r.nombre_ruta)
UNION ALL
SELECT CAST('RR-36' AS VARCHAR2(10)), CAST('RUTA' AS VARCHAR2(30)),
       CAST(r.nombre_estado || '/' || r.nombre_municipio || '/' || r.nombre_ruta AS VARCHAR2(4000)),
       CAST('La ruta tiene menos de dos puntos' AS VARCHAR2(200))
  FROM ruta r
 WHERE (SELECT COUNT(*) FROM compone c
         WHERE c.nombre_estado = r.nombre_estado
           AND c.nombre_municipio = r.nombre_municipio
           AND c.nombre_ruta = r.nombre_ruta) < 2
UNION ALL
SELECT CAST('RR-37' AS VARCHAR2(10)), CAST('PARADA_DE_TRANSPORTE' AS VARCHAR2(30)),
       CAST(p.codigo_oficial AS VARCHAR2(4000)),
       CAST('La parada no está conectada a ninguna vía' AS VARCHAR2(200))
  FROM parada_de_transporte p
 WHERE NOT EXISTS (
         SELECT 1 FROM conecta c WHERE c.codigo_oficial = p.codigo_oficial)
UNION ALL
SELECT CAST('RR-38' AS VARCHAR2(10)), CAST('RUTA' AS VARCHAR2(30)),
       CAST(r.nombre_estado || '/' || r.nombre_municipio || '/' || r.nombre_ruta AS VARCHAR2(4000)),
       CAST('La ruta debe ser fija o dinámica, pero no ambas' AS VARCHAR2(200))
  FROM ruta r
 WHERE (SELECT COUNT(*) FROM ruta_fija f
         WHERE f.nombre_estado = r.nombre_estado
           AND f.nombre_municipio = r.nombre_municipio
           AND f.nombre_ruta = r.nombre_ruta)
     + (SELECT COUNT(*) FROM ruta_dinamica d
         WHERE d.nombre_estado = r.nombre_estado
           AND d.nombre_municipio = r.nombre_municipio
           AND d.nombre_ruta = r.nombre_ruta) <> 1
UNION ALL
SELECT CAST('RR-39' AS VARCHAR2(10)), CAST('ELEMENTO_AFECTABLE' AS VARCHAR2(30)),
       CAST(TO_CHAR(e.id_elemento_afectable) AS VARCHAR2(4000)),
       CAST('El elemento debe pertenecer exactamente a un hito, vía o tramo' AS VARCHAR2(200))
  FROM elemento_afectable e
 WHERE (SELECT COUNT(*) FROM hito h
         WHERE h.id_elemento_afectable = e.id_elemento_afectable)
     + (SELECT COUNT(*) FROM via v
         WHERE v.id_elemento_afectable = e.id_elemento_afectable)
     + (SELECT COUNT(*) FROM tramo_de_via t
         WHERE t.id_elemento_afectable = e.id_elemento_afectable) <> 1
UNION ALL
SELECT CAST('RR-40' AS VARCHAR2(10)), CAST('PUNTO_DE_RUTA' AS VARCHAR2(30)),
       CAST(TO_CHAR(p.id_punto_de_ruta) AS VARCHAR2(4000)),
       CAST('El punto debe pertenecer exactamente a un hito o parada' AS VARCHAR2(200))
  FROM punto_de_ruta p
 WHERE (SELECT COUNT(*) FROM hito h
         WHERE h.id_punto_de_ruta = p.id_punto_de_ruta)
     + (SELECT COUNT(*) FROM parada_de_transporte q
         WHERE q.id_punto_de_ruta = p.id_punto_de_ruta) <> 1;

CREATE OR REPLACE PACKAGE BODY pkg_b2_integridad AS

  PROCEDURE validar_compone(
    p_estado    IN ruta.nombre_estado%TYPE,
    p_municipio IN ruta.nombre_municipio%TYPE,
    p_ruta      IN ruta.nombre_ruta%TYPE) IS
    v_existe_ruta PLS_INTEGER;
    v_total       PLS_INTEGER;
    v_min_orden   PLS_INTEGER;
    v_max_orden   PLS_INTEGER;
    v_hitos       PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO v_existe_ruta
      FROM ruta
     WHERE nombre_estado = p_estado
       AND nombre_municipio = p_municipio
       AND nombre_ruta = p_ruta;
    IF v_existe_ruta = 0 THEN RETURN; END IF;

    SELECT COUNT(*), NVL(MIN(orden), 0), NVL(MAX(orden), 0)
      INTO v_total, v_min_orden, v_max_orden
      FROM compone
     WHERE nombre_estado = p_estado
       AND nombre_municipio = p_municipio
       AND nombre_ruta = p_ruta;

    IF v_total < 2 THEN
      RAISE_APPLICATION_ERROR(-20036,
        'RR-36: toda ruta debe tener al menos dos puntos.');
    END IF;
    IF v_min_orden <> 1 OR v_max_orden <> v_total THEN
      RAISE_APPLICATION_ERROR(-20011,
        'RR-11: el orden de los puntos debe comenzar en 1 y no tener saltos.');
    END IF;

    SELECT COUNT(*) INTO v_hitos
      FROM compone c
      JOIN hito h ON h.id_punto_de_ruta = c.id_punto_de_ruta
     WHERE c.nombre_estado = p_estado
       AND c.nombre_municipio = p_municipio
       AND c.nombre_ruta = p_ruta;
    IF v_hitos = 0 THEN
      RAISE_APPLICATION_ERROR(-20012,
        'RR-12: toda ruta debe incluir al menos un hito.');
    END IF;
  END validar_compone;

  PROCEDURE validar_despliegue(
    p_estado    IN ruta.nombre_estado%TYPE,
    p_municipio IN ruta.nombre_municipio%TYPE,
    p_ruta      IN ruta.nombre_ruta%TYPE) IS
    v_existe_ruta PLS_INTEGER;
    v_total       PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO v_existe_ruta
      FROM ruta
     WHERE nombre_estado = p_estado
       AND nombre_municipio = p_municipio
       AND nombre_ruta = p_ruta;
    IF v_existe_ruta = 0 THEN RETURN; END IF;
    SELECT COUNT(*) INTO v_total
      FROM se_despliega
     WHERE ruta_nombre_estado = p_estado
       AND ruta_nombre_municipio = p_municipio
       AND ruta_nombre_ruta = p_ruta;
    IF v_total = 0 THEN
      RAISE_APPLICATION_ERROR(-20035,
        'RR-35: toda ruta debe desplegarse sobre al menos una vía.');
    END IF;
  END validar_despliegue;

  PROCEDURE validar_tipo_ruta(
    p_estado    IN ruta.nombre_estado%TYPE,
    p_municipio IN ruta.nombre_municipio%TYPE,
    p_ruta      IN ruta.nombre_ruta%TYPE) IS
    v_existe_ruta PLS_INTEGER;
    v_fijas       PLS_INTEGER;
    v_dinamicas   PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO v_existe_ruta
      FROM ruta
     WHERE nombre_estado = p_estado
       AND nombre_municipio = p_municipio
       AND nombre_ruta = p_ruta;
    IF v_existe_ruta = 0 THEN RETURN; END IF;
    SELECT COUNT(*) INTO v_fijas
      FROM ruta_fija
     WHERE nombre_estado = p_estado
       AND nombre_municipio = p_municipio
       AND nombre_ruta = p_ruta;
    SELECT COUNT(*) INTO v_dinamicas
      FROM ruta_dinamica
     WHERE nombre_estado = p_estado
       AND nombre_municipio = p_municipio
       AND nombre_ruta = p_ruta;
    IF v_fijas + v_dinamicas <> 1 THEN
      RAISE_APPLICATION_ERROR(-20038,
        'RR-38: toda ruta debe ser exactamente fija o dinámica.');
    END IF;
  END validar_tipo_ruta;

  PROCEDURE validar_acceso_tipo_ruta(
    p_estado    IN ruta.nombre_estado%TYPE,
    p_municipio IN ruta.nombre_municipio%TYPE,
    p_ruta      IN ruta.nombre_ruta%TYPE) IS
    v_tipo_esperado VARCHAR2(10);
    v_existe        PLS_INTEGER;
    v_usuario       VARCHAR2(30) := SYS_CONTEXT('USERENV', 'SESSION_USER');
  BEGIN
    IF v_usuario = 'RUTAS' THEN
      RETURN;
    ELSIF v_usuario = 'APP_ADMINISTRADOR' THEN
      RETURN;  -- renombrado de categorías vía PKG_CATEGORIA (la cuenta no tiene permisos directos sobre TEMATIZA)
    ELSIF v_usuario = 'APP_ENTE' THEN
      v_tipo_esperado := 'FIJA';
    ELSIF v_usuario = 'APP_VISITANTE' THEN
      v_tipo_esperado := 'DINAMICA';
    ELSE
      RAISE_APPLICATION_ERROR(-20001,
        'La cuenta no puede administrar rutas.');
    END IF;

    IF v_tipo_esperado = 'FIJA' THEN
      SELECT COUNT(*) INTO v_existe
        FROM ruta_fija
       WHERE nombre_estado = p_estado
         AND nombre_municipio = p_municipio
         AND nombre_ruta = p_ruta;
    ELSE
      SELECT COUNT(*) INTO v_existe
        FROM ruta_dinamica
       WHERE nombre_estado = p_estado
         AND nombre_municipio = p_municipio
         AND nombre_ruta = p_ruta;
    END IF;

    IF v_existe = 0 THEN
      RAISE_APPLICATION_ERROR(-20001,
        'La ruta no pertenece al tipo administrado por esta cuenta.');
    END IF;
  END validar_acceso_tipo_ruta;

  PROCEDURE validar_tramos(
    p_estado    IN via.nombre_estado%TYPE,
    p_municipio IN via.nombre_municipio%TYPE,
    p_via       IN via.nombre_via%TYPE) IS
    v_existe_via PLS_INTEGER;
    v_total      PLS_INTEGER;
    v_min_tramo  PLS_INTEGER;
    v_max_tramo  PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO v_existe_via
      FROM via
     WHERE nombre_estado = p_estado
       AND nombre_municipio = p_municipio
       AND nombre_via = p_via;
    IF v_existe_via = 0 THEN RETURN; END IF;
    SELECT COUNT(*), NVL(MIN(numero_tramo), 0), NVL(MAX(numero_tramo), 0)
      INTO v_total, v_min_tramo, v_max_tramo
      FROM tramo_de_via
     WHERE nombre_estado = p_estado
       AND nombre_municipio = p_municipio
       AND nombre_via = p_via;
    IF v_total = 0 OR v_min_tramo <> 1 OR v_max_tramo <> v_total THEN
      RAISE_APPLICATION_ERROR(-20015,
        'RR-15: toda vía debe tener tramos numerados consecutivamente desde 1.');
    END IF;
  END validar_tramos;

  PROCEDURE validar_parada(p_codigo IN parada_de_transporte.codigo_oficial%TYPE) IS
    v_estado parada_de_transporte.estado_disponibilidad%TYPE;
    v_total  PLS_INTEGER;
  BEGIN
    BEGIN
      SELECT estado_disponibilidad INTO v_estado
        FROM parada_de_transporte
       WHERE codigo_oficial = p_codigo;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN RETURN;
    END;

    SELECT COUNT(*) INTO v_total
      FROM conecta
     WHERE codigo_oficial = p_codigo;
    IF v_total = 0 THEN
      RAISE_APPLICATION_ERROR(-20037,
        'RR-37: toda parada de transporte debe conectarse con al menos una vía.');
    END IF;

    IF v_estado = 'activa' THEN
      SELECT COUNT(*) INTO v_total
        FROM conecta c
        JOIN via v ON v.nombre_estado = c.nombre_estado
                  AND v.nombre_municipio = c.nombre_municipio
                  AND v.nombre_via = c.nombre_via
       WHERE c.codigo_oficial = p_codigo
         AND v.estado = 'habilitada';
      IF v_total = 0 THEN
        RAISE_APPLICATION_ERROR(-20016,
          'RR-16: toda parada activa debe conectarse con una vía habilitada.');
      END IF;
    END IF;
  END validar_parada;

  PROCEDURE validar_cierre_via(
    p_estado    IN via.nombre_estado%TYPE,
    p_municipio IN via.nombre_municipio%TYPE,
    p_via       IN via.nombre_via%TYPE) IS
    v_paradas PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO v_paradas
      FROM parada_de_transporte p
     WHERE p.estado_disponibilidad = 'activa'
       AND EXISTS (
             SELECT 1 FROM conecta c
              WHERE c.codigo_oficial = p.codigo_oficial
                AND c.nombre_estado = p_estado
                AND c.nombre_municipio = p_municipio
                AND c.nombre_via = p_via)
       AND NOT EXISTS (
             SELECT 1
               FROM conecta c
               JOIN via v ON v.nombre_estado = c.nombre_estado
                         AND v.nombre_municipio = c.nombre_municipio
                         AND v.nombre_via = c.nombre_via
              WHERE c.codigo_oficial = p.codigo_oficial
                AND v.estado = 'habilitada');
    IF v_paradas > 0 THEN
      RAISE_APPLICATION_ERROR(-20016,
        'RR-16: no se puede cerrar la única vía habilitada de una parada activa.');
    END IF;
  END validar_cierre_via;

  PROCEDURE validar_elemento(p_id IN elemento_afectable.id_elemento_afectable%TYPE) IS
    v_existe PLS_INTEGER;
    v_total  PLS_INTEGER;
  BEGIN
    IF p_id IS NULL THEN RETURN; END IF;
    SELECT COUNT(*) INTO v_existe
      FROM elemento_afectable
     WHERE id_elemento_afectable = p_id;
    IF v_existe = 0 THEN RETURN; END IF;

    SELECT (SELECT COUNT(*) FROM hito h WHERE h.id_elemento_afectable = p_id)
         + (SELECT COUNT(*) FROM via v WHERE v.id_elemento_afectable = p_id)
         + (SELECT COUNT(*) FROM tramo_de_via t WHERE t.id_elemento_afectable = p_id)
      INTO v_total
      FROM dual;
    IF v_total <> 1 THEN
      RAISE_APPLICATION_ERROR(-20039,
        'RR-39: todo elemento afectable debe pertenecer exactamente a un hito, vía o tramo.');
    END IF;
  END validar_elemento;

  PROCEDURE validar_punto(p_id IN punto_de_ruta.id_punto_de_ruta%TYPE) IS
    v_existe PLS_INTEGER;
    v_total  PLS_INTEGER;
  BEGIN
    IF p_id IS NULL THEN RETURN; END IF;
    SELECT COUNT(*) INTO v_existe
      FROM punto_de_ruta
     WHERE id_punto_de_ruta = p_id;
    IF v_existe = 0 THEN RETURN; END IF;

    SELECT (SELECT COUNT(*) FROM hito h WHERE h.id_punto_de_ruta = p_id)
         + (SELECT COUNT(*) FROM parada_de_transporte p WHERE p.id_punto_de_ruta = p_id)
      INTO v_total
      FROM dual;
    IF v_total <> 1 THEN
      RAISE_APPLICATION_ERROR(-20040,
        'RR-40: todo punto de ruta debe pertenecer exactamente a un hito o parada.');
    END IF;
  END validar_punto;

  PROCEDURE registrar_composicion_ruta(
    p_estado    IN ruta.nombre_estado%TYPE,
    p_municipio IN ruta.nombre_municipio%TYPE,
    p_ruta      IN ruta.nombre_ruta%TYPE,
    p_puntos    IN VARCHAR2) IS
    v_existentes PLS_INTEGER;
  BEGIN
    IF p_puntos IS NULL OR NOT REGEXP_LIKE(p_puntos, '^[0-9]+(\|[0-9]+)*$') THEN
      RAISE_APPLICATION_ERROR(-20001,
        'Use una lista de IDs de puntos separados por |, por ejemplo 12|15|21.');
    END IF;

    SELECT COUNT(*) INTO v_existentes
      FROM compone
     WHERE nombre_estado = p_estado
       AND nombre_municipio = p_municipio
       AND nombre_ruta = p_ruta;
    IF v_existentes > 0 THEN
      RAISE_APPLICATION_ERROR(-20001,
        'La ruta ya tiene composición; esta operación registra la composición inicial completa.');
    END IF;

    INSERT INTO compone
      (nombre_estado, nombre_municipio, nombre_ruta, id_punto_de_ruta, orden)
    SELECT p_estado,
           p_municipio,
           p_ruta,
           TO_NUMBER(REGEXP_SUBSTR(p_puntos, '[^|]+', 1, LEVEL)),
           LEVEL
      FROM dual
    CONNECT BY REGEXP_SUBSTR(p_puntos, '[^|]+', 1, LEVEL) IS NOT NULL;
  END registrar_composicion_ruta;

  PROCEDURE validar_incidencia(
    p_numero_reporte         IN incidencia.numero_reporte%TYPE,
    p_estado                 IN incidencia.estado%TYPE,
    p_fecha_estimada         IN incidencia.fecha_estimada_resolucion%TYPE,
    p_id_elemento_afectable  IN incidencia.id_elemento_afectable%TYPE,
    p_id_reportante          IN incidencia.id_reportante%TYPE,
    p_verificador_rif        IN incidencia.verificador_rif_institucion%TYPE,
    p_verificador_nombre     IN incidencia.verificador_nombre_funcionario%TYPE,
    p_cerrador_rif           IN incidencia.cerrador_rif_institucion%TYPE,
    p_cerrador_nombre        IN incidencia.cerrador_nombre_funcionario%TYPE) IS
    v_fuente_usuario PLS_INTEGER;
    v_prorrogas      PLS_INTEGER;
    v_hito           PLS_INTEGER;
    v_custodia       PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO v_fuente_usuario
      FROM dual
     WHERE EXISTS (SELECT 1 FROM visitante v WHERE v.id_reportante = p_id_reportante)
        OR EXISTS (SELECT 1 FROM guia_o_baquiano g WHERE g.id_reportante = p_id_reportante);

    IF ((v_fuente_usuario > 0 AND p_verificador_rif IS NULL) AND p_estado <> 'preliminar')
       OR ((v_fuente_usuario = 0 OR p_verificador_rif IS NOT NULL) AND p_estado = 'preliminar') THEN
      RAISE_APPLICATION_ERROR(-20019,
        'RR-19: un reporte preliminar debe provenir de visitante o guía y no estar verificado.');
    END IF;

    IF (p_estado = 'resuelta' AND p_cerrador_rif IS NULL)
       OR (p_estado <> 'resuelta' AND p_cerrador_rif IS NOT NULL) THEN
      RAISE_APPLICATION_ERROR(-20020,
        'RR-20: una incidencia está resuelta si y solo si fue cerrada por un funcionario.');
    END IF;

    SELECT COUNT(*) INTO v_prorrogas
      FROM incidencia_prorroga p
     WHERE p.numero_reporte = p_numero_reporte
       AND p.nueva_fecha_estimada <= p_fecha_estimada;
    IF v_prorrogas > 0 THEN
      RAISE_APPLICATION_ERROR(-20018,
        'RR-18: la fecha estimada vigente debe ser anterior a todas sus prórrogas.');
    END IF;

    IF p_estado = 'activa' AND p_fecha_estimada < TRUNC(SYSDATE) THEN
      SELECT COUNT(*) INTO v_prorrogas
        FROM incidencia_prorroga p
       WHERE p.numero_reporte = p_numero_reporte
         AND p.nueva_fecha_estimada >= TRUNC(SYSDATE);
      IF v_prorrogas = 0 THEN
        RAISE_APPLICATION_ERROR(-20021,
          'RR-21: una incidencia activa vencida necesita una prórroga aún vigente.');
      END IF;
    END IF;

    IF p_cerrador_rif IS NOT NULL THEN
      SELECT COUNT(*) INTO v_hito
        FROM hito h
       WHERE h.id_elemento_afectable = p_id_elemento_afectable;
      IF v_hito > 0 THEN
        SELECT COUNT(*) INTO v_custodia
          FROM hito h
          JOIN custodia c ON c.nombre_estado = h.nombre_estado
                         AND c.nombre_municipio = h.nombre_municipio
                         AND c.nombre_parroquia = h.nombre_parroquia
                         AND c.nombre_hito = h.nombre_hito
         WHERE h.id_elemento_afectable = p_id_elemento_afectable
           AND c.rif_institucion = p_cerrador_rif;
        IF v_custodia = 0 THEN
          RAISE_APPLICATION_ERROR(-20022,
            'RR-22: solo puede cerrar la incidencia una institución que custodia el hito afectado.');
        END IF;
      END IF;
    END IF;
  END validar_incidencia;

  PROCEDURE validar_prorroga(p_numero_reporte IN incidencia.numero_reporte%TYPE) IS
    v_estado        incidencia.estado%TYPE;
    v_fecha_estimada incidencia.fecha_estimada_resolucion%TYPE;
    v_invalidas     PLS_INTEGER;
    v_vigentes      PLS_INTEGER;
  BEGIN
    BEGIN
      SELECT estado, fecha_estimada_resolucion
        INTO v_estado, v_fecha_estimada
        FROM incidencia
       WHERE numero_reporte = p_numero_reporte;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN RETURN;
    END;

    SELECT COUNT(*) INTO v_invalidas
      FROM incidencia_prorroga p
     WHERE p.numero_reporte = p_numero_reporte
       AND (p.nueva_fecha_estimada <= v_fecha_estimada
            OR TRIM(p.justificacion) IS NULL);
    IF v_invalidas > 0 THEN
      RAISE_APPLICATION_ERROR(-20018,
        'RR-18: cada prórroga debe superar la fecha estimada vigente y tener justificación.');
    END IF;

    IF v_estado = 'activa' AND v_fecha_estimada < TRUNC(SYSDATE) THEN
      SELECT COUNT(*) INTO v_vigentes
        FROM incidencia_prorroga p
       WHERE p.numero_reporte = p_numero_reporte
         AND p.nueva_fecha_estimada >= TRUNC(SYSDATE);
      IF v_vigentes = 0 THEN
        RAISE_APPLICATION_ERROR(-20021,
          'RR-21: una incidencia activa vencida necesita una prórroga aún vigente.');
      END IF;
    END IF;
  END validar_prorroga;

  PROCEDURE prorrogar_incidencia(
    p_numero_reporte       IN incidencia.numero_reporte%TYPE,
    p_nueva_fecha_estimada IN incidencia_prorroga.nueva_fecha_estimada%TYPE,
    p_justificacion        IN incidencia_prorroga.justificacion%TYPE) IS
  BEGIN
    INSERT INTO incidencia_prorroga
      (numero_reporte, justificacion, nueva_fecha_estimada)
    VALUES
      (p_numero_reporte, p_justificacion, p_nueva_fecha_estimada);
  END prorrogar_incidencia;

  PROCEDURE verificar_incidencia(
    p_numero_reporte     IN incidencia.numero_reporte%TYPE,
    p_severidad          IN incidencia.severidad%TYPE,
    p_rif_institucion    IN incidencia.verificador_rif_institucion%TYPE,
    p_nombre_funcionario IN incidencia.verificador_nombre_funcionario%TYPE) IS
  BEGIN
    UPDATE incidencia
       SET estado = 'activa',
           severidad = p_severidad,
           verificador_rif_institucion = p_rif_institucion,
           verificador_nombre_funcionario = p_nombre_funcionario
     WHERE numero_reporte = p_numero_reporte
       AND estado = 'preliminar'
       AND verificador_rif_institucion IS NULL;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20001,
        'La incidencia no existe, ya fue verificada o no está en estado preliminar.');
    END IF;
  END verificar_incidencia;

  PROCEDURE cerrar_incidencia(
    p_numero_reporte     IN incidencia.numero_reporte%TYPE,
    p_rif_institucion    IN incidencia.cerrador_rif_institucion%TYPE,
    p_nombre_funcionario IN incidencia.cerrador_nombre_funcionario%TYPE) IS
  BEGIN
    UPDATE incidencia
       SET estado = 'resuelta',
           cerrador_rif_institucion = p_rif_institucion,
           cerrador_nombre_funcionario = p_nombre_funcionario
     WHERE numero_reporte = p_numero_reporte
       AND estado = 'activa'
       AND cerrador_rif_institucion IS NULL;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20020,
        'RR-20: solo una incidencia activa y aún no cerrada puede resolverse.');
    END IF;
  END cerrar_incidencia;

  PROCEDURE validar_bloque IS
    v_total PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO v_total FROM v_b2_violaciones;
    IF v_total > 0 THEN
      RAISE_APPLICATION_ERROR(-20001,
        'El Bloque 2 presenta ' || v_total ||
        ' violaciones; consulte V_B2_VIOLACIONES antes de confirmar la transacción.');
    END IF;
  END validar_bloque;

END pkg_b2_integridad;
/
SHOW ERRORS PACKAGE BODY pkg_b2_integridad

CREATE OR REPLACE PACKAGE pkg_b2_gestion_incidencias AS
  PROCEDURE prorrogar_incidencia(
    p_numero_reporte       IN incidencia.numero_reporte%TYPE,
    p_nueva_fecha_estimada IN incidencia_prorroga.nueva_fecha_estimada%TYPE,
    p_justificacion        IN incidencia_prorroga.justificacion%TYPE);
  PROCEDURE verificar_incidencia(
    p_numero_reporte     IN incidencia.numero_reporte%TYPE,
    p_severidad          IN incidencia.severidad%TYPE,
    p_rif_institucion    IN incidencia.verificador_rif_institucion%TYPE,
    p_nombre_funcionario IN incidencia.verificador_nombre_funcionario%TYPE);
  PROCEDURE cerrar_incidencia(
    p_numero_reporte     IN incidencia.numero_reporte%TYPE,
    p_rif_institucion    IN incidencia.cerrador_rif_institucion%TYPE,
    p_nombre_funcionario IN incidencia.cerrador_nombre_funcionario%TYPE);
END pkg_b2_gestion_incidencias;
/
SHOW ERRORS PACKAGE pkg_b2_gestion_incidencias

CREATE OR REPLACE PACKAGE BODY pkg_b2_gestion_incidencias AS
  PROCEDURE prorrogar_incidencia(
    p_numero_reporte       IN incidencia.numero_reporte%TYPE,
    p_nueva_fecha_estimada IN incidencia_prorroga.nueva_fecha_estimada%TYPE,
    p_justificacion        IN incidencia_prorroga.justificacion%TYPE) IS
  BEGIN
    pkg_b2_integridad.prorrogar_incidencia(
      p_numero_reporte, p_nueva_fecha_estimada, p_justificacion);
  END prorrogar_incidencia;

  PROCEDURE verificar_incidencia(
    p_numero_reporte     IN incidencia.numero_reporte%TYPE,
    p_severidad          IN incidencia.severidad%TYPE,
    p_rif_institucion    IN incidencia.verificador_rif_institucion%TYPE,
    p_nombre_funcionario IN incidencia.verificador_nombre_funcionario%TYPE) IS
  BEGIN
    pkg_b2_integridad.verificar_incidencia(
      p_numero_reporte, p_severidad, p_rif_institucion, p_nombre_funcionario);
  END verificar_incidencia;

  PROCEDURE cerrar_incidencia(
    p_numero_reporte     IN incidencia.numero_reporte%TYPE,
    p_rif_institucion    IN incidencia.cerrador_rif_institucion%TYPE,
    p_nombre_funcionario IN incidencia.cerrador_nombre_funcionario%TYPE) IS
  BEGIN
    pkg_b2_integridad.cerrar_incidencia(
      p_numero_reporte, p_rif_institucion, p_nombre_funcionario);
  END cerrar_incidencia;
END pkg_b2_gestion_incidencias;
/
SHOW ERRORS PACKAGE BODY pkg_b2_gestion_incidencias

CREATE OR REPLACE PACKAGE pkg_b2_rutas AS
  FUNCTION operacion_controlada RETURN BOOLEAN;
  PROCEDURE crear_ruta_dinamica(
    p_estado          IN ruta.nombre_estado%TYPE,
    p_municipio       IN ruta.nombre_municipio%TYPE,
    p_nombre          IN ruta.nombre_ruta%TYPE,
    p_duracion        IN ruta.duracion_estimada%TYPE,
    p_horario_inicio  IN ruta.mejor_horario_inicio%TYPE,
    p_dificultad      IN ruta.nivel_dificultad%TYPE,
    p_tipo_documento  IN ruta_dinamica.tipo_documento%TYPE,
    p_numero_documento IN ruta_dinamica.numero_documento%TYPE,
    p_puntos          IN VARCHAR2);
  PROCEDURE actualizar_ruta_dinamica(
    p_estado         IN ruta.nombre_estado%TYPE,
    p_municipio      IN ruta.nombre_municipio%TYPE,
    p_nombre         IN ruta.nombre_ruta%TYPE,
    p_duracion       IN ruta.duracion_estimada%TYPE,
    p_horario_inicio IN ruta.mejor_horario_inicio%TYPE,
    p_dificultad     IN ruta.nivel_dificultad%TYPE);
  PROCEDURE reemplazar_composicion(
    p_estado    IN ruta.nombre_estado%TYPE,
    p_municipio IN ruta.nombre_municipio%TYPE,
    p_nombre    IN ruta.nombre_ruta%TYPE,
    p_puntos    IN VARCHAR2);
  PROCEDURE agregar_categoria(
    p_estado    IN ruta.nombre_estado%TYPE,
    p_municipio IN ruta.nombre_municipio%TYPE,
    p_nombre    IN ruta.nombre_ruta%TYPE,
    p_categoria IN tematiza.nombre_categoria%TYPE);
  PROCEDURE quitar_categoria(
    p_estado    IN ruta.nombre_estado%TYPE,
    p_municipio IN ruta.nombre_municipio%TYPE,
    p_nombre    IN ruta.nombre_ruta%TYPE,
    p_categoria IN tematiza.nombre_categoria%TYPE);
  PROCEDURE agregar_guia(
    p_estado          IN ruta.nombre_estado%TYPE,
    p_municipio       IN ruta.nombre_municipio%TYPE,
    p_nombre          IN ruta.nombre_ruta%TYPE,
    p_codigo_licencia IN acompana.codigo_licencia%TYPE,
    p_rtn             IN acompana.rtn%TYPE);
  PROCEDURE retirar_guia(
    p_estado          IN ruta.nombre_estado%TYPE,
    p_municipio       IN ruta.nombre_municipio%TYPE,
    p_nombre          IN ruta.nombre_ruta%TYPE,
    p_codigo_licencia IN acompana.codigo_licencia%TYPE,
    p_rtn             IN acompana.rtn%TYPE);
  PROCEDURE agregar_via(
    p_estado        IN ruta.nombre_estado%TYPE,
    p_municipio     IN ruta.nombre_municipio%TYPE,
    p_nombre        IN ruta.nombre_ruta%TYPE,
    p_via_estado    IN via.nombre_estado%TYPE,
    p_via_municipio IN via.nombre_municipio%TYPE,
    p_via_nombre    IN via.nombre_via%TYPE);
  PROCEDURE quitar_via(
    p_estado        IN ruta.nombre_estado%TYPE,
    p_municipio     IN ruta.nombre_municipio%TYPE,
    p_nombre        IN ruta.nombre_ruta%TYPE,
    p_via_estado    IN via.nombre_estado%TYPE,
    p_via_municipio IN via.nombre_municipio%TYPE,
    p_via_nombre    IN via.nombre_via%TYPE);
  PROCEDURE eliminar_ruta_dinamica(
    p_estado    IN ruta.nombre_estado%TYPE,
    p_municipio IN ruta.nombre_municipio%TYPE,
    p_nombre    IN ruta.nombre_ruta%TYPE);
END pkg_b2_rutas;
/
SHOW ERRORS PACKAGE pkg_b2_rutas

CREATE OR REPLACE PACKAGE BODY pkg_b2_rutas AS
  g_operacion_controlada BOOLEAN := FALSE;

  FUNCTION operacion_controlada RETURN BOOLEAN IS
  BEGIN
    RETURN g_operacion_controlada;
  END operacion_controlada;

  PROCEDURE crear_ruta_dinamica(
    p_estado           IN ruta.nombre_estado%TYPE,
    p_municipio        IN ruta.nombre_municipio%TYPE,
    p_nombre           IN ruta.nombre_ruta%TYPE,
    p_duracion         IN ruta.duracion_estimada%TYPE,
    p_horario_inicio   IN ruta.mejor_horario_inicio%TYPE,
    p_dificultad       IN ruta.nivel_dificultad%TYPE,
    p_tipo_documento   IN ruta_dinamica.tipo_documento%TYPE,
    p_numero_documento IN ruta_dinamica.numero_documento%TYPE,
    p_puntos           IN VARCHAR2) IS
    v_id_obj ruta.id_objeto_evaluable%TYPE;
  BEGIN
    SAVEPOINT b2_crear_ruta;
    INSERT INTO objeto_evaluable (id_objeto_evaluable)
    VALUES (NULL)
    RETURNING id_objeto_evaluable INTO v_id_obj;

    INSERT INTO ruta (
      nombre_estado, nombre_municipio, nombre_ruta, duracion_estimada,
      mejor_horario_inicio, nivel_dificultad, id_objeto_evaluable
    ) VALUES (
      p_estado, p_municipio, p_nombre, p_duracion,
      p_horario_inicio, p_dificultad, v_id_obj
    );

    INSERT INTO ruta_dinamica (
      nombre_estado, nombre_municipio, nombre_ruta,
      tipo_documento, numero_documento
    ) VALUES (
      p_estado, p_municipio, p_nombre,
      p_tipo_documento, p_numero_documento
    );

    pkg_b2_integridad.registrar_composicion_ruta(
      p_estado, p_municipio, p_nombre, p_puntos);
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK TO b2_crear_ruta;
      RAISE;
  END crear_ruta_dinamica;

  PROCEDURE actualizar_ruta_dinamica(
    p_estado         IN ruta.nombre_estado%TYPE,
    p_municipio      IN ruta.nombre_municipio%TYPE,
    p_nombre         IN ruta.nombre_ruta%TYPE,
    p_duracion       IN ruta.duracion_estimada%TYPE,
    p_horario_inicio IN ruta.mejor_horario_inicio%TYPE,
    p_dificultad     IN ruta.nivel_dificultad%TYPE) IS
  BEGIN
    UPDATE ruta r
       SET duracion_estimada = p_duracion,
           mejor_horario_inicio = p_horario_inicio,
           nivel_dificultad = p_dificultad
     WHERE r.nombre_estado = p_estado
       AND r.nombre_municipio = p_municipio
       AND r.nombre_ruta = p_nombre
       AND EXISTS (
         SELECT 1
           FROM ruta_dinamica d
          WHERE d.nombre_estado = r.nombre_estado
            AND d.nombre_municipio = r.nombre_municipio
            AND d.nombre_ruta = r.nombre_ruta
       );
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20001,
        'La ruta dinámica indicada no existe.');
    END IF;
  END actualizar_ruta_dinamica;

  PROCEDURE reemplazar_composicion(
    p_estado    IN ruta.nombre_estado%TYPE,
    p_municipio IN ruta.nombre_municipio%TYPE,
    p_nombre    IN ruta.nombre_ruta%TYPE,
    p_puntos    IN VARCHAR2) IS
    v_existe PLS_INTEGER;
  BEGIN
    SAVEPOINT b2_reemplazar_composicion;
    IF p_puntos IS NULL OR NOT REGEXP_LIKE(p_puntos, '^[0-9]+(\|[0-9]+)*$') THEN
      RAISE_APPLICATION_ERROR(-20001,
        'Use una lista de IDs de puntos separados por |, por ejemplo 12|15|21.');
    END IF;

    BEGIN
      SELECT 1 INTO v_existe
        FROM ruta_dinamica
       WHERE nombre_estado = p_estado
         AND nombre_municipio = p_municipio
         AND nombre_ruta = p_nombre
       FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20001,
          'La ruta dinámica indicada no existe.');
    END;

    g_operacion_controlada := TRUE;
    DELETE FROM compone
     WHERE nombre_estado = p_estado
       AND nombre_municipio = p_municipio
       AND nombre_ruta = p_nombre;
    INSERT INTO compone (
      nombre_estado, nombre_municipio, nombre_ruta, id_punto_de_ruta, orden
    )
    SELECT p_estado,
           p_municipio,
           p_nombre,
           TO_NUMBER(REGEXP_SUBSTR(p_puntos, '[^|]+', 1, LEVEL)),
           LEVEL
      FROM dual
    CONNECT BY REGEXP_SUBSTR(p_puntos, '[^|]+', 1, LEVEL) IS NOT NULL;
    g_operacion_controlada := FALSE;
    pkg_b2_integridad.validar_compone(p_estado, p_municipio, p_nombre);
  EXCEPTION
    WHEN OTHERS THEN
      g_operacion_controlada := FALSE;
      ROLLBACK TO b2_reemplazar_composicion;
      RAISE;
  END reemplazar_composicion;

  PROCEDURE agregar_categoria(
    p_estado    IN ruta.nombre_estado%TYPE,
    p_municipio IN ruta.nombre_municipio%TYPE,
    p_nombre    IN ruta.nombre_ruta%TYPE,
    p_categoria IN tematiza.nombre_categoria%TYPE) IS
    v_existe PLS_INTEGER;
  BEGIN
    BEGIN
      SELECT 1 INTO v_existe
        FROM ruta_dinamica
       WHERE nombre_estado = p_estado
         AND nombre_municipio = p_municipio
         AND nombre_ruta = p_nombre
       FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20001,
          'La ruta dinámica indicada no existe.');
    END;
    INSERT INTO tematiza (
      nombre_estado, nombre_municipio, nombre_ruta, nombre_categoria
    ) VALUES (
      p_estado, p_municipio, p_nombre, p_categoria
    );
  END agregar_categoria;

  PROCEDURE quitar_categoria(
    p_estado    IN ruta.nombre_estado%TYPE,
    p_municipio IN ruta.nombre_municipio%TYPE,
    p_nombre    IN ruta.nombre_ruta%TYPE,
    p_categoria IN tematiza.nombre_categoria%TYPE) IS
  BEGIN
    DELETE FROM tematiza
     WHERE nombre_estado = p_estado
       AND nombre_municipio = p_municipio
       AND nombre_ruta = p_nombre
       AND nombre_categoria = p_categoria
       AND EXISTS (
         SELECT 1
           FROM ruta_dinamica d
          WHERE d.nombre_estado = tematiza.nombre_estado
            AND d.nombre_municipio = tematiza.nombre_municipio
            AND d.nombre_ruta = tematiza.nombre_ruta
       );
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20001,
        'La categoría indicada no existe en la ruta dinámica.');
    END IF;
  END quitar_categoria;

  PROCEDURE agregar_guia(
    p_estado          IN ruta.nombre_estado%TYPE,
    p_municipio       IN ruta.nombre_municipio%TYPE,
    p_nombre          IN ruta.nombre_ruta%TYPE,
    p_codigo_licencia IN acompana.codigo_licencia%TYPE,
    p_rtn             IN acompana.rtn%TYPE) IS
    v_existe PLS_INTEGER;
  BEGIN
    SELECT 1 INTO v_existe
      FROM ruta_dinamica
     WHERE nombre_estado = p_estado
       AND nombre_municipio = p_municipio
       AND nombre_ruta = p_nombre
     FOR UPDATE;

    INSERT INTO acompana (
      nombre_estado, nombre_municipio, nombre_ruta, codigo_licencia, rtn
    ) VALUES (
      p_estado, p_municipio, p_nombre, p_codigo_licencia, p_rtn
    );
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20001,
        'La ruta dinámica indicada no existe.');
  END agregar_guia;

  PROCEDURE retirar_guia(
    p_estado          IN ruta.nombre_estado%TYPE,
    p_municipio       IN ruta.nombre_municipio%TYPE,
    p_nombre          IN ruta.nombre_ruta%TYPE,
    p_codigo_licencia IN acompana.codigo_licencia%TYPE,
    p_rtn             IN acompana.rtn%TYPE) IS
  BEGIN
    DELETE FROM acompana a
     WHERE a.nombre_estado = p_estado
       AND a.nombre_municipio = p_municipio
       AND a.nombre_ruta = p_nombre
       AND a.codigo_licencia = p_codigo_licencia
       AND a.rtn = p_rtn
       AND EXISTS (
         SELECT 1
           FROM ruta_dinamica d
          WHERE d.nombre_estado = a.nombre_estado
            AND d.nombre_municipio = a.nombre_municipio
            AND d.nombre_ruta = a.nombre_ruta
       );
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20001,
        'La adscripción de guía en esa ruta dinámica no existe.');
    END IF;
  END retirar_guia;

  PROCEDURE agregar_via(
    p_estado        IN ruta.nombre_estado%TYPE,
    p_municipio     IN ruta.nombre_municipio%TYPE,
    p_nombre        IN ruta.nombre_ruta%TYPE,
    p_via_estado    IN via.nombre_estado%TYPE,
    p_via_municipio IN via.nombre_municipio%TYPE,
    p_via_nombre    IN via.nombre_via%TYPE) IS
    v_existe PLS_INTEGER;
  BEGIN
    SELECT 1 INTO v_existe
      FROM ruta_dinamica
     WHERE nombre_estado = p_estado
       AND nombre_municipio = p_municipio
       AND nombre_ruta = p_nombre
     FOR UPDATE;

    INSERT INTO se_despliega (
      ruta_nombre_estado, ruta_nombre_municipio, ruta_nombre_ruta,
      via_nombre_estado, via_nombre_municipio, via_nombre_via
    ) VALUES (
      p_estado, p_municipio, p_nombre,
      p_via_estado, p_via_municipio, p_via_nombre
    );
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20001,
        'La ruta dinámica indicada no existe.');
  END agregar_via;

  PROCEDURE quitar_via(
    p_estado        IN ruta.nombre_estado%TYPE,
    p_municipio     IN ruta.nombre_municipio%TYPE,
    p_nombre        IN ruta.nombre_ruta%TYPE,
    p_via_estado    IN via.nombre_estado%TYPE,
    p_via_municipio IN via.nombre_municipio%TYPE,
    p_via_nombre    IN via.nombre_via%TYPE) IS
  BEGIN
    DELETE FROM se_despliega s
     WHERE s.ruta_nombre_estado = p_estado
       AND s.ruta_nombre_municipio = p_municipio
       AND s.ruta_nombre_ruta = p_nombre
       AND s.via_nombre_estado = p_via_estado
       AND s.via_nombre_municipio = p_via_municipio
       AND s.via_nombre_via = p_via_nombre
       AND EXISTS (
         SELECT 1
           FROM ruta_dinamica d
          WHERE d.nombre_estado = s.ruta_nombre_estado
            AND d.nombre_municipio = s.ruta_nombre_municipio
            AND d.nombre_ruta = s.ruta_nombre_ruta
       );
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20001,
        'El despliegue sobre esa vía en la ruta dinámica no existe.');
    END IF;
  END quitar_via;

  PROCEDURE eliminar_ruta_dinamica(
    p_estado    IN ruta.nombre_estado%TYPE,
    p_municipio IN ruta.nombre_municipio%TYPE,
    p_nombre    IN ruta.nombre_ruta%TYPE) IS
    v_id_obj       ruta.id_objeto_evaluable%TYPE;
    v_dependencias PLS_INTEGER;
  BEGIN
    SAVEPOINT b2_eliminar_ruta;
    BEGIN
      SELECT r.id_objeto_evaluable INTO v_id_obj
        FROM ruta r
        JOIN ruta_dinamica d
          ON d.nombre_estado = r.nombre_estado
         AND d.nombre_municipio = r.nombre_municipio
         AND d.nombre_ruta = r.nombre_ruta
       WHERE r.nombre_estado = p_estado
         AND r.nombre_municipio = p_municipio
         AND r.nombre_ruta = p_nombre
       FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20001,
          'La ruta dinámica indicada no existe.');
    END;

    SELECT
      (SELECT COUNT(*) FROM acompana
        WHERE nombre_estado = p_estado
          AND nombre_municipio = p_municipio
          AND nombre_ruta = p_nombre)
      + (SELECT COUNT(*) FROM recorrido_realizado
          WHERE nombre_estado = p_estado
            AND nombre_municipio = p_municipio
            AND nombre_ruta = p_nombre)
      + (SELECT COUNT(*) FROM experiencia_promocional
          WHERE nombre_estado = p_estado
            AND nombre_municipio = p_municipio
            AND nombre_ruta = p_nombre)
      + (SELECT COUNT(*) FROM evaluacion
          WHERE id_objeto_evaluable = v_id_obj)
      INTO v_dependencias
      FROM dual;
    IF v_dependencias > 0 THEN
      RAISE_APPLICATION_ERROR(-20001,
        'No se puede eliminar la ruta dinámica porque tiene guías, recorridos, experiencias o evaluaciones asociadas.');
    END IF;

    g_operacion_controlada := TRUE;
    DELETE FROM ruta_din_pref_transporte
     WHERE nombre_estado = p_estado
       AND nombre_municipio = p_municipio
       AND nombre_ruta = p_nombre;
    DELETE FROM se_despliega
     WHERE ruta_nombre_estado = p_estado
       AND ruta_nombre_municipio = p_municipio
       AND ruta_nombre_ruta = p_nombre;
    DELETE FROM tematiza
     WHERE nombre_estado = p_estado
       AND nombre_municipio = p_municipio
       AND nombre_ruta = p_nombre;
    DELETE FROM compone
     WHERE nombre_estado = p_estado
       AND nombre_municipio = p_municipio
       AND nombre_ruta = p_nombre;
    DELETE FROM ruta_dinamica
     WHERE nombre_estado = p_estado
       AND nombre_municipio = p_municipio
       AND nombre_ruta = p_nombre;
    g_operacion_controlada := FALSE;
    DELETE FROM ruta
     WHERE nombre_estado = p_estado
       AND nombre_municipio = p_municipio
       AND nombre_ruta = p_nombre;
    IF v_id_obj IS NOT NULL THEN
      DELETE FROM objeto_evaluable
       WHERE id_objeto_evaluable = v_id_obj;
    END IF;
  EXCEPTION
    WHEN OTHERS THEN
      g_operacion_controlada := FALSE;
      ROLLBACK TO b2_eliminar_ruta;
      RAISE;
  END eliminar_ruta_dinamica;
END pkg_b2_rutas;
/
SHOW ERRORS PACKAGE BODY pkg_b2_rutas

CREATE OR REPLACE PACKAGE pkg_b2_infraestructura AS
  FUNCTION eliminacion_via RETURN BOOLEAN;
  FUNCTION eliminacion_tramo RETURN BOOLEAN;
  FUNCTION eliminacion_parada RETURN BOOLEAN;
  PROCEDURE crear_via(
    p_estado           IN via.nombre_estado%TYPE,
    p_municipio        IN via.nombre_municipio%TYPE,
    p_nombre           IN via.nombre_via%TYPE,
    p_tipo             IN via.tipo%TYPE,
    p_condicion_terreno IN via.condicion_terreno%TYPE,
    p_estado_via       IN via.estado%TYPE);
  PROCEDURE crear_tramo(
    p_estado       IN tramo_de_via.nombre_estado%TYPE,
    p_municipio    IN tramo_de_via.nombre_municipio%TYPE,
    p_nombre_via   IN tramo_de_via.nombre_via%TYPE,
    p_numero_tramo IN tramo_de_via.numero_tramo%TYPE);
  PROCEDURE crear_parada(
    p_codigo_oficial                IN parada_de_transporte.codigo_oficial%TYPE,
    p_nombre_parada                 IN parada_de_transporte.nombre_parada%TYPE,
    p_modalidad                     IN parada_de_transporte.modalidad%TYPE,
    p_nivel_accesibilidad           IN parada_de_transporte.nivel_accesibilidad%TYPE,
    p_estado_disponibilidad         IN parada_de_transporte.estado_disponibilidad%TYPE,
    p_tarifa_basica                 IN parada_de_transporte.tarifa_basica%TYPE,
    p_frecuencia_paso               IN parada_de_transporte.frecuencia_paso%TYPE,
    p_aforo_maximo                  IN parada_de_transporte.aforo_maximo%TYPE,
    p_latitud                       IN parada_de_transporte.latitud%TYPE,
    p_longitud                      IN parada_de_transporte.longitud%TYPE,
    p_elevacion                     IN parada_de_transporte.elevacion%TYPE,
    p_hora_apertura                 IN parada_de_transporte.hora_apertura_funcionamiento%TYPE,
    p_hora_cierre                   IN parada_de_transporte.hora_cierre_funcionamiento%TYPE);
  PROCEDURE eliminar_via(
    p_estado    IN via.nombre_estado%TYPE,
    p_municipio IN via.nombre_municipio%TYPE,
    p_nombre    IN via.nombre_via%TYPE);
  PROCEDURE eliminar_tramo(
    p_estado    IN tramo_de_via.nombre_estado%TYPE,
    p_municipio IN tramo_de_via.nombre_municipio%TYPE,
    p_nombre_via IN tramo_de_via.nombre_via%TYPE,
    p_numero_tramo IN tramo_de_via.numero_tramo%TYPE);
  PROCEDURE eliminar_parada(
    p_codigo IN parada_de_transporte.codigo_oficial%TYPE);
END pkg_b2_infraestructura;
/
SHOW ERRORS PACKAGE pkg_b2_infraestructura

CREATE OR REPLACE PACKAGE BODY pkg_b2_infraestructura AS
  g_eliminando_via BOOLEAN := FALSE;
  g_eliminando_tramo BOOLEAN := FALSE;
  g_eliminando_parada BOOLEAN := FALSE;

  FUNCTION eliminacion_via RETURN BOOLEAN IS
  BEGIN
    RETURN g_eliminando_via;
  END eliminacion_via;

  FUNCTION eliminacion_tramo RETURN BOOLEAN IS
  BEGIN
    RETURN g_eliminando_tramo;
  END eliminacion_tramo;

  FUNCTION eliminacion_parada RETURN BOOLEAN IS
  BEGIN
    RETURN g_eliminando_parada;
  END eliminacion_parada;

  PROCEDURE crear_via(
    p_estado            IN via.nombre_estado%TYPE,
    p_municipio         IN via.nombre_municipio%TYPE,
    p_nombre            IN via.nombre_via%TYPE,
    p_tipo              IN via.tipo%TYPE,
    p_condicion_terreno IN via.condicion_terreno%TYPE,
    p_estado_via        IN via.estado%TYPE) IS
    v_id via.id_elemento_afectable%TYPE;
  BEGIN
    SAVEPOINT b2_crear_via;
    INSERT INTO elemento_afectable (id_elemento_afectable)
    VALUES (NULL)
    RETURNING id_elemento_afectable INTO v_id;

    INSERT INTO via (
      nombre_estado, nombre_municipio, nombre_via, tipo,
      condicion_terreno, estado, id_elemento_afectable
    ) VALUES (
      p_estado, p_municipio, p_nombre, p_tipo,
      p_condicion_terreno, p_estado_via, v_id
    );

    crear_tramo(p_estado, p_municipio, p_nombre, 1);
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK TO b2_crear_via;
      RAISE;
  END crear_via;

  PROCEDURE crear_tramo(
    p_estado        IN tramo_de_via.nombre_estado%TYPE,
    p_municipio     IN tramo_de_via.nombre_municipio%TYPE,
    p_nombre_via    IN tramo_de_via.nombre_via%TYPE,
    p_numero_tramo  IN tramo_de_via.numero_tramo%TYPE) IS
    v_id tramo_de_via.id_elemento_afectable%TYPE;
  BEGIN
    SAVEPOINT b2_crear_tramo;
    INSERT INTO elemento_afectable (id_elemento_afectable)
    VALUES (NULL)
    RETURNING id_elemento_afectable INTO v_id;

    INSERT INTO tramo_de_via (
      nombre_estado, nombre_municipio, nombre_via,
      numero_tramo, id_elemento_afectable
    ) VALUES (
      p_estado, p_municipio, p_nombre_via, p_numero_tramo, v_id
    );
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK TO b2_crear_tramo;
      RAISE;
  END crear_tramo;

  PROCEDURE crear_parada(
    p_codigo_oficial        IN parada_de_transporte.codigo_oficial%TYPE,
    p_nombre_parada         IN parada_de_transporte.nombre_parada%TYPE,
    p_modalidad             IN parada_de_transporte.modalidad%TYPE,
    p_nivel_accesibilidad   IN parada_de_transporte.nivel_accesibilidad%TYPE,
    p_estado_disponibilidad IN parada_de_transporte.estado_disponibilidad%TYPE,
    p_tarifa_basica         IN parada_de_transporte.tarifa_basica%TYPE,
    p_frecuencia_paso       IN parada_de_transporte.frecuencia_paso%TYPE,
    p_aforo_maximo          IN parada_de_transporte.aforo_maximo%TYPE,
    p_latitud               IN parada_de_transporte.latitud%TYPE,
    p_longitud              IN parada_de_transporte.longitud%TYPE,
    p_elevacion             IN parada_de_transporte.elevacion%TYPE,
    p_hora_apertura         IN parada_de_transporte.hora_apertura_funcionamiento%TYPE,
    p_hora_cierre           IN parada_de_transporte.hora_cierre_funcionamiento%TYPE) IS
    v_punto parada_de_transporte.id_punto_de_ruta%TYPE;
  BEGIN
    SAVEPOINT b2_crear_parada;
    INSERT INTO punto_de_ruta (id_punto_de_ruta)
    VALUES (NULL)
    RETURNING id_punto_de_ruta INTO v_punto;

    INSERT INTO parada_de_transporte (
      codigo_oficial, nombre_parada, modalidad, nivel_accesibilidad,
      estado_disponibilidad, tarifa_basica, frecuencia_paso, aforo_maximo,
      latitud, longitud, elevacion, hora_apertura_funcionamiento,
      hora_cierre_funcionamiento, id_punto_de_ruta
    ) VALUES (
      p_codigo_oficial, p_nombre_parada, p_modalidad, p_nivel_accesibilidad,
      p_estado_disponibilidad, p_tarifa_basica, p_frecuencia_paso, p_aforo_maximo,
      p_latitud, p_longitud, p_elevacion, p_hora_apertura, p_hora_cierre, v_punto
    );
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK TO b2_crear_parada;
      RAISE;
  END crear_parada;

  PROCEDURE eliminar_tramo(
    p_estado        IN tramo_de_via.nombre_estado%TYPE,
    p_municipio     IN tramo_de_via.nombre_municipio%TYPE,
    p_nombre_via    IN tramo_de_via.nombre_via%TYPE,
    p_numero_tramo  IN tramo_de_via.numero_tramo%TYPE) IS
    v_id elemento_afectable.id_elemento_afectable%TYPE;
  BEGIN
    SAVEPOINT b2_eliminar_tramo;
    BEGIN
      SELECT id_elemento_afectable INTO v_id
        FROM tramo_de_via
       WHERE nombre_estado = p_estado
         AND nombre_municipio = p_municipio
         AND nombre_via = p_nombre_via
         AND numero_tramo = p_numero_tramo
       FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20001, 'El tramo indicado no existe.');
    END;

    g_eliminando_tramo := TRUE;
    DELETE FROM tramo_de_via
     WHERE nombre_estado = p_estado
       AND nombre_municipio = p_municipio
       AND nombre_via = p_nombre_via
       AND numero_tramo = p_numero_tramo;

    UPDATE tramo_de_via
       SET numero_tramo = numero_tramo - 1
     WHERE nombre_estado = p_estado
       AND nombre_municipio = p_municipio
       AND nombre_via = p_nombre_via
       AND numero_tramo > p_numero_tramo;

    pkg_b2_integridad.validar_tramos(p_estado, p_municipio, p_nombre_via);
    IF v_id IS NOT NULL THEN
      DELETE FROM elemento_afectable
       WHERE id_elemento_afectable = v_id;
    END IF;
    g_eliminando_tramo := FALSE;
  EXCEPTION
    WHEN OTHERS THEN
      g_eliminando_tramo := FALSE;
      ROLLBACK TO b2_eliminar_tramo;
      RAISE;
  END eliminar_tramo;

  PROCEDURE eliminar_via(
    p_estado    IN via.nombre_estado%TYPE,
    p_municipio IN via.nombre_municipio%TYPE,
    p_nombre    IN via.nombre_via%TYPE) IS
    TYPE t_ids IS TABLE OF elemento_afectable.id_elemento_afectable%TYPE;
    v_ids t_ids;
    v_id  via.id_elemento_afectable%TYPE;
    v_dependencias PLS_INTEGER;
  BEGIN
    SAVEPOINT b2_eliminar_via;
    BEGIN
      SELECT id_elemento_afectable INTO v_id
        FROM via
       WHERE nombre_estado = p_estado
         AND nombre_municipio = p_municipio
         AND nombre_via = p_nombre
       FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20001, 'La vía indicada no existe.');
    END;

    SELECT
      (SELECT COUNT(*) FROM se_despliega
        WHERE via_nombre_estado = p_estado
          AND via_nombre_municipio = p_municipio
          AND via_nombre_via = p_nombre)
      + (SELECT COUNT(*) FROM conecta
          WHERE nombre_estado = p_estado
            AND nombre_municipio = p_municipio
            AND nombre_via = p_nombre)
      INTO v_dependencias
      FROM dual;
    IF v_dependencias > 0 THEN
      RAISE_APPLICATION_ERROR(-20001,
        'Desvincule la vía de rutas y paradas antes de eliminarla.');
    END IF;

    SELECT id_elemento_afectable
      BULK COLLECT INTO v_ids
      FROM (
        SELECT id_elemento_afectable
          FROM via
         WHERE nombre_estado = p_estado
           AND nombre_municipio = p_municipio
           AND nombre_via = p_nombre
        UNION ALL
        SELECT id_elemento_afectable
          FROM tramo_de_via
         WHERE nombre_estado = p_estado
           AND nombre_municipio = p_municipio
           AND nombre_via = p_nombre
      )
     WHERE id_elemento_afectable IS NOT NULL;

    g_eliminando_via := TRUE;
    DELETE FROM via_modo_recorrido
     WHERE nombre_estado = p_estado
       AND nombre_municipio = p_municipio
       AND nombre_via = p_nombre;
    DELETE FROM tramo_de_via
     WHERE nombre_estado = p_estado
       AND nombre_municipio = p_municipio
       AND nombre_via = p_nombre;
    DELETE FROM via
     WHERE nombre_estado = p_estado
       AND nombre_municipio = p_municipio
       AND nombre_via = p_nombre;
    g_eliminando_via := FALSE;

    FOR i IN 1 .. v_ids.COUNT LOOP
      DELETE FROM elemento_afectable
       WHERE id_elemento_afectable = v_ids(i);
    END LOOP;
  EXCEPTION
    WHEN OTHERS THEN
      g_eliminando_via := FALSE;
      ROLLBACK TO b2_eliminar_via;
      RAISE;
  END eliminar_via;

  PROCEDURE eliminar_parada(
    p_codigo IN parada_de_transporte.codigo_oficial%TYPE) IS
    v_punto punto_de_ruta.id_punto_de_ruta%TYPE;
    v_uso PLS_INTEGER;
  BEGIN
    SAVEPOINT b2_eliminar_parada;
    BEGIN
      SELECT id_punto_de_ruta INTO v_punto
        FROM parada_de_transporte
       WHERE codigo_oficial = p_codigo
       FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20001, 'La parada indicada no existe.');
    END;

    IF v_punto IS NOT NULL THEN
      SELECT COUNT(*) INTO v_uso
        FROM compone
       WHERE id_punto_de_ruta = v_punto;
      IF v_uso > 0 THEN
        RAISE_APPLICATION_ERROR(-20001,
          'Quite la parada de las composiciones de rutas antes de eliminarla.');
      END IF;
    END IF;

    g_eliminando_parada := TRUE;
    DELETE FROM conecta WHERE codigo_oficial = p_codigo;
    DELETE FROM parada_equipamiento WHERE codigo_oficial = p_codigo;
    DELETE FROM cercana_a WHERE codigo_oficial = p_codigo;
    DELETE FROM parada_de_transporte WHERE codigo_oficial = p_codigo;
    g_eliminando_parada := FALSE;

    IF v_punto IS NOT NULL THEN
      DELETE FROM punto_de_ruta
       WHERE id_punto_de_ruta = v_punto;
    END IF;
  EXCEPTION
    WHEN OTHERS THEN
      g_eliminando_parada := FALSE;
      ROLLBACK TO b2_eliminar_parada;
      RAISE;
  END eliminar_parada;
END pkg_b2_infraestructura;
/
SHOW ERRORS PACKAGE BODY pkg_b2_infraestructura

CREATE OR REPLACE TRIGGER trg_compone_rr11
FOR INSERT OR UPDATE OR DELETE ON compone
COMPOUND TRIGGER
  TYPE t_clave IS RECORD (
    estado ruta.nombre_estado%TYPE,
    municipio ruta.nombre_municipio%TYPE,
    nombre ruta.nombre_ruta%TYPE);
  TYPE t_claves IS TABLE OF t_clave INDEX BY PLS_INTEGER;
  g_claves t_claves;

  PROCEDURE agregar(
    p_estado IN ruta.nombre_estado%TYPE,
    p_municipio IN ruta.nombre_municipio%TYPE,
    p_ruta IN ruta.nombre_ruta%TYPE) IS
    v_i PLS_INTEGER;
  BEGIN
    v_i := g_claves.COUNT + 1;
    g_claves(v_i).estado := p_estado;
    g_claves(v_i).municipio := p_municipio;
    g_claves(v_i).nombre := p_ruta;
  END agregar;

  AFTER EACH ROW IS
  BEGIN
    IF INSERTING OR UPDATING THEN
      pkg_b2_integridad.validar_acceso_tipo_ruta(
        :NEW.nombre_estado, :NEW.nombre_municipio, :NEW.nombre_ruta);
      agregar(:NEW.nombre_estado, :NEW.nombre_municipio, :NEW.nombre_ruta);
    END IF;
    IF DELETING OR UPDATING THEN
      pkg_b2_integridad.validar_acceso_tipo_ruta(
        :OLD.nombre_estado, :OLD.nombre_municipio, :OLD.nombre_ruta);
      agregar(:OLD.nombre_estado, :OLD.nombre_municipio, :OLD.nombre_ruta);
    END IF;
  END AFTER EACH ROW;

  AFTER STATEMENT IS
  BEGIN
    IF NOT pkg_b2_rutas.operacion_controlada THEN
      FOR i IN 1 .. g_claves.COUNT LOOP
        pkg_b2_integridad.validar_compone(
          g_claves(i).estado, g_claves(i).municipio, g_claves(i).nombre);
      END LOOP;
    END IF;
  END AFTER STATEMENT;
END trg_compone_rr11;
/
SHOW ERRORS TRIGGER trg_compone_rr11

CREATE OR REPLACE TRIGGER trg_se_despliega_rr35
FOR INSERT OR UPDATE OR DELETE ON se_despliega
COMPOUND TRIGGER
  TYPE t_clave IS RECORD (
    estado ruta.nombre_estado%TYPE,
    municipio ruta.nombre_municipio%TYPE,
    nombre ruta.nombre_ruta%TYPE);
  TYPE t_claves IS TABLE OF t_clave INDEX BY PLS_INTEGER;
  g_claves t_claves;

  PROCEDURE agregar(
    p_estado IN ruta.nombre_estado%TYPE,
    p_municipio IN ruta.nombre_municipio%TYPE,
    p_ruta IN ruta.nombre_ruta%TYPE) IS
    v_i PLS_INTEGER;
  BEGIN
    v_i := g_claves.COUNT + 1;
    g_claves(v_i).estado := p_estado;
    g_claves(v_i).municipio := p_municipio;
    g_claves(v_i).nombre := p_ruta;
  END agregar;

  AFTER EACH ROW IS
  BEGIN
    IF INSERTING OR UPDATING THEN
      pkg_b2_integridad.validar_acceso_tipo_ruta(
        :NEW.ruta_nombre_estado, :NEW.ruta_nombre_municipio, :NEW.ruta_nombre_ruta);
      agregar(:NEW.ruta_nombre_estado, :NEW.ruta_nombre_municipio, :NEW.ruta_nombre_ruta);
    END IF;
    IF DELETING OR UPDATING THEN
      pkg_b2_integridad.validar_acceso_tipo_ruta(
        :OLD.ruta_nombre_estado, :OLD.ruta_nombre_municipio, :OLD.ruta_nombre_ruta);
      agregar(:OLD.ruta_nombre_estado, :OLD.ruta_nombre_municipio, :OLD.ruta_nombre_ruta);
    END IF;
  END AFTER EACH ROW;

  AFTER STATEMENT IS
  BEGIN
    IF NOT pkg_b2_rutas.operacion_controlada THEN
      FOR i IN 1 .. g_claves.COUNT LOOP
        pkg_b2_integridad.validar_despliegue(
          g_claves(i).estado, g_claves(i).municipio, g_claves(i).nombre);
      END LOOP;
    END IF;
  END AFTER STATEMENT;
END trg_se_despliega_rr35;
/
SHOW ERRORS TRIGGER trg_se_despliega_rr35

CREATE OR REPLACE TRIGGER trg_ruta_seg_tipo
BEFORE UPDATE ON ruta
FOR EACH ROW
BEGIN
  pkg_b2_integridad.validar_acceso_tipo_ruta(
    :OLD.nombre_estado, :OLD.nombre_municipio, :OLD.nombre_ruta);
END;
/
SHOW ERRORS TRIGGER trg_ruta_seg_tipo

CREATE OR REPLACE TRIGGER trg_tematiza_seg_tipo
BEFORE INSERT OR UPDATE OR DELETE ON tematiza
FOR EACH ROW
BEGIN
  IF INSERTING OR UPDATING THEN
    pkg_b2_integridad.validar_acceso_tipo_ruta(
      :NEW.nombre_estado, :NEW.nombre_municipio, :NEW.nombre_ruta);
  END IF;
  IF DELETING OR UPDATING THEN
    pkg_b2_integridad.validar_acceso_tipo_ruta(
      :OLD.nombre_estado, :OLD.nombre_municipio, :OLD.nombre_ruta);
  END IF;
END;
/
SHOW ERRORS TRIGGER trg_tematiza_seg_tipo

CREATE OR REPLACE TRIGGER trg_acompana_seg_tipo
BEFORE INSERT OR UPDATE OR DELETE ON acompana
FOR EACH ROW
BEGIN
  IF INSERTING OR UPDATING THEN
    pkg_b2_integridad.validar_acceso_tipo_ruta(
      :NEW.nombre_estado, :NEW.nombre_municipio, :NEW.nombre_ruta);
  END IF;
  IF DELETING OR UPDATING THEN
    pkg_b2_integridad.validar_acceso_tipo_ruta(
      :OLD.nombre_estado, :OLD.nombre_municipio, :OLD.nombre_ruta);
  END IF;
END;
/
SHOW ERRORS TRIGGER trg_acompana_seg_tipo

CREATE OR REPLACE TRIGGER trg_ruta_fija_rr38
FOR INSERT OR UPDATE OR DELETE ON ruta_fija
COMPOUND TRIGGER
  TYPE t_clave IS RECORD (
    estado ruta.nombre_estado%TYPE,
    municipio ruta.nombre_municipio%TYPE,
    nombre ruta.nombre_ruta%TYPE);
  TYPE t_claves IS TABLE OF t_clave INDEX BY PLS_INTEGER;
  g_claves t_claves;

  PROCEDURE agregar(
    p_estado IN ruta.nombre_estado%TYPE,
    p_municipio IN ruta.nombre_municipio%TYPE,
    p_ruta IN ruta.nombre_ruta%TYPE) IS
    v_i PLS_INTEGER;
  BEGIN
    v_i := g_claves.COUNT + 1;
    g_claves(v_i).estado := p_estado;
    g_claves(v_i).municipio := p_municipio;
    g_claves(v_i).nombre := p_ruta;
  END agregar;

  AFTER EACH ROW IS
  BEGIN
    IF INSERTING OR UPDATING THEN
      agregar(:NEW.nombre_estado, :NEW.nombre_municipio, :NEW.nombre_ruta);
    END IF;
    IF DELETING OR UPDATING THEN
      agregar(:OLD.nombre_estado, :OLD.nombre_municipio, :OLD.nombre_ruta);
    END IF;
  END AFTER EACH ROW;

  AFTER STATEMENT IS
  BEGIN
    FOR i IN 1 .. g_claves.COUNT LOOP
      pkg_b2_integridad.validar_tipo_ruta(
        g_claves(i).estado, g_claves(i).municipio, g_claves(i).nombre);
    END LOOP;
  END AFTER STATEMENT;
END trg_ruta_fija_rr38;
/
SHOW ERRORS TRIGGER trg_ruta_fija_rr38

CREATE OR REPLACE TRIGGER trg_ruta_dinamica_rr38
FOR INSERT OR UPDATE OR DELETE ON ruta_dinamica
COMPOUND TRIGGER
  TYPE t_clave IS RECORD (
    estado ruta.nombre_estado%TYPE,
    municipio ruta.nombre_municipio%TYPE,
    nombre ruta.nombre_ruta%TYPE);
  TYPE t_claves IS TABLE OF t_clave INDEX BY PLS_INTEGER;
  g_claves t_claves;

  PROCEDURE agregar(
    p_estado IN ruta.nombre_estado%TYPE,
    p_municipio IN ruta.nombre_municipio%TYPE,
    p_ruta IN ruta.nombre_ruta%TYPE) IS
    v_i PLS_INTEGER;
  BEGIN
    v_i := g_claves.COUNT + 1;
    g_claves(v_i).estado := p_estado;
    g_claves(v_i).municipio := p_municipio;
    g_claves(v_i).nombre := p_ruta;
  END agregar;

  AFTER EACH ROW IS
  BEGIN
    IF INSERTING OR UPDATING THEN
      agregar(:NEW.nombre_estado, :NEW.nombre_municipio, :NEW.nombre_ruta);
    END IF;
    IF DELETING OR UPDATING THEN
      agregar(:OLD.nombre_estado, :OLD.nombre_municipio, :OLD.nombre_ruta);
    END IF;
  END AFTER EACH ROW;

  AFTER STATEMENT IS
  BEGIN
    IF NOT pkg_b2_rutas.operacion_controlada THEN
      FOR i IN 1 .. g_claves.COUNT LOOP
        pkg_b2_integridad.validar_tipo_ruta(
          g_claves(i).estado, g_claves(i).municipio, g_claves(i).nombre);
      END LOOP;
    END IF;
  END AFTER STATEMENT;
END trg_ruta_dinamica_rr38;
/
SHOW ERRORS TRIGGER trg_ruta_dinamica_rr38

CREATE OR REPLACE TRIGGER trg_tramo_de_via_rr15
FOR INSERT OR UPDATE OR DELETE ON tramo_de_via
COMPOUND TRIGGER
  TYPE t_clave IS RECORD (
    estado via.nombre_estado%TYPE,
    municipio via.nombre_municipio%TYPE,
    nombre via.nombre_via%TYPE);
  TYPE t_claves IS TABLE OF t_clave INDEX BY PLS_INTEGER;
  g_claves t_claves;

  PROCEDURE agregar(
    p_estado IN via.nombre_estado%TYPE,
    p_municipio IN via.nombre_municipio%TYPE,
    p_via IN via.nombre_via%TYPE) IS
    v_i PLS_INTEGER;
  BEGIN
    v_i := g_claves.COUNT + 1;
    g_claves(v_i).estado := p_estado;
    g_claves(v_i).municipio := p_municipio;
    g_claves(v_i).nombre := p_via;
  END agregar;

  AFTER EACH ROW IS
  BEGIN
    IF INSERTING OR UPDATING THEN
      agregar(:NEW.nombre_estado, :NEW.nombre_municipio, :NEW.nombre_via);
    END IF;
    IF DELETING OR UPDATING THEN
      agregar(:OLD.nombre_estado, :OLD.nombre_municipio, :OLD.nombre_via);
    END IF;
  END AFTER EACH ROW;

  AFTER STATEMENT IS
  BEGIN
    IF NOT pkg_b2_infraestructura.eliminacion_via
       AND NOT pkg_b2_infraestructura.eliminacion_tramo THEN
      FOR i IN 1 .. g_claves.COUNT LOOP
        pkg_b2_integridad.validar_tramos(
          g_claves(i).estado, g_claves(i).municipio, g_claves(i).nombre);
      END LOOP;
    END IF;
  END AFTER STATEMENT;
END trg_tramo_de_via_rr15;
/
SHOW ERRORS TRIGGER trg_tramo_de_via_rr15

CREATE OR REPLACE TRIGGER trg_conecta_rr16
FOR INSERT OR UPDATE OR DELETE ON conecta
COMPOUND TRIGGER
  TYPE t_codigos IS TABLE OF parada_de_transporte.codigo_oficial%TYPE INDEX BY PLS_INTEGER;
  g_codigos t_codigos;

  PROCEDURE agregar(p_codigo IN parada_de_transporte.codigo_oficial%TYPE) IS
    v_i PLS_INTEGER;
  BEGIN
    v_i := g_codigos.COUNT + 1;
    g_codigos(v_i) := p_codigo;
  END agregar;

  AFTER EACH ROW IS
  BEGIN
    IF INSERTING OR UPDATING THEN agregar(:NEW.codigo_oficial); END IF;
    IF DELETING OR UPDATING THEN agregar(:OLD.codigo_oficial); END IF;
  END AFTER EACH ROW;

  AFTER STATEMENT IS
  BEGIN
    IF NOT pkg_b2_infraestructura.eliminacion_parada THEN
      FOR i IN 1 .. g_codigos.COUNT LOOP
        pkg_b2_integridad.validar_parada(g_codigos(i));
      END LOOP;
    END IF;
  END AFTER STATEMENT;
END trg_conecta_rr16;
/
SHOW ERRORS TRIGGER trg_conecta_rr16

CREATE OR REPLACE TRIGGER trg_parada_de_transporte_rr16
FOR UPDATE OF estado_disponibilidad ON parada_de_transporte
COMPOUND TRIGGER
  TYPE t_codigos IS TABLE OF parada_de_transporte.codigo_oficial%TYPE INDEX BY PLS_INTEGER;
  g_codigos t_codigos;

  AFTER EACH ROW IS
    v_i PLS_INTEGER;
  BEGIN
    v_i := g_codigos.COUNT + 1;
    g_codigos(v_i) := :NEW.codigo_oficial;
  END AFTER EACH ROW;

  AFTER STATEMENT IS
  BEGIN
    FOR i IN 1 .. g_codigos.COUNT LOOP
      pkg_b2_integridad.validar_parada(g_codigos(i));
    END LOOP;
  END AFTER STATEMENT;
END trg_parada_de_transporte_rr16;
/
SHOW ERRORS TRIGGER trg_parada_de_transporte_rr16

CREATE OR REPLACE TRIGGER trg_via_rr16
FOR UPDATE OF estado ON via
COMPOUND TRIGGER
  TYPE t_clave IS RECORD (
    estado via.nombre_estado%TYPE,
    municipio via.nombre_municipio%TYPE,
    nombre via.nombre_via%TYPE);
  TYPE t_claves IS TABLE OF t_clave INDEX BY PLS_INTEGER;
  g_claves t_claves;

  AFTER EACH ROW IS
    v_i PLS_INTEGER;
  BEGIN
    v_i := g_claves.COUNT + 1;
    g_claves(v_i).estado := :NEW.nombre_estado;
    g_claves(v_i).municipio := :NEW.nombre_municipio;
    g_claves(v_i).nombre := :NEW.nombre_via;
  END AFTER EACH ROW;

  AFTER STATEMENT IS
  BEGIN
    FOR i IN 1 .. g_claves.COUNT LOOP
      pkg_b2_integridad.validar_cierre_via(
        g_claves(i).estado, g_claves(i).municipio, g_claves(i).nombre);
    END LOOP;
  END AFTER STATEMENT;
END trg_via_rr16;
/
SHOW ERRORS TRIGGER trg_via_rr16

CREATE OR REPLACE TRIGGER trg_incidencia_rr19
BEFORE INSERT OR UPDATE ON incidencia
FOR EACH ROW
BEGIN
  IF INSERTING AND SYS_CONTEXT('USERENV', 'SESSION_USER') IN ('APP_VISITANTE', 'APP_GUIA') THEN
    IF :NEW.estado <> 'preliminar'
       OR :NEW.verificador_rif_institucion IS NOT NULL
       OR :NEW.verificador_nombre_funcionario IS NOT NULL
       OR :NEW.cerrador_rif_institucion IS NOT NULL
       OR :NEW.cerrador_nombre_funcionario IS NOT NULL THEN
      RAISE_APPLICATION_ERROR(-20019,
        'RR-19: visitantes y guías solo pueden registrar reportes en estado preliminar sin verificación ni cierre.');
    END IF;
  END IF;

  pkg_b2_integridad.validar_incidencia(
    :NEW.numero_reporte,
    :NEW.estado,
    :NEW.fecha_estimada_resolucion,
    :NEW.id_elemento_afectable,
    :NEW.id_reportante,
    :NEW.verificador_rif_institucion,
    :NEW.verificador_nombre_funcionario,
    :NEW.cerrador_rif_institucion,
    :NEW.cerrador_nombre_funcionario);
END;
/
SHOW ERRORS TRIGGER trg_incidencia_rr19

CREATE OR REPLACE TRIGGER trg_incidencia_prorroga_rr18
FOR INSERT OR UPDATE OR DELETE ON incidencia_prorroga
COMPOUND TRIGGER
  TYPE t_numeros IS TABLE OF incidencia.numero_reporte%TYPE INDEX BY PLS_INTEGER;
  g_numeros t_numeros;

  PROCEDURE agregar(p_numero IN incidencia.numero_reporte%TYPE) IS
    v_i PLS_INTEGER;
  BEGIN
    v_i := g_numeros.COUNT + 1;
    g_numeros(v_i) := p_numero;
  END agregar;

  AFTER EACH ROW IS
  BEGIN
    IF INSERTING OR UPDATING THEN agregar(:NEW.numero_reporte); END IF;
    IF DELETING OR UPDATING THEN agregar(:OLD.numero_reporte); END IF;
  END AFTER EACH ROW;

  AFTER STATEMENT IS
  BEGIN
    FOR i IN 1 .. g_numeros.COUNT LOOP
      pkg_b2_integridad.validar_prorroga(g_numeros(i));
    END LOOP;
  END AFTER STATEMENT;
END trg_incidencia_prorroga_rr18;
/
SHOW ERRORS TRIGGER trg_incidencia_prorroga_rr18

CREATE OR REPLACE TRIGGER trg_via_rr39
FOR INSERT OR UPDATE OR DELETE ON via
COMPOUND TRIGGER
  TYPE t_ids IS TABLE OF elemento_afectable.id_elemento_afectable%TYPE INDEX BY PLS_INTEGER;
  g_ids t_ids;

  PROCEDURE agregar(p_id IN elemento_afectable.id_elemento_afectable%TYPE) IS
    v_i PLS_INTEGER;
  BEGIN
    IF p_id IS NOT NULL THEN
      v_i := g_ids.COUNT + 1;
      g_ids(v_i) := p_id;
    END IF;
  END agregar;

  AFTER EACH ROW IS
  BEGIN
    IF INSERTING OR UPDATING THEN agregar(:NEW.id_elemento_afectable); END IF;
    IF DELETING OR UPDATING THEN agregar(:OLD.id_elemento_afectable); END IF;
  END AFTER EACH ROW;

  AFTER STATEMENT IS
  BEGIN
    IF NOT pkg_b2_infraestructura.eliminacion_via THEN
      FOR i IN 1 .. g_ids.COUNT LOOP
        pkg_b2_integridad.validar_elemento(g_ids(i));
      END LOOP;
    END IF;
  END AFTER STATEMENT;
END trg_via_rr39;
/
SHOW ERRORS TRIGGER trg_via_rr39

CREATE OR REPLACE TRIGGER trg_tramo_de_via_rr39
FOR INSERT OR UPDATE OR DELETE ON tramo_de_via
COMPOUND TRIGGER
  TYPE t_ids IS TABLE OF elemento_afectable.id_elemento_afectable%TYPE INDEX BY PLS_INTEGER;
  g_ids t_ids;

  PROCEDURE agregar(p_id IN elemento_afectable.id_elemento_afectable%TYPE) IS
    v_i PLS_INTEGER;
  BEGIN
    IF p_id IS NOT NULL THEN
      v_i := g_ids.COUNT + 1;
      g_ids(v_i) := p_id;
    END IF;
  END agregar;

  AFTER EACH ROW IS
  BEGIN
    IF INSERTING OR UPDATING THEN agregar(:NEW.id_elemento_afectable); END IF;
    IF DELETING OR UPDATING THEN agregar(:OLD.id_elemento_afectable); END IF;
  END AFTER EACH ROW;

  AFTER STATEMENT IS
  BEGIN
    IF NOT pkg_b2_infraestructura.eliminacion_via
       AND NOT pkg_b2_infraestructura.eliminacion_tramo THEN
      FOR i IN 1 .. g_ids.COUNT LOOP
        pkg_b2_integridad.validar_elemento(g_ids(i));
      END LOOP;
    END IF;
  END AFTER STATEMENT;
END trg_tramo_de_via_rr39;
/
SHOW ERRORS TRIGGER trg_tramo_de_via_rr39

CREATE OR REPLACE TRIGGER trg_parada_de_transporte_rr40
FOR INSERT OR UPDATE OR DELETE ON parada_de_transporte
COMPOUND TRIGGER
  TYPE t_ids IS TABLE OF punto_de_ruta.id_punto_de_ruta%TYPE INDEX BY PLS_INTEGER;
  g_ids t_ids;

  PROCEDURE agregar(p_id IN punto_de_ruta.id_punto_de_ruta%TYPE) IS
    v_i PLS_INTEGER;
  BEGIN
    IF p_id IS NOT NULL THEN
      v_i := g_ids.COUNT + 1;
      g_ids(v_i) := p_id;
    END IF;
  END agregar;

  AFTER EACH ROW IS
  BEGIN
    IF INSERTING OR UPDATING THEN agregar(:NEW.id_punto_de_ruta); END IF;
    IF DELETING OR UPDATING THEN agregar(:OLD.id_punto_de_ruta); END IF;
  END AFTER EACH ROW;

  AFTER STATEMENT IS
  BEGIN
    IF NOT pkg_b2_infraestructura.eliminacion_parada THEN
      FOR i IN 1 .. g_ids.COUNT LOOP
        pkg_b2_integridad.validar_punto(g_ids(i));
      END LOOP;
    END IF;
  END AFTER STATEMENT;
END trg_parada_de_transporte_rr40;
/
SHOW ERRORS TRIGGER trg_parada_de_transporte_rr40

SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_name LIKE 'PKG_B2%'
    OR object_name LIKE 'TRG_COMPONE_RR11'
    OR object_name LIKE 'TRG_SE_DESPLIEGA_RR35'
    OR object_name LIKE 'TRG_RUTA%RR38'
    OR object_name LIKE 'TRG_RUTA_SEG_TIPO'
    OR object_name LIKE 'TRG_TEMATIZA_SEG_TIPO'
    OR object_name LIKE 'TRG_ACOMPANA_SEG_TIPO'
    OR object_name LIKE 'TRG_TRAMO_DE_VIA_RR%'
    OR object_name LIKE 'TRG_CONECTA_RR16'
    OR object_name LIKE 'TRG_PARADA_DE_TRANSPORTE_RR%'
    OR object_name LIKE 'TRG_VIA_RR%'
    OR object_name LIKE 'TRG_INCIDENCIA_RR19'
    OR object_name LIKE 'TRG_INCIDENCIA_PRORROGA_RR18'
    OR object_name LIKE 'V_B2_VIOLACIONES'
 ORDER BY object_type, object_name;

SELECT name, type, line, text
  FROM user_errors
 WHERE name LIKE 'PKG_B2%'
    OR name LIKE 'TRG_COMPONE_RR11'
    OR name LIKE 'TRG_SE_DESPLIEGA_RR35'
    OR name LIKE 'TRG_RUTA%RR38'
    OR name LIKE 'TRG_RUTA_SEG_TIPO'
    OR name LIKE 'TRG_TEMATIZA_SEG_TIPO'
    OR name LIKE 'TRG_ACOMPANA_SEG_TIPO'
    OR name LIKE 'TRG_TRAMO_DE_VIA_RR%'
    OR name LIKE 'TRG_CONECTA_RR16'
    OR name LIKE 'TRG_PARADA_DE_TRANSPORTE_RR%'
    OR name LIKE 'TRG_VIA_RR%'
    OR name LIKE 'TRG_INCIDENCIA_RR19'
    OR name LIKE 'TRG_INCIDENCIA_PRORROGA_RR18'
    OR name = 'V_B2_VIOLACIONES'
 ORDER BY name, sequence;
