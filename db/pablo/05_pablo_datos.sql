-- =====================================================================
-- RutasVenezuela · Segunda Entrega · Sistemas de Bases de Datos (UCAB)
-- Script 05 · Datos de prueba del Bloque 2 «Rutas, vías y alertas»
-- Autoría: Pablo Morillo
-- Ejecutar una vez DESPUÉS de los scripts 01, 02, 03 y 90, los tres scripts 04,
-- 05_manuel_datos.sql y 05_alonso_datos.sql.
-- El seed de Alonso tiene una dependencia circular: necesita la ruta y el guía
-- adscrito para insertar su promoción, pero este script necesita los reportantes
-- que Alonso crea. Coordinar con Alonso para ejecutar la carga de promociones
-- después de este script; no repetir su seed completo.
--
-- Prerrequisito de integración: Manuel debe asignar los puntos 2101-2103
-- reservados en 05_pablo_puntos_hito.sql a los tres hitos indicados allí.
-- Las claves y los datos de las tablas ajenas se consultan, no se modifican.
--
-- Ubicaciones, coordenadas, vías, horarios, fechas e incidencias son
-- ilustrativos y están pensados para la demostración, no son datos oficiales.
-- El seed se ejecuta una sola vez sobre una base recién cargada.
-- =====================================================================

SET DEFINE OFF
SET SERVEROUTPUT ON

DECLARE
  v_count         PLS_INTEGER;
  v_num_prorroga  incidencia.numero_reporte%TYPE;
  v_obj_fija      objeto_evaluable.id_objeto_evaluable%TYPE;
  v_obj_dinamica  objeto_evaluable.id_objeto_evaluable%TYPE;
  v_inicio_fijo   recorrido_realizado.fecha_hora_inicio%TYPE :=
    TRUNC(SYSDATE) - 2 + 9 / 24;
  v_inicio_dinamico recorrido_realizado.fecha_hora_inicio%TYPE :=
    TRUNC(SYSDATE) - 1 + 10 / 24;
BEGIN
  SELECT COUNT(*)
    INTO v_count
    FROM hito
   WHERE (nombre_estado = 'Distrito Capital'
          AND nombre_municipio = 'Libertador'
          AND nombre_parroquia = 'Catedral'
          AND nombre_hito = 'Plaza Bolívar de Caracas'
          AND id_punto_de_ruta = 2101)
      OR (nombre_estado = 'Distrito Capital'
          AND nombre_municipio = 'Libertador'
          AND nombre_parroquia = 'Catedral'
          AND nombre_hito = 'Catedral de Caracas'
          AND id_punto_de_ruta = 2102)
      OR (nombre_estado = 'Distrito Capital'
          AND nombre_municipio = 'Libertador'
          AND nombre_parroquia = 'Catedral'
          AND nombre_hito = 'Casa Natal del Libertador'
          AND id_punto_de_ruta = 2103);
  IF v_count <> 3 THEN
    RAISE_APPLICATION_ERROR(
      -20001,
      'Falta integrar los hitos de Manuel con los puntos 2101-2103; no se cargaron datos del Bloque 2.'
    );
  END IF;

  SELECT COUNT(*)
    INTO v_count
    FROM punto_de_ruta
   WHERE id_punto_de_ruta IN (2104, 2105);
  IF v_count <> 0 THEN
    RAISE_APPLICATION_ERROR(
      -20001,
      'Los puntos 2104-2105 ya existen; use una base limpia.'
    );
  END IF;

  SELECT COUNT(*)
    INTO v_count
    FROM visitante
   WHERE (tipo_documento = 'cédula' AND numero_documento = 'V-28456123')
      OR (tipo_documento = 'cédula' AND numero_documento = 'V-19876543')
      OR (tipo_documento = 'pasaporte' AND numero_documento = 'P-89451230');
  IF v_count <> 3 THEN
    RAISE_APPLICATION_ERROR(
      -20001,
      'Ejecute 05_alonso_datos.sql antes: faltan visitantes requeridos por los recorridos y las rutas dinámicas.'
    );
  END IF;

  SELECT COUNT(*)
    INTO v_count
    FROM guia_o_baquiano
   WHERE (codigo_licencia = 'G-0231' AND rtn = 'RTN-04512')
      OR (codigo_licencia = 'G-0145' AND rtn = 'RTN-03877');
  IF v_count <> 2 THEN
    RAISE_APPLICATION_ERROR(
      -20001,
      'Ejecute 05_alonso_datos.sql antes: faltan guías requeridos por la adscripción de rutas.'
    );
  END IF;

  SELECT COUNT(*)
    INTO v_count
    FROM funcionario_publico
   WHERE (rif_institucion = 'G-20001234-1'
          AND nombre_funcionario = 'Carlos Eduardo Mendoza')
      OR (rif_institucion = 'G-20009012-3'
          AND nombre_funcionario = 'Luis Enrique Briceño');
  IF v_count <> 2 THEN
    RAISE_APPLICATION_ERROR(
      -20001,
      'Ejecute 05_alonso_datos.sql antes: faltan funcionarios para verificar y cerrar incidencias.'
    );
  END IF;

  SELECT COUNT(*)
    INTO v_count
    FROM reportante
   WHERE id_reportante IN (3005, 3006, 3007, 3008);
  IF v_count <> 4 THEN
    RAISE_APPLICATION_ERROR(
      -20001,
      'Ejecute 05_alonso_datos.sql antes: faltan reportantes para las incidencias de demostración.'
    );
  END IF;

  SELECT COUNT(*)
    INTO v_count
    FROM categoria
   WHERE nombre_categoria IN ('Casco histórico', 'Monumento histórico', 'Arquitectura patrimonial');
  IF v_count <> 3 THEN
    RAISE_APPLICATION_ERROR(
      -20001,
      'Faltan categorías cargadas por 05_manuel_datos.sql.'
    );
  END IF;

  SELECT COUNT(*)
    INTO v_count
    FROM punto_de_ruta
   WHERE id_punto_de_ruta IN (2101, 2102, 2103, 2104, 2105);
  IF v_count <> 3 THEN
    RAISE_APPLICATION_ERROR(
      -20001,
      'Se esperaban exactamente los puntos 2101-2103 reservados para los hitos.'
    );
  END IF;

  SELECT COUNT(*)
    INTO v_count
    FROM elemento_afectable
   WHERE id_elemento_afectable IN (2201, 2202, 2203, 2211, 2212, 2213, 2214, 2215, 2216);
  IF v_count <> 0 THEN
    RAISE_APPLICATION_ERROR(
      -20001,
      'Los IDs de elementos 2201-2203 y 2211-2216 ya existen; use una base limpia.'
    );
  END IF;

  SELECT COUNT(*)
    INTO v_count
    FROM via
   WHERE nombre_estado = 'Distrito Capital'
     AND nombre_municipio = 'Libertador'
     AND nombre_via IN ('Avenida Universidad', 'Calle Oeste 2', 'Avenida Urdaneta');
  IF v_count <> 0 THEN
    RAISE_APPLICATION_ERROR(
      -20001,
      'Ya existen vías de demostración del Bloque 2; ejecute el seed una sola vez.'
    );
  END IF;

  SELECT COUNT(*)
    INTO v_count
    FROM ruta
   WHERE nombre_estado = 'Distrito Capital'
     AND nombre_municipio = 'Libertador'
     AND nombre_ruta IN ('Casco Histórico', 'Ruta Centro Accesible');
  IF v_count <> 0 THEN
    RAISE_APPLICATION_ERROR(
      -20001,
      'Ya existen rutas de demostración del Bloque 2; ejecute el seed una sola vez.'
    );
  END IF;

  -- ---------- 1. Puntos de ruta para las paradas ----------
  INSERT INTO punto_de_ruta (id_punto_de_ruta) VALUES (2104);
  INSERT INTO punto_de_ruta (id_punto_de_ruta) VALUES (2105);

  -- ---------- 2. Elementos afectables de las vías y sus tramos ----------
  INSERT INTO elemento_afectable (id_elemento_afectable) VALUES (2201);
  INSERT INTO elemento_afectable (id_elemento_afectable) VALUES (2202);
  INSERT INTO elemento_afectable (id_elemento_afectable) VALUES (2203);
  INSERT INTO elemento_afectable (id_elemento_afectable) VALUES (2211);
  INSERT INTO elemento_afectable (id_elemento_afectable) VALUES (2212);
  INSERT INTO elemento_afectable (id_elemento_afectable) VALUES (2213);
  INSERT INTO elemento_afectable (id_elemento_afectable) VALUES (2214);
  INSERT INTO elemento_afectable (id_elemento_afectable) VALUES (2215);
  INSERT INTO elemento_afectable (id_elemento_afectable) VALUES (2216);

  -- ---------- 3. Vías ----------
  INSERT INTO via (
    nombre_estado, nombre_municipio, nombre_via, tipo,
    condicion_terreno, estado, id_elemento_afectable
  ) VALUES (
    'Distrito Capital', 'Libertador', 'Avenida Universidad', 'avenida',
    'Asfalto en condición transitable', 'habilitada', 2201
  );
  INSERT INTO via (
    nombre_estado, nombre_municipio, nombre_via, tipo,
    condicion_terreno, estado, id_elemento_afectable
  ) VALUES (
    'Distrito Capital', 'Libertador', 'Calle Oeste 2', 'calle',
    'Asfalto con baches; cierre por mantenimiento', 'cierre total por mantenimiento', 2202
  );
  INSERT INTO via (
    nombre_estado, nombre_municipio, nombre_via, tipo,
    condicion_terreno, estado, id_elemento_afectable
  ) VALUES (
    'Distrito Capital', 'Libertador', 'Avenida Urdaneta', 'avenida',
    'Asfalto en condición transitable', 'habilitada', 2203
  );

  -- ---------- 4. Tramos consecutivos ----------
  INSERT ALL
    INTO tramo_de_via VALUES ('Distrito Capital', 'Libertador', 'Avenida Universidad', 1, 2211)
    INTO tramo_de_via VALUES ('Distrito Capital', 'Libertador', 'Avenida Universidad', 2, 2212)
    INTO tramo_de_via VALUES ('Distrito Capital', 'Libertador', 'Calle Oeste 2', 1, 2213)
    INTO tramo_de_via VALUES ('Distrito Capital', 'Libertador', 'Calle Oeste 2', 2, 2214)
    INTO tramo_de_via VALUES ('Distrito Capital', 'Libertador', 'Avenida Urdaneta', 1, 2215)
    INTO tramo_de_via VALUES ('Distrito Capital', 'Libertador', 'Avenida Urdaneta', 2, 2216)
  SELECT 1 FROM dual;

  INSERT ALL
    INTO via_modo_recorrido VALUES ('Distrito Capital', 'Libertador', 'Avenida Universidad', 'a pie')
    INTO via_modo_recorrido VALUES ('Distrito Capital', 'Libertador', 'Avenida Universidad', 'transporte público')
    INTO via_modo_recorrido VALUES ('Distrito Capital', 'Libertador', 'Calle Oeste 2', 'a pie')
    INTO via_modo_recorrido VALUES ('Distrito Capital', 'Libertador', 'Avenida Urdaneta', 'a pie')
    INTO via_modo_recorrido VALUES ('Distrito Capital', 'Libertador', 'Avenida Urdaneta', 'bicicleta')
  SELECT 1 FROM dual;

  -- ---------- 5. Rutas fijas y dinámicas ----------
  INSERT INTO objeto_evaluable (id_objeto_evaluable)
  VALUES (NULL)
  RETURNING id_objeto_evaluable INTO v_obj_fija;

  INSERT INTO ruta (
    nombre_estado, nombre_municipio, nombre_ruta, duracion_estimada,
    mejor_horario_inicio, nivel_dificultad, id_objeto_evaluable
  ) VALUES (
    'Distrito Capital', 'Libertador', 'Casco Histórico', 2.50,
    '08:00', 'baja', v_obj_fija
  );
  INSERT INTO ruta_fija VALUES ('Distrito Capital', 'Libertador', 'Casco Histórico');

  INSERT INTO objeto_evaluable (id_objeto_evaluable)
  VALUES (NULL)
  RETURNING id_objeto_evaluable INTO v_obj_dinamica;

  INSERT INTO ruta (
    nombre_estado, nombre_municipio, nombre_ruta, duracion_estimada,
    mejor_horario_inicio, nivel_dificultad, id_objeto_evaluable
  ) VALUES (
    'Distrito Capital', 'Libertador', 'Ruta Centro Accesible', 1.75,
    '09:00', 'baja', v_obj_dinamica
  );
  INSERT INTO ruta_dinamica VALUES (
    'Distrito Capital', 'Libertador', 'Ruta Centro Accesible',
    'cédula', 'V-28456123'
  );

  INSERT ALL
    INTO tematiza VALUES ('Distrito Capital', 'Libertador', 'Casco Histórico', 'Casco histórico')
    INTO tematiza VALUES ('Distrito Capital', 'Libertador', 'Casco Histórico', 'Monumento histórico')
    INTO tematiza VALUES ('Distrito Capital', 'Libertador', 'Ruta Centro Accesible', 'Arquitectura patrimonial')
    INTO tematiza VALUES ('Distrito Capital', 'Libertador', 'Ruta Centro Accesible', 'Casco histórico')
  SELECT 1 FROM dual;

  INSERT ALL
    INTO compone VALUES ('Distrito Capital', 'Libertador', 'Casco Histórico', 2101, 1)
    INTO compone VALUES ('Distrito Capital', 'Libertador', 'Casco Histórico', 2102, 2)
    INTO compone VALUES ('Distrito Capital', 'Libertador', 'Casco Histórico', 2103, 3)
    INTO compone VALUES ('Distrito Capital', 'Libertador', 'Ruta Centro Accesible', 2101, 1)
    INTO compone VALUES ('Distrito Capital', 'Libertador', 'Ruta Centro Accesible', 2104, 2)
    INTO compone VALUES ('Distrito Capital', 'Libertador', 'Ruta Centro Accesible', 2102, 3)
    INTO compone VALUES ('Distrito Capital', 'Libertador', 'Ruta Centro Accesible', 2105, 4)
  SELECT 1 FROM dual;

  INSERT INTO acompana VALUES (
    'Distrito Capital', 'Libertador', 'Casco Histórico', 'G-0231', 'RTN-04512'
  );

  -- ---------- 6. Paradas y sus relaciones ----------
  INSERT INTO parada_de_transporte (
    codigo_oficial, nombre_parada, modalidad, nivel_accesibilidad,
    estado_disponibilidad, tarifa_basica, frecuencia_paso, aforo_maximo,
    latitud, longitud, elevacion, hora_apertura_funcionamiento,
    hora_cierre_funcionamiento, id_punto_de_ruta
  ) VALUES (
    'P-DC-001', 'Estación Capitolio', 'metro', 'Acceso con rampas y ascensores',
    'activa', 0.00, 8.00, 1200, 10.505600, -66.914900, 920,
    '05:00', '23:00', 2104
  );
  INSERT INTO parada_de_transporte (
    codigo_oficial, nombre_parada, modalidad, nivel_accesibilidad,
    estado_disponibilidad, tarifa_basica, frecuencia_paso, aforo_maximo,
    latitud, longitud, elevacion, hora_apertura_funcionamiento,
    hora_cierre_funcionamiento, id_punto_de_ruta
  ) VALUES (
    'P-DC-002', 'Parada Plaza El Venezolano', 'autobús urbano',
    'Acceso a nivel de acera', 'en mantenimiento', 5.00, 15.00, 80,
    10.507200, -66.911800, 920, '06:00', '21:00', 2105
  );

  INSERT ALL
    INTO conecta VALUES ('Distrito Capital', 'Libertador', 'Avenida Universidad', 'P-DC-001')
    INTO conecta VALUES ('Distrito Capital', 'Libertador', 'Calle Oeste 2', 'P-DC-002')
  SELECT 1 FROM dual;

  INSERT ALL
    INTO cercana_a VALUES ('P-DC-001', 'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas')
    INTO cercana_a VALUES ('P-DC-002', 'Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas')
  SELECT 1 FROM dual;

  INSERT ALL
    INTO parada_equipamiento VALUES ('P-DC-001', 'Ascensor')
    INTO parada_equipamiento VALUES ('P-DC-001', 'Señalización táctil')
    INTO parada_equipamiento VALUES ('P-DC-002', 'Asiento de espera')
  SELECT 1 FROM dual;

  INSERT ALL
    INTO se_despliega VALUES ('Distrito Capital', 'Libertador', 'Casco Histórico',
                              'Distrito Capital', 'Libertador', 'Avenida Universidad')
    INTO se_despliega VALUES ('Distrito Capital', 'Libertador', 'Casco Histórico',
                              'Distrito Capital', 'Libertador', 'Calle Oeste 2')
    INTO se_despliega VALUES ('Distrito Capital', 'Libertador', 'Ruta Centro Accesible',
                              'Distrito Capital', 'Libertador', 'Avenida Universidad')
    INTO se_despliega VALUES ('Distrito Capital', 'Libertador', 'Ruta Centro Accesible',
                              'Distrito Capital', 'Libertador', 'Avenida Urdaneta')
  SELECT 1 FROM dual;

  INSERT ALL
    INTO ruta_din_pref_transporte VALUES
      ('Distrito Capital', 'Libertador', 'Ruta Centro Accesible', 'a pie')
    INTO ruta_din_pref_transporte VALUES
      ('Distrito Capital', 'Libertador', 'Ruta Centro Accesible', 'transporte público')
  SELECT 1 FROM dual;

  -- ---------- 7. Historial de recorridos ----------
  INSERT INTO recorrido_realizado (
    tipo_documento, numero_documento, fecha_hora_inicio, completado,
    nombre_estado, nombre_municipio, nombre_ruta
  ) VALUES (
    'cédula', 'V-28456123', v_inicio_fijo, 1,
    'Distrito Capital', 'Libertador', 'Casco Histórico'
  );
  INSERT INTO recorrido_realizado (
    tipo_documento, numero_documento, fecha_hora_inicio, completado,
    nombre_estado, nombre_municipio, nombre_ruta
  ) VALUES (
    'cédula', 'V-19876543', v_inicio_dinamico, 0,
    'Distrito Capital', 'Libertador', 'Ruta Centro Accesible'
  );

  INSERT INTO pasa_por VALUES (
    'cédula', 'V-28456123', v_inicio_fijo,
    'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas'
  );
  INSERT INTO pasa_por VALUES (
    'cédula', 'V-28456123', v_inicio_fijo,
    'Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas'
  );
  INSERT INTO pasa_por VALUES (
    'cédula', 'V-19876543', v_inicio_dinamico,
    'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas'
  );

  -- ---------- 8. Incidencias y prórrogas ----------
  INSERT INTO incidencia (
    estado, severidad, narrativa, fecha_hora_deteccion,
    fecha_estimada_resolucion, id_elemento_afectable, id_reportante
  ) VALUES (
    'preliminar', 'media',
    'Visitantes reportan deterioro del pavimento cerca de la estación Capitolio.',
    TRUNC(SYSDATE) - 1, TRUNC(SYSDATE) + 7, 2201, 3005
  );

  INSERT INTO incidencia (
    estado, severidad, narrativa, fecha_hora_deteccion,
    fecha_estimada_resolucion, id_elemento_afectable, id_reportante,
    verificador_rif_institucion, verificador_nombre_funcionario
  ) VALUES (
    'activa', 'crítica',
    'Cierre preventivo por trabajos de mantenimiento en Calle Oeste 2.',
    TRUNC(SYSDATE) - 2, TRUNC(SYSDATE) + 3, 2202, 3008,
    'G-20001234-1', 'Carlos Eduardo Mendoza'
  );

  INSERT INTO incidencia (
    estado, severidad, narrativa, fecha_hora_deteccion,
    fecha_estimada_resolucion, id_elemento_afectable, id_reportante
  ) VALUES (
    'preliminar', 'baja',
    'Se reporta desgaste del pavimento en un tramo de Avenida Urdaneta.',
    TRUNC(SYSDATE) - 10, TRUNC(SYSDATE) + 2, 2203, 3006
  )
  RETURNING numero_reporte INTO v_num_prorroga;

  INSERT INTO incidencia_prorroga (
    numero_reporte, justificacion, nueva_fecha_estimada
  ) VALUES (
    v_num_prorroga,
    'La lluvia impidió completar la reparación; se reprograma la inspección.',
    TRUNC(SYSDATE) + 7
  );

  UPDATE incidencia
     SET estado = 'activa',
         fecha_estimada_resolucion = TRUNC(SYSDATE) - 1,
         verificador_rif_institucion = 'G-20001234-1',
         verificador_nombre_funcionario = 'Carlos Eduardo Mendoza'
   WHERE numero_reporte = v_num_prorroga;

  INSERT INTO incidencia (
    estado, severidad, narrativa, fecha_hora_deteccion,
    fecha_estimada_resolucion, id_elemento_afectable, id_reportante,
    verificador_rif_institucion, verificador_nombre_funcionario,
    cerrador_rif_institucion, cerrador_nombre_funcionario
  ) VALUES (
    'resuelta', 'baja',
    'Se reparó el pavimento y el funcionario confirmó el cierre del reporte.',
    TRUNC(SYSDATE) - 20, TRUNC(SYSDATE) - 12, 2201, 3007,
    'G-20001234-1', 'Carlos Eduardo Mendoza',
    'G-20009012-3', 'Luis Enrique Briceño'
  );

  COMMIT;
  DBMS_OUTPUT.PUT_LINE('Datos del Bloque 2 cargados correctamente.');
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE;
END;
/

SELECT 'ruta' AS tabla, COUNT(*) AS filas
  FROM ruta
 WHERE nombre_estado = 'Distrito Capital'
   AND nombre_municipio = 'Libertador'
   AND nombre_ruta IN ('Casco Histórico', 'Ruta Centro Accesible')
UNION ALL
SELECT 'ruta_fija', COUNT(*)
  FROM ruta_fija
 WHERE nombre_estado = 'Distrito Capital'
   AND nombre_municipio = 'Libertador'
   AND nombre_ruta = 'Casco Histórico'
UNION ALL
SELECT 'ruta_dinamica', COUNT(*)
  FROM ruta_dinamica
 WHERE nombre_estado = 'Distrito Capital'
   AND nombre_municipio = 'Libertador'
   AND nombre_ruta = 'Ruta Centro Accesible'
UNION ALL
SELECT 'via', COUNT(*)
  FROM via
 WHERE nombre_estado = 'Distrito Capital'
   AND nombre_municipio = 'Libertador'
   AND nombre_via IN ('Avenida Universidad', 'Calle Oeste 2', 'Avenida Urdaneta')
UNION ALL
SELECT 'parada_de_transporte', COUNT(*)
  FROM parada_de_transporte
 WHERE codigo_oficial IN ('P-DC-001', 'P-DC-002')
UNION ALL
SELECT 'incidencia', COUNT(*)
  FROM incidencia
 WHERE id_elemento_afectable IN (2201, 2202, 2203)
UNION ALL
SELECT 'incidencia_prorroga', COUNT(*)
  FROM incidencia_prorroga p
  JOIN incidencia i ON i.numero_reporte = p.numero_reporte
 WHERE i.id_elemento_afectable = 2203
UNION ALL
SELECT 'compone', COUNT(*)
  FROM compone
 WHERE nombre_estado = 'Distrito Capital'
   AND nombre_municipio = 'Libertador'
   AND nombre_ruta IN ('Casco Histórico', 'Ruta Centro Accesible')
UNION ALL
SELECT 'se_despliega', COUNT(*)
  FROM se_despliega
 WHERE ruta_nombre_estado = 'Distrito Capital'
   AND ruta_nombre_municipio = 'Libertador'
   AND ruta_nombre_ruta IN ('Casco Histórico', 'Ruta Centro Accesible')
UNION ALL
SELECT 'tematiza', COUNT(*)
  FROM tematiza
 WHERE nombre_estado = 'Distrito Capital'
   AND nombre_municipio = 'Libertador'
   AND nombre_ruta IN ('Casco Histórico', 'Ruta Centro Accesible')
UNION ALL
SELECT 'acompana', COUNT(*)
  FROM acompana
 WHERE nombre_estado = 'Distrito Capital'
   AND nombre_municipio = 'Libertador'
   AND nombre_ruta = 'Casco Histórico'
UNION ALL
SELECT 'via_modo_recorrido', COUNT(*)
  FROM via_modo_recorrido
 WHERE nombre_estado = 'Distrito Capital'
   AND nombre_municipio = 'Libertador'
   AND nombre_via IN ('Avenida Universidad', 'Calle Oeste 2', 'Avenida Urdaneta')
UNION ALL
SELECT 'tramo_de_via', COUNT(*)
  FROM tramo_de_via
 WHERE nombre_estado = 'Distrito Capital'
   AND nombre_municipio = 'Libertador'
   AND nombre_via IN ('Avenida Universidad', 'Calle Oeste 2', 'Avenida Urdaneta')
UNION ALL
SELECT 'conecta', COUNT(*)
  FROM conecta
 WHERE codigo_oficial IN ('P-DC-001', 'P-DC-002')
UNION ALL
SELECT 'cercana_a', COUNT(*)
  FROM cercana_a
 WHERE codigo_oficial IN ('P-DC-001', 'P-DC-002')
UNION ALL
SELECT 'parada_equipamiento', COUNT(*)
  FROM parada_equipamiento
 WHERE codigo_oficial IN ('P-DC-001', 'P-DC-002')
UNION ALL
SELECT 'ruta_din_pref_transporte', COUNT(*)
  FROM ruta_din_pref_transporte
 WHERE nombre_estado = 'Distrito Capital'
   AND nombre_municipio = 'Libertador'
   AND nombre_ruta = 'Ruta Centro Accesible'
UNION ALL
SELECT 'recorrido_realizado', COUNT(*)
  FROM recorrido_realizado
 WHERE nombre_estado = 'Distrito Capital'
   AND nombre_municipio = 'Libertador'
   AND nombre_ruta IN ('Casco Histórico', 'Ruta Centro Accesible')
UNION ALL
SELECT 'pasa_por', COUNT(*)
  FROM pasa_por
 WHERE (tipo_documento = 'cédula' AND numero_documento = 'V-28456123')
    OR (tipo_documento = 'cédula' AND numero_documento = 'V-19876543')
UNION ALL
SELECT 'elemento_afectable', COUNT(*)
  FROM elemento_afectable
 WHERE id_elemento_afectable IN (2201, 2202, 2203, 2211, 2212, 2213, 2214, 2215, 2216)
UNION ALL
SELECT 'punto_de_ruta', COUNT(*)
  FROM punto_de_ruta
 WHERE id_punto_de_ruta IN (2101, 2102, 2103, 2104, 2105);

SELECT regla, entidad, clave, detalle
  FROM v_b2_violaciones
 ORDER BY regla, clave;
