"""Vistas y validación web de F-06."""
import json
import re
from decimal import Decimal, InvalidOperation

import oracledb
from flask import abort, flash, redirect, render_template, request, url_for

from . import bp
from . import f06_consultas as consultas
from .errores import mensaje_amigable
from .seguridad import requiere_rol, rol_actual

ROLES_GESTION = ("institucion", "ente")


def _leer_clave(valor):
    try:
        clave = json.loads(valor)
    except (TypeError, json.JSONDecodeError):
        raise ValueError("Seleccione una ruta válida.")
    if not isinstance(clave, list) or len(clave) != 3:
        raise ValueError("Seleccione una ruta válida.")
    if any(not isinstance(parte, str) or not parte.strip() for parte in clave):
        raise ValueError("Seleccione una ruta válida.")
    return tuple(parte.strip() for parte in clave)


def _leer_territorio(valor):
    try:
        territorio = json.loads(valor)
    except (TypeError, json.JSONDecodeError):
        raise ValueError("Seleccione un estado y municipio válidos.")
    if (not isinstance(territorio, list) or len(territorio) != 2
            or any(not isinstance(parte, str) or not parte.strip()
                   for parte in territorio)):
        raise ValueError("Seleccione un estado y municipio válidos.")
    return tuple(parte.strip() for parte in territorio)


def _clave_seleccionada():
    valor = request.args.get("ruta")
    if valor:
        return _leer_clave(valor)
    partes = tuple((request.args.get(c) or "").strip() for c in ("e", "m", "r"))
    return partes if all(partes) else None


def _renderizar_reporte():
    rol = rol_actual()
    rutas = consultas.listar_rutas(rol)
    try:
        seleccion = _clave_seleccionada()
    except ValueError as exc:
        abort(400, description=str(exc))
    if seleccion:
        ruta, vias, paradas = consultas.reporte(rol, seleccion)
        if ruta is None:
            abort(404)
        ruta["clave"] = consultas.serializar_clave(seleccion)
    else:
        ruta, vias, paradas = None, [], []
    return render_template(
        "bloque2/f06_transbordos.html", rutas=rutas, seleccion=ruta,
        vias_reporte=vias, paradas_reporte=paradas,
        )


def _renderizar_gestion():
    rol = rol_actual()
    datos = consultas.infraestructura(rol)
    tipo = request.args.get("tipo", "")
    clave = None
    seleccionado = None
    if tipo == "via":
        try:
            clave = _leer_clave(request.args.get("clave", ""))
        except ValueError as exc:
            abort(400, description=str(exc))
        clave_json = consultas.serializar_clave(clave)
        seleccionado = next((via for via in datos["vias"]
                             if via["clave"] == clave_json), None)
    elif tipo == "parada":
        codigo = (request.args.get("codigo") or "").strip()
        if not codigo:
            abort(400, description="Seleccione una parada válida.")
        seleccionado = next((parada for parada in datos["paradas"]
                             if parada["codigo_oficial"] == codigo), None)
    elif tipo:
        abort(400, description="Seleccione un tipo de infraestructura válido.")
    if tipo and seleccionado is None:
        abort(404)
    tramos_seleccionados = (
        [tramo for tramo in datos["tramos"]
         if consultas.serializar_clave((
             tramo["nombre_estado"], tramo["nombre_municipio"],
             tramo["nombre_via"])) == seleccionado["clave"]]
        if tipo == "via" else [])
    rutas = consultas.listar_rutas(rol)
    return render_template(
        "bloque2/f06_gestion.html", **datos, rutas=rutas,
        tipo_seleccionado=tipo, seleccionado=seleccionado,
        tramos_seleccionados=tramos_seleccionados)


@bp.route("/reporte/rc-06")
def reporte_rc06():
    return _renderizar_reporte()


@bp.route("/transbordos")
@requiere_rol(*ROLES_GESTION)
def transbordos():
    return _renderizar_gestion()


def _texto(form, campo, maximo=150):
    valor = (form.get(campo) or "").strip()
    if not valor:
        raise ValueError(f"Indique {campo.replace('_', ' ')}.")
    if len(valor) > maximo:
        raise ValueError(f"{campo.replace('_', ' ').capitalize()} excede {maximo} caracteres.")
    return valor


def _entero(form, campo, minimo=1, maximo=None):
    valor = _texto(form, campo, 20)
    try:
        numero = int(valor)
    except ValueError:
        raise ValueError(f"{campo.replace('_', ' ').capitalize()} debe ser un entero.")
    if numero < minimo or (maximo is not None and numero > maximo):
        raise ValueError(f"{campo.replace('_', ' ').capitalize()} está fuera del rango permitido.")
    return numero


def _decimal(form, campo, minimo=None, maximo=None):
    valor = _texto(form, campo, 30).replace(",", ".")
    try:
        numero = Decimal(valor)
    except InvalidOperation:
        raise ValueError(f"{campo.replace('_', ' ').capitalize()} debe ser un número.")
    if not numero.is_finite():
        raise ValueError(f"{campo.replace('_', ' ').capitalize()} debe ser un número válido.")
    if minimo is not None and numero < minimo:
        raise ValueError(f"{campo.replace('_', ' ').capitalize()} no puede ser menor que {minimo}.")
    if maximo is not None and numero > maximo:
        raise ValueError(f"{campo.replace('_', ' ').capitalize()} no puede superar {maximo}.")
    return numero


def _opcion(form, campo, catalogo):
    valor = _texto(form, campo)
    if valor not in catalogo:
        raise ValueError(f"Seleccione un valor válido para {campo.replace('_', ' ')}.")
    return valor


def _leer_vias(form, campo="vias"):
    resultado = []
    for valor in form.getlist(campo):
        clave = _leer_clave(valor)
        if clave not in resultado:
            resultado.append(clave)
    return resultado


def _crear_via(rol):
    estado, municipio = _leer_territorio(
        _texto(request.form, "territorio", 500))
    nombre = _texto(request.form, "nombre_via", 150)
    tipo = _opcion(request.form, "tipo", consultas.TIPOS_VIA)
    condicion = _texto(request.form, "condicion_terreno", 100)
    estado_via = _opcion(request.form, "estado_via", consultas.ESTADOS_VIA)
    modos = request.form.getlist("modos")
    if any(modo not in consultas.MODOS_VIA for modo in modos):
        raise ValueError("Seleccione modos de recorrido válidos.")
    valor_ruta = (request.form.get("asociar_ruta") or "").strip()
    ruta = _leer_clave(valor_ruta) if valor_ruta else None
    consultas.crear_via(
        rol, estado, municipio, nombre, tipo, condicion, estado_via, modos, ruta)
    flash(f"Vía «{nombre}» creada con su primer tramo.", "ok")


def _actualizar_via(rol):
    estado = _texto(request.form, "estado", 60)
    municipio = _texto(request.form, "municipio", 100)
    nombre = _texto(request.form, "nombre_via", 150)
    tipo = _opcion(request.form, "tipo", consultas.TIPOS_VIA)
    condicion = _texto(request.form, "condicion_terreno", 100)
    estado_via = _opcion(request.form, "estado_via", consultas.ESTADOS_VIA)
    modos = request.form.getlist("modos")
    if any(modo not in consultas.MODOS_VIA for modo in modos):
        raise ValueError("Seleccione modos de recorrido válidos.")
    consultas.actualizar_via(
        rol, estado, municipio, nombre, tipo, condicion, estado_via, modos)
    flash(f"Vía «{nombre}» actualizada.", "ok")


def _campos_parada():
    codigo = _texto(request.form, "codigo_oficial", 30)
    nombre = _texto(request.form, "nombre_parada", 150)
    modalidad = _opcion(request.form, "modalidad", consultas.MODALIDADES)
    accesibilidad = _texto(request.form, "nivel_accesibilidad", 80)
    disponibilidad = _opcion(
        request.form, "estado_disponibilidad", consultas.DISPONIBILIDADES)
    tarifa = _decimal(
        request.form, "tarifa_basica", Decimal("0"), Decimal("99999999"))
    frecuencia = _decimal(
        request.form, "frecuencia_paso", Decimal("0.01"), Decimal("999999"))
    aforo = _entero(request.form, "aforo_maximo", 1, 9999999999)
    latitud = _decimal(request.form, "latitud", Decimal("-90"), Decimal("90"))
    longitud = _decimal(request.form, "longitud", Decimal("-180"), Decimal("180"))
    elevacion = _decimal(request.form, "elevacion")
    apertura = _texto(request.form, "hora_apertura", 5)
    cierre = _texto(request.form, "hora_cierre", 5)
    if not re.fullmatch(r"(?:[01]\d|2[0-3]):[0-5]\d", apertura):
        raise ValueError("La hora de apertura debe usar formato HH:MM.")
    if not re.fullmatch(r"(?:[01]\d|2[0-3]):[0-5]\d", cierre) or apertura >= cierre:
        raise ValueError("La hora de cierre debe ser válida y posterior a la apertura.")
    return codigo, nombre, disponibilidad, {
        "codigo": codigo, "nombre": nombre, "modalidad": modalidad,
        "accesibilidad": accesibilidad, "disponibilidad": disponibilidad,
        "tarifa": tarifa, "frecuencia": frecuencia, "aforo": aforo,
        "latitud": latitud, "longitud": longitud, "elevacion": elevacion,
        "apertura": apertura, "cierre": cierre,
    }


def _crear_parada(rol):
    codigo, nombre, _, campos = _campos_parada()
    vias = _leer_vias(request.form, "via")
    if len(vias) != 1:
        raise ValueError("Seleccione una vía para conectar la nueva parada.")
    consultas.crear_parada(rol, campos, vias[0])
    flash(f"Parada «{nombre}» creada correctamente.", "ok")


def _actualizar_parada(rol):
    codigo, nombre, _, campos = _campos_parada()
    vias = _leer_vias(request.form)
    consultas.actualizar_parada(rol, codigo, campos, vias)
    flash(f"Parada «{nombre}» actualizada.", "ok")


def _volver():
    tipo = (request.form.get("volver_tipo") or "").strip()
    clave = (request.form.get("volver_clave") or "").strip()
    codigo = (request.form.get("volver_codigo") or "").strip()
    argumentos = {}
    if tipo == "via" and clave:
        argumentos.update(tipo=tipo, clave=clave)
    elif tipo == "parada" and codigo:
        argumentos.update(tipo=tipo, codigo=codigo)
    return redirect(url_for("bloque2.transbordos", **argumentos))


@bp.route("/transbordos/accion/<accion>", methods=["POST"])
@requiere_rol(*ROLES_GESTION)
def accion_transbordos(accion):
    rol = rol_actual()
    conservar_seleccion = True
    try:
        if accion == "via-crear":
            _crear_via(rol)
        elif accion == "via-editar":
            _actualizar_via(rol)
        elif accion == "via-eliminar":
            consultas.eliminar_via(
                rol, _texto(request.form, "estado", 60),
                _texto(request.form, "municipio", 100),
                _texto(request.form, "nombre_via", 150))
            flash("Vía eliminada.", "ok")
            conservar_seleccion = False
        elif accion == "tramo-crear":
            estado, municipio, via = _leer_clave(
                _texto(request.form, "via_clave", 500))
            siguiente = consultas.crear_tramo(rol, estado, municipio, via)
            flash(f"Tramo {siguiente} agregado a «{via}».", "ok")
        elif accion == "tramo-eliminar":
            consultas.eliminar_tramo(
                rol, _texto(request.form, "estado", 60),
                _texto(request.form, "municipio", 100),
                _texto(request.form, "nombre_via", 150),
                _entero(request.form, "numero_tramo", 1, 99999))
            flash("Tramo eliminado y secuencia renumerada.", "ok")
        elif accion == "parada-crear":
            _crear_parada(rol)
        elif accion == "parada-editar":
            _actualizar_parada(rol)
        elif accion == "parada-eliminar":
            consultas.eliminar_parada(
                rol, _texto(request.form, "codigo_oficial", 30))
            flash("Parada eliminada.", "ok")
            conservar_seleccion = False
        elif accion == "via-ruta-agregar":
            ruta = _leer_clave(_texto(request.form, "ruta_clave", 500))
            via = _leer_clave(_texto(request.form, "via_clave", 500))
            consultas.asociar_via_ruta(rol, ruta, via)
            flash("Vía asociada a la ruta.", "ok")
        elif accion == "via-ruta-quitar":
            ruta = _leer_clave(_texto(request.form, "ruta_clave", 500))
            via = _leer_clave(_texto(request.form, "via_clave", 500))
            consultas.desasociar_via_ruta(rol, ruta, via)
            flash("Vía desvinculada de la ruta.", "ok")
        else:
            abort(404)
    except ValueError as exc:
        flash(str(exc), "regla")
    except oracledb.Error as exc:
        texto, tipo = mensaje_amigable(exc)
        flash(texto, tipo)
    return _volver() if conservar_seleccion else redirect(url_for("bloque2.transbordos"))
