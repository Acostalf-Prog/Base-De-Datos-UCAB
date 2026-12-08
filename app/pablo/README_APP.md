# Modulo web del Bloque 2 · F-02, F-06 y F-09
Autoría: Pablo Morillo · RutasVenezuela · Sistemas de Bases de Datos (INFO-02012), UCAB.

## Incluye
- `/rutas`: listado paginado, búsqueda, filtros, orden por columnas, acceso a RC-02 y exportacion CSV.
- `/reporte/rc-02`: reporte nativo filtrable por categoría, estado y municipio; incluye composición, guías e historial y se puede imprimir o guardar como PDF.
- `/ruta`: ficha integral de una ruta con composición, vías, categorías, guías e historial.
- `/ruta/nueva`: creación de rutas fijas por el ente y rutas dinámicas por el visitante.
- `/ruta/accion/<nombre>`: edición, gestión de puntos, categorías, adscripción de guías y registro de recorridos según el rol.
- `/reporte/rc-06`: reporte independiente de paradas conectadas a las vías de una ruta, disponibilidad, incidencias activas y elegibilidad como transbordo.
- `/transbordos`: gestión CRUD-06 de vías, tramos y paradas para institución o ente público; se selecciona una vía o parada para editarla y se administran los tramos de la vía seleccionada. Los tramos se agregan y eliminan, sin reordenamiento manual.
- `/reporte/rc-09`: reporte independiente de viabilidad y alertas de una ruta (elementos con restricción, incidencias y alertas por fecha vencida).
- `/incidencias/nueva`: registro preliminar de incidencias por visitante o guía, con selección de ruta y elemento afectado.
- `/incidencias`: gestión institucional CRUD-09; se selecciona una incidencia para verificar, actualizar severidad, prorrogar o cerrar.

El esquema no contiene un atributo de tiempo de permanencia para los puntos de ruta. F-02 lo muestra como no registrado; no se calcula ni se inventa el valor.
El estado de transbordo se deriva de la disponibilidad activa de la parada y de que la vía esté habilitada. La edición y eliminación de infraestructura usan los paquetes y restricciones del Bloque 2.

## Ejecución
Desde `app/pablo`:

```powershell
python -m venv .venv
.venv\Scripts\Activate.ps1
pip install -r requirements.txt
python run_pablo.py
```

Abrir `http://127.0.0.1:5001`.

Requiere los scripts del bloque 2, las claves foraneas cruzadas, el PL/SQL y el script 06 de seguridad. Para aplicar cambios del DDL/PLSQL en una base de desarrollo, ejecute la integración SQL después de respaldar los datos: el script 02 recrea las tablas del Bloque 2 y elimina los datos que ya estuvieran cargados.

Al integrar el blueprint `bloque2` en la aplicación conjunta, puede registrarse con el prefijo `/b2`. Las plantillas generan las URL con `url_for`; el contexto y los filtros de plantilla propios usan el prefijo `b2` para evitar colisiones.
