@echo off
cd /d "%~dp0"
if not exist .venv\Scripts\python.exe (
  py -3.11 -m venv .venv || python -m venv .venv || goto son
)
where ffmpeg >nul 2>&1
if errorlevel 1 (
  .venv\Scripts\python.exe -c "import imageio_ffmpeg" || .venv\Scripts\python.exe -m pip install imageio-ffmpeg==0.6.0 || goto son
)
.venv\Scripts\python.exe kayit.py tara || goto son
.venv\Scripts\python.exe kayit.py etiket || goto son
.venv\Scripts\python.exe kayit.py kontrol
:son
pause
