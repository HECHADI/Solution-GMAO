@echo off
rem Applique le patch de cloture mobile (photos, checklist) SANS effacer la base.
rem Rejouable sans risque. La base doit etre demarree (2-start-db.bat).
"C:\xampp\mysql\bin\mysql.exe" -u root --default-character-set=utf8mb4 < "%~dp0sql\patch_mobile_cloture.sql"
if errorlevel 1 (echo ERREUR pendant le patch) else (echo Patch mobile applique)
pause
