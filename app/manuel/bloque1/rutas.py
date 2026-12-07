"""
Rutas web del módulo F-01 «Ficha integral de hitos» (Bloque 1).

  GET  /hitos                    listado con búsqueda avanzada, orden dinámico y paginación
  GET  /hitos.csv                el mismo listado, completo, para Excel
  GET  /hito?e=&m=&p=&h=         ficha integral del hito (reporte RC-01)
  GET/POST /hito/nuevo           registrar un hito (solo institución; usa PKG_HITO)
  POST /hito/accion/<nombre>     modificar o eliminar (solo institución)
  GET  /ra/cercanos              F-05 · anclajes de RA cuyo radio alcanza una posición (reporte RC-05, mockup M-05)
  GET  /ra/cercanos.json         los mismos resultados en JSON, para el visor de RA del teléfono
  GET/POST /ra/nuevo             CRUD-05 · nuevo anclaje (solo institución)
  GET/POST /ra/editar            CRUD-05 · editar anclaje (solo institución)
  POST /ra/eliminar              CRUD-05 · eliminar anclaje (solo institución)
  GET  /observatorio             F-08 · observatorio territorial (reporte RC-08, mockup M-08)
  GET  /observatorio/territorio  CRUD-08 · estados, municipios y parroquias (solo administrador)
  GET  /observatorio/categorias  CRUD-08 · categorías (solo administrador)
  POST /observatorio/catalogo/<crear|renombrar|eliminar>   CRUD-08 (solo administrador)
  GET  /evaluaciones             F-04 · evaluaciones de una ruta (reporte RC-04, mockup M-04)
  POST /evaluaciones/publicar    CRUD-04 · publicar una evaluación (solo visitante; no se edita ni se elimina)
  GET  /evaluaciones/mias        F-04 · «mis evaluaciones» del visitante autenticado (identidad = sesión)
  GET  /auditoria                reglas de negocio que la base detecta rotas (institución, ente y administrador)

El actor (rol) sale únicamente de la sesión autenticada (id_cuenta y rol, escritos por el inicio de
sesión de la aplicación integrada). Sin sesión, toda ruta responde 401. No hay selector de rol.
"""
import csv
import io
from decimal import Decimal

import oracledb
from flask import (Response, abort, current_app, flash, jsonify, redirect, render_template, request,
                   session, url_for)

import config
from . import bp
from . import consultas as q
from . import formularios as fm
from . import geografia
from .errores import es_objeto_no_disponible, mensaje_amigable
from .seguridad import documento_sesion, rol_actual, rol_sesion, requiere_rol, token_csrf, verificar_csrf

ESTADOS_OPERATIVOS = ("disponible", "en restauración", "clausurado temporalmente",
                      "cerrado permanentemente")
FILTROS = ("q", "estado", "categoria", "estado_op", "acceso", "proximos")


# ---------------------------------------------------------------- plantillas

@bp.context_processor            # solo para las plantillas de este módulo (no pisa a otros)
def contexto():
    def url_con(**cambios):
        args = request.args.to_dict()
        for clave, valor in cambios.items():
            if valor is None or valor == "":
                args.pop(clave, None)
            else:
                args[clave] = valor
        return url_for(request.endpoint, **args)

    # Cierre de sesión y portada: existen en la aplicación integrada (blueprint «acceso» y raíz); en el modo
    # independiente del módulo no, y entonces la barra simplemente no muestra esos enlaces.
    reglas = {r.endpoint for r in current_app.url_map.iter_rules()}
    return dict(
        url_salir=url_for("acceso.salir") if "acceso.salir" in reglas else None,
        url_portada=url_for("inicio") if "inicio" in reglas else None,
        rol=rol_sesion(),                # None sin sesión: la página de error 401 también debe poder dibujarse
        etiquetas_rol=config.ETIQUETAS_ROL,
        csrf_token=token_csrf,
        url_con=url_con,
        estados_operativos=ESTADOS_OPERATIVOS,
    )


@bp.app_template_filter("b1_fecha")
def filtro_fecha(valor):
    return valor.strftime("%d/%m/%Y") if valor else "—"


@bp.app_template_filter("b1_coord")
def filtro_coord(valor):
    return f"{float(valor):.6f}" if valor is not None else "—"


@bp.app_template_filter("b1_num")
def filtro_num(valor):
    if valor is None:
        return "—"
    valor = float(valor)
    texto = f"{valor:.0f}" if valor == int(valor) else f"{valor:.2f}".rstrip("0").rstrip(".")
    return texto.replace(".", ",")      # coma decimal, como se escribe en español


@bp.app_template_filter("b1_clave_num")
def filtro_clave_num(valor):
    """Número tal como se envía en un campo oculto para identificar una fila (sin notación científica)."""
    return format(Decimal(repr(float(valor))), "f")


@bp.before_request
def proteger_formularios():
    if request.method == "POST":
        verificar_csrf()


@bp.errorhandler(oracledb.Error)
def error_oracle(exc):
    texto, tipo = mensaje_amigable(exc)
    return render_template("bloque1/error.html", titulo="No se pudo completar la consulta",
                           mensaje=texto, tipo=tipo), (503 if tipo == "conexion" else 500)


@bp.errorhandler(404)
def error_404(_exc):
    return render_template("bloque1/error.html", titulo="No encontrado",
                           mensaje="El hito o la página solicitada no existe.", tipo="error"), 404


@bp.errorhandler(401)
def error_401(exc):
    return render_template("bloque1/error.html", titulo="Inicio de sesión requerido",
                           mensaje=getattr(exc, "description", "Debe iniciar sesión."), tipo="permiso"), 401


@bp.errorhandler(403)
def error_403(exc):
    return render_template("bloque1/error.html", titulo="Acceso no permitido",
                           mensaje=getattr(exc, "description", "Acceso no permitido."), tipo="permiso"), 403


@bp.errorhandler(400)
def error_400(exc):
    return render_template("bloque1/error.html", titulo="Solicitud no válida",
                           mensaje=getattr(exc, "description", "Solicitud no válida."),
                           tipo="error"), 400


# ---------------------------------------------------------------- inicio y actor

@bp.route("/")
def inicio():
    return redirect(url_for("bloque1.hitos"))

# ---------------------------------------------------------------- listado

def _leer_listado():
    filtros = {c: (request.args.get(c) or "").strip() for c in FILTROS}
    orden = request.args.get("orden", q.ORDEN_POR_DEFECTO)
    if orden not in q.ORDEN:
        orden = q.ORDEN_POR_DEFECTO
    direccion = "desc" if request.args.get("dir") == "desc" else "asc"
    return filtros, orden, direccion


def _entero(valor, defecto):
    try:
        return int(valor)
    except (TypeError, ValueError):
        return defecto


def _ventana(pagina, paginas, ancho=2):
    """Números de página a mostrar: 1 … 4 5 [6] 7 8 … 20 (None = puntos suspensivos)."""
    visibles = {1, paginas} | set(range(pagina - ancho, pagina + ancho + 1))
    resultado, previo = [], 0
    for n in sorted(v for v in visibles if 1 <= v <= paginas):
        if n - previo > 1:
            resultado.append(None)
        resultado.append(n)
        previo = n
    return resultado


@bp.route("/hitos")
def hitos():
    rol = rol_actual()
    filtros, orden, direccion = _leer_listado()
    tamano = _entero(request.args.get("tamano"), config.PAGINA_POR_DEFECTO)
    if tamano not in config.TAMANOS_PAGINA:
        tamano = config.PAGINA_POR_DEFECTO
    pagina = _entero(request.args.get("pagina"), 1)

    filas, total, pagina = q.listar_hitos(rol, filtros, orden, direccion, pagina, tamano)
    paginas = max(1, -(-total // tamano))
    return render_template(
        "bloque1/hitos.html", filas=filas, total=total, pagina=pagina, paginas=paginas,
        ventana=_ventana(pagina, paginas), tamano=tamano, tamanos=config.TAMANOS_PAGINA,
        orden=orden, direccion=direccion, filtros=filtros,
        desde=(pagina - 1) * tamano + 1 if total else 0, hasta=min(pagina * tamano, total),
        estados=q.estados(rol), categorias=q.categorias(rol),
        hay_filtros=any(filtros.values()))


@bp.route("/hitos.csv")
def hitos_csv():
    filtros, orden, direccion = _leer_listado()
    filas = q.listar_hitos_todos(rol_actual(), filtros, orden, direccion)
    salida = io.StringIO()
    escritor = csv.writer(salida, delimiter=";")
    escritor.writerow(["Hito", "Estado", "Municipio", "Parroquia", "Categorías", "Acceso",
                       "Estado operativo", "Eventos", "Calificación promedio"])
    for f in filas:
        escritor.writerow([f["nombre_hito"], f["nombre_estado"], f["nombre_municipio"],
                           f["nombre_parroquia"], f["categorias"] or "",
                           "Libre acceso" if f["libre_acceso"] == 1 else "Con horario",
                           f["estado_operativo"], f["n_eventos"],
                           "" if f["calificacion"] is None else str(f["calificacion"]).replace(".", ",")])
    # BOM UTF-8 para que Excel muestre bien las tildes.
    return Response("﻿" + salida.getvalue(), mimetype="text/csv",
                    headers={"Content-Disposition": "attachment; filename=hitos_rutasvenezuela.csv"})


# ---------------------------------------------------------------- ficha (RC-01)

@bp.route("/hito")
def ficha():
    rol = rol_actual()
    try:
        k = fm.clave_hito(request.args)
    except ValueError:
        abort(404)
    hito = q.obtener_hito(rol, k)
    if hito is None:
        abort(404)

    try:
        rutas = q.rutas_del_hito(rol, k)
    except oracledb.Error as exc:
        if not es_objeto_no_disponible(exc):
            raise
        rutas = None          # las tablas del Bloque 2 aún no existen o no están autorizadas

    return render_template(
        "bloque1/ficha.html", hito=hito, k=k,
        aviso_geo=geografia.advertencia(hito["latitud"], hito["longitud"], guardado=False),
        horarios=q.horarios(rol, k), categorias_hito=q.categorias_del_hito(rol, k),
        custodia=q.custodia(rol, k) if rol in ("institucion", "ente") else None,
        eventos=q.eventos(rol, k), anclajes=q.anclajes(rol, k),
        evaluaciones=q.resumen_evaluaciones(rol, hito["id_objeto_evaluable"]),
        rutas=rutas,
        todas_categorias=q.categorias(rol) if rol == "institucion" else [])


# ---------------------------------------------------------------- registrar (CRUD-01)

def _leer_alta(form):
    k = (fm.texto(form, "e", "el estado"), fm.texto(form, "m", "el municipio"),
         fm.texto(form, "p", "la parroquia"), fm.texto(form, "h", "el nombre del hito"))
    libre = form.get("libre_acceso")
    if libre not in ("0", "1"):
        raise ValueError("Indique si el hito es de libre acceso o si tiene horario.")
    return (k,
            fm.decimal(form, "latitud", "la latitud"),
            fm.decimal(form, "longitud", "la longitud"),
            fm.decimal(form, "elevacion", "la elevación"),
            fm.texto(form, "estado_operativo", "el estado operativo"),
            int(libre),
            "|".join(form.getlist("categorias")),
            fm.horarios_desde_form(form))


@bp.route("/hito/nuevo", methods=["GET", "POST"])
@requiere_rol("institucion")
def nuevo():
    rol = rol_actual()
    if request.method == "POST":
        try:
            datos = _leer_alta(request.form)
            q.registrar_hito(rol, *datos)
            flash(f"Hito «{datos[0][3]}» registrado correctamente.", "ok")
            aviso = geografia.advertencia(datos[1], datos[2])
            if aviso:
                flash(aviso, "advertencia")
            return redirect(url_for("bloque1.ficha", e=datos[0][0], m=datos[0][1],
                                    p=datos[0][2], h=datos[0][3]))
        except ValueError as exc:
            flash(str(exc), "regla")
        except oracledb.Error as exc:
            texto, tipo = mensaje_amigable(exc)
            flash(texto, tipo)
    return render_template("bloque1/nuevo.html", estados=q.estados(rol),
                           categorias=q.categorias(rol), v=request.form,
                           seleccionadas=set(request.form.getlist("categorias")))


# ---------------------------------------------------------------- acciones de gestión

def _a_estado(rol, k, f):
    eo = fm.texto(f, "estado_operativo", "el estado operativo")
    if q.cambiar_estado_operativo(rol, k, eo)[0] == 0:
        raise ValueError("El hito ya no existe.")
    return f"Estado operativo actualizado a «{eo}»."


def _a_coordenadas(rol, k, f):
    lat = fm.decimal(f, "latitud", "la latitud")
    lon = fm.decimal(f, "longitud", "la longitud")
    elev = fm.decimal(f, "elevacion", "la elevación")
    if q.cambiar_coordenadas(rol, k, lat, lon, elev)[0] == 0:
        raise ValueError("El hito ya no existe.")
    aviso = geografia.advertencia(lat, lon)
    if aviso:
        flash(aviso, "advertencia")
    return "Coordenadas y elevación actualizadas."


def _a_acceso(rol, k, f):
    libre = f.get("libre_acceso")
    if libre not in ("0", "1"):
        raise ValueError("Indique el tipo de acceso.")
    q.cambiar_acceso(rol, k, int(libre), fm.horarios_desde_form(f))
    return "Tipo de acceso actualizado." if libre == "0" else \
        "El hito ahora es de libre acceso (sus horarios fueron eliminados)."


def _a_horario_agregar(rol, k, f):
    ap = fm.texto(f, "apertura", "la hora de apertura")
    ci = fm.texto(f, "cierre", "la hora de cierre")
    q.agregar_horario(rol, k, ap, ci)
    return f"Horario {ap}–{ci} agregado."


def _a_horario_quitar(rol, k, f):
    ap, ci = fm.texto(f, "apertura", "la apertura"), fm.texto(f, "cierre", "el cierre")
    q.quitar_horario(rol, k, ap, ci)
    return f"Horario {ap}–{ci} eliminado."


def _a_categoria_agregar(rol, k, f):
    cat = fm.texto(f, "categoria_nueva", "la categoría")
    q.agregar_categoria(rol, k, cat)
    return f"Categoría «{cat}» agregada."


def _a_categoria_quitar(rol, k, f):
    cat = fm.texto(f, "categoria", "la categoría")
    q.quitar_categoria(rol, k, cat)
    return f"Categoría «{cat}» retirada."


def _a_evento_crear(rol, k, f):
    nombre = fm.texto(f, "nombre_evento", "el nombre del evento")
    q.crear_evento(rol, k, nombre, fm.fecha(f, "fecha_inicio", "la fecha de inicio"),
                   fm.fecha(f, "fecha_fin", "la fecha de fin"))
    return f"Evento «{nombre}» creado."


def _a_evento_eliminar(rol, k, f):
    nombre = fm.texto(f, "nombre_evento", "el evento")
    q.eliminar_evento(rol, k, nombre, fm.fecha(f, "fecha_inicio", "la fecha de inicio del evento"))
    return f"Evento «{nombre}» eliminado."


def _a_eliminar(rol, k, f):
    q.eliminar_hito(rol, k)
    return f"Hito «{k[3]}» eliminado junto con sus categorías, horarios, eventos, anclajes y custodias."


ACCIONES = {
    "estado": _a_estado, "coordenadas": _a_coordenadas, "acceso": _a_acceso,
    "horario-agregar": _a_horario_agregar, "horario-quitar": _a_horario_quitar,
    "categoria-agregar": _a_categoria_agregar, "categoria-quitar": _a_categoria_quitar,
    "evento-crear": _a_evento_crear, "evento-eliminar": _a_evento_eliminar,
    "eliminar": _a_eliminar,
}


@bp.route("/hito/accion/<nombre>", methods=["POST"])
@requiere_rol("institucion")
def accion(nombre):
    if nombre not in ACCIONES:
        abort(404)
    try:
        k = fm.clave_hito(request.form)
    except ValueError:
        abort(404)
    exito = False
    try:
        flash(ACCIONES[nombre](rol_actual(), k, request.form), "ok")
        exito = True
    except ValueError as exc:
        flash(str(exc), "regla")
    except oracledb.Error as exc:
        texto, tipo = mensaje_amigable(exc)
        flash(texto, tipo)
    if nombre == "eliminar" and exito:
        return redirect(url_for("bloque1.hitos"))
    return redirect(url_for("bloque1.ficha", e=k[0], m=k[1], p=k[2], h=k[3]))


# ---------------------------------------------------------------- F-05 · realidad aumentada (M-05)

def _leer_origen(args):
    """
    Lee y valida la posición de origen (latitud, longitud y elevación).
    Devuelve (origen, mensaje_de_error). Sin parámetros no hay consulta: (None, None).
    """
    if not any((args.get(c) or "").strip() for c in ("lat", "lon", "elev")):
        return None, None
    try:
        lat = fm.decimal(args, "lat", "la latitud")
        lon = fm.decimal(args, "lon", "la longitud")
        elev = fm.decimal(args, "elev", "la elevación")
    except ValueError as exc:
        return None, str(exc)
    if not (-90 <= lat <= 90):
        return None, "La latitud debe estar entre -90 y 90 grados."
    if not (-180 <= lon <= 180):
        return None, "La longitud debe estar entre -180 y 180 grados."
    if not (-500 <= elev <= 9000):
        return None, "La elevación debe estar entre -500 y 9000 metros sobre el nivel del mar."
    return dict(lat=float(lat), lon=float(lon), elev=float(elev)), None


@bp.route("/ra")
def ra_inicio():
    return redirect(url_for("bloque1.realidad_aumentada", **request.args.to_dict()))


@bp.route("/ra/cercanos")
def realidad_aumentada():
    rol = rol_actual()
    origen, error = _leer_origen(request.args)
    orden = request.args.get("orden", q.ORDEN_RA_POR_DEFECTO)
    if orden not in q.ORDEN_RA:
        orden = q.ORDEN_RA_POR_DEFECTO
    direccion = "desc" if request.args.get("dir") == "desc" else "asc"
    tamano = _entero(request.args.get("tamano"), config.PAGINA_POR_DEFECTO)
    if tamano not in config.TAMANOS_PAGINA:
        tamano = config.PAGINA_POR_DEFECTO
    pagina = _entero(request.args.get("pagina"), 1)

    filas, total, aviso_geo = [], 0, None
    if origen:
        filas, total, pagina = q.ra_cercanos(rol, origen, orden, direccion, pagina, tamano)
        aviso_geo = geografia.advertencia(origen["lat"], origen["lon"], guardado=False)
        if aviso_geo:
            aviso_geo = aviso_geo.replace(" Verifique que no sea un error de digitación.",
                                          " Verifique que la posición de origen sea correcta.")
    paginas = max(1, -(-total // tamano))
    return render_template(
        "bloque1/ra.html", filas=filas, total=total, pagina=pagina, paginas=paginas,
        ventana=_ventana(pagina, paginas), tamano=tamano, orden=orden, direccion=direccion,
        error=error, consultado=bool(origen), origen=request.args, aviso_geo=aviso_geo,
        desde=(pagina - 1) * tamano + 1 if total else 0, hasta=min(pagina * tamano, total))


@bp.route("/ra/cercanos.json")
def realidad_aumentada_json():
    origen, error = _leer_origen(request.args)
    if origen is None:
        return jsonify(error=error or "Indique lat, lon y elev."), 400
    filas = q.ra_cercanos_todos(rol_actual(), origen)
    return jsonify(origen=origen, resultados=[dict(
        hito=f["nombre_hito"], estado=f["nombre_estado"], municipio=f["nombre_municipio"],
        parroquia=f["nombre_parroquia"], distancia_m=float(f["distancia"]),
        recurso_3d=f["identificador_recurso_3d"], escala=float(f["escala"]),
        radio_activacion_m=float(f["radio_activacion_m"]),
        anclaje=dict(lat=float(f["latitud"]), lon=float(f["longitud"]),
                     altitud_sobre_suelo_m=float(f["altitud_sobre_suelo"]), azimut=float(f["azimut"]),
                     inclinacion=float(f["inclinacion"]), rotacion=float(f["rotacion"])),
        ficha=url_for("bloque1.ficha", e=f["nombre_estado"], m=f["nombre_municipio"],
                      p=f["nombre_parroquia"], h=f["nombre_hito"]),
    ) for f in filas])


# ---------------------------------------------------------------- CRUD-05 · anclajes de RA

SEPARADOR_HITO = "~~"


def _destino_seguro(valor, por_defecto):
    return valor if valor.startswith("/") and not valor.startswith("//") else por_defecto


def _leer_anclaje(f):
    return dict(
        latitud=fm.decimal(f, "latitud", "la latitud del anclaje"),
        longitud=fm.decimal(f, "longitud", "la longitud del anclaje"),
        altitud_sobre_suelo=fm.decimal(f, "altitud_sobre_suelo", "la altitud sobre el suelo"),
        azimut=fm.decimal(f, "azimut", "el azimut"),
        inclinacion=fm.decimal(f, "inclinacion", "la inclinación"),
        rotacion=fm.decimal(f, "rotacion", "la rotación"),
        identificador_recurso_3d=fm.texto(f, "identificador_recurso_3d", "el identificador del recurso 3D"),
        radio_activacion_m=fm.decimal(f, "radio_activacion_m", "el radio de activación"),
        escala=fm.decimal(f, "escala", "la escala"))


def _clave_anterior(valores):
    return tuple(fm.decimal(valores, c, "la clave del anclaje") for c in ("lat", "lon", "alt"))


@bp.route("/ra/nuevo", methods=["GET", "POST"])
@requiere_rol("institucion")
def anclaje_nuevo():
    rol = rol_actual()
    fuente = request.form if request.method == "POST" else request.args
    destino = _destino_seguro(fuente.get("next", ""), url_for("bloque1.realidad_aumentada"))
    if request.method == "POST":
        try:
            partes = (request.form.get("hito") or "").split(SEPARADOR_HITO)
            if len(partes) != 4 or not all(partes):
                raise ValueError("Seleccione el hito al que se ancla el recurso.")
            k, datos = tuple(partes), _leer_anclaje(request.form)
            q.crear_anclaje(rol, k, datos)
            flash(f"Anclaje de «{k[3]}» creado correctamente.", "ok")
            aviso = geografia.advertencia(datos["latitud"], datos["longitud"])
            if aviso:
                flash(aviso, "advertencia")
            return redirect(destino)
        except ValueError as exc:
            flash(str(exc), "regla")
        except oracledb.Error as exc:
            texto, tipo = mensaje_amigable(exc)
            flash(texto, tipo)
    previo = request.form.get("hito") or SEPARADOR_HITO.join(
        (request.args.get(c) or "") for c in ("e", "m", "p", "h"))
    return render_template("bloque1/anclaje_form.html", modo="nuevo", hitos=q.hitos_para_seleccion(rol),
                           v=request.form if request.method == "POST" else {}, hito_sel=previo,
                           separador=SEPARADOR_HITO, destino=destino)


@bp.route("/ra/editar", methods=["GET", "POST"])
@requiere_rol("institucion")
def anclaje_editar():
    rol = rol_actual()
    fuente = request.form if request.method == "POST" else request.args
    try:
        k = fm.clave_hito(fuente)
        anterior = _clave_anterior(fuente)
    except ValueError:
        abort(404)
    destino = _destino_seguro(fuente.get("next", ""), url_for("bloque1.ficha", e=k[0], m=k[1], p=k[2], h=k[3]))
    if request.method == "POST":
        try:
            datos = _leer_anclaje(request.form)
            if q.actualizar_anclaje(rol, k, anterior, datos)[0] == 0:
                raise ValueError("El anclaje ya no existe (pudo ser modificado o eliminado por otro usuario).")
            flash("Anclaje actualizado correctamente.", "ok")
            aviso = geografia.advertencia(datos["latitud"], datos["longitud"])
            if aviso:
                flash(aviso, "advertencia")
            return redirect(destino)
        except ValueError as exc:
            flash(str(exc), "regla")
        except oracledb.Error as exc:
            texto, tipo = mensaje_amigable(exc)
            flash(texto, tipo)
        valores = request.form
    else:
        actual = q.obtener_anclaje(rol, k, *anterior)
        if actual is None:
            abort(404)
        valores = {c: (filtro_clave_num(v) if not isinstance(v, str) else v) for c, v in actual.items()}
    return render_template("bloque1/anclaje_form.html", modo="editar", k=k, anterior=anterior, v=valores,
                           destino=destino)


@bp.route("/ra/eliminar", methods=["POST"])
@requiere_rol("institucion")
def anclaje_eliminar():
    try:
        k = fm.clave_hito(request.form)
        clave = _clave_anterior(request.form)
    except ValueError:
        abort(404)
    destino = _destino_seguro(request.form.get("next", ""), url_for("bloque1.ficha", e=k[0], m=k[1], p=k[2], h=k[3]))
    try:
        if q.eliminar_anclaje(rol_actual(), k, *clave)[0] == 0:
            raise ValueError("El anclaje ya no existe.")
        flash(f"Anclaje de «{k[3]}» eliminado.", "ok")
    except ValueError as exc:
        flash(str(exc), "regla")
    except oracledb.Error as exc:
        texto, tipo = mensaje_amigable(exc)
        flash(texto, tipo)
    return redirect(destino)


# ---------------------------------------------------------------- F-08 · observatorio territorial

PARAMETROS_OBS = ("estado", "municipio", "parroquia", "categoria")

# (artículo + nombre del nivel) para los mensajes de confirmación
NOMBRE_NIVEL = {"estado": "el estado", "municipio": "el municipio", "parroquia": "la parroquia",
                "categoria": "la categoría"}
DEL_NIVEL = {"estado": "del estado", "municipio": "del municipio", "parroquia": "de la parroquia",
             "categoria": "de la categoría"}
ETIQUETA_CAMPO = {"estado": "el nombre del estado", "municipio": "el nombre del municipio",
                  "parroquia": "el nombre de la parroquia", "categoria": "el nombre de la categoría"}


@bp.route("/observatorio")
@requiere_rol("administrador", "institucion", "ente")
def observatorio():
    """RC-08 / M-08: oferta turística frente al estado de la infraestructura de un territorio."""
    rol = rol_actual()
    f = {c: (request.args.get(c) or "").strip() for c in PARAMETROS_OBS}
    estados = q.estados(rol)
    municipios = parroquias = []
    datos = None

    # Cada nivel solo es válido si existe en el catálogo y su nivel superior está elegido.
    if f["estado"] and f["estado"] not in estados:
        flash("El estado indicado no existe.", "regla")
        f["estado"] = f["municipio"] = f["parroquia"] = ""
    if f["estado"]:
        municipios = q.municipios(rol, f["estado"])
        if f["municipio"] and f["municipio"] not in municipios:
            flash("El municipio indicado no pertenece a ese estado.", "regla")
            f["municipio"] = f["parroquia"] = ""
    else:
        f["municipio"] = f["parroquia"] = ""
    if f["municipio"]:
        parroquias = q.parroquias(rol, f["estado"], f["municipio"])
        if f["parroquia"] and f["parroquia"] not in parroquias:
            flash("La parroquia indicada no pertenece a ese municipio.", "regla")
            f["parroquia"] = ""
    else:
        f["parroquia"] = ""
    categorias = q.categorias(rol)
    if f["categoria"] and f["categoria"] not in categorias:
        flash("La categoría indicada no existe.", "regla")
        f["categoria"] = ""

    if f["estado"]:
        datos = q.observatorio(rol, f)
    territorio = " › ".join(x for x in (f["estado"], f["municipio"], f["parroquia"]) if x)
    return render_template("bloque1/observatorio.html", f=f, datos=datos, territorio=territorio,
                           estados=estados, municipios=municipios, parroquias=parroquias,
                           categorias=categorias, severidades=q.SEVERIDADES)


def _leer_catalogo(f):
    """Nivel y claves del registro que llegan por formulario (el nivel se valida contra el diccionario)."""
    nivel = (f.get("nivel") or "").strip()
    if nivel not in q.CATALOGO:
        abort(400, description="Tipo de registro no válido.")
    cols = q.CATALOGO[nivel]["cols"]
    padres = tuple((f.get(f"p{i}") or "").strip() for i in range(len(cols) - 1))
    if not all(padres):
        raise ValueError("Falta indicar el registro superior (estado o municipio).")
    return nivel, padres


@bp.route("/observatorio/catalogo/<accion>", methods=["POST"])
@requiere_rol("administrador")
def catalogo_accion(accion):
    """CRUD-08: crear, renombrar o eliminar un estado, municipio, parroquia o categoría."""
    if accion not in ("crear", "renombrar", "eliminar"):
        abort(404)
    rol = rol_actual()
    destino = _destino_seguro(request.form.get("next", ""), url_for("bloque1.territorio_gestion"))
    try:
        nivel, padres = _leer_catalogo(request.form)
        largo = q.CATALOGO[nivel]["largos"][-1]
        etiqueta, ref = NOMBRE_NIVEL[nivel], ETIQUETA_CAMPO[nivel]
        if accion == "crear":
            nombre = fm.nombre_catalogo(request.form, "nombre", ref, largo)
            if q.crear_catalogo(rol, nivel, padres, nombre) == 0:
                raise ValueError(f"Ya existe {etiqueta} con un nombre equivalente (se ignoran mayúsculas y tildes).")
            flash(f"Se creó {etiqueta} «{nombre}».", "ok")
        else:
            actual = (request.form.get("actual") or "").strip()
            if not actual:
                raise ValueError("Falta identificar el registro.")
            clave = padres + (actual,)
            if accion == "renombrar":
                nuevo = fm.nombre_catalogo(request.form, "nuevo", ref, largo)
                if q.renombrar_catalogo(rol, nivel, clave, nuevo) == 0:
                    raise ValueError("No se cambió el nombre: el registro ya no existe o ya hay otro con un nombre equivalente.")
                flash(f"Se cambió el nombre {DEL_NIVEL[nivel]} «{actual}» a «{nuevo}».", "ok")
            else:
                if q.eliminar_catalogo(rol, nivel, clave) == 0:
                    raise ValueError("El registro ya no existe.")
                flash(f"Se eliminó {etiqueta} «{actual}».", "ok")
    except ValueError as exc:
        flash(str(exc), "regla")
    except oracledb.Error as exc:
        texto, tipo = mensaje_amigable(exc)
        flash(texto, tipo)
    return redirect(destino)


@bp.route("/observatorio/territorio")
@requiere_rol("administrador")
def territorio_gestion():
    """CRUD-08 · estados, municipios y parroquias: se baja de nivel con ?estado=&municipio=."""
    rol = rol_actual()
    estado = (request.args.get("estado") or "").strip()
    municipio = (request.args.get("municipio") or "").strip()
    estados = q.listar_catalogo(rol, "estado")
    if estado and estado not in [e["nombre"] for e in estados]:
        flash("El estado indicado no existe.", "regla")
        estado = municipio = ""
    municipios = q.listar_catalogo(rol, "municipio", (estado,)) if estado else None
    if municipio and (municipios is None or municipio not in [m["nombre"] for m in municipios]):
        flash("El municipio indicado no pertenece a ese estado.", "regla")
        municipio = ""
    parroquias = q.listar_catalogo(rol, "parroquia", (estado, municipio)) if municipio else None
    return render_template("bloque1/territorio.html", estado=estado, municipio=municipio, estados=estados,
                           municipios=municipios, parroquias=parroquias)


@bp.route("/observatorio/categorias")
@requiere_rol("administrador")
def categorias_gestion():
    """CRUD-08 · categorías de hitos y rutas."""
    return render_template("bloque1/categorias.html", categorias=q.listar_catalogo(rol_actual(), "categoria"))


# ---------------------------------------------------------------- auditoría y apoyo

# ---------------------------------------------------------------- F-04 · evaluaciones de una ruta

def _leer_documento():
    """
    Documento del visitante autenticado. Sale SOLO de la sesión (la cuenta verificada al iniciar
    sesión): un formulario o un parámetro de la dirección no pueden suplantar a otra persona.
    """
    tipo, numero = documento_sesion()
    return (tipo if tipo in q.TIPOS_DOCUMENTO else ""), " ".join(numero.split())


@bp.route("/evaluaciones")
@requiere_rol("visitante", "institucion", "ente")
def evaluaciones():
    """RC-04 / M-04: calificación, seguridad percibida y opiniones registradas sobre una ruta."""
    rol = rol_actual()
    tablero = q.rutas_con_valoracion(rol)
    ruta = None
    datos = None
    ruta_id = _entero(request.args.get("ruta"), None)
    orden = request.args.get("orden", q.ORDEN_EVALUACION_DEFECTO)
    if orden not in q.ORDEN_EVALUACION:
        orden = q.ORDEN_EVALUACION_DEFECTO
    direccion = "asc" if request.args.get("dir") == "asc" else "desc"
    solo = request.args.get("verificadas") == "1"
    tamano = _entero(request.args.get("tamano"), config.PAGINA_POR_DEFECTO)
    if tamano not in config.TAMANOS_PAGINA:
        tamano = config.PAGINA_POR_DEFECTO
    pagina = _entero(request.args.get("pagina"), 1)

    if ruta_id is not None:
        ruta = q.ruta_por_objeto(rol, ruta_id)
        if ruta is None:
            flash("La ruta indicada no existe.", "regla")
            ruta_id = None
    paginas, ventana = 1, [1]
    if ruta is not None:
        ind = q.indicadores_evaluacion(rol, ruta_id)
        filas, total, pagina = q.listar_evaluaciones(rol, ruta_id, orden, direccion, solo, pagina, tamano)
        paginas = max(1, -(-total // tamano))
        ventana = _ventana(pagina, paginas)
        datos = dict(ind=ind, filas=filas, total=total)
    tipo_doc, num_doc = _leer_documento()
    return render_template(
        "bloque1/evaluaciones.html", tablero=tablero, ruta=ruta, ruta_id=ruta_id, datos=datos,
        orden=orden, direccion=direccion, solo=solo, tamano=tamano, tamanos=config.TAMANOS_PAGINA,
        pagina=pagina, paginas=paginas, ventana=ventana, umbral=q.UMBRAL_VALORACION_BAJA,
        tipos_documento=q.TIPOS_DOCUMENTO, tipo_doc=tipo_doc, num_doc=num_doc)


@bp.route("/evaluaciones/publicar", methods=["POST"])
@requiere_rol("visitante")
def evaluacion_publicar():
    """CRUD-04: la evaluación solo se crea (no se actualiza ni se borra, para preservar las verificadas)."""
    rol = rol_actual()
    destino = _destino_seguro(request.form.get("next", ""), url_for("bloque1.evaluaciones"))
    try:
        tipo, numero = _leer_documento()
        if not tipo or not numero:
            raise ValueError("Su cuenta no está asociada a un visitante registrado; no puede publicar evaluaciones.")
        datos = request.form.to_dict()
        datos["tipo_documento"], datos["numero_documento"] = tipo, numero   # identidad: la de la sesión
        d = fm.evaluacion(datos, q.TIPOS_DOCUMENTO)
        if q.visitante_por_documento(rol, d["tipo"], d["numero"]) is None:
            raise ValueError("El documento de su cuenta no corresponde a un visitante registrado.")
        creada = q.crear_evaluacion(rol, d["id_objeto"], d["tipo"], d["numero"],
                                    d["calificacion"], d["seguridad"], d["opinion"])
        if creada and creada["marca_verificacion"] == 1:
            flash(f"Evaluación {creada['codigo_resena']} publicada con la marca de recorrido verificado.", "ok")
        else:
            flash("Evaluación publicada. Quedó sin verificar: se respalda en su paso por el lugar, "
                  "no en un recorrido completado.", "ok")
    except ValueError as exc:
        flash(str(exc), "regla")
    except oracledb.Error as exc:
        texto, tipo = mensaje_amigable(exc)
        flash(texto, tipo)
    return redirect(destino)


@bp.route("/evaluaciones/mias")
@requiere_rol("visitante")
def evaluaciones_mias():
    """«Mis evaluaciones»: lo que el visitante AUTENTICADO ha publicado (no se consulta por documento ajeno)."""
    rol = rol_actual()
    tipo, numero = _leer_documento()
    visitante = filas = None
    if tipo and numero:
        visitante = q.visitante_por_documento(rol, tipo, numero)
        if visitante is None:
            flash("El documento de su cuenta no corresponde a un visitante registrado.", "regla")
        else:
            filas = q.mis_evaluaciones(rol, tipo, numero)
    else:
        flash("Su cuenta no está asociada a un visitante registrado.", "regla")
    return render_template("bloque1/mis_evaluaciones.html", tipos_documento=q.TIPOS_DOCUMENTO,
                           tipo_doc=tipo, num_doc=numero, visitante=visitante, filas=filas)


@bp.route("/auditoria")
@requiere_rol("institucion", "ente", "administrador")
def auditoria():
    return render_template("bloque1/auditoria.html", filas=q.violaciones(rol_actual()))


@bp.route("/api/municipios")
def api_municipios():
    return jsonify(q.municipios(rol_actual(), request.args.get("estado", "")))


@bp.route("/api/parroquias")
def api_parroquias():
    return jsonify(q.parroquias(rol_actual(), request.args.get("estado", ""),
                                request.args.get("municipio", "")))
