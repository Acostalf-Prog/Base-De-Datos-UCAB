-- =====================================================================
-- RutasVenezuela · Segunda Entrega · Sistemas de Bases de Datos (UCAB)
-- Script 92 · Cuentas de la aplicación (inicio de sesión) para demostración
-- Autoría: Manuel Enrique De Ponte
--
-- Qué hace: crea una cuenta de acceso por cada actor de la plataforma en CUENTA_APLICACION (tabla del
--   Bloque 3). La aplicación verifica la clave con un hash (PBKDF2-SHA256 con sal propia); en la base
--   NO se guarda ninguna clave en claro. El rol de la sesión sale de esta tabla, nunca de un formulario.
-- Clave de demostración de TODAS las cuentas: RutasDemo2026  (solo para pruebas y defensa).
--   Para cambiarla:  python -c "from werkzeug.security import generate_password_hash as g; print(g('NuevaClave', method='pbkdf2:sha256'))"
-- Cuándo: DESPUÉS de los scripts 03 y 05 de los tres bloques (necesita visitantes, instituciones,
--   comercios y guías ya cargados). Conectado como RUTAS. Es re-ejecutable.
-- =====================================================================

SET DEFINE OFF
SET SERVEROUTPUT ON

DELETE FROM cuenta_aplicacion;

-- Valeria Alejandra Pérez Gómez
INSERT INTO cuenta_aplicacion (usuario, hash_clave, rol, tipo_documento, numero_documento, rif_institucion, rif_comercio, codigo_licencia, rtn)
VALUES ('valeria.perez', 'pbkdf2:sha256:1000000$pbFnRYvIfeGBLsf3$2acc9276b431bc139457a5418f8d995da2486c7561670b725a1fafc0f4361d87', 'visitante', 'cédula', 'V-28456123', NULL, NULL, NULL, NULL);

-- Sebastián Ignacio Rodríguez Toro
INSERT INTO cuenta_aplicacion (usuario, hash_clave, rol, tipo_documento, numero_documento, rif_institucion, rif_comercio, codigo_licencia, rtn)
VALUES ('sebastian.rodriguez', 'pbkdf2:sha256:1000000$mm8SQggGRnMlD31Y$7506f83784c7768ca918a98e6791039dbc835a909afe0788763f60ec8617ca98', 'visitante', 'cédula', 'V-19876543', NULL, NULL, NULL, NULL);

-- Claire Marie Laurent
INSERT INTO cuenta_aplicacion (usuario, hash_clave, rol, tipo_documento, numero_documento, rif_institucion, rif_comercio, codigo_licencia, rtn)
VALUES ('claire.laurent', 'pbkdf2:sha256:1000000$GZIKLM8xp7YAVrCl$85a2960943dd87958eedd73264dbba77f4d7e1f9f1151ff5c0bf8b6492b35d1a', 'visitante', 'pasaporte', 'P-89451230', NULL, NULL, NULL, NULL);

-- Instituto del Patrimonio Cultural
INSERT INTO cuenta_aplicacion (usuario, hash_clave, rol, tipo_documento, numero_documento, rif_institucion, rif_comercio, codigo_licencia, rtn)
VALUES ('ipc.institucion', 'pbkdf2:sha256:1000000$F5WQ2IXbpcV4xkQo$5d93f600a23dac0cfe29c25dbac3fe9368acdec09d6221ef3d2295b458ef4c7d', 'institucion', NULL, NULL, 'G-20001234-1', NULL, NULL, NULL);

-- Fundación Patrimonio de Mérida
INSERT INTO cuenta_aplicacion (usuario, hash_clave, rol, tipo_documento, numero_documento, rif_institucion, rif_comercio, codigo_licencia, rtn)
VALUES ('fundacion.merida', 'pbkdf2:sha256:1000000$I228HIoze6f6tBhR$dedeefa38d112c3b55566cf944eb410ef250b49f4bc1f3abd79bed9d5bfc191a', 'institucion', NULL, NULL, 'G-20005678-2', NULL, NULL, NULL);

-- Corporación de Turismo del Distrito Capital
INSERT INTO cuenta_aplicacion (usuario, hash_clave, rol, tipo_documento, numero_documento, rif_institucion, rif_comercio, codigo_licencia, rtn)
VALUES ('cotur.caracas', 'pbkdf2:sha256:1000000$bPjJWLlxaZvnnvV7$c54e9a7a6b3a49cbc47778a7d1fa3561b3166befa47503abef50d5b5ca994df2', 'institucion', NULL, NULL, 'G-20009012-3', NULL, NULL, NULL);

-- Ente de turismo (supervisión)
INSERT INTO cuenta_aplicacion (usuario, hash_clave, rol, tipo_documento, numero_documento, rif_institucion, rif_comercio, codigo_licencia, rtn)
VALUES ('ente.turismo', 'pbkdf2:sha256:1000000$tAOpzC747aDDztmp$6972cb210bf1f9ffdcbeb3eba65158d5dfd1c03f2ec6e7eb8207af90e0ca7e7c', 'ente', NULL, NULL, NULL, NULL, NULL, NULL);

-- Administrador de la plataforma
INSERT INTO cuenta_aplicacion (usuario, hash_clave, rol, tipo_documento, numero_documento, rif_institucion, rif_comercio, codigo_licencia, rtn)
VALUES ('admin.plataforma', 'pbkdf2:sha256:1000000$8OczUlFjMqWT6FFq$a119a60ca203a24e9af32a77c76d0134e04ac50848dbf6479e747f87e8b9a39d', 'administrador', NULL, NULL, NULL, NULL, NULL, NULL);

-- Café Colonial Plaza Bolívar C.A.
INSERT INTO cuenta_aplicacion (usuario, hash_clave, rol, tipo_documento, numero_documento, rif_institucion, rif_comercio, codigo_licencia, rtn)
VALUES ('cafe.colonial', 'pbkdf2:sha256:1000000$IY2hSo4Vq7qzoZUV$1147895504a6041bfa2f57a259dbf0dbf422ee8ba2baf8c7abb22f5edb95a00f', 'comercio', NULL, NULL, NULL, 'J-30112233-4', NULL, NULL);

-- Cacao y Tradición Caracas C.A.
INSERT INTO cuenta_aplicacion (usuario, hash_clave, rol, tipo_documento, numero_documento, rif_institucion, rif_comercio, codigo_licencia, rtn)
VALUES ('cacao.tradicion', 'pbkdf2:sha256:1000000$5VmlBGoPtWO3tMBJ$2b622436c9f1d31bb1d1fcb17e67a5b05096902349426396a79f8506d4f6b0d6', 'comercio', NULL, NULL, NULL, 'J-30778899-0', NULL, NULL);

-- Guía G-0231
INSERT INTO cuenta_aplicacion (usuario, hash_clave, rol, tipo_documento, numero_documento, rif_institucion, rif_comercio, codigo_licencia, rtn)
VALUES ('guia.g0231', 'pbkdf2:sha256:1000000$Ye3Q6fGZVtHnZkEu$baca528b531bd9769a3cca00dce799f6658c1138dc517d0d662856ae48474976', 'guia', NULL, NULL, NULL, NULL, 'G-0231', 'RTN-04512');

-- Guía G-0145
INSERT INTO cuenta_aplicacion (usuario, hash_clave, rol, tipo_documento, numero_documento, rif_institucion, rif_comercio, codigo_licencia, rtn)
VALUES ('guia.g0145', 'pbkdf2:sha256:1000000$moKFdW2veyI9s15v$2d1e0d59336f7ad60dee7322dd1dda72199c96b16593304b27f197671d922d80', 'guia', NULL, NULL, NULL, NULL, 'G-0145', 'RTN-03877');

COMMIT;

SELECT rol AS actor, COUNT(*) AS cuentas FROM cuenta_aplicacion GROUP BY rol ORDER BY rol;
