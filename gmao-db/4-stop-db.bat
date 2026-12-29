@echo off
rem Arret PROPRE de la base. A utiliser a chaque fois avant d'eteindre le PC.
"C:\xampp\mysql\bin\mysqladmin.exe" -u root shutdown
echo Base arretee proprement.
pause
