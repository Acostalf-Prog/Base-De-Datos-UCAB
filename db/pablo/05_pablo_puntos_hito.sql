-- =====================================================================
-- RutasVenezuela · Segunda Entrega · Sistemas de Bases de Datos (UCAB)
-- Script 05 · Puntos de ruta y elementos afectables reservados para hitos
-- Autoría: Pablo Morillo
-- Ejecutar una vez DESPUÉS de 02, 03, 90 y 04, pero ANTES de 05_manuel_datos.sql.
--
-- En 05_manuel_datos.sql y 05b_manuel_datos_ampliacion.sql, Manuel asigna:
--   Puntos de ruta (2101-2103 y 2111-2135):
--     2101 -> Distrito Capital / Libertador / Catedral / Plaza Bolívar de Caracas
--     2102 -> Distrito Capital / Libertador / Catedral / Catedral de Caracas
--     2103 -> Distrito Capital / Libertador / Catedral / Casa Natal del Libertador
--     2111 -> Distrito Capital / Libertador / Altagracia / Panteón Nacional
--     2112 -> Distrito Capital / Libertador / Santa Teresa / Basílica de Santa Teresa
--     2113 -> Distrito Capital / Libertador / San Bernardino / Quinta de Anauco
--     2114 -> Miranda / Chacao / Chacao / Plaza Francia de Altamira
--     2115 -> Miranda / Sucre / Petare / Casco histórico de Petare
--     2116 -> Miranda / El Hatillo / El Hatillo / Plaza Bolívar de El Hatillo
--     2117 -> Mérida / Libertador / Sagrario / Catedral de Mérida
--     2118 -> Mérida / Libertador / Sagrario / Plaza Bolívar de Mérida
--     2119 -> Mérida / Libertador / Milla / Parque Los Chorros de Milla
--     2120 -> Falcón / Miranda / San Antonio / Casco histórico de Coro
--     2121 -> Falcón / Miranda / San Antonio / Parque Nacional Los Médanos de Coro
--     2122 -> Carabobo / Valencia / Catedral / Catedral de Valencia
--     2123 -> Carabobo / Valencia / Catedral / Plaza Bolívar de Valencia
--     2124 -> Carabobo / Valencia / Negro Primero / Campo de Carabobo
--     2125 -> Lara / Iribarren / Catedral / Plaza Bolívar de Barquisimeto
--     2126 -> Lara / Iribarren / Santa Rosa / Santuario de la Divina Pastora
--     2127 -> Zulia / Maracaibo / Chiquinquirá / Basílica de Nuestra Señora de Chiquinquirá
--     2128 -> Zulia / Maracaibo / Bolívar / Teatro Baralt
--     2129 -> Nueva Esparta / Arismendi / Sin parroquia / Catedral de La Asunción
--     2130 -> Nueva Esparta / Arismendi / Sin parroquia / Castillo de Santa Rosa
--     2131 -> Bolívar / Caroní / Cachamay / Parque Cachamay
--     2132 -> Aragua / Girardot / Urbana Madre María de San José / Plaza Bolívar de Maracay
--     2133 -> Aragua / Girardot / No Urbana Choroní / Pueblo de Choroní
--     2134 -> La Guaira / Vargas / La Guaira / Casa Guipuzcoana
--     2135 -> Sucre / Sucre / Altagracia / Castillo de San Antonio de la Eminencia
--   Elementos afectables para incidencias sobre hitos (2251-2253):
--     2251 -> Mérida / Libertador / Sagrario / Plaza Bolívar de Mérida
--     2252 -> La Guaira / Vargas / La Guaira / Casa Guipuzcoana
--     2253 -> Sucre / Sucre / Altagracia / Castillo de San Antonio de la Eminencia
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
   WHERE id_punto_de_ruta IN (2101, 2102, 2103)
      OR id_punto_de_ruta BETWEEN 2111 AND 2135;

  IF v_existentes <> 0 THEN
    RAISE_APPLICATION_ERROR(
      -20001,
      'Los puntos reservados (2101-2103 o 2111-2135) ya existen. Ejecute este seed una sola vez en una base limpia.'
    );
  END IF;

  SELECT COUNT(*)
    INTO v_existentes
    FROM elemento_afectable
   WHERE id_elemento_afectable BETWEEN 2251 AND 2253;

  IF v_existentes <> 0 THEN
    RAISE_APPLICATION_ERROR(
      -20001,
      'Los elementos afectables reservados (2251-2253) ya existen. Ejecute este seed una sola vez en una base limpia.'
    );
  END IF;

  INSERT INTO punto_de_ruta (id_punto_de_ruta) VALUES (2101);
  INSERT INTO punto_de_ruta (id_punto_de_ruta) VALUES (2102);
  INSERT INTO punto_de_ruta (id_punto_de_ruta) VALUES (2103);

  FOR i IN 2111 .. 2135 LOOP
    INSERT INTO punto_de_ruta (id_punto_de_ruta) VALUES (i);
  END LOOP;

  FOR i IN 2251 .. 2253 LOOP
    INSERT INTO elemento_afectable (id_elemento_afectable) VALUES (i);
  END LOOP;

  COMMIT;
  DBMS_OUTPUT.PUT_LINE(
    'Creados 28 puntos de ruta (2101-2103, 2111-2135) y 3 elementos afectables (2251-2253) para los hitos del Bloque 1.'
  );
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE;
END;
/
