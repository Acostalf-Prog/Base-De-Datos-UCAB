-- =====================================================================
-- RutasVenezuela · Segunda Entrega · Sistemas de Bases de Datos (UCAB)
-- Script 05 · Datos de prueba del Bloque 2 «Rutas, vías y alertas»
-- Autoría: Pablo Morillo
-- Ejecutar una vez DESPUÉS de los scripts 01, 02, 03 y 90, los tres scripts 04,
-- 05_manuel_datos.sql, 05_alonso_datos.sql y 05b_manuel_datos_ampliacion.sql.
-- El seed de Alonso tiene una dependencia circular: necesita la ruta y el guía
-- adscrito para insertar su promoción, pero este script necesita los reportantes
-- que Alonso crea. Coordinar con Alonso para ejecutar la carga de promociones
-- después de este script; no repetir su seed completo.
--
-- Prerrequisito de integración: Manuel debe asignar los puntos 2101-2103 y
-- 2111-2135 y los elementos afectables 2251-2253 reservados en
-- 05_pablo_puntos_hito.sql a los hitos documentados allí.
-- Las claves y los datos de las tablas ajenas se consultan, no se modifican.
--
-- Ubicaciones, coordenadas, vías, horarios, fechas e incidencias son
-- ilustrativos y están pensados para la demostración, no son datos oficiales.
-- El seed se ejecuta una sola vez sobre una base recién cargada.
-- =====================================================================

SET DEFINE OFF
SET SERVEROUTPUT ON

DECLARE
  v_count           PLS_INTEGER;
  v_inicio_fijo     recorrido_realizado.fecha_hora_inicio%TYPE :=
    TRUNC(SYSDATE) - 2 + 9 / 24;
  v_inicio_dinamico recorrido_realizado.fecha_hora_inicio%TYPE :=
    TRUNC(SYSDATE) - 1 + 10 / 24;

  PROCEDURE crear_ruta_fija(
    p_estado      IN ruta.nombre_estado%TYPE,
    p_municipio   IN ruta.nombre_municipio%TYPE,
    p_ruta        IN ruta.nombre_ruta%TYPE,
    p_duracion    IN ruta.duracion_estimada%TYPE,
    p_horario     IN ruta.mejor_horario_inicio%TYPE,
    p_dificultad  IN ruta.nivel_dificultad%TYPE
  ) IS
    v_obj objeto_evaluable.id_objeto_evaluable%TYPE;
  BEGIN
    INSERT INTO objeto_evaluable (id_objeto_evaluable)
    VALUES (NULL)
    RETURNING id_objeto_evaluable INTO v_obj;

    INSERT INTO ruta (
      nombre_estado, nombre_municipio, nombre_ruta, duracion_estimada,
      mejor_horario_inicio, nivel_dificultad, id_objeto_evaluable
    ) VALUES (
      p_estado, p_municipio, p_ruta, p_duracion,
      p_horario, p_dificultad, v_obj
    );

    INSERT INTO ruta_fija (nombre_estado, nombre_municipio, nombre_ruta)
    VALUES (p_estado, p_municipio, p_ruta);
  END crear_ruta_fija;

  PROCEDURE crear_ruta_dinamica(
    p_estado      IN ruta.nombre_estado%TYPE,
    p_municipio   IN ruta.nombre_municipio%TYPE,
    p_ruta        IN ruta.nombre_ruta%TYPE,
    p_duracion    IN ruta.duracion_estimada%TYPE,
    p_horario     IN ruta.mejor_horario_inicio%TYPE,
    p_dificultad  IN ruta.nivel_dificultad%TYPE,
    p_tipo_doc    IN ruta_dinamica.tipo_documento%TYPE,
    p_num_doc     IN ruta_dinamica.numero_documento%TYPE
  ) IS
    v_obj objeto_evaluable.id_objeto_evaluable%TYPE;
  BEGIN
    INSERT INTO objeto_evaluable (id_objeto_evaluable)
    VALUES (NULL)
    RETURNING id_objeto_evaluable INTO v_obj;

    INSERT INTO ruta (
      nombre_estado, nombre_municipio, nombre_ruta, duracion_estimada,
      mejor_horario_inicio, nivel_dificultad, id_objeto_evaluable
    ) VALUES (
      p_estado, p_municipio, p_ruta, p_duracion,
      p_horario, p_dificultad, v_obj
    );

    INSERT INTO ruta_dinamica (
      nombre_estado, nombre_municipio, nombre_ruta,
      tipo_documento, numero_documento
    ) VALUES (
      p_estado, p_municipio, p_ruta, p_tipo_doc, p_num_doc
    );
  END crear_ruta_dinamica;

  PROCEDURE crear_prorroga_activa(
    p_elem             IN incidencia.id_elemento_afectable%TYPE,
    p_rep              IN incidencia.id_reportante%TYPE,
    p_sev              IN incidencia.severidad%TYPE,
    p_narrativa        IN incidencia.narrativa%TYPE,
    p_dias_det         IN PLS_INTEGER,
    p_dias_est_inic    IN PLS_INTEGER,
    p_dias_prorroga    IN PLS_INTEGER,
    p_justificacion    IN incidencia_prorroga.justificacion%TYPE,
    p_verif_rif        IN incidencia.verificador_rif_institucion%TYPE,
    p_verif_func       IN incidencia.verificador_nombre_funcionario%TYPE
  ) IS
    v_num incidencia.numero_reporte%TYPE;
  BEGIN
    INSERT INTO incidencia (
      estado, severidad, narrativa, fecha_hora_deteccion,
      fecha_estimada_resolucion, id_elemento_afectable, id_reportante
    ) VALUES (
      'preliminar', p_sev, p_narrativa,
      TRUNC(SYSDATE) - p_dias_det,
      TRUNC(SYSDATE) + p_dias_est_inic,
      p_elem, p_rep
    )
    RETURNING numero_reporte INTO v_num;

    INSERT INTO incidencia_prorroga (
      numero_reporte, justificacion, nueva_fecha_estimada
    ) VALUES (
      v_num, p_justificacion, TRUNC(SYSDATE) + p_dias_prorroga
    );

    UPDATE incidencia
       SET estado = 'activa',
           fecha_estimada_resolucion = TRUNC(SYSDATE) - 1,
           verificador_rif_institucion = p_verif_rif,
           verificador_nombre_funcionario = p_verif_func
     WHERE numero_reporte = v_num;
  END crear_prorroga_activa;
BEGIN
  -- ---------- 0. Verificaciones de integración con Bloques 1 y 3 ----------
  SELECT COUNT(*)
    INTO v_count
    FROM hito
   WHERE (nombre_estado = 'Distrito Capital' AND nombre_municipio = 'Libertador' AND nombre_parroquia = 'Catedral' AND nombre_hito = 'Plaza Bolívar de Caracas' AND id_punto_de_ruta = 2101)
      OR (nombre_estado = 'Distrito Capital' AND nombre_municipio = 'Libertador' AND nombre_parroquia = 'Catedral' AND nombre_hito = 'Catedral de Caracas' AND id_punto_de_ruta = 2102)
      OR (nombre_estado = 'Distrito Capital' AND nombre_municipio = 'Libertador' AND nombre_parroquia = 'Catedral' AND nombre_hito = 'Casa Natal del Libertador' AND id_punto_de_ruta = 2103)
      OR (nombre_estado = 'Distrito Capital' AND nombre_municipio = 'Libertador' AND nombre_parroquia = 'Altagracia' AND nombre_hito = 'Panteón Nacional' AND id_punto_de_ruta = 2111)
      OR (nombre_estado = 'Distrito Capital' AND nombre_municipio = 'Libertador' AND nombre_parroquia = 'Santa Teresa' AND nombre_hito = 'Basílica de Santa Teresa' AND id_punto_de_ruta = 2112)
      OR (nombre_estado = 'Distrito Capital' AND nombre_municipio = 'Libertador' AND nombre_parroquia = 'San Bernardino' AND nombre_hito = 'Quinta de Anauco' AND id_punto_de_ruta = 2113)
      OR (nombre_estado = 'Miranda' AND nombre_municipio = 'Chacao' AND nombre_parroquia = 'Chacao' AND nombre_hito = 'Plaza Francia de Altamira' AND id_punto_de_ruta = 2114)
      OR (nombre_estado = 'Miranda' AND nombre_municipio = 'Sucre' AND nombre_parroquia = 'Petare' AND nombre_hito = 'Casco histórico de Petare' AND id_punto_de_ruta = 2115)
      OR (nombre_estado = 'Miranda' AND nombre_municipio = 'El Hatillo' AND nombre_parroquia = 'El Hatillo' AND nombre_hito = 'Plaza Bolívar de El Hatillo' AND id_punto_de_ruta = 2116)
      OR (nombre_estado = 'Mérida' AND nombre_municipio = 'Libertador' AND nombre_parroquia = 'Sagrario' AND nombre_hito = 'Catedral de Mérida' AND id_punto_de_ruta = 2117)
      OR (nombre_estado = 'Mérida' AND nombre_municipio = 'Libertador' AND nombre_parroquia = 'Sagrario' AND nombre_hito = 'Plaza Bolívar de Mérida' AND id_punto_de_ruta = 2118)
      OR (nombre_estado = 'Mérida' AND nombre_municipio = 'Libertador' AND nombre_parroquia = 'Milla' AND nombre_hito = 'Parque Los Chorros de Milla' AND id_punto_de_ruta = 2119)
      OR (nombre_estado = 'Falcón' AND nombre_municipio = 'Miranda' AND nombre_parroquia = 'San Antonio' AND nombre_hito = 'Casco histórico de Coro' AND id_punto_de_ruta = 2120)
      OR (nombre_estado = 'Falcón' AND nombre_municipio = 'Miranda' AND nombre_parroquia = 'San Antonio' AND nombre_hito = 'Parque Nacional Los Médanos de Coro' AND id_punto_de_ruta = 2121)
      OR (nombre_estado = 'Carabobo' AND nombre_municipio = 'Valencia' AND nombre_parroquia = 'Catedral' AND nombre_hito = 'Catedral de Valencia' AND id_punto_de_ruta = 2122)
      OR (nombre_estado = 'Carabobo' AND nombre_municipio = 'Valencia' AND nombre_parroquia = 'Catedral' AND nombre_hito = 'Plaza Bolívar de Valencia' AND id_punto_de_ruta = 2123)
      OR (nombre_estado = 'Carabobo' AND nombre_municipio = 'Valencia' AND nombre_parroquia = 'Negro Primero' AND nombre_hito = 'Campo de Carabobo' AND id_punto_de_ruta = 2124)
      OR (nombre_estado = 'Lara' AND nombre_municipio = 'Iribarren' AND nombre_parroquia = 'Catedral' AND nombre_hito = 'Plaza Bolívar de Barquisimeto' AND id_punto_de_ruta = 2125)
      OR (nombre_estado = 'Lara' AND nombre_municipio = 'Iribarren' AND nombre_parroquia = 'Santa Rosa' AND nombre_hito = 'Santuario de la Divina Pastora' AND id_punto_de_ruta = 2126)
      OR (nombre_estado = 'Zulia' AND nombre_municipio = 'Maracaibo' AND nombre_parroquia = 'Chiquinquirá' AND nombre_hito = 'Basílica de Nuestra Señora de Chiquinquirá' AND id_punto_de_ruta = 2127)
      OR (nombre_estado = 'Zulia' AND nombre_municipio = 'Maracaibo' AND nombre_parroquia = 'Bolívar' AND nombre_hito = 'Teatro Baralt' AND id_punto_de_ruta = 2128)
      OR (nombre_estado = 'Nueva Esparta' AND nombre_municipio = 'Arismendi' AND nombre_parroquia = 'Sin parroquia' AND nombre_hito = 'Catedral de La Asunción' AND id_punto_de_ruta = 2129)
      OR (nombre_estado = 'Nueva Esparta' AND nombre_municipio = 'Arismendi' AND nombre_parroquia = 'Sin parroquia' AND nombre_hito = 'Castillo de Santa Rosa' AND id_punto_de_ruta = 2130)
      OR (nombre_estado = 'Bolívar' AND nombre_municipio = 'Caroní' AND nombre_parroquia = 'Cachamay' AND nombre_hito = 'Parque Cachamay' AND id_punto_de_ruta = 2131)
      OR (nombre_estado = 'Aragua' AND nombre_municipio = 'Girardot' AND nombre_parroquia = 'Urbana Madre María de San José' AND nombre_hito = 'Plaza Bolívar de Maracay' AND id_punto_de_ruta = 2132)
      OR (nombre_estado = 'Aragua' AND nombre_municipio = 'Girardot' AND nombre_parroquia = 'No Urbana Choroní' AND nombre_hito = 'Pueblo de Choroní' AND id_punto_de_ruta = 2133)
      OR (nombre_estado = 'La Guaira' AND nombre_municipio = 'Vargas' AND nombre_parroquia = 'La Guaira' AND nombre_hito = 'Casa Guipuzcoana' AND id_punto_de_ruta = 2134)
      OR (nombre_estado = 'Sucre' AND nombre_municipio = 'Sucre' AND nombre_parroquia = 'Altagracia' AND nombre_hito = 'Castillo de San Antonio de la Eminencia' AND id_punto_de_ruta = 2135);
  IF v_count <> 28 THEN
    RAISE_APPLICATION_ERROR(
      -20001,
      'Falta integrar los 28 hitos de Manuel con los puntos 2101-2103 y 2111-2135; no se cargaron datos del Bloque 2.'
    );
  END IF;

  SELECT COUNT(*)
    INTO v_count
    FROM hito
   WHERE (nombre_estado = 'Mérida' AND nombre_municipio = 'Libertador' AND nombre_parroquia = 'Sagrario' AND nombre_hito = 'Plaza Bolívar de Mérida' AND id_elemento_afectable = 2251)
      OR (nombre_estado = 'La Guaira' AND nombre_municipio = 'Vargas' AND nombre_parroquia = 'La Guaira' AND nombre_hito = 'Casa Guipuzcoana' AND id_elemento_afectable = 2252)
      OR (nombre_estado = 'Sucre' AND nombre_municipio = 'Sucre' AND nombre_parroquia = 'Altagracia' AND nombre_hito = 'Castillo de San Antonio de la Eminencia' AND id_elemento_afectable = 2253);
  IF v_count <> 3 THEN
    RAISE_APPLICATION_ERROR(
      -20001,
      'Falta integrar los 3 hitos de Manuel con los elementos afectables 2251-2253; no se cargaron datos del Bloque 2.'
    );
  END IF;

  SELECT COUNT(*)
    INTO v_count
    FROM punto_de_ruta
   WHERE id_punto_de_ruta IN (2104, 2105)
      OR id_punto_de_ruta BETWEEN 2151 AND 2170;
  IF v_count <> 0 THEN
    RAISE_APPLICATION_ERROR(
      -20001,
      'Los puntos de paradas (2104-2105 o 2151-2170) ya existen; use una base limpia.'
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
   WHERE (rif_institucion = 'G-20001234-1' AND nombre_funcionario = 'Carlos Eduardo Mendoza')
      OR (rif_institucion = 'G-20001234-1' AND nombre_funcionario = 'Mariana Sofía Delgado')
      OR (rif_institucion = 'G-20005678-2' AND nombre_funcionario = 'Andrea Valentina Rojas')
      OR (rif_institucion = 'G-20009012-3' AND nombre_funcionario = 'Luis Enrique Briceño');
  IF v_count <> 4 THEN
    RAISE_APPLICATION_ERROR(
      -20001,
      'Ejecute 05_alonso_datos.sql antes: faltan funcionarios para verificar y cerrar incidencias.'
    );
  END IF;

  SELECT COUNT(*)
    INTO v_count
    FROM reportante
   WHERE id_reportante BETWEEN 3001 AND 3009;
  IF v_count <> 9 THEN
    RAISE_APPLICATION_ERROR(
      -20001,
      'Ejecute 05_alonso_datos.sql antes: faltan reportantes 3001-3009 para las incidencias.'
    );
  END IF;

  SELECT COUNT(*)
    INTO v_count
    FROM categoria
   WHERE nombre_categoria IN (
     'Plaza', 'Monumento histórico', 'Iglesia o catedral', 'Museo', 'Parque',
     'Fortaleza o castillo', 'Casco histórico', 'Arquitectura patrimonial',
     'Turismo de naturaleza', 'Cultura y tradición'
   );
  IF v_count <> 10 THEN
    RAISE_APPLICATION_ERROR(
      -20001,
      'Faltan categorías cargadas por 05_manuel_datos.sql.'
    );
  END IF;

  SELECT COUNT(*)
    INTO v_count
    FROM elemento_afectable
   WHERE id_elemento_afectable IN (2201, 2202, 2203)
      OR id_elemento_afectable BETWEEN 2211 AND 2216
      OR id_elemento_afectable BETWEEN 2261 AND 2281
      OR id_elemento_afectable BETWEEN 2301 AND 2348;
  IF v_count <> 0 THEN
    RAISE_APPLICATION_ERROR(
      -20001,
      'Los IDs de elementos afectables para vías o tramos ya existen; use una base limpia.'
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

  -- ---------- 1. Puntos de ruta para las 22 paradas ----------
  INSERT INTO punto_de_ruta (id_punto_de_ruta) VALUES (2104);
  INSERT INTO punto_de_ruta (id_punto_de_ruta) VALUES (2105);
  FOR i IN 2151 .. 2170 LOOP
    INSERT INTO punto_de_ruta (id_punto_de_ruta) VALUES (i);
  END LOOP;

  -- ---------- 2. Elementos afectables para las 24 vías y 54 tramos ----------
  INSERT INTO elemento_afectable (id_elemento_afectable) VALUES (2201);
  INSERT INTO elemento_afectable (id_elemento_afectable) VALUES (2202);
  INSERT INTO elemento_afectable (id_elemento_afectable) VALUES (2203);
  FOR i IN 2211 .. 2216 LOOP
    INSERT INTO elemento_afectable (id_elemento_afectable) VALUES (i);
  END LOOP;
  FOR i IN 2261 .. 2281 LOOP
    INSERT INTO elemento_afectable (id_elemento_afectable) VALUES (i);
  END LOOP;
  FOR i IN 2301 .. 2348 LOOP
    INSERT INTO elemento_afectable (id_elemento_afectable) VALUES (i);
  END LOOP;

  -- ---------- 3. Vías (24 vías en 13 municipios de 11 estados) ----------
  INSERT ALL
    INTO via VALUES ('Distrito Capital', 'Libertador', 'Avenida Universidad', 'avenida', 'Asfalto en condición transitable', 'habilitada', 2201)
    INTO via VALUES ('Distrito Capital', 'Libertador', 'Calle Oeste 2', 'calle', 'Asfalto con baches; cierre por mantenimiento', 'cierre total por mantenimiento', 2202)
    INTO via VALUES ('Distrito Capital', 'Libertador', 'Avenida Urdaneta', 'avenida', 'Asfalto en condición transitable', 'habilitada', 2203)
    INTO via VALUES ('Distrito Capital', 'Libertador', 'Bulevar de Sabana Grande', 'bulevar', 'Adoquín peatonal en buen estado', 'habilitada', 2261)
    INTO via VALUES ('Distrito Capital', 'Libertador', 'Avenida Panteón', 'avenida', 'Asfalto y aceras ampliadas transitables', 'habilitada', 2262)
    INTO via VALUES ('Miranda', 'Chacao', 'Avenida Francisco de Miranda', 'avenida', 'Asfalto de alto flujo con señalización vial', 'habilitada', 2263)
    INTO via VALUES ('Miranda', 'Sucre', 'Calle El Vigía', 'calle', 'Empedrado colonial en pendiente moderada', 'habilitada', 2264)
    INTO via VALUES ('Miranda', 'El Hatillo', 'Calle Bolívar de El Hatillo', 'calle', 'Adoquín tradicional conservado', 'habilitada', 2265)
    INTO via VALUES ('Mérida', 'Libertador', 'Avenida Bolívar de Mérida', 'avenida', 'Asfalto en buen estado con pendiente suave', 'habilitada', 2266)
    INTO via VALUES ('Mérida', 'Libertador', 'Sendero Los Chorros de Milla', 'sendero', 'Tierra compactada y lajas de montaña', 'habilitada', 2267)
    INTO via VALUES ('Mérida', 'Libertador', 'Caminería del Parque Las Heroínas', 'caminería', 'Concreto estampado con barandas peatonales', 'habilitada', 2268)
    INTO via VALUES ('Falcón', 'Miranda', 'Paseo Talavera', 'bulevar', 'Lajas coloniales peatonales restauradas', 'habilitada', 2269)
    INTO via VALUES ('Falcón', 'Miranda', 'Avenida Los Médanos', 'avenida', 'Asfalto con arena lateral dispersa por viento', 'habilitada', 2270)
    INTO via VALUES ('Carabobo', 'Valencia', 'Avenida Bolívar Norte', 'avenida', 'Asfalto uniforme y señalizado', 'habilitada', 2271)
    INTO via VALUES ('Carabobo', 'Valencia', 'Calzada de Carabobo', 'caminería', 'Calzada ceremonial pavimentada para peatones', 'habilitada', 2272)
    INTO via VALUES ('Lara', 'Iribarren', 'Avenida Lara', 'avenida', 'Asfalto amplio con bahías de parada', 'habilitada', 2273)
    INTO via VALUES ('Lara', 'Iribarren', 'Calle Real de Santa Rosa', 'calle', 'Adoquín tradicional de circulación mixta', 'habilitada', 2274)
    INTO via VALUES ('Zulia', 'Maracaibo', 'Paseo Ciencias', 'bulevar', 'Pavimento peatonal abierto y arbolado', 'habilitada', 2275)
    INTO via VALUES ('Nueva Esparta', 'Arismendi', 'Calle Unión de La Asunción', 'calle', 'Empedrado histórico de ascenso hacia el castillo', 'habilitada', 2276)
    INTO via VALUES ('Bolívar', 'Caroní', 'Puente Caroní', 'puente', 'Estructura mixta de concreto y acero sobre el río', 'habilitada', 2277)
    INTO via VALUES ('Aragua', 'Girardot', 'Avenida Bolívar de Maracay', 'avenida', 'Asfalto amplio con paso peatonal demarcado', 'habilitada', 2278)
    INTO via VALUES ('Aragua', 'Girardot', 'Carretera Maracay-Choroní', 'sendero', 'Talud inestable con cierre preventivo de vía', 'cierre total por mantenimiento', 2279)
    INTO via VALUES ('La Guaira', 'Vargas', 'Calle Bolívar de La Guaira', 'calle', 'Empedrado colonial frente al litoral', 'habilitada', 2280)
    INTO via VALUES ('Sucre', 'Sucre', 'Subida al Castillo de San Antonio', 'caminería', 'Calzada empedrada de ascenso con miradores', 'habilitada', 2281)
  SELECT 1 FROM dual;

  -- ---------- 4. Tramos consecutivos (54 tramos, RR-15) ----------
  INSERT ALL
    INTO tramo_de_via VALUES ('Distrito Capital', 'Libertador', 'Avenida Universidad', 1, 2211)
    INTO tramo_de_via VALUES ('Distrito Capital', 'Libertador', 'Avenida Universidad', 2, 2212)
    INTO tramo_de_via VALUES ('Distrito Capital', 'Libertador', 'Calle Oeste 2', 1, 2213)
    INTO tramo_de_via VALUES ('Distrito Capital', 'Libertador', 'Calle Oeste 2', 2, 2214)
    INTO tramo_de_via VALUES ('Distrito Capital', 'Libertador', 'Avenida Urdaneta', 1, 2215)
    INTO tramo_de_via VALUES ('Distrito Capital', 'Libertador', 'Avenida Urdaneta', 2, 2216)
    INTO tramo_de_via VALUES ('Distrito Capital', 'Libertador', 'Bulevar de Sabana Grande', 1, 2301)
    INTO tramo_de_via VALUES ('Distrito Capital', 'Libertador', 'Bulevar de Sabana Grande', 2, 2302)
    INTO tramo_de_via VALUES ('Distrito Capital', 'Libertador', 'Bulevar de Sabana Grande', 3, 2303)
    INTO tramo_de_via VALUES ('Distrito Capital', 'Libertador', 'Avenida Panteón', 1, 2304)
    INTO tramo_de_via VALUES ('Distrito Capital', 'Libertador', 'Avenida Panteón', 2, 2305)
    INTO tramo_de_via VALUES ('Miranda', 'Chacao', 'Avenida Francisco de Miranda', 1, 2306)
    INTO tramo_de_via VALUES ('Miranda', 'Chacao', 'Avenida Francisco de Miranda', 2, 2307)
    INTO tramo_de_via VALUES ('Miranda', 'Chacao', 'Avenida Francisco de Miranda', 3, 2308)
    INTO tramo_de_via VALUES ('Miranda', 'Sucre', 'Calle El Vigía', 1, 2309)
    INTO tramo_de_via VALUES ('Miranda', 'Sucre', 'Calle El Vigía', 2, 2310)
    INTO tramo_de_via VALUES ('Miranda', 'El Hatillo', 'Calle Bolívar de El Hatillo', 1, 2311)
    INTO tramo_de_via VALUES ('Miranda', 'El Hatillo', 'Calle Bolívar de El Hatillo', 2, 2312)
    INTO tramo_de_via VALUES ('Mérida', 'Libertador', 'Avenida Bolívar de Mérida', 1, 2313)
    INTO tramo_de_via VALUES ('Mérida', 'Libertador', 'Avenida Bolívar de Mérida', 2, 2314)
    INTO tramo_de_via VALUES ('Mérida', 'Libertador', 'Avenida Bolívar de Mérida', 3, 2315)
    INTO tramo_de_via VALUES ('Mérida', 'Libertador', 'Sendero Los Chorros de Milla', 1, 2316)
    INTO tramo_de_via VALUES ('Mérida', 'Libertador', 'Sendero Los Chorros de Milla', 2, 2317)
    INTO tramo_de_via VALUES ('Mérida', 'Libertador', 'Sendero Los Chorros de Milla', 3, 2318)
    INTO tramo_de_via VALUES ('Mérida', 'Libertador', 'Caminería del Parque Las Heroínas', 1, 2319)
    INTO tramo_de_via VALUES ('Mérida', 'Libertador', 'Caminería del Parque Las Heroínas', 2, 2320)
    INTO tramo_de_via VALUES ('Falcón', 'Miranda', 'Paseo Talavera', 1, 2321)
    INTO tramo_de_via VALUES ('Falcón', 'Miranda', 'Paseo Talavera', 2, 2322)
    INTO tramo_de_via VALUES ('Falcón', 'Miranda', 'Avenida Los Médanos', 1, 2323)
    INTO tramo_de_via VALUES ('Falcón', 'Miranda', 'Avenida Los Médanos', 2, 2324)
    INTO tramo_de_via VALUES ('Carabobo', 'Valencia', 'Avenida Bolívar Norte', 1, 2325)
    INTO tramo_de_via VALUES ('Carabobo', 'Valencia', 'Avenida Bolívar Norte', 2, 2326)
    INTO tramo_de_via VALUES ('Carabobo', 'Valencia', 'Avenida Bolívar Norte', 3, 2327)
    INTO tramo_de_via VALUES ('Carabobo', 'Valencia', 'Calzada de Carabobo', 1, 2328)
    INTO tramo_de_via VALUES ('Carabobo', 'Valencia', 'Calzada de Carabobo', 2, 2329)
    INTO tramo_de_via VALUES ('Lara', 'Iribarren', 'Avenida Lara', 1, 2330)
    INTO tramo_de_via VALUES ('Lara', 'Iribarren', 'Avenida Lara', 2, 2331)
    INTO tramo_de_via VALUES ('Lara', 'Iribarren', 'Calle Real de Santa Rosa', 1, 2332)
    INTO tramo_de_via VALUES ('Lara', 'Iribarren', 'Calle Real de Santa Rosa', 2, 2333)
    INTO tramo_de_via VALUES ('Zulia', 'Maracaibo', 'Paseo Ciencias', 1, 2334)
    INTO tramo_de_via VALUES ('Zulia', 'Maracaibo', 'Paseo Ciencias', 2, 2335)
    INTO tramo_de_via VALUES ('Nueva Esparta', 'Arismendi', 'Calle Unión de La Asunción', 1, 2336)
    INTO tramo_de_via VALUES ('Nueva Esparta', 'Arismendi', 'Calle Unión de La Asunción', 2, 2337)
    INTO tramo_de_via VALUES ('Bolívar', 'Caroní', 'Puente Caroní', 1, 2338)
    INTO tramo_de_via VALUES ('Bolívar', 'Caroní', 'Puente Caroní', 2, 2339)
    INTO tramo_de_via VALUES ('Aragua', 'Girardot', 'Avenida Bolívar de Maracay', 1, 2340)
    INTO tramo_de_via VALUES ('Aragua', 'Girardot', 'Avenida Bolívar de Maracay', 2, 2341)
    INTO tramo_de_via VALUES ('Aragua', 'Girardot', 'Carretera Maracay-Choroní', 1, 2342)
    INTO tramo_de_via VALUES ('Aragua', 'Girardot', 'Carretera Maracay-Choroní', 2, 2343)
    INTO tramo_de_via VALUES ('La Guaira', 'Vargas', 'Calle Bolívar de La Guaira', 1, 2344)
    INTO tramo_de_via VALUES ('La Guaira', 'Vargas', 'Calle Bolívar de La Guaira', 2, 2345)
    INTO tramo_de_via VALUES ('Sucre', 'Sucre', 'Subida al Castillo de San Antonio', 1, 2346)
    INTO tramo_de_via VALUES ('Sucre', 'Sucre', 'Subida al Castillo de San Antonio', 2, 2347)
    INTO tramo_de_via VALUES ('Sucre', 'Sucre', 'Subida al Castillo de San Antonio', 3, 2348)
  SELECT 1 FROM dual;

  -- ---------- 5. Modos de recorrido por vía ----------
  INSERT ALL
    INTO via_modo_recorrido VALUES ('Distrito Capital', 'Libertador', 'Avenida Universidad', 'a pie')
    INTO via_modo_recorrido VALUES ('Distrito Capital', 'Libertador', 'Avenida Universidad', 'transporte público')
    INTO via_modo_recorrido VALUES ('Distrito Capital', 'Libertador', 'Avenida Universidad', 'vehículo adaptado')
    INTO via_modo_recorrido VALUES ('Distrito Capital', 'Libertador', 'Calle Oeste 2', 'a pie')
    INTO via_modo_recorrido VALUES ('Distrito Capital', 'Libertador', 'Avenida Urdaneta', 'a pie')
    INTO via_modo_recorrido VALUES ('Distrito Capital', 'Libertador', 'Avenida Urdaneta', 'bicicleta')
    INTO via_modo_recorrido VALUES ('Distrito Capital', 'Libertador', 'Bulevar de Sabana Grande', 'a pie')
    INTO via_modo_recorrido VALUES ('Distrito Capital', 'Libertador', 'Bulevar de Sabana Grande', 'vehículo adaptado')
    INTO via_modo_recorrido VALUES ('Distrito Capital', 'Libertador', 'Avenida Panteón', 'a pie')
    INTO via_modo_recorrido VALUES ('Distrito Capital', 'Libertador', 'Avenida Panteón', 'transporte público')
    INTO via_modo_recorrido VALUES ('Miranda', 'Chacao', 'Avenida Francisco de Miranda', 'a pie')
    INTO via_modo_recorrido VALUES ('Miranda', 'Chacao', 'Avenida Francisco de Miranda', 'bicicleta')
    INTO via_modo_recorrido VALUES ('Miranda', 'Chacao', 'Avenida Francisco de Miranda', 'transporte público')
    INTO via_modo_recorrido VALUES ('Miranda', 'Sucre', 'Calle El Vigía', 'a pie')
    INTO via_modo_recorrido VALUES ('Miranda', 'Sucre', 'Calle El Vigía', 'transporte público')
    INTO via_modo_recorrido VALUES ('Miranda', 'El Hatillo', 'Calle Bolívar de El Hatillo', 'a pie')
    INTO via_modo_recorrido VALUES ('Miranda', 'El Hatillo', 'Calle Bolívar de El Hatillo', 'vehículo adaptado')
    INTO via_modo_recorrido VALUES ('Mérida', 'Libertador', 'Avenida Bolívar de Mérida', 'a pie')
    INTO via_modo_recorrido VALUES ('Mérida', 'Libertador', 'Avenida Bolívar de Mérida', 'transporte público')
    INTO via_modo_recorrido VALUES ('Mérida', 'Libertador', 'Sendero Los Chorros de Milla', 'a pie')
    INTO via_modo_recorrido VALUES ('Mérida', 'Libertador', 'Sendero Los Chorros de Milla', 'bicicleta')
    INTO via_modo_recorrido VALUES ('Mérida', 'Libertador', 'Caminería del Parque Las Heroínas', 'a pie')
    INTO via_modo_recorrido VALUES ('Mérida', 'Libertador', 'Caminería del Parque Las Heroínas', 'vehículo adaptado')
    INTO via_modo_recorrido VALUES ('Falcón', 'Miranda', 'Paseo Talavera', 'a pie')
    INTO via_modo_recorrido VALUES ('Falcón', 'Miranda', 'Paseo Talavera', 'vehículo adaptado')
    INTO via_modo_recorrido VALUES ('Falcón', 'Miranda', 'Avenida Los Médanos', 'transporte público')
    INTO via_modo_recorrido VALUES ('Falcón', 'Miranda', 'Avenida Los Médanos', 'bicicleta')
    INTO via_modo_recorrido VALUES ('Carabobo', 'Valencia', 'Avenida Bolívar Norte', 'a pie')
    INTO via_modo_recorrido VALUES ('Carabobo', 'Valencia', 'Avenida Bolívar Norte', 'transporte público')
    INTO via_modo_recorrido VALUES ('Carabobo', 'Valencia', 'Calzada de Carabobo', 'a pie')
    INTO via_modo_recorrido VALUES ('Carabobo', 'Valencia', 'Calzada de Carabobo', 'vehículo adaptado')
    INTO via_modo_recorrido VALUES ('Lara', 'Iribarren', 'Avenida Lara', 'transporte público')
    INTO via_modo_recorrido VALUES ('Lara', 'Iribarren', 'Avenida Lara', 'bicicleta')
    INTO via_modo_recorrido VALUES ('Lara', 'Iribarren', 'Calle Real de Santa Rosa', 'a pie')
    INTO via_modo_recorrido VALUES ('Zulia', 'Maracaibo', 'Paseo Ciencias', 'a pie')
    INTO via_modo_recorrido VALUES ('Zulia', 'Maracaibo', 'Paseo Ciencias', 'vehículo adaptado')
    INTO via_modo_recorrido VALUES ('Nueva Esparta', 'Arismendi', 'Calle Unión de La Asunción', 'a pie')
    INTO via_modo_recorrido VALUES ('Nueva Esparta', 'Arismendi', 'Calle Unión de La Asunción', 'transporte público')
    INTO via_modo_recorrido VALUES ('Bolívar', 'Caroní', 'Puente Caroní', 'transporte público')
    INTO via_modo_recorrido VALUES ('Bolívar', 'Caroní', 'Puente Caroní', 'bicicleta')
    INTO via_modo_recorrido VALUES ('Aragua', 'Girardot', 'Avenida Bolívar de Maracay', 'a pie')
    INTO via_modo_recorrido VALUES ('Aragua', 'Girardot', 'Avenida Bolívar de Maracay', 'transporte público')
    INTO via_modo_recorrido VALUES ('Aragua', 'Girardot', 'Carretera Maracay-Choroní', 'transporte público')
    INTO via_modo_recorrido VALUES ('La Guaira', 'Vargas', 'Calle Bolívar de La Guaira', 'a pie')
    INTO via_modo_recorrido VALUES ('Sucre', 'Sucre', 'Subida al Castillo de San Antonio', 'a pie')
  SELECT 1 FROM dual;

  -- ---------- 6. Paradas de transporte (22 paradas) ----------
  INSERT ALL
    INTO parada_de_transporte VALUES ('P-DC-001', 'Estación Capitolio', 'metro', 'Acceso con rampas y ascensores', 'activa', 0.00, 8.00, 1200, 10.505600, -66.914900, 920, '05:00', '23:00', 2104)
    INTO parada_de_transporte VALUES ('P-DC-002', 'Parada Plaza El Venezolano', 'autobús urbano', 'Acceso a nivel de acera', 'en mantenimiento', 5.00, 15.00, 80, 10.507200, -66.911800, 920, '06:00', '21:00', 2105)
    INTO parada_de_transporte VALUES ('P-DC-003', 'Parada Panteón Nacional', 'autobús urbano', 'Acceso a nivel de acera', 'activa', 10.00, 12.00, 60, 10.512900, -66.912400, 938, '06:00', '20:30', 2151)
    INTO parada_de_transporte VALUES ('P-DC-004', 'Estación Bellas Artes', 'metro', 'Acceso con rampas y ascensores', 'activa', 0.00, 7.00, 1100, 10.501500, -66.897500, 910, '05:30', '23:00', 2152)
    INTO parada_de_transporte VALUES ('P-DC-005', 'Parada Basílica Santa Teresa', 'autobús urbano', 'Acceso a nivel de acera', 'activa', 10.00, 10.00, 75, 10.502800, -66.906300, 920, '06:00', '21:00', 2153)
    INTO parada_de_transporte VALUES ('P-MI-001', 'Estación Altamira', 'metro', 'Acceso con rampas y escaleras mecánicas', 'activa', 0.00, 6.00, 1400, 10.495900, -66.849000, 895, '05:30', '23:00', 2154)
    INTO parada_de_transporte VALUES ('P-MI-002', 'Parada Redoma de Petare', 'autobús urbano', 'Acceso básico por acera', 'activa', 10.00, 10.00, 90, 10.476500, -66.808900, 868, '05:30', '21:30', 2155)
    INTO parada_de_transporte VALUES ('P-MI-003', 'Parada Plaza Bolívar El Hatillo', 'autobús urbano', 'Acceso con rampa en acera', 'activa', 12.00, 20.00, 45, 10.425000, -66.826800, 1078, '06:30', '20:00', 2156)
    INTO parada_de_transporte VALUES ('P-ME-001', 'Estación Barinitas Mukumbarí', 'teleférico', 'Acceso universal con ascensor y rampa', 'activa', 25.00, 30.00, 360, 8.590200, -71.153800, 1577, '08:00', '16:30', 2157)
    INTO parada_de_transporte VALUES ('P-ME-002', 'Parada Los Chorros de Milla', 'autobús urbano', 'Acceso peatonal con escalones', 'en mantenimiento', 10.00, 25.00, 50, 8.610100, -71.164500, 1695, '07:00', '18:30', 2158)
    INTO parada_de_transporte VALUES ('P-ME-003', 'Parada Plaza Bolívar de Mérida', 'autobús urbano', 'Acceso a nivel de acera', 'activa', 10.00, 12.00, 70, 8.589500, -71.156500, 1638, '06:00', '21:00', 2159)
    INTO parada_de_transporte VALUES ('P-FA-001', 'Parada Paseo Talavera', 'autobús urbano', 'Acceso con rampa en bulevar', 'activa', 8.00, 15.00, 55, 11.405000, -69.673100, 16, '06:30', '20:00', 2160)
    INTO parada_de_transporte VALUES ('P-FA-002', 'Parada Entrada Los Médanos', 'autobús urbano', 'Acceso a nivel de calzada', 'activa', 10.00, 20.00, 60, 11.432800, -69.683800, 8, '07:00', '19:00', 2161)
    INTO parada_de_transporte VALUES ('P-CA-001', 'Estación Metro Cedeño', 'metro', 'Acceso con ascensor y rampa', 'activa', 0.00, 10.00, 900, 10.181500, -68.004000, 485, '06:00', '21:30', 2162)
    INTO parada_de_transporte VALUES ('P-LA-001', 'Parada Av. Lara con Bracamonte', 'autobús urbano', 'Acceso a nivel de acera', 'activa', 10.00, 12.00, 80, 10.064200, -69.298000, 560, '06:00', '21:00', 2163)
    INTO parada_de_transporte VALUES ('P-ZU-001', 'Estación Libertador Maracaibo', 'metro', 'Acceso con rampas y señalización táctil', 'activa', 0.00, 9.00, 1000, 10.640900, -71.613200, 6, '06:00', '21:00', 2164)
    INTO parada_de_transporte VALUES ('P-NE-001', 'Parada Plaza Bolívar La Asunción', 'autobús urbano', 'Acceso a nivel de acera', 'activa', 10.00, 18.00, 50, 11.031100, -63.863000, 32, '06:30', '20:00', 2165)
    INTO parada_de_transporte VALUES ('P-BO-001', 'Embarcadero Cachamay', 'embarcadero', 'Muelle con pasarela antideslizante', 'activa', 15.00, 30.00, 120, 8.296500, -62.758000, 88, '08:00', '17:30', 2166)
    INTO parada_de_transporte VALUES ('P-AR-001', 'Terminal Central de Maracay', 'autobús urbano', 'Andenes amplios con rampa', 'activa', 12.00, 15.00, 300, 10.242000, -67.590000, 434, '05:30', '21:00', 2167)
    INTO parada_de_transporte VALUES ('P-AR-002', 'Embarcadero Puerto Colombia', 'embarcadero', 'Muelle cerrado por oleaje y vía en reparación', 'fuera de servicio', 20.00, 45.00, 80, 10.501000, -67.606500, 3, '07:00', '17:00', 2168)
    INTO parada_de_transporte VALUES ('P-LG-001', 'Parada Plaza Vargas La Guaira', 'autobús urbano', 'Acceso a nivel de acera', 'activa', 10.00, 14.00, 70, 10.601000, -66.933000, 6, '06:00', '20:30', 2169)
    INTO parada_de_transporte VALUES ('P-SU-001', 'Parada Mirador San Antonio', 'autobús urbano', 'Acceso en pendiente con trabajos en refugio', 'en mantenimiento', 8.00, 25.00, 40, 10.463100, -64.185600, 38, '07:00', '18:30', 2170)
  SELECT 1 FROM dual;

  -- ---------- 7. Conexión paradas <-> vías (RR-16, RR-37) y cercanía a hitos ----------
  INSERT ALL
    INTO conecta VALUES ('Distrito Capital', 'Libertador', 'Avenida Universidad', 'P-DC-001')
    INTO conecta VALUES ('Distrito Capital', 'Libertador', 'Calle Oeste 2', 'P-DC-002')
    INTO conecta VALUES ('Distrito Capital', 'Libertador', 'Avenida Panteón', 'P-DC-003')
    INTO conecta VALUES ('Distrito Capital', 'Libertador', 'Bulevar de Sabana Grande', 'P-DC-004')
    INTO conecta VALUES ('Distrito Capital', 'Libertador', 'Avenida Universidad', 'P-DC-005')
    INTO conecta VALUES ('Distrito Capital', 'Libertador', 'Calle Oeste 2', 'P-DC-005')
    INTO conecta VALUES ('Miranda', 'Chacao', 'Avenida Francisco de Miranda', 'P-MI-001')
    INTO conecta VALUES ('Miranda', 'Sucre', 'Calle El Vigía', 'P-MI-002')
    INTO conecta VALUES ('Miranda', 'El Hatillo', 'Calle Bolívar de El Hatillo', 'P-MI-003')
    INTO conecta VALUES ('Mérida', 'Libertador', 'Caminería del Parque Las Heroínas', 'P-ME-001')
    INTO conecta VALUES ('Mérida', 'Libertador', 'Sendero Los Chorros de Milla', 'P-ME-002')
    INTO conecta VALUES ('Mérida', 'Libertador', 'Avenida Bolívar de Mérida', 'P-ME-003')
    INTO conecta VALUES ('Falcón', 'Miranda', 'Paseo Talavera', 'P-FA-001')
    INTO conecta VALUES ('Falcón', 'Miranda', 'Avenida Los Médanos', 'P-FA-002')
    INTO conecta VALUES ('Carabobo', 'Valencia', 'Avenida Bolívar Norte', 'P-CA-001')
    INTO conecta VALUES ('Lara', 'Iribarren', 'Avenida Lara', 'P-LA-001')
    INTO conecta VALUES ('Zulia', 'Maracaibo', 'Paseo Ciencias', 'P-ZU-001')
    INTO conecta VALUES ('Nueva Esparta', 'Arismendi', 'Calle Unión de La Asunción', 'P-NE-001')
    INTO conecta VALUES ('Bolívar', 'Caroní', 'Puente Caroní', 'P-BO-001')
    INTO conecta VALUES ('Aragua', 'Girardot', 'Avenida Bolívar de Maracay', 'P-AR-001')
    INTO conecta VALUES ('Aragua', 'Girardot', 'Carretera Maracay-Choroní', 'P-AR-002')
    INTO conecta VALUES ('La Guaira', 'Vargas', 'Calle Bolívar de La Guaira', 'P-LG-001')
    INTO conecta VALUES ('Sucre', 'Sucre', 'Subida al Castillo de San Antonio', 'P-SU-001')
  SELECT 1 FROM dual;

  INSERT ALL
    INTO cercana_a VALUES ('P-DC-001', 'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas')
    INTO cercana_a VALUES ('P-DC-002', 'Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas')
    INTO cercana_a VALUES ('P-DC-003', 'Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional')
    INTO cercana_a VALUES ('P-DC-004', 'Distrito Capital', 'Libertador', 'San Bernardino', 'Quinta de Anauco')
    INTO cercana_a VALUES ('P-DC-005', 'Distrito Capital', 'Libertador', 'Santa Teresa', 'Basílica de Santa Teresa')
    INTO cercana_a VALUES ('P-MI-001', 'Miranda', 'Chacao', 'Chacao', 'Plaza Francia de Altamira')
    INTO cercana_a VALUES ('P-MI-002', 'Miranda', 'Sucre', 'Petare', 'Casco histórico de Petare')
    INTO cercana_a VALUES ('P-MI-003', 'Miranda', 'El Hatillo', 'El Hatillo', 'Plaza Bolívar de El Hatillo')
    INTO cercana_a VALUES ('P-ME-001', 'Mérida', 'Libertador', 'Sagrario', 'Catedral de Mérida')
    INTO cercana_a VALUES ('P-ME-001', 'Mérida', 'Libertador', 'Sagrario', 'Plaza Bolívar de Mérida')
    INTO cercana_a VALUES ('P-ME-002', 'Mérida', 'Libertador', 'Milla', 'Parque Los Chorros de Milla')
    INTO cercana_a VALUES ('P-ME-003', 'Mérida', 'Libertador', 'Sagrario', 'Plaza Bolívar de Mérida')
    INTO cercana_a VALUES ('P-FA-001', 'Falcón', 'Miranda', 'San Antonio', 'Casco histórico de Coro')
    INTO cercana_a VALUES ('P-FA-002', 'Falcón', 'Miranda', 'San Antonio', 'Parque Nacional Los Médanos de Coro')
    INTO cercana_a VALUES ('P-CA-001', 'Carabobo', 'Valencia', 'Catedral', 'Catedral de Valencia')
    INTO cercana_a VALUES ('P-CA-001', 'Carabobo', 'Valencia', 'Catedral', 'Plaza Bolívar de Valencia')
    INTO cercana_a VALUES ('P-LA-001', 'Lara', 'Iribarren', 'Catedral', 'Plaza Bolívar de Barquisimeto')
    INTO cercana_a VALUES ('P-ZU-001', 'Zulia', 'Maracaibo', 'Chiquinquirá', 'Basílica de Nuestra Señora de Chiquinquirá')
    INTO cercana_a VALUES ('P-ZU-001', 'Zulia', 'Maracaibo', 'Bolívar', 'Teatro Baralt')
    INTO cercana_a VALUES ('P-NE-001', 'Nueva Esparta', 'Arismendi', 'Sin parroquia', 'Catedral de La Asunción')
    INTO cercana_a VALUES ('P-NE-001', 'Nueva Esparta', 'Arismendi', 'Sin parroquia', 'Castillo de Santa Rosa')
    INTO cercana_a VALUES ('P-BO-001', 'Bolívar', 'Caroní', 'Cachamay', 'Parque Cachamay')
    INTO cercana_a VALUES ('P-AR-001', 'Aragua', 'Girardot', 'Urbana Madre María de San José', 'Plaza Bolívar de Maracay')
    INTO cercana_a VALUES ('P-AR-002', 'Aragua', 'Girardot', 'No Urbana Choroní', 'Pueblo de Choroní')
    INTO cercana_a VALUES ('P-LG-001', 'La Guaira', 'Vargas', 'La Guaira', 'Casa Guipuzcoana')
    INTO cercana_a VALUES ('P-SU-001', 'Sucre', 'Sucre', 'Altagracia', 'Castillo de San Antonio de la Eminencia')
  SELECT 1 FROM dual;

  INSERT ALL
    INTO parada_equipamiento VALUES ('P-DC-001', 'Ascensor')
    INTO parada_equipamiento VALUES ('P-DC-001', 'Señalización táctil')
    INTO parada_equipamiento VALUES ('P-DC-002', 'Asiento de espera')
    INTO parada_equipamiento VALUES ('P-DC-003', 'Techo de resguardo')
    INTO parada_equipamiento VALUES ('P-DC-004', 'Ascensor')
    INTO parada_equipamiento VALUES ('P-DC-004', 'Rampa de acceso')
    INTO parada_equipamiento VALUES ('P-DC-005', 'Asiento de espera')
    INTO parada_equipamiento VALUES ('P-MI-001', 'Escaleras mecánicas')
    INTO parada_equipamiento VALUES ('P-MI-001', 'Rampa de acceso')
    INTO parada_equipamiento VALUES ('P-MI-002', 'Techo de resguardo')
    INTO parada_equipamiento VALUES ('P-MI-003', 'Rampa de acceso')
    INTO parada_equipamiento VALUES ('P-ME-001', 'Ascensor')
    INTO parada_equipamiento VALUES ('P-ME-001', 'Baños accesibles')
    INTO parada_equipamiento VALUES ('P-ME-003', 'Asiento de espera')
    INTO parada_equipamiento VALUES ('P-FA-001', 'Mapa turístico')
    INTO parada_equipamiento VALUES ('P-CA-001', 'Ascensor')
    INTO parada_equipamiento VALUES ('P-ZU-001', 'Señalización táctil')
    INTO parada_equipamiento VALUES ('P-BO-001', 'Chalecos y baranda de embarque')
    INTO parada_equipamiento VALUES ('P-AR-001', 'Taquilla e información')
    INTO parada_equipamiento VALUES ('P-LG-001', 'Techo de resguardo')
  SELECT 1 FROM dual;

  -- ---------- 8. Rutas fijas y dinámicas (18 rutas: 14 fijas, 4 dinámicas) ----------
  crear_ruta_fija('Distrito Capital', 'Libertador', 'Casco Histórico', 2.50, '08:00', 'baja');
  crear_ruta_dinamica('Distrito Capital', 'Libertador', 'Ruta Centro Accesible', 1.75, '09:00', 'baja', 'cédula', 'V-28456123');
  crear_ruta_fija('Distrito Capital', 'Libertador', 'Ruta Patrimonial Norte', 3.00, '09:30', 'media');
  crear_ruta_dinamica('Distrito Capital', 'Libertador', 'Circuito Religioso de Caracas', 2.25, '08:30', 'baja', 'cédula', 'V-19876543');
  crear_ruta_fija('Miranda', 'Chacao', 'Paseo Urbano Altamira', 1.50, '16:00', 'baja');
  crear_ruta_fija('Miranda', 'Sucre', 'Memoria Colonial de Petare', 2.00, '09:00', 'media');
  crear_ruta_dinamica('Miranda', 'El Hatillo', 'Ruta Tradicional de El Hatillo', 2.00, '10:00', 'baja', 'pasaporte', 'P-89451230');
  crear_ruta_fija('Mérida', 'Libertador', 'Cumbre y Casco Merideño', 3.50, '08:30', 'media');
  crear_ruta_dinamica('Mérida', 'Libertador', 'Sendero de los Chorros', 2.25, '09:00', 'media', 'pasaporte', 'P-89451230');
  crear_ruta_fija('Falcón', 'Miranda', 'Patrimonio y Médanos de Coro', 3.25, '07:30', 'media');
  crear_ruta_fija('Carabobo', 'Valencia', 'Ruta Histórica de Valencia', 3.50, '08:00', 'media');
  crear_ruta_fija('Lara', 'Iribarren', 'Peregrinación y Centro Larense', 2.75, '07:00', 'baja');
  crear_ruta_fija('Zulia', 'Maracaibo', 'Circuito Cultural Marabino', 2.50, '17:00', 'baja');
  crear_ruta_fija('Nueva Esparta', 'Arismendi', 'Fortaleza y Catedral de La Asunción', 2.00, '09:00', 'media');
  crear_ruta_fija('Bolívar', 'Caroní', 'Salto y Orillas del Caroní', 2.50, '08:30', 'baja');
  crear_ruta_fija('Aragua', 'Girardot', 'Costa y Plaza de Aragua', 4.00, '07:00', 'alta');
  crear_ruta_fija('La Guaira', 'Vargas', 'Corredor Colonial de La Guaira', 1.50, '09:30', 'baja');
  crear_ruta_fija('Sucre', 'Sucre', 'Mirador Colonial de Cumaná', 1.75, '16:30', 'media');

  -- ---------- 9. Tematización (cubre las 10 categorías del Bloque 1) ----------
  INSERT ALL
    INTO tematiza VALUES ('Distrito Capital', 'Libertador', 'Casco Histórico', 'Casco histórico')
    INTO tematiza VALUES ('Distrito Capital', 'Libertador', 'Casco Histórico', 'Monumento histórico')
    INTO tematiza VALUES ('Distrito Capital', 'Libertador', 'Ruta Centro Accesible', 'Arquitectura patrimonial')
    INTO tematiza VALUES ('Distrito Capital', 'Libertador', 'Ruta Centro Accesible', 'Casco histórico')
    INTO tematiza VALUES ('Distrito Capital', 'Libertador', 'Ruta Patrimonial Norte', 'Museo')
    INTO tematiza VALUES ('Distrito Capital', 'Libertador', 'Ruta Patrimonial Norte', 'Monumento histórico')
    INTO tematiza VALUES ('Distrito Capital', 'Libertador', 'Ruta Patrimonial Norte', 'Arquitectura patrimonial')
    INTO tematiza VALUES ('Distrito Capital', 'Libertador', 'Circuito Religioso de Caracas', 'Iglesia o catedral')
    INTO tematiza VALUES ('Distrito Capital', 'Libertador', 'Circuito Religioso de Caracas', 'Cultura y tradición')
    INTO tematiza VALUES ('Miranda', 'Chacao', 'Paseo Urbano Altamira', 'Plaza')
    INTO tematiza VALUES ('Miranda', 'Chacao', 'Paseo Urbano Altamira', 'Arquitectura patrimonial')
    INTO tematiza VALUES ('Miranda', 'Sucre', 'Memoria Colonial de Petare', 'Casco histórico')
    INTO tematiza VALUES ('Miranda', 'Sucre', 'Memoria Colonial de Petare', 'Cultura y tradición')
    INTO tematiza VALUES ('Miranda', 'El Hatillo', 'Ruta Tradicional de El Hatillo', 'Plaza')
    INTO tematiza VALUES ('Miranda', 'El Hatillo', 'Ruta Tradicional de El Hatillo', 'Casco histórico')
    INTO tematiza VALUES ('Mérida', 'Libertador', 'Cumbre y Casco Merideño', 'Plaza')
    INTO tematiza VALUES ('Mérida', 'Libertador', 'Cumbre y Casco Merideño', 'Iglesia o catedral')
    INTO tematiza VALUES ('Mérida', 'Libertador', 'Cumbre y Casco Merideño', 'Turismo de naturaleza')
    INTO tematiza VALUES ('Mérida', 'Libertador', 'Sendero de los Chorros', 'Parque')
    INTO tematiza VALUES ('Mérida', 'Libertador', 'Sendero de los Chorros', 'Turismo de naturaleza')
    INTO tematiza VALUES ('Falcón', 'Miranda', 'Patrimonio y Médanos de Coro', 'Casco histórico')
    INTO tematiza VALUES ('Falcón', 'Miranda', 'Patrimonio y Médanos de Coro', 'Parque')
    INTO tematiza VALUES ('Falcón', 'Miranda', 'Patrimonio y Médanos de Coro', 'Turismo de naturaleza')
    INTO tematiza VALUES ('Carabobo', 'Valencia', 'Ruta Histórica de Valencia', 'Plaza')
    INTO tematiza VALUES ('Carabobo', 'Valencia', 'Ruta Histórica de Valencia', 'Iglesia o catedral')
    INTO tematiza VALUES ('Carabobo', 'Valencia', 'Ruta Histórica de Valencia', 'Monumento histórico')
    INTO tematiza VALUES ('Lara', 'Iribarren', 'Peregrinación y Centro Larense', 'Plaza')
    INTO tematiza VALUES ('Lara', 'Iribarren', 'Peregrinación y Centro Larense', 'Iglesia o catedral')
    INTO tematiza VALUES ('Lara', 'Iribarren', 'Peregrinación y Centro Larense', 'Cultura y tradición')
    INTO tematiza VALUES ('Zulia', 'Maracaibo', 'Circuito Cultural Marabino', 'Iglesia o catedral')
    INTO tematiza VALUES ('Zulia', 'Maracaibo', 'Circuito Cultural Marabino', 'Arquitectura patrimonial')
    INTO tematiza VALUES ('Zulia', 'Maracaibo', 'Circuito Cultural Marabino', 'Cultura y tradición')
    INTO tematiza VALUES ('Nueva Esparta', 'Arismendi', 'Fortaleza y Catedral de La Asunción', 'Iglesia o catedral')
    INTO tematiza VALUES ('Nueva Esparta', 'Arismendi', 'Fortaleza y Catedral de La Asunción', 'Fortaleza o castillo')
    INTO tematiza VALUES ('Nueva Esparta', 'Arismendi', 'Fortaleza y Catedral de La Asunción', 'Monumento histórico')
    INTO tematiza VALUES ('Bolívar', 'Caroní', 'Salto y Orillas del Caroní', 'Parque')
    INTO tematiza VALUES ('Bolívar', 'Caroní', 'Salto y Orillas del Caroní', 'Turismo de naturaleza')
    INTO tematiza VALUES ('Aragua', 'Girardot', 'Costa y Plaza de Aragua', 'Plaza')
    INTO tematiza VALUES ('Aragua', 'Girardot', 'Costa y Plaza de Aragua', 'Casco histórico')
    INTO tematiza VALUES ('Aragua', 'Girardot', 'Costa y Plaza de Aragua', 'Cultura y tradición')
    INTO tematiza VALUES ('La Guaira', 'Vargas', 'Corredor Colonial de La Guaira', 'Museo')
    INTO tematiza VALUES ('La Guaira', 'Vargas', 'Corredor Colonial de La Guaira', 'Arquitectura patrimonial')
    INTO tematiza VALUES ('Sucre', 'Sucre', 'Mirador Colonial de Cumaná', 'Fortaleza o castillo')
    INTO tematiza VALUES ('Sucre', 'Sucre', 'Mirador Colonial de Cumaná', 'Monumento histórico')
  SELECT 1 FROM dual;

  -- ---------- 10. Composición ordenada de puntos por ruta (RR-11, RR-12, RR-36) ----------
  INSERT ALL
    INTO compone VALUES ('Distrito Capital', 'Libertador', 'Casco Histórico', 2101, 1)
    INTO compone VALUES ('Distrito Capital', 'Libertador', 'Casco Histórico', 2102, 2)
    INTO compone VALUES ('Distrito Capital', 'Libertador', 'Casco Histórico', 2103, 3)
    INTO compone VALUES ('Distrito Capital', 'Libertador', 'Ruta Centro Accesible', 2101, 1)
    INTO compone VALUES ('Distrito Capital', 'Libertador', 'Ruta Centro Accesible', 2104, 2)
    INTO compone VALUES ('Distrito Capital', 'Libertador', 'Ruta Centro Accesible', 2102, 3)
    INTO compone VALUES ('Distrito Capital', 'Libertador', 'Ruta Centro Accesible', 2105, 4)
    INTO compone VALUES ('Distrito Capital', 'Libertador', 'Ruta Patrimonial Norte', 2111, 1)
    INTO compone VALUES ('Distrito Capital', 'Libertador', 'Ruta Patrimonial Norte', 2151, 2)
    INTO compone VALUES ('Distrito Capital', 'Libertador', 'Ruta Patrimonial Norte', 2152, 3)
    INTO compone VALUES ('Distrito Capital', 'Libertador', 'Ruta Patrimonial Norte', 2113, 4)
    INTO compone VALUES ('Distrito Capital', 'Libertador', 'Circuito Religioso de Caracas', 2102, 1)
    INTO compone VALUES ('Distrito Capital', 'Libertador', 'Circuito Religioso de Caracas', 2153, 2)
    INTO compone VALUES ('Distrito Capital', 'Libertador', 'Circuito Religioso de Caracas', 2112, 3)
    INTO compone VALUES ('Miranda', 'Chacao', 'Paseo Urbano Altamira', 2154, 1)
    INTO compone VALUES ('Miranda', 'Chacao', 'Paseo Urbano Altamira', 2114, 2)
    INTO compone VALUES ('Miranda', 'Sucre', 'Memoria Colonial de Petare', 2155, 1)
    INTO compone VALUES ('Miranda', 'Sucre', 'Memoria Colonial de Petare', 2115, 2)
    INTO compone VALUES ('Miranda', 'El Hatillo', 'Ruta Tradicional de El Hatillo', 2156, 1)
    INTO compone VALUES ('Miranda', 'El Hatillo', 'Ruta Tradicional de El Hatillo', 2116, 2)
    INTO compone VALUES ('Mérida', 'Libertador', 'Cumbre y Casco Merideño', 2118, 1)
    INTO compone VALUES ('Mérida', 'Libertador', 'Cumbre y Casco Merideño', 2117, 2)
    INTO compone VALUES ('Mérida', 'Libertador', 'Cumbre y Casco Merideño', 2157, 3)
    INTO compone VALUES ('Mérida', 'Libertador', 'Cumbre y Casco Merideño', 2158, 4)
    INTO compone VALUES ('Mérida', 'Libertador', 'Cumbre y Casco Merideño', 2119, 5)
    INTO compone VALUES ('Mérida', 'Libertador', 'Sendero de los Chorros', 2159, 1)
    INTO compone VALUES ('Mérida', 'Libertador', 'Sendero de los Chorros', 2118, 2)
    INTO compone VALUES ('Mérida', 'Libertador', 'Sendero de los Chorros', 2158, 3)
    INTO compone VALUES ('Mérida', 'Libertador', 'Sendero de los Chorros', 2119, 4)
    INTO compone VALUES ('Falcón', 'Miranda', 'Patrimonio y Médanos de Coro', 2120, 1)
    INTO compone VALUES ('Falcón', 'Miranda', 'Patrimonio y Médanos de Coro', 2160, 2)
    INTO compone VALUES ('Falcón', 'Miranda', 'Patrimonio y Médanos de Coro', 2161, 3)
    INTO compone VALUES ('Falcón', 'Miranda', 'Patrimonio y Médanos de Coro', 2121, 4)
    INTO compone VALUES ('Carabobo', 'Valencia', 'Ruta Histórica de Valencia', 2123, 1)
    INTO compone VALUES ('Carabobo', 'Valencia', 'Ruta Histórica de Valencia', 2122, 2)
    INTO compone VALUES ('Carabobo', 'Valencia', 'Ruta Histórica de Valencia', 2162, 3)
    INTO compone VALUES ('Carabobo', 'Valencia', 'Ruta Histórica de Valencia', 2124, 4)
    INTO compone VALUES ('Lara', 'Iribarren', 'Peregrinación y Centro Larense', 2125, 1)
    INTO compone VALUES ('Lara', 'Iribarren', 'Peregrinación y Centro Larense', 2163, 2)
    INTO compone VALUES ('Lara', 'Iribarren', 'Peregrinación y Centro Larense', 2126, 3)
    INTO compone VALUES ('Zulia', 'Maracaibo', 'Circuito Cultural Marabino', 2127, 1)
    INTO compone VALUES ('Zulia', 'Maracaibo', 'Circuito Cultural Marabino', 2164, 2)
    INTO compone VALUES ('Zulia', 'Maracaibo', 'Circuito Cultural Marabino', 2128, 3)
    INTO compone VALUES ('Nueva Esparta', 'Arismendi', 'Fortaleza y Catedral de La Asunción', 2129, 1)
    INTO compone VALUES ('Nueva Esparta', 'Arismendi', 'Fortaleza y Catedral de La Asunción', 2165, 2)
    INTO compone VALUES ('Nueva Esparta', 'Arismendi', 'Fortaleza y Catedral de La Asunción', 2130, 3)
    INTO compone VALUES ('Bolívar', 'Caroní', 'Salto y Orillas del Caroní', 2166, 1)
    INTO compone VALUES ('Bolívar', 'Caroní', 'Salto y Orillas del Caroní', 2131, 2)
    INTO compone VALUES ('Aragua', 'Girardot', 'Costa y Plaza de Aragua', 2132, 1)
    INTO compone VALUES ('Aragua', 'Girardot', 'Costa y Plaza de Aragua', 2167, 2)
    INTO compone VALUES ('Aragua', 'Girardot', 'Costa y Plaza de Aragua', 2168, 3)
    INTO compone VALUES ('Aragua', 'Girardot', 'Costa y Plaza de Aragua', 2133, 4)
    INTO compone VALUES ('La Guaira', 'Vargas', 'Corredor Colonial de La Guaira', 2169, 1)
    INTO compone VALUES ('La Guaira', 'Vargas', 'Corredor Colonial de La Guaira', 2134, 2)
    INTO compone VALUES ('Sucre', 'Sucre', 'Mirador Colonial de Cumaná', 2170, 1)
    INTO compone VALUES ('Sucre', 'Sucre', 'Mirador Colonial de Cumaná', 2135, 2)
  SELECT 1 FROM dual;

  -- ---------- 11. Despliegue de rutas sobre vías (RR-35) ----------
  INSERT ALL
    INTO se_despliega VALUES ('Distrito Capital', 'Libertador', 'Casco Histórico', 'Distrito Capital', 'Libertador', 'Avenida Universidad')
    INTO se_despliega VALUES ('Distrito Capital', 'Libertador', 'Casco Histórico', 'Distrito Capital', 'Libertador', 'Calle Oeste 2')
    INTO se_despliega VALUES ('Distrito Capital', 'Libertador', 'Ruta Centro Accesible', 'Distrito Capital', 'Libertador', 'Avenida Universidad')
    INTO se_despliega VALUES ('Distrito Capital', 'Libertador', 'Ruta Centro Accesible', 'Distrito Capital', 'Libertador', 'Avenida Urdaneta')
    INTO se_despliega VALUES ('Distrito Capital', 'Libertador', 'Ruta Patrimonial Norte', 'Distrito Capital', 'Libertador', 'Avenida Panteón')
    INTO se_despliega VALUES ('Distrito Capital', 'Libertador', 'Ruta Patrimonial Norte', 'Distrito Capital', 'Libertador', 'Bulevar de Sabana Grande')
    INTO se_despliega VALUES ('Distrito Capital', 'Libertador', 'Circuito Religioso de Caracas', 'Distrito Capital', 'Libertador', 'Avenida Universidad')
    INTO se_despliega VALUES ('Miranda', 'Chacao', 'Paseo Urbano Altamira', 'Miranda', 'Chacao', 'Avenida Francisco de Miranda')
    INTO se_despliega VALUES ('Miranda', 'Sucre', 'Memoria Colonial de Petare', 'Miranda', 'Sucre', 'Calle El Vigía')
    INTO se_despliega VALUES ('Miranda', 'El Hatillo', 'Ruta Tradicional de El Hatillo', 'Miranda', 'El Hatillo', 'Calle Bolívar de El Hatillo')
    INTO se_despliega VALUES ('Mérida', 'Libertador', 'Cumbre y Casco Merideño', 'Mérida', 'Libertador', 'Avenida Bolívar de Mérida')
    INTO se_despliega VALUES ('Mérida', 'Libertador', 'Cumbre y Casco Merideño', 'Mérida', 'Libertador', 'Caminería del Parque Las Heroínas')
    INTO se_despliega VALUES ('Mérida', 'Libertador', 'Cumbre y Casco Merideño', 'Mérida', 'Libertador', 'Sendero Los Chorros de Milla')
    INTO se_despliega VALUES ('Mérida', 'Libertador', 'Sendero de los Chorros', 'Mérida', 'Libertador', 'Avenida Bolívar de Mérida')
    INTO se_despliega VALUES ('Mérida', 'Libertador', 'Sendero de los Chorros', 'Mérida', 'Libertador', 'Sendero Los Chorros de Milla')
    INTO se_despliega VALUES ('Falcón', 'Miranda', 'Patrimonio y Médanos de Coro', 'Falcón', 'Miranda', 'Paseo Talavera')
    INTO se_despliega VALUES ('Falcón', 'Miranda', 'Patrimonio y Médanos de Coro', 'Falcón', 'Miranda', 'Avenida Los Médanos')
    INTO se_despliega VALUES ('Carabobo', 'Valencia', 'Ruta Histórica de Valencia', 'Carabobo', 'Valencia', 'Avenida Bolívar Norte')
    INTO se_despliega VALUES ('Carabobo', 'Valencia', 'Ruta Histórica de Valencia', 'Carabobo', 'Valencia', 'Calzada de Carabobo')
    INTO se_despliega VALUES ('Lara', 'Iribarren', 'Peregrinación y Centro Larense', 'Lara', 'Iribarren', 'Avenida Lara')
    INTO se_despliega VALUES ('Lara', 'Iribarren', 'Peregrinación y Centro Larense', 'Lara', 'Iribarren', 'Calle Real de Santa Rosa')
    INTO se_despliega VALUES ('Zulia', 'Maracaibo', 'Circuito Cultural Marabino', 'Zulia', 'Maracaibo', 'Paseo Ciencias')
    INTO se_despliega VALUES ('Nueva Esparta', 'Arismendi', 'Fortaleza y Catedral de La Asunción', 'Nueva Esparta', 'Arismendi', 'Calle Unión de La Asunción')
    INTO se_despliega VALUES ('Bolívar', 'Caroní', 'Salto y Orillas del Caroní', 'Bolívar', 'Caroní', 'Puente Caroní')
    INTO se_despliega VALUES ('Aragua', 'Girardot', 'Costa y Plaza de Aragua', 'Aragua', 'Girardot', 'Avenida Bolívar de Maracay')
    INTO se_despliega VALUES ('Aragua', 'Girardot', 'Costa y Plaza de Aragua', 'Aragua', 'Girardot', 'Carretera Maracay-Choroní')
    INTO se_despliega VALUES ('La Guaira', 'Vargas', 'Corredor Colonial de La Guaira', 'La Guaira', 'Vargas', 'Calle Bolívar de La Guaira')
    INTO se_despliega VALUES ('Sucre', 'Sucre', 'Mirador Colonial de Cumaná', 'Sucre', 'Sucre', 'Subida al Castillo de San Antonio')
  SELECT 1 FROM dual;

  -- ---------- 12. Guías adscritos y preferencias de transporte ----------
  INSERT ALL
    INTO acompana VALUES ('Distrito Capital', 'Libertador', 'Casco Histórico', 'G-0231', 'RTN-04512')
    INTO acompana VALUES ('Distrito Capital', 'Libertador', 'Ruta Patrimonial Norte', 'G-0145', 'RTN-03877')
    INTO acompana VALUES ('Distrito Capital', 'Libertador', 'Circuito Religioso de Caracas', 'G-0231', 'RTN-04512')
    INTO acompana VALUES ('Miranda', 'Chacao', 'Paseo Urbano Altamira', 'G-0231', 'RTN-04512')
    INTO acompana VALUES ('Miranda', 'Sucre', 'Memoria Colonial de Petare', 'G-0145', 'RTN-03877')
    INTO acompana VALUES ('Mérida', 'Libertador', 'Cumbre y Casco Merideño', 'G-0145', 'RTN-03877')
    INTO acompana VALUES ('Falcón', 'Miranda', 'Patrimonio y Médanos de Coro', 'G-0231', 'RTN-04512')
    INTO acompana VALUES ('Carabobo', 'Valencia', 'Ruta Histórica de Valencia', 'G-0231', 'RTN-04512')
  SELECT 1 FROM dual;

  INSERT ALL
    INTO ruta_din_pref_transporte VALUES ('Distrito Capital', 'Libertador', 'Ruta Centro Accesible', 'a pie')
    INTO ruta_din_pref_transporte VALUES ('Distrito Capital', 'Libertador', 'Ruta Centro Accesible', 'transporte público')
    INTO ruta_din_pref_transporte VALUES ('Distrito Capital', 'Libertador', 'Circuito Religioso de Caracas', 'a pie')
    INTO ruta_din_pref_transporte VALUES ('Distrito Capital', 'Libertador', 'Circuito Religioso de Caracas', 'transporte público')
    INTO ruta_din_pref_transporte VALUES ('Miranda', 'El Hatillo', 'Ruta Tradicional de El Hatillo', 'a pie')
    INTO ruta_din_pref_transporte VALUES ('Miranda', 'El Hatillo', 'Ruta Tradicional de El Hatillo', 'vehículo adaptado')
    INTO ruta_din_pref_transporte VALUES ('Mérida', 'Libertador', 'Sendero de los Chorros', 'a pie')
  SELECT 1 FROM dual;

  -- ---------- 13. Historial de recorridos realizados y pasos por hitos ----------
  INSERT ALL
    INTO recorrido_realizado VALUES ('cédula', 'V-28456123', v_inicio_fijo, 1, 'Distrito Capital', 'Libertador', 'Casco Histórico')
    INTO recorrido_realizado VALUES ('cédula', 'V-19876543', v_inicio_dinamico, 0, 'Distrito Capital', 'Libertador', 'Ruta Centro Accesible')
    INTO recorrido_realizado VALUES ('cédula', 'V-28456123', TRUNC(SYSDATE) - 18 + 9/24, 1, 'Distrito Capital', 'Libertador', 'Ruta Patrimonial Norte')
    INTO recorrido_realizado VALUES ('cédula', 'V-28456123', TRUNC(SYSDATE) - 12 + 16/24, 1, 'Miranda', 'Chacao', 'Paseo Urbano Altamira')
    INTO recorrido_realizado VALUES ('cédula', 'V-28456123', TRUNC(SYSDATE) - 7 + 8/24, 1, 'Carabobo', 'Valencia', 'Ruta Histórica de Valencia')
    INTO recorrido_realizado VALUES ('cédula', 'V-19876543', TRUNC(SYSDATE) - 15 + 8/24, 1, 'Distrito Capital', 'Libertador', 'Casco Histórico')
    INTO recorrido_realizado VALUES ('cédula', 'V-19876543', TRUNC(SYSDATE) - 10 + 9/24, 1, 'Distrito Capital', 'Libertador', 'Circuito Religioso de Caracas')
    INTO recorrido_realizado VALUES ('cédula', 'V-19876543', TRUNC(SYSDATE) - 6 + 7/24, 1, 'Lara', 'Iribarren', 'Peregrinación y Centro Larense')
    INTO recorrido_realizado VALUES ('pasaporte', 'P-89451230', TRUNC(SYSDATE) - 14 + 8/24, 1, 'Mérida', 'Libertador', 'Cumbre y Casco Merideño')
    INTO recorrido_realizado VALUES ('pasaporte', 'P-89451230', TRUNC(SYSDATE) - 9 + 9/24, 1, 'Mérida', 'Libertador', 'Sendero de los Chorros')
    INTO recorrido_realizado VALUES ('pasaporte', 'P-89451230', TRUNC(SYSDATE) - 5 + 7/24, 1, 'Falcón', 'Miranda', 'Patrimonio y Médanos de Coro')
    INTO recorrido_realizado VALUES ('pasaporte', 'P-89451230', TRUNC(SYSDATE) - 3 + 9/24, 0, 'Miranda', 'El Hatillo', 'Ruta Tradicional de El Hatillo')
  SELECT 1 FROM dual;

  INSERT ALL
    INTO pasa_por VALUES ('cédula', 'V-28456123', v_inicio_fijo, 'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas')
    INTO pasa_por VALUES ('cédula', 'V-28456123', v_inicio_fijo, 'Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas')
    INTO pasa_por VALUES ('cédula', 'V-19876543', v_inicio_dinamico, 'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas')
    INTO pasa_por VALUES ('cédula', 'V-28456123', TRUNC(SYSDATE) - 18 + 9/24, 'Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional')
    INTO pasa_por VALUES ('cédula', 'V-28456123', TRUNC(SYSDATE) - 18 + 9/24, 'Distrito Capital', 'Libertador', 'San Bernardino', 'Quinta de Anauco')
    INTO pasa_por VALUES ('cédula', 'V-28456123', TRUNC(SYSDATE) - 12 + 16/24, 'Miranda', 'Chacao', 'Chacao', 'Plaza Francia de Altamira')
    INTO pasa_por VALUES ('cédula', 'V-28456123', TRUNC(SYSDATE) - 7 + 8/24, 'Carabobo', 'Valencia', 'Catedral', 'Plaza Bolívar de Valencia')
    INTO pasa_por VALUES ('cédula', 'V-28456123', TRUNC(SYSDATE) - 7 + 8/24, 'Carabobo', 'Valencia', 'Catedral', 'Catedral de Valencia')
    INTO pasa_por VALUES ('cédula', 'V-28456123', TRUNC(SYSDATE) - 7 + 8/24, 'Carabobo', 'Valencia', 'Negro Primero', 'Campo de Carabobo')
    INTO pasa_por VALUES ('cédula', 'V-19876543', TRUNC(SYSDATE) - 15 + 8/24, 'Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas')
    INTO pasa_por VALUES ('cédula', 'V-19876543', TRUNC(SYSDATE) - 15 + 8/24, 'Distrito Capital', 'Libertador', 'Catedral', 'Casa Natal del Libertador')
    INTO pasa_por VALUES ('cédula', 'V-19876543', TRUNC(SYSDATE) - 10 + 9/24, 'Distrito Capital', 'Libertador', 'Santa Teresa', 'Basílica de Santa Teresa')
    INTO pasa_por VALUES ('cédula', 'V-19876543', TRUNC(SYSDATE) - 6 + 7/24, 'Lara', 'Iribarren', 'Catedral', 'Plaza Bolívar de Barquisimeto')
    INTO pasa_por VALUES ('cédula', 'V-19876543', TRUNC(SYSDATE) - 6 + 7/24, 'Lara', 'Iribarren', 'Santa Rosa', 'Santuario de la Divina Pastora')
    INTO pasa_por VALUES ('pasaporte', 'P-89451230', TRUNC(SYSDATE) - 14 + 8/24, 'Mérida', 'Libertador', 'Sagrario', 'Plaza Bolívar de Mérida')
    INTO pasa_por VALUES ('pasaporte', 'P-89451230', TRUNC(SYSDATE) - 14 + 8/24, 'Mérida', 'Libertador', 'Sagrario', 'Catedral de Mérida')
    INTO pasa_por VALUES ('pasaporte', 'P-89451230', TRUNC(SYSDATE) - 14 + 8/24, 'Mérida', 'Libertador', 'Milla', 'Parque Los Chorros de Milla')
    INTO pasa_por VALUES ('pasaporte', 'P-89451230', TRUNC(SYSDATE) - 9 + 9/24, 'Mérida', 'Libertador', 'Milla', 'Parque Los Chorros de Milla')
    INTO pasa_por VALUES ('pasaporte', 'P-89451230', TRUNC(SYSDATE) - 5 + 7/24, 'Falcón', 'Miranda', 'San Antonio', 'Casco histórico de Coro')
    INTO pasa_por VALUES ('pasaporte', 'P-89451230', TRUNC(SYSDATE) - 5 + 7/24, 'Falcón', 'Miranda', 'San Antonio', 'Parque Nacional Los Médanos de Coro')
    INTO pasa_por VALUES ('pasaporte', 'P-89451230', TRUNC(SYSDATE) - 3 + 9/24, 'Miranda', 'El Hatillo', 'El Hatillo', 'Plaza Bolívar de El Hatillo')
  SELECT 1 FROM dual;

  -- ---------- 14. Incidencias y prórrogas (18 incidencias, 4 prórrogas) ----------
  -- Nota: 3005+preliminar debe ser exactamente 1 fila (lo esperan 07_pablo_pruebas y 08_pablo_pruebas_seguridad).
  INSERT INTO incidencia (
    estado, severidad, narrativa, fecha_hora_deteccion,
    fecha_estimada_resolucion, id_elemento_afectable, id_reportante
  ) VALUES (
    'preliminar', 'media',
    'Visitantes reportan deterioro del pavimento cerca de la estación Capitolio.',
    TRUNC(SYSDATE) - 1, TRUNC(SYSDATE) + 7, 2201, 3005
  );

  -- Nota: 3008+activa se conserva como caso único de prueba en 07_pablo_pruebas.sql.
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

  -- Incidencias activas con prórroga vigente (RR-18, RR-21)
  crear_prorroga_activa(
    2203, 3006, 'baja',
    'Se reporta desgaste del pavimento en un tramo de Avenida Urdaneta.',
    10, 2, 7,
    'La lluvia impidió completar la reparación; se reprograma la inspección.',
    'G-20001234-1', 'Carlos Eduardo Mendoza'
  );
  crear_prorroga_activa(
    2279, 3009, 'crítica',
    'Deslizamiento menor de tierra bloquea el acceso en la vía hacia Choroní.',
    8, 1, 10,
    'Se espera maquinaria pesada para despejar el talud en los próximos días.',
    'G-20001234-1', 'Mariana Sofía Delgado'
  );
  crear_prorroga_activa(
    2317, 3007, 'media',
    'Escalón de piedra suelto en el tramo 2 del Sendero Los Chorros de Milla.',
    12, 3, 6,
    'Pendiente fraguado del mortero por humedad en la zona de montaña.',
    'G-20005678-2', 'Andrea Valentina Rojas'
  );
  crear_prorroga_activa(
    2253, 3009, 'media',
    'Restauración de muralla norte en el Castillo de San Antonio de la Eminencia.',
    14, 4, 12,
    'Se amplía el plazo técnico para consolidar la piedra histórica.',
    'G-20001234-1', 'Carlos Eduardo Mendoza'
  );

  -- Otras incidencias preliminares (incluyendo 2 vencidas para mostrar alerta en F-09/RC-09)
  INSERT INTO incidencia (
    estado, severidad, narrativa, fecha_hora_deteccion,
    fecha_estimada_resolucion, id_elemento_afectable, id_reportante
  ) VALUES (
    'preliminar', 'baja',
    'Señalización peatonal caída frente al Bulevar de Sabana Grande.',
    TRUNC(SYSDATE) - 5, TRUNC(SYSDATE) - 1, 2261, 3006
  );
  INSERT INTO incidencia (
    estado, severidad, narrativa, fecha_hora_deteccion,
    fecha_estimada_resolucion, id_elemento_afectable, id_reportante
  ) VALUES (
    'preliminar', 'media',
    'Falla de iluminación nocturna en tramo 1 de Paseo Talavera.',
    TRUNC(SYSDATE) - 6, TRUNC(SYSDATE) - 2, 2321, 3007
  );
  INSERT INTO incidencia (
    estado, severidad, narrativa, fecha_hora_deteccion,
    fecha_estimada_resolucion, id_elemento_afectable, id_reportante
  ) VALUES (
    'preliminar', 'baja',
    'Acumulación de arena sobre la acera en Avenida Los Médanos.',
    TRUNC(SYSDATE) - 2, TRUNC(SYSDATE) + 5, 2270, 3009
  );
  INSERT INTO incidencia (
    estado, severidad, narrativa, fecha_hora_deteccion,
    fecha_estimada_resolucion, id_elemento_afectable, id_reportante
  ) VALUES (
    'preliminar', 'media',
    'Baranda lateral aflojada en el tramo 1 del Puente Caroní.',
    TRUNC(SYSDATE) - 1, TRUNC(SYSDATE) + 6, 2338, 3006
  );

  -- Otras incidencias activas verificadas (vías, tramos y hitos)
  INSERT INTO incidencia (
    estado, severidad, narrativa, fecha_hora_deteccion,
    fecha_estimada_resolucion, id_elemento_afectable, id_reportante,
    verificador_rif_institucion, verificador_nombre_funcionario
  ) VALUES (
    'activa', 'media',
    'Obras parciales de bacheo en tramo 2 de Avenida Universidad.',
    TRUNC(SYSDATE) - 3, TRUNC(SYSDATE) + 4, 2212, 3009,
    'G-20009012-3', 'Luis Enrique Briceño'
  );
  INSERT INTO incidencia (
    estado, severidad, narrativa, fecha_hora_deteccion,
    fecha_estimada_resolucion, id_elemento_afectable, id_reportante,
    verificador_rif_institucion, verificador_nombre_funcionario
  ) VALUES (
    'activa', 'baja',
    'Repintado de paso peatonal en tramo 1 de Avenida Francisco de Miranda.',
    TRUNC(SYSDATE) - 2, TRUNC(SYSDATE) + 5, 2306, 3007,
    'G-20001234-1', 'Mariana Sofía Delgado'
  );
  INSERT INTO incidencia (
    estado, severidad, narrativa, fecha_hora_deteccion,
    fecha_estimada_resolucion, id_elemento_afectable, id_reportante,
    verificador_rif_institucion, verificador_nombre_funcionario
  ) VALUES (
    'activa', 'crítica',
    'Clausura temporal de la Casa Guipuzcoana por inspección estructural.',
    TRUNC(SYSDATE) - 4, TRUNC(SYSDATE) + 15, 2252, 3001,
    'G-20001234-1', 'Carlos Eduardo Mendoza'
  );
  INSERT INTO incidencia (
    estado, severidad, narrativa, fecha_hora_deteccion,
    fecha_estimada_resolucion, id_elemento_afectable, id_reportante,
    verificador_rif_institucion, verificador_nombre_funcionario
  ) VALUES (
    'activa', 'media',
    'Mantenimiento de juntas en tramo 2 de Avenida Bolívar Norte.',
    TRUNC(SYSDATE) - 3, TRUNC(SYSDATE) + 8, 2326, 3006,
    'G-20001234-1', 'Carlos Eduardo Mendoza'
  );
  INSERT INTO incidencia (
    estado, severidad, narrativa, fecha_hora_deteccion,
    fecha_estimada_resolucion, id_elemento_afectable, id_reportante,
    verificador_rif_institucion, verificador_nombre_funcionario
  ) VALUES (
    'activa', 'baja',
    'Poda preventiva de árboles junto a Paseo Ciencias.',
    TRUNC(SYSDATE) - 1, TRUNC(SYSDATE) + 4, 2275, 3002,
    'G-20001234-1', 'Mariana Sofía Delgado'
  );

  -- Incidencias resueltas (incluye hito custodiado por G-20005678-2, RR-22)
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
  INSERT INTO incidencia (
    estado, severidad, narrativa, fecha_hora_deteccion,
    fecha_estimada_resolucion, id_elemento_afectable, id_reportante,
    verificador_rif_institucion, verificador_nombre_funcionario,
    cerrador_rif_institucion, cerrador_nombre_funcionario
  ) VALUES (
    'resuelta', 'media',
    'Restitución de luminarias en Plaza Bolívar de Mérida completada y verificada.',
    TRUNC(SYSDATE) - 18, TRUNC(SYSDATE) - 10, 2251, 3003,
    'G-20005678-2', 'Andrea Valentina Rojas',
    'G-20005678-2', 'Andrea Valentina Rojas'
  );
  INSERT INTO incidencia (
    estado, severidad, narrativa, fecha_hora_deteccion,
    fecha_estimada_resolucion, id_elemento_afectable, id_reportante,
    verificador_rif_institucion, verificador_nombre_funcionario,
    cerrador_rif_institucion, cerrador_nombre_funcionario
  ) VALUES (
    'resuelta', 'baja',
    'Limpieza de drenajes en tramo 1 de Calle Real de Santa Rosa.',
    TRUNC(SYSDATE) - 14, TRUNC(SYSDATE) - 7, 2332, 3006,
    'G-20001234-1', 'Mariana Sofía Delgado',
    'G-20001234-1', 'Carlos Eduardo Mendoza'
  );

  COMMIT;
  DBMS_OUTPUT.PUT_LINE('Datos del Bloque 2 cargados correctamente.');
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE;
END;
/

SELECT 'ruta' AS tabla, COUNT(*) AS filas FROM ruta
UNION ALL SELECT 'ruta_fija', COUNT(*) FROM ruta_fija
UNION ALL SELECT 'ruta_dinamica', COUNT(*) FROM ruta_dinamica
UNION ALL SELECT 'ruta_din_pref_transporte', COUNT(*) FROM ruta_din_pref_transporte
UNION ALL SELECT 'tematiza', COUNT(*) FROM tematiza
UNION ALL SELECT 'compone', COUNT(*) FROM compone
UNION ALL SELECT 'se_despliega', COUNT(*) FROM se_despliega
UNION ALL SELECT 'acompana', COUNT(*) FROM acompana
UNION ALL SELECT 'recorrido_realizado', COUNT(*) FROM recorrido_realizado
UNION ALL SELECT 'pasa_por', COUNT(*) FROM pasa_por
UNION ALL SELECT 'via', COUNT(*) FROM via
UNION ALL SELECT 'via_modo_recorrido', COUNT(*) FROM via_modo_recorrido
UNION ALL SELECT 'tramo_de_via', COUNT(*) FROM tramo_de_via
UNION ALL SELECT 'parada_de_transporte', COUNT(*) FROM parada_de_transporte
UNION ALL SELECT 'parada_equipamiento', COUNT(*) FROM parada_equipamiento
UNION ALL SELECT 'conecta', COUNT(*) FROM conecta
UNION ALL SELECT 'cercana_a', COUNT(*) FROM cercana_a
UNION ALL SELECT 'incidencia', COUNT(*) FROM incidencia
UNION ALL SELECT 'incidencia_prorroga', COUNT(*) FROM incidencia_prorroga
UNION ALL SELECT 'elemento_afectable', COUNT(*) FROM elemento_afectable
UNION ALL SELECT 'punto_de_ruta', COUNT(*) FROM punto_de_ruta;

SELECT regla, entidad, clave, detalle
  FROM v_b2_violaciones
 ORDER BY regla, clave;
