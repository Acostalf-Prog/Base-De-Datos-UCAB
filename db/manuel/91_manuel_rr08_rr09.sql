-- =====================================================================
-- RutasVenezuela · Segunda Entrega · Sistemas de Bases de Datos (UCAB)
-- Script 91 · RR-08 y RR-09 (evaluaciones respaldadas por un recorrido) · F-04
-- Autoría: Manuel Enrique De Ponte
-- Gestor: Oracle Database Free (23ai) · Esquema de trabajo: RUTAS
--
-- Ejecutar DESPUÉS de todos los scripts de DDL, FK cruzadas, PL/SQL y datos
-- (necesita las tablas del Bloque 2: RUTA, COMPONE, RECORRIDO_REALIZADO y PASA_POR).
-- Re-ejecutable: todo se crea con CREATE OR REPLACE.
--
-- Qué contiene:
--   1. Función FN_RESPALDO_EVALUACION -> decide si una evaluación tiene respaldo (RR-08)
--                                        y si queda verificada (RR-09).
--   2. Trigger TRG_EVALUACION_RR08_RR09 -> BEFORE INSERT sobre EVALUACION:
--                                        rechaza la evaluación sin respaldo (RR-08) y fija
--                                        la marca de verificación (RR-09).
--   3. Vista V_B1_VIOLACIONES (ampliada) -> RR-02, RR-33, RR-08 y RR-09.
--
-- Código de error propio (RAISE_APPLICATION_ERROR):
--   -20008  RR-08  el visitante no tiene recorrido ni paso que respalde la evaluación
--
-- Por qué RR-08 y RR-09 no pueden ser un CHECK ni una clave foránea:
--   dependen de otras tablas (Recorrido_realizado, Pasa_por, Compone) y de que el objeto
--   evaluado sea una ruta o un hito. La marca de verificación es un atributo DERIVADO:
--   la aplicación nunca la envía; el trigger la calcula.
--
-- Pendiente de este mismo script según el contrato del equipo: RR-34 (totalidad y
-- exclusividad de OBJETO_EVALUABLE) se añade a la vista en una entrega posterior.
-- =====================================================================

-- ---------- 1. Función de respaldo ----------
-- Devuelve:  1 -> evaluación respaldada y verificada (hay un recorrido COMPLETADO que corresponde al objeto)
--            0 -> evaluación respaldada solo por el registro de paso (sin recorrido completado)
--           -1 -> sin respaldo (viola RR-08)
CREATE OR REPLACE FUNCTION fn_respaldo_evaluacion(
  p_tipo   IN evaluacion.tipo_documento%TYPE,
  p_numero IN evaluacion.numero_documento%TYPE,
  p_objeto IN evaluacion.id_objeto_evaluable%TYPE
) RETURN NUMBER IS
  v_n NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_n FROM ruta WHERE id_objeto_evaluable = p_objeto;
  IF v_n > 0 THEN
    -- El objeto evaluado es una RUTA.
    -- RR-09: el visitante completó un recorrido sobre esa ruta.
    SELECT COUNT(*) INTO v_n
      FROM recorrido_realizado z
      JOIN ruta r ON r.nombre_estado = z.nombre_estado
                 AND r.nombre_municipio = z.nombre_municipio
                 AND r.nombre_ruta = z.nombre_ruta
     WHERE r.id_objeto_evaluable = p_objeto
       AND z.tipo_documento = p_tipo AND z.numero_documento = p_numero
       AND z.completado = 1;
    IF v_n > 0 THEN
      RETURN 1;
    END IF;
    -- RR-08: recorrido sobre esa ruta en el que registró el paso por alguno de sus hitos.
    SELECT COUNT(*) INTO v_n
      FROM recorrido_realizado z
      JOIN ruta r ON r.nombre_estado = z.nombre_estado
                 AND r.nombre_municipio = z.nombre_municipio
                 AND r.nombre_ruta = z.nombre_ruta
      JOIN compone c ON c.nombre_estado = r.nombre_estado
                    AND c.nombre_municipio = r.nombre_municipio
                    AND c.nombre_ruta = r.nombre_ruta
      JOIN hito h ON h.id_punto_de_ruta = c.id_punto_de_ruta
      JOIN pasa_por p ON p.tipo_documento = z.tipo_documento
                     AND p.numero_documento = z.numero_documento
                     AND p.fecha_hora_inicio = z.fecha_hora_inicio
                     AND p.nombre_estado = h.nombre_estado
                     AND p.nombre_municipio = h.nombre_municipio
                     AND p.nombre_parroquia = h.nombre_parroquia
                     AND p.nombre_hito = h.nombre_hito
     WHERE r.id_objeto_evaluable = p_objeto
       AND z.tipo_documento = p_tipo AND z.numero_documento = p_numero;
    RETURN CASE WHEN v_n > 0 THEN 0 ELSE -1 END;
  END IF;

  -- El objeto evaluado es un HITO (o no existe: entonces no hay respaldo posible).
  -- RR-08: registró su paso por el hito. RR-09: ese paso está en un recorrido completado.
  SELECT COUNT(*) INTO v_n
    FROM recorrido_realizado z
    JOIN pasa_por p ON p.tipo_documento = z.tipo_documento
                   AND p.numero_documento = z.numero_documento
                   AND p.fecha_hora_inicio = z.fecha_hora_inicio
    JOIN hito h ON h.nombre_estado = p.nombre_estado
               AND h.nombre_municipio = p.nombre_municipio
               AND h.nombre_parroquia = p.nombre_parroquia
               AND h.nombre_hito = p.nombre_hito
   WHERE h.id_objeto_evaluable = p_objeto
     AND z.tipo_documento = p_tipo AND z.numero_documento = p_numero
     AND z.completado = 1;
  IF v_n > 0 THEN
    RETURN 1;
  END IF;
  SELECT COUNT(*) INTO v_n
    FROM pasa_por p
    JOIN hito h ON h.nombre_estado = p.nombre_estado
               AND h.nombre_municipio = p.nombre_municipio
               AND h.nombre_parroquia = p.nombre_parroquia
               AND h.nombre_hito = p.nombre_hito
   WHERE h.id_objeto_evaluable = p_objeto
     AND p.tipo_documento = p_tipo AND p.numero_documento = p_numero;
  RETURN CASE WHEN v_n > 0 THEN 0 ELSE -1 END;
END fn_respaldo_evaluacion;
/

-- ---------- 2. Trigger de RR-08 y RR-09 ----------
CREATE OR REPLACE TRIGGER trg_evaluacion_rr08_rr09
BEFORE INSERT ON evaluacion
FOR EACH ROW
DECLARE
  v_respaldo NUMBER;
BEGIN
  v_respaldo := fn_respaldo_evaluacion(:NEW.tipo_documento, :NEW.numero_documento,
                                       :NEW.id_objeto_evaluable);
  IF v_respaldo < 0 THEN
    RAISE_APPLICATION_ERROR(-20008,
      'RR-08: solo puede evaluar quien completó un recorrido de la ruta o registró su paso '
      || 'por el lugar. No hay recorrido ni paso registrado para este visitante.');
  END IF;
  :NEW.marca_verificacion := v_respaldo;   -- RR-09: la marca se deriva, no se declara
END trg_evaluacion_rr08_rr09;
/

-- ---------- 3. Vista de auditoría V_B1_VIOLACIONES (RR-02, RR-33, RR-08, RR-09) ----------
-- Debe devolver CERO filas. Las tres primeras ramas son las del script 04; las dos últimas
-- detectan evaluaciones sin respaldo (RR-08) o con una marca distinta de la derivada (RR-09),
-- aunque alguien las haya insertado sin pasar por el trigger.
CREATE OR REPLACE VIEW v_b1_violaciones AS
SELECT CAST('RR-02' AS VARCHAR2(10)) AS regla,
       h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
       CAST('Hito de libre acceso con horarios de visita registrados' AS VARCHAR2(120)) AS detalle
  FROM hito h
 WHERE h.libre_acceso = 1
   AND EXISTS (SELECT 1 FROM hito_horario_visita s
                WHERE s.nombre_estado    = h.nombre_estado
                  AND s.nombre_municipio = h.nombre_municipio
                  AND s.nombre_parroquia = h.nombre_parroquia
                  AND s.nombre_hito      = h.nombre_hito)
UNION ALL
SELECT CAST('RR-02' AS VARCHAR2(10)),
       h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
       CAST('Hito que no es de libre acceso y no tiene ningún horario de visita' AS VARCHAR2(120))
  FROM hito h
 WHERE h.libre_acceso = 0
   AND NOT EXISTS (SELECT 1 FROM hito_horario_visita s
                    WHERE s.nombre_estado    = h.nombre_estado
                      AND s.nombre_municipio = h.nombre_municipio
                      AND s.nombre_parroquia = h.nombre_parroquia
                      AND s.nombre_hito      = h.nombre_hito)
UNION ALL
SELECT CAST('RR-33' AS VARCHAR2(10)),
       h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
       CAST('Hito sin ninguna categoría en Clasifica' AS VARCHAR2(120))
  FROM hito h
 WHERE NOT EXISTS (SELECT 1 FROM clasifica c
                    WHERE c.nombre_estado    = h.nombre_estado
                      AND c.nombre_municipio = h.nombre_municipio
                      AND c.nombre_parroquia = h.nombre_parroquia
                      AND c.nombre_hito      = h.nombre_hito)
UNION ALL
SELECT CAST('RR-08' AS VARCHAR2(10)),
       CAST(NULL AS VARCHAR2(60)), CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(100)),
       CAST(NULL AS VARCHAR2(150)),
       CAST('Evaluación ' || e.codigo_resena || ' sin recorrido ni paso que la respalde' AS VARCHAR2(120))
  FROM evaluacion e
 WHERE fn_respaldo_evaluacion(e.tipo_documento, e.numero_documento, e.id_objeto_evaluable) < 0
UNION ALL
SELECT CAST('RR-09' AS VARCHAR2(10)),
       CAST(NULL AS VARCHAR2(60)), CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(100)),
       CAST(NULL AS VARCHAR2(150)),
       CAST('Evaluación ' || e.codigo_resena || ' con marca de verificación distinta de la derivada' AS VARCHAR2(120))
  FROM evaluacion e
 WHERE fn_respaldo_evaluacion(e.tipo_documento, e.numero_documento, e.id_objeto_evaluable) >= 0
   AND e.marca_verificacion <>
       fn_respaldo_evaluacion(e.tipo_documento, e.numero_documento, e.id_objeto_evaluable);

-- Verificación de compilación: no debe listar ninguna fila.
SELECT object_name, object_type, status FROM user_objects
 WHERE object_name IN ('FN_RESPALDO_EVALUACION','TRG_EVALUACION_RR08_RR09','V_B1_VIOLACIONES')
   AND status <> 'VALID';
SELECT name, type, line, text FROM user_errors
 WHERE name IN ('FN_RESPALDO_EVALUACION','TRG_EVALUACION_RR08_RR09','V_B1_VIOLACIONES')
 ORDER BY name, sequence;
