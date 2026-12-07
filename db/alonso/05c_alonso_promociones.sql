SET DEFINE OFF
WHENEVER SQLERROR EXIT SQL.SQLCODE

-- Ejecutar después de 05_alonso_datos.sql y 05_pablo_datos.sql.
BEGIN
  INSERT INTO experiencia_promocional (
    titulo,
    fecha_activacion,
    fecha_vencimiento,
    porcentaje_descuento,
    cupo_maximo,
    codigo_promocional,
    precio_total,
    descripcion,
    rif_comercio,
    nombre_estado,
    nombre_municipio,
    nombre_ruta,
    codigo_licencia,
    rtn
  ) VALUES (
    'Cata de cacao y recorrido colonial',
    DATE '2026-12-01',
    DATE '2026-12-31',
    10.00,
    12,
    'CACAO10',
    30.00,
    'Degustación artesanal de cacao venezolano con visita guiada por el casco histórico.',
    'J-30778899-0',
    'Distrito Capital',
    'Libertador',
    'Casco Histórico',
    'G-0231',
    'RTN-04512'
  );

  INSERT INTO incluye (
    titulo,
    fecha_activacion,
    id_objeto_reservable
  ) VALUES (
    'Cata de cacao y recorrido colonial',
    DATE '2026-12-01',
    3003
  );
END;
/

COMMIT;