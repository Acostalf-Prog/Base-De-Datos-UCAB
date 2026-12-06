# Modulo web del Bloque 2 · F-02 «Filtrado regional y tematico de rutas»
Autoría: Pablo Morillo · RutasVenezuela · Sistemas de Bases de Datos (INFO-02012), UCAB.

## Incluye
- `/rutas`: listado paginado, búsqueda, filtros, orden por columnas, acceso a RC-02 y exportacion CSV.
- `/reporte/rc-02`: reporte nativo filtrable por categoría, estado y municipio; incluye composición, guías e historial y se puede imprimir o guardar como PDF.
- `/ruta`: ficha integral de una ruta con composición, vías, categorías, guías e historial.
- `/ruta/nueva`: creación de rutas fijas por el ente y rutas dinámicas por el visitante.
- `/ruta/accion/<nombre>`: edición, gestión de puntos, categorías, adscripción de guías y registro de recorridos según el rol.

El esquema no contiene un atributo de tiempo de permanencia para los puntos de ruta. F-02 lo muestra como no registrado; no se calcula ni se inventa el valor.

## Ejecución
Desde `app/pablo`:

```powershell
python -m venv .venv
.venv\Scripts\Activate.ps1
pip install -r requirements.txt
python run_pablo.py
```

Abrir `http://127.0.0.1:5001`.

Requiere los scripts del bloque 2, las claves foraneas cruzadas, el PL/SQL y el script 06 de seguridad.
