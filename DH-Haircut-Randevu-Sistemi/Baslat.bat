@echo off
cd /d "%~dp0"
where py >nul 2>nul
if %errorlevel%==0 goto use_py
where python >nul 2>nul
if %errorlevel%==0 goto use_python
where node >nul 2>nul
if %errorlevel%==0 goto use_node
echo Python 3 veya Node.js bulunamadi. README.md dosyasindaki gereksinimleri kontrol edin.
pause
exit /b 1
:use_py
py -3 app.py
goto done
:use_python
python app.py
goto done
:use_node
node --experimental-sqlite server.js
:done
