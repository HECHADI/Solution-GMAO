@echo off
rem Recree la base gmao (ATTENTION : efface la base gmao existante)
"C:\xampp\mysql\bin\mysql.exe" -u root --default-character-set=utf8mb4 < "%~dp0sql\gmao_reconstruction_complete.sql"
if errorlevel 1 (echo ERREUR pendant l'import) else (echo Import termine : compte alice@gmao.fr / Password123)
pause
