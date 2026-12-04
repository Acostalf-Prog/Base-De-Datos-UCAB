-- =====================================================================
-- RutasVenezuela · Segunda Entrega · Sistemas de Bases de Datos (UCAB)
-- Script 90 · Claves foráneas cruzadas del Bloque 3 hacia otros bloques
-- Autoría: Alonso Enrique Acosta Vera
-- =====================================================================

ALTER TABLE opera_cerca ADD CONSTRAINT fk_opera_cerca_hito
  FOREIGN KEY (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito)
  REFERENCES hito (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito);
