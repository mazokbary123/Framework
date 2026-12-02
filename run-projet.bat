@echo off
REM ==================================================================
REM  Build du Framework + de l'application, puis demarrage
REM  (MySQL XAMPP + Tomcat 10), surveillance des QR codes (Autonome)
REM  et ouverture du navigateur.
REM
REM  Usage : run.bat            build + deploiement + demarrage
REM          run.bat stop       arrete Tomcat
REM  Variables optionnelles : NO_BROWSER=1  NO_PAUSE=1  NO_QR=1
REM ==================================================================
setlocal enabledelayedexpansion
pushd "%~dp0"

REM ------------------------------------------------------------------
REM  CONFIGURATION (a adapter si besoin)
REM ------------------------------------------------------------------
set "JDK_HOME=C:\Program Files\Java\jdk-21.0.11"
set "TOMCAT_HOME=C:\Tomcat10\apache-tomcat-10.1.24"
set "MYSQL_HOME=C:\xampp\mysql"
set "XAMPP_HOME=C:\xampp"
set "DB_USER=root"
set "DB_PASSWORD="
set "HTTP_PORT=8080"

set "ROOT=%~dp0"
REM Framework : sous-dossier Framework\ (dossier Sprint) ou dossier courant (depot Git, branche Extra)
set "FW_DIR=%ROOT%Framework"
if not exist "%FW_DIR%\src\java" set "FW_DIR=%ROOT%."
set "APP_DIR=%ROOT%App-Test\S3.PROG-SYS-Servlet-main"
set "APP_NAME=hello"
set "START_PAGE=patients"
set "AUTONOME_DIR=%ROOT%Autonome"

REM ------------------------------------------------------------------
REM  JAVA 21 (Spring 7 exige Java 17+)
REM ------------------------------------------------------------------
if exist "%JDK_HOME%\bin\javac.exe" (
    set "JAVA_HOME=%JDK_HOME%"
) else (
    echo AVERTISSEMENT : "%JDK_HOME%" introuvable, utilisation de JAVA_HOME="%JAVA_HOME%".
)
if not exist "%JAVA_HOME%\bin\javac.exe" (
    echo ERREUR : aucun JDK valide. Modifiez JDK_HOME dans run.bat.
    goto :fail
)
set "JRE_HOME="
set "PATH=%JAVA_HOME%\bin;%PATH%"
set "CATALINA_HOME=%TOMCAT_HOME%"
set "CATALINA_BASE=%TOMCAT_HOME%"

if /i "%~1"=="stop" (
    call :stop_tomcat
    goto :end
)

echo.
echo ==================================================================
echo   JDK     : %JAVA_HOME%
echo   Tomcat  : %TOMCAT_HOME%
echo   App     : %APP_DIR%
echo ==================================================================

REM ==================================================================
REM  1. BUILD DU FRAMEWORK
REM ==================================================================
echo.
echo [1/6] Compilation du Framework...

set "FW_CLASSES=%FW_DIR%\out\classes"
set "FW_JAR_DIR=%FW_DIR%\out\lib"
if exist "%FW_CLASSES%" rmdir /s /q "%FW_CLASSES%"
mkdir "%FW_CLASSES%"
if not exist "%FW_JAR_DIR%" mkdir "%FW_JAR_DIR%"

dir /s /b "%FW_DIR%\src\*.java" > "%TEMP%\fw_sources.txt"
javac -encoding UTF-8 -parameters -cp "%FW_DIR%\lib\*" -d "%FW_CLASSES%" @"%TEMP%\fw_sources.txt"
set "RC=%ERRORLEVEL%"
del "%TEMP%\fw_sources.txt" 2>nul
if not "%RC%"=="0" (
    echo ERREUR : compilation du Framework echouee.
    goto :fail
)

jar cf "%FW_JAR_DIR%\framework.jar" -C "%FW_CLASSES%" .
if errorlevel 1 (
    echo ERREUR : creation de framework.jar impossible.
    goto :fail
)
echo     OK : %FW_JAR_DIR%\framework.jar

REM ==================================================================
REM  2. COPIE DU FRAMEWORK ET DE SES DEPENDANCES DANS L'APPLICATION
REM ==================================================================
echo.
echo [2/6] Copie du Framework dans %APP_DIR%\lib ...

copy /Y "%FW_JAR_DIR%\framework.jar" "%APP_DIR%\lib\Framework.jar" >nul
if errorlevel 1 (
    echo ERREUR : copie de framework.jar impossible.
    goto :fail
)
REM servlet-api.jar est fourni par Tomcat ; classgraph.jar (4.8.172) fait doublon avec classgraph-4.8.179.jar
for %%j in ("%FW_DIR%\lib\*.jar") do (
    if /i not "%%~nxj"=="servlet-api.jar" if /i not "%%~nxj"=="classgraph.jar" (
        copy /Y "%%~fj" "%APP_DIR%\lib\" >nul
    )
)
echo     OK

REM ==================================================================
REM  3. BUILD DE L'APPLICATION (WAR)
REM ==================================================================
echo.
echo [3/6] Compilation de l'application...

set "BUILD=%APP_DIR%\build"
if exist "%BUILD%" rmdir /s /q "%BUILD%"
mkdir "%BUILD%\WEB-INF\classes"
mkdir "%BUILD%\WEB-INF\lib"

dir /s /b "%APP_DIR%\src\main\java\*.java" > "%TEMP%\app_sources.txt"
javac -encoding UTF-8 -parameters -cp "%APP_DIR%\lib\*;%TOMCAT_HOME%\lib\servlet-api.jar" -d "%BUILD%\WEB-INF\classes" @"%TEMP%\app_sources.txt"
set "RC=%ERRORLEVEL%"
del "%TEMP%\app_sources.txt" 2>nul
if not "%RC%"=="0" (
    echo ERREUR : compilation de l'application echouee.
    goto :fail
)

xcopy "%APP_DIR%\src\main\webapp\*" "%BUILD%\" /E /I /Y /Q >nul
copy /Y "%APP_DIR%\web.xml" "%BUILD%\WEB-INF\" >nul
copy /Y "%APP_DIR%\applicationContext.xml" "%BUILD%\WEB-INF\" >nul
copy /Y "%APP_DIR%\lib\*.jar" "%BUILD%\WEB-INF\lib\" >nul

echo.
echo [4/6] Generation de %APP_NAME%.war...
pushd "%BUILD%"
jar cf "%APP_NAME%.war" *
popd
if not exist "%BUILD%\%APP_NAME%.war" (
    echo ERREUR : le WAR n'a pas ete genere.
    goto :fail
)
echo     OK : %BUILD%\%APP_NAME%.war

REM ==================================================================
REM  5. BASE DE DONNEES (MySQL / MariaDB XAMPP)
REM ==================================================================
echo.
echo [5/6] Base de donnees...

call :is_listening 3306
if errorlevel 1 (
    if exist "%XAMPP_HOME%\mysql_start.bat" (
        echo     Demarrage de MySQL XAMPP...
        start "MySQL XAMPP" /min /d "%XAMPP_HOME%" cmd /c "%XAMPP_HOME%\mysql_start.bat"
        call :wait_port 3306 30
        if errorlevel 1 (
            echo ERREUR : MySQL ne demarre pas. Lancez-le depuis le panneau XAMPP.
            goto :fail
        )
    ) else (
        echo ERREUR : MySQL n'ecoute pas sur 3306 et XAMPP est introuvable.
        goto :fail
    )
)
echo     MySQL actif sur le port 3306.

if exist "%MYSQL_HOME%\bin\mysql.exe" (
    if "%DB_PASSWORD%"=="" (
        "%MYSQL_HOME%\bin\mysql.exe" -u %DB_USER% < "%APP_DIR%\base.sql"
    ) else (
        "%MYSQL_HOME%\bin\mysql.exe" -u %DB_USER% -p%DB_PASSWORD% < "%APP_DIR%\base.sql"
    )
    if errorlevel 1 (
        echo AVERTISSEMENT : execution de base.sql en erreur ^(voir ci-dessus^).
    ) else (
        echo     base.sql execute : base "hopital" prete.
    )
) else (
    echo AVERTISSEMENT : mysql.exe introuvable, base.sql non execute.
)

REM ==================================================================
REM  6. DEPLOIEMENT ET DEMARRAGE DE TOMCAT
REM ==================================================================
echo.
echo [6/6] Deploiement sur Tomcat...

if not exist "%TOMCAT_HOME%\bin\catalina.bat" (
    echo ERREUR : Tomcat introuvable dans "%TOMCAT_HOME%".
    goto :fail
)

REM Arret de Tomcat s'il tourne : evite les JAR verrouilles sous Windows
call :stop_tomcat

if exist "%TOMCAT_HOME%\webapps\%APP_NAME%" rmdir /s /q "%TOMCAT_HOME%\webapps\%APP_NAME%"
if exist "%TOMCAT_HOME%\webapps\%APP_NAME%.war" del /q "%TOMCAT_HOME%\webapps\%APP_NAME%.war"
copy /Y "%BUILD%\%APP_NAME%.war" "%TOMCAT_HOME%\webapps\" >nul
if errorlevel 1 (
    echo ERREUR : copie du WAR vers Tomcat impossible.
    goto :fail
)

echo     Demarrage de Tomcat (fenetre separee)...
pushd "%TOMCAT_HOME%\bin"
call "%TOMCAT_HOME%\bin\catalina.bat" start
popd

set "URL=http://localhost:%HTTP_PORT%/%APP_NAME%/%START_PAGE%"
echo     Attente de l'application : %URL%
powershell -NoProfile -Command "$u='%URL%'; for($i=0;$i -lt 90;$i++){ try { $r=Invoke-WebRequest -UseBasicParsing -Uri $u -TimeoutSec 3; if($r.StatusCode -eq 200){ exit 0 } } catch {}; Start-Sleep -Seconds 1 }; exit 1"
if errorlevel 1 (
    echo.
    echo ERREUR : l'application ne repond pas.
    echo Consultez la fenetre Tomcat ou %TOMCAT_HOME%\logs\
    goto :fail
)

echo.
echo ==================================================================
echo   APPLICATION DEMARREE
echo     Accueil  : http://localhost:%HTTP_PORT%/%APP_NAME%/
echo     Patients : %URL%
echo     API JSON : http://localhost:%HTTP_PORT%/%APP_NAME%/api/patients
echo   Pour arreter Tomcat : %~nx0 stop
echo ==================================================================

REM QR codes automatiques : surveillance Autonome dans une fenetre separee
REM (une seule instance : si elle tourne deja, la nouvelle s'arrete aussitot)
if /i not "%NO_QR%"=="1" if exist "%AUTONOME_DIR%\run.bat" (
    echo.
    echo   QR codes : surveillance automatique lancee ^(fenetre "QR codes patients"^)
    start "QR codes patients" /d "%AUTONOME_DIR%" cmd /c "set NO_PAUSE=&& "%AUTONOME_DIR%\run.bat" --surveiller"
)

if /i not "%NO_BROWSER%"=="1" start "" "%URL%"
goto :end


REM ==================================================================
REM  FONCTIONS
REM ==================================================================

REM errorlevel 0 si le port %1 est en ecoute
:is_listening
powershell -NoProfile -Command "if (Get-NetTCPConnection -State Listen -LocalPort %~1 -ErrorAction SilentlyContinue) { exit 0 } else { exit 1 }"
exit /b %ERRORLEVEL%

REM attend que le port %1 soit en ecoute (max %2 secondes)
:wait_port
set /a "_n=0"
:wait_port_loop
call :is_listening %~1
if not errorlevel 1 exit /b 0
set /a "_n+=1"
if !_n! geq %~2 exit /b 1
ping -n 2 127.0.0.1 >nul
goto :wait_port_loop

:stop_tomcat
call :is_listening %HTTP_PORT%
if errorlevel 1 (
    echo     Tomcat n'est pas demarre.
    exit /b 0
)
echo     Arret de Tomcat...
pushd "%TOMCAT_HOME%\bin"
call "%TOMCAT_HOME%\bin\catalina.bat" stop >nul 2>&1
popd
set /a "_n=0"
:stop_wait
call :is_listening %HTTP_PORT%
if errorlevel 1 (
    echo     Tomcat arrete.
    exit /b 0
)
set /a "_n+=1"
if !_n! geq 20 (
    echo     Tomcat ne s'arrete pas, arret force du processus Java sur le port %HTTP_PORT%...
    powershell -NoProfile -Command "Get-NetTCPConnection -State Listen -LocalPort %HTTP_PORT% -ErrorAction SilentlyContinue | ForEach-Object { Stop-Process -Id $_.OwningProcess -Force -ErrorAction SilentlyContinue }"
    ping -n 3 127.0.0.1 >nul
    exit /b 0
)
ping -n 2 127.0.0.1 >nul
goto :stop_wait

:fail
echo.
echo ******** ECHEC ********
popd
endlocal
pause
exit /b 1

:end
popd
endlocal
if /i not "%NO_PAUSE%"=="1" pause
exit /b 0
