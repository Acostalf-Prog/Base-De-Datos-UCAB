<#
=====================================================================
RutasVenezuela - Segunda Entrega - Sistemas de Bases de Datos (UCAB)
Script 93 - Instalacion del entorno Oracle en una maquina nueva
Autoria: Manuel Enrique De Ponte

Que hace (en este orden, sin intervencion):
  1. Comprueba que Docker este instalado y activo.
  2. Crea (o reutiliza) el contenedor Oracle Database Free con la base FREEPDB1.
  3. Espera a que Oracle este listo y crea el usuario dueno del esquema: RUTAS.
  4. Copia la carpeta db/ del repositorio al contenedor.
  5. Ejecuta db/run_all.sql como RUTAS (DDL, FK cruzadas, PL/SQL y datos).
  6. Ejecuta los tres scripts 06 como SYSTEM, en el orden del equipo: Manuel -> Pablo -> Alonso.
  7. Ejecuta el script 92 como RUTAS (cuentas de inicio de sesion de la aplicacion).
  8. Verifica el resultado y muestra el comando para arrancar la aplicacion.

Claves: se piden por pantalla (sin eco) y NO se guardan en ningun archivo ni en el historial.
  - Clave de SYSTEM (administrador de Oracle).
  - Clave de RUTAS (dueno del esquema).
  - Clave de las cuentas APP_* (Enter = clave de demostracion Rutas_App_2026, la que la
    aplicacion usa por defecto; si pone otra, arranque la aplicacion con RUTAS_CLAVE_APP).

Uso (desde PowerShell, en la carpeta del repositorio):
    powershell -ExecutionPolicy Bypass -File .\db\manuel\93_manuel_instalar_entorno.ps1
Opciones:
    -Contenedor oracle-rutas   nombre del contenedor
    -Puerto 1521               puerto de la maquina para Oracle
    -Imagen gvenzl/oracle-free:23-slim

Es re-ejecutable: si el contenedor y el esquema existen, los reutiliza y reconstruye las tablas.
=====================================================================
#>
param(
    [string]$Contenedor = "oracle-rutas",
    [int]$Puerto = 1521,
    [string]$Imagen = "gvenzl/oracle-free:23-slim"
)

$ErrorActionPreference = "Continue"   # Windows PowerShell 5.1 trata el stderr de docker como error si es "Stop"
$OutputEncoding = New-Object System.Text.UTF8Encoding($false)
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)

$RaizRepo = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
$CarpetaDb = Join-Path $RaizRepo "db"
$Servicio = "localhost:1521/FREEPDB1"        # visto desde DENTRO del contenedor
$Bitacora = Join-Path $env:TEMP ("rutas_instalacion_{0}.log" -f (Get-Date -Format "yyyyMMdd_HHmmss"))
$DirCont = "/tmp/db_inst"

function Titulo($t) { Write-Host ""; Write-Host "=== $t ===" -ForegroundColor Cyan }
function Fallar($t) { Write-Host ""; Write-Host "ERROR: $t" -ForegroundColor Red; exit 1 }

function Pedir-Clave($texto, $defecto) {
    while ($true) {
        $s = Read-Host -Prompt $texto -AsSecureString
        $p = [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($s))
        if ([string]::IsNullOrEmpty($p) -and $defecto) { return $defecto }
        if ($p.Length -lt 8) { Write-Host "  Use al menos 8 caracteres." -ForegroundColor Yellow; continue }
        if ($p -match "[\s`"'@/\\;&]") { Write-Host "  No use espacios ni los caracteres  `" ' @ / \ ; &" -ForegroundColor Yellow; continue }
        return $p
    }
}

# Ejecuta un guion SQL en sqlplus dentro del contenedor. Las claves viajan por la entrada estandar
# (no aparecen en la lista de procesos ni en argumentos).
function Invoke-Sql($usuario, $clave, $cuerpo, $dir = "/tmp") {
    $guion = "SET DEFINE ON`nSET VERIFY OFF`nSET SERVEROUTPUT ON SIZE UNLIMITED`nWHENEVER SQLERROR CONTINUE`n" +
             "CONNECT $usuario/`"$clave`"@//$Servicio`n$cuerpo`nEXIT`n"
    $salida = $guion | docker exec -i -w $dir -e NLS_LANG=.AL32UTF8 $Contenedor sqlplus -s /nolog 2>&1
    $salida | ForEach-Object { "$_" } | Tee-Object -FilePath $Bitacora -Append | Write-Host
    return ($salida | ForEach-Object { "$_" })
}

# ---------------------------------------------------------------- 0. datos
Titulo "RutasVenezuela - instalacion del entorno Oracle"
Write-Host "Repositorio: $RaizRepo"
Write-Host "Contenedor : $Contenedor (puerto $Puerto)   Imagen: $Imagen"
foreach ($f in @("run_all.sql", "manuel\06_manuel_seguridad.sql", "pablo\06_pablo_seguridad.sql",
                 "alonso\06_alonso_seguridad.sql", "manuel\92_manuel_cuentas_aplicacion.sql")) {
    if (-not (Test-Path (Join-Path $CarpetaDb $f))) { Fallar "Falta db\$f. Ejecute el script desde un clon completo del repositorio." }
}

# ---------------------------------------------------------------- 1. Docker
Titulo "1/8 Docker"
if (-not (Get-Command docker -ErrorAction SilentlyContinue)) { Fallar "Docker no esta instalado. Instale Docker Desktop y vuelva a ejecutar." }
docker info 2>&1 | Out-Null
if ($LASTEXITCODE -ne 0) { Fallar "Docker no esta activo. Abra Docker Desktop, espere a que diga 'running' y vuelva a ejecutar." }
Write-Host "Docker activo."

$ClaveSystem = Pedir-Clave "Clave de SYSTEM (Oracle)" $null
$ClaveRutas  = Pedir-Clave "Clave del esquema RUTAS" $null
$ClaveApp    = Pedir-Clave "Clave de las cuentas APP_* (Enter = demostracion Rutas_App_2026)" "Rutas_App_2026"

# ---------------------------------------------------------------- 2. contenedor
Titulo "2/8 Contenedor Oracle"
$existe = docker ps -a --filter "name=^/$Contenedor$" --format "{{.Names}}"
if ($existe) {
    $corre = docker ps --filter "name=^/$Contenedor$" --format "{{.Names}}"
    if (-not $corre) { Write-Host "Iniciando el contenedor existente..."; docker start $Contenedor 2>&1 | Out-Null }
    else { Write-Host "Reutilizando el contenedor en ejecucion." }
} else {
    Write-Host "Creando el contenedor (la primera vez descarga la imagen, puede tardar varios minutos)..."
    $env:ORACLE_PASSWORD = $ClaveSystem
    try { docker run -d --name $Contenedor -p "${Puerto}:1521" -e ORACLE_PASSWORD $Imagen 2>&1 | Out-Null }
    finally { Remove-Item Env:\ORACLE_PASSWORD -ErrorAction SilentlyContinue }
    if ($LASTEXITCODE -ne 0) { Fallar "No se pudo crear el contenedor (puerto $Puerto ocupado o imagen inaccesible). Pruebe con -Puerto 1522." }
}

# ---------------------------------------------------------------- 3. espera + usuario RUTAS
Titulo "3/8 Esperando a Oracle y creando el usuario RUTAS"
$listo = $false
for ($i = 0; $i -lt 90; $i++) {
    $logs = (docker logs --tail 200 $Contenedor 2>&1 | ForEach-Object { "$_" }) -join "`n"
    if ($logs -match "DATABASE IS READY TO USE") { $listo = $true; break }
    Start-Sleep -Seconds 5
    if ($i % 6 -eq 5) { Write-Host "  ...sigue iniciando (puede tardar hasta 5 minutos la primera vez)" }
}
if (-not $listo) { Fallar "Oracle no quedo listo a tiempo. Revise: docker logs $Contenedor" }
Write-Host "Oracle listo."

$crear = @"
DECLARE n NUMBER;
BEGIN
  SELECT COUNT(*) INTO n FROM dba_users WHERE username = 'RUTAS';
  IF n = 0 THEN EXECUTE IMMEDIATE 'CREATE USER rutas IDENTIFIED BY "$ClaveRutas"';
  ELSE EXECUTE IMMEDIATE 'ALTER USER rutas IDENTIFIED BY "$ClaveRutas"';
  END IF;
END;
/
GRANT CREATE SESSION, DB_DEVELOPER_ROLE, UNLIMITED TABLESPACE TO rutas;
"@
$r = Invoke-Sql "system" $ClaveSystem $crear
if (($r -join "`n") -match "ORA-01017") { Fallar "La clave de SYSTEM no coincide con la del contenedor existente." }

# ---------------------------------------------------------------- 4. copiar db/
Titulo "4/8 Copiando db/ al contenedor"
docker exec -u root $Contenedor bash -c "rm -rf $DirCont && mkdir -p $DirCont" 2>&1 | Out-Null
docker cp "$CarpetaDb\." "${Contenedor}:$DirCont" 2>&1 | Out-Null
if ($LASTEXITCODE -ne 0) { Fallar "No se pudo copiar la carpeta db al contenedor." }
docker exec -u root $Contenedor chmod -R a+rX $DirCont 2>&1 | Out-Null
Write-Host "Copiado a $DirCont."

# ---------------------------------------------------------------- 5. run_all
Titulo "5/8 run_all.sql como RUTAS (tablas, FK, PL/SQL y datos)"
$r5 = Invoke-Sql "rutas" $ClaveRutas "@run_all.sql" $DirCont
$conteo = Invoke-Sql "rutas" $ClaveRutas "SET HEADING OFF FEEDBACK OFF PAGESIZE 0`nSELECT 'TABLAS=' || COUNT(*) FROM user_tables;" $DirCont
$nTablas = 0
if (($conteo -join " ") -match "TABLAS=(\d+)") { $nTablas = [int]$Matches[1] }
if (($r5 -join "`n") -match "SP2-0310" -or $nTablas -eq 0) {
    Fallar "run_all.sql no pudo ejecutarse completo (tablas creadas: $nTablas). Revise la bitacora: $Bitacora"
}
Write-Host ("run_all.sql termino: {0} tablas en el esquema RUTAS." -f $nTablas) -ForegroundColor Green

# ---------------------------------------------------------------- 6. seguridad
Titulo "6/8 Scripts 06 como SYSTEM (Manuel -> Pablo -> Alonso)"
$seguridad = @(
    @{ ruta = "manuel/06_manuel_seguridad.sql"; patron = '(?im)^\s*DEFINE\s+clave_demo\s*=.*$'; nuevo = "DEFINE clave_demo = $ClaveApp" },
    @{ ruta = "pablo/06_pablo_seguridad.sql";   patron = $null; nuevo = $null },
    @{ ruta = "alonso/06_alonso_seguridad.sql"; patron = '(?im)^\s*DEFINE\s+CLAVE_DEMO\s*=.*$'; nuevo = "DEFINE CLAVE_DEMO = `"$ClaveApp`"" }
)
$r6 = @()
foreach ($s in $seguridad) {
    $objetivo = "$DirCont/$($s.ruta)"
    if ($s.patron -and $ClaveApp -ne "Rutas_App_2026") {
        # copia temporal con la clave elegida; se borra enseguida (nunca queda en el repositorio)
        $texto = [IO.File]::ReadAllText((Join-Path $CarpetaDb ($s.ruta -replace "/", "\")))
        $texto = [regex]::Replace($texto, $s.patron, $s.nuevo)
        $tmp = Join-Path $env:TEMP "tmp_seguridad.sql"
        [IO.File]::WriteAllText($tmp, $texto, (New-Object System.Text.UTF8Encoding($false)))
        $objetivo = "$DirCont/tmp_seguridad.sql"
        docker cp $tmp "${Contenedor}:$objetivo" 2>&1 | Out-Null
        docker exec -u root $Contenedor chmod a+r $objetivo 2>&1 | Out-Null
        Remove-Item $tmp -Force
    }
    Write-Host "--- $($s.ruta)" -ForegroundColor DarkCyan
    $r6 += Invoke-Sql "system" $ClaveSystem "@$objetivo"
    docker exec -u root $Contenedor rm -f "$DirCont/tmp_seguridad.sql" 2>&1 | Out-Null
}

# ---------------------------------------------------------------- 7. cuentas
Titulo "7/8 Script 92 como RUTAS (cuentas de inicio de sesion)"
$r7 = Invoke-Sql "rutas" $ClaveRutas "@$DirCont/manuel/92_manuel_cuentas_aplicacion.sql"

# ---------------------------------------------------------------- 8. verificacion
Titulo "8/8 Verificacion"
$verif = @"
SET LINESIZE 160
SET PAGESIZE 50
COLUMN componente FORMAT A52
SELECT 'Violaciones de integridad Bloque 1 (debe ser 0)' AS componente, COUNT(*) AS valor FROM rutas.v_b1_violaciones
UNION ALL SELECT 'Violaciones de integridad Bloque 2 (debe ser 0)', COUNT(*) FROM rutas.v_b2_violaciones
UNION ALL SELECT 'Cuentas de aplicacion (debe ser 12)', COUNT(*) FROM rutas.cuenta_aplicacion
UNION ALL SELECT 'Cuentas Oracle APP_* abiertas (debe ser 7)', COUNT(*) FROM dba_users WHERE username LIKE 'APP\_%' ESCAPE '\' AND account_status = 'OPEN'
UNION ALL SELECT 'Tablas del esquema RUTAS', COUNT(*) FROM dba_tables WHERE owner = 'RUTAS'
UNION ALL SELECT 'Objetos INVALIDOS en RUTAS (debe ser 0)', COUNT(*) FROM dba_objects WHERE owner = 'RUTAS' AND status = 'INVALID';
"@
$rv = Invoke-Sql "system" $ClaveSystem $verif

$todo = @($r5) + @($r6) + @($r7)
$problemas = $todo | Where-Object { $_ -match "ORA-\d{5}|SP2-\d{4}|PLS-\d{5}" }
Write-Host ""
if ($problemas) {
    Write-Host ("Mensajes de error detectados durante la instalacion: {0} (revise si son esperados)" -f @($problemas).Count) -ForegroundColor Yellow
    $problemas | Select-Object -First 15 | ForEach-Object { Write-Host "  $_" -ForegroundColor Yellow }
} else {
    Write-Host "Sin mensajes ORA-/SP2-/PLS- en toda la instalacion." -ForegroundColor Green
}
Write-Host "Bitacora completa: $Bitacora"

$clave = -join ((48..57) + (65..90) + (97..122) | Get-Random -Count 40 | ForEach-Object { [char]$_ })
Titulo "Para arrancar la aplicacion (PowerShell, en esta misma maquina)"
Write-Host "cd `"$RaizRepo\app`""
Write-Host "python -m pip install -r requirements.txt"
Write-Host "`$env:RUTAS_SECRET_KEY = `"$clave`""
Write-Host "`$env:RUTAS_DSN = `"localhost:$Puerto/FREEPDB1`""
if ($ClaveApp -ne "Rutas_App_2026") { Write-Host "`$env:RUTAS_CLAVE_APP = `"<la clave de cuentas APP_* que acaba de elegir>`"" }
Write-Host "python run_app.py"
Write-Host "Luego abra http://127.0.0.1:5002/  (usuarios de demostracion: ver db/manuel/92_manuel_cuentas_aplicacion.sql; clave RutasDemo2026)"
