"""Rutas web del Bloque 3."""

import math
import re

from flask import abort, flash, redirect, render_template, request, url_for
from werkzeug.security import generate_password_hash

from . import bp
from . import consultas as q
from . import db
from .errores import mensaje_amigable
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


def _error_registro(mensaje, datos, estado=400):
    return (
        render_template(
            "bloque3/registro_comercio.html",
            datos=datos,
            error=mensaje,
        ),
        estado,
    )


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


@bp.route("/comercios/registro", methods=["GET", "POST"])
def registro_comercio():
    if request.method == "GET":
        return render_template(
            "bloque3/registro_comercio.html",
            datos={},
            error=None,
        )

    campos = (
        "rif_comercio",
        "razon_social",
        "cuenta_bancaria",
        "categoria",
        "permiso_sanitario",
        "aforo",
        "hora_apertura",
        "hora_cierre",
        "nombre_estado",
        "nombre_municipio",
        "nombre_parroquia",
        "nombre_hito",
    )
    datos = {
        campo: request.form.get(campo, "").strip()
        for campo in campos
    }

    usuario = request.form.get("usuario", "").strip().lower()
    clave = request.form.get("clave", "")
    confirmacion = request.form.get("confirmar_clave", "")
    datos["rif_comercio"] = datos["rif_comercio"].upper()

    requeridos = (
        "rif_comercio",
        "razon_social",
        "cuenta_bancaria",
        "categoria",
        "aforo",
        "hora_apertura",
        "hora_cierre",
        "nombre_estado",
        "nombre_municipio",
        "nombre_parroquia",
        "nombre_hito",
    )
    if not usuario or any(not datos[campo] for campo in requeridos):
        return _error_registro("Completa todos los campos obligatorios.", datos)

    limites = {
        "rif_comercio": 12,
        "razon_social": 150,
        "cuenta_bancaria": 30,
        "categoria": 80,
        "permiso_sanitario": 60,
        "nombre_estado": 60,
        "nombre_municipio": 100,
        "nombre_parroquia": 100,
        "nombre_hito": 150,
    }
    if len(usuario) > 80 or any(
        len(datos[campo]) > limite
        for campo, limite in limites.items()
    ):
        return _error_registro("Uno o más campos exceden el tamaño permitido.", datos)

    if not re.fullmatch(r"[a-z0-9._-]{3,80}", usuario):
        return _error_registro(
            "El usuario debe tener entre 3 y 80 caracteres: letras, números, punto, guion o guion bajo.",
            datos,
        )

    if not datos["rif_comercio"].startswith("J"):
        return _error_registro("El RIF del comercio debe comenzar con J.", datos)

    if len(clave) < 12 or len(clave) > 128:
        return _error_registro(
            "La contraseña debe tener entre 12 y 128 caracteres.",
            datos,
        )
    if clave != confirmacion:
        return _error_registro("Las contraseñas no coinciden.", datos)

    try:
        aforo = int(datos["aforo"])
    except ValueError:
        return _error_registro("El aforo debe ser un número entero.", datos)

    if not 1 <= aforo <= 999999:
        return _error_registro("El aforo debe estar entre 1 y 999999.", datos)

    formato_hora = r"(?:[01]\d|2[0-3]):[0-5]\d"
    apertura = datos["hora_apertura"]
    cierre = datos["hora_cierre"]
    if (
        not re.fullmatch(formato_hora, apertura)
        or not re.fullmatch(formato_hora, cierre)
        or apertura >= cierre
    ):
        return _error_registro(
            "Indica horas válidas en formato HH:MM; la apertura debe ser anterior al cierre.",
            datos,
        )

    parametros = [
        usuario,
        generate_password_hash(clave),
        datos["rif_comercio"],
        datos["razon_social"],
        datos["cuenta_bancaria"],
        datos["categoria"],
        datos["permiso_sanitario"] or None,
        aforo,
        apertura,
        cierre,
        datos["nombre_estado"],
        datos["nombre_municipio"],
        datos["nombre_parroquia"],
        datos["nombre_hito"],
    ]

    try:
        db.registrar_comercio(parametros)
    except oracledb.Error as exc:
        mensaje, tipo = mensaje_amigable(exc)
        estado = {"regla": 400, "permiso": 403, "conexion": 503}.get(tipo, 500)
        return _error_registro(mensaje, datos, estado)

    flash("El comercio se registró correctamente.", "exito")
    return redirect(url_for("inicio"))