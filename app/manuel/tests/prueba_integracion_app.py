"""
Prueba de integración de la aplicación RutasVenezuela (los tres bloques juntos), SIN Oracle.

Qué comprueba (cada punto es una causa real de «la aplicación integrada no funciona»):
  1. run_app.crear_app() devuelve la aplicación.
  2. Todo url_for('...') de todas las plantillas apunta a un endpoint que existe (detecta BuildError).
  3. La configuración compartida (app/config.py) define cada atributo que usan los tres bloques y los
     seis actores que acepta cuenta_aplicacion en el DDL de Alonso.
  4. Sin sesión autenticada ningún bloque asume «visitante»: respuesta 401.
  5. Con sesión, las páginas de cada bloque se dibujan para cada actor (con Oracle caído muestran la
     página de error, nunca una excepción de plantilla) y los actores sin permiso reciben 403.
  6. Ningún bloque ofrece un selector de rol ni una ruta para cambiar de actor.

Ejecutar desde cualquier carpeta (la ruta del repositorio es opcional):
    python3 -I app/manuel/tests/prueba_integracion_app.py [ruta_del_repositorio]
"""
import os
import re
import sys
from pathlib import Path

RAIZ = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else Path(__file__).resolve().parents[3]
APP = RAIZ / "app"
sys.path.insert(0, str(APP))
os.environ.setdefault("RUTAS_SECRET_KEY", "clave-solo-para-pruebas")
os.environ["RUTAS_DSN"] = "127.0.0.1:1/NOEXISTE"          # Oracle inalcanzable a propósito

import config  # noqa: E402  (app/config.py, la configuración compartida)
import run_app  # noqa: E402

resultados = []


def prueba(nombre):
    def deco(fn):
        try:
            fn()
            resultados.append((True, nombre))
        except Exception as exc:  # noqa: BLE001
            resultados.append((False, f"{nombre}  ->  {type(exc).__name__}: {str(exc)[:220]}"))
        return fn
    return deco


# ------------------------------------------------------------------ 1. la aplicación se construye
APLICACION = run_app.crear_app()


@prueba("run_app.crear_app() devuelve la aplicación Flask (si no, `python run_app.py` falla)")
def _():
    assert APLICACION is not None, "crear_app() no ejecuta «return app»"


if APLICACION is None:                       # para poder seguir auditando lo demás
    from flask import Flask
    from manuel.bloque1 import bp as b1
    from pablo.bloque2 import bp as b2
    from alonso.bloque3 import bp as b3
    app = Flask("auditoria", template_folder=str(APP / "templates"))
    app.config["SECRET_KEY"] = config.SECRET_KEY
    for bp, pref in ((b1, "/bloque1"), (b2, "/bloque2"), (b3, "/bloque3")):
        app.register_blueprint(bp, url_prefix=pref)
else:
    app = APLICACION
app.config["PROPAGATE_EXCEPTIONS"] = True    # una excepción de plantilla debe verse como fallo, no como 500 mudo
app.config["TESTING"] = False

# ------------------------------------------------------------------ 2. endpoints de las plantillas
@prueba("Toda llamada url_for('...') de las plantillas apunta a un endpoint existente")
def _():
    existentes = {r.endpoint for r in app.url_map.iter_rules()}
    faltan = []
    for f in APP.rglob("*.html"):
        for m in re.finditer(r"url_for\(\s*['\"]([\w.]+)['\"]", f.read_text(encoding="utf-8")):
            ep = m.group(1)
            if ep not in existentes and not ep.endswith(".static") and ep != "static":
                faltan.append(f"{f.relative_to(APP)}: {ep}")
    assert not faltan, "; ".join(faltan)


# ------------------------------------------------------------------ 3. configuración compartida
@prueba("La configuración compartida define todo lo que usan los tres bloques")
def _():
    usados = {"bloque1": set(), "bloque2": set(), "bloque3": set()}
    for bloque, carpeta in (("bloque1", "manuel/bloque1"), ("bloque2", "pablo/bloque2"), ("bloque3", "alonso/bloque3")):
        for f in (APP / carpeta).rglob("*.py"):
            texto = f.read_text(encoding="utf-8")
            usados[bloque] |= set(re.findall(r"config\.([A-Z_]+)", texto))
            usados[bloque] |= set(re.findall(r'getattr\(\s*config\s*,\s*"([A-Z_]+)"', texto))
    faltan = {b: sorted(a for a in atributos if not hasattr(config, a)) for b, atributos in usados.items()}
    faltan = {b: v for b, v in faltan.items() if v}
    assert not faltan, f"faltan en app/config.py: {faltan}"


@prueba("Los actores de la configuración coinciden con los de CK_CUENTA_ROL (DDL de Alonso)")
def _():
    ddl = (RAIZ / "db" / "alonso" / "03_alonso_bloque3_ddl.sql").read_text(encoding="utf-8")
    m = re.search(r"ck_cuenta_rol CHECK \(\s*rol IN \(([^)]*)\)", ddl)
    roles_ddl = set(re.findall(r"'(\w+)'", m.group(1)))
    assert roles_ddl == set(config.CUENTAS), f"DDL {sorted(roles_ddl)} vs CUENTAS {sorted(config.CUENTAS)}"
    assert set(config.ETIQUETAS_ROL) == set(config.CUENTAS), "ETIQUETAS_ROL y CUENTAS difieren"


# ------------------------------------------------------------------ 4. sin sesión: 401
def get(ruta, sesion=None):
    c = app.test_client()
    if sesion is not None:
        with c.session_transaction() as s:
            s.update(sesion)
    return c.get(ruta)


PAGINAS = {"bloque1": "/bloque1/hitos", "bloque2": "/bloque2/rutas", "bloque3": "/bloque3/"}


@prueba("Sin sesión autenticada ningún bloque asume «visitante»: responde 401")
def _():
    malos = []
    for bloque, ruta in PAGINAS.items():
        try:
            r = get(ruta)
            if r.status_code != 401:
                malos.append(f"{bloque} {ruta} -> {r.status_code}")
        except Exception as exc:  # noqa: BLE001
            malos.append(f"{bloque} {ruta} -> excepción {type(exc).__name__}")
    assert not malos, "; ".join(malos)


@prueba("Un rol sin id_cuenta (sesión no autenticada) tampoco entra en ningún bloque")
def _():
    malos = []
    for bloque, ruta in PAGINAS.items():
        try:
            r = get(ruta, {"rol": "institucion"})
            if r.status_code != 401:
                malos.append(f"{bloque} -> {r.status_code}")
        except Exception as exc:  # noqa: BLE001
            malos.append(f"{bloque} -> excepción {type(exc).__name__}")
    assert not malos, "; ".join(malos)


# ------------------------------------------------------------------ 5. con sesión, cada actor
ACTORES = ("visitante", "institucion", "ente", "administrador", "comercio", "guia")
SIN_ACCESO_B1 = ("comercio", "guia")


@prueba("Bloque 1: las páginas se dibujan para cada actor (403 para comercio y guía; sin excepciones de plantilla)")
def _():
    malos = []
    for rol in ACTORES:
        for ruta in ("/bloque1/hitos", "/bloque1/evaluaciones", "/bloque1/observatorio", "/bloque1/auditoria"):
            try:
                r = get(ruta, {"id_cuenta": 1, "rol": rol})
            except Exception as exc:  # noqa: BLE001
                malos.append(f"{rol} {ruta}: {type(exc).__name__}: {str(exc)[:80]}")
                continue
            if rol in SIN_ACCESO_B1 and r.status_code != 403:
                malos.append(f"{rol} {ruta}: se esperaba 403 y fue {r.status_code}")
    assert not malos, " | ".join(malos[:6])


@prueba("Bloque 2: las páginas se dibujan para cada actor sin excepciones de plantilla")
def _():
    malos = []
    for rol in ACTORES:
        for ruta in ("/bloque2/rutas", "/bloque2/reporte/rc-06", "/bloque2/reporte/rc-09"):
            try:
                get(ruta, {"id_cuenta": 1, "rol": rol})
            except Exception as exc:  # noqa: BLE001
                malos.append(f"{rol} {ruta}: {type(exc).__name__}: {str(exc)[:80]}")
    assert not malos, " | ".join(malos[:6])


@prueba("Bloque 3: la página de inicio se dibuja para cada actor")
def _():
    malos = []
    for rol in ACTORES:
        try:
            r = get("/bloque3/", {"id_cuenta": 1, "rol": rol})
            if r.status_code != 200:
                malos.append(f"{rol}: {r.status_code}")
        except Exception as exc:  # noqa: BLE001
            malos.append(f"{rol}: {type(exc).__name__}")
    assert not malos, "; ".join(malos)


# ------------------------------------------------------------------ 6. sin selector de rol
@prueba("Ninguna ruta cambia el actor y ninguna plantilla ofrece un selector de rol")
def _():
    rutas = [r.rule for r in app.url_map.iter_rules() if "rol" in r.rule.strip("/").split("/")[-1:]]
    assert not rutas, f"rutas para cambiar de rol: {rutas}"
    ofensivas = []
    for f in APP.rglob("*.html"):
        t = f.read_text(encoding="utf-8")
        if "cambiar_rol" in t or 'id="rol-sel"' in t or 'name="rol"' in t:
            ofensivas.append(str(f.relative_to(APP)))
    assert not ofensivas, f"plantillas con selector de rol: {ofensivas}"


# ------------------------------------------------------------------ 7. inicio de sesión (si existe app/acceso.py)
ACCESO = (APP / "acceso.py").exists()
SQL92 = RAIZ / "db" / "manuel" / "92_manuel_cuentas_aplicacion.sql"
CLAVE_DEMO = "RutasDemo2026"


def cuentas_92():
    from werkzeug.security import check_password_hash  # noqa: F401
    filas = {}
    for m in re.finditer(r"VALUES \('([^']+)', '([^']+)', '(\w+)', (NULL|'[^']*'), (NULL|'[^']*'), (NULL|'[^']*'), (NULL|'[^']*'), (NULL|'[^']*'), (NULL|'[^']*')\);", SQL92.read_text(encoding="utf-8")):
        u, h, rol, *resto = m.groups()
        filas[u] = dict(hash=h, rol=rol, ident=[None if x == "NULL" else x.strip("'") for x in resto])
    return filas


if ACCESO and SQL92.exists():
    from werkzeug.security import check_password_hash
    import acceso as _acc

    CUENTAS92 = cuentas_92()

    def _falsa(usuario, clave):
        c = CUENTAS92.get(usuario.strip().lower())
        if c is None or not check_password_hash(c["hash"], clave):
            return None
        td, nd, ri, rc, lic, rtn = c["ident"]
        return dict(id_cuenta=1 + list(CUENTAS92).index(usuario), usuario=usuario, rol=c["rol"], tipo_documento=td,
                    numero_documento=nd, rif_institucion=ri, rif_comercio=rc, codigo_licencia=lic, rtn=rtn)

    _acc.autenticar = _falsa

    def _entrar(cli, usuario, clave, csrf=True):
        cli.get("/acceso/entrar")
        with cli.session_transaction() as s:
            tok = s.get("csrf", "")
        datos = {"usuario": usuario, "clave": clave}
        if csrf:
            datos["csrf"] = tok
        return cli.post("/acceso/entrar", data=datos)

    @prueba("Script 92: 12 cuentas, un hash válido por cuenta y la combinación de campos que exige CK_CUENTA_ACTOR")
    def _():
        assert len(CUENTAS92) == 12, len(CUENTAS92)
        malos = []
        for u, c in CUENTAS92.items():
            td, nd, ri, rc, lic, rtn = c["ident"]
            if not check_password_hash(c["hash"], CLAVE_DEMO):
                malos.append(f"{u}: hash")
            if u != u.lower() or c["rol"] not in config.CUENTAS:
                malos.append(f"{u}: usuario/rol")
            esperado = {"visitante": (td and nd), "institucion": ri, "comercio": rc, "guia": (lic and rtn),
                        "ente": True, "administrador": True}[c["rol"]]
            llenos = sum(x is not None for x in c["ident"])
            cuantos = {"visitante": 2, "institucion": 1, "comercio": 1, "guia": 2, "ente": 0, "administrador": 0}[c["rol"]]
            if not esperado or llenos != cuantos:
                malos.append(f"{u}: identificadores de {c['rol']}")
        assert {c["rol"] for c in CUENTAS92.values()} == set(config.CUENTAS), "falta algún actor"
        assert not malos, "; ".join(malos)

    @prueba("Inicio de sesión correcto: el rol sale de la cuenta y se escriben id_cuenta, usuario y el identificador del actor")
    def _():
        malos = []
        for u, c in CUENTAS92.items():
            cli = app.test_client()
            r = _entrar(cli, u, CLAVE_DEMO)
            with cli.session_transaction() as s:
                if r.status_code != 302 or s.get("rol") != c["rol"] or "id_cuenta" not in s or s.get("usuario") != u:
                    malos.append(f"{u}: {r.status_code} {s.get('rol')}")
        assert not malos, "; ".join(malos)

    @prueba("Credenciales inválidas: 401, mensaje único y sin sesión; sin token CSRF: 400")
    def _():
        cli = app.test_client()
        r1 = _entrar(cli, "valeria.perez", "incorrecta")
        r2 = _entrar(cli, "no.existe", "incorrecta")
        assert r1.status_code == r2.status_code == 401
        assert b"Usuario o clave incorrectos" in r1.data and b"Usuario o clave incorrectos" in r2.data
        with cli.session_transaction() as s:
            assert "id_cuenta" not in s and "rol" not in s
        assert _entrar(app.test_client(), "valeria.perez", CLAVE_DEMO, csrf=False).status_code == 400

    @prueba("Tras entrar, el actor correcto accede a su bloque (sin 401) y comercio/guía siguen con 403 en el Bloque 1")
    def _():
        malos = []
        for u, esperado_b1 in (("valeria.perez", True), ("ipc.institucion", True), ("ente.turismo", True),
                               ("admin.plataforma", True), ("cafe.colonial", False), ("guia.g0231", False)):
            cli = app.test_client()
            _entrar(cli, u, CLAVE_DEMO)
            codigo = cli.get("/bloque1/hitos").status_code
            if (codigo == 403) == esperado_b1 or codigo == 401:
                malos.append(f"{u}: /bloque1/hitos -> {codigo}")
        assert not malos, "; ".join(malos)

    @prueba("Cerrar sesión borra todo y el bloque vuelve a responder 401; el cierre exige POST con CSRF")
    def _():
        cli = app.test_client()
        _entrar(cli, "valeria.perez", CLAVE_DEMO)
        assert cli.get("/acceso/salir").status_code == 405
        assert cli.post("/acceso/salir").status_code == 400
        with cli.session_transaction() as s:
            tok = s["csrf"]
        assert cli.post("/acceso/salir", data={"csrf": tok}).status_code == 302
        with cli.session_transaction() as s:
            assert "id_cuenta" not in s and "rol" not in s
        assert cli.get("/bloque1/hitos").status_code == 401

    @prueba("El inicio de sesión descarta la sesión anterior (no hereda claves previas) y no admite redirección externa")
    def _():
        cli = app.test_client()
        with cli.session_transaction() as s:
            s["dato_ajeno"] = "x"
        r = _entrar(cli, "ente.turismo", CLAVE_DEMO)
        with cli.session_transaction() as s:
            assert "dato_ajeno" not in s
        assert r.headers["Location"].endswith("/") and "//" not in r.headers["Location"].replace("http://", "")
        r = cli.post("/acceso/entrar?next=http://externo.example", data={"usuario": "ente.turismo", "clave": CLAVE_DEMO,
                                                                         "csrf": cli.get("/acceso/entrar") and ""})
        assert "externo.example" not in (r.headers.get("Location") or "")

    @prueba("Cinco fallos seguidos activan la pausa (429) aunque luego se envíe la clave correcta")
    def _():
        cli = app.test_client()
        for _i in range(5):
            _entrar(cli, "valeria.perez", "mala")
        assert _entrar(cli, "valeria.perez", CLAVE_DEMO).status_code == 429

    @prueba("Con Oracle inalcanzable el inicio de sesión responde 503 y no filtra la excepción")
    def _():
        _acc.autenticar = lambda u, c: (_ for _ in ()).throw(RuntimeError("ORA-12541"))
        try:
            r = _entrar(app.test_client(), "valeria.perez", CLAVE_DEMO)
            assert r.status_code == 503 and b"ORA-" not in r.data
        finally:
            _acc.autenticar = _falsa


@prueba("La barra del Bloque 1 ofrece «Inicio» y «Cerrar sesión» (POST con CSRF) y cerrar sesión funciona desde ahí")
def _():
    cli = app.test_client()
    with cli.session_transaction() as s:
        s.update(id_cuenta=1, rol="institucion", csrf="t-prueba")
    t = cli.get("/bloque1/hitos").get_data(as_text=True)
    assert 'action="/acceso/salir"' in t and "Cerrar sesión" in t and 'class="volver" href="/"' in t
    assert "Territorio y lugares patrimoniales" in t and "F-01, F-04, F-05 y F-08" in t
    assert cli.post("/acceso/salir", data={"csrf": "t-prueba"}).status_code == 302
    assert cli.get("/bloque1/hitos").status_code == 401


@prueba("CSRF global: un POST sin token en una sesión recién creada (sin token aún) se rechaza con 400")
def _():
    cli = app.test_client()
    for ruta in ("/acceso/entrar", "/acceso/salir", "/bloque1/hitos"):
        c = cli.post(ruta, data={})
        assert c.status_code == 400, f"{ruta}: {c.status_code}"


# ------------------------------------------------------------------ resultado
for ok, nombre in resultados:
    print(("OK     " if ok else "FALLO  ") + nombre)
buenas = sum(1 for ok, _ in resultados if ok)
print(f"\n{buenas} correctas, {len(resultados) - buenas} con fallo.")
sys.exit(0 if buenas == len(resultados) else 1)
