"""Rutas web del modulo F-02."""
import csv
import io
from datetime import datetime
from decimal import Decimal, InvalidOperation

import oracledb
from flask import (Response, abort, flash, jsonify, redirect, render_template,
                   request, session, url_for)

import config
from . import bp
from . import consultas as q
from .errores import mensaje_amigable
from .seguridad import rol_actual, requiere_rol, token_csrf, verificar_csrf

FILTROS = ("q", "estado", "municipio", "categoria")


@bp.app_context_processor
def contexto():
    def url_con(**cambios):
        args = request.args.to_dict()
        for clave, valor in cambios.items():
            if valor is None or valor == "":
                args.pop(clave, None)
            else:
                args[clave] = valor
        return url_for(request.endpoint, **args)
    return dict(rol=rol_actual(), etiquetas_rol=config.ETIQUETAS_ROL,
                csrf_token=token_csrf, url_con=url_con)


@bp.app_template_filter("num")
def filtro_num(valor):
    if valor is None:
        return "—"
    numero = float(valor)
    return f"{numero:.2f}".replace(".", ",").rstrip("0").rstrip(",")


@bp.app_template_filter("fecha_hora")
def filtro_fecha(valor):
    return valor.strftime("%d/%m/%Y %H:%M") if valor else "—"


@bp.before_request
def proteger_formularios():
    if request.method == "POST":
        verificar_csrf()


@bp.errorhandler(oracledb.Error)
def error_oracle(exc):
    texto, tipo = mensaje_amigable(exc)
    return render_template("bloque2/error.html", mensaje=texto, tipo=tipo), (
        503 if tipo == "conexion" else 500)


@bp.errorhandler(404)
def error_404(_exc):
    return render_template("bloque2/error.html", mensaje="La ruta solicitada no existe.",
                           tipo="error"), 404


@bp.errorhandler(400)
def error_400(exc):
    return render_template("bloque2/error.html",
                           mensaje=getattr(exc, "description", "Solicitud no valida."),
                           tipo="error"), 400


@bp.route("/")
def inicio():
    return redirect(url_for("bloque2.rutas"))


@bp.route("/rol", methods=["POST"])
def cambiar_rol():
    nuevo = request.form.get("rol")
    if nuevo in config.CUENTAS:
        session["rol"] = nuevo
        flash(f"Ahora actua como: {config.ETIQUETAS_ROL[nuevo]}.", "ok")
    destino = request.form.get("next", "")
    if not destino.startswith("/") or destino.startswith("//"):
        destino = url_for("bloque2.rutas")
    return redirect(destino)


def _leer():
    filtros = {c: (request.args.get(c) or "").strip() for c in FILTROS}
    orden = request.args.get("orden", "ruta")
    if orden not in q.ORDEN:
        orden = "ruta"
    direccion = "desc" if request.args.get("dir") == "desc" else "asc"
    return filtros, orden, direccion


def _entero(valor, defecto):
    try:
        return int(valor)
    except (TypeError, ValueError):
        return defecto


def _ventana(pagina, paginas, ancho=2):
    visibles = {1, paginas} | set(range(pagina - ancho, pagina + ancho + 1))
    resultado, previo = [], 0
    for n in sorted(v for v in visibles if 1 <= v <= paginas):
        if n - previo > 1:
            resultado.append(None)
        resultado.append(n)
        previo = n
    return resultado


@bp.route("/rutas")
def rutas():
    rol = rol_actual()
    filtros, orden, direccion = _leer()
    tamano = _entero(request.args.get("tamano"), config.PAGINA_POR_DEFECTO)
    if tamano not in config.TAMANOS_PAGINA:
        tamano = config.PAGINA_POR_DEFECTO
    pagina = _entero(request.args.get("pagina"), 1)
    filas, total, pagina = q.listar(
        rol, filtros, orden, direccion, pagina, tamano)
    paginas = max(1, -(-total // tamano))
    seleccion = None
    composicion = []
    guias = []
    recorridos = []
    k_seleccion = (
        (request.args.get("e") or "").strip(),
        (request.args.get("m") or "").strip(),
        (request.args.get("r") or "").strip(),
    )
    if all(k_seleccion):
        seleccion = q.obtener_ruta(rol, k_seleccion)
    elif filas:
        seleccion = q.obtener_ruta(
            rol,
            (filas[0]["nombre_estado"], filas[0]["nombre_municipio"], filas[0]["nombre_ruta"]),
        )
    if seleccion:
        k_seleccion = (
            seleccion["nombre_estado"],
            seleccion["nombre_municipio"],
            seleccion["nombre_ruta"],
        )
        composicion = q.composicion(rol, k_seleccion)
        guias = q.guias(rol, k_seleccion)
        recorridos = q.recorridos(rol, k_seleccion)
    return render_template(
        "bloque2/rutas.html", filas=filas, total=total, pagina=pagina,
        paginas=paginas, ventana=_ventana(pagina, paginas),
        tamano=tamano, tamanos=config.TAMANOS_PAGINA,
        orden=orden, direccion=direccion, filtros=filtros,
        desde=(pagina - 1) * tamano + 1 if total else 0,
        hasta=min(pagina * tamano, total),
        estados=q.estados(rol), municipios=q.municipios(rol),
        categorias=q.categorias(rol),
        hay_filtros=any(filtros.values()), seleccion=seleccion,
        k_seleccion=k_seleccion, composicion=composicion,
        guias=guias, recorridos=recorridos)


@bp.route("/rutas.csv")
def rutas_csv():
    filtros, orden, direccion = _leer()
    filas, _total, _pagina = q.listar(
        rol_actual(), filtros, orden, direccion, 1, 100000)
    salida = io.StringIO()
    escritor = csv.writer(salida, delimiter=";")
    escritor.writerow(["Ruta", "Tipo", "Estado", "Municipio", "Duracion", "Dificultad",
                       "Mejor horario", "Categorias", "Puntos", "Guias"])
    for f in filas:
        escritor.writerow([f["nombre_ruta"], f["tipo"], f["nombre_estado"],
                           f["nombre_municipio"], f["duracion_estimada"],
                           f["nivel_dificultad"], f["mejor_horario_inicio"],
                           f["categorias"] or "", f["n_puntos"], f["n_guias"]])
    return Response("﻿" + salida.getvalue(), mimetype="text/csv",
                    headers={"Content-Disposition": "attachment; filename=rutas_rutasvenezuela.csv"})


@bp.route("/ruta")
def ficha():
    try:
        k = q.clave(request.args)
    except ValueError:
        abort(404)
    ruta = q.obtener_ruta(rol_actual(), k)
    if ruta is None:
        abort(404)
    return render_template(
        "bloque2/ficha.html", ruta=ruta, k=k,
        categorias=q.categorias_ruta(rol_actual(), k),
        todas_categorias=q.categorias(rol_actual()),
        composicion=q.composicion(rol_actual(), k),
        vias=q.vias(rol_actual(), k),
        guias=q.guias(rol_actual(), k),
        recorridos=q.recorridos(rol_actual(), k))


def _decimal(form, campo):
    valor = (form.get(campo) or "").strip().replace(",", ".")
    if not valor:
        raise ValueError(f"Indique {campo}.")
    try:
        return Decimal(valor)
    except InvalidOperation:
        raise ValueError(f"{campo} debe ser un numero.")


def _texto(form, campo):
    valor = (form.get(campo) or "").strip()
    if not valor:
        raise ValueError(f"Indique {campo}.")
    return valor


def _puntos(form):
    texto = (form.get("puntos") or "").strip()
    if not texto:
        raise ValueError("Indique al menos dos IDs de puntos separados por |.")
    puntos = [p.strip() for p in texto.split("|") if p.strip()]
    if len(puntos) < 2 or any(not p.isdigit() for p in puntos):
        raise ValueError("Los puntos deben ser IDs numericos separados por |.")
    return "|".join(puntos)


@bp.route("/ruta/nueva", methods=["GET", "POST"])
@requiere_rol("ente", "visitante")
def nueva():
    rol = rol_actual()
    tipo = request.args.get("tipo", "fija" if rol == "ente" else "dinamica")
    if request.method == "POST":
        tipo = request.form.get("tipo", tipo)
        try:
            estado = _texto(request.form, "e")
            municipio = _texto(request.form, "m")
            nombre = _texto(request.form, "r")
            duracion = _decimal(request.form, "duracion")
            horario = _texto(request.form, "horario")
            dificultad = _texto(request.form, "dificultad")
            puntos = _puntos(request.form)
            categorias = request.form.getlist("categorias")
            if dificultad not in ("baja", "media", "alta"):
                raise ValueError("La dificultad debe ser baja, media o alta.")
            if tipo == "fija":
                if rol != "ente":
                    raise ValueError("Solo el experto o ente puede crear rutas fijas.")
                sentencias = [(
                    "DECLARE v_id NUMBER(10); BEGIN "
                    "INSERT INTO objeto_evaluable (id_objeto_evaluable) VALUES (NULL) "
                    "RETURNING id_objeto_evaluable INTO v_id; "
                    "INSERT INTO ruta (nombre_estado,nombre_municipio,nombre_ruta,"
                    "duracion_estimada,mejor_horario_inicio,nivel_dificultad,"
                    "id_objeto_evaluable) "
                    "VALUES (:e,:m,:r,:d,:h,:dif,v_id); "
                    "INSERT INTO ruta_fija (nombre_estado,nombre_municipio,nombre_ruta)"
                    " VALUES (:e,:m,:r); END;",
                    {"e": estado, "m": municipio, "r": nombre, "d": duracion,
                     "h": horario, "dif": dificultad}),
                ]
                for categoria in categorias:
                    sentencias.append((
                        "INSERT INTO tematiza (nombre_estado,nombre_municipio,nombre_ruta,nombre_categoria)"
                        " VALUES (:e,:m,:r,:c)",
                        {"e": estado, "m": municipio, "r": nombre, "c": categoria}))
                sentencias.append((
                    "BEGIN pkg_b2_integridad.registrar_composicion_ruta("
                    ":e,:m,:r,:p); END;",
                    {"e": estado, "m": municipio, "r": nombre, "p": puntos}))
            else:
                if rol != "visitante":
                    raise ValueError("Solo el visitante puede crear rutas dinamicas.")
                documento = _texto(request.form, "tipo_documento")
                numero = _texto(request.form, "numero_documento")
                sentencias = [(
                    "BEGIN pkg_b2_rutas.crear_ruta_dinamica("
                    ":e,:m,:r,:d,:h,:dif,:td,:nd,:p); END;",
                    {"e": estado, "m": municipio, "r": nombre, "d": duracion,
                     "h": horario, "dif": dificultad, "td": documento,
                     "nd": numero, "p": puntos})]
            q.db.ejecutar(rol, sentencias)
            flash(f"Ruta «{nombre}» creada correctamente.", "ok")
            return redirect(url_for("bloque2.ficha", e=estado, m=municipio, r=nombre))
        except ValueError as exc:
            flash(str(exc), "regla")
        except oracledb.Error as exc:
            texto, tipo = mensaje_amigable(exc)
            flash(texto, tipo)
    return render_template(
        "bloque2/nueva.html", tipo=tipo, v=request.form,
        estados=q.estados(rol), municipios=q.municipios(rol),
        categorias=q.categorias(rol),
        seleccionadas=set(request.form.getlist("categorias")))


@bp.route("/ruta/accion/<nombre>", methods=["POST"])
@requiere_rol("ente", "visitante")
def accion(nombre):
    try:
        k = q.clave(request.form)
    except ValueError:
        abort(404)
    rol = rol_actual()
    try:
        if nombre == "editar":
            duracion = _decimal(request.form, "duracion")
            horario = _texto(request.form, "horario")
            dificultad = _texto(request.form, "dificultad")
            ruta = q.obtener_ruta(rol, k)
            if ruta is None:
                raise ValueError("La ruta ya no existe.")
            if ruta["tipo"] == "dinamica":
                sentencias = [(
                    "BEGIN pkg_b2_rutas.actualizar_ruta_dinamica("
                    ":e,:m,:r,:d,:h,:dif); END;",
                    {"e": k[0], "m": k[1], "r": k[2], "d": duracion,
                     "h": horario, "dif": dificultad})]
            else:
                if rol != "ente":
                    raise ValueError("Solo el experto o ente puede editar rutas fijas.")
                sentencias = [(
                    "UPDATE ruta SET duracion_estimada=:d, mejor_horario_inicio=:h,"
                    " nivel_dificultad=:dif WHERE nombre_estado=:e "
                    "AND nombre_municipio=:m AND nombre_ruta=:r",
                    {"e": k[0], "m": k[1], "r": k[2], "d": duracion,
                     "h": horario, "dif": dificultad})]
            q.db.ejecutar(rol, sentencias)
            flash("Datos de la ruta actualizados.", "ok")
        elif nombre == "composicion":
            puntos = _puntos(request.form)
            ruta = q.obtener_ruta(rol, k)
            if ruta["tipo"] == "dinamica":
                sentencias = [(
                    "BEGIN pkg_b2_rutas.reemplazar_composicion(:e,:m,:r,:p); END;",
                    {"e": k[0], "m": k[1], "r": k[2], "p": puntos})]
            else:
                sentencias = []
                sentencias.append((
                    "DELETE FROM compone WHERE nombre_estado=:e "
                    "AND nombre_municipio=:m AND nombre_ruta=:r",
                    {"e": k[0], "m": k[1], "r": k[2]}))
                for orden, punto in enumerate(puntos.split("|"), 1):
                    sentencias.append((
                        "INSERT INTO compone "
                        "(nombre_estado,nombre_municipio,nombre_ruta,id_punto_de_ruta,orden)"
                        " VALUES (:e,:m,:r,:p,:o)",
                        {"e": k[0], "m": k[1], "r": k[2], "p": int(punto), "o": orden}))
                sentencias.append((
                    "BEGIN pkg_b2_integridad.validar_compone(:e,:m,:r); END;",
                    {"e": k[0], "m": k[1], "r": k[2]}))
            q.db.ejecutar(rol, sentencias)
            flash("Composicion de la ruta actualizada.", "ok")
        elif nombre == "categoria-agregar":
            categoria = _texto(request.form, "categoria")
            ruta = q.obtener_ruta(rol, k)
            if ruta["tipo"] == "dinamica":
                sql = "BEGIN pkg_b2_rutas.agregar_categoria(:e,:m,:r,:c); END;"
            else:
                sql = ("INSERT INTO tematiza "
                       "(nombre_estado,nombre_municipio,nombre_ruta,nombre_categoria)"
                       " VALUES (:e,:m,:r,:c)")
            q.db.ejecutar(rol, [(sql, {"e": k[0], "m": k[1], "r": k[2], "c": categoria})])
            flash("Categoria agregada.", "ok")
        elif nombre == "categoria-quitar":
            categoria = _texto(request.form, "categoria")
            ruta = q.obtener_ruta(rol, k)
            if ruta["tipo"] == "dinamica":
                sql = "BEGIN pkg_b2_rutas.quitar_categoria(:e,:m,:r,:c); END;"
            else:
                sql = ("DELETE FROM tematiza WHERE nombre_estado=:e "
                       "AND nombre_municipio=:m AND nombre_ruta=:r "
                       "AND nombre_categoria=:c")
            q.db.ejecutar(rol, [(sql, {"e": k[0], "m": k[1], "r": k[2], "c": categoria})])
            flash("Categoria retirada.", "ok")
        elif nombre == "eliminar":
            q.db.ejecutar(rol, [(
                "BEGIN pkg_b2_rutas.eliminar_ruta_dinamica(:e,:m,:r); END;",
                {"e": k[0], "m": k[1], "r": k[2]})])
            flash("Ruta dinamica eliminada.", "ok")
            return redirect(url_for("bloque2.rutas"))
        elif nombre == "recorrido":
            if rol != "visitante":
                raise ValueError("Solo el visitante puede registrar recorridos.")
            tipo_documento = _texto(request.form, "tipo_documento")
            numero = _texto(request.form, "numero_documento")
            bruto = _texto(request.form, "fecha_hora")
            inicio = datetime.strptime(bruto, "%Y-%m-%dT%H:%M")
            completado = 1 if request.form.get("completado") == "1" else 0
            q.db.ejecutar(rol, [(
                "INSERT INTO recorrido_realizado "
                "(tipo_documento,numero_documento,fecha_hora_inicio,completado,"
                "nombre_estado,nombre_municipio,nombre_ruta)"
                " VALUES (:td,:nd,:fh,:co,:e,:m,:r)",
                {"td": tipo_documento, "nd": numero, "fh": inicio,
                 "co": completado, "e": k[0], "m": k[1], "r": k[2]})])
            flash("Recorrido registrado.", "ok")
        else:
            abort(404)
    except ValueError as exc:
        flash(str(exc), "regla")
    except oracledb.Error as exc:
        texto, tipo = mensaje_amigable(exc)
        flash(texto, tipo)
    return redirect(url_for("bloque2.ficha", e=k[0], m=k[1], r=k[2]))


@bp.route("/api/municipios")
def api_municipios():
    return jsonify(q.municipios(rol_actual(), request.args.get("estado", "")))
