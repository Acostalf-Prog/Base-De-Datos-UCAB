-- =====================================================================
-- RutasVenezuela · Segunda Entrega · Sistemas de Bases de Datos (UCAB)
-- Script 08 · Pruebas de seguridad lógica del Bloque 3
-- Autoría: Alonso Enrique Acosta Vera
-- =====================================================================

SET DEFINE ON
SET VERIFY OFF
ACCEPT CLAVE_DEMO CHAR PROMPT 'Clave Oracle de las cuentas APP_* (oculta): ' HIDE
DEFINE DSN = //localhost:1521/FREEPDB1
SET SERVEROUTPUT ON SIZE UNLIMITED
SET FEEDBACK OFF
WHENEVER SQLERROR EXIT SQL.SQLCODE

-- ======================= 1. VISITANTE =======================
CONNECT app_visitante/&CLAVE_DEMO@&DSN
ALTER SESSION SET CURRENT_SCHEMA = rutas;
SET SERVEROUTPUT ON SIZE UNLIMITED
PROMPT === APP_VISITANTE (ROL_VISITANTE) ===

DECLARE
  v_ok  PLS_INTEGER := 0;
  v_mal PLS_INTEGER := 0;

  PROCEDURE permitir(p_titulo VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    ROLLBACK;

    v_ok := v_ok + 1;
    DBMS_OUTPUT.PUT_LINE('OK     PERMITIDO  ' || p_titulo);
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      v_mal := v_mal + 1;
      DBMS_OUTPUT.PUT_LINE(
        'FALLO  PERMITIDO  ' || p_titulo || ' -> ' || SQLERRM
      );
  END permitir;

  PROCEDURE negar(p_titulo VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    ROLLBACK;

    v_mal := v_mal + 1;
    DBMS_OUTPUT.PUT_LINE(
      'FALLO  BLOQUEADO  ' || p_titulo || ' -> operación permitida'
    );
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;

      IF SQLCODE IN (-1031, -942, -6550, -41900) THEN
        v_ok := v_ok + 1;
        DBMS_OUTPUT.PUT_LINE(
          'OK     BLOQUEADO  ' || p_titulo
        );
      ELSE
        v_mal := v_mal + 1;
        DBMS_OUTPUT.PUT_LINE(
          'FALLO  BLOQUEADO  ' || p_titulo || ' -> ' || SQLERRM
        );
      END IF;
  END negar;
BEGIN
  permitir(
    'consultar catálogos públicos',
    'SELECT COUNT(*) FROM vw_comercio_publico'
  );

  permitir(
    'consultar experiencias',
    'SELECT COUNT(*) FROM experiencia_promocional'
  );

  negar(
    'consultar tabla comercio con cuenta bancaria',
    'SELECT COUNT(*) FROM comercio_o_aliado'
  );

  negar(
    'insertar comercio',
    q'[INSERT INTO comercio_o_aliado VALUES (
         'J-90000001-1',
         'Intruso C.A.',
         '01020000000000000009',
         'Tienda',
         NULL,
         10,
         NULL,
         NULL
       )]'
  );

  negar(
    'actualizar credencial directamente',
    q'[UPDATE credencial_digital
       SET estado = 'canjeado'
       WHERE codigo_verificacion = 'RV-48K2-9QX']'
  );

  negar(
    'borrar credencial directamente',
    q'[DELETE FROM credencial_digital
       WHERE codigo_verificacion = 'RV-48K2-9QX']'
  );

  DBMS_OUTPUT.PUT_LINE(
    'Resumen APP_VISITANTE: ' || v_ok || ' correctas, ' ||
    v_mal || ' con fallo.'
  );

  IF v_mal > 0 THEN
    RAISE_APPLICATION_ERROR(-20999, 'Fallaron pruebas de seguridad de visitante.');
  END IF;
END;
/

-- ======================= 2. COMERCIO =======================
CONNECT app_comercio/&CLAVE_DEMO@&DSN
ALTER SESSION SET CURRENT_SCHEMA = rutas;
SET SERVEROUTPUT ON SIZE UNLIMITED
PROMPT === APP_COMERCIO (ROL_COMERCIO) ===

DECLARE
  v_ok  PLS_INTEGER := 0;
  v_mal PLS_INTEGER := 0;

  PROCEDURE permitir(p_titulo VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    ROLLBACK;
    v_ok := v_ok + 1;
    DBMS_OUTPUT.PUT_LINE('OK     PERMITIDO  ' || p_titulo);
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      v_mal := v_mal + 1;
      DBMS_OUTPUT.PUT_LINE(
        'FALLO  PERMITIDO  ' || p_titulo || ' -> ' || SQLERRM
      );
  END permitir;

  PROCEDURE negar(p_titulo VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    ROLLBACK;
    v_mal := v_mal + 1;
    DBMS_OUTPUT.PUT_LINE(
      'FALLO  BLOQUEADO  ' || p_titulo || ' -> operación permitida'
    );
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;

      IF SQLCODE IN (-1031, -942, -6550, -41900) THEN
        v_ok := v_ok + 1;
        DBMS_OUTPUT.PUT_LINE(
          'OK     BLOQUEADO  ' || p_titulo
        );
      ELSE
        v_mal := v_mal + 1;
        DBMS_OUTPUT.PUT_LINE(
          'FALLO  BLOQUEADO  ' || p_titulo || ' -> ' || SQLERRM
        );
      END IF;
  END negar;
BEGIN
  permitir(
    'consultar catálogo público de comercios',
    'SELECT COUNT(*) FROM vw_comercio_publico'
  );

  permitir(
    'canjear credencial mediante el paquete',
    q'[BEGIN
         pkg_b3_integridad.pr_gestionar_credencial(
           p_codigo_verificacion => 'RV-48K2-9QX',
           p_nuevo_estado        => 'canjeado',
           p_fecha_hora_uso      => TO_DATE(
             '2026-12-20 11:15',
             'YYYY-MM-DD HH24:MI'
           )
         );
       END;]'
  );

  negar(
    'consultar credenciales directamente',
    'SELECT COUNT(*) FROM credencial_digital'
  );

  negar(
    'actualizar credencial directamente',
    q'[UPDATE credencial_digital
       SET estado = 'cancelado'
       WHERE codigo_verificacion = 'RV-48K2-9QX']'
  );

  negar(
    'modificar instituciones',
    q'[DELETE FROM institucion
       WHERE rif_institucion = 'G-20001234-1']'
  );

  DBMS_OUTPUT.PUT_LINE(
    'Resumen APP_COMERCIO: ' || v_ok || ' correctas, ' ||
    v_mal || ' con fallo.'
  );

  IF v_mal > 0 THEN
    RAISE_APPLICATION_ERROR(-20999, 'Fallaron pruebas de seguridad de comercio.');
  END IF;
END;
/

-- ======================= 3. GUÍA =======================
CONNECT app_guia/&CLAVE_DEMO@&DSN
ALTER SESSION SET CURRENT_SCHEMA = rutas;
SET SERVEROUTPUT ON SIZE UNLIMITED
PROMPT === APP_GUIA (ROL_GUIA) ===

DECLARE
  v_ok  PLS_INTEGER := 0;
  v_mal PLS_INTEGER := 0;

  PROCEDURE permitir(p_titulo VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    ROLLBACK;
    v_ok := v_ok + 1;
    DBMS_OUTPUT.PUT_LINE('OK     PERMITIDO  ' || p_titulo);
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      v_mal := v_mal + 1;
      DBMS_OUTPUT.PUT_LINE(
        'FALLO  PERMITIDO  ' || p_titulo || ' -> ' || SQLERRM
      );
  END permitir;

  PROCEDURE negar(p_titulo VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    ROLLBACK;
    v_mal := v_mal + 1;
    DBMS_OUTPUT.PUT_LINE(
      'FALLO  BLOQUEADO  ' || p_titulo || ' -> operación permitida'
    );
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;

      IF SQLCODE IN (-1031, -942, -6550, -41900) THEN
        v_ok := v_ok + 1;
        DBMS_OUTPUT.PUT_LINE(
          'OK     BLOQUEADO  ' || p_titulo
        );
      ELSE
        v_mal := v_mal + 1;
        DBMS_OUTPUT.PUT_LINE(
          'FALLO  BLOQUEADO  ' || p_titulo || ' -> ' || SQLERRM
        );
      END IF;
  END negar;
BEGIN
  permitir(
    'consultar perfil profesional',
    'SELECT COUNT(*) FROM guia_o_baquiano'
  );

  permitir(
    'consultar experiencias',
    'SELECT COUNT(*) FROM experiencia_promocional'
  );

  negar(
    'modificar visitantes',
    q'[UPDATE visitante
       SET nombres = 'Hack'
       WHERE numero_documento = 'V-28456123']'
  );

  negar(
    'actualizar credencial directamente',
    q'[UPDATE credencial_digital
       SET estado = 'canjeado'
       WHERE codigo_verificacion = 'RV-77M4-2LP']'
  );

  negar(
    'modificar perfil profesional directamente',
    q'[UPDATE guia_o_baquiano
       SET tarifa_horaria = 999
       WHERE codigo_licencia = 'G-0231'
         AND rtn = 'RTN-04512']'
  );

  DBMS_OUTPUT.PUT_LINE(
    'Resumen APP_GUIA: ' || v_ok || ' correctas, ' ||
    v_mal || ' con fallo.'
  );

  IF v_mal > 0 THEN
    RAISE_APPLICATION_ERROR(-20999, 'Fallaron pruebas de seguridad de guía.');
  END IF;
END;
/

-- ======================= 4. INSTITUCIÓN =======================
CONNECT app_institucion/&CLAVE_DEMO@&DSN
ALTER SESSION SET CURRENT_SCHEMA = rutas;
SET SERVEROUTPUT ON SIZE UNLIMITED
PROMPT === APP_INSTITUCION (ROL_INSTITUCION) ===

DECLARE
  v_ok  PLS_INTEGER := 0;
  v_mal PLS_INTEGER := 0;

  PROCEDURE permitir(p_titulo VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    ROLLBACK;
    v_ok := v_ok + 1;
    DBMS_OUTPUT.PUT_LINE('OK     PERMITIDO  ' || p_titulo);
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      v_mal := v_mal + 1;
      DBMS_OUTPUT.PUT_LINE(
        'FALLO  PERMITIDO  ' || p_titulo || ' -> ' || SQLERRM
      );
  END permitir;

  PROCEDURE negar(p_titulo VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    ROLLBACK;
    v_mal := v_mal + 1;
    DBMS_OUTPUT.PUT_LINE(
      'FALLO  BLOQUEADO  ' || p_titulo || ' -> operación permitida'
    );
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;

      IF SQLCODE IN (-1031, -942, -6550, -41900) THEN
        v_ok := v_ok + 1;
        DBMS_OUTPUT.PUT_LINE(
          'OK     BLOQUEADO  ' || p_titulo
        );
      ELSE
        v_mal := v_mal + 1;
        DBMS_OUTPUT.PUT_LINE(
          'FALLO  BLOQUEADO  ' || p_titulo || ' -> ' || SQLERRM
        );
      END IF;
  END negar;
BEGIN
  permitir(
    'consultar instituciones',
    'SELECT COUNT(*) FROM institucion'
  );

  permitir(
    'consultar funcionarios',
    'SELECT COUNT(*) FROM funcionario_publico'
  );

  negar(
    'modificar guía',
    q'[DELETE FROM guia_o_baquiano
       WHERE codigo_licencia = 'G-0231'
         AND rtn = 'RTN-04512']'
  );

  negar(
    'consultar tabla comercio con cuenta bancaria',
    'SELECT COUNT(*) FROM comercio_o_aliado'
  );

  DBMS_OUTPUT.PUT_LINE(
    'Resumen APP_INSTITUCION: ' || v_ok || ' correctas, ' ||
    v_mal || ' con fallo.'
  );

  IF v_mal > 0 THEN
    RAISE_APPLICATION_ERROR(-20999, 'Fallaron pruebas de seguridad de institución.');
  END IF;
END;
/

-- ======================= 5. ENTE DE TURISMO =======================
CONNECT app_ente/&CLAVE_DEMO@&DSN
ALTER SESSION SET CURRENT_SCHEMA = rutas;
SET SERVEROUTPUT ON SIZE UNLIMITED
PROMPT === APP_ENTE (ROL_ENTE_TURISMO) ===

DECLARE
  v_ok  PLS_INTEGER := 0;
  v_mal PLS_INTEGER := 0;

  PROCEDURE permitir(p_titulo VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    ROLLBACK;
    v_ok := v_ok + 1;
    DBMS_OUTPUT.PUT_LINE('OK     PERMITIDO  ' || p_titulo);
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      v_mal := v_mal + 1;
      DBMS_OUTPUT.PUT_LINE(
        'FALLO  PERMITIDO  ' || p_titulo || ' -> ' || SQLERRM
      );
  END permitir;

  PROCEDURE negar(p_titulo VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    ROLLBACK;
    v_mal := v_mal + 1;
    DBMS_OUTPUT.PUT_LINE(
      'FALLO  BLOQUEADO  ' || p_titulo || ' -> operación permitida'
    );
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;

      IF SQLCODE IN (-1031, -942, -6550, -41900) THEN
        v_ok := v_ok + 1;
        DBMS_OUTPUT.PUT_LINE(
          'OK     BLOQUEADO  ' || p_titulo
        );
      ELSE
        v_mal := v_mal + 1;
        DBMS_OUTPUT.PUT_LINE(
          'FALLO  BLOQUEADO  ' || p_titulo || ' -> ' || SQLERRM
        );
      END IF;
  END negar;
BEGIN
  permitir(
    'consultar guías',
    'SELECT COUNT(*) FROM guia_o_baquiano'
  );

  permitir(
    'consultar credenciales',
    'SELECT COUNT(*) FROM credencial_digital'
  );

  permitir(
    'consultar catálogo público de comercios',
    'SELECT COUNT(*) FROM vw_comercio_publico'
  );

  negar(
    'insertar visitante',
    q'[INSERT INTO visitante VALUES (
         'cédula',
         'V-00000001',
         'Test',
         'Test',
         'Venezuela',
         'Español',
         NULL,
         NULL,
         NULL
       )]'
  );

  negar(
    'consultar tabla comercio con cuenta bancaria',
    'SELECT COUNT(*) FROM comercio_o_aliado'
  );

  DBMS_OUTPUT.PUT_LINE(
    'Resumen APP_ENTE: ' || v_ok || ' correctas, ' ||
    v_mal || ' con fallo.'
  );

  IF v_mal > 0 THEN
    RAISE_APPLICATION_ERROR(-20999, 'Fallaron pruebas de seguridad del ente.');
  END IF;
END;
/
