"""Rutas web del Bloque 3."""

import math

import oracledb
from flask import abort, flash, redirect, render_template, request, session, url_for

from . import bp
from . import consultas as q
from . import db
from .errores import mensaje_amigable
from .seguridad import requiere_rol, rol_actual, verificar_csrf


@bp.before_request
def proteger_formularios():
    if request.method == "POST":
        verificar_csrf()


@bp.errorhandler(oracledb.Error)
def error_oracle(exc):
    texto, tipo = mensaje_amigable(exc)
    return render_template(
        "bloque3/error.html",
        mensaje=texto,
        tipo=tipo,
    ), 503 if tipo == "conexion" else 500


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


@bp.get("/comercios")
@requiere_rol(
    "visitante",
    "institucion",
    "ente",
    "comercio",
    "guia",
)
def comercios():
    rol = rol_actual()
    return render_template(
        "bloque3/comercios.html",
        comercios=q.listar_comercios(rol),
    )


@bp.get("/instituciones")
@requiere_rol("visitante", "institucion", "ente")
def instituciones():
    rol = rol_actual()
    return render_template(
        "bloque3/instituciones.html",
        instituciones=q.listar_instituciones(
            rol,
            rif_institucion=session.get("rif_institucion"),
        ),
    )


@bp.get("/experiencias")
@requiere_rol("visitante", "ente")
def experiencias():
    rol = rol_actual()
    return render_template(
        "bloque3/experiencias.html",
        experiencias=q.listar_experiencias(rol),
    )


@bp.get("/visitantes")
@requiere_rol("visitante", "institucion", "ente")
def visitantes():
    rol = rol_actual()
    filas = q.listar_visitantes(
        rol,
        tipo_documento=session.get("tipo_documento"),
        numero_documento=session.get("numero_documento"),
    )
    return render_template(
        "bloque3/visitantes.html",
        visitantes=filas,
    )


@bp.get("/guias")
@requiere_rol("visitante", "institucion", "ente", "comercio")
def guias():
    rol = rol_actual()
    return render_template(
        "bloque3/guias.html",
        guias=q.listar_guias(
            rol,
            codigo_licencia=session.get("codigo_licencia"),
            rtn=session.get("rtn"),
        ),
    )


@bp.get("/credenciales")
@requiere_rol("ente")
def credenciales():
    rol = rol_actual()
    return render_template(
        "bloque3/credenciales.html",
        credenciales=q.listar_credenciales(rol),
    )


@bp.route("/visitante/editar", methods=["GET", "POST"])
@requiere_rol("visitante")
def editar_visitante():
    tipo_documento = session.get("tipo_documento")
    numero_documento = session.get("numero_documento")
    if not tipo_documento or not numero_documento:
        abort(403, description="La sesión no contiene la identidad del visitante.")

    if request.method == "POST":
        parametros = {
            "tipo_documento": tipo_documento,
            "numero_documento": numero_documento,
            "nombres": (request.form.get("nombres") or "").strip(),
            "apellidos": (request.form.get("apellidos") or "").strip(),
            "pais_origen": (request.form.get("pais_origen") or "").strip(),
            "idioma_nativo": (request.form.get("idioma_nativo") or "").strip(),
            "grupo_sanguineo": (request.form.get("grupo_sanguineo") or "").strip() or None,
            "telefono_emergencia": (request.form.get("telefono_emergencia") or "").strip() or None,
        }
        if not all(parametros[c] for c in ("nombres", "apellidos", "pais_origen", "idioma_nativo")):
            abort(400, description="Complete los datos obligatorios.")

        accesibilidad = []
        for valor in request.form.get("accesibilidad", "").splitlines():
            valor = valor.strip()
            if len(valor) > 80:
                abort(400, description="Cada preferencia de accesibilidad admite hasta 80 caracteres.")
            if valor and valor not in accesibilidad:
                accesibilidad.append(valor)

        db.actualizar_visitante(parametros, accesibilidad)
        flash("Perfil de visitante actualizado.", "ok")
        return redirect(url_for("bloque3.visitantes"))

    visitante = q.obtener_visitante(
        rol_actual(),
        tipo_documento,
        numero_documento,
    )
    if visitante is None:
        abort(404, description="No existe el perfil del visitante.")
    return render_template(
        "bloque3/visitante_editar.html",
        visitante=visitante,
        seleccionados=q.obtener_accesibilidad(
            rol_actual(),
            tipo_documento,
            numero_documento,
        ),
    )


@bp.route("/guia/editar", methods=["GET", "POST"])
@requiere_rol("guia")
def editar_guia():
    codigo_licencia = session.get("codigo_licencia")
    rtn = session.get("rtn")
    if not codigo_licencia or not rtn:
        abort(403, description="La sesión no contiene la licencia del guía.")

    if request.method == "POST":
        try:
            anios = int(request.form.get("anios_trayectoria") or "-1")
            tarifa = float(request.form.get("tarifa_horaria") or "-1")
        except ValueError:
            abort(400, description="La trayectoria y la tarifa deben ser números.")

        idioma = (request.form.get("idioma") or "").strip()
        if not idioma:
            abort(400, description="Debe indicar al menos un idioma.")

        db.actualizar_guia({
            "codigo_licencia": codigo_licencia,
            "rtn": rtn,
            "anios_trayectoria": anios,
            "tarifa_horaria": tarifa,
            "zona_asignada": (request.form.get("zona_asignada") or "").strip(),
            "acreditacion_oficial": (request.form.get("acreditacion_oficial") or "").strip(),
            "idioma": idioma,
        })
        flash("Perfil de guía actualizado.", "ok")
        return redirect(url_for("bloque3.guias"))

    guia = q.obtener_guia(rol_actual(), codigo_licencia, rtn)
    if guia is None:
        abort(404, description="No existe el perfil del guía.")
    return render_template("bloque3/guia_editar.html", guia=guia)


@bp.post("/credenciales/gestionar")
@requiere_rol("ente", "comercio", "guia")
def gestionar_credencial():
    codigo = (request.form.get("codigo_verificacion") or "").strip()
    nuevo_estado = (request.form.get("estado") or "").strip()
    if not codigo:
        abort(400, description="Indique el código de verificación.")
    if nuevo_estado not in ("canjeado", "cancelado"):
        abort(400, description="El estado solicitado no es válido.")

    db.gestionar_credencial(codigo, nuevo_estado)
    flash("Estado de la credencial actualizado.", "ok")
    return redirect(url_for("bloque3.credenciales"))


@bp.route("/rc-07")
@requiere_rol("visitante", "comercio", "guia", "ente")
def reporte_rc07():
    codigo = (request.args.get("codigo") or "").strip()
    ruta_nombre = (request.args.get("ruta") or "").strip()
    ruta = None
    if ruta_nombre:
        partes = ruta_nombre.split("|", 2)
        if len(partes) != 3:
            abort(400, description="La ruta seleccionada no es válida.")
        ruta = partes

    credencial = q.verificar_credencial(rol_actual(), codigo) if codigo else None
    experiencias = q.experiencias_rc07(rol_actual(), ruta) if ruta else []
    rutas = q.rutas_rc03(rol_actual())
    return render_template(
        "bloque3/reporte_rc07.html",
        codigo=codigo,
        ruta_nombre=ruta_nombre,
        rutas=rutas,
        credencial=credencial,
        experiencias=experiencias,
    )


@bp.route("/rc-10")
@requiere_rol("visitante")
def reporte_rc10():
    try:
        tiempo = float(request.args.get("tiempo") or "0")
    except ValueError:
        abort(400, description="El tiempo disponible no es válido.")
    categoria = (request.args.get("categoria") or "").strip() or None
    municipio = (request.args.get("municipio") or "").strip() or None

    if tiempo <= 0:
        tiempo = None

    rutas = q.rutas_rc10(
        rol_actual(),
        tiempo,
        categoria,
        request.args.get("hora"),
    )
    if municipio:
        rutas = [ruta for ruta in rutas if ruta["nombre_municipio"] == municipio]

    categorias = q.categorias_rc03(rol_actual())
    visita = q.obtener_visitante(
        rol_actual(),
        session.get("tipo_documento"),
        session.get("numero_documento"),
    )
    for ruta in rutas:
        ruta["guia_sugerido"] = q.guia_rc10(
            rol_actual(),
            ruta,
            visita["idioma_nativo"] if visita else None,
        )
    return render_template(
        "bloque3/reporte_rc10.html",
        rutas=rutas,
        categorias=categorias,
        categoria=categoria,
        municipio=municipio,
        tiempo=request.args.get("tiempo", ""),
        hora=request.args.get("hora", ""),
        visita=visita,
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
            if s["latitud"] is not None and s["longitud"] is not None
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