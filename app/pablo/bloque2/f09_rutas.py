"""Vistas y validación web de F-09."""
import json
from datetime import date, datetime

import oracledb
from flask import abort, flash, redirect, render_template, request, url_for

from . import bp
from . import f09_consultas as consultas
from .errores import mensaje_amigable
from .seguridad import requiere_rol, rol_actual

ROLES_GESTION = ("institucion", "ente")
ROLES_REPORTAN = ("visitante", "guia")


def _leer_clave(valor):
    try:
        clave = json.loads(valor)
    except (TypeError, json.JSONDecodeError):
        raise ValueError("Seleccione una ruta válida.")
    if (not isinstance(clave, list) or len(clave) != 3
            or any(not isinstance(parte, str) or not parte.strip()
                   for parte in clave)):
        raise ValueError("Seleccione una ruta válida.")
    return tuple(parte.strip() for parte in clave)


def _clave_seleccionada():
    valor = request.args.get("ruta")
    if valor:
        return _leer_clave(valor)
    partes = tuple((request.args.get(c) or "").strip() for c in ("e", "m", "r"))
    return partes if all(partes) else None


def _renderizar(gestion):
    rol = rol_actual()
    rutas = consultas.listar_rutas(rol)
    try:
        seleccion = _clave_seleccionada()
    except ValueError as exc:
        abort(400, description=str(exc))

    reporte = consultas.reporte(rol, seleccion) if seleccion else None
    if seleccion and reporte is None:
        abort(404)
    elementos = consultas.elementos_ruta(rol, seleccion) if seleccion else []
    datos_gestion = {
        "incidencias_gestion": consultas.listar_incidencias(rol),
        "funcionarios": consultas.funcionarios(rol),
    } if gestion else {}
    return render_template(
        "bloque2/f09_incidencias.html",
        rutas=rutas, seleccion=reporte, elementos=elementos,
        puede_gestionar=gestion,
        severidades=consultas.SEVERIDADES,
        vuelta=reporte["ruta"]["clave"] if reporte else "",
        **datos_gestion)


@bp.route("/reporte/rc-09")
def reporte_rc09():
    return _renderizar(False)


@bp.route("/incidencias")
@requiere_rol(*ROLES_GESTION)
def incidencias():
    return _renderizar(True)


def _texto(form, campo, maximo):
    valor = (form.get(campo) or "").strip()
    if not valor:
        raise ValueError(f"Indique {campo.replace('_', ' ')}.")
    if len(valor) > maximo:
        raise ValueError(
            f"{campo.replace('_', ' ').capitalize()} excede {maximo} caracteres.")
    return valor


def _entero(form, campo):
    valor = _texto(form, campo, 20)
    try:
        numero = int(valor)
    except ValueError:
        raise ValueError(f"{campo.replace('_', ' ').capitalize()} debe ser un entero.")
    if numero < 1:
        raise ValueError(f"{campo.replace('_', ' ').capitalize()} debe ser positivo.")
    return numero


def _opcion(form, campo, catalogo):
    valor = _texto(form, campo, 30)
    if valor not in catalogo:
        raise ValueError(f"Seleccione un valor válido para {campo.replace('_', ' ')}.")
    return valor


def _funcionario(rol):
    valor = _texto(request.form, "funcionario", 300)
    try:
        datos = json.loads(valor)
    except json.JSONDecodeError:
        raise ValueError("Seleccione un funcionario válido.")
    if (not isinstance(datos, list) or len(datos) != 2
            or any(not isinstance(parte, str) or not parte.strip()
                   for parte in datos)):
        raise ValueError("Seleccione un funcionario válido.")
    funcionario = tuple(parte.strip() for parte in datos)
    disponibles = {
        (fila["rif_institucion"], fila["nombre_funcionario"])
        for fila in consultas.funcionarios(rol)
    }
    if funcionario not in disponibles:
        raise ValueError("El funcionario seleccionado no está disponible.")
    return funcionario


def _ruta_formulario():
    valor = _texto(request.form, "ruta", 500)
    return _leer_clave(valor)


def _redireccion_volver():
    rol = rol_actual()
    endpoint = "bloque2.incidencias" if rol in ROLES_GESTION else "bloque2.reporte_rc09"
    argumentos = {}
    valor = (request.form.get("volver_ruta") or "").strip()
    if valor:
        try:
            argumentos["ruta"] = consultas.serializar_clave(_leer_clave(valor))
        except ValueError:
            pass
    return redirect(url_for(endpoint, **argumentos))


@bp.route("/incidencias/accion/reportar", methods=["POST"])
@requiere_rol(*ROLES_REPORTAN)
def reportar_incidencia():
    rol = rol_actual()
    clave = None
    try:
        clave = _ruta_formulario()
        id_elemento = _entero(request.form, "id_elemento_afectable")
        elementos = consultas.elementos_ruta(rol, clave)
        if not any(fila["id_elemento_afectable"] == id_elemento for fila in elementos):
            raise ValueError("El elemento no pertenece a la ruta seleccionada.")

        if rol == "visitante":
            identificacion = {
                "tipo_documento": _opcion(
                    request.form, "tipo_documento", ("cédula", "pasaporte")),
                "numero_documento": _texto(request.form, "numero_documento", 20),
            }
        else:
            identificacion = {
                "codigo_licencia": _texto(request.form, "codigo_licencia", 30),
                "rtn": _texto(request.form, "rtn", 30),
            }
        id_persona = consultas.id_reportante(rol, identificacion)
        severidad = _opcion(request.form, "severidad", consultas.SEVERIDADES)
        narrativa = _texto(request.form, "narrativa", 4000)
        deteccion = datetime.strptime(
            _texto(request.form, "fecha_hora_deteccion", 16), "%Y-%m-%dT%H:%M")
        fecha_estimada = date.fromisoformat(
            _texto(request.form, "fecha_estimada_resolucion", 10))
        if deteccion > datetime.now():
            raise ValueError("La fecha de detección no puede estar en el futuro.")
        if fecha_estimada < deteccion.date():
            raise ValueError("La fecha estimada debe ser igual o posterior a la detección.")

        consultas.crear_incidencia(
            rol, id_elemento, id_persona, severidad,
            narrativa, deteccion, fecha_estimada)
        flash("Incidencia registrada en estado preliminar.", "ok")
    except ValueError as exc:
        flash(str(exc), "regla")
    except oracledb.Error as exc:
        texto, tipo = mensaje_amigable(exc)
        flash(texto, tipo)
    argumentos = {"ruta": consultas.serializar_clave(clave)} if clave else {}
    return redirect(url_for("bloque2.reporte_rc09", **argumentos))


@bp.route("/incidencias/accion/<accion>", methods=["POST"])
@requiere_rol(*ROLES_GESTION)
def accion_incidencias(accion):
    rol = rol_actual()
    try:
        numero = _entero(request.form, "numero_reporte")
        incidencia = consultas.obtener_incidencia(rol, numero)
        if incidencia is None:
            raise ValueError("No se encontró la incidencia indicada.")

        if accion == "verificar":
            if incidencia["estado"] != "preliminar":
                raise ValueError("Solo se pueden verificar incidencias preliminares.")
            severidad = _opcion(request.form, "severidad", consultas.SEVERIDADES)
            consultas.verificar(rol, numero, severidad, _funcionario(rol))
            flash(f"Incidencia {numero} verificada y activada.", "ok")
        elif accion == "prorrogar":
            if incidencia["estado"] != "activa":
                raise ValueError("Solo se pueden prorrogar incidencias activas.")
            nueva_fecha = date.fromisoformat(
                _texto(request.form, "nueva_fecha_estimada", 10))
            estimada_actual = incidencia["fecha_estimada_efectiva"]
            if estimada_actual is not None and nueva_fecha <= estimada_actual.date():
                raise ValueError("La prórroga debe extender la fecha estimada vigente.")
            justificacion = _texto(request.form, "justificacion", 1000)
            consultas.prorrogar(rol, numero, nueva_fecha, justificacion)
            flash(f"Prórroga registrada para la incidencia {numero}.", "ok")
        elif accion == "actualizar-severidad":
            if incidencia["estado"] != "activa":
                raise ValueError("Solo se puede actualizar la severidad de incidencias activas.")
            severidad = _opcion(request.form, "severidad", consultas.SEVERIDADES)
            consultas.actualizar_severidad(rol, numero, severidad)
            flash(f"Severidad de la incidencia {numero} actualizada.", "ok")
        elif accion == "cerrar":
            if incidencia["estado"] != "activa":
                raise ValueError("Solo se pueden cerrar incidencias activas.")
            consultas.cerrar(rol, numero, _funcionario(rol))
            flash(f"Incidencia {numero} cerrada.", "ok")
        else:
            abort(404)
    except ValueError as exc:
        flash(str(exc), "regla")
    except oracledb.Error as exc:
        texto, tipo = mensaje_amigable(exc)
        flash(texto, tipo)
    return _redireccion_volver()
