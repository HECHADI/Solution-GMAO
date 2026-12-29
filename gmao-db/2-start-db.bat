@echo off
rem Demarre la base. Laisse cette fenetre OUVERTE tant que tu travailles.
rem MySQL de XAMPP doit etre ARRETE (meme port 3306).
title GMAO - Base de donnees
"C:\xampp\mysql\bin\mysqld.exe" --defaults-file="%~dp0my.ini" --console
pause
