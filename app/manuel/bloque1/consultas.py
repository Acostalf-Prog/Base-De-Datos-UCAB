"""
Consultas y operaciones del módulo F-01 «Ficha integral de hitos» (Bloque 1).

Quién modifica qué (todo lo hace la cuenta del rol, no la aplicación):
  * Lecturas ............ cualquier rol (la custodia solo institución y ente).
  * Altas y bajas ....... paquete PKG_HITO (garantiza RR-02 y RR-33).
  * Estado operativo, coordenadas, eventos ... UPDATE / INSERT / DELETE directos con los
    privilegios que el script 06 otorgó a ROL_INSTITUCION.
"""
import unicodedata

from . import db

# ---------------------------------------------------------------- utilidades

def _clave(alias, base="h"):
    """Condición SQL que une la tabla `alias` con el hito `base` por su clave de 4 campos."""
    return (f"{alias}.nombre_estado = {base}.nombre_estado "
            f"AND {alias}.nombre_municipio = {base}.nombre_municipio "
            f"AND {alias}.nombre_parroquia = {base}.nombre_parroquia "
            f"AND {alias}.nombre_hito = {base}.nombre_hito")


CLAVE_BINDS = (":e", ":m", ":p", ":h")


def _clave_literal(alias):
    """Condición SQL del hito identificado por las variables :e, :m, :p, :h."""
    return (f"{alias}.nombre_estado = :e AND {alias}.nombre_municipio = :m "
            f"AND {alias}.nombre_parroquia = :p AND {alias}.nombre_hito = :h")


_DE = "ÁÉÍÓÚÜ"
_A = "AEIOUU"


def _sin_tildes_sql(columna):
    return f"TRANSLATE(UPPER({columna}), '{_DE}', '{_A}')"


def _normalizar(texto):
    """Mayúsculas y sin tildes (conserva la Ñ), para búsquedas que ignoran acentos."""
    texto = texto.strip().upper()
    return texto.translate({ord(a): b for a, b in zip(_DE, _A)})


def _escapar_like(texto):
    return texto.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_")


# ---------------------------------------------------------------- listado

# Lista blanca: la columna de ordenamiento viene del usuario, pero SOLO se usan estas expresiones.
ORDEN = {
    "hito":         "UPPER(h.nombre_hito)",
    "estado":       "h.nombre_estado",
    "municipio":    "h.nombre_municipio",
    "estado_op":    "h.estado_operativo",
    "acceso":       "h.libre_acceso",
    "eventos":      "n_eventos",
    "calificacion": "calificacion",
}
ORDEN_POR_DEFECTO = "hito"


def _filtros(f):
    donde, binds = [], {}
    if f.get("q"):
        patron = "%" + _escapar_like(_normalizar(f["q"])) + "%"
        donde.append("(" + " OR ".join(
            f"{_sin_tildes_sql(c)} LIKE :q ESCAPE '\\'"
            for c in ("h.nombre_hito", "h.nombre_municipio", "h.nombre_parroquia")) + ")")
        binds["q"] = patron
    if f.get("estado"):
        donde.append("h.nombre_estado = :estado")
        binds["estado"] = f["estado"]
    if f.get("categoria"):
        donde.append(f"EXISTS (SELECT 1 FROM clasifica c2 WHERE {_clave('c2')} "
                     "AND c2.nombre_categoria = :categoria)")
        binds["categoria"] = f["categoria"]
    if f.get("estado_op"):
        donde.append("h.estado_operativo = :estado_op")
        binds["estado_op"] = f["estado_op"]
    if f.get("acceso") in ("0", "1"):
        donde.append("h.libre_acceso = :acceso")
        binds["acceso"] = int(f["acceso"])
    if f.get("proximos") == "1":
        donde.append(f"EXISTS (SELECT 1 FROM evento e2 WHERE {_clave('e2')} "
                     "AND e2.fecha_fin >= TRUNC(SYSDATE))")
    clausula = ("WHERE " + " AND ".join(donde)) if donde else ""
    return clausula, binds


_SELECT_LISTADO = f"""
SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
       h.estado_operativo, h.libre_acceso,
       (SELECT LISTAGG(c.nombre_categoria, ', ') WITHIN GROUP (ORDER BY c.nombre_categoria)
          FROM clasifica c WHERE {_clave('c')}) AS categorias,
       (SELECT COUNT(*) FROM evento e WHERE {_clave('e')}) AS n_eventos,
       (SELECT ROUND(AVG(v.calificacion), 2) FROM evaluacion v
         WHERE v.id_objeto_evaluable = h.id_objeto_evaluable) AS calificacion
  FROM hito h
"""


def listar_hitos(rol, filtros, orden, direccion, pagina, tamano):
    """Devuelve (filas, total_filas, pagina_real)."""
    donde, binds = _filtros(filtros)
    total = db.consultar_una(rol, f"SELECT COUNT(*) AS total FROM hito h {donde}", binds)["total"]
    paginas = max(1, -(-total // tamano))
    pagina = min(max(1, pagina), paginas)

    columna = ORDEN.get(orden, ORDEN[ORDEN_POR_DEFECTO])
    sentido = "DESC" if direccion == "desc" else "ASC"
    sql = (_SELECT_LISTADO + donde +
           f" ORDER BY {columna} {sentido} NULLS LAST, h.nombre_hito, h.nombre_parroquia"
           " OFFSET :desde ROWS FETCH NEXT :cuantas ROWS ONLY")
    binds = dict(binds, desde=(pagina - 1) * tamano, cuantas=tamano)
    return db.consultar(rol, sql, binds), total, pagina


def listar_hitos_todos(rol, filtros, orden, direccion):
    """Todas las filas del filtro (sin paginar): alimenta la exportación a CSV."""
    donde, binds = _filtros(filtros)
    columna = ORDEN.get(orden, ORDEN[ORDEN_POR_DEFECTO])
    sentido = "DESC" if direccion == "desc" else "ASC"
    sql = (_SELECT_LISTADO + donde +
           f" ORDER BY {columna} {sentido} NULLS LAST, h.nombre_hito, h.nombre_parroquia")
    return db.consultar(rol, sql, binds)


def estados(rol):
    return [f["nombre_estado"] for f in
            db.consultar(rol, "SELECT nombre_estado FROM estado ORDER BY nombre_estado")]


def municipios(rol, estado):
    return [f["nombre_municipio"] for f in db.consultar(
        rol, "SELECT nombre_municipio FROM municipio WHERE nombre_estado = :e ORDER BY nombre_municipio",
        {"e": estado})]


def parroquias(rol, estado, municipio):
    return [f["nombre_parroquia"] for f in db.consultar(
        rol, "SELECT nombre_parroquia FROM parroquia WHERE nombre_estado = :e AND nombre_municipio = :m "
             "ORDER BY nombre_parroquia", {"e": estado, "m": municipio})]


def categorias(rol):
    return [f["nombre_categoria"] for f in
            db.consultar(rol, "SELECT nombre_categoria FROM categoria ORDER BY nombre_categoria")]


# ---------------------------------------------------------------- ficha (RC-01)

def _binds_clave(k):
    return {"e": k[0], "m": k[1], "p": k[2], "h": k[3]}


def obtener_hito(rol, k):
    return db.consultar_una(
        rol,
        f"""SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
                   h.latitud, h.longitud, h.elevacion, h.estado_operativo, h.libre_acceso,
                   h.id_objeto_evaluable
              FROM hito h WHERE {_clave_literal('h')}""",
        _binds_clave(k))


def horarios(rol, k):
    return db.consultar(
        rol, f"SELECT hora_apertura, hora_cierre FROM hito_horario_visita s "
             f"WHERE {_clave_literal('s')} ORDER BY hora_apertura", _binds_clave(k))


def categorias_del_hito(rol, k):
    return [f["nombre_categoria"] for f in db.consultar(
        rol, f"SELECT nombre_categoria FROM clasifica c WHERE {_clave_literal('c')} "
             "ORDER BY nombre_categoria", _binds_clave(k))]


def custodia(rol, k):
    """Solo institución y ente tienen SELECT sobre CUSTODIA; con otro rol no se consulta."""
    return [f["rif_institucion"] for f in db.consultar(
        rol, f"SELECT rif_institucion FROM custodia u WHERE {_clave_literal('u')} "
             "ORDER BY rif_institucion", _binds_clave(k))]


def eventos(rol, k):
    return db.consultar(
        rol,
        f"""SELECT nombre_evento, fecha_inicio, fecha_fin,
                   CASE WHEN fecha_fin < TRUNC(SYSDATE) THEN 'finalizado'
                        WHEN fecha_inicio > TRUNC(SYSDATE) THEN 'próximo'
                        ELSE 'en curso' END AS situacion
              FROM evento e WHERE {_clave_literal('e')}
             ORDER BY fecha_inicio DESC""", _binds_clave(k))


def anclaje(rol, k):
    return db.consultar_una(
        rol,
        f"""SELECT latitud, longitud, altitud_sobre_suelo, azimut, inclinacion, rotacion,
                   identificador_recurso_3d, radio_activacion_m, escala
              FROM anclaje_de_ra a WHERE {_clave_literal('a')}""", _binds_clave(k))


def resumen_evaluaciones(rol, id_objeto):
    """Resumen estadístico y últimas opiniones. No se expone el documento del visitante."""
    if id_objeto is None:
        return None
    resumen = db.consultar_una(
        rol,
        """SELECT COUNT(*) AS n, ROUND(AVG(calificacion), 2) AS promedio,
                  ROUND(AVG(seguridad_percibida), 2) AS seguridad,
                  NVL(SUM(marca_verificacion), 0) AS verificadas
             FROM evaluacion WHERE id_objeto_evaluable = :id""", {"id": id_objeto})
    distribucion = {f["calificacion"]: f["n"] for f in db.consultar(
        rol, "SELECT calificacion, COUNT(*) AS n FROM evaluacion "
             "WHERE id_objeto_evaluable = :id GROUP BY calificacion", {"id": id_objeto})}
    ultimas = db.consultar(
        rol,
        """SELECT codigo_resena, fecha_emision, opinion, marca_verificacion, calificacion,
                  seguridad_percibida
             FROM evaluacion WHERE id_objeto_evaluable = :id
            ORDER BY fecha_emision DESC FETCH FIRST 5 ROWS ONLY""", {"id": id_objeto})
    return {"resumen": resumen, "distribucion": distribucion, "ultimas": ultimas}


def rutas_del_hito(rol, k):
    """
    Rutas que incluyen el hito: Hito.id_punto_de_ruta -> Compone -> Ruta (Bloque 2).
    Estas tablas las crea Pablo; la ruta de la aplicación captura el error si aún no existen.
    """
    return db.consultar(
        rol,
        f"""SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta, r.duracion_estimada,
                   r.nivel_dificultad, c.orden
              FROM hito h
              JOIN compone c ON c.id_punto_de_ruta = h.id_punto_de_ruta
              JOIN ruta r ON r.nombre_estado = c.nombre_estado
                         AND r.nombre_municipio = c.nombre_municipio
                         AND r.nombre_ruta = c.nombre_ruta
             WHERE {_clave_literal('h')}
             ORDER BY r.nombre_ruta""", _binds_clave(k))


def violaciones(rol):
    return db.consultar(
        rol, "SELECT regla, nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, detalle "
             "FROM v_b1_violaciones ORDER BY regla, nombre_hito")


# ---------------------------------------------------------------- operaciones de gestión

def registrar_hito(rol, k, lat, lon, elev, estado_op, libre, cats, horarios_texto):
    return db.ejecutar(rol, [(
        "BEGIN pkg_hito.registrar(:e, :m, :p, :h, :lat, :lon, :elev, :eo, :libre, :cats, :hor); END;",
        dict(_binds_clave(k), lat=lat, lon=lon, elev=elev, eo=estado_op, libre=libre,
             cats=cats, hor=horarios_texto))])


def cambiar_estado_operativo(rol, k, estado_op):
    return db.ejecutar(rol, [(
        f"UPDATE hito SET estado_operativo = :eo WHERE {_clave_literal('hito')}",
        dict(_binds_clave(k), eo=estado_op))])


def cambiar_coordenadas(rol, k, lat, lon, elev):
    return db.ejecutar(rol, [(
        f"UPDATE hito SET latitud = :lat, longitud = :lon, elevacion = :elev "
        f"WHERE {_clave_literal('hito')}",
        dict(_binds_clave(k), lat=lat, lon=lon, elev=elev))])


def cambiar_acceso(rol, k, libre, horarios_texto):
    return db.ejecutar(rol, [(
        "BEGIN pkg_hito.cambiar_libre_acceso(:e, :m, :p, :h, :libre, :hor); END;",
        dict(_binds_clave(k), libre=libre, hor=horarios_texto))])


def agregar_horario(rol, k, apertura, cierre):
    return db.ejecutar(rol, [(
        "BEGIN pkg_hito.agregar_horario(:e, :m, :p, :h, :ap, :ci); END;",
        dict(_binds_clave(k), ap=apertura, ci=cierre))])


def quitar_horario(rol, k, apertura, cierre):
    return db.ejecutar(rol, [(
        "BEGIN pkg_hito.quitar_horario(:e, :m, :p, :h, :ap, :ci); END;",
        dict(_binds_clave(k), ap=apertura, ci=cierre))])


def agregar_categoria(rol, k, categoria):
    return db.ejecutar(rol, [(
        "BEGIN pkg_hito.agregar_categoria(:e, :m, :p, :h, :cat); END;",
        dict(_binds_clave(k), cat=categoria))])


def quitar_categoria(rol, k, categoria):
    return db.ejecutar(rol, [(
        "BEGIN pkg_hito.quitar_categoria(:e, :m, :p, :h, :cat); END;",
        dict(_binds_clave(k), cat=categoria))])


def eliminar_hito(rol, k):
    return db.ejecutar(rol, [(
        "BEGIN pkg_hito.eliminar(:e, :m, :p, :h); END;", _binds_clave(k))])


def crear_evento(rol, k, nombre, inicio, fin):
    return db.ejecutar(rol, [(
        "INSERT INTO evento (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, "
        "nombre_evento, fecha_inicio, fecha_fin) VALUES (:e, :m, :p, :h, :ev, :ini, :fin)",
        dict(_binds_clave(k), ev=nombre, ini=inicio, fin=fin))])


def eliminar_evento(rol, k, nombre):
    return db.ejecutar(rol, [(
        f"DELETE FROM evento WHERE {_clave_literal('evento')} AND nombre_evento = :ev",
        dict(_binds_clave(k), ev=nombre))])
