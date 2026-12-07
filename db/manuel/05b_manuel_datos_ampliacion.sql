-- =====================================================================
-- RutasVenezuela · Segunda Entrega · Sistemas de Bases de Datos (UCAB)
-- Script 05b · Ampliación de datos del Bloque 1 (hitos, eventos, anclajes de RA,
--              evaluaciones y custodias)
-- Autoría: Manuel Enrique De Ponte
--
-- Ejecutar DESPUÉS de manuel/05_manuel_datos.sql y de alonso/05_alonso_datos.sql
-- (necesita los visitantes y las instituciones del Bloque 3) y ANTES de
-- pablo/05_pablo_datos.sql.
--
-- Contenido (valores acumulados al ejecutar 05 + 05b):
--   * 22 hitos nuevos             -> 40 hitos en total (15 estados/dependencias)
--   * 21 eventos nuevos           -> 37 eventos en total
--   * 10 anclajes de RA nuevos    -> 19 anclajes en total
--   * 42 evaluaciones             -> al menos una por hito (3 visitantes del Bloque 3)
--   * 28 custodias                -> instituciones del Bloque 3 (nacional, estadal, municipal)
--   * 25 puntos de ruta y 3 elementos afectables asignados a hitos (exigidos por pablo/05_pablo_datos.sql)
--
-- Los hitos se registran con PKG_HITO.REGISTRAR, de modo que se aplican las reglas
-- RR-02 y RR-33 igual que en la aplicación. Las coordenadas, horarios y reseñas son
-- datos de prueba ilustrativos; no sustituyen fuentes oficiales.
-- =====================================================================
SET DEFINE OFF
SET SERVEROUTPUT ON

-- ---------- 1. Hitos nuevos ----------
BEGIN
  pkg_hito.registrar('Distrito Capital', 'Libertador', 'Santa Teresa', 'Basílica de Santa Teresa', 10.502500, -66.906000, 920, 'disponible', 0, 'Iglesia o catedral|Cultura y tradición', '07:00-12:00|15:00-18:00');
  pkg_hito.registrar('Distrito Capital', 'Libertador', 'San Bernardino', 'Quinta de Anauco', 10.516300, -66.900000, 950, 'disponible', 0, 'Museo|Arquitectura patrimonial', '09:00-16:00');
  pkg_hito.registrar('Miranda', 'Sucre', 'Petare', 'Casco histórico de Petare', 10.477000, -66.809300, 870, 'disponible', 1, 'Casco histórico|Cultura y tradición', NULL);
  pkg_hito.registrar('Falcón', 'Miranda', 'San Antonio', 'Casco histórico de Coro', 11.404700, -69.673500, 16, 'disponible', 1, 'Casco histórico|Arquitectura patrimonial', NULL);
  pkg_hito.registrar('Falcón', 'Miranda', 'San Antonio', 'Parque Nacional Los Médanos de Coro', 11.433300, -69.683300, 8, 'disponible', 0, 'Parque|Turismo de naturaleza', '08:00-17:00');
  pkg_hito.registrar('Falcón', 'Silva', 'Tucacas', 'Parque Nacional Morrocoy', 10.870000, -68.250000, 2, 'disponible', 0, 'Parque|Turismo de naturaleza', '08:00-17:00');
  pkg_hito.registrar('Monagas', 'Caripe', 'El Guácharo', 'Cueva del Guácharo', 10.170700, -63.551700, 1000, 'disponible', 0, 'Parque|Turismo de naturaleza', '08:00-16:00');
  pkg_hito.registrar('Bolívar', 'Gran Sabana', 'Capital Gran Sabana', 'Salto Ángel', 5.968600, -62.536200, 350, 'disponible', 0, 'Parque|Turismo de naturaleza', '08:00-17:00');
  pkg_hito.registrar('Mérida', 'Libertador', 'Sagrario', 'Plaza Bolívar de Mérida', 8.589700, -71.156200, 1640, 'disponible', 1, 'Plaza|Casco histórico', NULL);
  pkg_hito.registrar('Mérida', 'Libertador', 'Milla', 'Parque Los Chorros de Milla', 8.610500, -71.165000, 1700, 'disponible', 0, 'Parque|Turismo de naturaleza', '08:00-18:00');
  pkg_hito.registrar('Mérida', 'Campo Elías', 'Jají', 'Pueblo de Jají', 8.583300, -71.366700, 1781, 'disponible', 1, 'Casco histórico|Cultura y tradición', NULL);
  pkg_hito.registrar('Sucre', 'Sucre', 'Altagracia', 'Castillo de San Antonio de la Eminencia', 10.463600, -64.186100, 40, 'en restauración', 0, 'Fortaleza o castillo|Monumento histórico', '09:00-16:00');
  pkg_hito.registrar('Aragua', 'Girardot', 'Urbana Madre María de San José', 'Plaza Bolívar de Maracay', 10.246900, -67.595800, 436, 'disponible', 1, 'Plaza|Casco histórico', NULL);
  pkg_hito.registrar('Aragua', 'Girardot', 'No Urbana Choroní', 'Pueblo de Choroní', 10.495000, -67.605000, 20, 'disponible', 1, 'Casco histórico|Cultura y tradición', NULL);
  pkg_hito.registrar('Carabobo', 'Puerto Cabello', 'Bartolomé Salom', 'Castillo Libertador de Puerto Cabello', 10.480600, -68.020000, 10, 'clausurado temporalmente', 0, 'Fortaleza o castillo|Monumento histórico', '09:00-16:00');
  pkg_hito.registrar('Carabobo', 'Valencia', 'Negro Primero', 'Campo de Carabobo', 10.116700, -68.083300, 550, 'disponible', 0, 'Monumento histórico|Parque', '08:00-17:00');
  pkg_hito.registrar('Lara', 'Iribarren', 'Santa Rosa', 'Santuario de la Divina Pastora', 10.052000, -69.338000, 560, 'disponible', 0, 'Iglesia o catedral|Cultura y tradición', '06:00-12:00|15:00-19:00');
  pkg_hito.registrar('Portuguesa', 'Guanare', 'Virgen de la Coromoto', 'Basílica de Nuestra Señora de Coromoto', 9.038000, -69.740000, 185, 'disponible', 0, 'Iglesia o catedral|Cultura y tradición', '06:00-12:00|15:00-19:00');
  pkg_hito.registrar('Nueva Esparta', 'Arismendi', 'Sin parroquia', 'Catedral de La Asunción', 11.030900, -63.863300, 30, 'disponible', 0, 'Iglesia o catedral|Arquitectura patrimonial', '08:00-12:00|15:00-18:00');
  pkg_hito.registrar('Nueva Esparta', 'García', 'García', 'Basílica de Nuestra Señora del Valle', 10.990000, -63.868000, 40, 'disponible', 0, 'Iglesia o catedral|Cultura y tradición', '06:00-12:00|15:00-19:00');
  pkg_hito.registrar('Dependencias Federales', 'Archipiélago Los Roques', 'Sin parroquia', 'Parque Nacional Archipiélago Los Roques', 11.850000, -66.750000, 1, 'disponible', 0, 'Parque|Turismo de naturaleza', '08:00-17:00');
  pkg_hito.registrar('Zulia', 'Maracaibo', 'Bolívar', 'Teatro Baralt', 10.641700, -71.608600, 6, 'disponible', 0, 'Arquitectura patrimonial|Cultura y tradición', '09:00-17:00');
END;
/

-- ---------- 2. Eventos nuevos ----------
INSERT INTO evento (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, nombre_evento, fecha_inicio, fecha_fin)
  VALUES ('Distrito Capital', 'Libertador', 'Santa Teresa', 'Basílica de Santa Teresa', 'Visita al Nazareno de San Pablo', DATE '2027-03-24', DATE '2027-03-24');
INSERT INTO evento (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, nombre_evento, fecha_inicio, fecha_fin)
  VALUES ('Distrito Capital', 'Libertador', 'San Bernardino', 'Quinta de Anauco', 'Ciclo de música barroca y colonial', DATE '2027-05-14', DATE '2027-05-16');
INSERT INTO evento (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, nombre_evento, fecha_inicio, fecha_fin)
  VALUES ('Miranda', 'Sucre', 'Petare', 'Casco histórico de Petare', 'Parranda navideña de Petare', DATE '2026-12-18', DATE '2026-12-19');
INSERT INTO evento (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, nombre_evento, fecha_inicio, fecha_fin)
  VALUES ('Falcón', 'Miranda', 'San Antonio', 'Casco histórico de Coro', 'Aniversario de la fundación de Santa Ana de Coro', DATE '2027-07-26', DATE '2027-07-26');
INSERT INTO evento (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, nombre_evento, fecha_inicio, fecha_fin)
  VALUES ('Falcón', 'Miranda', 'San Antonio', 'Parque Nacional Los Médanos de Coro', 'Jornada de observación de aves', DATE '2027-02-06', DATE '2027-02-07');
INSERT INTO evento (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, nombre_evento, fecha_inicio, fecha_fin)
  VALUES ('Falcón', 'Silva', 'Tucacas', 'Parque Nacional Morrocoy', 'Jornada de limpieza de cayos', DATE '2027-03-13', DATE '2027-03-13');
INSERT INTO evento (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, nombre_evento, fecha_inicio, fecha_fin)
  VALUES ('Monagas', 'Caripe', 'El Guácharo', 'Cueva del Guácharo', 'Jornada de monitoreo de guácharos', DATE '2027-04-10', DATE '2027-04-11');
INSERT INTO evento (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, nombre_evento, fecha_inicio, fecha_fin)
  VALUES ('Bolívar', 'Gran Sabana', 'Capital Gran Sabana', 'Salto Ángel', 'Temporada de máxima caída del Salto Ángel', DATE '2027-06-01', DATE '2027-09-30');
INSERT INTO evento (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, nombre_evento, fecha_inicio, fecha_fin)
  VALUES ('Mérida', 'Libertador', 'Sagrario', 'Plaza Bolívar de Mérida', 'Feria del Sol', DATE '2027-02-05', DATE '2027-02-10');
INSERT INTO evento (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, nombre_evento, fecha_inicio, fecha_fin)
  VALUES ('Mérida', 'Libertador', 'Milla', 'Parque Los Chorros de Milla', 'Jornada de reforestación', DATE '2027-05-22', DATE '2027-05-22');
INSERT INTO evento (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, nombre_evento, fecha_inicio, fecha_fin)
  VALUES ('Mérida', 'Campo Elías', 'Jají', 'Pueblo de Jají', 'Fiestas patronales de Jají', DATE '2027-07-16', DATE '2027-07-16');
INSERT INTO evento (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, nombre_evento, fecha_inicio, fecha_fin)
  VALUES ('Sucre', 'Sucre', 'Altagracia', 'Castillo de San Antonio de la Eminencia', 'Aniversario de la ciudad de Cumaná', DATE '2027-11-04', DATE '2027-11-04');
INSERT INTO evento (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, nombre_evento, fecha_inicio, fecha_fin)
  VALUES ('Aragua', 'Girardot', 'Urbana Madre María de San José', 'Plaza Bolívar de Maracay', 'Aniversario de la ciudad de Maracay', DATE '2027-03-05', DATE '2027-03-05');
INSERT INTO evento (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, nombre_evento, fecha_inicio, fecha_fin)
  VALUES ('Aragua', 'Girardot', 'No Urbana Choroní', 'Pueblo de Choroní', 'Tambores de San Juan', DATE '2027-06-23', DATE '2027-06-24');
INSERT INTO evento (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, nombre_evento, fecha_inicio, fecha_fin)
  VALUES ('Carabobo', 'Puerto Cabello', 'Bartolomé Salom', 'Castillo Libertador de Puerto Cabello', 'Conmemoración de la toma de Puerto Cabello', DATE '2027-11-08', DATE '2027-11-08');
INSERT INTO evento (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, nombre_evento, fecha_inicio, fecha_fin)
  VALUES ('Carabobo', 'Valencia', 'Negro Primero', 'Campo de Carabobo', 'Conmemoración de la Batalla de Carabobo', DATE '2027-06-24', DATE '2027-06-24');
INSERT INTO evento (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, nombre_evento, fecha_inicio, fecha_fin)
  VALUES ('Lara', 'Iribarren', 'Santa Rosa', 'Santuario de la Divina Pastora', 'Misa campal de la Divina Pastora', DATE '2027-01-14', DATE '2027-01-14');
INSERT INTO evento (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, nombre_evento, fecha_inicio, fecha_fin)
  VALUES ('Portuguesa', 'Guanare', 'Virgen de la Coromoto', 'Basílica de Nuestra Señora de Coromoto', 'Fiestas de la Virgen de Coromoto', DATE '2027-09-08', DATE '2027-09-08');
INSERT INTO evento (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, nombre_evento, fecha_inicio, fecha_fin)
  VALUES ('Nueva Esparta', 'Arismendi', 'Sin parroquia', 'Catedral de La Asunción', 'Fiestas de la Virgen de la Asunción', DATE '2027-08-15', DATE '2027-08-15');
INSERT INTO evento (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, nombre_evento, fecha_inicio, fecha_fin)
  VALUES ('Nueva Esparta', 'García', 'García', 'Basílica de Nuestra Señora del Valle', 'Fiestas de la Virgen del Valle', DATE '2027-09-08', DATE '2027-09-08');
INSERT INTO evento (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, nombre_evento, fecha_inicio, fecha_fin)
  VALUES ('Zulia', 'Maracaibo', 'Bolívar', 'Teatro Baralt', 'Temporada de artes escénicas', DATE '2027-05-03', DATE '2027-05-30');

-- ---------- 3. Anclajes de realidad aumentada nuevos ----------
INSERT INTO anclaje_de_ra (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, latitud, longitud, altitud_sobre_suelo, azimut, inclinacion, rotacion, identificador_recurso_3d, radio_activacion_m, escala)
  VALUES ('Distrito Capital', 'Libertador', 'Santa Teresa', 'Basílica de Santa Teresa', 10.502500, -66.906000, 2.00, 120.00, 0.00, 0.00, 'recursos/ra/basilica_santa_teresa.glb', 35.00, 1.100);
INSERT INTO anclaje_de_ra (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, latitud, longitud, altitud_sobre_suelo, azimut, inclinacion, rotacion, identificador_recurso_3d, radio_activacion_m, escala)
  VALUES ('Distrito Capital', 'Libertador', 'San Bernardino', 'Quinta de Anauco', 10.516300, -66.900000, 1.50, 210.00, 0.00, 5.00, 'recursos/ra/quinta_anauco.glb', 30.00, 1.000);
INSERT INTO anclaje_de_ra (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, latitud, longitud, altitud_sobre_suelo, azimut, inclinacion, rotacion, identificador_recurso_3d, radio_activacion_m, escala)
  VALUES ('Falcón', 'Miranda', 'San Antonio', 'Casco histórico de Coro', 11.404700, -69.673500, 1.50, 0.00, 0.00, 0.00, 'recursos/ra/casco_coro.glb', 60.00, 1.000);
INSERT INTO anclaje_de_ra (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, latitud, longitud, altitud_sobre_suelo, azimut, inclinacion, rotacion, identificador_recurso_3d, radio_activacion_m, escala)
  VALUES ('Mérida', 'Libertador', 'Sagrario', 'Plaza Bolívar de Mérida', 8.589700, -71.156200, 1.50, 90.00, 0.00, 0.00, 'recursos/ra/plaza_bolivar_merida.glb', 40.00, 1.000);
INSERT INTO anclaje_de_ra (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, latitud, longitud, altitud_sobre_suelo, azimut, inclinacion, rotacion, identificador_recurso_3d, radio_activacion_m, escala)
  VALUES ('Sucre', 'Sucre', 'Altagracia', 'Castillo de San Antonio de la Eminencia', 10.463600, -64.186100, 1.50, 250.00, -5.00, 0.00, 'recursos/ra/castillo_eminencia.glb', 50.00, 1.500);
INSERT INTO anclaje_de_ra (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, latitud, longitud, altitud_sobre_suelo, azimut, inclinacion, rotacion, identificador_recurso_3d, radio_activacion_m, escala)
  VALUES ('Aragua', 'Girardot', 'Urbana Madre María de San José', 'Plaza Bolívar de Maracay', 10.246900, -67.595800, 1.50, 30.00, 0.00, 0.00, 'recursos/ra/plaza_bolivar_maracay.glb', 45.00, 1.000);
INSERT INTO anclaje_de_ra (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, latitud, longitud, altitud_sobre_suelo, azimut, inclinacion, rotacion, identificador_recurso_3d, radio_activacion_m, escala)
  VALUES ('Carabobo', 'Puerto Cabello', 'Bartolomé Salom', 'Castillo Libertador de Puerto Cabello', 10.480600, -68.020000, 1.50, 315.00, 0.00, 0.00, 'recursos/ra/castillo_libertador.glb', 50.00, 1.500);
INSERT INTO anclaje_de_ra (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, latitud, longitud, altitud_sobre_suelo, azimut, inclinacion, rotacion, identificador_recurso_3d, radio_activacion_m, escala)
  VALUES ('Carabobo', 'Valencia', 'Negro Primero', 'Campo de Carabobo', 10.116700, -68.083300, 2.00, 180.00, 0.00, 0.00, 'recursos/ra/campo_carabobo.glb', 80.00, 1.800);
INSERT INTO anclaje_de_ra (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, latitud, longitud, altitud_sobre_suelo, azimut, inclinacion, rotacion, identificador_recurso_3d, radio_activacion_m, escala)
  VALUES ('Lara', 'Iribarren', 'Santa Rosa', 'Santuario de la Divina Pastora', 10.052000, -69.338000, 2.00, 75.00, 5.00, 0.00, 'recursos/ra/divina_pastora.glb', 35.00, 1.200);
INSERT INTO anclaje_de_ra (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, latitud, longitud, altitud_sobre_suelo, azimut, inclinacion, rotacion, identificador_recurso_3d, radio_activacion_m, escala)
  VALUES ('Nueva Esparta', 'Arismendi', 'Sin parroquia', 'Catedral de La Asunción', 11.030900, -63.863300, 2.00, 160.00, 0.00, 10.00, 'recursos/ra/catedral_asuncion.glb', 35.00, 1.200);

-- ---------- 4. Custodias (requiere las instituciones de alonso/05) ----------
INSERT INTO custodia (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, rif_institucion)
  VALUES ('Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional', 'G-20001234-1');
INSERT INTO custodia (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, rif_institucion)
  VALUES ('Distrito Capital', 'Libertador', 'Catedral', 'Casa Natal del Libertador', 'G-20001234-1');
INSERT INTO custodia (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, rif_institucion)
  VALUES ('Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas', 'G-20001234-1');
INSERT INTO custodia (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, rif_institucion)
  VALUES ('Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas', 'G-20001234-1');
INSERT INTO custodia (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, rif_institucion)
  VALUES ('Distrito Capital', 'Libertador', 'Santa Teresa', 'Basílica de Santa Teresa', 'G-20001234-1');
INSERT INTO custodia (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, rif_institucion)
  VALUES ('Distrito Capital', 'Libertador', 'San Bernardino', 'Quinta de Anauco', 'G-20001234-1');
INSERT INTO custodia (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, rif_institucion)
  VALUES ('Falcón', 'Miranda', 'San Antonio', 'Casco histórico de Coro', 'G-20001234-1');
INSERT INTO custodia (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, rif_institucion)
  VALUES ('Nueva Esparta', 'Arismendi', 'Sin parroquia', 'Castillo de Santa Rosa', 'G-20001234-1');
INSERT INTO custodia (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, rif_institucion)
  VALUES ('Nueva Esparta', 'Maneiro', 'Maneiro', 'Castillo de San Carlos de Borromeo', 'G-20001234-1');
INSERT INTO custodia (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, rif_institucion)
  VALUES ('Bolívar', 'Heres', 'Catedral', 'Casa del Congreso de Angostura', 'G-20001234-1');
INSERT INTO custodia (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, rif_institucion)
  VALUES ('La Guaira', 'Vargas', 'La Guaira', 'Casa Guipuzcoana', 'G-20001234-1');
INSERT INTO custodia (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, rif_institucion)
  VALUES ('Sucre', 'Sucre', 'Altagracia', 'Castillo de San Antonio de la Eminencia', 'G-20001234-1');
INSERT INTO custodia (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, rif_institucion)
  VALUES ('Carabobo', 'Puerto Cabello', 'Bartolomé Salom', 'Castillo Libertador de Puerto Cabello', 'G-20001234-1');
INSERT INTO custodia (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, rif_institucion)
  VALUES ('Carabobo', 'Valencia', 'Negro Primero', 'Campo de Carabobo', 'G-20001234-1');
INSERT INTO custodia (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, rif_institucion)
  VALUES ('Carabobo', 'Valencia', 'Catedral', 'Catedral de Valencia', 'G-20001234-1');
INSERT INTO custodia (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, rif_institucion)
  VALUES ('Zulia', 'Maracaibo', 'Chiquinquirá', 'Basílica de Nuestra Señora de Chiquinquirá', 'G-20001234-1');
INSERT INTO custodia (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, rif_institucion)
  VALUES ('Miranda', 'Sucre', 'Petare', 'Casco histórico de Petare', 'G-20001234-1');
INSERT INTO custodia (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, rif_institucion)
  VALUES ('Mérida', 'Libertador', 'Sagrario', 'Catedral de Mérida', 'G-20005678-2');
INSERT INTO custodia (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, rif_institucion)
  VALUES ('Mérida', 'Rangel', 'San Rafael', 'Capilla de Piedra de San Rafael de Mucuchíes', 'G-20005678-2');
INSERT INTO custodia (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, rif_institucion)
  VALUES ('Mérida', 'Libertador', 'Sagrario', 'Plaza Bolívar de Mérida', 'G-20005678-2');
INSERT INTO custodia (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, rif_institucion)
  VALUES ('Mérida', 'Libertador', 'Milla', 'Parque Los Chorros de Milla', 'G-20005678-2');
INSERT INTO custodia (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, rif_institucion)
  VALUES ('Mérida', 'Campo Elías', 'Jají', 'Pueblo de Jají', 'G-20005678-2');
INSERT INTO custodia (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, rif_institucion)
  VALUES ('Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas', 'G-20009012-3');
INSERT INTO custodia (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, rif_institucion)
  VALUES ('Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas', 'G-20009012-3');
INSERT INTO custodia (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, rif_institucion)
  VALUES ('Distrito Capital', 'Libertador', 'Catedral', 'Casa Natal del Libertador', 'G-20009012-3');
INSERT INTO custodia (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, rif_institucion)
  VALUES ('Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional', 'G-20009012-3');
INSERT INTO custodia (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, rif_institucion)
  VALUES ('Distrito Capital', 'Libertador', 'Santa Teresa', 'Basílica de Santa Teresa', 'G-20009012-3');
INSERT INTO custodia (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, rif_institucion)
  VALUES ('Distrito Capital', 'Libertador', 'San Bernardino', 'Quinta de Anauco', 'G-20009012-3');

-- ---------- 4b. Integración con el Bloque 2: puntos de ruta y elementos afectables de los hitos ----------
-- Pablo reserva en pablo/05_pablo_puntos_hito.sql (que run_all.sql ejecuta ANTES de los datos del
-- Bloque 1) los puntos de ruta 2101-2103 y 2111-2135 y los elementos afectables 2251-2253, y su
-- pablo/05_pablo_datos.sql EXIGE que estén asignados a los hitos de abajo (si no, se detiene con
-- ORA-20001 y no carga el Bloque 2). Los puntos 2101-2103 los asigna 05_manuel_datos.sql.
--   * punto de ruta  -> permite que una ruta (COMPONE) incluya el hito.
--   * elemento afectable -> permite que una incidencia (Bloque 2) afecte al hito (RR-18, RR-21).
DECLARE
  v_puntos    PLS_INTEGER := 0;
  v_elementos PLS_INTEGER := 0;
  PROCEDURE punto(p_estado VARCHAR2, p_municipio VARCHAR2, p_parroquia VARCHAR2, p_hito VARCHAR2, p_id NUMBER) IS
  BEGIN
    UPDATE hito SET id_punto_de_ruta = p_id
     WHERE nombre_estado = p_estado AND nombre_municipio = p_municipio
       AND nombre_parroquia = p_parroquia AND nombre_hito = p_hito;
    IF SQL%ROWCOUNT <> 1 THEN
      RAISE_APPLICATION_ERROR(-20001, 'No se pudo asignar el punto ' || p_id || ' al hito «' || p_hito || '».');
    END IF;
    v_puntos := v_puntos + 1;
  END punto;
  PROCEDURE elemento(p_estado VARCHAR2, p_municipio VARCHAR2, p_parroquia VARCHAR2, p_hito VARCHAR2, p_id NUMBER) IS
  BEGIN
    UPDATE hito SET id_elemento_afectable = p_id
     WHERE nombre_estado = p_estado AND nombre_municipio = p_municipio
       AND nombre_parroquia = p_parroquia AND nombre_hito = p_hito;
    IF SQL%ROWCOUNT <> 1 THEN
      RAISE_APPLICATION_ERROR(-20001, 'No se pudo asignar el elemento afectable ' || p_id || ' al hito «' || p_hito || '».');
    END IF;
    v_elementos := v_elementos + 1;
  END elemento;
BEGIN
  punto('Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional', 2111);
  punto('Distrito Capital', 'Libertador', 'Santa Teresa', 'Basílica de Santa Teresa', 2112);
  punto('Distrito Capital', 'Libertador', 'San Bernardino', 'Quinta de Anauco', 2113);
  punto('Miranda', 'Chacao', 'Chacao', 'Plaza Francia de Altamira', 2114);
  punto('Miranda', 'Sucre', 'Petare', 'Casco histórico de Petare', 2115);
  punto('Miranda', 'El Hatillo', 'El Hatillo', 'Plaza Bolívar de El Hatillo', 2116);
  punto('Mérida', 'Libertador', 'Sagrario', 'Catedral de Mérida', 2117);
  punto('Mérida', 'Libertador', 'Sagrario', 'Plaza Bolívar de Mérida', 2118);
  punto('Mérida', 'Libertador', 'Milla', 'Parque Los Chorros de Milla', 2119);
  punto('Falcón', 'Miranda', 'San Antonio', 'Casco histórico de Coro', 2120);
  punto('Falcón', 'Miranda', 'San Antonio', 'Parque Nacional Los Médanos de Coro', 2121);
  punto('Carabobo', 'Valencia', 'Catedral', 'Catedral de Valencia', 2122);
  punto('Carabobo', 'Valencia', 'Catedral', 'Plaza Bolívar de Valencia', 2123);
  punto('Carabobo', 'Valencia', 'Negro Primero', 'Campo de Carabobo', 2124);
  punto('Lara', 'Iribarren', 'Catedral', 'Plaza Bolívar de Barquisimeto', 2125);
  punto('Lara', 'Iribarren', 'Santa Rosa', 'Santuario de la Divina Pastora', 2126);
  punto('Zulia', 'Maracaibo', 'Chiquinquirá', 'Basílica de Nuestra Señora de Chiquinquirá', 2127);
  punto('Zulia', 'Maracaibo', 'Bolívar', 'Teatro Baralt', 2128);
  punto('Nueva Esparta', 'Arismendi', 'Sin parroquia', 'Catedral de La Asunción', 2129);
  punto('Nueva Esparta', 'Arismendi', 'Sin parroquia', 'Castillo de Santa Rosa', 2130);
  punto('Bolívar', 'Caroní', 'Cachamay', 'Parque Cachamay', 2131);
  punto('Aragua', 'Girardot', 'Urbana Madre María de San José', 'Plaza Bolívar de Maracay', 2132);
  punto('Aragua', 'Girardot', 'No Urbana Choroní', 'Pueblo de Choroní', 2133);
  punto('La Guaira', 'Vargas', 'La Guaira', 'Casa Guipuzcoana', 2134);
  punto('Sucre', 'Sucre', 'Altagracia', 'Castillo de San Antonio de la Eminencia', 2135);
  elemento('Mérida', 'Libertador', 'Sagrario', 'Plaza Bolívar de Mérida', 2251);
  elemento('La Guaira', 'Vargas', 'La Guaira', 'Casa Guipuzcoana', 2252);
  elemento('Sucre', 'Sucre', 'Altagracia', 'Castillo de San Antonio de la Eminencia', 2253);
  DBMS_OUTPUT.PUT_LINE('Integración con el Bloque 2: ' || v_puntos || ' puntos de ruta y ' || v_elementos || ' elementos afectables asignados.');
END;
/

COMMIT;

-- ---------- 5. Evaluaciones (requiere los visitantes de alonso/05) ----------
-- El objeto evaluable se resuelve por la clave completa del hito; si el hito no existe,
-- el SELECT falla con NO_DATA_FOUND y el script se detiene (WHENEVER SQLERROR).
DECLARE
  v_n PLS_INTEGER := 0;
  PROCEDURE ev(p_estado VARCHAR2, p_municipio VARCHAR2, p_parroquia VARCHAR2, p_hito VARCHAR2,
               p_tipo VARCHAR2, p_numero VARCHAR2, p_fecha DATE, p_cal NUMBER, p_seg NUMBER,
               p_marca NUMBER, p_opinion VARCHAR2) IS
    v_obj hito.id_objeto_evaluable%TYPE;
  BEGIN
    SELECT id_objeto_evaluable INTO v_obj
      FROM hito
     WHERE nombre_estado = p_estado AND nombre_municipio = p_municipio
       AND nombre_parroquia = p_parroquia AND nombre_hito = p_hito;
    v_n := v_n + 1;
    INSERT INTO evaluacion (codigo_resena, fecha_emision, opinion, marca_verificacion,
                            calificacion, seguridad_percibida, tipo_documento, numero_documento,
                            id_objeto_evaluable)
    VALUES ('RES-' || LPAD(v_n, 4, '0'), p_fecha, p_opinion, p_marca, p_cal, p_seg,
            p_tipo, p_numero, v_obj);
  END ev;
BEGIN
  ev('Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas', 'cédula', 'V-28456123', DATE '2026-09-12', 5, 4, 1, 'Punto de partida ideal para recorrer el casco histórico. Muy bien cuidada y con buena señalización.');
  ev('Distrito Capital', 'Libertador', 'Catedral', 'Plaza Bolívar de Caracas', 'pasaporte', 'P-89451230', DATE '2026-10-03', 4, 3, 0, 'Ambiente animado y lleno de historia. Conviene visitarla temprano en el día.');
  ev('Distrito Capital', 'Libertador', 'Catedral', 'Catedral de Caracas', 'cédula', 'V-19876543', DATE '2026-09-20', 5, 4, 1, 'Interior sobrio y hermoso. Respetan los horarios de misa y la visita guiada es muy clara.');
  ev('Distrito Capital', 'Libertador', 'Catedral', 'Casa Natal del Libertador', 'cédula', 'V-28456123', DATE '2026-10-11', 5, 5, 1, 'Excelente museo, con piezas bien conservadas y personal amable.');
  ev('Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional', 'cédula', 'V-19876543', DATE '2026-11-02', 5, 4, 1, 'Visita imprescindible. Imponente y muy bien mantenido.');
  ev('Distrito Capital', 'Libertador', 'Altagracia', 'Panteón Nacional', 'pasaporte', 'P-89451230', DATE '2026-11-15', 4, 4, 0, 'Solemne y bien organizado; faltan carteles en otros idiomas.');
  ev('Miranda', 'Chacao', 'Chacao', 'Plaza Francia de Altamira', 'cédula', 'V-28456123', DATE '2026-08-29', 4, 4, 0, 'Plaza agradable y bien iluminada, con buena afluencia de público.');
  ev('Miranda', 'El Hatillo', 'El Hatillo', 'Plaza Bolívar de El Hatillo', 'cédula', 'V-19876543', DATE '2026-09-27', 4, 5, 1, 'Pueblo encantador y tranquilo; la plaza conserva su aire colonial.');
  ev('Aragua', 'Tovar', 'Sin parroquia', 'Casco histórico de la Colonia Tovar', 'pasaporte', 'P-89451230', DATE '2026-10-18', 5, 5, 1, 'Arquitectura singular y gastronomía excelente. Recomendable ir entre semana.');
  ev('Mérida', 'Libertador', 'Sagrario', 'Catedral de Mérida', 'cédula', 'V-28456123', DATE '2026-07-19', 5, 5, 1, 'Catedral majestuosa frente a una plaza muy bien cuidada.');
  ev('Mérida', 'Rangel', 'San Rafael', 'Capilla de Piedra de San Rafael de Mucuchíes', 'pasaporte', 'P-89451230', DATE '2026-08-08', 5, 4, 1, 'Obra única en pleno páramo. El camino es hermoso, pero hace mucho frío.');
  ev('Zulia', 'Maracaibo', 'Chiquinquirá', 'Basílica de Nuestra Señora de Chiquinquirá', 'cédula', 'V-19876543', DATE '2026-11-18', 5, 4, 1, 'Gran devoción y mucha organización durante las fiestas.');
  ev('Lara', 'Iribarren', 'Catedral', 'Plaza Bolívar de Barquisimeto', 'cédula', 'V-28456123', DATE '2026-06-14', 4, 4, 0, 'Plaza amplia y cómoda, rodeada de edificios históricos.');
  ev('Nueva Esparta', 'Arismendi', 'Sin parroquia', 'Castillo de Santa Rosa', 'pasaporte', 'P-89451230', DATE '2026-08-15', 4, 4, 1, 'Vistas espectaculares de La Asunción. El acceso es sencillo.');
  ev('Nueva Esparta', 'Maneiro', 'Maneiro', 'Castillo de San Carlos de Borromeo', 'cédula', 'V-19876543', DATE '2026-07-30', 3, 3, 0, 'Interesante, aunque las obras de restauración limitan parte del recorrido.');
  ev('Bolívar', 'Heres', 'Catedral', 'Casa del Congreso de Angostura', 'cédula', 'V-28456123', DATE '2026-05-21', 5, 4, 1, 'Museo muy didáctico sobre el Congreso de Angostura.');
  ev('Bolívar', 'Caroní', 'Cachamay', 'Parque Cachamay', 'pasaporte', 'P-89451230', DATE '2026-09-05', 5, 4, 1, 'Caídas de agua impresionantes y senderos bien mantenidos.');
  ev('Carabobo', 'Valencia', 'Catedral', 'Catedral de Valencia', 'cédula', 'V-19876543', DATE '2026-10-25', 4, 4, 0, 'Bella catedral en pleno centro; vale la pena entrar.');
  ev('Carabobo', 'Valencia', 'Catedral', 'Plaza Bolívar de Valencia', 'cédula', 'V-28456123', DATE '2026-10-25', 4, 3, 0, 'Plaza céntrica con mucho movimiento y comercio alrededor.');
  ev('La Guaira', 'Vargas', 'La Guaira', 'Casa Guipuzcoana', 'pasaporte', 'P-89451230', DATE '2026-03-12', 3, 3, 0, 'Edificio histórico de gran valor, actualmente con acceso restringido.');
  ev('Distrito Capital', 'Libertador', 'Santa Teresa', 'Basílica de Santa Teresa', 'cédula', 'V-28456123', DATE '2026-11-27', 5, 4, 1, 'Santuario muy concurrido y con gran tradición. Se recomienda llegar temprano.');
  ev('Distrito Capital', 'Libertador', 'San Bernardino', 'Quinta de Anauco', 'cédula', 'V-19876543', DATE '2026-10-30', 5, 5, 1, 'Joya colonial con jardines muy cuidados y conciertos de calidad.');
  ev('Miranda', 'Sucre', 'Petare', 'Casco histórico de Petare', 'pasaporte', 'P-89451230', DATE '2026-09-09', 3, 2, 0, 'Rico en tradición, pero se recomienda recorrerlo acompañado y de día.');
  ev('Falcón', 'Miranda', 'San Antonio', 'Casco histórico de Coro', 'cédula', 'V-19876543', DATE '2026-08-22', 5, 4, 1, 'Patrimonio mundial muy bien conservado; calles ideales para caminar.');
  ev('Falcón', 'Miranda', 'San Antonio', 'Parque Nacional Los Médanos de Coro', 'cédula', 'V-28456123', DATE '2026-08-23', 4, 4, 0, 'Paisaje único. Llevar agua y protección solar.');
  ev('Falcón', 'Silva', 'Tucacas', 'Parque Nacional Morrocoy', 'pasaporte', 'P-89451230', DATE '2026-04-04', 5, 4, 1, 'Cayos de aguas cristalinas. La logística de lanchas está bien organizada.');
  ev('Monagas', 'Caripe', 'El Guácharo', 'Cueva del Guácharo', 'cédula', 'V-19876543', DATE '2026-07-12', 5, 4, 1, 'Recorrido guiado impresionante; la fauna es sorprendente.');
  ev('Bolívar', 'Gran Sabana', 'Capital Gran Sabana', 'Salto Ángel', 'cédula', 'V-28456123', DATE '2026-02-14', 5, 4, 1, 'Experiencia inolvidable, aunque el viaje exige planificación y buen clima.');
  ev('Mérida', 'Libertador', 'Sagrario', 'Plaza Bolívar de Mérida', 'pasaporte', 'P-89451230', DATE '2026-07-18', 4, 5, 0, 'Plaza tranquila y segura, punto de encuentro de la ciudad.');
  ev('Mérida', 'Libertador', 'Milla', 'Parque Los Chorros de Milla', 'cédula', 'V-19876543', DATE '2026-07-17', 4, 4, 0, 'Cascada cercana al centro; senderos sencillos para toda la familia.');
  ev('Mérida', 'Campo Elías', 'Jají', 'Pueblo de Jají', 'cédula', 'V-28456123', DATE '2026-07-20', 5, 5, 1, 'Pueblo de montaña muy pintoresco, con buena oferta de artesanías.');
  ev('Sucre', 'Sucre', 'Altagracia', 'Castillo de San Antonio de la Eminencia', 'pasaporte', 'P-89451230', DATE '2026-04-18', 3, 3, 0, 'Buenas vistas de Cumaná; el castillo está en proceso de restauración.');
  ev('Aragua', 'Girardot', 'Urbana Madre María de San José', 'Plaza Bolívar de Maracay', 'cédula', 'V-19876543', DATE '2026-05-30', 4, 4, 0, 'Plaza monumental y bien conservada.');
  ev('Aragua', 'Girardot', 'No Urbana Choroní', 'Pueblo de Choroní', 'cédula', 'V-28456123', DATE '2026-06-27', 5, 4, 1, 'Pueblo costero muy pintoresco. Durante los Tambores de San Juan es excepcional.');
  ev('Carabobo', 'Valencia', 'Negro Primero', 'Campo de Carabobo', 'pasaporte', 'P-89451230', DATE '2026-06-24', 5, 4, 1, 'Sitio histórico de gran valor, muy bien explicado por los guías.');
  ev('Lara', 'Iribarren', 'Santa Rosa', 'Santuario de la Divina Pastora', 'cédula', 'V-19876543', DATE '2026-01-14', 5, 4, 1, 'Ambiente de gran fervor durante la peregrinación.');
  ev('Portuguesa', 'Guanare', 'Virgen de la Coromoto', 'Basílica de Nuestra Señora de Coromoto', 'cédula', 'V-28456123', DATE '2025-09-08', 5, 4, 1, 'Santuario nacional con mucha historia y excelente atención al peregrino.');
  ev('Nueva Esparta', 'Arismendi', 'Sin parroquia', 'Catedral de La Asunción', 'pasaporte', 'P-89451230', DATE '2026-08-16', 4, 4, 0, 'Catedral sobria y de gran valor histórico, en una plaza muy agradable.');
  ev('Nueva Esparta', 'García', 'García', 'Basílica de Nuestra Señora del Valle', 'cédula', 'V-19876543', DATE '2026-09-08', 5, 4, 1, 'Gran devoción popular; la basílica luce muy bien cuidada.');
  ev('Dependencias Federales', 'Archipiélago Los Roques', 'Sin parroquia', 'Parque Nacional Archipiélago Los Roques', 'cédula', 'V-28456123', DATE '2026-03-28', 5, 5, 1, 'Playas extraordinarias. Es indispensable reservar con anticipación.');
  ev('Carabobo', 'Puerto Cabello', 'Bartolomé Salom', 'Castillo Libertador de Puerto Cabello', 'cédula', 'V-19876543', DATE '2026-02-21', 3, 3, 0, 'Fortaleza imponente frente a la bahía; actualmente solo se aprecia desde el exterior.');
  ev('Zulia', 'Maracaibo', 'Bolívar', 'Teatro Baralt', 'pasaporte', 'P-89451230', DATE '2026-05-09', 5, 4, 1, 'Hermoso teatro histórico con una cartelera cultural activa.');
  DBMS_OUTPUT.PUT_LINE('Evaluaciones cargadas: ' || v_n);
END;
/

COMMIT;

-- ---------- 6. Resumen y auditoría ----------
SELECT 'hito' AS tabla, COUNT(*) AS filas FROM hito
UNION ALL SELECT 'hito_horario_visita', COUNT(*) FROM hito_horario_visita
UNION ALL SELECT 'clasifica', COUNT(*) FROM clasifica
UNION ALL SELECT 'evento', COUNT(*) FROM evento
UNION ALL SELECT 'anclaje_de_ra', COUNT(*) FROM anclaje_de_ra
UNION ALL SELECT 'evaluacion', COUNT(*) FROM evaluacion
UNION ALL SELECT 'custodia', COUNT(*) FROM custodia
UNION ALL SELECT 'objeto_evaluable', COUNT(*) FROM objeto_evaluable;

-- Debe devolver CERO filas:
SELECT * FROM v_b1_violaciones;
