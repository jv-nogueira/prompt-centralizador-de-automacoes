# =============================================================================
# Menu-Principal.ps1 - Orquestrador do sistema Gestao-Tarefas
# =============================================================================
#
# RESPONSABILIDADE
# ----------------
# Carrega os modulos por caminhos relativos ao proprio arquivo e direciona cada
# opcao para seu ponto de entrada. Nenhuma funcao de negocio vive neste menu.
#
# MANUTENCAO
# ----------
# Ao adicionar uma opcao, inclua seu script em $modulos, valide seus comandos
# em $dependencias e crie uma nova entrada no switch abaixo.
# =============================================================================

# Erros inesperados devem ser capturados e exibidos sem fechar o menu.
$ErrorActionPreference = 'Stop'

# Como este menu fica em Core\, sua pasta pai e a raiz do projeto. Usar
# $PSScriptRoot mantem os caminhos validos em unidade local ou de rede (I:\...).
$raizProjeto = Split-Path -Parent $PSScriptRoot

# Esta lista representa a ordem de carregamento. Helpers sao carregados antes
# das opcoes para que suas funcoes estejam disponiveis ao executar o menu.
$modulos = @(
    (Join-Path $raizProjeto 'Compartilhados\AD-Helpers.ps1')
    (Join-Path $raizProjeto 'Compartilhados\Password-Helpers.ps1')
    (Join-Path $raizProjeto 'Opcao-1-ConsultarRenovarLogin\Consultar-RenovarLogin.ps1')
    (Join-Path $raizProjeto 'Opcao-2-CriarAssinatura\Criar-AssinaturaEmail.ps1')
    (Join-Path $raizProjeto 'Opcao-3-GeradorSenha\Gerador-SenhaAD.ps1')
    (Join-Path $raizProjeto 'Opcao-4-ConfigurarProxy\scripts\menu-proxy.ps1')
)

try {
    # Falhar durante a inicializacao e mais claro do que abrir um menu que nao
    # consegue executar uma opcao por arquivo ausente ou erro de sintaxe.
    foreach ($modulo in $modulos) {
        if (-not (Test-Path -LiteralPath $modulo -PathType Leaf)) {
            throw "Modulo nao encontrado: $modulo"
        }

        . $modulo
    }
}
catch {
    # Environment.Exit evita o codigo 255 que pode resultar de "exit 1" em
    # determinados hosts do Windows PowerShell 5.1 quando um catch falha.
    Write-Host "`n[ERRO] Nao foi possivel carregar o sistema: $($_.Exception.Message)" -ForegroundColor Red
    [Environment]::Exit(1)
}

# Verificar dependencias antes de chamar cada ponto de entrada informa ao
# mantenedor exatamente qual funcao ou helper precisa ser restaurado.
$dependenciasOpcao1 = @(
    'Initialize-ActiveDirectory'
    'Read-ContaADSelecionada'
    'Show-ContaAD'
    'Read-EscolhaSimNao'
    'Read-EscolhaTrocaNoProximoLogon'
    'Test-SecureStringIgual'
    'Read-SenhaManualConfirmada'
    'Read-SenhaParaRedefinicao'
    'Invoke-RedefinirSenhaAD'
    'Invoke-ConsultarRenovarLogin'
    'New-ConfiguracaoSenhaPadrao'
    'New-SenhaTemporaria'
)
$dependenciasOpcao2 = @(
    'Invoke-CriarAssinaturaEmail'
)
$dependenciasOpcao3 = @(
    'Read-ComprimentoSenha'
    'Read-CategoriaSenha'
    'Format-ResumoConfiguracaoSenha'
    'Read-ConfiguracaoSenha'
    'Invoke-GeradorSenha'
    'New-ConfiguracaoSenhaPadrao'
    'New-SenhaTemporaria'
    'Get-IndiceAleatorioSeguro'
    'Get-CaractereAleatorioSeguro'
)
$dependenciasOpcao4 = @(
    'Get-TargetProxyRegistryPath'
    'Set-ProxyRegistryValue'
    'Invoke-MenuProxy'
)

# O loop principal permanece vivo ate o operador escolher explicitamente sair.
while ($true) {
    Clear-Host
    Write-Host '========================================' -ForegroundColor Cyan
    Write-Host '       GESTAO DE TAREFAS - MENU' -ForegroundColor Cyan
    Write-Host '========================================' -ForegroundColor Cyan
    Write-Host '[1] Consultar login de rede'
    Write-Host '[2] Criar assinatura de e-mail'
    Write-Host '[3] Gerar senha aleatoria'
    Write-Host '[4] Configurar proxy'
    Write-Host '[0] Sair'

    $opcao = (Read-Host "`nEscolha uma opcao").Trim()
    if ($opcao -eq '0') {
        break
    }

    try {
        switch ($opcao) {
            '1' {
                # Esta opcao consulta e pode alterar uma conta; RSAT so e
                # inicializado dentro do respectivo fluxo de AD.
                $faltantes = @($dependenciasOpcao1 | Where-Object {
                    -not (Get-Command $_ -CommandType Function -ErrorAction SilentlyContinue)
                })

                if ($faltantes.Count -gt 0) {
                    Write-Host "`n[ERRO] A Opcao 1 esta incompleta. Funcoes ausentes: $($faltantes -join ', ')." -ForegroundColor Red
                }
                else {
                    Invoke-ConsultarRenovarLogin
                }
            }
            '2' {
                # A verificacao evita invocar um modulo de assinatura ausente.
                $faltantes = @($dependenciasOpcao2 | Where-Object {
                    -not (Get-Command $_ -CommandType Function -ErrorAction SilentlyContinue)
                })

                if ($faltantes.Count -gt 0) {
                    Write-Host "`n[ERRO] A Opcao 2 esta incompleta. Funcoes ausentes: $($faltantes -join ', ')." -ForegroundColor Red
                }
                else {
                    Invoke-CriarAssinaturaEmail
                }
            }
            '3' {
                $faltantes = @($dependenciasOpcao3 | Where-Object {
                    -not (Get-Command $_ -CommandType Function -ErrorAction SilentlyContinue)
                })

                if ($faltantes.Count -gt 0) {
                    Write-Host "`n[ERRO] A Opcao 3 esta incompleta. Funcoes ausentes: $($faltantes -join ', ')." -ForegroundColor Red
                }
                else {
                    Invoke-GeradorSenha
                }
            }
            '4' {
                # O submenu de proxy e carregado como modulo; sua opcao 5 retorna
                # desta funcao ao menu principal sem encerrar o processo PowerShell.
                $faltantes = @($dependenciasOpcao4 | Where-Object {
                    -not (Get-Command $_ -CommandType Function -ErrorAction SilentlyContinue)
                })

                if ($faltantes.Count -gt 0) {
                    Write-Host "`n[ERRO] A Opcao 4 esta incompleta. Funcoes ausentes: $($faltantes -join ', ')." -ForegroundColor Red
                }
                else {
                    Invoke-MenuProxy
                }
            }
            default {
                # Nao tratar entrada desconhecida como uma opcao valida.
                Write-Host "`nOpcao invalida. Escolha 0, 1, 2, 3 ou 4." -ForegroundColor Yellow
            }
        }
    }
    catch {
        # Erros de execucao sao apresentados sem encerrar a sessao ou converter
        # a falha em uma saida de sucesso.
        Write-Host "`n[ERRO] A opcao nao foi concluida: $($_.Exception.Message)" -ForegroundColor Red
    }

    # Pausar permite ler mensagens e copiar senhas antes de Clear-Host.
    if ($opcao -ne '0') {
        Read-Host "`nPressione Enter para voltar ao menu" | Out-Null
    }
}
