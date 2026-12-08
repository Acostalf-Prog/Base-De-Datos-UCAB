"""
Consultas mínimas del módulo Bloque 3.
"""

from . import db
import math


def listar_comercios(rol):
    return db.consultar(
        rol,
        """
        SELECT rif_comercio,
               razon_social,
               categoria_comercial,
               permiso_sanitario,
               aforo
          FROM vw_comercio_publico
         ORDER BY razon_social
        """,
    )


def listar_instituciones(rol, rif_institucion=None):
    if rol == "institucion":
        if not rif_institucion:
            return []

        return db.consultar(
            rol,
            """
            SELECT rif_institucion,
                   denominacion_oficial,
                   decreto_adscripcion,
                   nivel_territorial_competencia,
                   nombre_funcionario_enlace
              FROM institucion
             WHERE rif_institucion = :rif_institucion
             ORDER BY denominacion_oficial
            """,
            {"rif_institucion": rif_institucion},
        )

    return db.consultar(
        rol,
        """
        SELECT rif_institucion,
               denominacion_oficial,
               decreto_adscripcion,
               nivel_territorial_competencia,
               nombre_funcionario_enlace
          FROM institucion
         ORDER BY denominacion_oficial
        """,
    )


def listar_experiencias(rol):
    return db.consultar(
        rol,
        """
        SELECT titulo,
               fecha_activacion,
               fecha_vencimiento,
               porcentaje_descuento,
               cupo_maximo,
               codigo_promocional,
               precio_total,
               descripcion,
               rif_comercio,
               nombre_estado,
               nombre_municipio,
               nombre_ruta,
               codigo_licencia,
               rtn
          FROM experiencia_promocional
         ORDER BY fecha_activacion DESC, titulo
        """,
    )


def listar_visitantes(rol, tipo_documento=None, numero_documento=None):
    if rol == "visitante":
        if not tipo_documento or not numero_documento:
            return []

        return db.consultar(
            rol,
            """
            SELECT nombres, apellidos, pais_origen, idioma_nativo
              FROM visitante
             WHERE tipo_documento = :tipo_documento
               AND numero_documento = :numero_documento
             ORDER BY apellidos, nombres
            """,
            {
                "tipo_documento": tipo_documento,
                "numero_documento": numero_documento,
            },
        )

    return db.consultar(
        rol,
        """
        SELECT nombres, apellidos, pais_origen, idioma_nativo
          FROM visitante
         ORDER BY apellidos, nombres
        """,
    )


def listar_guias(rol, codigo_licencia=None, rtn=None):
    if rol == "guia":
        if not codigo_licencia or not rtn:
            return []

        return db.consultar(
            rol,
            """
            SELECT codigo_licencia,
                   rtn,
                   anios_trayectoria,
                   tarifa_horaria,
                   zona_asignada,
                   acreditacion_oficial
              FROM guia_o_baquiano
             WHERE codigo_licencia = :codigo_licencia
               AND rtn = :rtn
             ORDER BY codigo_licencia, rtn
            """,
            {
                "codigo_licencia": codigo_licencia,
                "rtn": rtn,
            },
        )

    return db.consultar(
        rol,
        """
        SELECT codigo_licencia,
               rtn,
               anios_trayectoria,
               tarifa_horaria,
               zona_asignada,
               acreditacion_oficial
          FROM guia_o_baquiano
         ORDER BY codigo_licencia, rtn
        """,
    )


def listar_credenciales(rol):
    return db.consultar(
        rol,
        """
        SELECT codigo_verificacion,
               fecha_hora_programada,
               monto_abonado,
               cantidad_beneficiarios,
               estado
          FROM credencial_digital
         ORDER BY fecha_hora_programada DESC, codigo_verificacion
        """,
    )


def rutas_rc03(rol):
    return db.consultar(
        rol,
        """
        SELECT nombre_estado, nombre_municipio, nombre_ruta, duracion_estimada
          FROM ruta
         ORDER BY nombre_estado, nombre_municipio, nombre_ruta
        """,
    )


def categorias_rc03(rol):
    return [
        fila["categoria_comercial"]
        for fila in db.consultar(
            rol,
            """
            SELECT DISTINCT categoria_comercial
              FROM vw_comercio_publico
             ORDER BY categoria_comercial
            """,
        )
    ]


def puntos_rc03(rol, ruta):
    return db.consultar(
        rol,
        """
        SELECT c.orden,
               CASE
                 WHEN h.id_punto_de_ruta IS NOT NULL THEN 'hito'
                 WHEN p.id_punto_de_ruta IS NOT NULL THEN 'parada'
                 ELSE 'sin detalle'
               END AS tipo,
               COALESCE(h.nombre_hito, p.nombre_parada) AS nombre,
               COALESCE(h.latitud, p.latitud) AS latitud,
               COALESCE(h.longitud, p.longitud) AS longitud
          FROM compone c
          LEFT JOIN hito h
            ON h.id_punto_de_ruta = c.id_punto_de_ruta
          LEFT JOIN parada_de_transporte p
            ON p.id_punto_de_ruta = c.id_punto_de_ruta
         WHERE c.nombre_estado = :estado
           AND c.nombre_municipio = :municipio
           AND c.nombre_ruta = :ruta
         ORDER BY c.orden
        """,
        {
            "estado": ruta["nombre_estado"],
            "municipio": ruta["nombre_municipio"],
            "ruta": ruta["nombre_ruta"],
        },
    )


def servicios_rc03(rol, ruta, categoria):
    return db.consultar(
        rol,
        """
        SELECT c.orden,
               v.razon_social AS nombre_servicio,
               v.categoria_comercial,
               h.nombre_hito,
               h.nombre_estado,
               h.nombre_municipio,
               h.nombre_parroquia,
               h.latitud,
               h.longitud,
               LISTAGG(
                   ch.hora_apertura || '-' || ch.hora_cierre,
                   '; '
               ) WITHIN GROUP (ORDER BY ch.hora_apertura) AS horario
          FROM compone c
          JOIN hito h
            ON h.id_punto_de_ruta = c.id_punto_de_ruta
          JOIN opera_cerca oc
            ON oc.nombre_estado = h.nombre_estado
           AND oc.nombre_municipio = h.nombre_municipio
           AND oc.nombre_parroquia = h.nombre_parroquia
           AND oc.nombre_hito = h.nombre_hito
          JOIN vw_comercio_publico v
            ON v.rif_comercio = oc.rif_comercio
          LEFT JOIN comercio_horario_comercial ch
            ON ch.rif_comercio = v.rif_comercio
         WHERE c.nombre_estado = :estado
           AND c.nombre_municipio = :municipio
           AND c.nombre_ruta = :ruta
           AND v.categoria_comercial = :categoria
         GROUP BY c.orden,
                  v.razon_social,
                  v.categoria_comercial,
                  h.nombre_hito,
                  h.nombre_estado,
                  h.nombre_municipio,
                  h.nombre_parroquia,
                  h.latitud,
                  h.longitud
         ORDER BY c.orden, v.razon_social
        """,
        {
            "estado": ruta["nombre_estado"],
            "municipio": ruta["nombre_municipio"],
            "ruta": ruta["nombre_ruta"],
            "categoria": categoria,
        },
    )


def reporte_rc03(rol, ruta, categoria, modo, latitud=None, longitud=None):
    puntos = puntos_rc03(rol, ruta)
    if not puntos:
        return [], [], None

    inicio_orden = puntos[0]["orden"]
    punto_partida = puntos[0]["nombre"] or "Inicio de la ruta"

    if modo == "actual":
        hitos = [
            p for p in puntos
            if p["tipo"] == "hito"
            and p["latitud"] is not None
            and p["longitud"] is not None
        ]
        if not hitos:
            return puntos, [], None

        def distancia_km(punto):
            lat1 = math.radians(float(latitud))
            lon1 = math.radians(float(longitud))
            lat2 = math.radians(float(punto["latitud"]))
            lon2 = math.radians(float(punto["longitud"]))
            dlat = lat2 - lat1
            dlon = lon2 - lon1
            a = (
                math.sin(dlat / 2) ** 2
                + math.cos(lat1) * math.cos(lat2)
                * math.sin(dlon / 2) ** 2
            )
            return 6371 * 2 * math.asin(math.sqrt(min(1, a)))

        origen = min(hitos, key=distancia_km)
        inicio_orden = origen["orden"]
        punto_partida = origen["nombre"] or "Hito más cercano"

    servicios = servicios_rc03(rol, ruta, categoria)
    orden_final = puntos[-1]["orden"]
    tramo_total = orden_final - puntos[0]["orden"]

    resultado = []
    for servicio in servicios:
        if servicio["orden"] < inicio_orden:
            continue

        if tramo_total <= 0:
            llegada = 0.0
        else:
            fraccion = (servicio["orden"] - inicio_orden) / tramo_total
            llegada = float(ruta["duracion_estimada"]) * fraccion

        fila = dict(servicio)
        fila["llegada_horas"] = round(llegada, 2)
        resultado.append(fila)

    return puntos, resultado, punto_partida


def obtener_visitante(rol, tipo_documento, numero_documento):
    if rol != "visitante" or not tipo_documento or not numero_documento:
        return None
    return db.consultar_una(
        rol,
        """
        SELECT tipo_documento,
               numero_documento,
               nombres,
               apellidos,
               pais_origen,
               idioma_nativo,
               grupo_sanguineo,
               telefono_emergencia
          FROM visitante
         WHERE tipo_documento = :tipo_documento
           AND numero_documento = :numero_documento
        """,
        {
            "tipo_documento": tipo_documento,
            "numero_documento": numero_documento,
        },
    )


def obtener_accesibilidad(rol, tipo_documento, numero_documento):
    if rol != "visitante" or not tipo_documento or not numero_documento:
        return []
    return [
        fila["accesibilidad"]
        for fila in db.consultar(
            rol,
            """
            SELECT accesibilidad
              FROM visitante_accesibilidad
             WHERE tipo_documento = :tipo_documento
               AND numero_documento = :numero_documento
             ORDER BY accesibilidad
            """,
            {
                "tipo_documento": tipo_documento,
                "numero_documento": numero_documento,
            },
        )
    ]


def obtener_guia(rol, codigo_licencia, rtn):
    if rol != "guia" or not codigo_licencia or not rtn:
        return None
    guia = db.consultar_una(
        rol,
        """
        SELECT codigo_licencia,
               rtn,
               anios_trayectoria,
               tarifa_horaria,
               zona_asignada,
               acreditacion_oficial
          FROM guia_o_baquiano
         WHERE codigo_licencia = :codigo_licencia
           AND rtn = :rtn
        """,
        {"codigo_licencia": codigo_licencia, "rtn": rtn},
    )
    if guia:
        idiomas = db.consultar(
            rol,
            """
            SELECT idioma
              FROM guia_idioma
             WHERE codigo_licencia = :codigo_licencia
               AND rtn = :rtn
             ORDER BY idioma
            """,
            {"codigo_licencia": codigo_licencia, "rtn": rtn},
        )
        guia["idiomas"] = [fila["idioma"] for fila in idiomas]
    return guia


def verificar_credencial(rol, codigo):
    if not codigo:
        return None
    return db.consultar_una(
        rol,
        """
        SELECT c.codigo_verificacion,
               c.estado,
               c.fecha_hora_programada,
               c.monto_abonado,
               c.cantidad_beneficiarios,
               c.id_objeto_reservable,
               h.nombre_hito AS reserva_hito,
               co.razon_social AS reserva_comercio,
               v.nombres,
               v.apellidos
          FROM credencial_digital c
          LEFT JOIN hito h
            ON h.id_objeto_reservable = c.id_objeto_reservable
          LEFT JOIN comercio_o_aliado co
            ON co.id_objeto_reservable = c.id_objeto_reservable
          LEFT JOIN visitante v
            ON v.tipo_documento = c.tipo_documento
           AND v.numero_documento = c.numero_documento
         WHERE c.codigo_verificacion = :codigo
        """,
        {"codigo": codigo},
    )


def experiencias_rc07(rol, ruta):
    if not ruta:
        return []
    return db.consultar(
        rol,
        """
        SELECT titulo,
               fecha_activacion,
               fecha_vencimiento,
               precio_total,
               porcentaje_descuento,
               cupo_maximo,
               codigo_promocional,
               descripcion
          FROM experiencia_promocional
         WHERE nombre_estado = :estado
           AND nombre_municipio = :municipio
           AND nombre_ruta = :ruta
           AND fecha_activacion <= SYSDATE
           AND fecha_vencimiento >= SYSDATE
         ORDER BY fecha_vencimiento, titulo
        """,
        {
            "estado": ruta[0],
            "municipio": ruta[1],
            "ruta": ruta[2],
        },
    )


def rutas_rc10(rol, tiempo_horas, categoria=None, hora_inicio=None):
    if tiempo_horas is None:
        return []
    binds = {"tiempo": tiempo_horas}
    filtro_categoria = ""
    if categoria:
        filtro_categoria = """
           AND EXISTS (
               SELECT 1
                 FROM tematiza t
                WHERE t.nombre_estado = r.nombre_estado
                  AND t.nombre_municipio = r.nombre_municipio
                  AND t.nombre_ruta = r.nombre_ruta
                  AND t.nombre_categoria = :categoria
           )
        """
        binds["categoria"] = categoria
    return db.consultar(
        rol,
        """
        SELECT r.nombre_estado,
               r.nombre_municipio,
               r.nombre_ruta,
               r.duracion_estimada,
               r.nivel_dificultad,
               r.mejor_horario_inicio,
               (
                   SELECT AVG(e.calificacion)
                     FROM evaluacion e
                    WHERE e.id_objeto_evaluable = r.id_objeto_evaluable
                      AND e.marca_verificacion = 1
               ) AS calificacion_promedio
          FROM ruta r
         WHERE r.duracion_estimada <= :tiempo
        """ + filtro_categoria + """
         ORDER BY ABS(
                    NVL2(r.mejor_horario_inicio,
                         TO_NUMBER(REPLACE(r.mejor_horario_inicio, ':', '.')),
                         24)
                 )
        """,
        binds,
    )


def guia_rc10(rol, ruta, idioma=None):
    binds = {
        "estado": ruta["nombre_estado"],
        "municipio": ruta["nombre_municipio"],
        "ruta": ruta["nombre_ruta"],
    }
    filtro_idioma = ""
    if idioma:
        filtro_idioma = " AND gi.idioma = :idioma"
        binds["idioma"] = idioma
    return db.consultar_una(
        rol,
        """
        SELECT g.codigo_licencia,
               g.rtn,
               g.tarifa_horaria,
               g.zona_asignada,
               g.acreditacion_oficial
          FROM acompana a
          JOIN guia_o_baquiano g
            ON g.codigo_licencia = a.codigo_licencia
           AND g.rtn = a.rtn
          JOIN guia_idioma gi
            ON gi.codigo_licencia = g.codigo_licencia
           AND gi.rtn = g.rtn
         WHERE a.nombre_estado = :estado
           AND a.nombre_municipio = :municipio
           AND a.nombre_ruta = :ruta
        """ + filtro_idioma + """
         ORDER BY g.tarifa_horaria, g.codigo_licencia
         FETCH FIRST 1 ROW ONLY
        """,
        binds,
    )