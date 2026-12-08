-- =====================================================================
-- RutasVenezuela · Segunda Entrega · Sistemas de Bases de Datos (UCAB)
-- Script 04 · PL/SQL del Bloque 1 «Territorio, lugares y realidad aumentada»
-- Autoría: Manuel Enrique De Ponte
-- Gestor: Oracle Database Free (23ai) · Esquema de trabajo: RUTAS
-- Ejecutar DESPUÉS de los scripts 01, 02, 03 y 90.
-- Re-ejecutable: todo se crea con CREATE OR REPLACE.
--
-- Qué contiene:
--   1. Paquete PKG_HITO       -> operaciones sobre el hito (las usará la aplicación web).
--   2. Triggers de RR-02       -> libre acceso <-> horario de visita (en ambos sentidos).
--   3. Trigger de RR-33        -> todo hito conserva al menos una categoría.
--   4. Vista V_B1_VIOLACIONES  -> auditoría: lista cualquier fila que rompa RR-02 o RR-33.
--
-- Códigos de error propios (RAISE_APPLICATION_ERROR):
--   -20001  error general de validación o de uso de un procedimiento
--   -20002  RR-02  libre acceso y horario de visita
--   -20033  RR-33  todo hito tiene al menos una categoría
--
-- Por qué RR-02 y RR-33 no pueden ser un CHECK ni una clave foránea:
--   exigen mirar OTRA tabla (Hito_horario_visita, Clasifica). Oracle no permite
--   subconsultas en un CHECK, y una clave foránea sólo garantiza que el padre existe,
--   no que existan hijos. Por eso se resuelven con triggers y procedimientos.
-- =====================================================================

-- ---------- 1. Paquete PKG_HITO: especificación ----------
CREATE OR REPLACE PACKAGE pkg_hito AS

  -- Bandera interna. Sólo la activan ELIMINAR y CAMBIAR_LIBRE_ACCESO mientras borran
  -- horarios o categorías de un hito que está siendo eliminado o reconvertido,
  -- para que los triggers de RR-02 y RR-33 no bloqueen ese borrado legítimo.
  g_omitir_reglas BOOLEAN := FALSE;

  -- Registra un hito completo en una sola operación:
  --   p_categorias  'Plaza|Monumento histórico'         (al menos una; RR-33)
  --   p_horarios    '07:00-12:00|15:00-18:00'           (obligatorio si NO es de libre acceso;
  --                                                      debe ser NULL si es de libre acceso; RR-02)
  PROCEDURE registrar(
    p_estado           IN hito.nombre_estado%TYPE,
    p_municipio        IN hito.nombre_municipio%TYPE,
    p_parroquia        IN hito.nombre_parroquia%TYPE,
    p_hito             IN hito.nombre_hito%TYPE,
    p_latitud          IN hito.latitud%TYPE,
    p_longitud         IN hito.longitud%TYPE,
    p_elevacion        IN hito.elevacion%TYPE,
    p_estado_operativo IN hito.estado_operativo%TYPE,
    p_libre_acceso     IN hito.libre_acceso%TYPE,
    p_categorias       IN VARCHAR2,
    p_horarios         IN VARCHAR2 DEFAULT NULL);

  PROCEDURE agregar_horario(
    p_estado    IN hito.nombre_estado%TYPE,
    p_municipio IN hito.nombre_municipio%TYPE,
    p_parroquia IN hito.nombre_parroquia%TYPE,
    p_hito      IN hito.nombre_hito%TYPE,
    p_apertura  IN VARCHAR2,
    p_cierre    IN VARCHAR2);

  PROCEDURE quitar_horario(
    p_estado    IN hito.nombre_estado%TYPE,
    p_municipio IN hito.nombre_municipio%TYPE,
    p_parroquia IN hito.nombre_parroquia%TYPE,
    p_hito      IN hito.nombre_hito%TYPE,
    p_apertura  IN VARCHAR2,
    p_cierre    IN VARCHAR2);

  PROCEDURE agregar_categoria(
    p_estado    IN hito.nombre_estado%TYPE,
    p_municipio IN hito.nombre_municipio%TYPE,
    p_parroquia IN hito.nombre_parroquia%TYPE,
    p_hito      IN hito.nombre_hito%TYPE,
    p_categoria IN categoria.nombre_categoria%TYPE);

  PROCEDURE quitar_categoria(
    p_estado    IN hito.nombre_estado%TYPE,
    p_municipio IN hito.nombre_municipio%TYPE,
    p_parroquia IN hito.nombre_parroquia%TYPE,
    p_hito      IN hito.nombre_hito%TYPE,
    p_categoria IN categoria.nombre_categoria%TYPE);

  -- Cambia entre «libre acceso» y «con horario».
  --   p_libre = 1 : borra los horarios existentes y marca el hito como libre.
  --   p_libre = 0 : exige p_horarios (al menos uno) y marca el hito como con horario.
  PROCEDURE cambiar_libre_acceso(
    p_estado    IN hito.nombre_estado%TYPE,
    p_municipio IN hito.nombre_municipio%TYPE,
    p_parroquia IN hito.nombre_parroquia%TYPE,
    p_hito      IN hito.nombre_hito%TYPE,
    p_libre     IN hito.libre_acceso%TYPE,
    p_horarios  IN VARCHAR2 DEFAULT NULL);

  -- Elimina el hito y todo lo que depende de él dentro del Bloque 1
  -- (categorías, horarios, eventos, anclaje de RA, custodias) y su clave de Objeto_evaluable.
  -- Se rechaza si el hito tiene evaluaciones o es referenciado por otros bloques.
  PROCEDURE eliminar(
    p_estado    IN hito.nombre_estado%TYPE,
    p_municipio IN hito.nombre_municipio%TYPE,
    p_parroquia IN hito.nombre_parroquia%TYPE,
    p_hito      IN hito.nombre_hito%TYPE);

END pkg_hito;
/

-- ---------- 2. Triggers de RR-02 (libre acceso <-> horario de visita) ----------
-- RR-02: un hito de libre acceso NO tiene horarios; un hito que no es de libre acceso tiene AL MENOS uno.

-- 2.a Al insertar o modificar un horario: el hito no puede ser de libre acceso.
--     Al borrar o modificar un horario: el hito con horario no puede quedarse sin ninguno.
--     Se usa un trigger COMPUESTO porque, fila por fila, Oracle no permite consultar la tabla
--     que se está modificando (error «tabla mutante», ORA-04091). Las filas afectadas se anotan
--     durante la sentencia y se verifican AL TERMINAR la sentencia, cuando ya sí se puede consultar.
CREATE OR REPLACE TRIGGER trg_horario_hito_rr02
FOR INSERT OR UPDATE OR DELETE ON hito_horario_visita
COMPOUND TRIGGER

  TYPE t_clave IS RECORD (
    estado    hito_horario_visita.nombre_estado%TYPE,
    municipio hito_horario_visita.nombre_municipio%TYPE,
    parroquia hito_horario_visita.nombre_parroquia%TYPE,
    nombre    hito_horario_visita.nombre_hito%TYPE);
  TYPE t_claves IS TABLE OF t_clave INDEX BY PLS_INTEGER;
  g_claves t_claves;

  BEFORE EACH ROW IS
    v_libres PLS_INTEGER;
  BEGIN
    IF INSERTING OR UPDATING THEN
      SELECT COUNT(*) INTO v_libres
        FROM hito h
       WHERE h.nombre_estado    = :NEW.nombre_estado
         AND h.nombre_municipio = :NEW.nombre_municipio
         AND h.nombre_parroquia = :NEW.nombre_parroquia
         AND h.nombre_hito      = :NEW.nombre_hito
         AND h.libre_acceso     = 1;
      IF v_libres > 0 THEN
        RAISE_APPLICATION_ERROR(-20002,
          'RR-02: el hito «' || :NEW.nombre_hito ||
          '» es de libre acceso y no puede tener horario de visita.');
      END IF;
    END IF;
  END BEFORE EACH ROW;

  AFTER EACH ROW IS
    v_i PLS_INTEGER;
  BEGIN
    IF DELETING OR UPDATING THEN
      v_i := g_claves.COUNT + 1;
      g_claves(v_i).estado    := :OLD.nombre_estado;
      g_claves(v_i).municipio := :OLD.nombre_municipio;
      g_claves(v_i).parroquia := :OLD.nombre_parroquia;
      g_claves(v_i).nombre    := :OLD.nombre_hito;
    END IF;
  END AFTER EACH ROW;

  AFTER STATEMENT IS
    v_faltan PLS_INTEGER;
    v_est    hito.nombre_estado%TYPE;
    v_mun    hito.nombre_municipio%TYPE;
    v_par    hito.nombre_parroquia%TYPE;
    v_hito   hito.nombre_hito%TYPE;
  BEGIN
    IF NOT pkg_hito.g_omitir_reglas THEN
      FOR i IN 1 .. g_claves.COUNT LOOP
        v_est  := g_claves(i).estado;
        v_mun  := g_claves(i).municipio;
        v_par  := g_claves(i).parroquia;
        v_hito := g_claves(i).nombre;
        SELECT COUNT(*) INTO v_faltan
          FROM hito h
         WHERE h.nombre_estado    = v_est
           AND h.nombre_municipio = v_mun
           AND h.nombre_parroquia = v_par
           AND h.nombre_hito      = v_hito
           AND h.libre_acceso     = 0
           AND NOT EXISTS (SELECT 1
                             FROM hito_horario_visita s
                            WHERE s.nombre_estado    = h.nombre_estado
                              AND s.nombre_municipio = h.nombre_municipio
                              AND s.nombre_parroquia = h.nombre_parroquia
                              AND s.nombre_hito      = h.nombre_hito);
        IF v_faltan > 0 THEN
          RAISE_APPLICATION_ERROR(-20002,
            'RR-02: el hito «' || v_hito ||
            '» no es de libre acceso y debe conservar al menos un horario de visita.');
        END IF;
      END LOOP;
    END IF;
  END AFTER STATEMENT;

END trg_horario_hito_rr02;
/

-- 2.b Al marcar un hito como de libre acceso: no puede tener horarios registrados.
CREATE OR REPLACE TRIGGER trg_hito_libre_rr02
BEFORE UPDATE OF libre_acceso ON hito
FOR EACH ROW
WHEN (NEW.libre_acceso = 1)
DECLARE
  v_horarios PLS_INTEGER;
BEGIN
  SELECT COUNT(*) INTO v_horarios
    FROM hito_horario_visita s
   WHERE s.nombre_estado    = :NEW.nombre_estado
     AND s.nombre_municipio = :NEW.nombre_municipio
     AND s.nombre_parroquia = :NEW.nombre_parroquia
     AND s.nombre_hito      = :NEW.nombre_hito;
  IF v_horarios > 0 THEN
    RAISE_APPLICATION_ERROR(-20002,
      'RR-02: el hito «' || :NEW.nombre_hito ||
      '» todavía tiene horarios de visita; elimínelos antes de marcarlo como de libre acceso.');
  END IF;
END;
/

-- ---------- 3. Trigger de RR-33 (todo hito conserva al menos una categoría) ----------
-- Impide dejar a un hito sin categorías al borrar o reasignar filas de Clasifica.
-- (El alta del hito con su primera categoría la garantiza PKG_HITO.REGISTRAR; la vista
--  V_B1_VIOLACIONES detecta cualquier hito creado por otra vía sin categoría.)
CREATE OR REPLACE TRIGGER trg_clasifica_rr33
FOR UPDATE OR DELETE ON clasifica
COMPOUND TRIGGER

  TYPE t_clave IS RECORD (
    estado    clasifica.nombre_estado%TYPE,
    municipio clasifica.nombre_municipio%TYPE,
    parroquia clasifica.nombre_parroquia%TYPE,
    nombre    clasifica.nombre_hito%TYPE);
  TYPE t_claves IS TABLE OF t_clave INDEX BY PLS_INTEGER;
  g_claves t_claves;

  AFTER EACH ROW IS
    v_i PLS_INTEGER;
  BEGIN
    v_i := g_claves.COUNT + 1;
    g_claves(v_i).estado    := :OLD.nombre_estado;
    g_claves(v_i).municipio := :OLD.nombre_municipio;
    g_claves(v_i).parroquia := :OLD.nombre_parroquia;
    g_claves(v_i).nombre    := :OLD.nombre_hito;
  END AFTER EACH ROW;

  AFTER STATEMENT IS
    v_faltan PLS_INTEGER;
    v_est    hito.nombre_estado%TYPE;
    v_mun    hito.nombre_municipio%TYPE;
    v_par    hito.nombre_parroquia%TYPE;
    v_hito   hito.nombre_hito%TYPE;
  BEGIN
    IF NOT pkg_hito.g_omitir_reglas THEN
      FOR i IN 1 .. g_claves.COUNT LOOP
        v_est  := g_claves(i).estado;
        v_mun  := g_claves(i).municipio;
        v_par  := g_claves(i).parroquia;
        v_hito := g_claves(i).nombre;
        SELECT COUNT(*) INTO v_faltan
          FROM hito h
         WHERE h.nombre_estado    = v_est
           AND h.nombre_municipio = v_mun
           AND h.nombre_parroquia = v_par
           AND h.nombre_hito      = v_hito
           AND NOT EXISTS (SELECT 1
                             FROM clasifica c
                            WHERE c.nombre_estado    = h.nombre_estado
                              AND c.nombre_municipio = h.nombre_municipio
                              AND c.nombre_parroquia = h.nombre_parroquia
                              AND c.nombre_hito      = h.nombre_hito);
        IF v_faltan > 0 THEN
          RAISE_APPLICATION_ERROR(-20033,
            'RR-33: el hito «' || v_hito || '» debe conservar al menos una categoría.');
        END IF;
      END LOOP;
    END IF;
  END AFTER STATEMENT;

END trg_clasifica_rr33;
/

-- ---------- 4. Cuerpo del paquete PKG_HITO ----------
CREATE OR REPLACE PACKAGE BODY pkg_hito AS

  -- Inserta los horarios de un texto 'HH:MM-HH:MM|HH:MM-HH:MM'.
  PROCEDURE insertar_horarios(
    p_estado    IN hito.nombre_estado%TYPE,
    p_municipio IN hito.nombre_municipio%TYPE,
    p_parroquia IN hito.nombre_parroquia%TYPE,
    p_hito      IN hito.nombre_hito%TYPE,
    p_horarios  IN VARCHAR2) IS
    v_pieza VARCHAR2(50);
    v_i     PLS_INTEGER := 1;
  BEGIN
    LOOP
      v_pieza := TRIM(REGEXP_SUBSTR(p_horarios, '[^|]+', 1, v_i));
      EXIT WHEN v_pieza IS NULL;
      IF NOT REGEXP_LIKE(v_pieza, '^[0-9]{2}:[0-9]{2}-[0-9]{2}:[0-9]{2}$') THEN
        RAISE_APPLICATION_ERROR(-20001,
          'Formato de horario inválido: «' || v_pieza || '». Use HH:MM-HH:MM.');
      END IF;
      INSERT INTO hito_horario_visita
        (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, hora_apertura, hora_cierre)
      VALUES
        (p_estado, p_municipio, p_parroquia, p_hito, SUBSTR(v_pieza, 1, 5), SUBSTR(v_pieza, 7, 5));
      v_i := v_i + 1;
    END LOOP;
  END insertar_horarios;

  PROCEDURE registrar(
    p_estado           IN hito.nombre_estado%TYPE,
    p_municipio        IN hito.nombre_municipio%TYPE,
    p_parroquia        IN hito.nombre_parroquia%TYPE,
    p_hito             IN hito.nombre_hito%TYPE,
    p_latitud          IN hito.latitud%TYPE,
    p_longitud         IN hito.longitud%TYPE,
    p_elevacion        IN hito.elevacion%TYPE,
    p_estado_operativo IN hito.estado_operativo%TYPE,
    p_libre_acceso     IN hito.libre_acceso%TYPE,
    p_categorias       IN VARCHAR2,
    p_horarios         IN VARCHAR2 DEFAULT NULL) IS
    v_id_obj objeto_evaluable.id_objeto_evaluable%TYPE;
    v_cat    categoria.nombre_categoria%TYPE;
    v_i      PLS_INTEGER := 1;
    v_total  PLS_INTEGER := 0;
  BEGIN
    IF p_libre_acceso IS NULL OR p_libre_acceso NOT IN (0, 1) THEN
      RAISE_APPLICATION_ERROR(-20001, 'libre_acceso debe ser 0 (con horario) o 1 (libre acceso).');
    END IF;
    IF TRIM(p_categorias) IS NULL THEN
      RAISE_APPLICATION_ERROR(-20033, 'RR-33: todo hito debe tener al menos una categoría.');
    END IF;
    IF p_libre_acceso = 1 AND TRIM(p_horarios) IS NOT NULL THEN
      RAISE_APPLICATION_ERROR(-20002, 'RR-02: un hito de libre acceso no puede tener horario de visita.');
    END IF;
    IF p_libre_acceso = 0 AND TRIM(p_horarios) IS NULL THEN
      RAISE_APPLICATION_ERROR(-20002, 'RR-02: un hito que no es de libre acceso necesita al menos un horario de visita.');
    END IF;

    -- Clave sustituta de la categoría Objeto_evaluable (RR-34: cada una pertenece a un solo hito).
    INSERT INTO objeto_evaluable (id_objeto_evaluable) VALUES (NULL)
      RETURNING id_objeto_evaluable INTO v_id_obj;

    INSERT INTO hito
      (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito,
       latitud, longitud, elevacion, estado_operativo, libre_acceso, id_objeto_evaluable)
    VALUES
      (p_estado, p_municipio, p_parroquia, p_hito,
       p_latitud, p_longitud, p_elevacion, p_estado_operativo, p_libre_acceso, v_id_obj);

    -- Categorías 'A|B|C'
    LOOP
      v_cat := TRIM(REGEXP_SUBSTR(p_categorias, '[^|]+', 1, v_i));
      EXIT WHEN v_cat IS NULL;
      INSERT INTO clasifica
        (nombre_categoria, nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito)
      VALUES
        (v_cat, p_estado, p_municipio, p_parroquia, p_hito);
      v_total := v_total + 1;
      v_i := v_i + 1;
    END LOOP;
    IF v_total = 0 THEN
      RAISE_APPLICATION_ERROR(-20033, 'RR-33: todo hito debe tener al menos una categoría.');
    END IF;

    IF TRIM(p_horarios) IS NOT NULL THEN
      insertar_horarios(p_estado, p_municipio, p_parroquia, p_hito, p_horarios);
    END IF;
  END registrar;

  PROCEDURE agregar_horario(
    p_estado    IN hito.nombre_estado%TYPE,
    p_municipio IN hito.nombre_municipio%TYPE,
    p_parroquia IN hito.nombre_parroquia%TYPE,
    p_hito      IN hito.nombre_hito%TYPE,
    p_apertura  IN VARCHAR2,
    p_cierre    IN VARCHAR2) IS
  BEGIN
    -- El trigger TRG_HORARIO_HITO_RR02 rechaza el alta si el hito es de libre acceso.
    INSERT INTO hito_horario_visita
      (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, hora_apertura, hora_cierre)
    VALUES
      (p_estado, p_municipio, p_parroquia, p_hito, p_apertura, p_cierre);
  END agregar_horario;

  PROCEDURE quitar_horario(
    p_estado    IN hito.nombre_estado%TYPE,
    p_municipio IN hito.nombre_municipio%TYPE,
    p_parroquia IN hito.nombre_parroquia%TYPE,
    p_hito      IN hito.nombre_hito%TYPE,
    p_apertura  IN VARCHAR2,
    p_cierre    IN VARCHAR2) IS
  BEGIN
    -- El trigger TRG_HORARIO_HITO_RR02 rechaza el borrado del último horario de un hito con horario.
    DELETE FROM hito_horario_visita
     WHERE nombre_estado    = p_estado
       AND nombre_municipio = p_municipio
       AND nombre_parroquia = p_parroquia
       AND nombre_hito      = p_hito
       AND hora_apertura    = p_apertura
       AND hora_cierre      = p_cierre;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20001, 'El horario indicado no existe para ese hito.');
    END IF;
  END quitar_horario;

  PROCEDURE agregar_categoria(
    p_estado    IN hito.nombre_estado%TYPE,
    p_municipio IN hito.nombre_municipio%TYPE,
    p_parroquia IN hito.nombre_parroquia%TYPE,
    p_hito      IN hito.nombre_hito%TYPE,
    p_categoria IN categoria.nombre_categoria%TYPE) IS
  BEGIN
    INSERT INTO clasifica
      (nombre_categoria, nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito)
    VALUES
      (p_categoria, p_estado, p_municipio, p_parroquia, p_hito);
  END agregar_categoria;

  PROCEDURE quitar_categoria(
    p_estado    IN hito.nombre_estado%TYPE,
    p_municipio IN hito.nombre_municipio%TYPE,
    p_parroquia IN hito.nombre_parroquia%TYPE,
    p_hito      IN hito.nombre_hito%TYPE,
    p_categoria IN categoria.nombre_categoria%TYPE) IS
  BEGIN
    -- El trigger TRG_CLASIFICA_RR33 rechaza el borrado de la última categoría del hito.
    DELETE FROM clasifica
     WHERE nombre_categoria = p_categoria
       AND nombre_estado    = p_estado
       AND nombre_municipio = p_municipio
       AND nombre_parroquia = p_parroquia
       AND nombre_hito      = p_hito;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20001, 'El hito no tiene esa categoría.');
    END IF;
  END quitar_categoria;

  PROCEDURE cambiar_libre_acceso(
    p_estado    IN hito.nombre_estado%TYPE,
    p_municipio IN hito.nombre_municipio%TYPE,
    p_parroquia IN hito.nombre_parroquia%TYPE,
    p_hito      IN hito.nombre_hito%TYPE,
    p_libre     IN hito.libre_acceso%TYPE,
    p_horarios  IN VARCHAR2 DEFAULT NULL) IS
    v_actual hito.libre_acceso%TYPE;
  BEGIN
    IF p_libre IS NULL OR p_libre NOT IN (0, 1) THEN
      RAISE_APPLICATION_ERROR(-20001, 'p_libre debe ser 0 (con horario) o 1 (libre acceso).');
    END IF;
    BEGIN
      SELECT libre_acceso INTO v_actual
        FROM hito
       WHERE nombre_estado = p_estado AND nombre_municipio = p_municipio
         AND nombre_parroquia = p_parroquia AND nombre_hito = p_hito;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20001, 'El hito indicado no existe.');
    END;

    IF p_libre = 1 THEN
      IF TRIM(p_horarios) IS NOT NULL THEN
        RAISE_APPLICATION_ERROR(-20002, 'RR-02: un hito de libre acceso no puede tener horario de visita.');
      END IF;
      g_omitir_reglas := TRUE;
      DELETE FROM hito_horario_visita
       WHERE nombre_estado = p_estado AND nombre_municipio = p_municipio
         AND nombre_parroquia = p_parroquia AND nombre_hito = p_hito;
      g_omitir_reglas := FALSE;
      UPDATE hito SET libre_acceso = 1
       WHERE nombre_estado = p_estado AND nombre_municipio = p_municipio
         AND nombre_parroquia = p_parroquia AND nombre_hito = p_hito;
    ELSE
      IF TRIM(p_horarios) IS NULL THEN
        RAISE_APPLICATION_ERROR(-20002, 'RR-02: un hito que no es de libre acceso necesita al menos un horario de visita.');
      END IF;
      UPDATE hito SET libre_acceso = 0
       WHERE nombre_estado = p_estado AND nombre_municipio = p_municipio
         AND nombre_parroquia = p_parroquia AND nombre_hito = p_hito;
      insertar_horarios(p_estado, p_municipio, p_parroquia, p_hito, p_horarios);
    END IF;
  EXCEPTION
    WHEN OTHERS THEN
      g_omitir_reglas := FALSE;   -- la bandera nunca debe quedar activa en la sesión
      RAISE;
  END cambiar_libre_acceso;

  PROCEDURE eliminar(
    p_estado    IN hito.nombre_estado%TYPE,
    p_municipio IN hito.nombre_municipio%TYPE,
    p_parroquia IN hito.nombre_parroquia%TYPE,
    p_hito      IN hito.nombre_hito%TYPE) IS
    v_id_obj   objeto_evaluable.id_objeto_evaluable%TYPE;
    v_id_punto punto_de_ruta.id_punto_de_ruta%TYPE;
    e_con_dependencias EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_con_dependencias, -2292);   -- ORA-02292: existen registros hijos
  BEGIN
    BEGIN
      SELECT id_objeto_evaluable, id_punto_de_ruta INTO v_id_obj, v_id_punto
        FROM hito
       WHERE nombre_estado = p_estado AND nombre_municipio = p_municipio
         AND nombre_parroquia = p_parroquia AND nombre_hito = p_hito;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20001, 'El hito indicado no existe.');
    END;

    g_omitir_reglas := TRUE;
    DELETE FROM custodia            WHERE nombre_estado = p_estado AND nombre_municipio = p_municipio AND nombre_parroquia = p_parroquia AND nombre_hito = p_hito;
    DELETE FROM anclaje_de_ra       WHERE nombre_estado = p_estado AND nombre_municipio = p_municipio AND nombre_parroquia = p_parroquia AND nombre_hito = p_hito;
    DELETE FROM evento              WHERE nombre_estado = p_estado AND nombre_municipio = p_municipio AND nombre_parroquia = p_parroquia AND nombre_hito = p_hito;
    DELETE FROM hito_horario_visita WHERE nombre_estado = p_estado AND nombre_municipio = p_municipio AND nombre_parroquia = p_parroquia AND nombre_hito = p_hito;
    DELETE FROM clasifica           WHERE nombre_estado = p_estado AND nombre_municipio = p_municipio AND nombre_parroquia = p_parroquia AND nombre_hito = p_hito;
    g_omitir_reglas := FALSE;

    DELETE FROM hito
     WHERE nombre_estado = p_estado AND nombre_municipio = p_municipio
       AND nombre_parroquia = p_parroquia AND nombre_hito = p_hito;
    DELETE FROM objeto_evaluable WHERE id_objeto_evaluable = v_id_obj;
    -- Integración con el Bloque 2: el punto de ruta del hito se elimina con él. Si alguna ruta
    -- (COMPONE) todavía lo incluye, Oracle lo rechaza (ORA-02292) y se informa al usuario,
    -- en lugar de dejar una ruta con un punto huérfano (RR-12 y RR-40).
    IF v_id_punto IS NOT NULL THEN
      DELETE FROM punto_de_ruta WHERE id_punto_de_ruta = v_id_punto;
    END IF;
  EXCEPTION
    WHEN e_con_dependencias THEN
      g_omitir_reglas := FALSE;
      RAISE_APPLICATION_ERROR(-20001,
        'No se puede eliminar el hito «' || p_hito ||
        '»: tiene evaluaciones o es usado por rutas u otros elementos.');
    WHEN OTHERS THEN
      g_omitir_reglas := FALSE;
      RAISE;
  END eliminar;

END pkg_hito;
/

-- ---------- 4b. PKG_CATEGORIA: cambio de nombre de una categoría con dependientes (CRUD-08) ----------
-- El nombre de la categoría es su clave primaria y Oracle no actualiza claves en cascada: un UPDATE
-- directo falla (ORA-02292) en cuanto algún hito o alguna ruta la usa. El cambio de nombre se hace
-- entonces como UNA sola transacción: se crea la categoría con el nombre nuevo, se reasignan
-- CLASIFICA (Bloque 1) y TEMATIZA (Bloque 2) y se elimina la anterior. Si algo falla no queda nada
-- a medias. El borrado directo de una categoría con dependientes lo sigue rechazando la clave
-- foránea. El paquete se ejecuta con los derechos de RUTAS, por eso el administrador solo necesita
-- EXECUTE (no recibe permisos de escritura sobre CLASIFICA ni sobre TEMATIZA).
CREATE OR REPLACE PACKAGE pkg_categoria AS
  PROCEDURE renombrar(
    p_actual IN categoria.nombre_categoria%TYPE,
    p_nuevo  IN categoria.nombre_categoria%TYPE);
END pkg_categoria;
/
SHOW ERRORS PACKAGE pkg_categoria

CREATE OR REPLACE PACKAGE BODY pkg_categoria AS
  PROCEDURE renombrar(
    p_actual IN categoria.nombre_categoria%TYPE,
    p_nuevo  IN categoria.nombre_categoria%TYPE) IS
    v_nuevo  categoria.nombre_categoria%TYPE := TRIM(p_nuevo);
    v_n      PLS_INTEGER;
  BEGIN
    IF v_nuevo IS NULL THEN
      RAISE_APPLICATION_ERROR(-20001, 'El nuevo nombre de la categoría no puede estar vacío.');
    END IF;
    -- Bloquea la categoría: nadie la usa ni la borra mientras se renombra.
    BEGIN
      SELECT 1 INTO v_n FROM categoria WHERE nombre_categoria = p_actual FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20001, 'La categoría «' || p_actual || '» no existe.');
    END;
    IF v_nuevo = p_actual THEN
      RETURN;
    END IF;
    -- Otra categoría con un nombre equivalente (sin distinguir mayúsculas ni tildes).
    SELECT COUNT(*) INTO v_n
      FROM categoria
     WHERE nombre_categoria <> p_actual
       AND TRANSLATE(UPPER(nombre_categoria), 'ÁÉÍÓÚÜ', 'AEIOUU')
         = TRANSLATE(UPPER(v_nuevo),          'ÁÉÍÓÚÜ', 'AEIOUU');
    IF v_n > 0 THEN
      RAISE_APPLICATION_ERROR(-20001,
        'Ya existe una categoría con un nombre equivalente a «' || v_nuevo || '».');
    END IF;
    INSERT INTO categoria (nombre_categoria) VALUES (v_nuevo);
    UPDATE clasifica SET nombre_categoria = v_nuevo WHERE nombre_categoria = p_actual;
    UPDATE tematiza  SET nombre_categoria = v_nuevo WHERE nombre_categoria = p_actual;
    DELETE FROM categoria WHERE nombre_categoria = p_actual;
  END renombrar;
END pkg_categoria;
/
SHOW ERRORS PACKAGE BODY pkg_categoria

-- ---------- 5. Vista de auditoría V_B1_VIOLACIONES ----------
-- Debe devolver CERO filas. Lista cualquier hito que rompa RR-02 o RR-33, incluso si
-- alguien insertó datos directamente sin pasar por PKG_HITO.
-- (RR-34 se añade a esta vista en el script 91, cuando exista la tabla RUTA.)
CREATE OR REPLACE VIEW v_b1_violaciones AS
SELECT CAST('RR-02' AS VARCHAR2(10)) AS regla,
       h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
       CAST('Hito de libre acceso con horarios de visita registrados' AS VARCHAR2(120)) AS detalle
  FROM hito h
 WHERE h.libre_acceso = 1
   AND EXISTS (SELECT 1 FROM hito_horario_visita s
                WHERE s.nombre_estado    = h.nombre_estado
                  AND s.nombre_municipio = h.nombre_municipio
                  AND s.nombre_parroquia = h.nombre_parroquia
                  AND s.nombre_hito      = h.nombre_hito)
UNION ALL
SELECT CAST('RR-02' AS VARCHAR2(10)),
       h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
       CAST('Hito que no es de libre acceso y no tiene ningún horario de visita' AS VARCHAR2(120))
  FROM hito h
 WHERE h.libre_acceso = 0
   AND NOT EXISTS (SELECT 1 FROM hito_horario_visita s
                    WHERE s.nombre_estado    = h.nombre_estado
                      AND s.nombre_municipio = h.nombre_municipio
                      AND s.nombre_parroquia = h.nombre_parroquia
                      AND s.nombre_hito      = h.nombre_hito)
UNION ALL
SELECT CAST('RR-33' AS VARCHAR2(10)),
       h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
       CAST('Hito sin ninguna categoría en Clasifica' AS VARCHAR2(120))
  FROM hito h
 WHERE NOT EXISTS (SELECT 1 FROM clasifica c
                    WHERE c.nombre_estado    = h.nombre_estado
                      AND c.nombre_municipio = h.nombre_municipio
                      AND c.nombre_parroquia = h.nombre_parroquia
                      AND c.nombre_hito      = h.nombre_hito);

-- Verificación de compilación: no debe listar ninguna fila.
SELECT object_name, object_type, status FROM user_objects
 WHERE object_name IN ('PKG_HITO','PKG_CATEGORIA','TRG_HORARIO_HITO_RR02','TRG_HITO_LIBRE_RR02','TRG_CLASIFICA_RR33','V_B1_VIOLACIONES')
   AND status <> 'VALID';
SELECT name, type, line, text FROM user_errors
 WHERE name IN ('PKG_HITO','PKG_CATEGORIA','TRG_HORARIO_HITO_RR02','TRG_HITO_LIBRE_RR02','TRG_CLASIFICA_RR33','V_B1_VIOLACIONES')
 ORDER BY name, sequence;
