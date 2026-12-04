-- =====================================================================
-- RutasVenezuela · Segunda Entrega · Sistemas de Bases de Datos (UCAB)
-- Script 90 · Claves foráneas cruzadas del Bloque 2 hacia otros bloques
-- Autoría: Pablo Morillo
-- Ejecutar SOLO después de los scripts 01, 02 y 03 (todas las tablas creadas).
-- =====================================================================

ALTER TABLE ruta ADD CONSTRAINT fk_ruta_municipio
  FOREIGN KEY (nombre_estado, nombre_municipio)
  REFERENCES municipio (nombre_estado, nombre_municipio);

ALTER TABLE ruta ADD CONSTRAINT fk_ruta_obj_evaluable
  FOREIGN KEY (id_objeto_evaluable)
  REFERENCES objeto_evaluable (id_objeto_evaluable);

ALTER TABLE ruta_dinamica ADD CONSTRAINT fk_ruta_dinamica_visitante
  FOREIGN KEY (tipo_documento, numero_documento)
  REFERENCES visitante (tipo_documento, numero_documento);

ALTER TABLE tematiza ADD CONSTRAINT fk_tematiza_categoria
  FOREIGN KEY (nombre_categoria)
  REFERENCES categoria (nombre_categoria);

ALTER TABLE acompana ADD CONSTRAINT fk_acompana_guia
  FOREIGN KEY (codigo_licencia, rtn)
  REFERENCES guia_o_baquiano (codigo_licencia, rtn);

ALTER TABLE recorrido_realizado ADD CONSTRAINT fk_recorrido_visitante
  FOREIGN KEY (tipo_documento, numero_documento)
  REFERENCES visitante (tipo_documento, numero_documento);

ALTER TABLE pasa_por ADD CONSTRAINT fk_pasa_por_hito
  FOREIGN KEY (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito)
  REFERENCES hito (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito);

ALTER TABLE via ADD CONSTRAINT fk_via_municipio
  FOREIGN KEY (nombre_estado, nombre_municipio)
  REFERENCES municipio (nombre_estado, nombre_municipio);

ALTER TABLE cercana_a ADD CONSTRAINT fk_cercana_a_hito
  FOREIGN KEY (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito)
  REFERENCES hito (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito);

ALTER TABLE incidencia ADD CONSTRAINT fk_incidencia_reportante
  FOREIGN KEY (id_reportante)
  REFERENCES reportante (id_reportante);

ALTER TABLE incidencia ADD CONSTRAINT fk_incidencia_verificador
  FOREIGN KEY (verificador_rif_institucion, verificador_nombre_funcionario)
  REFERENCES funcionario_publico (rif_institucion, nombre_funcionario);

ALTER TABLE incidencia ADD CONSTRAINT fk_incidencia_cerrador
  FOREIGN KEY (cerrador_rif_institucion, cerrador_nombre_funcionario)
  REFERENCES funcionario_publico (rif_institucion, nombre_funcionario);
