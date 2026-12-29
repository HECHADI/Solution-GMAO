@echo off
rem A lancer UNE SEULE FOIS : cree un dossier data neuf dans gmao-db\data
set "HERE=%~dp0"
if exist "%HERE%data\mysql" (
  echo Le dossier data existe deja. Rien a faire.
  pause & exit /b
)
"C:\xampp\mysql\bin\mysql_install_db.exe" --datadir="%HERE%data"
echo.
echo Termine. Lance maintenant 2-start-db.bat
pause
