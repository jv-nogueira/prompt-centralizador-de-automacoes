@echo off
:: =============================================================================
:: Iniciar-Gestao-AD.bat  — Lançador principal do sistema Gestao-Tarefas
:: =============================================================================
::
:: COMO FUNCIONA
:: -------------
:: 1. Define a página de código UTF-8 (65001) para que acentos apareçam
::    corretamente no cmd.exe / PowerShell 5.1.
:: 2. Monta o caminho absoluto de Menu-Principal.ps1, que está dentro da
::    pasta Core\, ao lado deste .bat.
:: 3. Executa o PowerShell sem persistir alterações na ExecutionPolicy da
::    máquina (-ExecutionPolicy Bypass aplica-se apenas a esta sessão).
:: 4. Captura o código de saída do PowerShell e, se diferente de 0, exibe
::    a mensagem de erro antes de fechar a janela.
::
:: POR QUE USAR -NoProfile?
:: ------------------------
:: Perfis de usuário (.ps1 no Documents\WindowsPowerShell\) podem alterar
:: variáveis, funções e módulos de forma inesperada. -NoProfile garante que o
:: script rode em ambiente limpo, independente da máquina do técnico.
::
:: MANUTENÇÃO
:: ----------
:: - Se você renomear a pasta Core\, ajuste a variável MENU_PS1 abaixo.
:: - Se quiser ver a janela sempre fechar sem mensagem de erro, remova o bloco
::   "if not ... EXIT_CODE" ao final.
:: - Não altere a linha "chcp 65001" — sem ela, caracteres especiais podem
::   aparecer como "?" ou símbolos incorretos no console.
::
:: COMPATIBILIDADE
:: ---------------
:: Testado com PowerShell 5.1 no Windows 10/11.
:: Funciona em unidades de rede (ex.: I:\Equipe\Scripts\Gestao-Tarefas).
:: =============================================================================

chcp 65001 >nul

:: Captura o diretório onde este .bat está localizado (sempre com barra no fim).
:: %~dp0 é uma variável especial do cmd que contém o caminho do .bat em execução.
set "SCRIPT_DIR=%~dp0"

:: Caminho para o menu principal. O menu está em Core\ para manter o núcleo
:: separado das opções. Ajuste apenas esta linha se mudar a localização.
set "MENU_PS1=%SCRIPT_DIR%Core\Menu-Principal.ps1"

:: Muda para o diretório do script para que caminhos relativos dentro do PS1
:: funcionem mesmo quando o usuário clica no .bat de outra pasta.
pushd "%SCRIPT_DIR%" >nul 2>&1

:: Verifica se o menu existe antes de tentar executar. Isso evita a mensagem
:: confusa "O arquivo não existe" que o PowerShell exibiria de outra forma.
if not exist "%MENU_PS1%" (
    echo.
    echo [ERRO] Nao foi possivel localizar o arquivo do menu:
    echo   "%MENU_PS1%"
    echo.
    echo Verifique se a pasta Core\ esta no mesmo diretorio que este .bat
    echo e se o arquivo Menu-Principal.ps1 esta dentro dela.
    echo.
    pause
    popd >nul 2>&1
    exit /b 1
)

:: Executa o menu. As flags utilizadas:
::   -NoProfile       : ignora o perfil do usuário (ambiente limpo)
::   -ExecutionPolicy Bypass : permite rodar scripts não assinados SÓ nesta sessão
::   -File            : modo de execução de arquivo (não interpreta como comando)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%MENU_PS1%"
set "EXIT_CODE=%errorlevel%"

:: Restaura o diretório anterior após a execução.
popd >nul 2>&1

:: Se o PowerShell saiu com código diferente de 0, algo deu errado.
:: O código 1 indica erro tratado (exceção capturada no catch do menu).
:: Outros códigos podem indicar falha ao carregar módulo, etc.
if not "%EXIT_CODE%"=="0" (
    echo.
    echo [ERRO] O menu encerrou com erro ^(codigo %EXIT_CODE%^).
    echo.
    echo Dica: Execute este .bat pelo prompt de comando para ver a mensagem
    echo de erro completa antes desta tela fechar.
    echo.
    pause
    exit /b %EXIT_CODE%
)