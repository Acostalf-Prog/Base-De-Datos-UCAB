"""
Recorrido real de la aplicación integrada CON Oracle (solo lecturas: no modifica ningún dato).

Inicia sesión de verdad (POST /acceso/entrar contra cuenta_aplicacion) con una cuenta de cada actor y
recorre las pantallas de los tres bloques con el cliente de pruebas de Flask:

  Parte 1 · Bloque 1, con resultado esperado por actor (200 si el actor puede entrar; 302 si no tiene
            permiso para esa pantalla; 403 para comercio y guía, que no tienen privilegios en el bloque).
  Parte 2 · Barrido de TODAS las pantallas de lectura sin parámetros de los tres bloques, para los seis
            actores: cualquier respuesta 5xx es un fallo (error de consulta, de plantilla o de permisos).

Uso (PowerShell, dentro de la carpeta app, con la base ya instalada):
    $env:RUTAS_SECRET_KEY = "clave-local-de-prueba-2026-rutasvenezuela"
    $env:RUTAS_DSN = "localhost:1522/FREEPDB1"
    python manuel\\tests\\prueba_recorrido_real.py
"""
import os
import re
import sys
from pathlib import Path

APP = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(APP))
if not os.environ.get("RUTAS_SECRET_KEY"):
    os.environ["RUTAS_SECRET_KEY"] = "clave-local-de-prueba-2026-rutasvenezuela"
os.environ.setdefault("RUTAS_DSN", "localhost:1521/FREEPDB1")

import run_app  # noqa: E402

CLAVE = "RutasDemo2026"
CUENTAS = {
    "visitante": "valeria.perez",
    "institucion": "ipc.institucion",
    "ente": "ente.turismo",
    "administrador": "admin.plataforma",
    "comercio": "cafe.colonial",
    "guia": "guia.g0231",
}
ROLES = tuple(CUENTAS)
ROLES_B1 = ("visitante", "institucion", "ente", "administrador")

# ruta -> actores que pueden entrar (None = todos los del Bloque 1)
PANTALLAS_B1 = [
    ("/bloque1/hitos", None),
    ("/bloque1/hitos.csv", None),
    ("/bloque1/ra/cercanos?lat=10.5&lon=-66.9&elev=900", None),
    ("/bloque1/ra/cercanos.json?lat=10.5&lon=-66.9&elev=900", None),
    ("/bloque1/api/municipios?estado=Miranda", None),
    ("/bloque1/hito/nuevo", ("institucion",)),
    ("/bloque1/ra/nuevo", ("institucion",)),
    ("/bloque1/observatorio", ("administrador", "institucion", "ente")),
    ("/bloque1/observatorio/territorio", ("administrador",)),
    ("/bloque1/observatorio/categorias", ("administrador",)),
    ("/bloque1/evaluaciones", ("visitante", "institucion", "ente")),
    ("/bloque1/evaluaciones/mias", ("visitante",)),
    ("/bloque1/auditoria", ("institucion", "ente", "administrador")),
]

app = run_app.crear_app()
fallos, aciertos, observaciones = [], 0, []


def entrar(rol):
    c = app.test_client()
    c.get("/")
    with c.session_transaction() as s:
        token = s.get("csrf", "")
    r = c.post("/acceso/entrar", data={"csrf": token, "usuario": CUENTAS[rol], "clave": CLAVE})
    return c, r.status_code


def anotar(ok, texto):
    global aciertos
    if ok:
        aciertos += 1
    else:
        fallos.append(texto)
        print("FALLO ", texto)


clientes = {}
print("=== Inicio de sesión real de cada actor ===")
for rol in ROLES:
    c, codigo = entrar(rol)
    clientes[rol] = c
    ok = codigo == 302
    anotar(ok, f"inicio de sesión de {rol} ({CUENTAS[rol]}): respuesta {codigo} (se esperaba 302)")
    print(("OK     " if ok else "FALLO  ") + f"{rol:<14} {CUENTAS[rol]:<18} -> {codigo}")

print("\n=== Parte 1 · Bloque 1 por actor ===")
for rol in ROLES:
    c = clientes[rol]
    # ficha de un hito real, tomada del listado
    if rol in ROLES_B1:
        pagina = c.get("/bloque1/hitos").get_data(as_text=True)
        m = re.search(r'href="(/bloque1/hito\?[^"]+)"', pagina)
        ficha = m.group(1).replace("&amp;", "&") if m else None
        if ficha is None:
            anotar(False, f"{rol}: el listado de hitos no ofrece ningún enlace a una ficha")
        else:
            codigo = c.get(ficha).status_code
            anotar(codigo == 200, f"{rol}: ficha de hito -> {codigo} (se esperaba 200)")
            print(("OK     " if codigo == 200 else "FALLO  ") + f"{rol:<14} ficha de hito -> {codigo}")
    for ruta, permitidos in PANTALLAS_B1:
        if rol not in ROLES_B1:
            esperado = 403
        elif permitidos is None or rol in permitidos:
            esperado = 200
        else:
            esperado = 302
        codigo = c.get(ruta, follow_redirects=False).status_code
        ok = codigo == esperado
        anotar(ok, f"{rol}: {ruta} -> {codigo} (se esperaba {esperado})")
        if not ok:
            print(f"FALLO  {rol:<14} {ruta} -> {codigo} (esperado {esperado})")
    print(f"       {rol:<14} {len(PANTALLAS_B1)} pantallas revisadas")

print("\n=== Parte 2 · Barrido de las pantallas de lectura de los tres bloques (cualquier 5xx es un fallo) ===")
rutas = sorted({r.rule for r in app.url_map.iter_rules()
                if "GET" in r.methods and not r.arguments and r.rule.startswith(("/bloque1", "/bloque2", "/bloque3"))
                and not r.rule.endswith(".json")})
print(f"{len(rutas)} pantallas sin parámetros: " + ", ".join(rutas))
conteo = {}
for rol in ROLES:
    c = clientes[rol]
    for ruta in rutas:
        r = c.get(ruta, follow_redirects=False)
        conteo[(rol, r.status_code)] = conteo.get((rol, r.status_code), 0) + 1
        anotar(r.status_code < 500, f"{rol}: {ruta} -> {r.status_code}")
        if r.status_code >= 500:
            texto = re.sub(r"<[^>]+>", " ", r.get_data(as_text=True))
            observaciones.append(f"{rol} {ruta} -> {r.status_code}: {' '.join(texto.split())[:260]}")
for rol in ROLES:
    resumen = ", ".join(f"{k[1]}×{v}" for k, v in sorted(conteo.items()) if k[0] == rol)
    print(f"       {rol:<14} {resumen}")

print("\n=== Sin sesión ===")
c = app.test_client()
for ruta in ("/bloque1/hitos", "/bloque2/rutas", "/bloque3/"):
    codigo = c.get(ruta).status_code
    anotar(codigo == 401, f"sin sesión {ruta} -> {codigo} (se esperaba 401)")
    print(("OK     " if codigo == 401 else "FALLO  ") + f"sin sesión {ruta} -> {codigo}")

print()
for linea in observaciones:
    print("DETALLE", linea)
print(f"\nRESUMEN: {aciertos} comprobaciones correctas, {len(fallos)} con fallo.")
sys.exit(1 if fallos else 0)
