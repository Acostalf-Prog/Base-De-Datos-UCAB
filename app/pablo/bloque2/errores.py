"""Mensajes simples para errores de Oracle."""
import oracledb


def mensaje_amigable(exc):
    detalle = exc.args[0] if exc.args else None
    codigo = getattr(detalle, "code", None)
    texto = str(getattr(detalle, "message", exc))
    if "ORA-200" in texto:
        import re
        m = re.search(r"ORA-(200\d\d):\s*(.*)", texto)
        if m:
            return m.group(2).split("\n")[0].strip(), "regla"
    if codigo in (2290, 2291, 2292, 1):
        if codigo == 2292:
            return "No se puede eliminar: existen registros que dependen de este.", "regla"
        if codigo == 1:
            return "Ya existe un registro con esos datos.", "regla"
        return "Los datos no cumplen una restriccion de la base.", "regla"
    if codigo in (1031, 41900, 942, 6550) or "PLS-00201" in texto:
        return "Su rol no tiene permiso para realizar esta operacion.", "permiso"
    if isinstance(exc, oracledb.Error) and (codigo is not None and 12000 <= codigo < 13000):
        return "No se pudo conectar con Oracle.", "conexion"
    return texto.split("\n")[0], "error"
