-- =====================================================================
-- RutasVenezuela · Segunda Entrega · Sistemas de Bases de Datos (UCAB)
-- Script 10 · F-04 «Recomendaciones y calidad de una ruta»:
--             verificación de RR-08, RR-09 y de las consultas del reporte RC-04 / M-04
-- Autoría: Manuel Enrique De Ponte
-- Gestor: Oracle Database Free (23ai) · Esquema de trabajo: RUTAS
--
-- Cuándo: DESPUÉS de run_all.sql con los scripts 05d y 91 incluidos (y de los scripts 06 de
-- seguridad para la Parte D). Conectado como RUTAS:
--   docker exec -w /tmp/db_prueba -e NLS_LANG=.AL32UTF8 oracle-rutas sqlplus -s rutas/<clave>@//localhost:1521/FREEPDB1 "@manuel/10_manuel_f04_evaluaciones.sql"
--
-- Qué hace (cada comprobación imprime OK o FALLO; todo cambio de prueba se revierte con ROLLBACK):
--   Parte A  Estado de los datos: ninguna violación de RR-08/RR-09 y marcas coherentes.
--   Parte B  El trigger TRG_EVALUACION_RR08_RR09 acepta y rechaza según el respaldo (RR-08)
--            y fija la marca de verificación (RR-09), aunque quien inserta intente imponerla.
--   Parte C  Las consultas del reporte RC-04 sobre las dos rutas de prueba.
--   Parte D  Privilegios: el visitante publica y el trigger funciona con sus permisos;
--            institución y ente solo leen.
-- =====================================================================
SET DEFINE ON
SET SQLBLANKLINES ON
SET SERVEROUTPUT ON SIZE UNLIMITED
SET FEEDBACK OFF
SET VERIFY OFF
SET LINESIZE 200
SET PAGESIZE 100
SET TRIMSPOOL ON
DEFINE clave_demo = Rutas_App_2026
DEFINE dsn = //localhost:1521/FREEPDB1

COLUMN nombre_ruta FORMAT A24
COLUMN visitante FORMAT A18
COLUMN opinion FORMAT A50

PROMPT
PROMPT === Parte A · Estado de los datos ===
DECLARE
  v_ok PLS_INTEGER := 0; v_mal PLS_INTEGER := 0;
  PROCEDURE chequear(p_titulo VARCHAR2, p_cumple BOOLEAN, p_detalle VARCHAR2 DEFAULT NULL) IS
  BEGIN
    IF p_cumple THEN v_ok := v_ok + 1; DBMS_OUTPUT.PUT_LINE('OK     ' || p_titulo);
    ELSE v_mal := v_mal + 1; DBMS_OUTPUT.PUT_LINE('FALLO  ' || p_titulo || '  ->  ' || p_detalle); END IF;
  END;
  PROCEDURE contar(p_titulo VARCHAR2, p_sql VARCHAR2, p_esperado NUMBER) IS
    v_n NUMBER;
  BEGIN
    EXECUTE IMMEDIATE p_sql INTO v_n;
    chequear(p_titulo, v_n = p_esperado, 'se esperaba ' || p_esperado || ' y hay ' || v_n);
  END;
BEGIN
  contar('V_B1_VIOLACIONES no tiene violaciones de RR-08',
         q'[SELECT COUNT(*) FROM v_b1_violaciones WHERE regla = 'RR-08']', 0);
  contar('V_B1_VIOLACIONES no tiene violaciones de RR-09',
         q'[SELECT COUNT(*) FROM v_b1_violaciones WHERE regla = 'RR-09']', 0);
  contar('V_B1_VIOLACIONES completa en cero (RR-02, RR-33, RR-08, RR-09)',
         'SELECT COUNT(*) FROM v_b1_violaciones', 0);
  contar('hay 57 evaluaciones (42 de hitos y 15 de rutas)', 'SELECT COUNT(*) FROM evaluacion', 57);
  contar('hay 15 evaluaciones de rutas',
         'SELECT COUNT(*) FROM evaluacion e JOIN ruta r ON r.id_objeto_evaluable = e.id_objeto_evaluable', 15);
  contar('la marca de cada evaluación coincide con la derivada por la función',
         'SELECT COUNT(*) FROM evaluacion e WHERE e.marca_verificacion <> fn_respaldo_evaluacion(e.tipo_documento, e.numero_documento, e.id_objeto_evaluable)', 0);
  contar('el trigger está habilitado',
         q'[SELECT COUNT(*) FROM user_triggers WHERE trigger_name = 'TRG_EVALUACION_RR08_RR09' AND status = 'ENABLED']', 1);
  DBMS_OUTPUT.PUT_LINE('--- Parte A: ' || v_ok || ' OK, ' || v_mal || ' FALLO');
END;
/

PROMPT
PROMPT === Parte B · El trigger de RR-08 y RR-09 ===
DECLARE
  v_ok PLS_INTEGER := 0; v_mal PLS_INTEGER := 0;
  v_casco ruta.id_objeto_evaluable%TYPE;
  v_centro ruta.id_objeto_evaluable%TYPE;
  v_guipuzcoana hito.id_objeto_evaluable%TYPE;
  v_plaza hito.id_objeto_evaluable%TYPE;
  v_marca evaluacion.marca_verificacion%TYPE;
  PROCEDURE chequear(p_titulo VARCHAR2, p_cumple BOOLEAN, p_detalle VARCHAR2 DEFAULT NULL) IS
  BEGIN
    IF p_cumple THEN v_ok := v_ok + 1; DBMS_OUTPUT.PUT_LINE('OK     ' || p_titulo);
    ELSE v_mal := v_mal + 1; DBMS_OUTPUT.PUT_LINE('FALLO  ' || p_titulo || '  ->  ' || p_detalle); END IF;
  END;
  -- inserta con la marca indicada (el trigger debe sobrescribirla) y devuelve la marca resultante
  FUNCTION insertar(p_codigo VARCHAR2, p_tipo VARCHAR2, p_num VARCHAR2, p_obj NUMBER, p_marca_impuesta NUMBER)
    RETURN NUMBER IS
    v_m NUMBER;
  BEGIN
    INSERT INTO evaluacion (codigo_resena, fecha_emision, opinion, marca_verificacion, calificacion,
                            seguridad_percibida, tipo_documento, numero_documento, id_objeto_evaluable)
    VALUES (p_codigo, TRUNC(SYSDATE), 'Evaluación de prueba', p_marca_impuesta, 4, 4, p_tipo, p_num, p_obj);
    SELECT marca_verificacion INTO v_m FROM evaluacion WHERE codigo_resena = p_codigo;
    RETURN v_m;
  END;
BEGIN
  SELECT id_objeto_evaluable INTO v_casco  FROM ruta WHERE nombre_ruta = 'Casco Histórico';
  SELECT id_objeto_evaluable INTO v_centro FROM ruta WHERE nombre_ruta = 'Ruta Centro Accesible';
  SELECT id_objeto_evaluable INTO v_guipuzcoana FROM hito WHERE nombre_hito = 'Casa Guipuzcoana';
  SELECT id_objeto_evaluable INTO v_plaza   FROM hito WHERE nombre_hito = 'Plaza Bolívar de Caracas';

  -- RR-09 sobre una ruta con recorrido completado: la marca queda en 1 aunque se intente enviar 0
  chequear('ruta con recorrido completado -> marca 1 (se intentó imponer 0)',
           insertar('RES-T001', 'cédula', 'V-28456123', v_casco, 0) = 1);
  ROLLBACK;
  -- RR-09 sobre una ruta respaldada solo por un paso: la marca queda en 0 aunque se intente enviar 1
  chequear('ruta respaldada solo por un paso -> marca 0 (se intentó imponer 1)',
           insertar('RES-T002', 'cédula', 'V-19876543', v_centro, 1) = 0);
  ROLLBACK;
  -- RR-09 sobre un hito con paso dentro de un recorrido completado
  chequear('hito con paso en recorrido completado -> marca 1',
           insertar('RES-T003', 'cédula', 'V-28456123', v_plaza, 0) = 1);
  ROLLBACK;
  -- RR-09 sobre un hito con paso únicamente en un recorrido no completado (P-89451230, Ruta Centro Accesible)
  chequear('hito con paso en recorrido no completado -> marca 0',
           insertar('RES-T004', 'pasaporte', 'P-89451230', v_plaza, 1) = 0);
  ROLLBACK;

  -- RR-08: sin recorrido ni paso, se rechaza con ORA-20008
  BEGIN
    v_marca := insertar('RES-T005', 'cédula', 'V-28456123', v_guipuzcoana, 1);
    chequear('hito que el visitante nunca visitó -> se rechaza', FALSE, 'la evaluación se aceptó');
  EXCEPTION WHEN OTHERS THEN
    chequear('hito que el visitante nunca visitó -> se rechaza con ORA-20008', SQLCODE = -20008, SQLERRM);
  END;
  ROLLBACK;

  -- RR-08: quien no tiene recorrido ni paso sobre una ruta no puede evaluarla. Los tres visitantes
  -- de prueba tienen recorridos, así que se quitan (dentro de la prueba; luego ROLLBACK) los de
  -- P-89451230 sobre la Ruta Centro Accesible.
  DELETE FROM pasa_por p
   WHERE p.tipo_documento = 'pasaporte' AND p.numero_documento = 'P-89451230'
     AND EXISTS (SELECT 1 FROM recorrido_realizado z
                  WHERE z.tipo_documento = p.tipo_documento AND z.numero_documento = p.numero_documento
                    AND z.fecha_hora_inicio = p.fecha_hora_inicio AND z.nombre_ruta = 'Ruta Centro Accesible');
  DELETE FROM recorrido_realizado
   WHERE tipo_documento = 'pasaporte' AND numero_documento = 'P-89451230' AND nombre_ruta = 'Ruta Centro Accesible';
  BEGIN
    v_marca := insertar('RES-T006', 'pasaporte', 'P-89451230', v_centro, 1);
    chequear('visitante sin recorrido ni paso sobre la ruta -> se rechaza', FALSE, 'la evaluación se aceptó');
  EXCEPTION WHEN OTHERS THEN
    chequear('visitante sin recorrido ni paso sobre la ruta -> se rechaza con ORA-20008', SQLCODE = -20008, SQLERRM);
  END;
  ROLLBACK;

  -- RR-08/RR-09: un recorrido sin completar con paso por un hito de la ruta respalda la evaluación, sin verificarla
  BEGIN
    v_marca := insertar('RES-T007', 'pasaporte', 'P-89451230', v_centro, 1);
    chequear('P-89451230 con recorrido no completado y paso por la plaza de la ruta -> se acepta con marca 0', v_marca = 0);
  EXCEPTION WHEN OTHERS THEN
    chequear('P-89451230 con recorrido no completado y paso por la plaza de la ruta -> se acepta', FALSE, SQLERRM);
  END;
  ROLLBACK;

  -- RR-07 y clave foránea siguen vigentes
  BEGIN
    v_marca := insertar('RES-T008', 'cédula', 'V-28456123', v_casco, 1);
    UPDATE evaluacion SET calificacion = 6 WHERE codigo_resena = 'RES-T008';
    chequear('calificación 6 -> se rechaza', FALSE, 'se aceptó');
  EXCEPTION WHEN OTHERS THEN
    chequear('calificación 6 -> se rechaza (RR-07, ORA-02290)', SQLCODE = -2290, SQLERRM);
  END;
  ROLLBACK;
  BEGIN
    v_marca := insertar('RES-T009', 'cédula', 'V-00000000', v_casco, 1);
    chequear('visitante inexistente -> se rechaza', FALSE, 'se aceptó');
  EXCEPTION WHEN OTHERS THEN
    chequear('visitante inexistente -> se rechaza (ORA-02291 o RR-08)', SQLCODE IN (-2291, -20008), SQLERRM);
  END;
  ROLLBACK;

  DBMS_OUTPUT.PUT_LINE('--- Parte B: ' || v_ok || ' OK, ' || v_mal || ' FALLO');
END;
/

PROMPT
PROMPT === Parte C · Reporte RC-04: calidad de cada ruta ===
SELECT r.nombre_ruta,
       COUNT(e.codigo_resena) AS evaluaciones,
       ROUND(AVG(e.calificacion), 2) AS calificacion,
       ROUND(AVG(e.seguridad_percibida), 2) AS seguridad,
       NVL(SUM(e.marca_verificacion), 0) AS verificadas
  FROM ruta r LEFT JOIN evaluacion e ON e.id_objeto_evaluable = r.id_objeto_evaluable
 GROUP BY r.nombre_ruta ORDER BY r.nombre_ruta;

SELECT e.fecha_emision, SUBSTR(v.nombres, 1, INSTR(v.nombres || ' ', ' ') - 1) || ' ' || SUBSTR(v.apellidos, 1, 1) || '.' AS visitante,
       e.calificacion, e.seguridad_percibida, e.marca_verificacion, SUBSTR(e.opinion, 1, 50) AS opinion
  FROM evaluacion e
  JOIN ruta r ON r.id_objeto_evaluable = e.id_objeto_evaluable
  JOIN visitante v ON v.tipo_documento = e.tipo_documento AND v.numero_documento = e.numero_documento
 WHERE r.nombre_ruta = 'Ruta Centro Accesible'
 ORDER BY e.fecha_emision DESC;

DECLARE
  v_ok PLS_INTEGER := 0; v_mal PLS_INTEGER := 0;
  PROCEDURE esperar(p_titulo VARCHAR2, p_ruta VARCHAR2, p_n NUMBER, p_cal NUMBER, p_seg NUMBER, p_ver NUMBER) IS
    v_n NUMBER; v_cal NUMBER; v_seg NUMBER; v_ver NUMBER;
  BEGIN
    SELECT COUNT(*), ROUND(AVG(e.calificacion), 2), ROUND(AVG(e.seguridad_percibida), 2), SUM(e.marca_verificacion)
      INTO v_n, v_cal, v_seg, v_ver
      FROM evaluacion e JOIN ruta r ON r.id_objeto_evaluable = e.id_objeto_evaluable
     WHERE r.nombre_ruta = p_ruta;
    IF v_n = p_n AND v_cal = p_cal AND v_seg = p_seg AND v_ver = p_ver THEN
      v_ok := v_ok + 1; DBMS_OUTPUT.PUT_LINE('OK     ' || p_titulo);
    ELSE
      v_mal := v_mal + 1;
      DBMS_OUTPUT.PUT_LINE('FALLO  ' || p_titulo || '  ->  n=' || v_n || ' cal=' || v_cal || ' seg=' || v_seg || ' ver=' || v_ver);
    END IF;
  END;
BEGIN
  esperar('Casco Histórico: 3 evaluaciones, calificación 4, seguridad 3, 3 verificadas', 'Casco Histórico', 3, 4, 3, 3);
  esperar('Ruta Centro Accesible: 3 evaluaciones, calificación 2,33, seguridad 2,33, 1 verificada', 'Ruta Centro Accesible', 3, 2.33, 2.33, 1);
  DBMS_OUTPUT.PUT_LINE('--- Parte C: ' || v_ok || ' OK, ' || v_mal || ' FALLO');
END;
/

PROMPT
PROMPT === Parte D · Privilegios por rol ===
CONNECT app_visitante/&clave_demo@&dsn
SET SERVEROUTPUT ON SIZE UNLIMITED
SET FEEDBACK OFF
ALTER SESSION SET CURRENT_SCHEMA = rutas;
DECLARE
  v_casco rutas.ruta.id_objeto_evaluable%TYPE;
  v_marca NUMBER;
BEGIN
  SELECT id_objeto_evaluable INTO v_casco FROM ruta WHERE nombre_ruta = 'Casco Histórico';
  INSERT INTO evaluacion (codigo_resena, fecha_emision, opinion, marca_verificacion, calificacion,
                          seguridad_percibida, tipo_documento, numero_documento, id_objeto_evaluable)
  VALUES ('RES-T010', TRUNC(SYSDATE), 'Prueba desde la cuenta del visitante', 0, 5, 5, 'cédula', 'V-28456123', v_casco);
  SELECT marca_verificacion INTO v_marca FROM evaluacion WHERE codigo_resena = 'RES-T010';
  DBMS_OUTPUT.PUT_LINE(CASE WHEN v_marca = 1 THEN 'OK     ' ELSE 'FALLO  ' END ||
                       'APP_VISITANTE publica una evaluación y el trigger fija la marca en ' || v_marca);
  ROLLBACK;
EXCEPTION WHEN OTHERS THEN
  DBMS_OUTPUT.PUT_LINE('FALLO  APP_VISITANTE no pudo publicar  ->  ' || SQLERRM); ROLLBACK;
END;
/
DECLARE
  PROCEDURE negar(p_titulo VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql; ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('FALLO  BLOQUEADO  ' || p_titulo || '  ->  no fue bloqueada');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE IN (-1031, -942, -6550, -41900) THEN
      DBMS_OUTPUT.PUT_LINE('OK     BLOQUEADO  ' || p_titulo || '  ->  ' || SUBSTR(SQLERRM, 1, 50));
    ELSE
      DBMS_OUTPUT.PUT_LINE('FALLO  BLOQUEADO  ' || p_titulo || '  ->  error inesperado: ' || SQLERRM);
    END IF;
  END;
BEGIN
  negar('APP_VISITANTE no puede modificar una evaluación', q'[UPDATE evaluacion SET calificacion = 1 WHERE codigo_resena = 'RES-0001']');
  negar('APP_VISITANTE no puede borrar una evaluación', q'[DELETE FROM evaluacion WHERE codigo_resena = 'RES-0001']');
END;
/

CONNECT app_institucion/&clave_demo@&dsn
SET SERVEROUTPUT ON SIZE UNLIMITED
SET FEEDBACK OFF
ALTER SESSION SET CURRENT_SCHEMA = rutas;
DECLARE
  v_n NUMBER;
  PROCEDURE negar(p_titulo VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql; ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('FALLO  BLOQUEADO  ' || p_titulo || '  ->  no fue bloqueada');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE IN (-1031, -942, -6550, -41900) THEN
      DBMS_OUTPUT.PUT_LINE('OK     BLOQUEADO  ' || p_titulo || '  ->  ' || SUBSTR(SQLERRM, 1, 50));
    ELSE
      DBMS_OUTPUT.PUT_LINE('FALLO  BLOQUEADO  ' || p_titulo || '  ->  error inesperado: ' || SQLERRM);
    END IF;
  END;
BEGIN
  SELECT COUNT(*) INTO v_n FROM evaluacion e JOIN visitante v ON v.tipo_documento = e.tipo_documento AND v.numero_documento = e.numero_documento;
  DBMS_OUTPUT.PUT_LINE('OK     PERMITIDO  APP_INSTITUCION lee las evaluaciones con el visitante (' || v_n || ' filas)');
  negar('APP_INSTITUCION no puede publicar una evaluación',
        q'[INSERT INTO evaluacion VALUES ('RES-T011', TRUNC(SYSDATE), 'x', 0, 5, 5, 'cédula', 'V-28456123', 1)]');
END;
/

CONNECT app_ente/&clave_demo@&dsn
SET SERVEROUTPUT ON SIZE UNLIMITED
SET FEEDBACK OFF
ALTER SESSION SET CURRENT_SCHEMA = rutas;
DECLARE
  v_n NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_n FROM evaluacion e JOIN ruta r ON r.id_objeto_evaluable = e.id_objeto_evaluable;
  DBMS_OUTPUT.PUT_LINE('OK     PERMITIDO  APP_ENTE lee las evaluaciones de rutas (' || v_n || ' filas)');
EXCEPTION WHEN OTHERS THEN
  DBMS_OUTPUT.PUT_LINE('FALLO  APP_ENTE no pudo leer las evaluaciones  ->  ' || SQLERRM);
END;
/
PROMPT
PROMPT Fin de la verificación de F-04. Todas las líneas deben empezar por OK.
