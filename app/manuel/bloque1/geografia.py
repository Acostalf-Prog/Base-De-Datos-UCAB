"""
Advertencia geográfica NO bloqueante.

RR-01 (en la base de datos) solo rechaza coordenadas imposibles en el planeta. Esta revisión,
que vive únicamente en la aplicación, avisa cuando un punto cae fuera del rectángulo aproximado
de Venezuela y sugiere la causa más probable (signo omitido o latitud y longitud invertidas).
El rectángulo NO es el territorio: incluye zonas vecinas y mar, por eso es una advertencia
y no una regla de negocio.
"""
import config


def _dentro(lat, lon):
    b = config.BBOX_VENEZUELA
    return b["lat_min"] <= lat <= b["lat_max"] and b["lon_min"] <= lon <= b["lon_max"]


def advertencia(lat, lon, guardado=True):
    """Texto de la advertencia, o None si el punto está dentro del rectángulo.
    guardado=True: se muestra justo después de guardar; False: aviso permanente en la ficha."""
    lat, lon = float(lat), float(lon)
    if _dentro(lat, lon):
        return None
    b = config.BBOX_VENEZUELA
    texto = (f"Las coordenadas ({lat:g}, {lon:g}) quedan fuera del rectángulo aproximado de Venezuela "
             f"(latitud {b['lat_min']:g} a {b['lat_max']:g}, longitud {b['lon_min']:g} a {b['lon_max']:g}).")
    if _dentro(lon, lat):
        texto += " Parece que la latitud y la longitud están invertidas."
    elif _dentro(lat, -lon):
        texto += " Parece que a la longitud le falta el signo negativo (Venezuela está al oeste de Greenwich)."
    elif _dentro(-lat, lon):
        texto += " Revise el signo de la latitud."
    return texto + (" El dato se guardó; verifique" if guardado else " Verifique") + " que no sea un error de digitación."
