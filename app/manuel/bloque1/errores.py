"""
Traduce los errores de Oracle a mensajes comprensibles para el usuario de la aplicación.
Los mensajes de las reglas del equipo (ORA-200nn) ya vienen redactados por PKG_HITO
y se muestran tal cual.
"""
import re

import oracledb

# Restricciones CHECK / UNIQUE / FK del Bloque 1 -> explicación en lenguaje claro.
RESTRICCIONES = {
    "CK_HITO_COORDENADAS":      "RR-01: la latitud debe estar entre -90 y 90 y la longitud entre -180 y 180.",
    "CK_HITO_ESTADO":           "RR-04: el estado operativo debe ser disponible, en restauración, "
                                "clausurado temporalmente o cerrado permanentemente.",
    "CK_HITO_HORARIO_ORDEN":    "RR-03: la hora de apertura debe ser anterior a la hora de cierre.",
    "CK_HITO_HORARIO_FORMATO":  "RR-03: las horas deben tener formato HH:MM (24 horas).",
    "CK_EVENTO_FECHAS":         "RR-05: la fecha de fin no puede ser anterior a la fecha de inicio.",
    "CK_ANCLAJE_ANGULOS":       "RR-06: azimut y rotación van de 0 a 359,99 e inclinación de -90 a 90.",
    "CK_ANCLAJE_RADIO_ESCALA":  "RR-06: el radio de activación y la escala deben ser mayores que cero.",
    "CK_ANCLAJE_POSICION":      "RR-06: la posición del anclaje está fuera del rango geográfico.",
    "CK_EVALUACION_CALIFICACION": "RR-07: la calificación debe ser un número del 1 al 5.",
    "CK_EVALUACION_SEGURIDAD":  "RR-07: la seguridad percibida debe ser un número del 1 al 5.",
    "FK_EVALUACION_VISITANTE":  "El documento indicado no corresponde a un visitante registrado.",
    "FK_EVALUACION_OBJ_EVALUABLE": "La ruta o el hito que se evalúa no existe.",
    "PK_EVALUACION":            "Otra evaluación se registró al mismo tiempo. Pulse de nuevo «Publicar evaluación».",
    "PK_HITO":                  "Ya existe un hito con ese nombre en esa parroquia.",
    "PK_EVENTO":                "Ya existe un evento con ese nombre y esa fecha de inicio en ese hito.",
    "PK_ANCLAJE_DE_RA":         "Ya existe un anclaje de ese hito con la misma latitud, longitud y altitud sobre el suelo.",
    "FK_ANCLAJE_HITO":          "El hito indicado no existe.",
    "PK_HITO_HORARIO":          "Ese horario ya está registrado para el hito.",
    "PK_CLASIFICA":             "El hito ya tiene esa categoría.",
    "FK_HITO_PARROQUIA":        "El estado, municipio y parroquia indicados no forman un territorio válido.",
    "FK_CLASIFICA_CATEGORIA":   "La categoría indicada no existe.",
    "FK_MUNICIPIO_ESTADO":      "El estado indicado no existe.",
    "FK_PARROQUIA_MUNICIPIO":   "El municipio indicado no existe en ese estado.",
    "PK_ESTADO":                "Ya existe un estado con ese nombre.",
    "PK_MUNICIPIO":             "Ya existe un municipio con ese nombre en ese estado.",
    "PK_PARROQUIA":             "Ya existe una parroquia con ese nombre en ese municipio.",
    "PK_CATEGORIA":             "Ya existe una categoría con ese nombre.",
}

# Si el error es ORA-02292 (se intentó borrar o cambiar un registro que otros usan), la restricción
# que nombra Oracle es la del registro HIJO. El mensaje se redacta desde el punto de vista del padre.
RESTRICCIONES_HIJO = {
    "FK_MUNICIPIO_ESTADO":    "No se puede eliminar ni cambiar el nombre del estado: tiene municipios registrados.",
    "FK_PARROQUIA_MUNICIPIO": "No se puede eliminar ni cambiar el nombre del municipio: tiene parroquias registradas.",
    "FK_HITO_PARROQUIA":      "No se puede eliminar ni cambiar el nombre de la parroquia: tiene hitos registrados.",
    "FK_RUTA_MUNICIPIO":      "No se puede eliminar ni cambiar el nombre del municipio: hay rutas con origen en él.",
    "FK_VIA_MUNICIPIO":       "No se puede eliminar ni cambiar el nombre del municipio: tiene vías registradas.",
    "FK_CLASIFICA_CATEGORIA": "No se puede eliminar ni cambiar el nombre de la categoría: hay hitos clasificados con ella.",
    "FK_TEMATIZA_CATEGORIA":  "No se puede eliminar ni cambiar el nombre de la categoría: hay rutas que la usan como temática.",
}

_RE_RESTRICCION = re.compile(r"\(([A-Z0-9_$]+)\.([A-Z0-9_$#]+)\)")
_RE_REGLA = re.compile(r"ORA-(200\d\d):\s*(.*)")


def _nombre_restriccion(texto):
    m = _RE_RESTRICCION.search(texto)
    return m.group(2) if m else None


def mensaje_amigable(exc):
    """Devuelve (texto, tipo) donde tipo es 'regla', 'permiso', 'conexion' o 'error'."""
    if not isinstance(exc, oracledb.Error):
        return (f"Error inesperado: {exc}", "error")

    detalle = exc.args[0] if exc.args else None
    codigo = getattr(detalle, "code", None)
    completo = getattr(detalle, "full_code", "") or ""
    texto = str(getattr(detalle, "message", exc))

    # Reglas del equipo lanzadas por PKG_HITO / triggers: ORA-20001 ... ORA-20099
    m = _RE_REGLA.search(texto)
    if m:
        return (m.group(2).split("\n")[0].strip(), "regla")

    if codigo in (2290, 2291, 2292, 1):
        nombre = _nombre_restriccion(texto)
        if codigo == 2292 and nombre in RESTRICCIONES_HIJO:
            return (RESTRICCIONES_HIJO[nombre], "regla")
        if nombre in RESTRICCIONES:
            return (RESTRICCIONES[nombre], "regla")
        if codigo == 2292:
            return ("No se puede eliminar: existen registros que dependen de este.", "regla")
        if codigo == 1:
            return ("Ya existe un registro con esos datos.", "regla")
        return ("Los datos no cumplen una restricción de la base: " + texto.split("\n")[0], "regla")

    if codigo in (1031, 41900, 942, 6550) or "PLS-00201" in texto:
        return ("Su rol no tiene permiso para realizar esta operación.", "permiso")

    if codigo == 12899:
        return ("Un texto es demasiado largo para el campo (las tildes ocupan más espacio).", "regla")
    if codigo in (1400, 1407):
        return ("Falta un dato obligatorio.", "regla")
    if codigo in (1438, 1722, 1426):
        return ("Un número tiene un formato o un tamaño no válido.", "regla")
    if codigo in (1830, 1843, 1861):
        return ("Una fecha tiene un formato no válido.", "regla")

    if codigo in (1017,):
        return ("Oracle rechazó el usuario o la clave de la cuenta de la aplicación. "
                "Revise RUTAS_CLAVE_APP y que el script 06 se haya ejecutado.", "conexion")
    if completo.startswith(("DPY-4005", "DPY-4024")):
        return ("La base de datos tardó demasiado en responder. Intente de nuevo en unos segundos; "
                "si se repite, verifique que Oracle no esté saturado.", "conexion")
    if (codigo is not None and 12000 <= codigo < 13000) or completo.startswith(("DPY-6", "DPY-4011")):
        return ("No se pudo conectar con Oracle. Verifique que Docker Desktop esté abierto y "
                "que el contenedor «oracle-rutas» esté en marcha (docker start oracle-rutas).", "conexion")

    return ("Oracle respondió con un error: " + texto.split("\n")[0], "error")


def es_objeto_no_disponible(exc):
    """True si el error indica que una tabla no existe o no está autorizada (p. ej. Bloque 2 aún sin crear)."""
    if not isinstance(exc, oracledb.Error):
        return False
    detalle = exc.args[0] if exc.args else None
    return getattr(detalle, "code", None) in (942, 41900, 1031, 904)
