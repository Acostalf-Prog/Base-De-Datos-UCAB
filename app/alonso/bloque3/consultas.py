"""
Consultas mínimas del módulo Bloque 3.
"""

from . import db


def listar_comercios(rol):
    return db.consultar(
        rol,
        """
        SELECT rif_comercio,
               razon_social,
               categoria_comercial,
               permiso_sanitario,
               aforo
          FROM vw_comercio_publico
         ORDER BY razon_social
        """,
    )


def listar_instituciones(rol):
    return db.consultar(
        rol,
        """
        SELECT rif_institucion,
               denominacion_oficial,
               decreto_adscripcion,
               nivel_territorial_competencia,
               nombre_funcionario_enlace
          FROM institucion
         ORDER BY denominacion_oficial
        """,
    )


def listar_experiencias(rol):
    return db.consultar(
        rol,
        """
        SELECT titulo,
               fecha_activacion,
               fecha_vencimiento,
               porcentaje_descuento,
               cupo_maximo,
               codigo_promocional,
               precio_total,
               descripcion,
               rif_comercio,
               nombre_estado,
               nombre_municipio,
               nombre_ruta,
               codigo_licencia,
               rtn
          FROM experiencia_promocional
         ORDER BY fecha_activacion DESC, titulo
        """,
    )


def listar_visitantes(rol):
    return db.consultar(
        rol,
        """
        SELECT tipo_documento,
               numero_documento,
               nombres,
               apellidos,
               pais_origen,
               idioma_nativo,
               grupo_sanguineo,
               telefono_emergencia
          FROM visitante
         ORDER BY apellidos, nombres
        """,
    )


def listar_guias(rol):
    return db.consultar(
        rol,
        """
        SELECT codigo_licencia,
               rtn,
               anios_trayectoria,
               tarifa_horaria,
               zona_asignada,
               acreditacion_oficial
          FROM guia_o_baquiano
         ORDER BY codigo_licencia, rtn
        """,
    )