-- Datos adicionales de demostración para listados del Bloque 3.
-- Ejecutar después de 05_alonso_datos.sql, 05_pablo_datos.sql y
-- 05c_alonso_promociones.sql; el script es repetible.

SET DEFINE OFF
WHENEVER SQLERROR EXIT SQL.SQLCODE

MERGE INTO visitante destino
USING (
  SELECT 'cédula' AS tipo_documento,
         'V-25110432' AS numero_documento,
         'Camila Fernanda' AS nombres,
         'Suárez Méndez' AS apellidos,
         'Venezuela' AS pais_origen,
         'Español' AS idioma_nativo,
         'O-' AS grupo_sanguineo,
         '+58-424-5550303' AS telefono_emergencia,
         CAST(NULL AS NUMBER(10)) AS id_reportante
    FROM dual
  UNION ALL
  SELECT 'pasaporte', 'P-76120954', 'Mateo Andrés', 'Silva Costa',
         'Portugal', 'Portugués', 'AB+', '+351-912-555-404',
         CAST(NULL AS NUMBER(10))
    FROM dual
) semilla
   ON (
     destino.tipo_documento = semilla.tipo_documento
     AND destino.numero_documento = semilla.numero_documento
   )
WHEN NOT MATCHED THEN
  INSERT (
    tipo_documento, numero_documento, nombres, apellidos,
    pais_origen, idioma_nativo, grupo_sanguineo, telefono_emergencia,
    id_reportante
  )
  VALUES (
    semilla.tipo_documento, semilla.numero_documento, semilla.nombres,
    semilla.apellidos, semilla.pais_origen, semilla.idioma_nativo,
    semilla.grupo_sanguineo, semilla.telefono_emergencia, semilla.id_reportante
  );

MERGE INTO guia_o_baquiano destino
USING (
  SELECT 'G-0304' AS codigo_licencia,
         'RTN-06121' AS rtn,
         12 AS anios_trayectoria,
         14.50 AS tarifa_horaria,
         'Mérida' AS zona_asignada,
         'MINTUR-ACRED-2024-0304' AS acreditacion_oficial,
         CAST(NULL AS NUMBER(10)) AS id_reportante,
         CAST(NULL AS NUMBER(10)) AS id_validador
    FROM dual
) semilla
   ON (
     destino.codigo_licencia = semilla.codigo_licencia
     AND destino.rtn = semilla.rtn
   )
WHEN NOT MATCHED THEN
  INSERT (
    codigo_licencia, rtn, anios_trayectoria, tarifa_horaria,
    zona_asignada, acreditacion_oficial, id_reportante, id_validador
  )
  VALUES (
    semilla.codigo_licencia, semilla.rtn, semilla.anios_trayectoria,
    semilla.tarifa_horaria, semilla.zona_asignada,
    semilla.acreditacion_oficial, semilla.id_reportante, semilla.id_validador
  );

MERGE INTO guia_especialidad destino
USING (
  SELECT 'G-0304' AS codigo_licencia, 'RTN-06121' AS rtn,
         'Senderismo de montaña' AS especialidad
    FROM dual
  UNION ALL
  SELECT 'G-0304', 'RTN-06121', 'Patrimonio andino' FROM dual
) semilla
   ON (
     destino.codigo_licencia = semilla.codigo_licencia
     AND destino.rtn = semilla.rtn
     AND destino.especialidad = semilla.especialidad
   )
WHEN NOT MATCHED THEN
  INSERT (codigo_licencia, rtn, especialidad)
  VALUES (semilla.codigo_licencia, semilla.rtn, semilla.especialidad);

MERGE INTO guia_idioma destino
USING (
  SELECT 'G-0304' AS codigo_licencia, 'RTN-06121' AS rtn,
         'Español' AS idioma
    FROM dual
  UNION ALL
  SELECT 'G-0304', 'RTN-06121', 'Inglés' FROM dual
) semilla
   ON (
     destino.codigo_licencia = semilla.codigo_licencia
     AND destino.rtn = semilla.rtn
     AND destino.idioma = semilla.idioma
   )
WHEN NOT MATCHED THEN
  INSERT (codigo_licencia, rtn, idioma)
  VALUES (semilla.codigo_licencia, semilla.rtn, semilla.idioma);

MERGE INTO credencial_digital destino
USING (
  SELECT 'RV-92J3-5KN' AS codigo_verificacion,
         TO_DATE('2026-12-22 09:30', 'YYYY-MM-DD HH24:MI') AS fecha_hora_programada,
         52.50 AS monto_abonado,
         4 AS cantidad_beneficiarios,
         'emitido' AS estado,
         3004 AS id_objeto_reservable,
         'cédula' AS tipo_documento,
         'V-25110432' AS numero_documento,
         3005 AS id_validador
    FROM dual
) semilla
   ON (destino.codigo_verificacion = semilla.codigo_verificacion)
WHEN NOT MATCHED THEN
  INSERT (
    codigo_verificacion, fecha_hora_programada, monto_abonado,
    cantidad_beneficiarios, estado, id_objeto_reservable,
    tipo_documento, numero_documento, id_validador
  )
  VALUES (
    semilla.codigo_verificacion, semilla.fecha_hora_programada,
    semilla.monto_abonado, semilla.cantidad_beneficiarios, semilla.estado,
    semilla.id_objeto_reservable, semilla.tipo_documento,
    semilla.numero_documento, semilla.id_validador
  );

COMMIT;

-- ---------- Volumen de datos relacionado con rutas reales ----------

MERGE INTO objeto_reservable destino
USING (
  SELECT 3005 id_objeto_reservable FROM dual UNION ALL
  SELECT 3006 FROM dual UNION ALL
  SELECT 3007 FROM dual UNION ALL
  SELECT 3008 FROM dual UNION ALL
  SELECT 3009 FROM dual UNION ALL
  SELECT 3010 FROM dual
) semilla
ON (destino.id_objeto_reservable = semilla.id_objeto_reservable)
WHEN NOT MATCHED THEN
  INSERT (id_objeto_reservable) VALUES (semilla.id_objeto_reservable);

MERGE INTO validador destino
USING (
  SELECT 3006 id_validador FROM dual UNION ALL
  SELECT 3007 FROM dual UNION ALL
  SELECT 3008 FROM dual UNION ALL
  SELECT 3009 FROM dual UNION ALL
  SELECT 3010 FROM dual UNION ALL
  SELECT 3011 FROM dual
) semilla
ON (destino.id_validador = semilla.id_validador)
WHEN NOT MATCHED THEN
  INSERT (id_validador) VALUES (semilla.id_validador);

-- Seis comercios nuevos, con objetos, validadores, horarios y hitos de los
-- recorridos cargados por Pablo.
MERGE INTO comercio_o_aliado destino
USING (
  SELECT 'J-50111111-1' rif_comercio,
         'Café Plaza Mayor de Caracas C.A.' razon_social,
         '01020111220000501111' cuenta_bancaria,
         'Cafetería' categoria_comercial,
         'MS-DC-2026-0211' permiso_sanitario,
         38 aforo, 3005 id_objeto_reservable, 3006 id_validador
    FROM dual
  UNION ALL
  SELECT 'J-50222222-2', 'Artesanía y Café de Petare S.R.L.',
         '01340222330000502222', 'Artesanía y gastronomía',
         'MS-MI-2026-0222', 28, 3006, 3007 FROM dual
  UNION ALL
  SELECT 'J-50333333-3', 'Sabores del Centro de Coro C.A.',
         '01080333440000503333', 'Restaurante',
         'MS-FA-2026-0333', 42, 3007, 3008 FROM dual
  UNION ALL
  SELECT 'J-50444444-4', 'Café Andino Plaza de Mérida C.A.',
         '01050444550000504444', 'Cafetería',
         'MS-ME-2026-0444', 32, 3008, 3009 FROM dual
  UNION ALL
  SELECT 'J-50555555-5', 'Galería y Café Altamira S.R.L.',
         '01140123450000505555', 'Cafetería y cultura',
         'MS-MI-2026-0555', 36, 3009, 3010 FROM dual
  UNION ALL
  SELECT 'J-50666666-6', 'Dulcería Tradición Valenciana C.A.',
         '01090123450000506666', 'Dulcería',
         'MS-CA-2026-0666', 24, 3010, 3011 FROM dual
) semilla
ON (destino.rif_comercio = semilla.rif_comercio)
WHEN NOT MATCHED THEN
  INSERT (
    rif_comercio, razon_social, cuenta_bancaria, categoria_comercial,
    permiso_sanitario, aforo, id_objeto_reservable, id_validador
  )
  VALUES (
    semilla.rif_comercio, semilla.razon_social, semilla.cuenta_bancaria,
    semilla.categoria_comercial, semilla.permiso_sanitario, semilla.aforo,
    semilla.id_objeto_reservable, semilla.id_validador
  );

MERGE INTO comercio_horario_comercial destino
USING (
  SELECT 'J-50111111-1' rif_comercio, '07:00' hora_apertura, '20:00' hora_cierre FROM dual
  UNION ALL SELECT 'J-50222222-2', '08:00', '19:00' FROM dual
  UNION ALL SELECT 'J-50333333-3', '08:00', '18:30' FROM dual
  UNION ALL SELECT 'J-50444444-4', '07:30', '20:30' FROM dual
  UNION ALL SELECT 'J-50555555-5', '07:00', '21:00' FROM dual
  UNION ALL SELECT 'J-50666666-6', '08:00', '20:00' FROM dual
) semilla
ON (
  destino.rif_comercio = semilla.rif_comercio
  AND destino.hora_apertura = semilla.hora_apertura
  AND destino.hora_cierre = semilla.hora_cierre
)
WHEN NOT MATCHED THEN
  INSERT (rif_comercio, hora_apertura, hora_cierre)
  VALUES (semilla.rif_comercio, semilla.hora_apertura, semilla.hora_cierre);

MERGE INTO opera_cerca destino
USING (
  SELECT 'J-50111111-1' rif_comercio, 'Distrito Capital' nombre_estado,
         'Libertador' nombre_municipio, 'Catedral' nombre_parroquia,
         'Plaza Bolívar de Caracas' nombre_hito FROM dual
  UNION ALL
  SELECT 'J-50111111-1', 'Distrito Capital', 'Libertador', 'Catedral',
         'Catedral de Caracas' FROM dual
  UNION ALL
  SELECT 'J-50222222-2', 'Miranda', 'Sucre', 'Petare',
         'Casco histórico de Petare' FROM dual
  UNION ALL
  SELECT 'J-50333333-3', 'Falcón', 'Miranda', 'San Antonio',
         'Casco histórico de Coro' FROM dual
  UNION ALL
  SELECT 'J-50444444-4', 'Mérida', 'Libertador', 'Sagrario',
         'Plaza Bolívar de Mérida' FROM dual
  UNION ALL
  SELECT 'J-50555555-5', 'Miranda', 'Chacao', 'Chacao',
         'Plaza Francia de Altamira' FROM dual
  UNION ALL
  SELECT 'J-50666666-6', 'Carabobo', 'Valencia', 'Catedral',
         'Plaza Bolívar de Valencia' FROM dual
) semilla
ON (
  destino.rif_comercio = semilla.rif_comercio
  AND destino.nombre_estado = semilla.nombre_estado
  AND destino.nombre_municipio = semilla.nombre_municipio
  AND destino.nombre_parroquia = semilla.nombre_parroquia
  AND destino.nombre_hito = semilla.nombre_hito
)
WHEN NOT MATCHED THEN
  INSERT (
    rif_comercio, nombre_estado, nombre_municipio,
    nombre_parroquia, nombre_hito
  )
  VALUES (
    semilla.rif_comercio, semilla.nombre_estado, semilla.nombre_municipio,
    semilla.nombre_parroquia, semilla.nombre_hito
  );

MERGE INTO visitante destino
USING (
  SELECT 'cédula' tipo_documento, 'V-33221100' numero_documento,
         'Daniela Isabel' nombres, 'Mora Salcedo' apellidos,
         'Venezuela' pais_origen, 'Español' idioma_nativo,
         CAST(NULL AS VARCHAR2(5)) grupo_sanguineo,
         CAST(NULL AS VARCHAR2(25)) telefono_emergencia
    FROM dual
  UNION ALL
  SELECT 'pasaporte', 'P-91345678', 'Émile Laurent', 'Moreau',
         'Francia', 'Francés', 'A+', '+33-6-23456789' FROM dual
  UNION ALL
  SELECT 'cédula', 'V-67123456', 'Andrés Felipe', 'Quintero León',
         'Colombia', 'Español', 'B+', '+57-301-555-7788' FROM dual
) semilla
ON (
  destino.tipo_documento = semilla.tipo_documento
  AND destino.numero_documento = semilla.numero_documento
)
WHEN NOT MATCHED THEN
  INSERT (
    tipo_documento, numero_documento, nombres, apellidos, pais_origen,
    idioma_nativo, grupo_sanguineo, telefono_emergencia
  )
  VALUES (
    semilla.tipo_documento, semilla.numero_documento, semilla.nombres,
    semilla.apellidos, semilla.pais_origen, semilla.idioma_nativo,
    semilla.grupo_sanguineo, semilla.telefono_emergencia
  );

MERGE INTO visitante_accesibilidad destino
USING (
  SELECT 'cédula' tipo_documento, 'V-28456123' numero_documento,
         'Asientos de descanso' accesibilidad FROM dual
  UNION ALL
  SELECT 'cédula', 'V-19876543', 'Ruta sin escaleras' FROM dual
  UNION ALL
  SELECT 'cédula', 'V-33221100', 'Acompañamiento durante el recorrido' FROM dual
  UNION ALL
  SELECT 'pasaporte', 'P-91345678', 'Información en francés' FROM dual
  UNION ALL
  SELECT 'cédula', 'V-67123456', 'Señalización en braille' FROM dual
) semilla
ON (
  destino.tipo_documento = semilla.tipo_documento
  AND destino.numero_documento = semilla.numero_documento
  AND destino.accesibilidad = semilla.accesibilidad
)
WHEN NOT MATCHED THEN
  INSERT (tipo_documento, numero_documento, accesibilidad)
  VALUES (
    semilla.tipo_documento, semilla.numero_documento,
    semilla.accesibilidad
  );

-- Guías adicionales con idiomas y adscripción a rutas existentes.
MERGE INTO guia_o_baquiano destino
USING (
  SELECT 'G-0401' codigo_licencia, 'RTN-07101' rtn, 4 anios_trayectoria,
         11.50 tarifa_horaria, 'Distrito Capital' zona_asignada,
         'MINTUR-ACRED-2025-0401' acreditacion_oficial
    FROM dual
  UNION ALL
  SELECT 'G-0402', 'RTN-07102', 9, 15.00, 'Miranda',
         'MINTUR-ACRED-2025-0402' FROM dual
  UNION ALL
  SELECT 'G-0403', 'RTN-07103', 6, 13.25, 'Falcón',
         'MINTUR-ACRED-2025-0403' FROM dual
  UNION ALL
  SELECT 'G-0404', 'RTN-07104', 11, 16.00, 'Mérida',
         'MINTUR-ACRED-2025-0404' FROM dual
  UNION ALL
  SELECT 'G-0405', 'RTN-07105', 7, 12.50, 'Carabobo',
         'MINTUR-ACRED-2025-0405' FROM dual
) semilla
ON (
  destino.codigo_licencia = semilla.codigo_licencia
  AND destino.rtn = semilla.rtn
)
WHEN NOT MATCHED THEN
  INSERT (
    codigo_licencia, rtn, anios_trayectoria, tarifa_horaria,
    zona_asignada, acreditacion_oficial
  )
  VALUES (
    semilla.codigo_licencia, semilla.rtn, semilla.anios_trayectoria,
    semilla.tarifa_horaria, semilla.zona_asignada,
    semilla.acreditacion_oficial
  );

MERGE INTO guia_especialidad destino
USING (
  SELECT 'G-0401' codigo_licencia, 'RTN-07101' rtn,
         'Historia urbana' especialidad FROM dual
  UNION ALL
  SELECT 'G-0402', 'RTN-07102', 'Patrimonio comunitario' FROM dual
  UNION ALL
  SELECT 'G-0403', 'RTN-07103', 'Ecoturismo costero' FROM dual
  UNION ALL
  SELECT 'G-0404', 'RTN-07104', 'Senderismo andino' FROM dual
  UNION ALL
  SELECT 'G-0405', 'RTN-07105', 'Historia regional' FROM dual
) semilla
ON (
  destino.codigo_licencia = semilla.codigo_licencia
  AND destino.rtn = semilla.rtn
  AND destino.especialidad = semilla.especialidad
)
WHEN NOT MATCHED THEN
  INSERT (codigo_licencia, rtn, especialidad)
  VALUES (
    semilla.codigo_licencia, semilla.rtn, semilla.especialidad
  );

MERGE INTO guia_idioma destino
USING (
  SELECT 'G-0401' codigo_licencia, 'RTN-07101' rtn, 'Español' idioma FROM dual
  UNION ALL
  SELECT 'G-0402', 'RTN-07102', 'Español' FROM dual
  UNION ALL
  SELECT 'G-0403', 'RTN-07103', 'Español' FROM dual
  UNION ALL
  SELECT 'G-0404', 'RTN-07104', 'Español' FROM dual
  UNION ALL
  SELECT 'G-0405', 'RTN-07105', 'Español' FROM dual
) semilla
ON (
  destino.codigo_licencia = semilla.codigo_licencia
  AND destino.rtn = semilla.rtn
  AND destino.idioma = semilla.idioma
)
WHEN NOT MATCHED THEN
  INSERT (codigo_licencia, rtn, idioma)
  VALUES (semilla.codigo_licencia, semilla.rtn, semilla.idioma);

MERGE INTO acompana destino
USING (
  SELECT 'Distrito Capital' nombre_estado, 'Libertador' nombre_municipio,
         'Casco Histórico' nombre_ruta, 'G-0401' codigo_licencia,
         'RTN-07101' rtn FROM dual
  UNION ALL
  SELECT 'Miranda', 'Sucre', 'Memoria Colonial de Petare', 'G-0402',
         'RTN-07102' FROM dual
  UNION ALL
  SELECT 'Falcón', 'Miranda', 'Patrimonio y Médanos de Coro', 'G-0403',
         'RTN-07103' FROM dual
  UNION ALL
  SELECT 'Mérida', 'Libertador', 'Cumbre y Casco Merideño', 'G-0404',
         'RTN-07104' FROM dual
  UNION ALL
  SELECT 'Carabobo', 'Valencia', 'Ruta Histórica de Valencia', 'G-0405',
         'RTN-07105' FROM dual
) semilla
ON (
  destino.nombre_estado = semilla.nombre_estado
  AND destino.nombre_municipio = semilla.nombre_municipio
  AND destino.nombre_ruta = semilla.nombre_ruta
  AND destino.codigo_licencia = semilla.codigo_licencia
  AND destino.rtn = semilla.rtn
)
WHEN NOT MATCHED THEN
  INSERT (
    nombre_estado, nombre_municipio, nombre_ruta, codigo_licencia, rtn
  )
  VALUES (
    semilla.nombre_estado, semilla.nombre_municipio, semilla.nombre_ruta,
    semilla.codigo_licencia, semilla.rtn
  );

-- Cinco instituciones con un funcionario de enlace adicional cada una.
MERGE INTO institucion destino
USING (
  SELECT 'G-20011111-4' rif_institucion,
         'Corporación Turística del Estado Miranda' denominacion_oficial,
         'Decreto Estadal Nro. 031-2022' decreto_adscripcion,
         'Estadal' nivel_territorial_competencia,
         'María Gabriela Salcedo' nombre_funcionario_enlace FROM dual
  UNION ALL
  SELECT 'G-20012222-5', 'Instituto Municipal de Turismo de Chacao',
         'Ordenanza Municipal Nro. 012-2020', 'Municipal',
         'José Antonio Paredes' FROM dual
  UNION ALL
  SELECT 'G-20013333-6', 'Fundación de Turismo y Patrimonio de Coro',
         'Decreto Estadal Nro. 055-2021', 'Estadal',
         'Rosa Elena Falcón' FROM dual
  UNION ALL
  SELECT 'G-20014444-7', 'Corporación de Turismo de Mérida',
         'Decreto Estadal Nro. 019-2023', 'Estadal',
         'Miguel Ángel Zambrano' FROM dual
  UNION ALL
  SELECT 'G-20015555-8', 'Instituto de Cultura y Turismo de Valencia',
         'Ordenanza Municipal Nro. 008-2022', 'Municipal',
         'Lucía Fernanda Acosta' FROM dual
) semilla
ON (destino.rif_institucion = semilla.rif_institucion)
WHEN NOT MATCHED THEN
  INSERT (
    rif_institucion, denominacion_oficial, decreto_adscripcion,
    nivel_territorial_competencia, nombre_funcionario_enlace
  )
  VALUES (
    semilla.rif_institucion, semilla.denominacion_oficial,
    semilla.decreto_adscripcion, semilla.nivel_territorial_competencia,
    semilla.nombre_funcionario_enlace
  );

MERGE INTO funcionario_publico destino
USING (
  SELECT 'G-20011111-4' rif_institucion,
         'María Gabriela Salcedo' nombre_funcionario,
         CAST(NULL AS NUMBER(10)) id_reportante FROM dual
  UNION ALL
  SELECT 'G-20012222-5', 'José Antonio Paredes', CAST(NULL AS NUMBER(10)) FROM dual
  UNION ALL
  SELECT 'G-20013333-6', 'Rosa Elena Falcón', CAST(NULL AS NUMBER(10)) FROM dual
  UNION ALL
  SELECT 'G-20014444-7', 'Miguel Ángel Zambrano', CAST(NULL AS NUMBER(10)) FROM dual
  UNION ALL
  SELECT 'G-20015555-8', 'Lucía Fernanda Acosta', CAST(NULL AS NUMBER(10)) FROM dual
) semilla
ON (
  destino.rif_institucion = semilla.rif_institucion
  AND destino.nombre_funcionario = semilla.nombre_funcionario
)
WHEN NOT MATCHED THEN
  INSERT (rif_institucion, nombre_funcionario, id_reportante)
  VALUES (
    semilla.rif_institucion, semilla.nombre_funcionario,
    semilla.id_reportante
  );

-- Siete experiencias vigentes con guía adscrito y comercio cercano a un hito
-- que compone la ruta correspondiente.
MERGE INTO experiencia_promocional destino
USING (
  SELECT 'Desayuno colonial en Caracas' titulo, DATE '2026-12-08' fecha_activacion,
         DATE '2026-12-31' fecha_vencimiento, 12 porcentaje_descuento,
         16 cupo_maximo, 'CARACAS12' codigo_promocional, 28 precio_total,
         'Desayuno local y recorrido por la Plaza Bolívar y el casco histórico.' descripcion,
         'J-50111111-1' rif_comercio, 'Distrito Capital' nombre_estado,
         'Libertador' nombre_municipio, 'Casco Histórico' nombre_ruta,
         'G-0401' codigo_licencia, 'RTN-07101' rtn FROM dual
  UNION ALL
  SELECT 'Sabores y memoria de Petare', DATE '2026-12-08', DATE '2026-12-31',
         15, 12, 'PETARE15', 35,
         'Degustación de cocina local junto al casco histórico de Petare.',
         'J-50222222-2', 'Miranda', 'Sucre', 'Memoria Colonial de Petare',
         'G-0402', 'RTN-07102' FROM dual
  UNION ALL
  SELECT 'Café y arte en Altamira', DATE '2026-12-08', DATE '2026-12-31',
         10, 14, 'ALTAMIRA10', 24,
         'Paseo urbano con parada cultural en la Plaza Francia de Altamira.',
         'J-50555555-5', 'Miranda', 'Chacao', 'Paseo Urbano Altamira',
         'G-0231', 'RTN-04512' FROM dual
  UNION ALL
  SELECT 'Coro histórico y médanos', DATE '2026-12-08', DATE '2026-12-31',
         18, 10, 'CORO18', 48,
         'Visita guiada por el centro histórico y los paisajes de Coro.',
         'J-50333333-3', 'Falcón', 'Miranda', 'Patrimonio y Médanos de Coro',
         'G-0403', 'RTN-07103' FROM dual
  UNION ALL
  SELECT 'Tardes andinas en Mérida', DATE '2026-12-08', DATE '2026-12-31',
         10, 18, 'MERIDA10', 32,
         'Recorrido por el casco merideño con parada en la Plaza Bolívar.',
         'J-50444444-4', 'Mérida', 'Libertador', 'Cumbre y Casco Merideño',
         'G-0404', 'RTN-07104' FROM dual
  UNION ALL
  SELECT 'Valencia histórica y dulcería', DATE '2026-12-08', DATE '2026-12-31',
         12, 12, 'VALENCIA12', 30,
         'Paseo patrimonial por Valencia con degustación de dulces tradicionales.',
         'J-50666666-6', 'Carabobo', 'Valencia', 'Ruta Histórica de Valencia',
         'G-0405', 'RTN-07105' FROM dual
  UNION ALL
  SELECT 'Circuito religioso con café', DATE '2026-12-08', DATE '2026-12-31',
         8, 20, 'RELIGIOSO08', 26,
         'Recorrido por templos del centro de Caracas con pausa para café.',
         'J-50111111-1', 'Distrito Capital', 'Libertador',
         'Circuito Religioso de Caracas', 'G-0231', 'RTN-04512' FROM dual
) semilla
ON (
  destino.titulo = semilla.titulo
  AND destino.fecha_activacion = semilla.fecha_activacion
)
WHEN NOT MATCHED THEN
  INSERT (
    titulo, fecha_activacion, fecha_vencimiento, porcentaje_descuento,
    cupo_maximo, codigo_promocional, precio_total, descripcion,
    rif_comercio, nombre_estado, nombre_municipio, nombre_ruta,
    codigo_licencia, rtn
  )
  VALUES (
    semilla.titulo, semilla.fecha_activacion, semilla.fecha_vencimiento,
    semilla.porcentaje_descuento, semilla.cupo_maximo,
    semilla.codigo_promocional, semilla.precio_total, semilla.descripcion,
    semilla.rif_comercio, semilla.nombre_estado, semilla.nombre_municipio,
    semilla.nombre_ruta, semilla.codigo_licencia, semilla.rtn
  );

MERGE INTO incluye destino
USING (
  SELECT 'Desayuno colonial en Caracas' titulo, DATE '2026-12-08' fecha_activacion,
         3005 id_objeto_reservable FROM dual
  UNION ALL
  SELECT 'Sabores y memoria de Petare', DATE '2026-12-08', 3006 FROM dual
  UNION ALL
  SELECT 'Café y arte en Altamira', DATE '2026-12-08', 3009 FROM dual
  UNION ALL
  SELECT 'Coro histórico y médanos', DATE '2026-12-08', 3007 FROM dual
  UNION ALL
  SELECT 'Tardes andinas en Mérida', DATE '2026-12-08', 3008 FROM dual
  UNION ALL
  SELECT 'Valencia histórica y dulcería', DATE '2026-12-08', 3010 FROM dual
  UNION ALL
  SELECT 'Circuito religioso con café', DATE '2026-12-08', 3005 FROM dual
) semilla
ON (
  destino.titulo = semilla.titulo
  AND destino.fecha_activacion = semilla.fecha_activacion
  AND destino.id_objeto_reservable = semilla.id_objeto_reservable
)
WHEN NOT MATCHED THEN
  INSERT (titulo, fecha_activacion, id_objeto_reservable)
  VALUES (
    semilla.titulo, semilla.fecha_activacion, semilla.id_objeto_reservable
  );

-- Cinco credenciales adicionales con horario compatible con cada comercio.
MERGE INTO credencial_digital destino
USING (
  SELECT 'RV-83A1-7PM' codigo_verificacion,
         TO_DATE('2026-12-23 10:00', 'YYYY-MM-DD HH24:MI') fecha_hora_programada,
         28.00 monto_abonado, 2 cantidad_beneficiarios, 'emitido' estado,
         3005 id_objeto_reservable, 'cédula' tipo_documento,
         'V-33221100' numero_documento, 3006 id_validador FROM dual
  UNION ALL
  SELECT 'RV-64B2-8QF', TO_DATE('2026-12-24 11:30', 'YYYY-MM-DD HH24:MI'),
         35.00, 2, 'emitido', 3006, 'pasaporte', 'P-91345678', 3007 FROM dual
  UNION ALL
  SELECT 'RV-25C3-9KL', TO_DATE('2026-12-25 13:30', 'YYYY-MM-DD HH24:MI'),
         48.00, 3, 'emitido', 3007, 'cédula', 'V-67123456', 3008 FROM dual
  UNION ALL
  SELECT 'RV-19D4-2WX', TO_DATE('2026-12-26 15:00', 'YYYY-MM-DD HH24:MI'),
         32.00, 2, 'emitido', 3008, 'cédula', 'V-28456123', 3009 FROM dual
  UNION ALL
  SELECT 'RV-70E5-3AJ', TO_DATE('2026-12-27 16:00', 'YYYY-MM-DD HH24:MI'),
         30.00, 2, 'emitido', 3010, 'cédula', 'V-19876543', 3011 FROM dual
) semilla
ON (destino.codigo_verificacion = semilla.codigo_verificacion)
WHEN NOT MATCHED THEN
  INSERT (
    codigo_verificacion, fecha_hora_programada, monto_abonado,
    cantidad_beneficiarios, estado, id_objeto_reservable,
    tipo_documento, numero_documento, id_validador
  )
  VALUES (
    semilla.codigo_verificacion, semilla.fecha_hora_programada,
    semilla.monto_abonado, semilla.cantidad_beneficiarios, semilla.estado,
    semilla.id_objeto_reservable, semilla.tipo_documento,
    semilla.numero_documento, semilla.id_validador
  );

COMMIT;

SELECT 'experiencia_promocional' entidad, COUNT(*) filas FROM experiencia_promocional
UNION ALL SELECT 'incluye', COUNT(*) FROM incluye
UNION ALL SELECT 'credencial_digital', COUNT(*) FROM credencial_digital
UNION ALL SELECT 'guia_o_baquiano', COUNT(*) FROM guia_o_baquiano
UNION ALL SELECT 'institucion', COUNT(*) FROM institucion
UNION ALL SELECT 'opera_cerca', COUNT(*) FROM opera_cerca
UNION ALL SELECT 'visitante_accesibilidad', COUNT(*) FROM visitante_accesibilidad
UNION ALL SELECT 'comercio_o_aliado', COUNT(*) FROM comercio_o_aliado
UNION ALL SELECT 'comercio_horario_comercial', COUNT(*) FROM comercio_horario_comercial
UNION ALL SELECT 'funcionario_publico', COUNT(*) FROM funcionario_publico
UNION ALL SELECT 'objeto_reservable', COUNT(*) FROM objeto_reservable;
