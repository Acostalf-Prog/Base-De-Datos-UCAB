"""Rutas web del Bloque 3."""

import math

from flask import abort, render_template, request

from . import bp
from . import consultas as q
from .seguridad import requiere_rol, rol_actual


def _coordenada(nombre, minimo, maximo):
    valor = request.args.get(nombre, "").strip()
    try:
        numero = float(valor)
    except ValueError:
        abort(400, description=f"La coordenada {nombre} no es válida.")

    if not math.isfinite(numero) or not minimo <= numero <= maximo:
        abort(400, description=f"La coordenada {nombre} está fuera de rango.")

    return numero


@bp.get("/")
def inicio():
    return render_template(
        "bloque3/inicio.html",
        rol=rol_actual(),
    )


@bp.get("/rc-03")
@requiere_rol("visitante")
def reporte_rc03():
    rol = rol_actual()
    rutas = q.rutas_rc03(rol)
    categorias = q.categorias_rc03(rol)

    ruta = None
    ruta_idx = request.args.get("ruta", "")
    if ruta_idx:
        try:
            indice = int(ruta_idx)
        except ValueError:
            abort(400, description="La ruta seleccionada no es válida.")

        if indice < 0 or indice >= len(rutas):
            abort(400, description="La ruta seleccionada no existe.")
        ruta = rutas[indice]

    categoria = request.args.get("categoria", "")
    if categoria and categoria not in categorias:
        abort(400, description="La categoría seleccionada no existe.")

    modo = request.args.get("partida", "inicio")
    if modo not in ("inicio", "actual"):
        abort(400, description="El punto de partida no es válido.")

    latitud = longitud = None
    if modo == "actual" and ruta and categoria:
        latitud = _coordenada("latitud", -90, 90)
        longitud = _coordenada("longitud", -180, 180)

    puntos = servicios = []
    punto_partida = None
    if ruta and categoria:
        puntos, servicios, punto_partida = q.reporte_rc03(
            rol,
            ruta,
            categoria,
            modo,
            latitud,
            longitud,
        )

    mapa = {
        "puntos": [
            {
                "nombre": p["nombre"],
                "tipo": p["tipo"],
                "latitud": float(p["latitud"]),
                "longitud": float(p["longitud"]),
            }
            for p in puntos
            if p["latitud"] is not None and p["longitud"] is not None
        ],
        "servicios": [
            {
                "nombre": s["nombre_servicio"],
                "latitud": float(s["latitud"]),
                "longitud": float(s["longitud"]),
            }
            for s in servicios
        ],
    }

    return render_template(
        "bloque3/reporte_rc03.html",
        rutas=rutas,
        ruta=ruta,
        ruta_idx=ruta_idx,
        categorias=categorias,
        categoria=categoria,
        partida=modo,
        latitud=request.args.get("latitud", ""),
        longitud=request.args.get("longitud", ""),
        punto_partida=punto_partida,
        puntos=puntos,
        servicios=servicios,
        mapa=mapa,
    )