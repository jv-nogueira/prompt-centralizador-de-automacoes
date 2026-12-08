@echo off
:: Lancador opcional para abrir o submenu de proxy sem passar pelo menu principal.
:: O arquivo PowerShell agora define funcoes; por isso este BAT faz dot-sourcing
:: e chama Invoke-MenuProxy explicitamente.
chcp 65001 >nul

:: %~dp0 resolve esta pasta mesmo se o BAT for iniciado de outro diretorio.
set "SCRIPT_PATH=%~dp0scripts\menu-proxy.ps1"

:: Interrompe com mensagem clara se o script de menu tiver sido movido ou removido.
if not exist "%SCRIPT_PATH%" (
  echo Erro: arquivo nao encontrado em "%SCRIPT_PATH%".
  pause
  exit /b 1
)

:: Usar a variavel de ambiente evita problemas com espacos no caminho do projeto.
:: -NoProfile evita que perfis locais interfiram; Bypass vale somente neste processo.
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command ". $env:SCRIPT_PATH; Invoke-MenuProxy"
set "EXIT_CODE=%errorlevel%"

:: Preserva o codigo de erro do PowerShell para facilitar diagnostico no CMD.
if not "%EXIT_CODE%"=="0" (
  echo.
  echo Erro ao executar o menu de proxy. Codigo: %EXIT_CODE%
  pause
  exit /b %EXIT_CODE%
)