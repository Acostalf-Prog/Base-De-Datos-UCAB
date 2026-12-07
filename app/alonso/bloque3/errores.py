"""
Traduce errores de Oracle a mensajes comprensibles para la interfaz.
"""

import re
import oracledb


REGLAS_B3 = {
    -20023: "RR-23: Los valores de la experiencia promocional no son válidos.",
    -20025: "RR-25: El guía no está adscrito a la ruta indicada.",
    -20026: "RR-26: El objeto reservable no pertenece ni opera cerca de la ruta.",
    -20027: "RR-27: Los valores o el estado de la credencial no son válidos.",
    -20028: "RR-28: La credencial está fuera del horario operativo.",
    -20031: "RR-31: Los datos del comercio o su horario no son válidos.",
    -20032: "RR-32: Los datos del guía o visitante no son válidos.",
    -20042: "RR-42: La experiencia debe incluir al menos un objeto reservable.",
    -20043: "RR-43: El reportante debe pertenecer exactamente a una entidad.",
    -20044: "RR-44: El objeto reservable debe pertenecer exactamente a un hito o comercio.",
    -20045: "RR-45: El validador debe pertenecer exactamente a un guía o comercio.",
    -20001: "CRUD-07: El estado o la operación sobre la credencial no son válidos.",
}


RESTRICCIONES = {
    "CK_COMERCIO_RIF_J":
        "El RIF del comercio debe iniciar con la letra J.",
    "CK_COMERCIO_AFORO":
        "El aforo debe ser al menos una persona.",
    "CK_COM_HOR_FORMATO":
        "Las horas deben tener formato HH:MM.",
    "CK_COM_HOR_ORDEN":
        "La hora de apertura debe ser anterior a la hora de cierre.",
    "CK_VISITANTE_TIPO_DOC":
        "El tipo de documento debe ser «cédula» o «pasaporte».",
    "CK_GUIA_TRAYECTORIA":
        "La trayectoria del guía no puede ser negativa.",
    "CK_GUIA_TARIFA":
        "La tarifa horaria debe ser mayor que cero.",
    "CK_EXP_FECHAS":
        "La fecha de vencimiento debe ser posterior a la activación.",
    "CK_EXP_CUPO":
        "El cupo máximo debe ser al menos uno.",
    "CK_EXP_PRECIO":
        "El precio total no puede ser negativo.",
    "CK_EXP_DESCUENTO":
        "El descuento debe estar entre 0 y 100.",
    "CK_CRED_MONTO":
        "El monto abonado no puede ser negativo.",
    "CK_CRED_BENEFICIARIOS":
        "Debe haber al menos un beneficiario.",
    "CK_CRED_ESTADO":
        "El estado de la credencial no es válido.",
}


def _codigo_detalle(exc):
    detalle = exc.args[0] if exc.args else None
    return (
        getattr(detalle, "code", None),
        getattr(detalle, "full_code", "") or "",
        str(getattr(detalle, "message", exc)),
    )


def _nombre_restriccion(texto):
    coincidencia = re.search(
        r"\(([A-Z0-9_$]+)\.([A-Z0-9_$#]+)\)",
        texto,
    )
    return coincidencia.group(2) if coincidencia else None


def mensaje_amigable(exc):
    """Devuelve (texto, tipo)."""
    if not isinstance(exc, oracledb.Error):
        return ("Error inesperado.", "error")

    codigo, completo, texto = _codigo_detalle(exc)

    coincidencia = re.search(r"ORA-(200\d\d):\s*(.*)", texto)
    if coincidencia:
        codigo_regla = int(coincidencia.group(1))
        mensaje = REGLAS_B3.get(codigo_regla)
        if mensaje:
            return (mensaje, "regla")

        detalle = coincidencia.group(2).strip()
        return (
            detalle.split("\n")[0].strip() or "Los datos no cumplen una regla.",
            "regla",
        )

    if codigo in (2290, 2291, 2292, 1):
        nombre = _nombre_restriccion(texto)

        if nombre in RESTRICCIONES:
            return (RESTRICCIONES[nombre], "regla")

        if codigo == 2292:
            return (
                "No se puede eliminar: existen registros que dependen de este.",
                "regla",
            )

        if codigo == 1:
            return (
                "Ya existe un registro con esos datos.",
                "regla",
            )

    if codigo in (1031, 41900, 942, 6550) or "PLS-00201" in texto:
        return (
            "Su rol no tiene permiso para realizar esta operación.",
            "permiso",
        )

    if codigo in (1400, 1407):
        return ("Falta un dato obligatorio.", "regla")

    if codigo in (1438, 1722, 1426):
        return (
            "Un número tiene un formato o tamaño no válido.",
            "regla",
        )

    if codigo in (1830, 1843, 1861):
        return ("Una fecha tiene un formato no válido.", "regla")

    if codigo == 1017:
        return (
            "Oracle rechazó el usuario o la clave de la cuenta.",
            "conexion",
        )

    if completo.startswith(("DPY-4005", "DPY-4024")):
        return (
            "La base de datos tardó demasiado en responder.",
            "conexion",
        )

    if (
        codigo is not None
        and 12000 <= codigo < 13000
    ) or completo.startswith(("DPY-6", "DPY-4011")):
        return (
            "No se pudo conectar con Oracle.",
            "conexion",
        )

    return (
        "Oracle respondió con un error: " + texto.split("\n")[0],
        "error",
    )