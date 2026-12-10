@echo off
title SmartAgri - Serveur

echo.
echo  =============================================
echo    SmartAgri - Demarrage
echo  =============================================
echo.

:: ── Aller dans le dossier backend ──────────────────────────────
cd /d "%~dp0backend"
if errorlevel 1 (
    echo [ERREUR] Impossible d'acceder au dossier backend.
    echo Verifiez que le dossier "backend" existe dans le meme dossier que ce fichier.
    pause
    exit /b 1
)

echo  Dossier : %CD%
echo.

:: ── Verifier Python ────────────────────────────────────────────
python --version 2>nul
if errorlevel 1 (
    echo [ERREUR] Python n'est pas installe ou pas dans le PATH.
    echo Telechargez Python sur : https://www.python.org/downloads/
    echo Cochez "Add Python to PATH" lors de l'installation.
    pause
    exit /b 1
)

:: ── Creer .env si absent ───────────────────────────────────────
if not exist ".env" (
    echo  Creation du fichier .env...
    copy ".env.example" ".env" >nul 2>&1
    echo  Fichier .env cree.
)

:: ── Installer les dependances ──────────────────────────────────
echo  Installation des dependances (patience)...
python -m pip install -r requirements.txt --quiet --no-warn-script-location
if errorlevel 1 (
    echo [ERREUR] L'installation des dependances a echoue. Verifiez votre connexion Internet.
    pause
    exit /b 1
)
echo  Dependances OK.
echo.

:: ── Demarrer l'interface web dans une seconde fenetre ──────────
start "SmartAgri - Interface web" /min python -m http.server 5500 --bind 127.0.0.1 --directory "%~dp0frontend"

echo  -----------------------------------------------
echo   Interface     : http://127.0.0.1:5500/login/index.html
echo   Serveur       : http://127.0.0.1:8000
echo   Documentation : http://127.0.0.1:8000/docs
echo   Compte demo   : demo@smartagri.com
echo   Mot de passe  : Demo1234!
echo  -----------------------------------------------
echo.
echo  Appuyez sur CTRL+C pour arreter le serveur.
echo.

:: Ouvre le navigateur quelques secondes apres le demarrage du serveur
start "" /b cmd /c "timeout /t 4 /nobreak >nul & start http://127.0.0.1:5500/login/index.html"

python -m uvicorn main:app --reload --host 127.0.0.1 --port 8000 --no-server-header

if errorlevel 1 (
    echo.
    echo [ERREUR] Le serveur a rencontre un probleme.
    echo Verifiez les messages ci-dessus pour plus de details.
)

echo.
pause
