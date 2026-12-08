-- Datos adicionales de demostracion para listados del Bloque 3.
-- Ejecutar despues de 05_alonso_datos.sql; el script es repetible.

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
