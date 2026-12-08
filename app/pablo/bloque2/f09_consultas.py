"""Consultas y operaciones de F-09 sobre rutas e incidencias."""
import json

from . import db

SEVERIDADES = ("baja", "media", "crítica")

_ELEMENTOS_RUTA = """
elementos_ruta AS (
    SELECT h.id_elemento_afectable, 'hito' AS tipo_elemento,
           h.nombre_hito AS elemento, h.estado_operativo AS estado_elemento
      FROM compone c
      JOIN hito h ON h.id_punto_de_ruta=c.id_punto_de_ruta
     WHERE c.nombre_estado=:e AND c.nombre_municipio=:m AND c.nombre_ruta=:r
    UNION ALL
    SELECT v.id_elemento_afectable, 'vía',
           v.nombre_via, v.estado
      FROM se_despliega s
      JOIN via v ON v.nombre_estado=s.via_nombre_estado
                AND v.nombre_municipio=s.via_nombre_municipio
                AND v.nombre_via=s.via_nombre_via
     WHERE s.ruta_nombre_estado=:e AND s.ruta_nombre_municipio=:m
       AND s.ruta_nombre_ruta=:r
    UNION ALL
    SELECT t.id_elemento_afectable, 'tramo',
           'Tramo ' || TO_CHAR(t.numero_tramo) || ' de ' || v.nombre_via,
           v.estado
      FROM se_despliega s
      JOIN via v ON v.nombre_estado=s.via_nombre_estado
                AND v.nombre_municipio=s.via_nombre_municipio
                AND v.nombre_via=s.via_nombre_via
      JOIN tramo_de_via t ON t.nombre_estado=v.nombre_estado
                          AND t.nombre_municipio=v.nombre_municipio
                          AND t.nombre_via=v.nombre_via
     WHERE s.ruta_nombre_estado=:e AND s.ruta_nombre_municipio=:m
       AND s.ruta_nombre_ruta=:r
)
"""

_TODOS_LOS_ELEMENTOS = """
elementos_ruta AS (
    SELECT h.id_elemento_afectable, 'hito' AS tipo_elemento,
           h.nombre_hito AS elemento, h.estado_operativo AS estado_elemento
      FROM hito h
    UNION ALL
    SELECT v.id_elemento_afectable, 'vía',
           v.nombre_via, v.estado
      FROM via v
    UNION ALL
    SELECT t.id_elemento_afectable, 'tramo',
           'Tramo ' || TO_CHAR(t.numero_tramo) || ' de ' || v.nombre_via,
           v.estado
      FROM tramo_de_via t
      JOIN via v ON v.nombre_estado=t.nombre_estado
                AND v.nombre_municipio=t.nombre_municipio
                AND v.nombre_via=t.nombre_via
)
"""

_CONSULTAR_INCIDENCIAS = """
SELECT i.numero_reporte, i.estado, i.severidad, i.narrativa,
       i.fecha_hora_deteccion,
       COALESCE(p.fecha_prorrogada, i.fecha_estimada_resolucion)
           AS fecha_estimada_efectiva,
       i.id_elemento_afectable, e.tipo_elemento, e.elemento,
       e.estado_elemento,
       i.verificador_rif_institucion, i.verificador_nombre_funcionario,
       i.cerrador_rif_institucion, i.cerrador_nombre_funcionario,
       CASE WHEN i.estado IN ('preliminar','activa')
                  AND COALESCE(p.fecha_prorrogada, i.fecha_estimada_resolucion)
                      < TRUNC(SYSDATE)
            THEN 1 ELSE 0 END AS alerta_vencida
  FROM incidencia i
  JOIN elementos_ruta e
    ON e.id_elemento_afectable=i.id_elemento_afectable
  LEFT JOIN (
       SELECT numero_reporte, MAX(nueva_fecha_estimada) AS fecha_prorrogada
         FROM incidencia_prorroga
        GROUP BY numero_reporte
  ) p ON p.numero_reporte=i.numero_reporte
"""


def serializar_clave(clave):
    return json.dumps(list(clave), ensure_ascii=False, separators=(",", ":"))


def listar_rutas(rol):
    rutas = db.consultar(rol, """
SELECT nombre_estado, nombre_municipio, nombre_ruta
  FROM ruta
 ORDER BY nombre_estado, nombre_municipio, nombre_ruta
""")
    for ruta in rutas:
        ruta["clave"] = serializar_clave((
            ruta["nombre_estado"], ruta["nombre_municipio"], ruta["nombre_ruta"]))
    return rutas


def elementos_ruta(rol, clave):
    return db.consultar(rol, f"""
WITH {_ELEMENTOS_RUTA}
SELECT id_elemento_afectable, tipo_elemento, elemento, estado_elemento
  FROM elementos_ruta
 WHERE id_elemento_afectable IS NOT NULL
 ORDER BY tipo_elemento, elemento
""", {"e": clave[0], "m": clave[1], "r": clave[2]})


def _obstaculos(rol, clave):
    binds = {"e": clave[0], "m": clave[1], "r": clave[2]}
    return db.consultar(rol, """
SELECT tipo, elemento, estado
  FROM (
    SELECT 'hito' AS tipo, h.nombre_hito AS elemento,
           h.estado_operativo AS estado
      FROM compone c
      JOIN hito h ON h.id_punto_de_ruta=c.id_punto_de_ruta
     WHERE c.nombre_estado=:e AND c.nombre_municipio=:m AND c.nombre_ruta=:r
    UNION ALL
    SELECT 'parada', p.nombre_parada, p.estado_disponibilidad
      FROM compone c
      JOIN parada_de_transporte p ON p.id_punto_de_ruta=c.id_punto_de_ruta
     WHERE c.nombre_estado=:e AND c.nombre_municipio=:m AND c.nombre_ruta=:r
    UNION ALL
    SELECT 'vía', v.nombre_via, v.estado
      FROM se_despliega s
      JOIN via v ON v.nombre_estado=s.via_nombre_estado
                AND v.nombre_municipio=s.via_nombre_municipio
                AND v.nombre_via=s.via_nombre_via
     WHERE s.ruta_nombre_estado=:e AND s.ruta_nombre_municipio=:m
       AND s.ruta_nombre_ruta=:r
  )
 ORDER BY tipo, elemento
""", binds)


def _consulta_incidencias(rol, elementos, binds, solo_abiertas):
    filtro = "WHERE i.estado IN ('preliminar','activa')" if solo_abiertas else ""
    return db.consultar(rol, f"""
WITH {elementos}
{_CONSULTAR_INCIDENCIAS}
{filtro}
 ORDER BY i.fecha_hora_deteccion DESC, i.numero_reporte DESC
""", binds)


def incidencias_de_ruta(rol, clave):
    return _consulta_incidencias(
        rol, _ELEMENTOS_RUTA,
        {"e": clave[0], "m": clave[1], "r": clave[2]}, True)


def listar_incidencias(rol):
    return _consulta_incidencias(rol, _TODOS_LOS_ELEMENTOS, {}, False)


def reporte(rol, clave):
    binds = {"e": clave[0], "m": clave[1], "r": clave[2]}
    ruta = db.consultar_una(rol, """
SELECT nombre_estado, nombre_municipio, nombre_ruta,
       TRUNC(SYSDATE) AS fecha_consulta
  FROM ruta
 WHERE nombre_estado=:e AND nombre_municipio=:m AND nombre_ruta=:r
""", binds)
    if ruta is None:
        return None

    obstaculos = _obstaculos(rol, clave)
    incidencias = incidencias_de_ruta(rol, clave)
    incidencias_activas = [
        fila for fila in incidencias if fila["estado"] == "activa"
    ]
    no_viable = any(
        (fila["tipo"] == "hito" and fila["estado"] in (
            "clausurado temporalmente", "cerrado permanentemente"))
        or (fila["tipo"] == "vía"
            and fila["estado"] == "cierre total por mantenimiento")
        for fila in obstaculos
    )
    con_restricciones = bool(incidencias_activas) or any(
        fila["tipo"] == "parada" and fila["estado"] in (
            "en mantenimiento", "fuera de servicio")
        for fila in obstaculos
    )
    viabilidad = (
        "No viable" if no_viable
        else "Con restricciones" if con_restricciones
        else "Viable"
    )
    impedimentos = [
        fila for fila in obstaculos
        if (fila["tipo"] == "hito" and fila["estado"] in (
            "en restauración", "clausurado temporalmente",
            "cerrado permanentemente"))
        or (fila["tipo"] == "vía"
            and fila["estado"] == "cierre total por mantenimiento")
        or (fila["tipo"] == "parada" and fila["estado"] in (
            "en mantenimiento", "fuera de servicio"))
    ]
    ruta["clave"] = serializar_clave(clave)
    alertas = [fila for fila in incidencias if fila["alerta_vencida"]]
    return {
        "ruta": ruta, "viabilidad": viabilidad,
        "impedimentos": impedimentos, "incidencias": incidencias,
        "alertas": alertas,
        "resumen": {
            "hitos_restauracion": sum(
                fila["tipo"] == "hito" and fila["estado"] == "en restauración"
                for fila in obstaculos),
            "paradas_mantenimiento": sum(
                fila["tipo"] == "parada" and fila["estado"] in (
                    "en mantenimiento", "fuera de servicio")
                for fila in obstaculos),
            "incidencias_activas": len(incidencias_activas),
        },
    }


def id_reportante(rol, identificacion):
    if rol == "visitante":
        fila = db.consultar_una(rol, """
SELECT id_reportante
  FROM visitante
 WHERE tipo_documento=:tipo AND numero_documento=:numero
""", {"tipo": identificacion["tipo_documento"],
       "numero": identificacion["numero_documento"]})
    elif rol == "guia":
        fila = db.consultar_una(rol, """
SELECT id_reportante
  FROM guia_o_baquiano
 WHERE codigo_licencia=:licencia AND rtn=:rtn
""", {"licencia": identificacion["codigo_licencia"],
       "rtn": identificacion["rtn"]})
    else:
        raise ValueError("Solo visitantes y guías pueden reportar incidencias.")
    if fila is None or fila["id_reportante"] is None:
        raise ValueError("No se encontró el visitante o guía indicado.")
    return fila["id_reportante"]


def crear_incidencia(rol, id_elemento, id_persona, severidad,
                     narrativa, deteccion, fecha_estimada):
    db.ejecutar(rol, [(
        "INSERT INTO incidencia "
        "(estado,severidad,narrativa,fecha_hora_deteccion,"
        "fecha_estimada_resolucion,id_elemento_afectable,id_reportante) "
        "VALUES ('preliminar',:severidad,:narrativa,:deteccion,"
        ":estimada,:elemento,:reportante)",
        {"severidad": severidad, "narrativa": narrativa,
         "deteccion": deteccion, "estimada": fecha_estimada,
         "elemento": id_elemento, "reportante": id_persona},
    )])


def obtener_incidencia(rol, numero):
    return db.consultar_una(rol, """
SELECT i.estado,
       COALESCE((SELECT MAX(p.nueva_fecha_estimada)
                   FROM incidencia_prorroga p
                  WHERE p.numero_reporte=i.numero_reporte),
                i.fecha_estimada_resolucion) AS fecha_estimada_efectiva
  FROM incidencia i
 WHERE i.numero_reporte=:numero
""", {"numero": numero})


def funcionarios(rol):
    return db.consultar(rol, """
SELECT rif_institucion, nombre_funcionario
  FROM funcionario_publico
 ORDER BY rif_institucion, nombre_funcionario
""")


def verificar(rol, numero, severidad, funcionario):
    db.ejecutar(rol, [(
        "BEGIN pkg_b2_gestion_incidencias.verificar_incidencia("
        ":numero,:severidad,:rif,:funcionario); END;",
        {"numero": numero, "severidad": severidad,
         "rif": funcionario[0], "funcionario": funcionario[1]},
    )])


def prorrogar(rol, numero, nueva_fecha, justificacion):
    db.ejecutar(rol, [(
        "BEGIN pkg_b2_gestion_incidencias.prorrogar_incidencia("
        ":numero,:fecha,:justificacion); END;",
        {"numero": numero, "fecha": nueva_fecha,
         "justificacion": justificacion},
    )])


def actualizar_severidad(rol, numero, severidad):
    afectadas = db.ejecutar(rol, [(
        "UPDATE incidencia SET severidad=:severidad "
        "WHERE numero_reporte=:numero AND estado='activa'",
        {"numero": numero, "severidad": severidad},
    )])
    if not afectadas or afectadas[0] == 0:
        raise ValueError("La incidencia ya no está activa.")


def cerrar(rol, numero, funcionario):
    db.ejecutar(rol, [(
        "BEGIN pkg_b2_gestion_incidencias.cerrar_incidencia("
        ":numero,:rif,:funcionario); END;",
        {"numero": numero, "rif": funcionario[0],
         "funcionario": funcionario[1]},
    )])
