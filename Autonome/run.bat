@echo off
REM ==================================================================
REM  Autonome - verification / generation des QR codes des patients
REM  Usage : run.bat [--force] [--nettoyer] [--api URL] [--cdn DOSSIER]
REM  Prerequis : l'application doit tourner (run.bat a la racine)
REM ==================================================================
setlocal
pushd "%~dp0"

set "VENV=%~dp0.venv"

if not exist "%VENV%\Scripts\python.exe" (
    echo Creation de l'environnement Python .venv ...
    py -3 -m venv "%VENV%"
    if errorlevel 1 (
        echo ERREUR : impossible de creer le venv. Python 3 est-il installe ^(commande py^) ?
        goto :fail
    )
)

"%VENV%\Scripts\python.exe" -c "import qrcode, cv2, numpy" >nul 2>&1
if errorlevel 1 (
    echo Installation des dependances ...
    "%VENV%\Scripts\python.exe" -m pip install --disable-pip-version-check --retries 10 --timeout 60 -q -r "%~dp0requirements.txt"
    if errorlevel 1 (
        echo ERREUR : installation des dependances echouee.
        goto :fail
    )
)

"%VENV%\Scripts\python.exe" "%~dp0qrcode_patients.py" %*
set "RC=%ERRORLEVEL%"

popd
endlocal & set "RC=%RC%"
if /i not "%NO_PAUSE%"=="1" pause
exit /b %RC%

:fail
popd
endlocal
if /i not "%NO_PAUSE%"=="1" pause
exit /b 1
