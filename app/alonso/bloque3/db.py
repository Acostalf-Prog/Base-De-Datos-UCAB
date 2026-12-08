"""
Acceso a Oracle para el Bloque 3.

Utiliza una cuenta independiente por actor. Todas las consultas usan variables
enlazadas y las transacciones hacen COMMIT o ROLLBACK de forma explícita.
"""

import oracledb

import config

_pools = {}


def _preparar_sesion(conexion, _etiqueta):
    with conexion.cursor() as cur:
        cur.execute(
            f"ALTER SESSION SET CURRENT_SCHEMA = {config.ESQUEMA}"
        )

    conexion.call_timeout = getattr(
        config,
        "TIEMPO_MAX_CONSULTA_MS",
        15000,
    )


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
            getmode=oracledb.POOL_GETMODE_TIMEDWAIT,
            wait_timeout=getattr(config, "TIEMPO_MAX_ESPERA_POOL_MS", 5000),
        )

    return _pools[rol]


def consultar(rol, sql, binds=None):
    """Ejecuta un SELECT y devuelve una lista de diccionarios."""
    with _pool(rol).acquire() as conexion:
        with conexion.cursor() as cur:
            cur.execute(sql, binds or {})
            columnas = [
                columna[0].lower()
                for columna in cur.description
            ]
            cur.rowfactory = lambda *valores: dict(
                zip(columnas, valores)
            )
            return cur.fetchall()


def consultar_una(rol, sql, binds=None):
    """Ejecuta un SELECT y devuelve la primera fila o None."""
    filas = consultar(rol, sql, binds)
    return filas[0] if filas else None


def ejecutar(rol, sentencias):
    """
    Ejecuta varias sentencias en una única transacción.

    sentencias: lista de tuplas (sql, binds).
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
    """Cierra todos los pools al finalizar la aplicación."""
    for pool in _pools.values():
        try:
            pool.close(force=True)
        except Exception:
            pass

    _pools.clear()


def registrar_comercio(parametros):
    if len(parametros) != 14:
        raise ValueError("Se esperaban 14 parámetros para registrar el comercio.")

    with _pool("autenticacion").acquire() as conexion:
        try:
            with conexion.cursor() as cur:
                cur.callproc(
                    "pkg_b3_crud03.pr_registrar_comercio",
                    parametros,
                )
            conexion.commit()
        except Exception:
            conexion.rollback()
            raise


def actualizar_visitante(parametros):
    return ejecutar(
        "visitante",
        [
            (
                """
                UPDATE visitante
                   SET nombres = :nombres,
                       apellidos = :apellidos,
                       pais_origen = :pais_origen,
                       idioma_nativo = :idioma_nativo,
                       grupo_sanguineo = :grupo_sanguineo,
                       telefono_emergencia = :telefono_emergencia
                 WHERE tipo_documento = :tipo_documento
                   AND numero_documento = :numero_documento
                """,
                parametros,
            )
        ],
    )


def actualizar_accesibilidad(tipo_documento, numero_documento, valores):
    sentencias = [
        (
            """
            DELETE FROM visitante_accesibilidad
             WHERE tipo_documento = :tipo_documento
               AND numero_documento = :numero_documento
            """,
            {
                "tipo_documento": tipo_documento,
                "numero_documento": numero_documento,
            },
        )
    ]
    for valor in valores:
        sentencias.append(
            (
                """
                INSERT INTO visitante_accesibilidad
                    (tipo_documento, numero_documento, accesibilidad)
                VALUES (:tipo_documento, :numero_documento, :accesibilidad)
                """,
                {
                    "tipo_documento": tipo_documento,
                    "numero_documento": numero_documento,
                    "accesibilidad": valor,
                },
            )
        )
    return ejecutar("visitante", sentencias)


def actualizar_guia(parametros):
    with _pool("guia").acquire() as conexion:
        try:
            with conexion.cursor() as cur:
                cur.callproc(
                    "pkg_b3_integridad.pr_actualizar_guia_propio",
                    [
                        parametros["codigo_licencia"],
                        parametros["rtn"],
                        parametros["anios_trayectoria"],
                        parametros["tarifa_horaria"],
                        parametros["zona_asignada"],
                        parametros["acreditacion_oficial"],
                        parametros["idioma"],
                    ],
                )
            conexion.commit()
        except Exception:
            conexion.rollback()
            raise


def gestionar_credencial(codigo, nuevo_estado):
    with _pool("ente").acquire() as conexion:
        try:
            with conexion.cursor() as cur:
                cur.callproc(
                    "pkg_b3_integridad.pr_gestionar_credencial",
                    [codigo, nuevo_estado],
                )
            conexion.commit()
        except Exception:
            conexion.rollback()
            raise