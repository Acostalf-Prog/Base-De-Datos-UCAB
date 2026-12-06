"""Acceso a Oracle con una cuenta propia por actor."""
import oracledb
import config

_pools = {}


def _preparar_sesion(conexion, _etiqueta):
    with conexion.cursor() as cur:
        cur.execute(f"ALTER SESSION SET CURRENT_SCHEMA = {config.ESQUEMA}")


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
        )
    return _pools[rol]


def consultar(rol, sql, binds=None):
    with _pool(rol).acquire() as conexion:
        with conexion.cursor() as cur:
            cur.execute(sql, binds or {})
            columnas = [c[0].lower() for c in cur.description]
            cur.rowfactory = lambda *valores: dict(zip(columnas, valores))
            return cur.fetchall()


def consultar_una(rol, sql, binds=None):
    filas = consultar(rol, sql, binds)
    return filas[0] if filas else None


def ejecutar(rol, sentencias):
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
