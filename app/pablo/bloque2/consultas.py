"""Consultas y operaciones de F-02."""
import unicodedata
from . import db


ORDEN = {
    "ruta": "UPPER(r.nombre_ruta)",
    "tipo": "tipo",
    "estado": "r.nombre_estado",
    "municipio": "r.nombre_municipio",
    "duracion": "r.duracion_estimada",
    "dificultad": "r.nivel_dificultad",
    "horario": "r.mejor_horario_inicio",
    "categoria": "categorias",
}


def _sin_tildes(columna):
    return f"TRANSLATE(UPPER({columna}), 'ÁÉÍÓÚÜ', 'AEIOUU')"


def clave(valores):
    k = tuple((valores.get(c) or "").strip() for c in ("e", "m", "r"))
    if not all(k):
        raise ValueError("Falta identificar la ruta.")
    return k


def _filtros(f):
    donde, binds = [], {}
    if f.get("q"):
        texto = unicodedata.normalize("NFD", f["q"].strip().upper())
        texto = "".join(c for c in texto if unicodedata.category(c) != "Mn")
        texto = texto.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_")
        donde.append(f"({_sin_tildes('r.nombre_ruta')} LIKE :q ESCAPE '\\')")
        binds["q"] = "%" + texto + "%"
    if f.get("estado"):
        donde.append("r.nombre_estado = :estado")
        binds["estado"] = f["estado"]
    if f.get("municipio"):
        donde.append("r.nombre_municipio = :municipio")
        binds["municipio"] = f["municipio"]
    if f.get("categoria"):
        donde.append("EXISTS (SELECT 1 FROM tematiza t WHERE t.nombre_estado=r.nombre_estado "
                     "AND t.nombre_municipio=r.nombre_municipio AND t.nombre_ruta=r.nombre_ruta "
                     "AND t.nombre_categoria=:categoria)")
        binds["categoria"] = f["categoria"]
    return (("WHERE " + " AND ".join(donde)) if donde else ""), binds


def listar(rol, filtros, orden, direccion, pagina, tamano):
    donde, binds = _filtros(filtros)
    total = db.consultar_una(
        rol, f"SELECT COUNT(*) AS total FROM ruta r {donde}", binds)["total"]
    paginas = max(1, -(-total // tamano))
    pagina = min(max(1, pagina), paginas)
    columna = ORDEN.get(orden, ORDEN["ruta"])
    sentido = "DESC" if direccion == "desc" else "ASC"
    sql = f"""
SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta,
       r.duracion_estimada, r.nivel_dificultad, r.mejor_horario_inicio,
       CASE WHEN EXISTS (SELECT 1 FROM ruta_fija f
                         WHERE f.nombre_estado=r.nombre_estado
                           AND f.nombre_municipio=r.nombre_municipio
                           AND f.nombre_ruta=r.nombre_ruta)
            THEN 'fija' ELSE 'dinamica' END AS tipo,
       (SELECT LISTAGG(t.nombre_categoria, ', ') WITHIN GROUP (ORDER BY t.nombre_categoria)
          FROM tematiza t
         WHERE t.nombre_estado=r.nombre_estado
           AND t.nombre_municipio=r.nombre_municipio
           AND t.nombre_ruta=r.nombre_ruta) AS categorias,
       (SELECT COUNT(*) FROM compone c
         WHERE c.nombre_estado=r.nombre_estado
           AND c.nombre_municipio=r.nombre_municipio
           AND c.nombre_ruta=r.nombre_ruta) AS n_puntos,
       (SELECT COUNT(*) FROM acompana a
         WHERE a.nombre_estado=r.nombre_estado
           AND a.nombre_municipio=r.nombre_municipio
           AND a.nombre_ruta=r.nombre_ruta) AS n_guias
  FROM ruta r
{donde}
ORDER BY {columna} {sentido} NULLS LAST,
         r.nombre_ruta
OFFSET :desde ROWS FETCH NEXT :cuantas ROWS ONLY"""
    binds = dict(binds, desde=(pagina - 1) * tamano, cuantas=tamano)
    return db.consultar(rol, sql, binds), total, pagina


def estados(rol):
    return [f["nombre_estado"] for f in db.consultar(
        rol, "SELECT nombre_estado FROM estado ORDER BY nombre_estado")]


def municipios(rol, estado=None):
    if estado:
        return [f["nombre_municipio"] for f in db.consultar(
            rol, "SELECT nombre_municipio FROM municipio WHERE nombre_estado=:e "
                 "ORDER BY nombre_municipio", {"e": estado})]
    return [f["nombre_municipio"] for f in db.consultar(
        rol, "SELECT DISTINCT nombre_municipio FROM municipio ORDER BY nombre_municipio")]


def categorias(rol):
    return [f["nombre_categoria"] for f in db.consultar(
        rol, "SELECT nombre_categoria FROM categoria ORDER BY nombre_categoria")]


def obtener_ruta(rol, k):
    return db.consultar_una(rol, """
SELECT r.nombre_estado, r.nombre_municipio, r.nombre_ruta,
       r.duracion_estimada, r.nivel_dificultad, r.mejor_horario_inicio,
       CASE WHEN EXISTS (SELECT 1 FROM ruta_fija f
                         WHERE f.nombre_estado=r.nombre_estado
                           AND f.nombre_municipio=r.nombre_municipio
                           AND f.nombre_ruta=r.nombre_ruta)
            THEN 'fija' ELSE 'dinamica' END AS tipo
  FROM ruta r
 WHERE r.nombre_estado=:e AND r.nombre_municipio=:m AND r.nombre_ruta=:r
""", {"e": k[0], "m": k[1], "r": k[2]})


def categorias_ruta(rol, k):
    return [f["nombre_categoria"] for f in db.consultar(rol, """
SELECT nombre_categoria FROM tematiza
 WHERE nombre_estado=:e AND nombre_municipio=:m AND nombre_ruta=:r
 ORDER BY nombre_categoria
""", {"e": k[0], "m": k[1], "r": k[2]})]


def composicion(rol, k):
    return db.consultar(rol, """
SELECT c.orden, c.id_punto_de_ruta,
       CASE WHEN h.id_punto_de_ruta IS NOT NULL THEN 'hito'
            ELSE 'parada' END AS tipo,
       COALESCE(h.nombre_hito, p.nombre_parada) AS nombre
  FROM compone c
  LEFT JOIN hito h ON h.id_punto_de_ruta=c.id_punto_de_ruta
  LEFT JOIN parada_de_transporte p ON p.id_punto_de_ruta=c.id_punto_de_ruta
 WHERE c.nombre_estado=:e AND c.nombre_municipio=:m AND c.nombre_ruta=:r
 ORDER BY c.orden
""", {"e": k[0], "m": k[1], "r": k[2]})


def vias(rol, k):
    return db.consultar(rol, """
SELECT v.nombre_via, v.tipo, v.condicion_terreno, v.estado
  FROM se_despliega s
  JOIN via v ON v.nombre_estado=s.via_nombre_estado
            AND v.nombre_municipio=s.via_nombre_municipio
            AND v.nombre_via=s.via_nombre_via
 WHERE s.ruta_nombre_estado=:e AND s.ruta_nombre_municipio=:m
   AND s.ruta_nombre_ruta=:r
 ORDER BY v.nombre_via
""", {"e": k[0], "m": k[1], "r": k[2]})


def guias(rol, k):
    return db.consultar(rol, """
SELECT g.codigo_licencia, g.rtn, g.tarifa_horaria, g.zona_asignada
  FROM acompana a
  JOIN guia_o_baquiano g ON g.codigo_licencia=a.codigo_licencia AND g.rtn=a.rtn
 WHERE a.nombre_estado=:e AND a.nombre_municipio=:m AND a.nombre_ruta=:r
 ORDER BY g.codigo_licencia
""", {"e": k[0], "m": k[1], "r": k[2]})


def guias_disponibles(rol):
    return db.consultar(rol, """
SELECT codigo_licencia, rtn, tarifa_horaria, zona_asignada
  FROM guia_o_baquiano
 ORDER BY codigo_licencia, rtn
""")


def recorridos(rol, k):
    return db.consultar(rol, """
SELECT tipo_documento, numero_documento, fecha_hora_inicio, completado
  FROM recorrido_realizado
 WHERE nombre_estado=:e AND nombre_municipio=:m AND nombre_ruta=:r
 ORDER BY fecha_hora_inicio DESC
""", {"e": k[0], "m": k[1], "r": k[2]})
