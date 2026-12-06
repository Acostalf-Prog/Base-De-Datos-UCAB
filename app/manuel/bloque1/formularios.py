"""Lectura y validación básica de formularios. Las reglas de negocio las valida la base (RR-nn)."""
from datetime import date
from decimal import Decimal, InvalidOperation


def texto(form, campo, etiqueta, obligatorio=True):
    valor = (form.get(campo) or "").strip()
    if obligatorio and not valor:
        raise ValueError(f"Indique {etiqueta}.")
    return valor or None


def decimal(form, campo, etiqueta):
    bruto = (form.get(campo) or "").strip().replace(",", ".")
    if not bruto:
        raise ValueError(f"Indique {etiqueta}.")
    try:
        return Decimal(bruto)
    except InvalidOperation:
        raise ValueError(f"{etiqueta.capitalize()} debe ser un número (por ejemplo 10.4968).")


def fecha(form, campo, etiqueta):
    bruto = (form.get(campo) or "").strip()
    if not bruto:
        raise ValueError(f"Indique {etiqueta}.")
    try:
        return date.fromisoformat(bruto)
    except ValueError:
        raise ValueError(f"{etiqueta.capitalize()} no es una fecha válida.")


def horarios_desde_form(form, filas=3):
    """
    Convierte las filas «apertura / cierre» del formulario al texto de PKG_HITO:
    '07:00-12:00|15:00-18:00'. Devuelve None si no se llenó ninguna fila.
    """
    partes = []
    for i in range(1, filas + 1):
        ap = (form.get(f"hor_ap_{i}") or "").strip()
        ci = (form.get(f"hor_ci_{i}") or "").strip()
        if not ap and not ci:
            continue
        if not ap or not ci:
            raise ValueError(f"En el horario {i} falta la hora de apertura o la de cierre.")
        partes.append(f"{ap}-{ci}")
    return "|".join(partes) if partes else None


def clave_hito(valores):
    """Clave compuesta del hito (estado, municipio, parroquia, nombre) desde query string o formulario."""
    k = tuple((valores.get(c) or "").strip() for c in ("e", "m", "p", "h"))
    if not all(k):
        raise ValueError("Falta identificar el hito.")
    return k


# Caracteres que otros módulos usan como separador (PKG_HITO usa «|» entre categorías y la
# aplicación usa «~~» en el selector de hitos). Un nombre que los contenga los rompería.
_PROHIBIDOS_NOMBRE = set("|~<>\"\\")


def nombre_catalogo(form, campo, etiqueta, max_bytes):
    """
    Nombre de un estado, municipio, parroquia o categoría: sin espacios sobrantes, no vacío,
    sin caracteres de control ni separadores internos y que quepa en la columna
    (VARCHAR2 mide bytes: las tildes y la ñ ocupan 2).
    """
    valor = " ".join((form.get(campo) or "").split())
    if not valor:
        raise ValueError(f"Indique {etiqueta}.")
    if any(ord(c) < 32 for c in valor) or _PROHIBIDOS_NOMBRE & set(valor):
        raise ValueError(f"{etiqueta.capitalize()} no puede contener los caracteres | ~ < > \" \\ ni caracteres de control.")
    if len(valor.encode("utf-8")) > max_bytes:
        raise ValueError(f"{etiqueta.capitalize()} es demasiado largo (máximo {max_bytes} bytes; las tildes cuentan doble).")
    return valor
