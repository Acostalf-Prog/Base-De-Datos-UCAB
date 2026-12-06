"""Consultas y operaciones de infraestructura para F-06."""
import json

from . import db

TIPOS_VIA = ("calle", "avenida", "bulevar", "caminería", "sendero", "puente")
ESTADOS_VIA = ("habilitada", "cierre total por mantenimiento")
MODOS_VIA = ("a pie", "bicicleta", "transporte público", "vehículo adaptado")
MODALIDADES = ("metro", "autobús urbano", "embarcadero", "teleférico")
DISPONIBILIDADES = ("activa", "en mantenimiento", "fuera de servicio")


def serializar_clave(clave):
    return json.dumps(list(clave), ensure_ascii=False, separators=(",", ":"))


def listar_rutas(rol):
    filas = db.consultar(rol, """
SELECT nombre_estado, nombre_municipio, nombre_ruta
  FROM ruta
 ORDER BY nombre_estado, nombre_municipio, nombre_ruta
""")
    for fila in filas:
        fila["clave"] = serializar_clave((
            fila["nombre_estado"], fila["nombre_municipio"], fila["nombre_ruta"]))
    return filas


def reporte(rol, clave):
    binds = {"e": clave[0], "m": clave[1], "r": clave[2]}
    ruta = db.consultar_una(rol, """
SELECT nombre_estado, nombre_municipio, nombre_ruta
  FROM ruta
 WHERE nombre_estado=:e AND nombre_municipio=:m AND nombre_ruta=:r
""", binds)
    if ruta is None:
        return None, [], []

    vias = db.consultar(rol, """
SELECT v.nombre_estado, v.nombre_municipio, v.nombre_via,
       v.tipo, v.condicion_terreno, v.estado,
       (SELECT COUNT(*) FROM tramo_de_via t
         WHERE t.nombre_estado=v.nombre_estado
           AND t.nombre_municipio=v.nombre_municipio
           AND t.nombre_via=v.nombre_via) AS numero_tramos,
       CASE WHEN EXISTS (
         SELECT 1
           FROM incidencia i
          WHERE i.estado='activa'
            AND (i.id_elemento_afectable=v.id_elemento_afectable
                 OR i.id_elemento_afectable IN (
                   SELECT t.id_elemento_afectable
                     FROM tramo_de_via t
                    WHERE t.nombre_estado=v.nombre_estado
                      AND t.nombre_municipio=v.nombre_municipio
                      AND t.nombre_via=v.nombre_via
                 ))
       ) THEN 1 ELSE 0 END AS incidencia_activa
  FROM se_despliega s
  JOIN via v ON v.nombre_estado=s.via_nombre_estado
            AND v.nombre_municipio=s.via_nombre_municipio
            AND v.nombre_via=s.via_nombre_via
 WHERE s.ruta_nombre_estado=:e AND s.ruta_nombre_municipio=:m
   AND s.ruta_nombre_ruta=:r
 ORDER BY v.nombre_via
""", binds)
    paradas = db.consultar(rol, """
SELECT p.codigo_oficial, p.nombre_parada, p.modalidad, p.tarifa_basica,
       p.nivel_accesibilidad, p.estado_disponibilidad,
       v.nombre_via, v.estado AS estado_via,
       CASE WHEN EXISTS (
         SELECT 1
           FROM incidencia i
          WHERE i.estado='activa'
            AND (i.id_elemento_afectable=v.id_elemento_afectable
                 OR i.id_elemento_afectable IN (
                   SELECT t.id_elemento_afectable
                     FROM tramo_de_via t
                    WHERE t.nombre_estado=v.nombre_estado
                      AND t.nombre_municipio=v.nombre_municipio
                      AND t.nombre_via=v.nombre_via
                 ))
       ) THEN 1 ELSE 0 END AS incidencia_activa,
       CASE WHEN p.estado_disponibilidad='activa'
                  AND v.estado='habilitada'
            THEN 1 ELSE 0 END AS se_ofrece_transbordo
  FROM se_despliega s
  JOIN via v ON v.nombre_estado=s.via_nombre_estado
            AND v.nombre_municipio=s.via_nombre_municipio
            AND v.nombre_via=s.via_nombre_via
  JOIN conecta c ON c.nombre_estado=v.nombre_estado
                AND c.nombre_municipio=v.nombre_municipio
                AND c.nombre_via=v.nombre_via
  JOIN parada_de_transporte p ON p.codigo_oficial=c.codigo_oficial
 WHERE s.ruta_nombre_estado=:e AND s.ruta_nombre_municipio=:m
   AND s.ruta_nombre_ruta=:r
 ORDER BY p.nombre_parada, v.nombre_via
""", binds)
    return ruta, vias, paradas


def infraestructura(rol):
    vias = db.consultar(rol, """
SELECT nombre_estado, nombre_municipio, nombre_via, tipo,
       condicion_terreno, estado
  FROM via
 ORDER BY nombre_estado, nombre_municipio, nombre_via
""")
    for via in vias:
        via["clave"] = serializar_clave((
            via["nombre_estado"], via["nombre_municipio"], via["nombre_via"]))
        via["modos"] = set()

    modos = db.consultar(rol, """
SELECT nombre_estado, nombre_municipio, nombre_via, modo_recorrido
  FROM via_modo_recorrido
""")
    modos_por_via = {via["clave"]: via["modos"] for via in vias}
    for fila in modos:
        clave = serializar_clave((
            fila["nombre_estado"], fila["nombre_municipio"], fila["nombre_via"]))
        if clave in modos_por_via:
            modos_por_via[clave].add(fila["modo_recorrido"])

    tramos = db.consultar(rol, """
SELECT nombre_estado, nombre_municipio, nombre_via, numero_tramo
  FROM tramo_de_via
 ORDER BY nombre_estado, nombre_municipio, nombre_via, numero_tramo
""")
    cantidad_tramos = {}
    for tramo in tramos:
        tramo["clave_via"] = serializar_clave((
            tramo["nombre_estado"], tramo["nombre_municipio"], tramo["nombre_via"]))
        cantidad_tramos[tramo["clave_via"]] = (
            cantidad_tramos.get(tramo["clave_via"], 0) + 1)

    paradas = db.consultar(rol, """
SELECT codigo_oficial, nombre_parada, modalidad, nivel_accesibilidad,
       estado_disponibilidad, tarifa_basica, frecuencia_paso, aforo_maximo,
       latitud, longitud, elevacion, hora_apertura_funcionamiento,
       hora_cierre_funcionamiento
  FROM parada_de_transporte
 ORDER BY nombre_parada, codigo_oficial
""")
    for parada in paradas:
        parada["vias"] = set()

    conexiones = db.consultar(rol, """
SELECT codigo_oficial, nombre_estado, nombre_municipio, nombre_via
  FROM conecta
""")
    paradas_por_codigo = {parada["codigo_oficial"]: parada for parada in paradas}
    for conexion in conexiones:
        parada = paradas_por_codigo.get(conexion["codigo_oficial"])
        if parada:
            parada["vias"].add(serializar_clave((
                conexion["nombre_estado"], conexion["nombre_municipio"],
                conexion["nombre_via"])))

    despliegues = db.consultar(rol, """
SELECT s.ruta_nombre_estado, s.ruta_nombre_municipio, s.ruta_nombre_ruta,
       s.via_nombre_estado, s.via_nombre_municipio, s.via_nombre_via
  FROM se_despliega s
 ORDER BY s.ruta_nombre_estado, s.ruta_nombre_municipio,
          s.ruta_nombre_ruta, s.via_nombre_via
""")
    for despliegue in despliegues:
        despliegue["ruta_clave"] = serializar_clave((
            despliegue["ruta_nombre_estado"],
            despliegue["ruta_nombre_municipio"],
            despliegue["ruta_nombre_ruta"]))
        despliegue["via_clave"] = serializar_clave((
            despliegue["via_nombre_estado"],
            despliegue["via_nombre_municipio"],
            despliegue["via_nombre_via"]))

    territorios = db.consultar(rol, """
SELECT nombre_estado, nombre_municipio
  FROM municipio
 ORDER BY nombre_estado, nombre_municipio
""")
    return {
        "vias": vias, "tramos": tramos, "paradas": paradas,
        "modos_via": MODOS_VIA, "tipos_via": TIPOS_VIA,
        "estados_via": ESTADOS_VIA, "modalidades": MODALIDADES,
        "disponibilidades": DISPONIBILIDADES, "territorios": territorios,
        "despliegues": despliegues, "cantidad_tramos": cantidad_tramos,
    }


def crear_via(rol, estado, municipio, nombre, tipo, condicion, estado_via,
              modos, ruta):
    sentencias = [(
        "BEGIN pkg_b2_infraestructura.crear_via(:e,:m,:n,:t,:c,:s); END;",
        {"e": estado, "m": municipio, "n": nombre, "t": tipo,
         "c": condicion, "s": estado_via},
    )]
    for modo in modos:
        sentencias.append((
            "INSERT INTO via_modo_recorrido "
            "(nombre_estado,nombre_municipio,nombre_via,modo_recorrido) "
            "VALUES (:e,:m,:n,:modo)",
            {"e": estado, "m": municipio, "n": nombre, "modo": modo},
        ))
    if ruta:
        e, m, r = ruta
        sentencias.append((
            "INSERT INTO se_despliega "
            "(ruta_nombre_estado,ruta_nombre_municipio,ruta_nombre_ruta,"
            "via_nombre_estado,via_nombre_municipio,via_nombre_via) "
            "VALUES (:re,:rm,:rr,:e,:m,:n)",
            {"re": e, "rm": m, "rr": r, "e": estado, "m": municipio, "n": nombre},
        ))
    db.ejecutar(rol, sentencias)


def actualizar_via(rol, estado, municipio, nombre, tipo, condicion, estado_via,
                   modos):
    binds = {"e": estado, "m": municipio, "n": nombre}
    sentencias = [(
        "UPDATE via SET tipo=:tipo, condicion_terreno=:condicion, estado=:estado_via "
        "WHERE nombre_estado=:e AND nombre_municipio=:m AND nombre_via=:n",
        dict(binds, tipo=tipo, condicion=condicion, estado_via=estado_via),
    ), (
        "DELETE FROM via_modo_recorrido "
        "WHERE nombre_estado=:e AND nombre_municipio=:m AND nombre_via=:n",
        binds,
    )]
    for modo in modos:
        sentencias.append((
            "INSERT INTO via_modo_recorrido "
            "(nombre_estado,nombre_municipio,nombre_via,modo_recorrido) "
            "VALUES (:e,:m,:n,:modo)",
            dict(binds, modo=modo),
        ))
    afectadas = db.ejecutar(rol, sentencias)
    if not afectadas or afectadas[0] == 0:
        raise ValueError("La vía ya no existe.")


def eliminar_via(rol, estado, municipio, nombre):
    db.ejecutar(rol, [(
        "BEGIN pkg_b2_infraestructura.eliminar_via(:e,:m,:v); END;",
        {"e": estado, "m": municipio, "v": nombre},
    )])


def crear_tramo(rol, estado, municipio, via):
    siguiente = db.consultar_una(rol, """
SELECT NVL(MAX(numero_tramo),0)+1 AS siguiente
  FROM tramo_de_via
 WHERE nombre_estado=:e AND nombre_municipio=:m AND nombre_via=:v
""", {"e": estado, "m": municipio, "v": via})["siguiente"]
    db.ejecutar(rol, [(
        "BEGIN pkg_b2_infraestructura.crear_tramo(:e,:m,:v,:n); END;",
        {"e": estado, "m": municipio, "v": via, "n": int(siguiente)},
    )])
    return siguiente


def actualizar_tramo(rol, estado, municipio, via, actual, destino):
    filas = db.consultar(rol, """
SELECT numero_tramo
  FROM tramo_de_via
 WHERE nombre_estado=:e AND nombre_municipio=:m AND nombre_via=:v
 ORDER BY numero_tramo
""", {"e": estado, "m": municipio, "v": via})
    numeros = [int(fila["numero_tramo"]) for fila in filas]
    if actual not in numeros:
        raise ValueError("El tramo ya no existe.")
    if destino > len(numeros):
        raise ValueError("La nueva posición debe estar entre 1 y el total de tramos.")
    reordenados = list(numeros)
    reordenados.remove(actual)
    reordenados.insert(destino - 1, actual)
    binds = {"e": estado, "m": municipio, "v": via}
    casos = []
    for i, (anterior, nuevo) in enumerate(zip(numeros, reordenados)):
        casos.append(f"WHEN :a{i} THEN :n{i}")
        binds[f"a{i}"] = anterior
        binds[f"n{i}"] = nuevo
    sql = (
        "UPDATE tramo_de_via SET numero_tramo=CASE numero_tramo "
        + " ".join(casos)
        + " ELSE numero_tramo END WHERE nombre_estado=:e "
          "AND nombre_municipio=:m AND nombre_via=:v"
    )
    db.ejecutar(rol, [(sql, binds)])


def eliminar_tramo(rol, estado, municipio, via, numero):
    db.ejecutar(rol, [(
        "BEGIN pkg_b2_infraestructura.eliminar_tramo(:e,:m,:v,:n); END;",
        {"e": estado, "m": municipio, "v": via, "n": numero},
    )])


def _sentencias_conexiones(codigo, actuales, deseadas):
    if not deseadas:
        raise ValueError("La parada debe permanecer conectada con al menos una vía.")
    sentencias = []
    for i, clave in enumerate(deseadas):
        if clave in actuales:
            continue
        sentencias.append((
            "INSERT INTO conecta "
            "(nombre_estado,nombre_municipio,nombre_via,codigo_oficial) "
            f"VALUES (:e{i},:m{i},:v{i},:codigo)",
            {"e" + str(i): clave[0], "m" + str(i): clave[1],
             "v" + str(i): clave[2], "codigo": codigo},
        ))

    condiciones = []
    binds = {"codigo": codigo}
    for i, clave in enumerate(deseadas):
        condiciones.append(
            f"(nombre_estado=:e{i} AND nombre_municipio=:m{i} "
            f"AND nombre_via=:v{i})")
        binds.update({f"e{i}": clave[0], f"m{i}": clave[1], f"v{i}": clave[2]})
    sentencias.append((
        "DELETE FROM conecta WHERE codigo_oficial=:codigo AND NOT ("
        + " OR ".join(condiciones) + ")",
        binds,
    ))
    return sentencias


def crear_parada(rol, campos, via):
    e, m, v = via
    db.ejecutar(rol, [
        ("BEGIN pkg_b2_infraestructura.crear_parada("
         ":codigo,:nombre,:modalidad,:accesibilidad,:disponibilidad,:tarifa,"
         ":frecuencia,:aforo,:latitud,:longitud,:elevacion,:apertura,:cierre); END;",
         campos),
        ("INSERT INTO conecta "
         "(nombre_estado,nombre_municipio,nombre_via,codigo_oficial) "
         "VALUES (:e,:m,:v,:codigo)",
         {"e": e, "m": m, "v": v, "codigo": campos["codigo"]}),
    ])


def actualizar_parada(rol, codigo, campos, vias):
    binds = dict(campos, codigo=codigo)
    actualizar = (
        "UPDATE parada_de_transporte SET nombre_parada=:nombre, modalidad=:modalidad, "
        "nivel_accesibilidad=:accesibilidad, estado_disponibilidad=:disponibilidad, "
        "tarifa_basica=:tarifa, frecuencia_paso=:frecuencia, aforo_maximo=:aforo, "
        "latitud=:latitud, longitud=:longitud, elevacion=:elevacion, "
        "hora_apertura_funcionamiento=:apertura, hora_cierre_funcionamiento=:cierre "
        "WHERE codigo_oficial=:codigo",
        binds,
    )
    actuales = db.consultar(rol, """
SELECT nombre_estado, nombre_municipio, nombre_via
  FROM conecta WHERE codigo_oficial=:codigo
""", {"codigo": codigo})
    actuales = [(fila["nombre_estado"], fila["nombre_municipio"], fila["nombre_via"])
                for fila in actuales]
    conexiones = _sentencias_conexiones(codigo, actuales, vias)
    sentencias = (
        conexiones + [actualizar] if campos["disponibilidad"] == "activa"
        else [actualizar] + conexiones
    )
    afectadas = db.ejecutar(rol, sentencias)
    if not afectadas or afectadas[-1 if campos["disponibilidad"] == "activa" else 0] == 0:
        raise ValueError("La parada ya no existe.")


def eliminar_parada(rol, codigo):
    db.ejecutar(rol, [(
        "BEGIN pkg_b2_infraestructura.eliminar_parada(:codigo); END;",
        {"codigo": codigo},
    )])


def asociar_via_ruta(rol, ruta, via):
    e, m, r = ruta
    ve, vm, vv = via
    db.ejecutar(rol, [(
        "INSERT INTO se_despliega "
        "(ruta_nombre_estado,ruta_nombre_municipio,ruta_nombre_ruta,"
        "via_nombre_estado,via_nombre_municipio,via_nombre_via) "
        "VALUES (:e,:m,:r,:ve,:vm,:vv)",
        {"e": e, "m": m, "r": r, "ve": ve, "vm": vm, "vv": vv},
    )])


def desasociar_via_ruta(rol, ruta, via):
    e, m, r = ruta
    ve, vm, vv = via
    db.ejecutar(rol, [(
        "DELETE FROM se_despliega WHERE ruta_nombre_estado=:e "
        "AND ruta_nombre_municipio=:m AND ruta_nombre_ruta=:r "
        "AND via_nombre_estado=:ve AND via_nombre_municipio=:vm "
        "AND via_nombre_via=:vv",
        {"e": e, "m": m, "r": r, "ve": ve, "vm": vm, "vv": vv},
    )])
