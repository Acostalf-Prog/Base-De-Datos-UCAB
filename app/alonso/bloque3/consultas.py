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