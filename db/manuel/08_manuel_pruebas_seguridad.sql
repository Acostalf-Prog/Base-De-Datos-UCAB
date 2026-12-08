-- =====================================================================
-- RutasVenezuela · Segunda Entrega · Sistemas de Bases de Datos (UCAB)
-- Script 08 · Pruebas de seguridad lógica del Bloque 1
-- Autoría: Manuel Enrique De Ponte
--
-- Qué hace: se conecta, una por una, con las cuentas APP_VISITANTE, APP_INSTITUCION,
--   APP_ENTE y APP_ADMINISTRADOR (creadas por el script 06) y comprueba dos cosas:
--     * PERMITIDO: lo que el rol necesita hacer funciona.
--     * BLOQUEADO: lo que el rol NO debe hacer es rechazado por Oracle
--       (ORA-41900 «missing ... privilege», el error de Oracle 23ai para DML sin permiso;
--       ORA-01031 privilegios insuficientes; ORA-00942 objeto no visible; o PLS-00201
--       cuando falta el EXECUTE sobre el paquete).
--   Todo cambio de prueba se revierte con ROLLBACK: no queda nada en la base.
-- Cuándo: DESPUÉS de los scripts 01, 04, 05 y 06. Se ejecuta con cualquier cuenta que
--   pueda conectarse (por ejemplo, RUTAS); el script cambia de cuenta con CONNECT.
--     docker exec -e NLS_LANG=.AL32UTF8 oracle-rutas sqlplus -s rutas/<clave>@//localhost:1521/FREEPDB1 "@/tmp/08.sql"
-- La clave de las cuentas APP_* debe coincidir con CLAVE_DEMO del script 06.
-- =====================================================================

SET DEFINE ON
DEFINE clave_demo = Rutas_App_2026
DEFINE dsn = //localhost:1521/FREEPDB1
SET FEEDBACK OFF

-- ======================= 1. VISITANTE =======================
CONNECT app_visitante/&clave_demo@&dsn
SET SERVEROUTPUT ON SIZE UNLIMITED
ALTER SESSION SET CURRENT_SCHEMA = rutas;
PROMPT
PROMPT === APP_VISITANTE (rol_visitante) ===
DECLARE
  v_ok PLS_INTEGER := 0; v_mal PLS_INTEGER := 0;
  PROCEDURE permitir(p_titulo VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql; ROLLBACK;
    v_ok := v_ok + 1; DBMS_OUTPUT.PUT_LINE('OK     PERMITIDO  ' || p_titulo);
  EXCEPTION WHEN OTHERS THEN
    v_mal := v_mal + 1; DBMS_OUTPUT.PUT_LINE('FALLO  PERMITIDO  ' || p_titulo || '  ->  ' || SQLERRM);
  END;
  PROCEDURE negar(p_titulo VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql; ROLLBACK;
    v_mal := v_mal + 1; DBMS_OUTPUT.PUT_LINE('FALLO  BLOQUEADO  ' || p_titulo || '  ->  la operación NO fue bloqueada');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE IN (-1031, -942, -6550, -41900) THEN
      v_ok := v_ok + 1; DBMS_OUTPUT.PUT_LINE('OK     BLOQUEADO  ' || p_titulo || '  ->  ' || SUBSTR(SQLERRM, 1, 60));
    ELSE
      v_mal := v_mal + 1; DBMS_OUTPUT.PUT_LINE('FALLO  BLOQUEADO  ' || p_titulo || '  ->  error inesperado: ' || SQLERRM);
    END IF;
  END;
BEGIN
  permitir('consultar hitos', 'SELECT COUNT(*) FROM hito');
  permitir('consultar eventos y anclajes', 'SELECT COUNT(*) FROM evento e, anclaje_de_ra a');
  permitir('consultar evaluaciones', 'SELECT COUNT(*) FROM evaluacion');
  negar('insertar un evento',
        q'[INSERT INTO evento VALUES ('Miranda','Chacao','Chacao','Plaza Francia de Altamira','Evento de prueba',DATE '2027-01-01',DATE '2027-01-02')]');
  negar('cambiar el estado operativo de un hito',
        q'[UPDATE hito SET estado_operativo = 'disponible' WHERE nombre_hito = 'Plaza Francia de Altamira']');
  negar('borrar un hito', q'[DELETE FROM hito WHERE nombre_hito = 'Plaza Francia de Altamira']');
  negar('borrar un territorio', q'[DELETE FROM estado WHERE nombre_estado = 'Lara']');
  negar('usar el paquete PKG_HITO',
        q'[BEGIN pkg_hito.eliminar('Miranda','Chacao','Chacao','Plaza Francia de Altamira'); END;]');
  negar('usar el paquete PKG_CATEGORIA (cambio de nombre de categorías)',
        q'[BEGIN pkg_categoria.renombrar('Plaza','Plaza renombrada'); END;]');
  negar('ver la custodia de los hitos', 'SELECT COUNT(*) FROM custodia');
  negar('ver la auditoría de reglas', 'SELECT COUNT(*) FROM v_b1_violaciones');
  DBMS_OUTPUT.PUT_LINE('Resumen APP_VISITANTE: ' || v_ok || ' correctas, ' || v_mal || ' con fallo.');
END;
/

-- ======================= 2. INSTITUCIÓN PATRIMONIAL =======================
CONNECT app_institucion/&clave_demo@&dsn
SET SERVEROUTPUT ON SIZE UNLIMITED
ALTER SESSION SET CURRENT_SCHEMA = rutas;
PROMPT
PROMPT === APP_INSTITUCION (rol_institucion) ===
DECLARE
  v_ok PLS_INTEGER := 0; v_mal PLS_INTEGER := 0;
  PROCEDURE permitir(p_titulo VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql; ROLLBACK;
    v_ok := v_ok + 1; DBMS_OUTPUT.PUT_LINE('OK     PERMITIDO  ' || p_titulo);
  EXCEPTION WHEN OTHERS THEN
    v_mal := v_mal + 1; DBMS_OUTPUT.PUT_LINE('FALLO  PERMITIDO  ' || p_titulo || '  ->  ' || SQLERRM);
  END;
  PROCEDURE negar(p_titulo VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql; ROLLBACK;
    v_mal := v_mal + 1; DBMS_OUTPUT.PUT_LINE('FALLO  BLOQUEADO  ' || p_titulo || '  ->  la operación NO fue bloqueada');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE IN (-1031, -942, -6550, -41900) THEN
      v_ok := v_ok + 1; DBMS_OUTPUT.PUT_LINE('OK     BLOQUEADO  ' || p_titulo || '  ->  ' || SUBSTR(SQLERRM, 1, 60));
    ELSE
      v_mal := v_mal + 1; DBMS_OUTPUT.PUT_LINE('FALLO  BLOQUEADO  ' || p_titulo || '  ->  error inesperado: ' || SQLERRM);
    END IF;
  END;
BEGIN
  permitir('consultar hitos y custodia', 'SELECT COUNT(*) FROM hito h, custodia c');
  permitir('consultar la auditoría de reglas', 'SELECT COUNT(*) FROM v_b1_violaciones');
  permitir('cambiar el estado operativo de un hito',
           q'[UPDATE hito SET estado_operativo = 'en restauración' WHERE nombre_hito = 'Plaza Francia de Altamira']');
  permitir('corregir coordenadas y elevación de un hito',
           q'[UPDATE hito SET latitud = 10.4968, longitud = -66.8530, elevacion = 905 WHERE nombre_hito = 'Plaza Francia de Altamira']');
  permitir('crear un evento',
           q'[INSERT INTO evento VALUES ('Miranda','Chacao','Chacao','Plaza Francia de Altamira','Evento de prueba',DATE '2027-01-01',DATE '2027-01-02')]');
  permitir('registrar un hito por PKG_HITO',
           q'[BEGIN pkg_hito.registrar('Miranda','Chacao','Chacao','Hito de prueba institución',10.4967,-66.8529,900,'disponible',1,'Plaza',NULL); END;]');
  negar('cambiar libre_acceso con UPDATE directo (debe usar PKG_HITO)',
        q'[UPDATE hito SET libre_acceso = 0 WHERE nombre_hito = 'Plaza Francia de Altamira']');
  negar('borrar un hito con DELETE directo (debe usar PKG_HITO)',
        q'[DELETE FROM hito WHERE nombre_hito = 'Plaza Francia de Altamira']');
  negar('borrar categorías de un hito con DELETE directo',
        q'[DELETE FROM clasifica WHERE nombre_hito = 'Plaza Francia de Altamira']');
  negar('modificar horarios con DELETE directo', q'[DELETE FROM hito_horario_visita]');
  negar('crear una categoría nueva', q'[INSERT INTO categoria VALUES ('Categoría de prueba')]');
  negar('modificar el territorio', q'[UPDATE estado SET nombre_estado = nombre_estado]');
  negar('usar el paquete PKG_CATEGORIA (cambio de nombre de categorías)',
        q'[BEGIN pkg_categoria.renombrar('Plaza','Plaza renombrada'); END;]');
  DBMS_OUTPUT.PUT_LINE('Resumen APP_INSTITUCION: ' || v_ok || ' correctas, ' || v_mal || ' con fallo.');
END;
/

-- ======================= 3. ENTE DE TURISMO =======================
CONNECT app_ente/&clave_demo@&dsn
SET SERVEROUTPUT ON SIZE UNLIMITED
ALTER SESSION SET CURRENT_SCHEMA = rutas;
PROMPT
PROMPT === APP_ENTE (rol_ente_turismo) ===
DECLARE
  v_ok PLS_INTEGER := 0; v_mal PLS_INTEGER := 0;
  PROCEDURE permitir(p_titulo VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql; ROLLBACK;
    v_ok := v_ok + 1; DBMS_OUTPUT.PUT_LINE('OK     PERMITIDO  ' || p_titulo);
  EXCEPTION WHEN OTHERS THEN
    v_mal := v_mal + 1; DBMS_OUTPUT.PUT_LINE('FALLO  PERMITIDO  ' || p_titulo || '  ->  ' || SQLERRM);
  END;
  PROCEDURE negar(p_titulo VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql; ROLLBACK;
    v_mal := v_mal + 1; DBMS_OUTPUT.PUT_LINE('FALLO  BLOQUEADO  ' || p_titulo || '  ->  la operación NO fue bloqueada');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE IN (-1031, -942, -6550, -41900) THEN
      v_ok := v_ok + 1; DBMS_OUTPUT.PUT_LINE('OK     BLOQUEADO  ' || p_titulo || '  ->  ' || SUBSTR(SQLERRM, 1, 60));
    ELSE
      v_mal := v_mal + 1; DBMS_OUTPUT.PUT_LINE('FALLO  BLOQUEADO  ' || p_titulo || '  ->  error inesperado: ' || SQLERRM);
    END IF;
  END;
BEGIN
  permitir('consultar hitos, custodia y evaluaciones', 'SELECT COUNT(*) FROM hito h, custodia c, evaluacion e');
  permitir('consultar la auditoría de reglas', 'SELECT COUNT(*) FROM v_b1_violaciones');
  negar('insertar un evento',
        q'[INSERT INTO evento VALUES ('Miranda','Chacao','Chacao','Plaza Francia de Altamira','Evento de prueba',DATE '2027-01-01',DATE '2027-01-02')]');
  negar('cambiar el estado operativo de un hito',
        q'[UPDATE hito SET estado_operativo = 'disponible' WHERE nombre_hito = 'Plaza Francia de Altamira']');
  negar('usar el paquete PKG_HITO',
        q'[BEGIN pkg_hito.eliminar('Miranda','Chacao','Chacao','Plaza Francia de Altamira'); END;]');
  negar('usar el paquete PKG_CATEGORIA (cambio de nombre de categorías)',
        q'[BEGIN pkg_categoria.renombrar('Plaza','Plaza renombrada'); END;]');
  negar('insertar una evaluación', q'[INSERT INTO evaluacion VALUES ('X',SYSDATE,'x',0,5,5,'V','1',1)]');
  DBMS_OUTPUT.PUT_LINE('Resumen APP_ENTE: ' || v_ok || ' correctas, ' || v_mal || ' con fallo.');
END;
/

-- ======================= 4. ADMINISTRADOR DE LA PLATAFORMA (F-08 · CRUD-08) =======================
CONNECT app_administrador/&clave_demo@&dsn
SET SERVEROUTPUT ON SIZE UNLIMITED
ALTER SESSION SET CURRENT_SCHEMA = rutas;
PROMPT
PROMPT === APP_ADMINISTRADOR (rol_administrador) ===
DECLARE
  v_ok PLS_INTEGER := 0; v_mal PLS_INTEGER := 0;
  PROCEDURE permitir(p_titulo VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql; ROLLBACK;
    v_ok := v_ok + 1; DBMS_OUTPUT.PUT_LINE('OK     PERMITIDO  ' || p_titulo);
  EXCEPTION WHEN OTHERS THEN
    v_mal := v_mal + 1; DBMS_OUTPUT.PUT_LINE('FALLO  PERMITIDO  ' || p_titulo || '  ->  ' || SQLERRM);
  END;
  PROCEDURE negar(p_titulo VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql; ROLLBACK;
    v_mal := v_mal + 1; DBMS_OUTPUT.PUT_LINE('FALLO  BLOQUEADO  ' || p_titulo || '  ->  la operación NO fue bloqueada');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE IN (-1031, -942, -6550, -41900) THEN
      v_ok := v_ok + 1; DBMS_OUTPUT.PUT_LINE('OK     BLOQUEADO  ' || p_titulo || '  ->  ' || SUBSTR(SQLERRM, 1, 60));
    ELSE
      v_mal := v_mal + 1; DBMS_OUTPUT.PUT_LINE('FALLO  BLOQUEADO  ' || p_titulo || '  ->  error inesperado: ' || SQLERRM);
    END IF;
  END;
  -- Un registro con dependientes NO se borra: lo impide la clave foránea (ORA-02292), no el permiso.
  PROCEDURE con_dependientes(p_titulo VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql; ROLLBACK;
    v_mal := v_mal + 1; DBMS_OUTPUT.PUT_LINE('FALLO  DEPENDIENTES  ' || p_titulo || '  ->  se borró un registro con dependientes');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = -2292 THEN
      v_ok := v_ok + 1; DBMS_OUTPUT.PUT_LINE('OK     DEPENDIENTES  ' || p_titulo || '  ->  ' || SUBSTR(SQLERRM, 1, 70));
    ELSE
      v_mal := v_mal + 1; DBMS_OUTPUT.PUT_LINE('FALLO  DEPENDIENTES  ' || p_titulo || '  ->  error inesperado: ' || SQLERRM);
    END IF;
  END;
  -- Una regla de negocio del paquete (ORA-20001) impide la operación.
  PROCEDURE regla(p_titulo VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql; ROLLBACK;
    v_mal := v_mal + 1; DBMS_OUTPUT.PUT_LINE('FALLO  REGLA  ' || p_titulo || '  ->  la operación NO fue rechazada');
  EXCEPTION WHEN OTHERS THEN
    IF SQLCODE = -20001 THEN
      v_ok := v_ok + 1; DBMS_OUTPUT.PUT_LINE('OK     REGLA  ' || p_titulo || '  ->  ' || SUBSTR(SQLERRM, 1, 70));
    ELSE
      v_mal := v_mal + 1; DBMS_OUTPUT.PUT_LINE('FALLO  REGLA  ' || p_titulo || '  ->  error inesperado: ' || SQLERRM);
    END IF;
  END;
BEGIN
  permitir('consultar hitos, custodia y auditoría', 'SELECT COUNT(*) FROM hito h, custodia c, v_b1_violaciones v');
  permitir('consultar rutas, vías, tramos e incidencias (observatorio)',
           'SELECT COUNT(*) FROM ruta r, via v, tramo_de_via t, incidencia i, compone c, tematiza z, se_despliega d');
  permitir('consultar las instituciones que custodian', 'SELECT COUNT(*) FROM institucion');
  permitir('crear, renombrar y borrar una categoría sin dependientes',
           q'[BEGIN INSERT INTO categoria VALUES ('Categoría de prueba admin');
                    UPDATE categoria SET nombre_categoria = 'Categoría de prueba admin 2' WHERE nombre_categoria = 'Categoría de prueba admin';
                    DELETE FROM categoria WHERE nombre_categoria = 'Categoría de prueba admin 2'; END;]');
  permitir('crear, renombrar y borrar estado, municipio y parroquia sin dependientes',
           q'[BEGIN INSERT INTO estado VALUES ('Estado de prueba');
                    INSERT INTO municipio VALUES ('Estado de prueba','Municipio de prueba');
                    INSERT INTO parroquia VALUES ('Estado de prueba','Municipio de prueba','Parroquia de prueba');
                    UPDATE parroquia SET nombre_parroquia = 'Parroquia de prueba 2' WHERE nombre_estado = 'Estado de prueba';
                    DELETE FROM parroquia WHERE nombre_estado = 'Estado de prueba';
                    DELETE FROM municipio WHERE nombre_estado = 'Estado de prueba';
                    DELETE FROM estado WHERE nombre_estado = 'Estado de prueba'; END;]');
  permitir('dos municipios con el mismo nombre en estados distintos (identificación dentro del estado)',
           q'[BEGIN INSERT INTO estado VALUES ('Estado de prueba A'); INSERT INTO estado VALUES ('Estado de prueba B');
                    INSERT INTO municipio VALUES ('Estado de prueba A','Sucre'); INSERT INTO municipio VALUES ('Estado de prueba B','Sucre'); END;]');
  con_dependientes('borrar una parroquia que tiene hitos',
                   q'[DELETE FROM parroquia WHERE nombre_estado = 'Distrito Capital' AND nombre_municipio = 'Libertador' AND nombre_parroquia = 'Catedral']');
  con_dependientes('borrar una categoría que clasifica hitos', q'[DELETE FROM categoria WHERE nombre_categoria = 'Plaza']');
  con_dependientes('borrar un estado que tiene municipios', q'[DELETE FROM estado WHERE nombre_estado = 'Distrito Capital']');
  permitir('cambiar el nombre de una categoría con hitos y rutas con PKG_CATEGORIA (reasigna Clasifica y Tematiza)',
           q'[DECLARE v_h NUMBER; v_r NUMBER; v_h2 NUMBER; v_r2 NUMBER; v_viejo NUMBER; v_tot NUMBER; v_fin NUMBER;
              BEGIN
                SELECT COUNT(*) INTO v_h FROM clasifica WHERE nombre_categoria = 'Plaza';
                SELECT COUNT(*) INTO v_r FROM tematiza  WHERE nombre_categoria = 'Plaza';
                SELECT COUNT(*) INTO v_tot FROM categoria;
                IF v_h = 0 THEN RAISE_APPLICATION_ERROR(-20999, 'La prueba necesita una categoría con hitos'); END IF;
                pkg_categoria.renombrar('Plaza', 'Plaza renombrada');
                SELECT COUNT(*) INTO v_h2    FROM clasifica WHERE nombre_categoria = 'Plaza renombrada';
                SELECT COUNT(*) INTO v_r2    FROM tematiza  WHERE nombre_categoria = 'Plaza renombrada';
                SELECT COUNT(*) INTO v_viejo FROM categoria WHERE nombre_categoria = 'Plaza';
                IF v_h2 <> v_h OR v_r2 <> v_r THEN RAISE_APPLICATION_ERROR(-20999, 'No se reasignaron todos los dependientes'); END IF;
                IF v_viejo <> 0 THEN RAISE_APPLICATION_ERROR(-20999, 'La categoría anterior sigue existiendo'); END IF;
                SELECT COUNT(*) INTO v_fin FROM categoria;
                IF v_fin <> v_tot THEN RAISE_APPLICATION_ERROR(-20999, 'Cambió la cantidad de categorías'); END IF;
              END;]');
  regla('el paquete no permite que un nombre nuevo coincida con otra categoría (ignora tildes y mayúsculas)',
                   q'[BEGIN pkg_categoria.renombrar('Plaza', 'museo'); END;]');
  negar('insertar un evento (gestión patrimonial: es de la institución)',
        q'[INSERT INTO evento VALUES ('Miranda','Chacao','Chacao','Plaza Francia de Altamira','Evento de prueba',DATE '2027-01-01',DATE '2027-01-02')]');
  negar('cambiar el estado operativo de un hito',
        q'[UPDATE hito SET estado_operativo = 'disponible' WHERE nombre_hito = 'Plaza Francia de Altamira']');
  negar('borrar un hito', q'[DELETE FROM hito WHERE nombre_hito = 'Plaza Francia de Altamira']');
  negar('usar el paquete PKG_HITO',
        q'[BEGIN pkg_hito.eliminar('Miranda','Chacao','Chacao','Plaza Francia de Altamira'); END;]');
  negar('modificar una vía (Bloque 2)', q'[UPDATE via SET estado = 'habilitada']');
  negar('borrar incidencias (Bloque 2)', q'[DELETE FROM incidencia]');
  DBMS_OUTPUT.PUT_LINE('Resumen APP_ADMINISTRADOR: ' || v_ok || ' correctas, ' || v_mal || ' con fallo.');
END;
/
