@echo off
rem Fuehrt die DUnitX-Tests ohne geoeffnete IDE aus (#415).
rem Vorher Atlas.Tests fuer Win64 bauen (Projektgruppe Atlas.groupproj oder
rem pwsh Tools\Build-Test.ps1).
rem
rem   Tests\Tests.bat                    Funktionstests ohne Benchmarks
rem   Tests\Tests.bat benchmark          nur die Benchmarks (Kategorie Benchmark, #409)
rem   Tests\Tests.bat alle               Funktionstests und Benchmarks
rem   Tests\Tests.bat funktion Release   andere Konfiguration (Vorgabe Debug)
rem
rem Ergebnis als NUnit-XML in Output\Win64\<Konfiguration>\dunitx-<Art>.xml.
rem Funktionstests und "alle" fuehren danach Atlas.Plugin.Tests.exe aus (#3536: Units mit
rem ToolsAPI, Laufzeit-Packages rtl, vcl, designide; die BPLs der IDE muessen auf dem Pfad
rem liegen: Umgebungsvariable BDS, z. B. aus der RAD-Studio-Eingabeaufforderung);
rem Ergebnis in dunitx-plugin-<Art>.xml.
rem Exit-Code 0 = alles gruen, sonst der erste Exit-Code ungleich 0 von Atlas.Tests.exe
rem oder Atlas.Plugin.Tests.exe.
setlocal
set "ART=%~1"
if "%ART%"=="" set "ART=funktion"
set "KONFIG=%~2"
if "%KONFIG%"=="" set "KONFIG=Debug"
set "AUSGABE=%~dp0..\Output\Win64\%KONFIG%"
set "EXE=%AUSGABE%\Bin\Atlas.Tests.exe"
if not exist "%EXE%" (
  echo Atlas.Tests.exe fehlt: %EXE%
  echo Erst Atlas.Tests fuer Win64 in der Konfiguration %KONFIG% bauen.
  exit /b 3
)
set "FILTER="
if /i "%ART%"=="funktion" set "FILTER=--exclude:Benchmark"
if /i "%ART%"=="benchmark" set "FILTER=--include:Benchmark"
if /i not "%ART%"=="alle" if "%FILTER%"=="" (
  echo Unbekannte Art "%ART%": funktion, benchmark oder alle.
  exit /b 3
)
"%EXE%" %FILTER% --exitbehavior:Continue --xmlfile:"%AUSGABE%\dunitx-%ART%.xml"
set "FEHLER=%ERRORLEVEL%"
if /i "%ART%"=="benchmark" exit /b %FEHLER%
set "PLUGINEXE=%AUSGABE%\Bin\Atlas.Plugin.Tests.exe"
if not exist "%PLUGINEXE%" (
  echo Atlas.Plugin.Tests.exe fehlt: %PLUGINEXE%
  echo Erst Atlas.Plugin.Tests fuer Win64 in der Konfiguration %KONFIG% bauen.
  exit /b 3
)
if not "%BDS%"=="" set "PATH=%BDS%\bin64;%PATH%"
"%PLUGINEXE%" --exitbehavior:Continue --xmlfile:"%AUSGABE%\dunitx-plugin-%ART%.xml"
if errorlevel 1 if "%FEHLER%"=="0" set "FEHLER=%ERRORLEVEL%"
exit /b %FEHLER%
