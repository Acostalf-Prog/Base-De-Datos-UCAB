"""
Consultas y operaciones del módulo F-01 «Ficha integral de hitos» (Bloque 1).

Quién modifica qué (todo lo hace la cuenta del rol, no la aplicación):
  * Lecturas ............ cualquier rol (la custodia solo institución y ente).
  * Altas y bajas ....... paquete PKG_HITO (garantiza RR-02 y RR-33).
  * Estado operativo, coordenadas, eventos ... UPDATE / INSERT / DELETE directos con los
    privilegios que el script 06 otorgó a ROL_INSTITUCION.
"""
import re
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


def anclajes(rol, k):
    """Todos los anclajes de RA del hito (clave: hito + latitud + longitud + altitud sobre el suelo)."""
    return db.consultar(
        rol,
        f"""SELECT latitud, longitud, altitud_sobre_suelo, azimut, inclinacion, rotacion,
                   identificador_recurso_3d, radio_activacion_m, escala
              FROM anclaje_de_ra a WHERE {_clave_literal('a')}
             ORDER BY latitud, longitud, altitud_sobre_suelo""", _binds_clave(k))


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


def eliminar_evento(rol, k, nombre, inicio):
    """El evento se identifica por su hito, nombre y fecha de inicio (Entrega 1, CRUD-01)."""
    return db.ejecutar(rol, [(
        f"DELETE FROM evento WHERE {_clave_literal('evento')} AND nombre_evento = :ev "
        "AND fecha_inicio = :ini",
        dict(_binds_clave(k), ev=nombre, ini=inicio))])


# ---------------------------------------------------------------- F-05 · realidad aumentada (RC-05, M-05)
#
# Entrega 1, RC-05: «Dada una posición (latitud, longitud y elevación), ¿qué hitos cercanos poseen
# anclaje de realidad aumentada y qué recursos tridimensionales deben cargarse en la cámara?».
# Criterio de cálculo (M-05): «La distancia se calcula con latitud, longitud y elevación. Solo se cargan
# los anclajes cuyo radio de activación alcanza la posición consultada.»
#
# Solo se usan valores decimales primitivos y funciones numéricas estándar (SIN, COS, ASIN, SQRT):
# NO se emplean extensiones espaciales ni tipos geométricos (restricción del enunciado).
#
#   Distancia horizontal al hito: fórmula de Haversine, radio terrestre medio R = 6 371 008,8 m.
#   Distancia en metros:          raíz( horizontal² + (elevación del hito − elevación de origen)² ).
#   Se devuelve el anclaje cuando  distancia <= radio de activación del anclaje.

RADIO_TERRESTRE_M = 6371008.8
_GRAD_A_RAD = "0.017453292519943295"


def _haversine(lat_o, lon_o, lat_d, lon_d):
    """Expresión SQL de la distancia horizontal en metros entre (lat_o, lon_o) y (lat_d, lon_d)."""
    k = _GRAD_A_RAD
    return (f"2 * {RADIO_TERRESTRE_M} * ASIN(LEAST(1, SQRT("
            f"POWER(SIN(({lat_d} - {lat_o}) * {k} / 2), 2) + "
            f"COS({lat_o} * {k}) * COS({lat_d} * {k}) * "
            f"POWER(SIN(({lon_d} - {lon_o}) * {k} / 2), 2))))")


_BASE_RA = f"""
WITH base AS (
  SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito, h.elevacion,
         a.latitud, a.longitud, a.altitud_sobre_suelo, a.azimut, a.inclinacion, a.rotacion,
         a.identificador_recurso_3d, a.radio_activacion_m, a.escala,
         {_haversine(':lat', ':lon', 'h.latitud', 'h.longitud')} AS dist_horizontal
    FROM hito h
    JOIN anclaje_de_ra a ON a.nombre_estado = h.nombre_estado
                        AND a.nombre_municipio = h.nombre_municipio
                        AND a.nombre_parroquia = h.nombre_parroquia
                        AND a.nombre_hito = h.nombre_hito
), calculo AS (
  SELECT b.*, SQRT(POWER(dist_horizontal, 2) + POWER(elevacion - :elev, 2)) AS distancia
    FROM base b
)
"""

ORDEN_RA = {
    "distancia": "distancia",
    "hito":      "UPPER(nombre_hito)",
    "escala":    "escala",
    "radio":     "radio_activacion_m",
}
ORDEN_RA_POR_DEFECTO = "distancia"

_SELECT_RA = ("SELECT nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, "
              "latitud, longitud, altitud_sobre_suelo, azimut, inclinacion, rotacion, "
              "identificador_recurso_3d, radio_activacion_m, escala, ROUND(distancia, 1) AS distancia "
              "FROM calculo WHERE distancia <= radio_activacion_m ")


def ra_cercanos(rol, origen, orden, direccion, pagina, tamano):
    """Anclajes cuyo radio de activación alcanza la posición. Devuelve (filas, total, pagina_real)."""
    binds = {"lat": origen["lat"], "lon": origen["lon"], "elev": origen["elev"]}
    total = db.consultar_una(
        rol, _BASE_RA + "SELECT COUNT(*) AS total FROM calculo WHERE distancia <= radio_activacion_m",
        binds)["total"]
    paginas = max(1, -(-total // tamano))
    pagina = min(max(1, pagina), paginas)
    columna = ORDEN_RA.get(orden, ORDEN_RA[ORDEN_RA_POR_DEFECTO])
    sentido = "DESC" if direccion == "desc" else "ASC"
    sql = (_BASE_RA + _SELECT_RA +
           f"ORDER BY {columna} {sentido}, distancia, nombre_hito, latitud, longitud, altitud_sobre_suelo "
           "OFFSET :desde ROWS FETCH NEXT :cuantas ROWS ONLY")
    return db.consultar(rol, sql, dict(binds, desde=(pagina - 1) * tamano, cuantas=tamano)), total, pagina


def ra_cercanos_todos(rol, origen, limite=200):
    """Hasta `limite` anclajes, por cercanía: alimenta el visor de RA del teléfono (JSON)."""
    sql = (_BASE_RA + _SELECT_RA + "ORDER BY distancia, nombre_hito FETCH FIRST :limite ROWS ONLY")
    return db.consultar(rol, sql, {"lat": origen["lat"], "lon": origen["lon"], "elev": origen["elev"],
                                   "limite": limite})


# ---------------------------------------------------------------- CRUD-05 · anclajes

_COLS_ANCLAJE = ("latitud", "longitud", "altitud_sobre_suelo", "azimut", "inclinacion", "rotacion",
                 "identificador_recurso_3d", "radio_activacion_m", "escala")


def hitos_para_seleccion(rol):
    """Todos los hitos (para elegir a cuál se ancla un recurso 3D)."""
    return db.consultar(
        rol, "SELECT nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito FROM hito "
             "ORDER BY nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito")


def obtener_anclaje(rol, k, lat, lon, alt):
    return db.consultar_una(
        rol,
        f"""SELECT {', '.join(_COLS_ANCLAJE)} FROM anclaje_de_ra a
             WHERE {_clave_literal('a')} AND latitud = :lat AND longitud = :lon
               AND altitud_sobre_suelo = :alt""",
        dict(_binds_clave(k), lat=lat, lon=lon, alt=alt))


def crear_anclaje(rol, k, d):
    return db.ejecutar(rol, [(
        "INSERT INTO anclaje_de_ra (nombre_estado, nombre_municipio, nombre_parroquia, nombre_hito, "
        + ", ".join(_COLS_ANCLAJE) + ") VALUES (:e, :m, :p, :h, "
        + ", ".join(f":{c}" for c in _COLS_ANCLAJE) + ")",
        dict(_binds_clave(k), **d))])


def actualizar_anclaje(rol, k, clave_anterior, d):
    """Modifica todos los datos del anclaje, incluida su posición (que forma parte de su clave)."""
    asignaciones = ", ".join(f"{c} = :n_{c}" for c in _COLS_ANCLAJE)
    binds = dict(_binds_clave(k), lat=clave_anterior[0], lon=clave_anterior[1], alt=clave_anterior[2])
    binds.update({f"n_{c}": d[c] for c in _COLS_ANCLAJE})
    return db.ejecutar(rol, [(
        f"UPDATE anclaje_de_ra SET {asignaciones} WHERE {_clave_literal('anclaje_de_ra')} "
        "AND latitud = :lat AND longitud = :lon AND altitud_sobre_suelo = :alt", binds)])


def eliminar_anclaje(rol, k, lat, lon, alt):
    return db.ejecutar(rol, [(
        f"DELETE FROM anclaje_de_ra WHERE {_clave_literal('anclaje_de_ra')} "
        "AND latitud = :lat AND longitud = :lon AND altitud_sobre_suelo = :alt",
        dict(_binds_clave(k), lat=lat, lon=lon, alt=alt))])


# =====================================================================================
# F-08 · Observatorio territorial de oferta e infraestructura (RC-08 · M-08 · CRUD-08)
# =====================================================================================
#
# Criterios (todos tomados de la Entrega 1):
#   * Hitos del territorio ........ los del estado, municipio o parroquia elegidos.
#   * Rutas con origen en el territorio .. «Una ruta se distingue por su nombre y por el municipio y
#       estado de origen» (CRUD-03): con estado o municipio se usa esa clave. La ruta no tiene
#       parroquia propia; con una parroquia se toma como origen la primera parada de la ruta
#       (Compone.orden mínimo) cuando es un hito de esa parroquia.
#   * Incidencia activa ........... Incidencia.estado = 'activa' (RR-21 obliga a que no esté vencida,
#       salvo prórroga vigente).
#   * Elemento afectado ........... hito, vía o tramo de vía (categoría Elemento_afectable, RR-39).
#       Un hito del territorio se incluye siempre. Las vías y los tramos se ubican por municipio,
#       porque Vía no tiene parroquia: se incluyen los del estado o municipio elegidos y, en
#       cualquier nivel, los que recorren las rutas con origen en el territorio.
#   * Ruta afectada ............... la que incluye el hito afectado (Compone) o se despliega sobre la
#       vía afectada, o sobre la vía a la que pertenece el tramo afectado (Se_despliega).
#   * Brecha de oferta ............ categoría sin rutas en el territorio (con hitos: «Sin rutas»;
#       sin hitos: «Sin hitos ni rutas»). RC-08 menciona también «sin hitos»: una categoría con rutas
#       pero sin hitos se rotula «Sin hitos».
#   * Con la categoría opcional, los hitos, las rutas y las incidencias se limitan a esa categoría.

_PARAMETROS_OBS = ("estado", "municipio", "parroquia", "categoria")


def _k_ruta(alias, base):
    """Une la tabla `alias` con la ruta `base` por su clave de 3 campos."""
    return (f"{alias}.nombre_estado = {base}.nombre_estado "
            f"AND {alias}.nombre_municipio = {base}.nombre_municipio "
            f"AND {alias}.nombre_ruta = {base}.nombre_ruta")


def _cte_alcance(con_categoria):
    """
    Bloque WITH común a las consultas del observatorio.
    Parámetros (variables enlazadas): :estado, :municipio, :parroquia, :categoria (los tres últimos pueden ser nulos).
    con_categoria=False omite el filtro de categoría (lo necesitan las brechas de oferta).
    """
    cat_hito = (f"AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM clasifica c WHERE {_clave('c')} "
                "AND c.nombre_categoria = :categoria))") if con_categoria else ""
    cat_ruta = ("AND (:categoria IS NULL OR EXISTS (SELECT 1 FROM tematiza t "
                f"WHERE {_k_ruta('t', 'r')} AND t.nombre_categoria = :categoria))") if con_categoria else ""
    sin_cat = "AND :categoria IS NULL" if con_categoria else ""

    def en_alcance(a):
        # vía o tramo: por ubicación (municipio) o porque lo recorre una ruta con origen en el territorio
        return f"""(
            (:parroquia IS NULL {sin_cat} AND {a}.nombre_estado = :estado
             AND (:municipio IS NULL OR {a}.nombre_municipio = :municipio))
            OR EXISTS (SELECT 1 FROM se_despliega d
                         JOIN rutas_t rt ON rt.nombre_estado = d.ruta_nombre_estado
                                        AND rt.nombre_municipio = d.ruta_nombre_municipio
                                        AND rt.nombre_ruta = d.ruta_nombre_ruta
                        WHERE d.via_nombre_estado = {a}.nombre_estado
                          AND d.via_nombre_municipio = {a}.nombre_municipio
                          AND d.via_nombre_via = {a}.nombre_via))"""

    return f"""WITH hitos_t AS (
  SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito,
         h.estado_operativo, h.id_elemento_afectable
    FROM hito h
   WHERE h.nombre_estado = :estado
     AND (:municipio IS NULL OR h.nombre_municipio = :municipio)
     AND (:parroquia IS NULL OR h.nombre_parroquia = :parroquia)
     {cat_hito}
),
rutas_t AS (
  SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta
    FROM ruta r
   WHERE (
           (:parroquia IS NULL AND r.nombre_estado = :estado
            AND (:municipio IS NULL OR r.nombre_municipio = :municipio))
        OR (:parroquia IS NOT NULL AND EXISTS (
              SELECT 1
                FROM compone c
                JOIN hito ho ON ho.id_punto_de_ruta = c.id_punto_de_ruta
               WHERE {_k_ruta('c', 'r')}
                 AND c.orden = (SELECT MIN(c2.orden) FROM compone c2 WHERE {_k_ruta('c2', 'r')})
                 AND ho.nombre_estado = :estado AND ho.nombre_municipio = :municipio
                 AND ho.nombre_parroquia = :parroquia))
         )
     {cat_ruta}
),
ruta_elem AS (
  SELECT c.nombre_estado, c.nombre_municipio, c.nombre_ruta, h.id_elemento_afectable AS id_elem
    FROM compone c
    JOIN hito h ON h.id_punto_de_ruta = c.id_punto_de_ruta
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, v.id_elemento_afectable
    FROM se_despliega d
    JOIN via v ON v.nombre_estado = d.via_nombre_estado AND v.nombre_municipio = d.via_nombre_municipio
              AND v.nombre_via = d.via_nombre_via
   WHERE v.id_elemento_afectable IS NOT NULL
  UNION
  SELECT d.ruta_nombre_estado, d.ruta_nombre_municipio, d.ruta_nombre_ruta, t.id_elemento_afectable
    FROM se_despliega d
    JOIN tramo_de_via t ON t.nombre_estado = d.via_nombre_estado AND t.nombre_municipio = d.via_nombre_municipio
                       AND t.nombre_via = d.via_nombre_via
   WHERE t.id_elemento_afectable IS NOT NULL
),
elem_t AS (
  SELECT h.id_elemento_afectable AS id_elem, CAST('hito' AS VARCHAR2(10)) AS tipo, h.nombre_hito AS elemento,
         h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
    FROM hitos_t h
   WHERE h.id_elemento_afectable IS NOT NULL
  UNION ALL
  SELECT v.id_elemento_afectable, 'via', v.nombre_via,
         v.nombre_estado, v.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM via v
   WHERE v.id_elemento_afectable IS NOT NULL AND {en_alcance('v')}
  UNION ALL
  SELECT t.id_elemento_afectable, 'tramo', 'Tramo ' || t.numero_tramo || ' de ' || t.nombre_via,
         t.nombre_estado, t.nombre_municipio, CAST(NULL AS VARCHAR2(100)), CAST(NULL AS VARCHAR2(150))
    FROM tramo_de_via t
   WHERE t.id_elemento_afectable IS NOT NULL AND {en_alcance('t')}
),
inc AS (
  SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion, i.id_elemento_afectable
    FROM incidencia i
   WHERE i.estado = 'activa'
     AND i.id_elemento_afectable IN (SELECT id_elem FROM elem_t)
)"""


# Cuatro indicadores de M-08
SQL_INDICADORES = _cte_alcance(True) + """
SELECT (SELECT COUNT(*) FROM hitos_t) AS hitos,
       (SELECT COUNT(*) FROM rutas_t) AS rutas,
       (SELECT COUNT(*) FROM inc) AS incidencias,
       (SELECT COUNT(*) FROM rutas_t rt
         WHERE EXISTS (SELECT 1
                         FROM ruta_elem re
                         JOIN incidencia i ON i.id_elemento_afectable = re.id_elem AND i.estado = 'activa'
                        WHERE re.nombre_estado = rt.nombre_estado
                          AND re.nombre_municipio = rt.nombre_municipio
                          AND re.nombre_ruta = rt.nombre_ruta)) AS rutas_afectadas
  FROM dual"""

# Tabla 1 de M-08: hitos por categoría y estado operativo
SQL_POR_CATEGORIA = _cte_alcance(True) + f"""
SELECT c.nombre_categoria,
       COUNT(CASE WHEN h.estado_operativo = 'disponible' THEN 1 END) AS disponible,
       COUNT(CASE WHEN h.estado_operativo = 'en restauración' THEN 1 END) AS en_restauracion,
       COUNT(CASE WHEN h.estado_operativo = 'clausurado temporalmente' THEN 1 END) AS clausurado,
       COUNT(CASE WHEN h.estado_operativo = 'cerrado permanentemente' THEN 1 END) AS cerrado,
       COUNT(*) AS total
  FROM hitos_t h
  JOIN clasifica c ON {_clave('c')}
 WHERE (:categoria IS NULL OR c.nombre_categoria = :categoria)
 GROUP BY c.nombre_categoria
 ORDER BY total DESC, c.nombre_categoria"""

# Tabla 2 de M-08: brechas de oferta (no se filtra por categoría el alcance: se compara cada categoría)
SQL_BRECHAS = _cte_alcance(False) + f"""
SELECT nombre_categoria, n_hitos, n_rutas,
       CASE WHEN n_hitos = 0 AND n_rutas = 0 THEN 'Sin hitos ni rutas'
            WHEN n_rutas = 0 THEN 'Sin rutas'
            ELSE 'Sin hitos' END AS brecha
  FROM (SELECT k.nombre_categoria,
               (SELECT COUNT(*) FROM hitos_t h
                 WHERE EXISTS (SELECT 1 FROM clasifica c
                                WHERE {_clave('c')} AND c.nombre_categoria = k.nombre_categoria)) AS n_hitos,
               (SELECT COUNT(*) FROM rutas_t r
                 WHERE EXISTS (SELECT 1 FROM tematiza t
                                WHERE {_k_ruta('t', 'r')} AND t.nombre_categoria = k.nombre_categoria)) AS n_rutas
          FROM categoria k
         WHERE (:categoria IS NULL OR k.nombre_categoria = :categoria))
 WHERE n_hitos = 0 OR n_rutas = 0
 ORDER BY CASE WHEN n_hitos = 0 AND n_rutas = 0 THEN 0 WHEN n_rutas = 0 THEN 1 ELSE 2 END, nombre_categoria"""

# Tabla 3 de M-08: incidencias activas por severidad
SQL_INCIDENCIAS = _cte_alcance(True) + """
SELECT i.numero_reporte, i.severidad, i.fecha_estimada_resolucion,
       e.tipo, e.elemento, e.nombre_municipio, e.nombre_parroquia,
       (SELECT LISTAGG(n.denominacion_oficial, '; ') WITHIN GROUP (ORDER BY n.denominacion_oficial)
          FROM custodia u
          JOIN institucion n ON n.rif_institucion = u.rif_institucion
         WHERE e.tipo = 'hito'
           AND u.nombre_estado = e.nombre_estado AND u.nombre_municipio = e.nombre_municipio
           AND u.nombre_parroquia = e.nombre_parroquia AND u.nombre_hito = e.nombre_hito) AS custodia,
       (SELECT COUNT(*) FROM ruta_elem re WHERE re.id_elem = i.id_elemento_afectable) AS n_rutas,
       (SELECT LISTAGG(re.nombre_ruta || ' (' || re.nombre_municipio || ')', '; ')
                 WITHIN GROUP (ORDER BY re.nombre_ruta)
          FROM ruta_elem re WHERE re.id_elem = i.id_elemento_afectable) AS rutas
  FROM inc i
  JOIN elem_t e ON e.id_elem = i.id_elemento_afectable
 ORDER BY CASE i.severidad WHEN 'baja' THEN 3 WHEN 'media' THEN 2 ELSE 1 END,
          i.fecha_estimada_resolucion, i.numero_reporte"""

# Detalle de RC-08: territorio e institución responsable de cada hito
SQL_HITOS_TERRITORIO = _cte_alcance(True) + f"""
SELECT h.nombre_estado, h.nombre_municipio, h.nombre_parroquia, h.nombre_hito, h.estado_operativo,
       (SELECT LISTAGG(n.denominacion_oficial, '; ') WITHIN GROUP (ORDER BY n.denominacion_oficial)
          FROM custodia u
          JOIN institucion n ON n.rif_institucion = u.rif_institucion
         WHERE {_clave('u')}) AS instituciones
  FROM hitos_t h
 ORDER BY h.nombre_municipio, h.nombre_parroquia, h.nombre_hito
 FETCH FIRST 500 ROWS ONLY"""

CONSULTAS_OBSERVATORIO = {
    "indicadores": SQL_INDICADORES, "por_categoria": SQL_POR_CATEGORIA, "brechas": SQL_BRECHAS,
    "incidencias": SQL_INCIDENCIAS, "hitos": SQL_HITOS_TERRITORIO,
}


def _binds_observatorio(sql, f):
    """Solo las variables que el SQL usa (python-oracledb rechaza las sobrantes). Vacío = nulo."""
    usadas = set(re.findall(r":([a-z_]+)", sql))
    return {k: (f.get(k) or None) for k in usadas}


def observatorio(rol, f):
    """
    Resultado completo del observatorio para el territorio `f` (claves estado, municipio, parroquia,
    categoria; estado es obligatorio). Devuelve un diccionario listo para la plantilla.
    """
    def correr(nombre, una=False):
        sql = CONSULTAS_OBSERVATORIO[nombre]
        binds = _binds_observatorio(sql, f)
        return db.consultar_una(rol, sql, binds) if una else db.consultar(rol, sql, binds)

    incidencias = correr("incidencias")
    for i in incidencias:
        i["tipo"] = (i["tipo"] or "").rstrip()
    brechas = correr("brechas")
    for b in brechas:
        b["brecha"] = (b["brecha"] or "").rstrip()      # Oracle puede rellenar con espacios los literales CHAR
    por_severidad = {s: 0 for s in SEVERIDADES}
    for i in incidencias:
        por_severidad[i["severidad"]] = por_severidad.get(i["severidad"], 0) + 1
    return {
        "indicadores": correr("indicadores", una=True),
        "por_categoria": correr("por_categoria"),
        "brechas": brechas,
        "incidencias": incidencias,
        "por_severidad": por_severidad,
        "hitos": correr("hitos"),
    }


# ---------------------------------------------------------------- CRUD-08 · territorio y categorías

SEVERIDADES = ("crítica", "media", "baja")

# Catálogos que gestiona el administrador. Los nombres de tablas y columnas salen de ESTE diccionario
# (nunca del usuario): `nivel` se valida contra sus claves antes de armar cualquier SQL.
CATALOGO = {
    "estado":    dict(tabla="estado",    cols=("nombre_estado",),                                         largos=(60,)),
    "municipio": dict(tabla="municipio", cols=("nombre_estado", "nombre_municipio"),                      largos=(60, 100)),
    "parroquia": dict(tabla="parroquia", cols=("nombre_estado", "nombre_municipio", "nombre_parroquia"),  largos=(60, 100, 100)),
    "categoria": dict(tabla="categoria", cols=("nombre_categoria",),                                      largos=(60,)),
}

# Quién depende de cada registro: (descripción, tabla hija, columnas de la hija que apuntan a la clave del padre)
_DEPENDIENTES = {
    "estado":    [("municipios", "municipio", ("nombre_estado",))],
    "municipio": [("parroquias", "parroquia", ("nombre_estado", "nombre_municipio")),
                  ("rutas con origen en el municipio", "ruta", ("nombre_estado", "nombre_municipio")),
                  ("vías", "via", ("nombre_estado", "nombre_municipio"))],
    "parroquia": [("hitos", "hito", ("nombre_estado", "nombre_municipio", "nombre_parroquia"))],
    "categoria": [("hitos clasificados con ella", "clasifica", ("nombre_categoria",)),
                  ("rutas que la usan como temática", "tematiza", ("nombre_categoria",))],
}


# Forma singular de cada descripción de dependientes, para escribir «1 ruta» y no «1 rutas»
_SINGULAR = {
    "municipios": "municipio", "parroquias": "parroquia", "vías": "vía", "hitos": "hito",
    "rutas con origen en el municipio": "ruta con origen en el municipio",
    "hitos clasificados con ella": "hito clasificado con ella",
    "rutas que la usan como temática": "ruta que la usa como temática",
}


def _etiqueta_dep(etiqueta, n):
    return _SINGULAR.get(etiqueta, etiqueta) if n == 1 else etiqueta


def listar_catalogo(rol, nivel, padres=()):
    """
    Registros de un nivel con la cantidad de dependientes de cada uno.
    `padres` son los valores de las columnas anteriores (p. ej. (estado,) para listar municipios).
    """
    spec = CATALOGO[nivel]
    cols = spec["cols"]
    if len(padres) != len(cols) - 1:
        raise ValueError("Falta indicar el registro superior.")
    subs = []
    for j, (_, tabla, cols_hija) in enumerate(_DEPENDIENTES[nivel]):
        cond = " AND ".join(f"d.{ch} = x.{cp}" for ch, cp in zip(cols_hija, cols))
        subs.append(f"(SELECT COUNT(*) FROM {tabla} d WHERE {cond}) AS dep{j}")
    filtro = " AND ".join(f"x.{c} = :c{i}" for i, c in enumerate(cols[:-1]))
    sql = (f"SELECT x.{cols[-1]} AS nombre, {', '.join(subs)} FROM {spec['tabla']} x"
           + (f" WHERE {filtro}" if filtro else "") + f" ORDER BY x.{cols[-1]}")
    filas = db.consultar(rol, sql, {f"c{i}": v for i, v in enumerate(padres)})
    for f in filas:
        f["dependientes"] = [(_etiqueta_dep(etiqueta, f[f"dep{j}"]), f[f"dep{j}"])
                             for j, (etiqueta, _t, _c) in enumerate(_DEPENDIENTES[nivel])]
        f["total_dep"] = sum(n for _e, n in f["dependientes"])
    return filas


def dependientes(rol, nivel, clave):
    """Lista (descripción, cantidad) de lo que depende del registro `clave` (tupla completa)."""
    resultado = []
    for etiqueta, tabla, cols_hija in _DEPENDIENTES[nivel]:
        cond = " AND ".join(f"d.{c} = :c{i}" for i, c in enumerate(cols_hija))
        n = db.consultar_una(rol, f"SELECT COUNT(*) AS n FROM {tabla} d WHERE {cond}",
                             {f"c{i}": v for i, v in enumerate(clave)})["n"]
        resultado.append((_etiqueta_dep(etiqueta, n), n))
    return resultado


def _texto_dependientes(deps):
    return ", ".join(f"{n} {etiqueta}" for etiqueta, n in deps if n)


def crear_catalogo(rol, nivel, padres, nombre):
    """
    Alta de un estado, municipio, parroquia o categoría. La comprobación de duplicados ignora
    mayúsculas y tildes (así «Sucre» y «SUCRE» no conviven) y se hace en la misma sentencia.
    Devuelve las filas insertadas (0 = ya existía un nombre equivalente).
    """
    spec = CATALOGO[nivel]
    cols = spec["cols"]
    valores = ", ".join([f":c{i}" for i in range(len(padres))] + [":nuevo"])
    donde = " AND ".join([f"t.{c} = :c{i}" for i, c in enumerate(cols[:-1])]
                         + [f"{_sin_tildes_sql('t.' + cols[-1])} = :norm"])
    sql = (f"INSERT INTO {spec['tabla']} ({', '.join(cols)}) SELECT {valores} FROM dual "
           f"WHERE NOT EXISTS (SELECT 1 FROM {spec['tabla']} t WHERE {donde})")
    binds = {f"c{i}": v for i, v in enumerate(padres)}
    binds.update(nuevo=nombre, norm=_normalizar(nombre))
    return db.ejecutar(rol, [(sql, binds)])[0]


def renombrar_catalogo(rol, nivel, clave, nuevo):
    """
    Cambia el nombre de un registro. Los nombres son parte de la clave primaria de la que cuelgan
    otros registros y Oracle no actualiza claves en cascada:
      · categoría: se delega en PKG_CATEGORIA.RENOMBRAR (una transacción que reasigna Clasifica y
        Tematiza), de modo que se puede renombrar aunque tenga hitos o rutas;
      · estado, municipio y parroquia: solo cuando nada depende de ellos (su nombre forma parte de
        claves compuestas de tres bloques).
    Devuelve las filas modificadas (0 = el registro ya no existe o el nombre choca).
    """
    if nivel == "categoria":
        # Las reglas (vacío, inexistente, nombre equivalente) las valida y las informa el paquete (ORA-20001).
        db.ejecutar(rol, [("BEGIN pkg_categoria.renombrar(:actual, :nuevo); END;",
                           dict(actual=clave[-1], nuevo=nuevo))])
        return 1
    pendientes = _texto_dependientes(dependientes(rol, nivel, clave))
    if pendientes:
        raise ValueError(f"No se puede cambiar el nombre: el registro tiene {pendientes}. "
                         "Cree uno nuevo y reasigne primero lo que depende de él.")
    spec = CATALOGO[nivel]
    cols = spec["cols"]
    ultima = cols[-1]
    llaves = " AND ".join(f"x.{c} = :c{i}" for i, c in enumerate(cols))
    padres_iguales = [f"t.{c} = :c{i}" for i, c in enumerate(cols[:-1])]
    choque = " AND ".join(padres_iguales + [f"{_sin_tildes_sql('t.' + ultima)} = :norm",
                                            f"t.{ultima} <> :actual"])
    sql = (f"UPDATE {spec['tabla']} x SET {ultima} = :nuevo WHERE {llaves} "
           f"AND NOT EXISTS (SELECT 1 FROM {spec['tabla']} t WHERE {choque})")
    binds = {f"c{i}": v for i, v in enumerate(clave)}
    binds.update(nuevo=nuevo, norm=_normalizar(nuevo), actual=clave[-1])
    return db.ejecutar(rol, [(sql, binds)])[0]


def eliminar_catalogo(rol, nivel, clave):
    """
    Baja de un registro. La aplicación NO verifica dependientes: el DELETE se envía y es el SGBD
    quien lo rechaza con la clave foránea (ORA-02292, traducido a un mensaje por errores.py).
    """
    spec = CATALOGO[nivel]
    llaves = " AND ".join(f"x.{c} = :c{i}" for i, c in enumerate(spec["cols"]))
    return db.ejecutar(rol, [(f"DELETE FROM {spec['tabla']} x WHERE {llaves}",
                              {f"c{i}": v for i, v in enumerate(clave)})])[0]


# ---------------------------------------------------------------- F-04 · evaluaciones de una ruta
# CRUD-04 (crear y leer; la evaluación no se actualiza ni se borra) · RC-04 · M-04.
# Las reglas RR-08 (solo evalúa quien hizo un recorrido o registró su paso) y RR-09 (la marca de
# verificación se deriva del recorrido) las impone la base con TRG_EVALUACION_RR08_RR09 (script 91):
# la aplicación NO envía la marca de verificación, la calcula Oracle.

TIPOS_DOCUMENTO = ("cédula", "pasaporte")
UMBRAL_VALORACION_BAJA = 3          # promedio (calificación o seguridad) por debajo del cual se marca la ruta
ORDEN_EVALUACION = {                # lista blanca de columnas de orden (nunca viene del usuario tal cual)
    "fecha":        "e.fecha_emision",
    "calificacion": "e.calificacion",
    "seguridad":    "e.seguridad_percibida",
    "verificada":   "e.marca_verificacion",
}
ORDEN_EVALUACION_DEFECTO = "fecha"

# Visitante como lo ve el público: primer nombre e inicial del apellido (no se expone el documento).
_VISITANTE_PUBLICO = ("SUBSTR(v.nombres, 1, INSTR(v.nombres || ' ', ' ') - 1) || ' ' "
                      "|| SUBSTR(v.apellidos, 1, 1) || '.'")


def rutas_con_valoracion(rol):
    """Todas las rutas con su valoración global; sirve de selector y de tablero de calidad."""
    return db.consultar(
        rol,
        """SELECT r.id_objeto_evaluable AS id_objeto, r.nombre_estado, r.nombre_municipio, r.nombre_ruta,
                  COUNT(e.codigo_resena) AS n,
                  ROUND(AVG(e.calificacion), 2) AS promedio,
                  ROUND(AVG(e.seguridad_percibida), 2) AS seguridad,
                  NVL(SUM(e.marca_verificacion), 0) AS verificadas
             FROM ruta r
             LEFT JOIN evaluacion e ON e.id_objeto_evaluable = r.id_objeto_evaluable
            WHERE r.id_objeto_evaluable IS NOT NULL
            GROUP BY r.id_objeto_evaluable, r.nombre_estado, r.nombre_municipio, r.nombre_ruta
            ORDER BY r.nombre_estado, r.nombre_municipio, r.nombre_ruta""")


def ruta_por_objeto(rol, id_objeto):
    return db.consultar_una(
        rol,
        """SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta, r.duracion_estimada, r.nivel_dificultad
             FROM ruta r WHERE r.id_objeto_evaluable = :id""", {"id": id_objeto})


def indicadores_evaluacion(rol, id_objeto):
    """Calificación y seguridad promedio y evaluaciones verificadas sobre el total (M-04)."""
    return db.consultar_una(
        rol,
        """SELECT COUNT(*) AS n,
                  ROUND(AVG(calificacion), 2) AS promedio,
                  ROUND(AVG(seguridad_percibida), 2) AS seguridad,
                  NVL(SUM(marca_verificacion), 0) AS verificadas,
                  ROUND(AVG(CASE WHEN marca_verificacion = 1 THEN calificacion END), 2) AS promedio_verif,
                  ROUND(AVG(CASE WHEN marca_verificacion = 1 THEN seguridad_percibida END), 2) AS seguridad_verif
             FROM evaluacion WHERE id_objeto_evaluable = :id""", {"id": id_objeto})


def listar_evaluaciones(rol, id_objeto, orden, direccion, solo_verificadas, pagina, tamano):
    """Evaluaciones de un objeto con paginado, orden dinámico y filtro. Devuelve (filas, total, pagina)."""
    columna = ORDEN_EVALUACION.get(orden, ORDEN_EVALUACION[ORDEN_EVALUACION_DEFECTO])
    sentido = "ASC" if direccion == "asc" else "DESC"
    filtro = " AND e.marca_verificacion = 1" if solo_verificadas else ""
    total = db.consultar_una(
        rol, f"SELECT COUNT(*) AS total FROM evaluacion e WHERE e.id_objeto_evaluable = :id{filtro}",
        {"id": id_objeto})["total"]
    paginas = max(1, -(-total // tamano))
    pagina = min(max(1, pagina), paginas)
    filas = db.consultar(
        rol,
        f"""SELECT e.codigo_resena, e.fecha_emision, e.calificacion, e.seguridad_percibida, e.opinion,
                   e.marca_verificacion, {_VISITANTE_PUBLICO} AS visitante
              FROM evaluacion e
              JOIN visitante v ON v.tipo_documento = e.tipo_documento AND v.numero_documento = e.numero_documento
             WHERE e.id_objeto_evaluable = :id{filtro}
             ORDER BY {columna} {sentido}, e.codigo_resena
            OFFSET :desde ROWS FETCH NEXT :cuantas ROWS ONLY""",
        {"id": id_objeto, "desde": (pagina - 1) * tamano, "cuantas": tamano})
    return filas, total, pagina


def visitante_por_documento(rol, tipo, numero):
    return db.consultar_una(
        rol,
        """SELECT nombres, apellidos FROM visitante
            WHERE tipo_documento = :tipo AND numero_documento = :numero""",
        {"tipo": tipo, "numero": numero})


def mis_evaluaciones(rol, tipo, numero):
    """Evaluaciones emitidas por un visitante, sobre rutas o sobre hitos."""
    return db.consultar(
        rol,
        """SELECT e.codigo_resena, e.fecha_emision, e.calificacion, e.seguridad_percibida, e.opinion,
                  e.marca_verificacion,
                  CASE WHEN r.nombre_ruta IS NOT NULL THEN CAST('ruta' AS VARCHAR2(10))
                       ELSE CAST('hito' AS VARCHAR2(10)) END AS tipo,
                  NVL(r.nombre_ruta, h.nombre_hito) AS objeto,
                  NVL(r.nombre_municipio, h.nombre_municipio) AS municipio
             FROM evaluacion e
             LEFT JOIN ruta r ON r.id_objeto_evaluable = e.id_objeto_evaluable
             LEFT JOIN hito h ON h.id_objeto_evaluable = e.id_objeto_evaluable
            WHERE e.tipo_documento = :tipo AND e.numero_documento = :numero
            ORDER BY e.fecha_emision DESC, e.codigo_resena DESC""",
        {"tipo": tipo, "numero": numero})


def crear_evaluacion(rol, id_objeto, tipo, numero, calificacion, seguridad, opinion):
    """
    CRUD-04 · publicar una evaluación. El código de reseña es correlativo (RES-0001, RES-0002…) y la
    fecha de emisión es la del servidor. La marca de verificación se envía en 0 solo para cumplir
    el NOT NULL: TRG_EVALUACION_RR08_RR09 la reemplaza por el valor que corresponde (RR-09) y
    rechaza la evaluación si no hay recorrido ni paso que la respalde (RR-08).
    """
    sql = """INSERT INTO evaluacion (codigo_resena, fecha_emision, opinion, marca_verificacion,
                                     calificacion, seguridad_percibida, tipo_documento,
                                     numero_documento, id_objeto_evaluable)
             SELECT 'RES-' || LPAD(NVL(MAX(CASE WHEN REGEXP_LIKE(codigo_resena, '^RES-[0-9]+$')
                                                THEN TO_NUMBER(SUBSTR(codigo_resena, 5)) END), 0) + 1, 4, '0'),
                    TRUNC(SYSDATE), :opinion, 0, :calificacion, :seguridad, :tipo, :numero, :id_objeto
               FROM evaluacion"""
    binds = {"opinion": opinion, "calificacion": calificacion, "seguridad": seguridad,
             "tipo": tipo, "numero": numero, "id_objeto": id_objeto}
    db.ejecutar(rol, [(sql, binds)])
    return db.consultar_una(
        rol,
        """SELECT codigo_resena, marca_verificacion FROM evaluacion
            WHERE tipo_documento = :tipo AND numero_documento = :numero AND id_objeto_evaluable = :id_objeto
            ORDER BY fecha_emision DESC, codigo_resena DESC FETCH FIRST 1 ROWS ONLY""",
        {"tipo": tipo, "numero": numero, "id_objeto": id_objeto})
