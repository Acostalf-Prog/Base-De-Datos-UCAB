-- =====================================================================
-- RutasVenezuela · Segunda Entrega · Sistemas de Bases de Datos (UCAB)
-- Script 05 · Carga de datos de prueba del Bloque 3 (Actores y Economía Local)
-- Autoría: Alonso Enrique Acosta Vera--
-- =====================================================================

SET DEFINE OFF
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE

-- ---------- 1. Categorías (claves sustitutas propias del Bloque 3) ----------
INSERT INTO objeto_reservable (id_objeto_reservable) VALUES (3001);
INSERT INTO objeto_reservable (id_objeto_reservable) VALUES (3002);
INSERT INTO objeto_reservable (id_objeto_reservable) VALUES (3003);
INSERT INTO objeto_reservable (id_objeto_reservable) VALUES (3004);

INSERT INTO validador (id_validador) VALUES (3001);
INSERT INTO validador (id_validador) VALUES (3002);
INSERT INTO validador (id_validador) VALUES (3003);
INSERT INTO validador (id_validador) VALUES (3004);
INSERT INTO validador (id_validador) VALUES (3005);

INSERT INTO reportante (id_reportante) VALUES (3001);
INSERT INTO reportante (id_reportante) VALUES (3002);
INSERT INTO reportante (id_reportante) VALUES (3003);
INSERT INTO reportante (id_reportante) VALUES (3004);
INSERT INTO reportante (id_reportante) VALUES (3005);
INSERT INTO reportante (id_reportante) VALUES (3006);
INSERT INTO reportante (id_reportante) VALUES (3007);
INSERT INTO reportante (id_reportante) VALUES (3008);
INSERT INTO reportante (id_reportante) VALUES (3009);

-- ---------- 2. Instituciones y Funcionarios Públicos (transacción única por FK diferible) ----------
INSERT INTO institucion (
  rif_institucion, denominacion_oficial, decreto_adscripcion,
  nivel_territorial_competencia, nombre_funcionario_enlace
) VALUES (
  'G-20001234-1', 'Instituto del Patrimonio Cultural',
  'Decreto Nro. 1.425 · Gaceta Oficial 36.025', 'Nacional', 'Carlos Eduardo Mendoza'
);

INSERT INTO institucion (
  rif_institucion, denominacion_oficial, decreto_adscripcion,
  nivel_territorial_competencia, nombre_funcionario_enlace
) VALUES (
  'G-20005678-2', 'Fundación Patrimonio de Mérida',
  'Decreto Estadal Nro. 042-2019', 'Estadal', 'Andrea Valentina Rojas'
);

INSERT INTO institucion (
  rif_institucion, denominacion_oficial, decreto_adscripcion,
  nivel_territorial_competencia, nombre_funcionario_enlace
) VALUES (
  'G-20009012-3', 'Corporación de Turismo del Distrito Capital',
  'Ordenanza Municipal Nro. 018-2021', 'Municipal', 'Luis Enrique Briceño'
);

INSERT INTO funcionario_publico (rif_institucion, nombre_funcionario, id_reportante)
VALUES ('G-20001234-1', 'Carlos Eduardo Mendoza', 3001);

INSERT INTO funcionario_publico (rif_institucion, nombre_funcionario, id_reportante)
VALUES ('G-20001234-1', 'Mariana Sofía Delgado', 3002);

INSERT INTO funcionario_publico (rif_institucion, nombre_funcionario, id_reportante)
VALUES ('G-20005678-2', 'Andrea Valentina Rojas', 3003);

INSERT INTO funcionario_publico (rif_institucion, nombre_funcionario, id_reportante)
VALUES ('G-20009012-3', 'Luis Enrique Briceño', 3004);

-- Confirmamos la transacción para validar fk_inst_func_enlace (DEFERRABLE INITIALLY DEFERRED)
COMMIT;

-- ---------- 3. Comercios o Aliados, Horarios y Cercanía a Hitos ----------
INSERT INTO comercio_o_aliado (
  rif_comercio, razon_social, cuenta_bancaria, categoria_comercial,
  permiso_sanitario, aforo, id_objeto_reservable, id_validador
) VALUES (
  'J-30112233-4', 'Café Colonial Plaza Bolívar C.A.',
  '01020111220000112233', 'Restaurante', 'MS-DC-2025-0891', 45, 3001, 3001
);

INSERT INTO comercio_o_aliado (
  rif_comercio, razon_social, cuenta_bancaria, categoria_comercial,
  permiso_sanitario, aforo, id_objeto_reservable, id_validador
) VALUES (
  'J-30445566-7', 'Arepera El Capitolio Gourmet S.R.L.',
  '01340222330000445566', 'Restaurante', 'MS-DC-2025-1042', 60, 3002, 3002
);

INSERT INTO comercio_o_aliado (
  rif_comercio, razon_social, cuenta_bancaria, categoria_comercial,
  permiso_sanitario, aforo, id_objeto_reservable, id_validador
) VALUES (
  'J-30778899-0', 'Cacao y Tradición Caracas C.A.',
  '01080333440000778899', 'Chocolatería y Degustación', 'MS-DC-2026-0115', 25, 3003, 3003
);

INSERT INTO comercio_o_aliado (
  rif_comercio, razon_social, cuenta_bancaria, categoria_comercial,
  permiso_sanitario, aforo, id_objeto_reservable, id_validador
) VALUES (
  'J-40123456-8', 'Posada y Servicios Sierra Nevada C.A.',
  '01050444550000123456', 'Alojamiento y Alquiler de Equipos', 'MS-MR-2025-0334', 35, 3004, 3004
);

-- Horarios comerciales (HH24:MI, apertura < cierre)
INSERT INTO comercio_horario_comercial VALUES ('J-30112233-4', '07:30', '19:00');
INSERT INTO comercio_horario_comercial VALUES ('J-30445566-7', '07:00', '21:00');
INSERT INTO comercio_horario_comercial VALUES ('J-30778899-0', '09:00', '18:30');
INSERT INTO comercio_horario_comercial VALUES ('J-40123456-8', '06:30', '22:00');

-- Opera cerca de hitos (deben existir en Bloque 1; se insertan condicionalmente si ya existen)
BEGIN
  INSERT INTO opera_cerca (
    rif_comercio,
    nombre_estado,
    nombre_municipio,
    nombre_parroquia,
    nombre_hito
  ) VALUES (
    'J-30112233-4',
    'Distrito Capital',
    'Libertador',
    'Catedral',
    'Plaza Bolívar de Caracas'
  );

  INSERT INTO opera_cerca (
    rif_comercio,
    nombre_estado,
    nombre_municipio,
    nombre_parroquia,
    nombre_hito
  ) VALUES (
    'J-30445566-7',
    'Distrito Capital',
    'Libertador',
    'Catedral',
    'Plaza Bolívar de Caracas'
  );

  INSERT INTO opera_cerca (
    rif_comercio,
    nombre_estado,
    nombre_municipio,
    nombre_parroquia,
    nombre_hito
  ) VALUES (
    'J-30778899-0',
    'Distrito Capital',
    'Libertador',
    'Catedral',
    'Casa Natal del Libertador'
  );
EXCEPTION
    WHEN OTHERS THEN NULL; -- Si el hito usa otro nombre exacto en 05_manuel, ajustar aquí
END;
/

DECLARE
  v_faltantes NUMBER;
BEGIN
  SELECT COUNT(*)
  INTO v_faltantes
  FROM opera_cerca oc
  WHERE NOT EXISTS (
    SELECT 1
    FROM hito h
    WHERE h.nombre_estado = oc.nombre_estado
      AND h.nombre_municipio = oc.nombre_municipio
      AND h.nombre_parroquia = oc.nombre_parroquia
      AND h.nombre_hito = oc.nombre_hito
  );

  IF v_faltantes > 0 THEN
    RAISE_APPLICATION_ERROR(
      -20001,
      'Existen relaciones opera_cerca sin hito correspondiente.'
    );
  END IF;
END;
/

-- ---------- 4. Visitantes y Accesibilidad ----------
INSERT INTO visitante (
  tipo_documento, numero_documento, nombres, apellidos,
  pais_origen, idioma_nativo, grupo_sanguineo, telefono_emergencia, id_reportante
) VALUES (
  'cédula', 'V-28456123', 'Valeria Alejandra', 'Pérez Gómez',
  'Venezuela', 'Español', 'O+', '+58-412-5550101', 3005
);

INSERT INTO visitante (
  tipo_documento, numero_documento, nombres, apellidos,
  pais_origen, idioma_nativo, grupo_sanguineo, telefono_emergencia, id_reportante
) VALUES (
  'cédula', 'V-19876543', 'Sebastián Ignacio', 'Rodríguez Toro',
  'Venezuela', 'Español', 'A+', '+58-414-5550202', 3006
);

INSERT INTO visitante (
  tipo_documento, numero_documento, nombres, apellidos,
  pais_origen, idioma_nativo, grupo_sanguineo, telefono_emergencia, id_reportante
) VALUES (
  'pasaporte', 'P-89451230', 'Claire Marie', 'Laurent',
  'Francia', 'Francés', 'B-', '+33-6-12345678', 3007
);

INSERT INTO visitante_accesibilidad VALUES ('cédula', 'V-28456123', 'Movilidad reducida');
INSERT INTO visitante_accesibilidad VALUES ('cédula', 'V-28456123', 'Rampa de acceso');
INSERT INTO visitante_accesibilidad VALUES ('pasaporte', 'P-89451230', 'Señalización auditiva');

-- ---------- 5. Guías o Baquianos, Especialidades e Idiomas ----------
INSERT INTO guia_o_baquiano (
  codigo_licencia, rtn, anios_trayectoria, tarifa_horaria,
  zona_asignada, acreditacion_oficial, id_reportante, id_validador
) VALUES (
  'G-0231', 'RTN-04512', 8, 12.00,
  'Distrito Capital', 'MINTUR-ACRED-2022-0231', 3008, 3005
);

INSERT INTO guia_o_baquiano (
  codigo_licencia, rtn, anios_trayectoria, tarifa_horaria,
  zona_asignada, acreditacion_oficial, id_reportante, id_validador
) VALUES (
  'G-0145', 'RTN-03877', 5, 10.00,
  'Distrito Capital', 'MINTUR-ACRED-2023-0145', 3009, NULL
);

INSERT INTO guia_especialidad VALUES ('G-0231', 'RTN-04512', 'Historia colonial');
INSERT INTO guia_especialidad VALUES ('G-0231', 'RTN-04512', 'Arquitectura patrimonial');
INSERT INTO guia_especialidad VALUES ('G-0145', 'RTN-03877', 'Patrimonio y gastronomía');

INSERT INTO guia_idioma VALUES ('G-0231', 'RTN-04512', 'Español');
INSERT INTO guia_idioma VALUES ('G-0231', 'RTN-04512', 'Inglés');
INSERT INTO guia_idioma VALUES ('G-0145', 'RTN-03877', 'Español');
INSERT INTO guia_idioma VALUES ('G-0145', 'RTN-03877', 'Francés');

-- ---------- 6. Experiencias Promocionales, Incluye y Credenciales Digitales ----------
-- Nota: Si la ruta 'Casco Histórico' y la adscripción en ACOMPANA existen en Bloque 2,
-- este bloque inserta las experiencias promocionales y sus objetos incluidos.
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
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('Aviso carga experiencia_promocional: ' || SQLERRM);
END;
/

-- Credenciales digitales sobre comercios (validables dentro de su horario comercial)
INSERT INTO credencial_digital (
  codigo_verificacion, fecha_hora_programada, monto_abonado,
  cantidad_beneficiarios, estado, id_objeto_reservable,
  tipo_documento, numero_documento, id_validador
) VALUES (
  'RV-48K2-9QX',
  TO_DATE('2026-12-20 10:00', 'YYYY-MM-DD HH24:MI'),
  45.00, 3, 'emitido', 3001,
  'cédula', 'V-28456123', 3001
);

INSERT INTO credencial_digital (
  codigo_verificacion, fecha_hora_programada, monto_abonado,
  cantidad_beneficiarios, estado, id_objeto_reservable,
  tipo_documento, numero_documento, id_validador
) VALUES (
  'RV-77M4-2LP',
  TO_DATE('2026-12-21 14:30', 'YYYY-MM-DD HH24:MI'),
  30.00, 2, 'emitido', 3003,
  'pasaporte', 'P-89451230', 3005
);

COMMIT;
