-- =====================================================================
-- RutasVenezuela · Segunda Entrega · Sistemas de Bases de Datos (UCAB)
-- Script 07 · Pruebas de las restricciones del Bloque 1
-- Autoría: Manuel Enrique De Ponte
-- Ejecutar DESPUÉS de los scripts 01, 04 y 05 (y 90), de pablo/05_pablo_datos.sql y de 91 (la prueba RR-07
-- de la evaluación usa un recorrido sembrado por Pablo y el trigger de RR-08).
-- Cada prueba intenta una operación INVÁLIDA y comprueba que la base de datos la rechaza
-- con el error esperado. Al final se prueban operaciones VÁLIDAS.
-- Resultado esperado: todas las líneas empiezan por «OK» y el resumen indica 0 fallos.
-- Las pruebas no dejan datos: cada operación aceptada por error se deshace (ROLLBACK).
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

DECLARE
  v_ok  PLS_INTEGER := 0;
  v_mal PLS_INTEGER := 0;

  -- Ejecuta p_sql, que DEBE fallar con un mensaje que contenga p_esperado.
  PROCEDURE probar(p_regla IN VARCHAR2, p_titulo IN VARCHAR2, p_sql IN VARCHAR2, p_esperado IN VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    ROLLBACK;
    v_mal := v_mal + 1;
    DBMS_OUTPUT.PUT_LINE('FALLO  ' || p_regla || ' · ' || p_titulo || ' -> la operación fue aceptada y no debía serlo.');
  EXCEPTION
    WHEN OTHERS THEN
      IF INSTR(UPPER(SQLERRM), UPPER(p_esperado)) > 0 THEN
        v_ok := v_ok + 1;
        DBMS_OUTPUT.PUT_LINE('OK     ' || p_regla || ' · ' || p_titulo);
        DBMS_OUTPUT.PUT_LINE('         ' || REPLACE(SUBSTR(SQLERRM, 1, 160), CHR(10), ' '));
      ELSE
        v_mal := v_mal + 1;
        DBMS_OUTPUT.PUT_LINE('FALLO  ' || p_regla || ' · ' || p_titulo || ' -> error distinto del esperado (' || p_esperado || '):');
        DBMS_OUTPUT.PUT_LINE('         ' || REPLACE(SUBSTR(SQLERRM, 1, 160), CHR(10), ' '));
      END IF;
  END probar;

BEGIN
  DBMS_OUTPUT.PUT_LINE('=== Pruebas del Bloque 1: operaciones inválidas (deben ser rechazadas) ===');

  -- RR-01 Coordenadas del hito
  probar('RR-01', 'latitud fuera de rango (95)',
    q'[INSERT INTO hito (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, latitud, longitud, elevacion, estado_operativo, libre_acceso)
       VALUES ('Distrito Capital', 'Libertador', 'Catedral', 'Hito de prueba', 95, -66.9, 900, 'disponible', 1)]',
    'CK_HITO_COORDENADAS');
  probar('RR-01', 'longitud fuera de rango (-190)',
    q'[INSERT INTO hito (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, latitud, longitud, elevacion, estado_operativo, libre_acceso)
       VALUES ('Distrito Capital', 'Libertador', 'Catedral', 'Hito de prueba', 10.5, -190, 900, 'disponible', 1)]',
    'CK_HITO_COORDENADAS');

  -- RR-03 Coherencia del horario de visita
  probar('RR-03', 'apertura posterior al cierre (18:00-09:00)',
    q'[INSERT INTO hito_horario_visita (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, hora_apertura, hora_cierre)
       VALUES ('Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas', '18:00', '09:00')]',
    'CK_HITO_HORARIO_ORDEN');
  probar('RR-03', 'hora con formato inválido (25:00)',
    q'[INSERT INTO hito_horario_visita (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, hora_apertura, hora_cierre)
       VALUES ('Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas', '25:00', '26:00')]',
    'CK_HITO_HORARIO_FORMATO');

  -- RR-04 Estado operativo del hito
  probar('RR-04', 'estado operativo no permitido («abierto»)',
    q'[INSERT INTO hito (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, latitud, longitud, elevacion, estado_operativo, libre_acceso)
       VALUES ('Distrito Capital', 'Libertador', 'Catedral', 'Hito de prueba', 10.5, -66.9, 900, 'abierto', 1)]',
    'CK_HITO_ESTADO');

  -- RR-05 Fechas del evento
  probar('RR-05', 'fecha de fin anterior a la de inicio',
    q'[INSERT INTO evento (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, nombre_evento, fecha_inicio, fecha_fin)
       VALUES ('Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional', 'Evento de prueba', DATE '2027-05-10', DATE '2027-05-01')]',
    'CK_EVENTO_FECHAS');

  -- RR-06 Parámetros del anclaje de realidad aumentada (Panteón Nacional no tiene anclaje cargado)
  probar('RR-06', 'azimut igual a 360 (debe ser menor que 360)',
    q'[INSERT INTO anclaje_de_ra (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, latitud, longitud, altitud_sobre_suelo, azimut, inclinacion, rotacion, identificador_recurso_3d, radio_activacion_m, escala)
       VALUES ('Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional', 10.51, -66.91, 1.5, 360, 0, 0, 'recursos/ra/prueba.glb', 30, 1)]',
    'CK_ANCLAJE_ANGULOS');
  probar('RR-06', 'radio de activación no positivo',
    q'[INSERT INTO anclaje_de_ra (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, latitud, longitud, altitud_sobre_suelo, azimut, inclinacion, rotacion, identificador_recurso_3d, radio_activacion_m, escala)
       VALUES ('Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional', 10.51, -66.91, 1.5, 90, 0, 0, 'recursos/ra/prueba.glb', 0, 1)]',
    'CK_ANCLAJE_RADIO_ESCALA');

  -- Claves compuestas según la Entrega 1 (CRUD-01 y CRUD-05)
  probar('PK', 'evento duplicado (mismo hito, nombre y fecha de inicio)',
    q'[INSERT INTO evento (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, nombre_evento, fecha_inicio, fecha_fin)
       VALUES ('Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas', 'Aniversario de la fundación de Caracas', DATE '2027-07-25', DATE '2027-07-26')]',
    'PK_EVENTO');
  probar('PK', 'anclaje duplicado (mismo hito, latitud, longitud y altitud sobre el suelo)',
    q'[INSERT INTO anclaje_de_ra (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, latitud, longitud, altitud_sobre_suelo, azimut, inclinacion, rotacion, identificador_recurso_3d, radio_activacion_m, escala)
       VALUES ('Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas', 10.506100, -66.914600, 1.50, 10, 0, 0, 'recursos/ra/otro.glb', 20, 1)]',
    'PK_ANCLAJE_DE_RA');

  -- RR-07 Escala de la evaluación. Desde el script 91 el trigger de RR-08 se ejecuta ANTES que las
  -- restricciones de la tabla, así que la prueba usa una evaluación respaldada por un recorrido
  -- (V-28456123 completó «Casco Histórico», sembrado por pablo/05_pablo_datos.sql) y solo la escala es inválida.
  probar('RR-07', 'calificación de 6 estrellas',
    q'[INSERT INTO evaluacion (codigo_resena, fecha_emision, opinion, marca_verificacion, calificacion, seguridad_percibida, tipo_documento, numero_documento, id_objeto_evaluable)
       SELECT 'PRUEBA-01', SYSDATE, 'Prueba', 0, 6, 3, 'cédula', 'V-28456123', r.id_objeto_evaluable
         FROM ruta r WHERE r.nombre_estado = 'Distrito Capital' AND r.nombre_municipio = 'Libertador' AND r.nombre_ruta = 'Casco Histórico']',
    'CK_EVALUACION_CALIFICACION');

  -- RR-02 Libre acceso y horario de visita
  probar('RR-02', 'agregar horario a un hito de libre acceso (Plaza Bolívar de Caracas)',
    q'[INSERT INTO hito_horario_visita (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, hora_apertura, hora_cierre)
       VALUES ('Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas', '08:00', '17:00')]',
    'RR-02');
  probar('RR-02', 'marcar como libre un hito que tiene horarios (Catedral de Caracas)',
    q'[UPDATE hito SET libre_acceso = 1
        WHERE nombre_estado = 'Distrito Capital' AND nombre_municipio = 'Libertador'
          AND nombre_parroquia = 'Catedral' AND nombre_hito = 'Catedral de Caracas']',
    'RR-02');
  probar('RR-02', 'borrar el único horario de un hito con horario (Casa Natal del Libertador)',
    q'[DELETE FROM hito_horario_visita
        WHERE nombre_estado = 'Distrito Capital' AND nombre_municipio = 'Libertador'
          AND nombre_parroquia = 'Catedral' AND nombre_hito = 'Casa Natal del Libertador']',
    'RR-02');
  probar('RR-02', 'registrar un hito con horario pero sin horarios',
    q'[BEGIN pkg_hito.registrar('Distrito Capital', 'Libertador', 'Catedral', 'Hito de prueba',
         10.5, -66.9, 900, 'disponible', 0, 'Plaza', NULL); END;]',
    'RR-02');
  probar('RR-02', 'registrar un hito de libre acceso con horarios',
    q'[BEGIN pkg_hito.registrar('Distrito Capital', 'Libertador', 'Catedral', 'Hito de prueba',
         10.5, -66.9, 900, 'disponible', 1, 'Plaza', '09:00-17:00'); END;]',
    'RR-02');

  -- RR-33 Todo hito tiene al menos una categoría
  probar('RR-33', 'registrar un hito sin categorías',
    q'[BEGIN pkg_hito.registrar('Distrito Capital', 'Libertador', 'Catedral', 'Hito de prueba',
         10.5, -66.9, 900, 'disponible', 1, NULL, NULL); END;]',
    'RR-33');
  probar('RR-33', 'quitar la única categoría de un hito (Panteón Nacional)',
    q'[BEGIN pkg_hito.quitar_categoria('Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional', 'Monumento histórico'); END;]',
    'RR-33');

  -- Integridad referencial y claves compuestas
  probar('FK', 'hito en una parroquia que no existe',
    q'[INSERT INTO hito (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, latitud, longitud, elevacion, estado_operativo, libre_acceso)
       VALUES ('Distrito Capital', 'Libertador', 'Parroquia Inexistente', 'Hito de prueba', 10.5, -66.9, 900, 'disponible', 1)]',
    'FK_HITO_PARROQUIA');
  probar('PK', 'hito duplicado (misma clave compuesta)',
    q'[INSERT INTO hito (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, latitud, longitud, elevacion, estado_operativo, libre_acceso)
       VALUES ('Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas', 10.5, -66.9, 900, 'disponible', 1)]',
    'PK_HITO');

  DBMS_OUTPUT.PUT_LINE('');
  DBMS_OUTPUT.PUT_LINE('Resumen de pruebas inválidas: ' || v_ok || ' correctas, ' || v_mal || ' con fallo.');
END;
/

-- ---------- Operaciones VÁLIDAS (deben ejecutarse sin error y dejar la auditoría en cero) ----------
SET SERVEROUTPUT ON
BEGIN
  DBMS_OUTPUT.PUT_LINE('=== Operaciones válidas ===');

  -- Alta de un hito de libre acceso y de otro con dos horarios
  pkg_hito.registrar('Miranda', 'Chacao', 'Chacao', 'Hito de prueba libre', 10.4970, -66.8530, 900, 'disponible', 1, 'Plaza|Parque', NULL);
  pkg_hito.registrar('Miranda', 'Chacao', 'Chacao', 'Hito de prueba con horario', 10.4971, -66.8531, 900, 'disponible', 0,
                     'Museo', '09:00-12:00|14:00-17:00');
  DBMS_OUTPUT.PUT_LINE('OK     alta de hito libre y de hito con dos horarios');

  -- Un mismo hito admite varios anclajes (posición distinta) y eventos del mismo nombre con otra fecha de inicio
  INSERT INTO anclaje_de_ra (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, latitud, longitud, altitud_sobre_suelo, azimut, inclinacion, rotacion, identificador_recurso_3d, radio_activacion_m, escala)
    VALUES ('Miranda', 'Chacao', 'Chacao', 'Hito de prueba libre', 10.4970, -66.8530, 1.00, 0, 0, 0, 'recursos/ra/prueba_a.glb', 25, 1);
  INSERT INTO anclaje_de_ra (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, latitud, longitud, altitud_sobre_suelo, azimut, inclinacion, rotacion, identificador_recurso_3d, radio_activacion_m, escala)
    VALUES ('Miranda', 'Chacao', 'Chacao', 'Hito de prueba libre', 10.4970, -66.8530, 3.00, 90, 0, 0, 'recursos/ra/prueba_b.glb', 25, 1);
  INSERT INTO evento (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, nombre_evento, fecha_inicio, fecha_fin)
    VALUES ('Miranda', 'Chacao', 'Chacao', 'Hito de prueba libre', 'Feria de prueba', DATE '2027-03-01', DATE '2027-03-02');
  INSERT INTO evento (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, nombre_evento, fecha_inicio, fecha_fin)
    VALUES ('Miranda', 'Chacao', 'Chacao', 'Hito de prueba libre', 'Feria de prueba', DATE '2028-03-01', DATE '2028-03-02');
  DBMS_OUTPUT.PUT_LINE('OK     dos anclajes en un mismo hito y dos eventos del mismo nombre con distinta fecha de inicio');

  -- Quitar un horario (queda otro) y una categoría (queda otra)
  pkg_hito.quitar_horario('Miranda', 'Chacao', 'Chacao', 'Hito de prueba con horario', '14:00', '17:00');
  pkg_hito.agregar_categoria('Miranda', 'Chacao', 'Chacao', 'Hito de prueba con horario', 'Monumento histórico');
  pkg_hito.quitar_categoria('Miranda', 'Chacao', 'Chacao', 'Hito de prueba con horario', 'Museo');
  DBMS_OUTPUT.PUT_LINE('OK     quitar un horario y una categoría cuando queda al menos uno');

  -- Cambiar entre libre acceso y con horario
  pkg_hito.cambiar_libre_acceso('Miranda', 'Chacao', 'Chacao', 'Hito de prueba con horario', 1);
  pkg_hito.cambiar_libre_acceso('Miranda', 'Chacao', 'Chacao', 'Hito de prueba libre', 0, '10:00-16:00');
  DBMS_OUTPUT.PUT_LINE('OK     cambio libre <-> con horario en ambos sentidos');

  -- Auditoría: debe haber cero violaciones
  DECLARE v_n PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO v_n FROM v_b1_violaciones;
    DBMS_OUTPUT.PUT_LINE(CASE WHEN v_n = 0 THEN 'OK     ' ELSE 'FALLO  ' END ||
                         'auditoría V_B1_VIOLACIONES: ' || v_n || ' violaciones');
  END;

  -- Eliminación de los hitos de prueba (la bandera interna permite borrar horarios y categorías)
  pkg_hito.eliminar('Miranda', 'Chacao', 'Chacao', 'Hito de prueba libre');
  pkg_hito.eliminar('Miranda', 'Chacao', 'Chacao', 'Hito de prueba con horario');
  DBMS_OUTPUT.PUT_LINE('OK     eliminación de los hitos de prueba');

  ROLLBACK;   -- nada de lo anterior queda en la base
END;
/

-- ---------- Nombres repetidos que se distinguen por la clave compuesta ----------
-- El listado oficial repite nombres en distintos estados (p. ej. el municipio «Sucre»).
-- Cada fila es distinta porque la clave incluye estado (y municipio, en las parroquias).
SET LINESIZE 120
SET PAGESIZE 50
COLUMN nombre_estado FORMAT A20
COLUMN nombre_municipio FORMAT A25
COLUMN nombre_parroquia FORMAT A20
COLUMN veces_repetido FORMAT 999
SELECT nombre_municipio, COUNT(*) AS veces_repetido
  FROM municipio GROUP BY nombre_municipio HAVING COUNT(*) > 1
 ORDER BY veces_repetido DESC, nombre_municipio FETCH FIRST 5 ROWS ONLY;
SELECT nombre_parroquia, nombre_municipio, nombre_estado
  FROM parroquia WHERE nombre_parroquia = 'Catedral' ORDER BY nombre_estado;
