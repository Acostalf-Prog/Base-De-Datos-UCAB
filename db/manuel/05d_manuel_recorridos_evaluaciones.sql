-- =====================================================================
-- RutasVenezuela · Segunda Entrega · Sistemas de Bases de Datos (UCAB)
-- Script 05d · Historial de recorridos que respalda las evaluaciones (RR-08 y RR-09) · F-04
-- Autoría: Manuel Enrique De Ponte
--
-- Ejecutar DESPUÉS de pablo/05_pablo_datos.sql (necesita las rutas y los recorridos del
-- Bloque 2) y ANTES de manuel/91_manuel_rr08_rr09.sql.
--
-- Qué hace:
--   1. Para cada una de las 42 evaluaciones de hitos del script 05b registra el paso del
--      visitante por ese hito, dentro de un recorrido de historial:
--         marca_verificacion = 1  ->  recorrido COMPLETADO sobre «Casco Histórico» (RR-09)
--         marca_verificacion = 0  ->  recorrido NO completado sobre «Ruta Centro Accesible»
--      Así toda evaluación sembrada cumple RR-08 y conserva la marca que ya tenía.
--   2. Agrega 2 recorridos adicionales y 15 evaluaciones de rutas: 6 sobre «Casco Histórico» y
--      «Ruta Centro Accesible» (una bien valorada y una de baja valoración, para el reporte RC-04) y
--      9 sobre otras rutas, respaldadas por los recorridos que siembra pablo/05_pablo_datos.sql.
--      Requiere las 18 rutas y los recorridos de ese script.
--
-- Limitación de los datos de prueba: el catálogo de prueba tiene solo dos rutas, y un recorrido
-- pertenece siempre a una ruta. Los recorridos de historial se asocian a esas dos rutas aunque
-- el hito visitado esté en otro estado; la formalización de RR-08 no exige que el hito
-- pertenezca a la ruta del recorrido cuando lo evaluado es el hito. Como consecuencia, los tres
-- visitantes de prueba tienen un recorrido completado sobre «Casco Histórico» (RR-09).
-- =====================================================================
SET DEFINE OFF
SET SERVEROUTPUT ON

DECLARE
  c_estado    CONSTANT VARCHAR2(60)  := 'Distrito Capital';
  c_municipio CONSTANT VARCHAR2(100) := 'Libertador';
  c_casco     CONSTANT VARCHAR2(150) := 'Casco Histórico';
  c_centro    CONSTANT VARCHAR2(150) := 'Ruta Centro Accesible';
  v_n    PLS_INTEGER := 0;
  v_pasos PLS_INTEGER := 0;

  PROCEDURE recorrido(p_tipo VARCHAR2, p_num VARCHAR2, p_inicio DATE, p_completado NUMBER, p_ruta VARCHAR2) IS
  BEGIN
    INSERT INTO recorrido_realizado (tipo_documento, numero_documento, fecha_hora_inicio, completado,
                                     nombre_estado, nombre_municipio, nombre_ruta)
    VALUES (p_tipo, p_num, p_inicio, p_completado, c_estado, c_municipio, p_ruta);
  END recorrido;

  PROCEDURE paso_plaza(p_tipo VARCHAR2, p_num VARCHAR2, p_inicio DATE) IS
  BEGIN
    INSERT INTO pasa_por VALUES (p_tipo, p_num, p_inicio, c_estado, c_municipio, 'Catedral', 'Plaza Bolívar de Caracas');
  END paso_plaza;

  PROCEDURE evaluar_ruta(p_codigo VARCHAR2, p_fecha DATE, p_tipo VARCHAR2, p_num VARCHAR2, p_ruta VARCHAR2,
                         p_cal NUMBER, p_seg NUMBER, p_marca NUMBER, p_opinion VARCHAR2,
                         p_estado VARCHAR2 DEFAULT 'Distrito Capital', p_municipio VARCHAR2 DEFAULT 'Libertador') IS
    v_obj ruta.id_objeto_evaluable%TYPE;
  BEGIN
    SELECT id_objeto_evaluable INTO v_obj FROM ruta
     WHERE nombre_estado = p_estado AND nombre_municipio = p_municipio AND nombre_ruta = p_ruta;
    INSERT INTO evaluacion (codigo_resena, fecha_emision, opinion, marca_verificacion, calificacion,
                            seguridad_percibida, tipo_documento, numero_documento, id_objeto_evaluable)
    VALUES (p_codigo, p_fecha, p_opinion, p_marca, p_cal, p_seg, p_tipo, p_num, v_obj);
  END evaluar_ruta;
BEGIN
  -- ---------- 1. Un recorrido de historial por cada evaluación de hito ----------
  FOR e IN (SELECT ev.tipo_documento, ev.numero_documento, ev.fecha_emision, ev.marca_verificacion,
                   h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
              FROM evaluacion ev
              JOIN hito h ON h.id_objeto_evaluable = ev.id_objeto_evaluable
             ORDER BY ev.codigo_resena) LOOP
    v_n := v_n + 1;
    DECLARE
      -- un minuto distinto por evaluación: la clave del recorrido incluye la fecha y hora de inicio
      v_inicio DATE := e.fecha_emision - 1 + 9 / 24 + v_n / 1440;
    BEGIN
      recorrido(e.tipo_documento, e.numero_documento, v_inicio, e.marca_verificacion,
                CASE WHEN e.marca_verificacion = 1 THEN c_casco ELSE c_centro END);
      INSERT INTO pasa_por VALUES (e.tipo_documento, e.numero_documento, v_inicio,
                                   e.nombre_estado, e.nombre_municipio, e.nombre_parroquia, e.nombre_hito);
      v_pasos := v_pasos + 1;
    END;
  END LOOP;

  -- ---------- 2. Recorridos y evaluaciones sobre las rutas ----------
  -- Casco Histórico: los tres visitantes ya tienen un recorrido COMPLETADO (el de Pablo o el de historial).
  -- Ruta Centro Accesible: V-19876543 ya tiene un recorrido NO completado con paso por la Plaza (Pablo).
  recorrido('cédula',    'V-28456123', TRUNC(SYSDATE) - 20 + 10 / 24, 1, c_centro);       -- completado
  recorrido('pasaporte', 'P-89451230', TRUNC(SYSDATE) - 15 + 10 / 24, 0, c_centro);       -- solo paso
  paso_plaza('pasaporte', 'P-89451230', TRUNC(SYSDATE) - 15 + 10 / 24);

  evaluar_ruta('RES-0043', TRUNC(SYSDATE) - 1,  'cédula',    'V-28456123', c_casco,  5, 4, 1,
               'Recorrido completo muy bien organizado: las tres paradas están cerca y bien señalizadas.');
  evaluar_ruta('RES-0044', TRUNC(SYSDATE) - 29, 'cédula',    'V-19876543', c_casco,  4, 3, 1,
               'Ruta muy completa. Conviene hacerla en la mañana; por la tarde hay menos afluencia.');
  evaluar_ruta('RES-0045', TRUNC(SYSDATE) - 11, 'pasaporte', 'P-89451230', c_casco,  3, 2, 1,
               'Recorrido interesante, pero la zona se siente poco segura al caer la tarde.');
  evaluar_ruta('RES-0046', TRUNC(SYSDATE) - 1,  'cédula',    'V-19876543', c_centro, 2, 2, 0,
               'No terminé el recorrido: aceras en mal estado y poca información para personas con movilidad reducida.');
  evaluar_ruta('RES-0047', TRUNC(SYSDATE) - 19, 'cédula',    'V-28456123', c_centro, 3, 2, 1,
               'La ruta se anuncia como accesible, pero varios tramos no lo son. Mejorable.');
  evaluar_ruta('RES-0048', TRUNC(SYSDATE) - 14, 'pasaporte', 'P-89451230', c_centro, 2, 3, 0,
               'Solo llegué a la plaza: poca señalización y no recomendable para visitantes con silla de ruedas.');

  -- Evaluaciones de otras rutas, respaldadas por los recorridos que siembra pablo/05_pablo_datos.sql
  -- (cada visitante evalúa una ruta que Pablo registró como recorrida por él).
  evaluar_ruta('RES-0049', TRUNC(SYSDATE) - 17, 'cédula',    'V-28456123', 'Ruta Patrimonial Norte', 5, 5, 1,
               'Recorrido muy completo por el norte de Caracas: Panteón y Quinta de Anauco impecables.');
  evaluar_ruta('RES-0050', TRUNC(SYSDATE) - 11, 'cédula',    'V-19876543', 'Paseo Urbano Altamira', 4, 4, 1,
               'Paseo corto y agradable, bien iluminado al caer la tarde.', 'Miranda', 'Chacao');
  evaluar_ruta('RES-0051', TRUNC(SYSDATE) - 6,  'cédula',    'V-28456123', 'Ruta Histórica de Valencia', 4, 3, 1,
               'Buena ruta histórica; el tramo central tiene mucho tráfico.', 'Carabobo', 'Valencia');
  evaluar_ruta('RES-0052', TRUNC(SYSDATE) - 9,  'cédula',    'V-19876543', 'Circuito Religioso de Caracas', 5, 4, 1,
               'Circuito muy bien organizado, con iglesias y santuarios de gran valor.');
  evaluar_ruta('RES-0053', TRUNC(SYSDATE) - 5,  'cédula',    'V-19876543', 'Peregrinación y Centro Larense', 4, 4, 1,
               'Recorrido tranquilo y bien señalizado hasta el santuario.', 'Lara', 'Iribarren');
  evaluar_ruta('RES-0054', TRUNC(SYSDATE) - 13, 'pasaporte', 'P-89451230', 'Cumbre y Casco Merideño', 5, 4, 1,
               'Vistas espectaculares y un casco histórico encantador. Llevar abrigo.', 'Mérida', 'Libertador');
  evaluar_ruta('RES-0055', TRUNC(SYSDATE) - 8,  'pasaporte', 'P-89451230', 'Sendero de los Chorros', 4, 3, 1,
               'Sendero hermoso; un escalón de piedra estaba suelto en el tramo 2.', 'Mérida', 'Libertador');
  evaluar_ruta('RES-0056', TRUNC(SYSDATE) - 4,  'pasaporte', 'P-89451230', 'Patrimonio y Médanos de Coro', 3, 3, 1,
               'Paisaje único, aunque hace mucho calor y falta sombra en los médanos.', 'Falcón', 'Miranda');
  evaluar_ruta('RES-0057', TRUNC(SYSDATE) - 2,  'pasaporte', 'P-89451230', 'Ruta Tradicional de El Hatillo', 3, 2, 0,
               'Solo llegué hasta la plaza; la ruta carece de señalización y de acceso para vehículos adaptados.', 'Miranda', 'El Hatillo');

  DBMS_OUTPUT.PUT_LINE('Pasos de historial registrados: ' || v_pasos || ' · evaluaciones de ruta: 15');
END;
/

COMMIT;

SELECT 'recorrido_realizado' AS tabla, COUNT(*) AS filas FROM recorrido_realizado
UNION ALL SELECT 'pasa_por', COUNT(*) FROM pasa_por
UNION ALL SELECT 'evaluacion', COUNT(*) FROM evaluacion;
