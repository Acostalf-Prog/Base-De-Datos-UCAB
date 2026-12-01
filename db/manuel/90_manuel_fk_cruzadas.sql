-- =====================================================================
-- Script 90 · Claves foráneas del Bloque 1 hacia tablas de otros bloques
-- Autoría: Manuel Enrique De Ponte
-- Ejecutar SOLO después de los scripts 01, 02 y 03 (todas las tablas creadas).
-- =====================================================================
ALTER TABLE hito ADD CONSTRAINT fk_hito_elem_afectable
  FOREIGN KEY (id_elemento_afectable) REFERENCES elemento_afectable (id_elemento_afectable);
ALTER TABLE hito ADD CONSTRAINT fk_hito_obj_reservable
  FOREIGN KEY (id_objeto_reservable)  REFERENCES objeto_reservable (id_objeto_reservable);
ALTER TABLE hito ADD CONSTRAINT fk_hito_punto_de_ruta
  FOREIGN KEY (id_punto_de_ruta)      REFERENCES punto_de_ruta (id_punto_de_ruta);
ALTER TABLE evaluacion ADD CONSTRAINT fk_evaluacion_visitante
  FOREIGN KEY (tipo_documento, numero_documento) REFERENCES visitante (tipo_documento, numero_documento);
ALTER TABLE custodia ADD CONSTRAINT fk_custodia_institucion
  FOREIGN KEY (rif_institucion) REFERENCES institucion (rif_institucion);
