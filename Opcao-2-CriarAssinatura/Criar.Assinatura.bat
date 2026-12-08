@echo off
:: =============================================================================
:: Criar.Assinatura.bat  —  Lancador da assinatura de e-mail
:: =============================================================================
::
:: COMO FUNCIONA
:: -------------
:: Executa Assinatura.ps1 que esta na mesma pasta que este .bat.
:: %~dp0 resolve para o diretorio deste arquivo, garantindo que o PS1 encontre
:: a imagem template (Assinatura2024.png) e a fonte (Aller_Rg.ttf) localmente.
::
:: USO DUPLO
:: ----------
:: 1. Clique duplo pelo usuario/tecnico (uso direto via Windows Explorer).
:: 2. Chamado por Criar-AssinaturaEmail.ps1 quando o operador escolhe Opcao 2.
::
:: MANUTENCAO
:: ----------
:: Se voce renomear Assinatura.ps1, atualize o nome nesta linha.
:: Nao altere a flag -ExecutionPolicy Bypass sem entender as implicacoes de
:: seguranca — ela so se aplica a esta sessao do PowerShell.
:: =============================================================================

chcp 65001 >nul
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Assinatura.ps1"
exit /b %ERRORLEVEL%