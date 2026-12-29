@echo off
rem OPTIONNEL : interventions de test datees d'aujourd'hui + stock pour bob et clara.
rem Rejouable (remplace les interventions "[Test mobile]"). Necessite 5-patch-mobile.bat.
"C:\xampp\mysql\bin\mysql.exe" -u root --default-character-set=utf8mb4 < "%~dp0sql\donnees_test_mobile.sql"
if errorlevel 1 (echo ERREUR pendant l'import des donnees de test) else (echo Donnees de test mobile importees)
pause
