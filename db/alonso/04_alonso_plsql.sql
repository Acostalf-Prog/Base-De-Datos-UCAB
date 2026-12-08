-- =====================================================================
-- RutasVenezuela · Segunda Entrega · Sistemas de Bases de Datos (UCAB)
-- Script 04 · Integridad explícita PL/SQL del Bloque 3
-- Autoría: Alonso Enrique Acosta Vera
-- =====================================================================

SET DEFINE OFF

-- ---------- 1. Especificación del Paquete del Bloque 3 ----------
CREATE OR REPLACE PACKAGE pkg_b3_integridad AS
  -- Códigos de error de aplicación (-20100 .. -20199)
  err_exp_promo_valores     CONSTANT NUMBER := -20023;
  err_guia_no_adscrito      CONSTANT NUMBER := -20025;
  err_obj_fuera_de_ruta     CONSTANT NUMBER := -20026;
  err_cred_valores          CONSTANT NUMBER := -20027;
  err_cred_fuera_horario    CONSTANT NUMBER := -20028;
  err_comercio_valores      CONSTANT NUMBER := -20031;
  err_guia_vis_valores      CONSTANT NUMBER := -20032;
  err_exp_sin_incluye       CONSTANT NUMBER := -20042;
  err_cat_reportante        CONSTANT NUMBER := -20043;
  err_cat_obj_reservable    CONSTANT NUMBER := -20044;
  err_cat_validador         CONSTANT NUMBER := -20045;
  err_cred_estado_invalido  CONSTANT NUMBER := -20001;

  -- Formatea un DATE o TIMESTAMP a 'HH24:MI' para comparar con horarios
  FUNCTION fn_extraer_hh24mi(p_fecha_hora IN DATE) RETURN VARCHAR2;

  -- RR-23 & RR-25: Valida valores y adscripción del guía a la ruta
  PROCEDURE pr_validar_experiencia(
    p_titulo               IN experiencia_promocional.titulo%TYPE,
    p_fecha_activacion     IN experiencia_promocional.fecha_activacion%TYPE,
    p_fecha_vencimiento    IN experiencia_promocional.fecha_vencimiento%TYPE,
    p_porcentaje_descuento IN experiencia_promocional.porcentaje_descuento%TYPE,
    p_cupo_maximo          IN experiencia_promocional.cupo_maximo%TYPE,
    p_precio_total         IN experiencia_promocional.precio_total%TYPE,
    p_nombre_estado        IN experiencia_promocional.nombre_estado%TYPE,
    p_nombre_municipio     IN experiencia_promocional.nombre_municipio%TYPE,
    p_nombre_ruta          IN experiencia_promocional.nombre_ruta%TYPE,
    p_codigo_licencia      IN experiencia_promocional.codigo_licencia%TYPE,
    p_rtn                  IN experiencia_promocional.rtn%TYPE
  );

  -- RR-26: Valida que el objeto reservable incluido pertenezca a la ruta (hito o comercio cercano)
  PROCEDURE pr_validar_incluye(
    p_titulo               IN incluye.titulo%TYPE,
    p_fecha_activacion     IN incluye.fecha_activacion%TYPE,
    p_id_objeto_reservable IN incluye.id_objeto_reservable%TYPE
  );

  -- RR-27 & RR-28: Valida valores y horario operativo del objeto reservado
  PROCEDURE pr_validar_credencial(
    p_fecha_hora_programada  IN credencial_digital.fecha_hora_programada%TYPE,
    p_monto_abonado          IN credencial_digital.monto_abonado%TYPE,
    p_cantidad_beneficiarios IN credencial_digital.cantidad_beneficiarios%TYPE,
    p_estado                 IN credencial_digital.estado%TYPE,
    p_id_objeto_reservable   IN credencial_digital.id_objeto_reservable%TYPE
  );

  -- CRUD-07: Canje o cancelación controlada de credencial digital (no se borra; canje único)
  PROCEDURE pr_gestionar_credencial(
    p_codigo_verificacion IN credencial_digital.codigo_verificacion%TYPE,
    p_nuevo_estado        IN credencial_digital.estado%TYPE,
    p_fecha_hora_uso      IN DATE DEFAULT SYSDATE
  );

  -- RR-31: Valida comercio y su horario comercial
  PROCEDURE pr_validar_comercio(
    p_rif_comercio IN comercio_o_aliado.rif_comercio%TYPE,
    p_aforo        IN comercio_o_aliado.aforo%TYPE
  );

  PROCEDURE pr_validar_horario_comercio(
    p_rif_comercio  IN comercio_horario_comercial.rif_comercio%TYPE,
    p_hora_apertura IN comercio_horario_comercial.hora_apertura%TYPE,
    p_hora_cierre   IN comercio_horario_comercial.hora_cierre%TYPE
  );

  -- RR-32: Valida guía (trayectoria, tarifa y al menos 1 idioma) y visitante
  PROCEDURE pr_validar_guia(
    p_codigo_licencia   IN guia_o_baquiano.codigo_licencia%TYPE,
    p_rtn               IN guia_o_baquiano.rtn%TYPE,
    p_anios_trayectoria IN guia_o_baquiano.anios_trayectoria%TYPE,
    p_tarifa_horaria    IN guia_o_baquiano.tarifa_horaria%TYPE,
    p_exigir_idioma     IN BOOLEAN DEFAULT TRUE
  );

  PROCEDURE pr_actualizar_guia_propio(
    p_codigo_licencia     IN guia_o_baquiano.codigo_licencia%TYPE,
    p_rtn                 IN guia_o_baquiano.rtn%TYPE,
    p_anios_trayectoria   IN guia_o_baquiano.anios_trayectoria%TYPE,
    p_tarifa_horaria      IN guia_o_baquiano.tarifa_horaria%TYPE,
    p_zona_asignada       IN guia_o_baquiano.zona_asignada%TYPE,
    p_acreditacion_oficial IN guia_o_baquiano.acreditacion_oficial%TYPE,
    p_idioma              IN guia_idioma.idioma%TYPE
  );

  PROCEDURE pr_validar_visitante(
    p_tipo_documento IN visitante.tipo_documento%TYPE
  );

  -- RR-42: Verifica que toda experiencia promocional incluya al menos 1 objeto reservable
  PROCEDURE pr_verificar_exp_incluye(
    p_titulo           IN experiencia_promocional.titulo%TYPE,
    p_fecha_activacion IN experiencia_promocional.fecha_activacion%TYPE
  );

  -- RR-43, RR-44 y RR-45: Totalidad y exclusividad de categorías
  PROCEDURE pr_verificar_reportante(p_id_reportante IN reportante.id_reportante%TYPE);
  PROCEDURE pr_verificar_obj_reservable(p_id_obj_res IN objeto_reservable.id_objeto_reservable%TYPE);
  PROCEDURE pr_verificar_validador(p_id_validador IN validador.id_validador%TYPE);
END pkg_b3_integridad;
/
SHOW ERRORS PACKAGE pkg_b3_integridad

-- ---------- 2. Cuerpo del Paquete del Bloque 3 ----------
CREATE OR REPLACE PACKAGE BODY pkg_b3_integridad AS

  FUNCTION fn_extraer_hh24mi(p_fecha_hora IN DATE) RETURN VARCHAR2 IS
  BEGIN
    RETURN TO_CHAR(p_fecha_hora, 'HH24:MI');
  END fn_extraer_hh24mi;

  PROCEDURE pr_validar_experiencia(
    p_titulo               IN experiencia_promocional.titulo%TYPE,
    p_fecha_activacion     IN experiencia_promocional.fecha_activacion%TYPE,
    p_fecha_vencimiento    IN experiencia_promocional.fecha_vencimiento%TYPE,
    p_porcentaje_descuento IN experiencia_promocional.porcentaje_descuento%TYPE,
    p_cupo_maximo          IN experiencia_promocional.cupo_maximo%TYPE,
    p_precio_total         IN experiencia_promocional.precio_total%TYPE,
    p_nombre_estado        IN experiencia_promocional.nombre_estado%TYPE,
    p_nombre_municipio     IN experiencia_promocional.nombre_municipio%TYPE,
    p_nombre_ruta          IN experiencia_promocional.nombre_ruta%TYPE,
    p_codigo_licencia      IN experiencia_promocional.codigo_licencia%TYPE,
    p_rtn                  IN experiencia_promocional.rtn%TYPE
  ) IS
    v_adscrito NUMBER := 0;
  BEGIN
    -- RR-23
    IF p_fecha_vencimiento <= p_fecha_activacion
       OR p_cupo_maximo < 1
       OR p_precio_total < 0
       OR p_porcentaje_descuento < 0
       OR p_porcentaje_descuento > 100 THEN
      RAISE_APPLICATION_ERROR(
        err_exp_promo_valores,
        'RR-23: Valores inválidos en experiencia promocional "' || p_titulo || '".'
      );
    END IF;

    -- RR-25: El guía que dirige la experiencia debe acompañar esa ruta
    SELECT COUNT(*)
      INTO v_adscrito
      FROM acompana a
     WHERE a.nombre_estado    = p_nombre_estado
       AND a.nombre_municipio = p_nombre_municipio
       AND a.nombre_ruta      = p_nombre_ruta
       AND a.codigo_licencia  = p_codigo_licencia
       AND a.rtn              = p_rtn;

    IF v_adscrito = 0 THEN
      RAISE_APPLICATION_ERROR(
        err_guia_no_adscrito,
        'RR-25: El guía (' || p_codigo_licencia || '/' || p_rtn ||
        ') no está adscrito a la ruta "' || p_nombre_ruta || '".'
      );
    END IF;
  END pr_validar_experiencia;

  PROCEDURE pr_validar_incluye(
    p_titulo               IN incluye.titulo%TYPE,
    p_fecha_activacion     IN incluye.fecha_activacion%TYPE,
    p_id_objeto_reservable IN incluye.id_objeto_reservable%TYPE
  ) IS
    v_estado_ruta    experiencia_promocional.nombre_estado%TYPE;
    v_municipio_ruta experiencia_promocional.nombre_municipio%TYPE;
    v_nombre_ruta    experiencia_promocional.nombre_ruta%TYPE;
    v_es_hito_ruta   NUMBER := 0;
    v_es_com_ruta    NUMBER := 0;
  BEGIN
    SELECT e.nombre_estado, e.nombre_municipio, e.nombre_ruta
      INTO v_estado_ruta, v_municipio_ruta, v_nombre_ruta
      FROM experiencia_promocional e
     WHERE e.titulo           = p_titulo
       AND e.fecha_activacion = p_fecha_activacion;

    -- Caso 1: el objeto reservable es un Hito que compone la ruta
    SELECT COUNT(*)
      INTO v_es_hito_ruta
      FROM hito h
      JOIN compone c
        ON c.id_punto_de_ruta = h.id_punto_de_ruta
     WHERE h.id_objeto_reservable = p_id_objeto_reservable
       AND h.id_punto_de_ruta IS NOT NULL
       AND c.nombre_estado      = v_estado_ruta
       AND c.nombre_municipio   = v_municipio_ruta
       AND c.nombre_ruta        = v_nombre_ruta;

    -- Caso 2: el objeto reservable es un Comercio que opera cerca de un hito de la ruta
    SELECT COUNT(*)
      INTO v_es_com_ruta
      FROM comercio_o_aliado coa
      JOIN opera_cerca oc
        ON oc.rif_comercio = coa.rif_comercio
      JOIN hito h
        ON h.nombre_estado    = oc.nombre_estado
       AND h.nombre_municipio = oc.nombre_municipio
       AND h.nombre_parroquia = oc.nombre_parroquia
       AND h.nombre_hito      = oc.nombre_hito
      JOIN compone c
        ON c.id_punto_de_ruta = h.id_punto_de_ruta
     WHERE coa.id_objeto_reservable = p_id_objeto_reservable
       AND h.id_punto_de_ruta IS NOT NULL
       AND c.nombre_estado      = v_estado_ruta
       AND c.nombre_municipio   = v_municipio_ruta
       AND c.nombre_ruta        = v_nombre_ruta;

    IF (v_es_hito_ruta + v_es_com_ruta) = 0 THEN
      RAISE_APPLICATION_ERROR(
        err_obj_fuera_de_ruta,
        'RR-26: El objeto reservable ' || p_id_objeto_reservable ||
        ' no pertenece ni opera cerca de un hito de la ruta "' || v_nombre_ruta || '".'
      );
    END IF;
  END pr_validar_incluye;

  PROCEDURE pr_validar_credencial(
    p_fecha_hora_programada  IN credencial_digital.fecha_hora_programada%TYPE,
    p_monto_abonado          IN credencial_digital.monto_abonado%TYPE,
    p_cantidad_beneficiarios IN credencial_digital.cantidad_beneficiarios%TYPE,
    p_estado                 IN credencial_digital.estado%TYPE,
    p_id_objeto_reservable   IN credencial_digital.id_objeto_reservable%TYPE
  ) IS
    v_hora_prog    VARCHAR2(5) := fn_extraer_hh24mi(p_fecha_hora_programada);
    v_libre_acceso hito.libre_acceso%TYPE;
    v_h_estado     hito.nombre_estado%TYPE;
    v_h_municipio  hito.nombre_municipio%TYPE;
    v_h_parroquia  hito.nombre_parroquia%TYPE;
    v_h_nombre     hito.nombre_hito%TYPE;
    v_tiene_hito   NUMBER := 0;
    v_tiene_com    NUMBER := 0;
    v_rif_com      comercio_o_aliado.rif_comercio%TYPE;
    v_rango_ok     NUMBER := 0;
  BEGIN
    -- RR-27
    IF p_monto_abonado < 0
       OR p_cantidad_beneficiarios < 1
       OR p_estado NOT IN ('emitido', 'canjeado', 'cancelado', 'vencido') THEN
      RAISE_APPLICATION_ERROR(
        err_cred_valores,
        'RR-27: Valores o estado inválidos en credencial digital.'
      );
    END IF;

    -- RR-28: Verifica horario operativo según sea Hito o Comercio_o_aliado
    SELECT COUNT(*)
      INTO v_tiene_hito
      FROM hito h
     WHERE h.id_objeto_reservable = p_id_objeto_reservable;

    IF v_tiene_hito > 0 THEN
      SELECT h.libre_acceso, h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
        INTO v_libre_acceso, v_h_estado, v_h_municipio, v_h_parroquia, v_h_nombre
        FROM hito h
       WHERE h.id_objeto_reservable = p_id_objeto_reservable;

      IF NVL(UPPER(v_libre_acceso), 'N') NOT IN ('S', 'SI', 'SÍ', 'TRUE', '1', 'V') THEN
        SELECT COUNT(*)
          INTO v_rango_ok
          FROM hito_horario_visita hv
         WHERE hv.nombre_estado    = v_h_estado
           AND hv.nombre_municipio = v_h_municipio
           AND hv.nombre_parroquia = v_h_parroquia
           AND hv.nombre_hito      = v_h_nombre
           AND hv.hora_apertura   <= v_hora_prog
           AND v_hora_prog        <= hv.hora_cierre;

        IF v_rango_ok = 0 THEN
          RAISE_APPLICATION_ERROR(
            err_cred_fuera_horario,
            'RR-28: La hora programada (' || v_hora_prog || ') está fuera del horario de visita del hito "' || v_h_nombre || '".'
          );
        END IF;
      END IF;
    ELSE
      SELECT COUNT(*)
        INTO v_tiene_com
        FROM comercio_o_aliado c
       WHERE c.id_objeto_reservable = p_id_objeto_reservable;

      IF v_tiene_com > 0 THEN
        SELECT c.rif_comercio
          INTO v_rif_com
          FROM comercio_o_aliado c
         WHERE c.id_objeto_reservable = p_id_objeto_reservable;

        SELECT COUNT(*)
          INTO v_rango_ok
          FROM comercio_horario_comercial hc
         WHERE hc.rif_comercio   = v_rif_com
           AND hc.hora_apertura <= v_hora_prog
           AND v_hora_prog      <= hc.hora_cierre;

        IF v_rango_ok = 0 THEN
          RAISE_APPLICATION_ERROR(
            err_cred_fuera_horario,
            'RR-28: La hora programada (' || v_hora_prog || ') está fuera del horario comercial de ' || v_rif_com || '.'
          );
        END IF;
      END IF;
    END IF;
  END pr_validar_credencial;

  PROCEDURE pr_gestionar_credencial(
    p_codigo_verificacion IN credencial_digital.codigo_verificacion%TYPE,
    p_nuevo_estado        IN credencial_digital.estado%TYPE,
    p_fecha_hora_uso      IN DATE DEFAULT SYSDATE
  ) IS
    v_estado_actual credencial_digital.estado%TYPE;
    v_id_obj_res    credencial_digital.id_objeto_reservable%TYPE;
  BEGIN
    IF p_nuevo_estado IS NULL
       OR p_nuevo_estado NOT IN ('emitido', 'canjeado', 'cancelado', 'vencido') THEN
      RAISE_APPLICATION_ERROR(
        err_cred_estado_invalido,
        'CRUD-07: Estado de credencial no válido.'
      );
    END IF;

    IF p_fecha_hora_uso IS NULL THEN
      RAISE_APPLICATION_ERROR(
        err_cred_estado_invalido,
        'CRUD-07: La fecha y hora de uso no puede ser nula.'
      );
    END IF;

    SELECT estado, id_objeto_reservable
      INTO v_estado_actual, v_id_obj_res
      FROM credencial_digital
     WHERE codigo_verificacion = p_codigo_verificacion
       FOR UPDATE;

    -- CRUD-07: La credencial se canjea una única vez y dentro del horario operativo
    IF p_nuevo_estado = 'canjeado' THEN
      IF v_estado_actual <> 'emitido' THEN
        RAISE_APPLICATION_ERROR(
          err_cred_estado_invalido,
          'CRUD-07: Solo una credencial en estado "emitido" puede canjearse (actual: ' || v_estado_actual || ').'
        );
      END IF;

      -- Verifica que la hora de canje esté dentro del horario operativo autorizado
      DECLARE
        v_hora_uso VARCHAR2(5) := fn_extraer_hh24mi(p_fecha_hora_uso);
        v_libre    hito.libre_acceso%TYPE;
        v_he       hito.nombre_estado%TYPE;
        v_hm       hito.nombre_municipio%TYPE;
        v_hp       hito.nombre_parroquia%TYPE;
        v_hh       hito.nombre_hito%TYPE;
        v_rc       comercio_o_aliado.rif_comercio%TYPE;
        v_ok       NUMBER := 0;
      BEGIN
        SELECT COUNT(*) INTO v_ok FROM hito WHERE id_objeto_reservable = v_id_obj_res;
        IF v_ok > 0 THEN
          SELECT libre_acceso, nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito
            INTO v_libre, v_he, v_hm, v_hp, v_hh
            FROM hito
           WHERE id_objeto_reservable = v_id_obj_res;

          IF NVL(UPPER(v_libre), 'N') NOT IN ('S', 'SI', 'SÍ', 'TRUE', '1', 'V') THEN
            SELECT COUNT(*)
              INTO v_ok
              FROM hito_horario_visita
             WHERE nombre_estado    = v_he
               AND nombre_municipio = v_hm
               AND nombre_parroquia = v_hp
               AND nombre_hito      = v_hh
               AND hora_apertura   <= v_hora_uso
               AND v_hora_uso      <= hora_cierre;

            IF v_ok = 0 THEN
              RAISE_APPLICATION_ERROR(
                err_cred_fuera_horario,
                'CRUD-07: El canje a las ' || v_hora_uso || ' está fuera del horario de visita del hito.'
              );
            END IF;
          END IF;
        ELSE
          SELECT COUNT(*) INTO v_ok FROM comercio_o_aliado WHERE id_objeto_reservable = v_id_obj_res;
          IF v_ok > 0 THEN
            SELECT rif_comercio INTO v_rc FROM comercio_o_aliado WHERE id_objeto_reservable = v_id_obj_res;
            SELECT COUNT(*)
              INTO v_ok
              FROM comercio_horario_comercial
             WHERE rif_comercio   = v_rc
               AND hora_apertura <= v_hora_uso
               AND v_hora_uso    <= hora_cierre;

            IF v_ok = 0 THEN
              RAISE_APPLICATION_ERROR(
                err_cred_fuera_horario,
                'CRUD-07: El canje a las ' || v_hora_uso || ' está fuera del horario comercial.'
              );
            END IF;
          END IF;
        END IF;
      END;
    ELSIF p_nuevo_estado = 'cancelado' AND v_estado_actual = 'canjeado' THEN
      RAISE_APPLICATION_ERROR(
        err_cred_estado_invalido,
        'CRUD-07: No se puede cancelar una credencial ya canjeada.'
      );
    ELSIF v_estado_actual <> 'emitido'
       OR p_nuevo_estado = 'emitido' THEN
      RAISE_APPLICATION_ERROR(
        err_cred_estado_invalido,
        'CRUD-07: Solo una credencial emitida puede cambiar a canjeada, cancelada o vencida; no se permite reactivarla.'
      );
    END IF;

    UPDATE credencial_digital
       SET estado = p_nuevo_estado
     WHERE codigo_verificacion = p_codigo_verificacion;
  END pr_gestionar_credencial;

  PROCEDURE pr_validar_comercio(
    p_rif_comercio IN comercio_o_aliado.rif_comercio%TYPE,
    p_aforo        IN comercio_o_aliado.aforo%TYPE
  ) IS
  BEGIN
    -- RR-31
    IF SUBSTR(p_rif_comercio, 1, 1) <> 'J' OR p_aforo < 1 THEN
      RAISE_APPLICATION_ERROR(
        err_comercio_valores,
        'RR-31: El RIF del comercio debe iniciar con "J" y su aforo debe ser >= 1.'
      );
    END IF;
  END pr_validar_comercio;

  PROCEDURE pr_validar_horario_comercio(
    p_rif_comercio  IN comercio_horario_comercial.rif_comercio%TYPE,
    p_hora_apertura IN comercio_horario_comercial.hora_apertura%TYPE,
    p_hora_cierre   IN comercio_horario_comercial.hora_cierre%TYPE
  ) IS
  BEGIN
    -- RR-31
    IF p_hora_apertura >= p_hora_cierre THEN
      RAISE_APPLICATION_ERROR(
        err_comercio_valores,
        'RR-31: En comercio ' || p_rif_comercio || ', hora_apertura (' || p_hora_apertura ||
        ') debe ser anterior a hora_cierre (' || p_hora_cierre || ').'
      );
    END IF;
  END pr_validar_horario_comercio;

  PROCEDURE pr_validar_guia(
    p_codigo_licencia   IN guia_o_baquiano.codigo_licencia%TYPE,
    p_rtn               IN guia_o_baquiano.rtn%TYPE,
    p_anios_trayectoria IN guia_o_baquiano.anios_trayectoria%TYPE,
    p_tarifa_horaria    IN guia_o_baquiano.tarifa_horaria%TYPE,
    p_exigir_idioma     IN BOOLEAN DEFAULT TRUE
  ) IS
    v_idiomas NUMBER := 0;
  BEGIN
    -- RR-32
    IF p_anios_trayectoria < 0 OR p_tarifa_horaria <= 0 THEN
      RAISE_APPLICATION_ERROR(
        err_guia_vis_valores,
        'RR-32: Trayectoria >= 0 y tarifa_horaria > 0 requeridas para guía ' || p_codigo_licencia || '.'
      );
    END IF;

    IF p_exigir_idioma THEN
      SELECT COUNT(*)
        INTO v_idiomas
        FROM guia_idioma gi
       WHERE gi.codigo_licencia = p_codigo_licencia
         AND gi.rtn             = p_rtn;

      IF v_idiomas = 0 THEN
        RAISE_APPLICATION_ERROR(
          err_guia_vis_valores,
          'RR-32: El guía (' || p_codigo_licencia || '/' || p_rtn || ') debe registrar al menos un idioma.'
        );
      END IF;
    END IF;
  END pr_validar_guia;

  PROCEDURE pr_actualizar_guia_propio(
    p_codigo_licencia      IN guia_o_baquiano.codigo_licencia%TYPE,
    p_rtn                  IN guia_o_baquiano.rtn%TYPE,
    p_anios_trayectoria    IN guia_o_baquiano.anios_trayectoria%TYPE,
    p_tarifa_horaria       IN guia_o_baquiano.tarifa_horaria%TYPE,
    p_zona_asignada        IN guia_o_baquiano.zona_asignada%TYPE,
    p_acreditacion_oficial IN guia_o_baquiano.acreditacion_oficial%TYPE,
    p_idioma               IN guia_idioma.idioma%TYPE
  ) IS
  BEGIN
    IF p_anios_trayectoria < 0 OR p_tarifa_horaria <= 0
       OR TRIM(p_zona_asignada) IS NULL
       OR TRIM(p_acreditacion_oficial) IS NULL
       OR TRIM(p_idioma) IS NULL THEN
      RAISE_APPLICATION_ERROR(
        err_guia_vis_valores,
        'RR-32: Los datos del guía no cumplen las reglas requeridas.'
      );
    END IF;

    UPDATE guia_o_baquiano
       SET anios_trayectoria = p_anios_trayectoria,
           tarifa_horaria = p_tarifa_horaria,
           zona_asignada = TRIM(p_zona_asignada),
           acreditacion_oficial = TRIM(p_acreditacion_oficial)
     WHERE codigo_licencia = p_codigo_licencia
       AND rtn = p_rtn;

    IF SQL%ROWCOUNT <> 1 THEN
      RAISE_APPLICATION_ERROR(-20032, 'El perfil del guía no existe.');
    END IF;

    MERGE INTO guia_idioma destino
    USING (
      SELECT p_codigo_licencia AS codigo_licencia,
             p_rtn AS rtn,
             TRIM(p_idioma) AS idioma
        FROM dual
    ) origen
       ON (
         destino.codigo_licencia = origen.codigo_licencia
         AND destino.rtn = origen.rtn
         AND destino.idioma = origen.idioma
       )
    WHEN NOT MATCHED THEN
      INSERT (codigo_licencia, rtn, idioma)
      VALUES (origen.codigo_licencia, origen.rtn, origen.idioma);

    pr_validar_guia(
      p_codigo_licencia,
      p_rtn,
      p_anios_trayectoria,
      p_tarifa_horaria,
      TRUE
    );
  END pr_actualizar_guia_propio;

  PROCEDURE pr_validar_visitante(
    p_tipo_documento IN visitante.tipo_documento%TYPE
  ) IS
  BEGIN
    -- RR-32
    IF p_tipo_documento NOT IN ('cédula', 'pasaporte') THEN
      RAISE_APPLICATION_ERROR(
        err_guia_vis_valores,
        'RR-32: El tipo de documento del visitante debe ser "cédula" o "pasaporte".'
      );
    END IF;
  END pr_validar_visitante;

  PROCEDURE pr_verificar_exp_incluye(
    p_titulo           IN experiencia_promocional.titulo%TYPE,
    p_fecha_activacion IN experiencia_promocional.fecha_activacion%TYPE
  ) IS
    v_total NUMBER := 0;
  BEGIN
    -- RR-42
    SELECT COUNT(*)
      INTO v_total
      FROM incluye i
     WHERE i.titulo           = p_titulo
       AND i.fecha_activacion = p_fecha_activacion;

    IF v_total = 0 THEN
      RAISE_APPLICATION_ERROR(
        err_exp_sin_incluye,
        'RR-42: La experiencia "' || p_titulo || '" debe incluir al menos un objeto reservable.'
      );
    END IF;
  END pr_verificar_exp_incluye;

  PROCEDURE pr_verificar_reportante(p_id_reportante IN reportante.id_reportante%TYPE) IS
    v_vis NUMBER := 0;
    v_fun NUMBER := 0;
    v_gui NUMBER := 0;
  BEGIN
    IF p_id_reportante IS NULL THEN
      RETURN;
    END IF;

    SELECT COUNT(*) INTO v_vis FROM visitante         WHERE id_reportante = p_id_reportante;
    SELECT COUNT(*) INTO v_fun FROM funcionario_publico WHERE id_reportante = p_id_reportante;
    SELECT COUNT(*) INTO v_gui FROM guia_o_baquiano   WHERE id_reportante = p_id_reportante;

    -- RR-43: Suma exactamente 1 entre las 3 entidades
    IF (v_vis + v_fun + v_gui) <> 1 THEN
      RAISE_APPLICATION_ERROR(
        err_cat_reportante,
        'RR-43: Reportante ' || p_id_reportante ||
        ' debe pertenecer exactamente a un Visitante, Funcionario_público o Guía_o_baquiano (total=' ||
        (v_vis + v_fun + v_gui) || ').'
      );
    END IF;
  END pr_verificar_reportante;

  PROCEDURE pr_verificar_obj_reservable(p_id_obj_res IN objeto_reservable.id_objeto_reservable%TYPE) IS
    v_hit NUMBER := 0;
    v_com NUMBER := 0;
  BEGIN
    IF p_id_obj_res IS NULL THEN
      RETURN;
    END IF;

    SELECT COUNT(*) INTO v_hit FROM hito              WHERE id_objeto_reservable = p_id_obj_res;
    SELECT COUNT(*) INTO v_com FROM comercio_o_aliado WHERE id_objeto_reservable = p_id_obj_res;

    -- RR-44: Suma exactamente 1 entre Hito y Comercio_o_aliado
    IF (v_hit + v_com) <> 1 THEN
      RAISE_APPLICATION_ERROR(
        err_cat_obj_reservable,
        'RR-44: Objeto_reservable ' || p_id_obj_res ||
        ' debe pertenecer exactamente a un Hito o Comercio_o_aliado (total=' ||
        (v_hit + v_com) || ').'
      );
    END IF;
  END pr_verificar_obj_reservable;

  PROCEDURE pr_verificar_validador(p_id_validador IN validador.id_validador%TYPE) IS
    v_gui NUMBER := 0;
    v_com NUMBER := 0;
  BEGIN
    IF p_id_validador IS NULL THEN
      RETURN;
    END IF;

    SELECT COUNT(*) INTO v_gui FROM guia_o_baquiano   WHERE id_validador = p_id_validador;
    SELECT COUNT(*) INTO v_com FROM comercio_o_aliado WHERE id_validador = p_id_validador;

    -- RR-45: Suma exactamente 1 entre Guía_o_baquiano y Comercio_o_aliado
    IF (v_gui + v_com) <> 1 THEN
      RAISE_APPLICATION_ERROR(
        err_cat_validador,
        'RR-45: Validador ' || p_id_validador ||
        ' debe pertenecer exactamente a un Guía_o_baquiano o Comercio_o_aliado (total=' ||
        (v_gui + v_com) || ').'
      );
    END IF;
  END pr_verificar_validador;

END pkg_b3_integridad;
/
SHOW ERRORS PACKAGE BODY pkg_b3_integridad

-- ---------- 3. Triggers de Integridad del Bloque 3 ----------

-- RR-23 y RR-25 en experiencia_promocional
CREATE OR REPLACE TRIGGER trg_b3_exp_promo_biu
BEFORE INSERT OR UPDATE ON experiencia_promocional
FOR EACH ROW
BEGIN
  pkg_b3_integridad.pr_validar_experiencia(
    p_titulo               => :NEW.titulo,
    p_fecha_activacion     => :NEW.fecha_activacion,
    p_fecha_vencimiento    => :NEW.fecha_vencimiento,
    p_porcentaje_descuento => :NEW.porcentaje_descuento,
    p_cupo_maximo          => :NEW.cupo_maximo,
    p_precio_total         => :NEW.precio_total,
    p_nombre_estado        => :NEW.nombre_estado,
    p_nombre_municipio     => :NEW.nombre_municipio,
    p_nombre_ruta          => :NEW.nombre_ruta,
    p_codigo_licencia      => :NEW.codigo_licencia,
    p_rtn                  => :NEW.rtn
  );
END;
/
SHOW ERRORS TRIGGER trg_b3_exp_promo_biu

-- RR-26 en incluye
CREATE OR REPLACE TRIGGER trg_b3_incluye_biu
BEFORE INSERT OR UPDATE ON incluye
FOR EACH ROW
BEGIN
  pkg_b3_integridad.pr_validar_incluye(
    p_titulo               => :NEW.titulo,
    p_fecha_activacion     => :NEW.fecha_activacion,
    p_id_objeto_reservable => :NEW.id_objeto_reservable
  );
END;
/
SHOW ERRORS TRIGGER trg_b3_incluye_biu

-- RR-27 y RR-28 en credencial_digital + bloqueo de DELETE (CRUD-07: no se borra)
CREATE OR REPLACE TRIGGER trg_b3_credencial_biu
BEFORE INSERT OR UPDATE ON credencial_digital
FOR EACH ROW
BEGIN
  IF INSERTING AND (:NEW.estado IS NULL OR :NEW.estado <> 'emitido') THEN
    RAISE_APPLICATION_ERROR(
      pkg_b3_integridad.err_cred_estado_invalido,
      'CRUD-07: Toda credencial nueva debe crearse en estado "emitido".'
    );
  END IF;

  pkg_b3_integridad.pr_validar_credencial(
    p_fecha_hora_programada  => :NEW.fecha_hora_programada,
    p_monto_abonado          => :NEW.monto_abonado,
    p_cantidad_beneficiarios => :NEW.cantidad_beneficiarios,
    p_estado                 => :NEW.estado,
    p_id_objeto_reservable   => :NEW.id_objeto_reservable
  );
END;
/

CREATE OR REPLACE TRIGGER trg_b3_credencial_no_delete
BEFORE DELETE ON credencial_digital
FOR EACH ROW
BEGIN
  RAISE_APPLICATION_ERROR(
    pkg_b3_integridad.err_cred_estado_invalido,
    'CRUD-07: La relación credencial_digital no admite borrado físico.'
  );
END;
/
SHOW ERRORS TRIGGER trg_b3_credencial_no_delete

-- RR-31 en comercio_o_aliado y comercio_horario_comercial
CREATE OR REPLACE TRIGGER trg_b3_comercio_biu
BEFORE INSERT OR UPDATE OF rif_comercio, aforo ON comercio_o_aliado
FOR EACH ROW
BEGIN
  pkg_b3_integridad.pr_validar_comercio(
    p_rif_comercio => :NEW.rif_comercio,
    p_aforo        => :NEW.aforo
  );
END;
/
SHOW ERRORS TRIGGER trg_b3_comercio_biu

CREATE OR REPLACE TRIGGER trg_b3_com_horario_biu
BEFORE INSERT OR UPDATE ON comercio_horario_comercial
FOR EACH ROW
BEGIN
  pkg_b3_integridad.pr_validar_horario_comercio(
    p_rif_comercio  => :NEW.rif_comercio,
    p_hora_apertura => :NEW.hora_apertura,
    p_hora_cierre   => :NEW.hora_cierre
  );
END;
/
SHOW ERRORS TRIGGER trg_b3_com_horario_biu

-- RR-32 en visitante y guía_o_baquiano (trayectoria y tarifa)
CREATE OR REPLACE TRIGGER trg_b3_visitante_biu
BEFORE INSERT OR UPDATE OF tipo_documento ON visitante
FOR EACH ROW
BEGIN
  pkg_b3_integridad.pr_validar_visitante(
    p_tipo_documento => :NEW.tipo_documento
  );
END;
/
SHOW ERRORS TRIGGER trg_b3_visitante_biu

CREATE OR REPLACE TRIGGER trg_b3_guia_biu
BEFORE INSERT OR UPDATE OF anios_trayectoria, tarifa_horaria ON guia_o_baquiano
FOR EACH ROW
BEGIN
  pkg_b3_integridad.pr_validar_guia(
    p_codigo_licencia   => :NEW.codigo_licencia,
    p_rtn               => :NEW.rtn,
    p_anios_trayectoria => :NEW.anios_trayectoria,
    p_tarifa_horaria    => :NEW.tarifa_horaria,
    p_exigir_idioma     => FALSE
  );
END;
/
SHOW ERRORS TRIGGER trg_b3_guia_biu

-- ---------- 4. Compound Triggers de Categorías (RR-43, RR-44, RR-45) ----------
-- Evitan ORA-04091 al verificar totalidad y exclusividad tras cada sentencia DML

CREATE OR REPLACE TRIGGER trg_b3_cat_reportante_stmt
FOR INSERT OR UPDATE OF id_reportante OR DELETE ON visitante
COMPOUND TRIGGER
  TYPE t_ids IS TABLE OF reportante.id_reportante%TYPE INDEX BY PLS_INTEGER;
  g_ids t_ids;

  AFTER EACH ROW IS
    v_idx PLS_INTEGER := g_ids.COUNT + 1;
  BEGIN
    IF INSERTING OR UPDATING THEN
      g_ids(v_idx) := :NEW.id_reportante;
    ELSIF DELETING THEN
      g_ids(v_idx) := :OLD.id_reportante;
    END IF;
  END AFTER EACH ROW;

  AFTER STATEMENT IS
  BEGIN
    FOR i IN 1 .. g_ids.COUNT LOOP
      pkg_b3_integridad.pr_verificar_reportante(g_ids(i));
    END LOOP;
    g_ids.DELETE;
  END AFTER STATEMENT;
END;
/
SHOW ERRORS TRIGGER trg_b3_cat_reportante_stmt

CREATE OR REPLACE TRIGGER trg_b3_cat_obj_res_com_stmt
FOR INSERT OR UPDATE OF id_objeto_reservable OR DELETE ON comercio_o_aliado
COMPOUND TRIGGER
  TYPE t_ids IS TABLE OF objeto_reservable.id_objeto_reservable%TYPE INDEX BY PLS_INTEGER;
  g_ids t_ids;

  AFTER EACH ROW IS
    v_idx PLS_INTEGER := g_ids.COUNT + 1;
  BEGIN
    IF INSERTING OR UPDATING THEN
      g_ids(v_idx) := :NEW.id_objeto_reservable;
    END IF;
  END AFTER EACH ROW;

  AFTER STATEMENT IS
  BEGIN
    FOR i IN 1 .. g_ids.COUNT LOOP
      pkg_b3_integridad.pr_verificar_obj_reservable(g_ids(i));
    END LOOP;
    g_ids.DELETE;
  END AFTER STATEMENT;
END;
/
SHOW ERRORS TRIGGER trg_b3_cat_obj_res_com_stmt

CREATE OR REPLACE TRIGGER trg_b3_cat_validador_com_stmt
FOR INSERT OR UPDATE OF id_validador ON comercio_o_aliado
COMPOUND TRIGGER
  TYPE t_ids IS TABLE OF validador.id_validador%TYPE INDEX BY PLS_INTEGER;
  g_ids t_ids;

  AFTER EACH ROW IS
    v_idx PLS_INTEGER := g_ids.COUNT + 1;
  BEGIN
    g_ids(v_idx) := :NEW.id_validador;
  END AFTER EACH ROW;

  AFTER STATEMENT IS
  BEGIN
    FOR i IN 1 .. g_ids.COUNT LOOP
      pkg_b3_integridad.pr_verificar_validador(g_ids(i));
    END LOOP;
    g_ids.DELETE;
  END AFTER STATEMENT;
END;
/
SHOW ERRORS TRIGGER trg_b3_cat_validador_com_stmt

CREATE OR REPLACE TRIGGER trg_b3_cat_validador_guia_stmt
FOR INSERT OR UPDATE OF id_validador ON guia_o_baquiano
COMPOUND TRIGGER
  TYPE t_ids IS TABLE OF validador.id_validador%TYPE INDEX BY PLS_INTEGER;
  g_ids t_ids;

  AFTER EACH ROW IS
    v_idx PLS_INTEGER := g_ids.COUNT + 1;
  BEGIN
    g_ids(v_idx) := :NEW.id_validador;
  END AFTER EACH ROW;

  AFTER STATEMENT IS
  BEGIN
    FOR i IN 1 .. g_ids.COUNT LOOP
      pkg_b3_integridad.pr_verificar_validador(g_ids(i));
    END LOOP;
    g_ids.DELETE;
  END AFTER STATEMENT;
END;
/
SHOW ERRORS TRIGGER trg_b3_cat_validador_guia_stmt

-- =====================================================================
-- RutasVenezuela · Segunda Entrega · Sistemas de Bases de Datos (UCAB)
-- Script 05 · CRUD controlado PL/SQL del Bloque 3
-- Autoría: Alonso Enrique Acosta Vera
-- =====================================================================

-- ---------- 1. Especificación del Paquete del Bloque 3 ----------
CREATE OR REPLACE PACKAGE pkg_b3_crud03 AS
  PROCEDURE pr_registrar_comercio(
    p_usuario            IN cuenta_aplicacion.usuario%TYPE,
    p_hash_clave         IN cuenta_aplicacion.hash_clave%TYPE,
    p_rif_comercio       IN comercio_o_aliado.rif_comercio%TYPE,
    p_razon_social       IN comercio_o_aliado.razon_social%TYPE,
    p_cuenta_bancaria    IN comercio_o_aliado.cuenta_bancaria%TYPE,
    p_categoria          IN comercio_o_aliado.categoria_comercial%TYPE,
    p_permiso_sanitario  IN comercio_o_aliado.permiso_sanitario%TYPE,
    p_aforo              IN comercio_o_aliado.aforo%TYPE,
    p_hora_apertura      IN comercio_horario_comercial.hora_apertura%TYPE,
    p_hora_cierre        IN comercio_horario_comercial.hora_cierre%TYPE,
    p_nombre_estado      IN opera_cerca.nombre_estado%TYPE,
    p_nombre_municipio   IN opera_cerca.nombre_municipio%TYPE,
    p_nombre_parroquia   IN opera_cerca.nombre_parroquia%TYPE,
    p_nombre_hito        IN opera_cerca.nombre_hito%TYPE
  );
END pkg_b3_crud03;
/

CREATE OR REPLACE PACKAGE BODY pkg_b3_crud03 AS
  PROCEDURE pr_registrar_comercio(
    p_usuario            IN cuenta_aplicacion.usuario%TYPE,
    p_hash_clave         IN cuenta_aplicacion.hash_clave%TYPE,
    p_rif_comercio       IN comercio_o_aliado.rif_comercio%TYPE,
    p_razon_social       IN comercio_o_aliado.razon_social%TYPE,
    p_cuenta_bancaria    IN comercio_o_aliado.cuenta_bancaria%TYPE,
    p_categoria          IN comercio_o_aliado.categoria_comercial%TYPE,
    p_permiso_sanitario  IN comercio_o_aliado.permiso_sanitario%TYPE,
    p_aforo              IN comercio_o_aliado.aforo%TYPE,
    p_hora_apertura      IN comercio_horario_comercial.hora_apertura%TYPE,
    p_hora_cierre        IN comercio_horario_comercial.hora_cierre%TYPE,
    p_nombre_estado      IN opera_cerca.nombre_estado%TYPE,
    p_nombre_municipio   IN opera_cerca.nombre_municipio%TYPE,
    p_nombre_parroquia   IN opera_cerca.nombre_parroquia%TYPE,
    p_nombre_hito        IN opera_cerca.nombre_hito%TYPE
  ) IS
    v_id_objeto_reservable objeto_reservable.id_objeto_reservable%TYPE;
    v_id_validador         validador.id_validador%TYPE;
    v_usuario              cuenta_aplicacion.usuario%TYPE;
  BEGIN
    v_usuario := LOWER(TRIM(p_usuario));

    IF v_usuario IS NULL OR p_hash_clave IS NULL
       OR p_rif_comercio IS NULL OR p_razon_social IS NULL
       OR p_cuenta_bancaria IS NULL OR p_categoria IS NULL
       OR p_aforo IS NULL OR p_hora_apertura IS NULL OR p_hora_cierre IS NULL
       OR p_nombre_estado IS NULL OR p_nombre_municipio IS NULL
       OR p_nombre_parroquia IS NULL OR p_nombre_hito IS NULL
    THEN
      RAISE_APPLICATION_ERROR(-20103, 'Faltan datos obligatorios para registrar el comercio.');
    END IF;

    INSERT INTO objeto_reservable (id_objeto_reservable)
    VALUES (NULL)
    RETURNING id_objeto_reservable INTO v_id_objeto_reservable;

    INSERT INTO validador (id_validador)
    VALUES (NULL)
    RETURNING id_validador INTO v_id_validador;

    INSERT INTO comercio_o_aliado (
      rif_comercio, razon_social, cuenta_bancaria, categoria_comercial,
      permiso_sanitario, aforo, id_objeto_reservable, id_validador
    ) VALUES (
      p_rif_comercio, TRIM(p_razon_social), TRIM(p_cuenta_bancaria),
      TRIM(p_categoria), p_permiso_sanitario, p_aforo,
      v_id_objeto_reservable, v_id_validador
    );

    INSERT INTO comercio_horario_comercial (
      rif_comercio, hora_apertura, hora_cierre
    ) VALUES (
      p_rif_comercio, p_hora_apertura, p_hora_cierre
    );

    INSERT INTO opera_cerca (
      rif_comercio, nombre_estado, nombre_municipio,
      nombre_parroquia, nombre_hito
    ) VALUES (
      p_rif_comercio, p_nombre_estado, p_nombre_municipio,
      p_nombre_parroquia, p_nombre_hito
    );

    INSERT INTO cuenta_aplicacion (
      usuario, hash_clave, rol, activo, rif_comercio
    ) VALUES (
      v_usuario, p_hash_clave, 'comercio', 'S', p_rif_comercio
    );
  END pr_registrar_comercio;
END pkg_b3_crud03;
/
SHOW ERRORS PACKAGE pkg_b3_crud03
SHOW ERRORS PACKAGE BODY pkg_b3_crud03
