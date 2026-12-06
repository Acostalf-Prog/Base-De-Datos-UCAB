-- =====================================================================
-- RutasVenezuela · Segunda Entrega · Sistemas de Bases de Datos (UCAB)
-- Script 07 · Pruebas de integridad explícita (RR-23 a RR-45) del Bloque 3
-- Autoría: Alonso Enrique Acosta Vera
-- =====================================================================

SET DEFINE OFF
SET SERVEROUTPUT ON

DECLARE
  PROCEDURE probar_rechazo(p_etiqueta IN VARCHAR2, p_sql IN VARCHAR2) IS
  BEGIN
    SAVEPOINT sp_prueba;
    EXECUTE IMMEDIATE p_sql;
    ROLLBACK TO sp_prueba;
    DBMS_OUTPUT.PUT_LINE('[FALLO] Se esperaba rechazo y fue aceptado -> ' || p_etiqueta);
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK TO sp_prueba;
      DBMS_OUTPUT.PUT_LINE('[OK - RECHAZADO] ' || p_etiqueta || ' -> ' || SQLERRM);
  END probar_rechazo;
BEGIN
  DBMS_OUTPUT.PUT_LINE('=== INICIO PRUEBAS DE INTEGRIDAD BLOQUE 3 ===');

  -- 1. RR-31: RIF de comercio sin prefijo J y aforo <= 0
  probar_rechazo(
    'RR-31 · Comercio con RIF no jurídico (V-...)',
    q'[INSERT INTO comercio_o_aliado VALUES ('V-12345678-9', 'Comercio Inválido C.A.', '01020000000000000001', 'Tienda', NULL, 10, NULL, NULL)]'
  );

  probar_rechazo(
    'RR-31 · Comercio con aforo 0',
    q'[INSERT INTO comercio_o_aliado VALUES ('J-99999999-1', 'Comercio Sin Aforo C.A.', '01020000000000000002', 'Tienda', NULL, 0, NULL, NULL)]'
  );

  probar_rechazo(
    'RR-31 · Horario comercial con apertura >= cierre',
    q'[INSERT INTO comercio_horario_comercial VALUES ('J-30112233-4', '18:00', '09:00')]'
  );

  -- 2. RR-32: Visitante con documento inválido y Guía con tarifa/trayectoria inválida o sin idioma
  probar_rechazo(
    'RR-32 · Visitante con tipo_documento inválido (licencia)',
    q'[INSERT INTO visitante VALUES ('licencia', 'L-000111', 'Ana', 'Mora', 'Venezuela', 'Español', 'O+', NULL, NULL)]'
  );

  probar_rechazo(
    'RR-32 · Guía con tarifa_horaria <= 0',
    q'[INSERT INTO guia_o_baquiano VALUES ('G-9999', 'RTN-99999', 2, 0, 'Mérida', 'MINTUR-999', NULL, NULL)]'
  );

  probar_rechazo(
    'RR-32 · Verificación de guía sin idioma registrado',
    q'[BEGIN
         INSERT INTO guia_o_baquiano VALUES ('G-8888', 'RTN-88888', 3, 15, 'Mérida', 'MINTUR-888', NULL, NULL);
         pkg_b3_integridad.pr_validar_guia('G-8888', 'RTN-88888', 3, 15, TRUE);
       END;]'
  );

  -- 3. RR-23 y RR-25: Experiencia promocional con fechas inválidas / guía no adscrito a la ruta
  probar_rechazo(
    'RR-23 · Experiencia con vencimiento <= activación',
    q'[INSERT INTO experiencia_promocional VALUES (
         'Promo Inválida', DATE '2026-12-20', DATE '2026-12-10', 10, 5, 'INV10', 20,
         'Desc', 'J-30112233-4', 'Distrito Capital', 'Libertador', 'Casco Histórico', 'G-0231', 'RTN-04512'
       )]'
  );

  probar_rechazo(
    'RR-25 · Guía que dirige experiencia no está adscrito a la ruta',
    q'[INSERT INTO experiencia_promocional VALUES (
         'Promo Guía No Adscrito', DATE '2026-12-01', DATE '2026-12-31', 10, 5, 'NOADS10', 20,
         'Desc', 'J-30112233-4', 'Distrito Capital', 'Libertador', 'Casco Histórico', 'G-0145', 'RTN-03877'
       )]'
  );

  -- 4. RR-27, RR-28 y CRUD-07: Credencial digital fuera de horario, canje duplicado y DELETE prohibido
  probar_rechazo(
    'RR-27 · Credencial con cantidad_beneficiarios = 0',
    q'[INSERT INTO credencial_digital VALUES (
         'RV-ERR-001', TO_DATE('2026-12-20 10:00', 'YYYY-MM-DD HH24:MI'),
         20, 0, 'emitido', 3001, 'cédula', 'V-28456123', 3001
       )]'
  );

  probar_rechazo(
    'RR-28 · Credencial programada fuera de horario comercial (03:00 AM)',
    q'[INSERT INTO credencial_digital VALUES (
         'RV-ERR-002', TO_DATE('2026-12-20 03:00', 'YYYY-MM-DD HH24:MI'),
         20, 2, 'emitido', 3001, 'cédula', 'V-28456123', 3001
       )]'
  );

  probar_rechazo(
    'CRUD-07 · Borrado físico prohibido en credencial_digital',
    q'[DELETE FROM credencial_digital WHERE codigo_verificacion = 'RV-48K2-9QX']'
  );

  probar_rechazo(
    'CRUD-07 · Canje único: intentar canjear dos veces la misma credencial',
    q'[BEGIN
         pkg_b3_integridad.pr_gestionar_credencial(
           'RV-48K2-9QX', 'canjeado', TO_DATE('2026-12-20 11:00', 'YYYY-MM-DD HH24:MI')
         );
         pkg_b3_integridad.pr_gestionar_credencial(
           'RV-48K2-9QX', 'canjeado', TO_DATE('2026-12-20 11:30', 'YYYY-MM-DD HH24:MI')
         );
       END;]'
  );

  -- 5. RR-43, RR-44 y RR-45: Categorías (totalidad y exclusividad)
  probar_rechazo(
    'RR-43 · Reportante huérfano (no asignado a visitante, funcionario ni guía)',
    q'[BEGIN
         INSERT INTO reportante (id_reportante) VALUES (3099);
         pkg_b3_integridad.pr_verificar_reportante(3099);
       END;]'
  );

  probar_rechazo(
    'RR-44 · Objeto reservable huérfano (no asignado a hito ni comercio)',
    q'[BEGIN
         INSERT INTO objeto_reservable (id_objeto_reservable) VALUES (3099);
         pkg_b3_integridad.pr_verificar_obj_reservable(3099);
       END;]'
  );

  probar_rechazo(
    'RR-45 · Validador compartido por comercio y guía (viola exclusividad)',
    q'[UPDATE guia_o_baquiano SET id_validador = 3001 WHERE codigo_licencia = 'G-0145' AND rtn = 'RTN-03877']'
  );

  DBMS_OUTPUT.PUT_LINE('=== FIN PRUEBAS DE INTEGRIDAD BLOQUE 3 ===');
END;
/
