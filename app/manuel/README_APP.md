# Módulo web del Bloque 1 · F-01 «Ficha integral de hitos»
Autoría: Manuel Enrique De Ponte · RutasVenezuela · Sistemas de Bases de Datos (INFO-02012), UCAB.

## Qué incluye
| Pantalla | Dirección | Quién |
|---|---|---|
| Listado de hitos: búsqueda avanzada (ignora tildes), filtros, orden por columna, paginación, exportación CSV | `/hitos` | todos |
| Ficha integral (reporte RC-01): ubicación, horarios, categorías, custodia, eventos, realidad aumentada, evaluaciones, rutas | `/hito?e=&m=&p=&h=` | todos (custodia: institución y ente) |
| Registrar hito (usa `PKG_HITO.REGISTRAR`) | `/hito/nuevo` | institución |
| Gestión: estado operativo, coordenadas, categorías, tipo de acceso, horarios, eventos, eliminar | dentro de la ficha | institución |
| Auditoría de reglas (`V_B1_VIOLACIONES`) | `/auditoria` | institución y ente |

## Requisitos
1. Contenedor `oracle-rutas` encendido, con los scripts 01, 04, 05 y 06 ejecutados.
2. Python 3.11 o superior.

## Ejecución (Windows PowerShell)
```
cd C:\Proyectos\RutasVenezuela\app\manuel
python -m venv .venv
.venv\Scripts\Activate.ps1
pip install -r requirements.txt
python run_manuel.py
```
Abrir http://127.0.0.1:5000. Para detener el servidor: Ctrl + C.

## Configuración (variables de entorno, opcionales)
`RUTAS_DSN` (por defecto `localhost:1521/FREEPDB1`), `RUTAS_ESQUEMA` (`rutas`), `RUTAS_CLAVE_APP` (`Rutas_App_2026`), `RUTAS_SECRET_KEY`.

## Diseño y decisiones
- **Seguridad por capas.** Cada actor entra con su propia cuenta de Oracle (APP_VISITANTE, APP_INSTITUCION, APP_ENTE). La aplicación oculta lo que el rol no puede hacer, pero quien impide la operación es Oracle (script 06). Si la aplicación tuviera un error, la base sigue protegida.
- **Sin inyección SQL.** Todo valor del usuario va como variable enlazada; las columnas de orden salen de una lista blanca.
- **Reglas en la base.** RR-01 a RR-07 (CHECK), RR-02 y RR-33 (PKG_HITO y triggers). La aplicación solo traduce el mensaje de Oracle a lenguaje claro.
- **Advertencia geográfica (solo aplicación).** RR-01 en la base valida el rango mundial de coordenadas. La aplicación además avisa, sin bloquear, cuando un punto cae fuera del rectángulo aproximado de Venezuela (`config.BBOX_VENEZUELA`, a verificar con fuente oficial) y sugiere signo omitido o latitud/longitud invertidas. El rectángulo no es el territorio: es una ayuda contra errores de digitación, no una regla de negocio.
- **CSRF.** Todo formulario POST lleva un token de sesión.
- **Degradación.** La sección «Rutas que lo incluyen» se activa sola cuando existan las tablas del Bloque 2 (`RUTA`, `COMPONE`) con permiso para el rol.
- **Búsqueda sin tildes.** Usa `TRANSLATE(UPPER(col))`, lo que impide aprovechar el índice `IX_HITO_NOMBRE_UP`; con el volumen del proyecto no afecta, con millones de hitos habría que usar una columna normalizada indexada.

## Integración con la aplicación base (Alonso)
1. Registrar el Blueprint: `app.register_blueprint(bloque1.bp)`.
2. Cuando exista el inicio de sesión real, escribir `session["rol"]` con `visitante`, `institucion` o `ente`. El selector «Actor» de la barra es provisional.
3. `config.py` y `bloque1/db.py` asumen que `config` está en la raíz del programa; ajustar la importación si se cambia la estructura.
4. Dependencia de Pablo: las columnas de `RUTA` (`nombre_ruta`, `duracion_estimada`, `nivel_dificultad`) y de `COMPONE` (`id_punto_de_ruta`, `orden`) tal como figuran en el esquema relacional; y que los roles reciban `SELECT` sobre ellas.

## Pruebas
`python tests/prueba_f01.py` (no necesita Oracle): rutas, permisos por rol, CSRF, listas blancas, mensajes de error y firma de `PKG_HITO`.
