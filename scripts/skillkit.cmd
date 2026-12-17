@echo off
setlocal EnableExtensions

set "SCRIPT_DIR=%~dp0"
set "SKILLKIT_PY=%SCRIPT_DIR%skillkit.py"
set "FOUND_PY="
set "USE_PY_LAUNCHER="

rem 1. Explicit override via SKILLKIT_PYTHON
if defined SKILLKIT_PYTHON (
    call :try_py "%SKILLKIT_PYTHON%"
    if defined FOUND_PY goto :run
)

rem 2. Currently active virtualenv or Conda environment
if defined VIRTUAL_ENV (
    call :try_py "%VIRTUAL_ENV%\Scripts\python.exe"
    if defined FOUND_PY goto :run
)
if defined CONDA_PREFIX (
    call :try_py "%CONDA_PREFIX%\python.exe"
    if defined FOUND_PY goto :run
)

rem 3. Windows Python Launcher (py -3) and bare-metal standard Python installs
where py.exe >nul 2>&1
if not errorlevel 1 (
    py -3 -c "import sys; raise SystemExit(0 if sys.version_info >= (3, 8) else 1)" >nul 2>&1
    if not errorlevel 1 (
        set "USE_PY_LAUNCHER=1"
        goto :run
    )
)

for %%B in ("%LOCALAPPDATA%\Programs\Python" "C:" "%ProgramFiles%" "%ProgramFiles(x86)%") do (
    if exist "%%~B" (
        for /d %%D in ("%%~B\Python3*") do (
            call :try_py "%%~D\python.exe"
            if defined FOUND_PY goto :run
        )
    )
)

rem 4. Conda / Anaconda / Miniconda / Miniforge / Mambaforge environments
rem 4a. Official Conda environments registry (~/.conda/environments.txt)
if exist "%USERPROFILE%\.conda\environments.txt" (
    for /f "usebackq delims=" %%E in ("%USERPROFILE%\.conda\environments.txt") do (
        call :try_py "%%~E\python.exe"
        if defined FOUND_PY goto :run
    )
)

rem 4b. Derive Conda root from conda.exe on PATH if available
for /f "delims=" %%C in ('where conda.exe 2^>nul') do (
    for %%R in ("%%~dpC..") do (
        call :try_conda_root "%%~fR"
        if defined FOUND_PY goto :run
    )
)

rem 4c. Common Conda installation roots (user profile, ProgramData, C/D/E drives)
for %%R in (
    "%USERPROFILE%\anaconda3"
    "%USERPROFILE%\miniconda3"
    "%USERPROFILE%\miniforge3"
    "%USERPROFILE%\mambaforge"
    "%LOCALAPPDATA%\anaconda3"
    "%LOCALAPPDATA%\miniconda3"
    "%ProgramData%\anaconda3"
    "%ProgramData%\miniconda3"
    "C:\anaconda3"
    "C:\miniconda3"
    "D:\anaconda3"
    "D:\miniconda3"
    "D:\Programs\anaconda3"
    "D:\Programs\miniconda3"
    "D:\Programs\miniforge3"
    "D:\Programs\mambaforge"
    "E:\anaconda3"
    "E:\miniconda3"
) do (
    call :try_conda_root "%%~R"
    if defined FOUND_PY goto :run
)

rem 5. Other Python managers (uv, pyenv-win, scoop)
for %%B in ("%APPDATA%\uv\python" "%LOCALAPPDATA%\uv\python" "%USERPROFILE%\.pyenv\pyenv-win\versions") do (
    if exist "%%~B" (
        for /d %%D in ("%%~B\*") do (
            call :try_py "%%~D\python.exe"
            if defined FOUND_PY goto :run
        )
    )
)
call :try_py "%USERPROFILE%\scoop\apps\python\current\python.exe"
if defined FOUND_PY goto :run

rem 6. Fallback: any remaining python3 / python on PATH (skipping Microsoft Store stubs)
for /f "delims=" %%P in ('where python3.exe 2^>nul') do (
    call :try_py "%%P"
    if defined FOUND_PY goto :run
)
for /f "delims=" %%P in ('where python.exe 2^>nul') do (
    call :try_py "%%P"
    if defined FOUND_PY goto :run
)

echo error: no usable Python 3.8+ interpreter found (checked SKILLKIT_PYTHON, active venv/conda, py launcher, bare-metal Python, Conda envs, uv, pyenv, PATH). 1>&2
echo hint: set SKILLKIT_PYTHON=^<path-to-python.exe^> to specify one explicitly. 1>&2
exit /b 127

:try_conda_root
if defined FOUND_PY exit /b 0
set "_ROOT=%~1"
if not exist "%_ROOT%" exit /b 0
if exist "%_ROOT%\envs" (
    for /d %%E in ("%_ROOT%\envs\*") do (
        call :try_py "%%~E\python.exe"
        if defined FOUND_PY exit /b 0
    )
)
call :try_py "%_ROOT%\python.exe"
exit /b 0

:try_py
if defined FOUND_PY exit /b 0
set "_CAND=%~1"
if not defined _CAND exit /b 0
if not exist "%_CAND%" exit /b 0
rem Skip Microsoft Store App Execution Alias stubs
echo "%_CAND%" | findstr /i /c:"\Microsoft\WindowsApps\" >nul 2>&1
if not errorlevel 1 exit /b 0
"%_CAND%" -c "import sys; raise SystemExit(0 if sys.version_info >= (3, 8) else 1)" >nul 2>&1
if errorlevel 1 exit /b 0
set "FOUND_PY=%_CAND%"
exit /b 0

:run
if defined USE_PY_LAUNCHER (
    py -3 "%SKILLKIT_PY%" %*
    exit /b %errorlevel%
)
"%FOUND_PY%" "%SKILLKIT_PY%" %*
exit /b %errorlevel%
