-- =====================================================================
-- RutasVenezuela · Segunda Entrega · Sistemas de Bases de Datos (UCAB)
-- Script 05 · Puntos de ruta reservados para los hitos de demostración
-- Autoría: Pablo Morillo
-- Ejecutar una vez DESPUÉS de 02, 03, 90 y 04, pero ANTES de 05_manuel_datos.sql.
--
-- En su script 05, Manuel debe asignar:
--   2101 -> Plaza Bolívar de Caracas
--   2102 -> Catedral de Caracas
--   2103 -> Casa Natal del Libertador
-- No se actualizan aquí tablas que pertenecen al Bloque 1.
-- =====================================================================

SET DEFINE OFF
SET SERVEROUTPUT ON

DECLARE
  v_existentes PLS_INTEGER;
BEGIN
  SELECT COUNT(*)
    INTO v_existentes
    FROM punto_de_ruta
   WHERE id_punto_de_ruta IN (2101, 2102, 2103);

  IF v_existentes <> 0 THEN
    RAISE_APPLICATION_ERROR(
      -20001,
      'Los puntos 2101-2103 ya existen. Ejecute este seed una sola vez en una base limpia.'
    );
  END IF;

  INSERT INTO punto_de_ruta (id_punto_de_ruta) VALUES (2101);
  INSERT INTO punto_de_ruta (id_punto_de_ruta) VALUES (2102);
  INSERT INTO punto_de_ruta (id_punto_de_ruta) VALUES (2103);

  COMMIT;
  DBMS_OUTPUT.PUT_LINE(
    'Creados los puntos 2101-2103. El script de datos del Bloque 1 debe asignarlos a los hitos documentados.'
  );
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE;
END;
/
