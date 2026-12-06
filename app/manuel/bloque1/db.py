"""
Acceso a Oracle para el módulo del Bloque 1.

Principios:
  * Una reserva de conexiones (pool) POR ACTOR: cada actor entra con su propia cuenta de Oracle
    (APP_VISITANTE, APP_INSTITUCION, APP_ENTE). Así los privilegios los hace cumplir la base,
    no solo la aplicación.
  * Todas las consultas usan variables enlazadas (:nombre). Nunca se pega texto del usuario
    dentro del SQL, lo que elimina la inyección SQL.
  * Las columnas de ORDER BY NO vienen del usuario: se eligen de una lista blanca (ver consultas.py).
"""
import oracledb

import config

_pools = {}


def _preparar_sesion(conexion, _etiqueta):
    """Se ejecuta cada vez que una conexión nueva entra al pool."""
    with conexion.cursor() as cur:
        cur.execute(f"ALTER SESSION SET CURRENT_SCHEMA = {config.ESQUEMA}")
    # Si una consulta tarda más que esto, Oracle la corta y la aplicación muestra un aviso
    # en lugar de quedarse «pegada».
    conexion.call_timeout = getattr(config, "TIEMPO_MAX_CONSULTA_MS", 15000)


def _pool(rol):
    if rol not in config.CUENTAS:
        raise ValueError(f"Rol desconocido: {rol!r}")
    if rol not in _pools:
        _pools[rol] = oracledb.create_pool(
            user=config.CUENTAS[rol],
            password=config.CLAVE_APP,
            dsn=config.DSN,
            min=1,
            max=4,
            increment=1,
            session_callback=_preparar_sesion,
            # Si las 4 conexiones están ocupadas, esperar a lo sumo este tiempo y fallar con un
            # error claro (por defecto esperaría indefinidamente y la página quedaría colgada).
            getmode=oracledb.POOL_GETMODE_TIMEDWAIT,
            wait_timeout=getattr(config, "TIEMPO_MAX_ESPERA_POOL_MS", 5000),
        )
    return _pools[rol]


def _filas_como_dict(cursor):
    columnas = [c[0].lower() for c in cursor.description]
    cursor.rowfactory = lambda *valores: dict(zip(columnas, valores))


def consultar(rol, sql, binds=None):
    """Ejecuta un SELECT con la cuenta del rol y devuelve una lista de diccionarios."""
    with _pool(rol).acquire() as conexion:
        with conexion.cursor() as cur:
            cur.execute(sql, binds or {})
            _filas_como_dict(cur)
            return cur.fetchall()


def consultar_una(rol, sql, binds=None):
    """Como consultar, pero devuelve solo la primera fila (o None)."""
    filas = consultar(rol, sql, binds)
    return filas[0] if filas else None


def ejecutar(rol, sentencias):
    """
    Ejecuta una o varias sentencias como UNA sola transacción.
    `sentencias` es una lista de (sql, binds). Si todo sale bien se hace COMMIT y se devuelve
    la lista de filas afectadas por cada sentencia; si algo falla se hace ROLLBACK y la
    excepción sube a la ruta para mostrar el mensaje.
    """
    with _pool(rol).acquire() as conexion:
        try:
            afectadas = []
            with conexion.cursor() as cur:
                for sql, binds in sentencias:
                    cur.execute(sql, binds or {})
                    afectadas.append(cur.rowcount)
            conexion.commit()
            return afectadas
        except Exception:
            conexion.rollback()
            raise


def cerrar_todo():
    for p in _pools.values():
        try:
            p.close(force=True)
        except Exception:
            pass
    _pools.clear()
