"""Rutas web del modulo F-02."""
import csv
import io
from datetime import datetime
from decimal import Decimal, InvalidOperation

import oracledb
from flask import (Response, abort, current_app, flash, jsonify, redirect,
                   render_template, request, url_for)

import config
from . import bp
from . import f02_consultas as q
from .errores import mensaje_amigable
from .seguridad import rol_actual, rol_sesion, requiere_rol, token_csrf, verificar_csrf

FILTROS = ("q", "estado", "municipio", "categoria")


@bp.app_context_processor
def b2_contexto():
    def url_con(endpoint=None, **cambios):
        args = request.args.to_dict()
        for clave, valor in cambios.items():
            if valor is None or valor == "":
                args.pop(clave, None)
            else:
                args[clave] = valor
        return url_for(endpoint or request.endpoint, **args)
    reglas = {r.endpoint for r in current_app.url_map.iter_rules()}
    return {"b2": {
        "rol": rol_sesion(), "etiquetas_rol": config.ETIQUETAS_ROL,
        "csrf_token": token_csrf, "url_con": url_con,
        "url_salir": url_for("acceso.salir") if "acceso.salir" in reglas else None,
        "url_portada": url_for("inicio") if "inicio" in reglas else None,
    }}


@bp.app_template_filter("b2_num")
def filtro_num(valor):
    if valor is None:
        return "—"
    numero = float(valor)
    return f"{numero:.2f}".replace(".", ",").rstrip("0").rstrip(",")


@bp.app_template_filter("b2_duracion")
def filtro_duracion(valor):
    if valor is None:
        return "—"
    total_min = round(float(valor) * 60)
    horas, minutos = divmod(total_min, 60)
    return f"{horas} h {minutos:02d} min" if minutos else f"{horas} h"


@bp.app_template_filter("b2_fecha_hora")
def filtro_fecha(valor):
    return valor.strftime("%d/%m/%Y %H:%M") if valor else "—"


@bp.before_request
def proteger_formularios():
    token_csrf()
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


@bp.errorhandler(401)
def error_401(exc):
    return render_template("bloque2/error.html",
                           mensaje=getattr(exc, "description", "Debe iniciar sesión."),
                           tipo="permiso"), 401


@bp.errorhandler(403)
def error_403(exc):
    return render_template("bloque2/error.html",
                           mensaje=getattr(exc, "description", "Acceso no permitido."),
                           tipo="permiso"), 403


@bp.errorhandler(400)
def error_400(exc):
    return render_template("bloque2/error.html",
                           mensaje=getattr(exc, "description", "Solicitud no válida."),
                           tipo="error"), 400


@bp.route("/")
def inicio():
    return redirect(url_for("bloque2.rutas"))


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
        "bloque2/f02_rutas.html", filas=filas, total=total, pagina=pagina,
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


@bp.route("/reporte/rc-02")
def reporte_rc02():
    rol = rol_actual()
    filtros, orden, direccion = _leer()
    tamano = _entero(request.args.get("tamano"), config.PAGINA_POR_DEFECTO)
    if tamano not in config.TAMANOS_PAGINA:
        tamano = config.PAGINA_POR_DEFECTO
    pagina = _entero(request.args.get("pagina"), 1)
    filas, total, pagina = q.listar(
        rol, filtros, orden, direccion, pagina, tamano)
    paginas = max(1, -(-total // tamano))
    k = tuple((request.args.get(c) or "").strip() for c in ("e", "m", "r"))
    seleccion = q.obtener_ruta(rol, k) if all(k) else None
    if seleccion is None and filas:
        k = (
            filas[0]["nombre_estado"],
            filas[0]["nombre_municipio"],
            filas[0]["nombre_ruta"],
        )
        seleccion = q.obtener_ruta(rol, k)
    composicion, guias, recorridos = [], [], []
    if seleccion:
        k = (
            seleccion["nombre_estado"],
            seleccion["nombre_municipio"],
            seleccion["nombre_ruta"],
        )
        composicion = q.composicion(rol, k)
        guias = q.guias(rol, k)
        recorridos = q.recorridos(rol, k)
    return render_template(
        "bloque2/f02_reporte_rc02.html", filas=filas, total=total,
        pagina=pagina, paginas=paginas, ventana=_ventana(pagina, paginas),
        tamano=tamano, orden=orden, direccion=direccion, filtros=filtros,
        desde=(pagina - 1) * tamano + 1 if total else 0,
        hasta=min(pagina * tamano, total),
        tamanos=config.TAMANOS_PAGINA,
        estados=q.estados(rol), municipios=q.municipios(rol),
        categorias=q.categorias(rol), seleccion=seleccion, k=k,
        composicion=composicion, guias=guias, recorridos=recorridos,
    )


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
        "bloque2/f02_ficha.html", ruta=ruta, k=k,
        categorias=q.categorias_ruta(rol_actual(), k),
        todas_categorias=q.categorias(rol_actual()),
        composicion=q.composicion(rol_actual(), k),
        vias=q.vias(rol_actual(), k),
        guias=q.guias(rol_actual(), k),
        guias_disponibles=q.guias_disponibles(rol_actual()),
        recorridos=q.recorridos(rol_actual(), k))


def _decimal(form, campo):
    valor = (form.get(campo) or "").strip().replace(",", ".")
    if not valor:
        raise ValueError(f"Indique {campo}.")
    try:
        return Decimal(valor)
    except InvalidOperation:
        raise ValueError(f"{campo} debe ser un número.")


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
        raise ValueError("Los puntos deben ser IDs numéricos separados por |.")
    if len(set(puntos)) != len(puntos):
        raise ValueError("Un punto no puede repetirse en la composición.")
    return "|".join(puntos)


def _punto(form):
    valor = _texto(form, "id_punto_de_ruta")
    if not valor.isdigit():
        raise ValueError("El ID del punto debe ser numérico.")
    return int(valor)


def _sentencia_composicion_fija(k, actuales, deseados):
    if len(deseados) < 2:
        raise ValueError("Una ruta debe conservar al menos dos puntos.")
    if len(set(deseados)) != len(deseados):
        raise ValueError("Un punto no puede repetirse en la composición.")

    ordenes = {int(punto): orden for orden, punto in enumerate(deseados, 1)}
    existentes = {
        int(fila["id_punto_de_ruta"]): int(fila["orden"])
        for fila in actuales
    }
    origen = []
    for punto, orden_actual in existentes.items():
        origen.append((
            punto, ordenes.get(punto, orden_actual),
            0 if punto in ordenes else 1,
        ))
    for punto, orden in ordenes.items():
        if punto not in existentes:
            origen.append((punto, orden, 0))

    binds = {"e": k[0], "m": k[1], "r": k[2]}
    selects = []
    for i, (punto, orden, quitar) in enumerate(origen):
        selects.append(
            f"SELECT :p{i} AS id_punto_de_ruta, :o{i} AS orden, "
            f":q{i} AS quitar FROM dual"
        )
        binds.update({f"p{i}": punto, f"o{i}": orden, f"q{i}": quitar})
    sql = f"""
MERGE INTO compone c
USING ({' UNION ALL '.join(selects)}) src
   ON (c.nombre_estado=:e AND c.nombre_municipio=:m
       AND c.nombre_ruta=:r
       AND c.id_punto_de_ruta=src.id_punto_de_ruta)
 WHEN MATCHED THEN UPDATE SET c.orden=src.orden
   DELETE WHERE src.quitar=1
 WHEN NOT MATCHED THEN INSERT
   (nombre_estado,nombre_municipio,nombre_ruta,id_punto_de_ruta,orden)
   VALUES (:e,:m,:r,src.id_punto_de_ruta,src.orden)
"""
    return sql, binds


def _guardar_composicion(rol, ruta, k, actuales, deseados):
    if len(deseados) < 2:
        raise ValueError("Una ruta debe conservar al menos dos puntos.")
    if len(set(deseados)) != len(deseados):
        raise ValueError("Un punto no puede repetirse en la composición.")
    if ruta["tipo"] == "dinamica":
        sentencia = (
            "BEGIN pkg_b2_rutas.reemplazar_composicion(:e,:m,:r,:p); END;",
            {"e": k[0], "m": k[1], "r": k[2],
             "p": "|".join(str(punto) for punto in deseados)},
        )
    else:
        sentencia = _sentencia_composicion_fija(k, actuales, deseados)
    q.db.ejecutar(rol, [sentencia])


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
            if not categorias:
                raise ValueError("Seleccione al menos una categoría.")
            if tipo not in ("fija", "dinamica"):
                raise ValueError("Tipo de ruta no válido.")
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
                sentencias.append(_sentencia_composicion_fija(
                    (estado, municipio, nombre), [],
                    [int(p) for p in puntos.split("|")]))
            else:
                if rol != "visitante":
                    raise ValueError("Solo el visitante puede crear rutas dinámicas.")
                documento = _texto(request.form, "tipo_documento")
                numero = _texto(request.form, "numero_documento")
                sentencias = [(
                    "BEGIN pkg_b2_rutas.crear_ruta_dinamica("
                    ":e,:m,:r,:d,:h,:dif,:td,:nd,:p); END;",
                    {"e": estado, "m": municipio, "r": nombre, "d": duracion,
                     "h": horario, "dif": dificultad, "td": documento,
                     "nd": numero, "p": puntos})]
                for categoria in categorias:
                    sentencias.append((
                        "BEGIN pkg_b2_rutas.agregar_categoria(:e,:m,:r,:c); END;",
                        {"e": estado, "m": municipio, "r": nombre, "c": categoria},
                    ))
            q.db.ejecutar(rol, sentencias)
            flash(f"Ruta «{nombre}» creada correctamente.", "ok")
            return redirect(url_for("bloque2.ficha", e=estado, m=municipio, r=nombre))
        except ValueError as exc:
            flash(str(exc), "regla")
        except oracledb.Error as exc:
            texto, categoria = mensaje_amigable(exc)
            flash(texto, categoria)
    return render_template(
        "bloque2/f02_nueva.html", tipo=tipo, v=request.form,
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
        ruta = q.obtener_ruta(rol, k)
        if ruta is None:
            raise ValueError("La ruta ya no existe.")
        if nombre == "editar":
            if rol != ("visitante" if ruta["tipo"] == "dinamica" else "ente"):
                raise ValueError("No tiene permiso para editar esta ruta.")
            duracion = _decimal(request.form, "duracion")
            horario = _texto(request.form, "horario")
            dificultad = _texto(request.form, "dificultad")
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
            if rol != ("visitante" if ruta["tipo"] == "dinamica" else "ente"):
                raise ValueError("No tiene permiso para gestionar esta composición.")
            puntos = [int(p) for p in _puntos(request.form).split("|")]
            _guardar_composicion(rol, ruta, k, q.composicion(rol, k), puntos)
            flash("Composición de la ruta actualizada.", "ok")
        elif nombre in ("composicion-agregar", "composicion-quitar",
                        "composicion-reordenar"):
            if rol != ("visitante" if ruta["tipo"] == "dinamica" else "ente"):
                raise ValueError("No tiene permiso para gestionar esta composición.")
            actuales = q.composicion(rol, k)
            puntos = [int(fila["id_punto_de_ruta"]) for fila in actuales]
            punto = _punto(request.form)
            if nombre == "composicion-agregar":
                if punto in puntos:
                    raise ValueError("Ese punto ya forma parte de la ruta.")
                orden = _entero(request.form.get("orden"), len(puntos) + 1)
                if not 1 <= orden <= len(puntos) + 1:
                    raise ValueError("El orden debe estar dentro de la composición.")
                puntos.insert(orden - 1, punto)
                mensaje = "Punto agregado a la composición."
            elif nombre == "composicion-quitar":
                if punto not in puntos:
                    raise ValueError("Ese punto no forma parte de la ruta.")
                puntos.remove(punto)
                mensaje = "Punto retirado de la composición."
            else:
                if punto not in puntos:
                    raise ValueError("Ese punto no forma parte de la ruta.")
                orden = _entero(request.form.get("orden"), 0)
                if not 1 <= orden <= len(puntos):
                    raise ValueError("El orden debe estar dentro de la composición.")
                puntos.remove(punto)
                puntos.insert(orden - 1, punto)
                mensaje = "Orden de la composición actualizado."
            _guardar_composicion(rol, ruta, k, actuales, puntos)
            flash(mensaje, "ok")
        elif nombre == "categoria-agregar":
            if rol != ("visitante" if ruta["tipo"] == "dinamica" else "ente"):
                raise ValueError("No tiene permiso para gestionar categorías en esta ruta.")
            categoria = _texto(request.form, "categoria")
            if ruta["tipo"] == "dinamica":
                sql = "BEGIN pkg_b2_rutas.agregar_categoria(:e,:m,:r,:c); END;"
            else:
                sql = ("INSERT INTO tematiza "
                       "(nombre_estado,nombre_municipio,nombre_ruta,nombre_categoria)"
                       " VALUES (:e,:m,:r,:c)")
            q.db.ejecutar(rol, [(sql, {"e": k[0], "m": k[1], "r": k[2], "c": categoria})])
            flash("Categoría agregada.", "ok")
        elif nombre == "categoria-quitar":
            if rol != ("visitante" if ruta["tipo"] == "dinamica" else "ente"):
                raise ValueError("No tiene permiso para gestionar categorías en esta ruta.")
            categoria = _texto(request.form, "categoria")
            if ruta["tipo"] == "dinamica":
                sql = "BEGIN pkg_b2_rutas.quitar_categoria(:e,:m,:r,:c); END;"
            else:
                sql = ("DELETE FROM tematiza WHERE nombre_estado=:e "
                       "AND nombre_municipio=:m AND nombre_ruta=:r "
                       "AND nombre_categoria=:c")
            afectadas = q.db.ejecutar(
                rol, [(sql, {"e": k[0], "m": k[1], "r": k[2], "c": categoria})])
            if ruta["tipo"] == "fija" and nombre == "categoria-quitar" and not afectadas[0]:
                raise ValueError("La categoría ya no está asociada a esta ruta.")
            flash("Categoría retirada.", "ok")
        elif nombre in ("guia-agregar", "guia-quitar"):
            if rol != ("visitante" if ruta["tipo"] == "dinamica" else "ente"):
                raise ValueError("No tiene permiso para gestionar guías en esta ruta.")
            if request.form.get("guia"):
                partes = _texto(request.form, "guia").split("|", 1)
                if len(partes) != 2 or not all(partes):
                    raise ValueError("Seleccione un guía válido.")
                codigo, rtn = partes
            else:
                codigo = _texto(request.form, "codigo_licencia")
                rtn = _texto(request.form, "rtn")
            if ruta["tipo"] == "dinamica":
                procedimiento = (
                    "agregar_guia" if nombre == "guia-agregar" else "retirar_guia")
                sql = (
                    f"BEGIN pkg_b2_rutas.{procedimiento}(:e,:m,:r,:codigo,:rtn); END;")
            elif nombre == "guia-agregar":
                sql = (
                    "INSERT INTO acompana "
                    "(nombre_estado,nombre_municipio,nombre_ruta,codigo_licencia,rtn) "
                    "VALUES (:e,:m,:r,:codigo,:rtn)")
            else:
                sql = (
                    "DELETE FROM acompana WHERE nombre_estado=:e "
                    "AND nombre_municipio=:m AND nombre_ruta=:r "
                    "AND codigo_licencia=:codigo AND rtn=:rtn")
            afectadas = q.db.ejecutar(rol, [(
                sql, {"e": k[0], "m": k[1], "r": k[2],
                      "codigo": codigo, "rtn": rtn})])
            if (ruta["tipo"] == "fija" and nombre == "guia-quitar"
                    and not afectadas[0]):
                raise ValueError("Ese guía ya no está adscrito a esta ruta.")
            flash("Adscripción de guía actualizada.", "ok")
        elif nombre == "eliminar":
            if rol != "visitante" or ruta["tipo"] != "dinamica":
                raise ValueError("Solo el visitante puede eliminar rutas dinámicas.")
            q.db.ejecutar(rol, [(
                "BEGIN pkg_b2_rutas.eliminar_ruta_dinamica(:e,:m,:r); END;",
                {"e": k[0], "m": k[1], "r": k[2]})])
            flash("Ruta dinámica eliminada.", "ok")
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
