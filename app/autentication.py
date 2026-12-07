import oracledb
from werkzeug.security import check_password_hash

if __package__:
    from . import config
else:
    import config


def autenticar(usuario: str, clave: str) -> dict[str, object] | None:
    nombre_usuario = usuario.strip().lower()

    if not nombre_usuario or not clave:
        return None

    conexion = oracledb.connect(
        user=config.CUENTA_AUTENTICACION,
        password=config.CLAVE_AUTENTICACION,
        dsn=config.DSN,
    )

    try:
        with conexion.cursor() as cursor:
            cursor.execute(
                """
                SELECT id_cuenta,
                       usuario,
                       hash_clave,
                       rol,
                       tipo_documento,
                       numero_documento,
                       rif_institucion,
                       rif_comercio,
                       codigo_licencia,
                       rtn
                  FROM rutas.cuenta_aplicacion
                 WHERE usuario = :usuario
                   AND activo = 'S'
                """,
                {"usuario": nombre_usuario},
            )
            cuenta = cursor.fetchone()
    finally:
        conexion.close()

    if cuenta is None or not check_password_hash(cuenta[2], clave):
        return None

    return {
        "id_cuenta": cuenta[0],
        "usuario": cuenta[1],
        "rol": cuenta[3],
        "tipo_documento": cuenta[4],
        "numero_documento": cuenta[5],
        "rif_institucion": cuenta[6],
        "rif_comercio": cuenta[7],
        "codigo_licencia": cuenta[8],
        "rtn": cuenta[9],
    }