@echo off
rem Revisor verification: build the C++ version (native/) in Release and run every ctest.
rem Usage: scripts\verify.cmd   (builds into build-verify\ at the repository root)
setlocal
set "ROOT=%~dp0.."
set "BUILD=%ROOT%\build-verify"

cmake -S "%ROOT%\native" -B "%BUILD%" -G "Visual Studio 17 2022" -A x64 || exit /b 1
cmake --build "%BUILD%" --config Release -j 8 || exit /b 1
ctest --test-dir "%BUILD%" -C Release -j8 --timeout 600 --output-on-failure || exit /b 1
