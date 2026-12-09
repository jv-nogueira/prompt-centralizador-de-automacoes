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
    (Join-Path $raizProjeto 'Opcao-Enter-ConsultarRenovarLogin\Consultar-RenovarLogin.ps1')
    (Join-Path $raizProjeto 'Opcao-1-CriarAssinatura\Criar-AssinaturaEmail.ps1')
    (Join-Path $raizProjeto 'Opcao-2-GeradorSenha\Gerador-SenhaAD.ps1')
    (Join-Path $raizProjeto 'Opcao-3-ConfigurarProxy\scripts\menu-proxy.ps1')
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
$dependenciasConsultaAD = @(
    'Initialize-ActiveDirectory'
    'Read-ContaADSelecionada'
    'Show-ContaAD'
    'Read-EscolhaSimNaoOuVoltar'
    'Test-SecureStringIgual'
    'Read-SenhaManualConfirmada'
    'Read-SenhaParaRedefinicao'
    'Invoke-RedefinirSenhaAD'
    'Invoke-ConsultarRenovarLogin'
    'New-ConfiguracaoSenhaPadrao'
    'New-SenhaTemporaria'
)
$dependenciasAssinatura = @(
    'Invoke-CriarAssinaturaEmail'
)
$dependenciasGeradorSenha = @(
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
$dependenciasProxy = @(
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
    Write-Host ''
    Write-Host '[Enter] Consultar login de rede'
    Write-Host '[1] Criar assinatura de e-mail'
    Write-Host '[2] Gerar senha aleatoria'
    Write-Host '[3] Configurar proxy'
    Write-Host '[0] Sair'

    $opcao = (Read-Host "`nEscolha uma opcao").Trim()
    if ($opcao -eq '0') {
        break
    }

    $pularPausaDeRetorno = $false

    try {
        switch ($opcao) {
            '' {
                # Esta opcao consulta e pode alterar uma conta; RSAT so e
                # inicializado dentro do respectivo fluxo de AD.
                $faltantes = @($dependenciasConsultaAD | Where-Object {
                    -not (Get-Command $_ -CommandType Function -ErrorAction SilentlyContinue)
                })

                if ($faltantes.Count -gt 0) {
                    Write-Host "`n[ERRO] A consulta de conta esta incompleta. Funcoes ausentes: $($faltantes -join ', ')." -ForegroundColor Red
                }
                else {
                    $resultadoConsulta = Invoke-ConsultarRenovarLogin
                    $pularPausaDeRetorno = $resultadoConsulta -is [string] -and $resultadoConsulta -eq 'VoltarAoMenu'
                }
            }
            '1' {
                # A verificacao evita invocar um modulo de assinatura ausente.
                $faltantes = @($dependenciasAssinatura | Where-Object {
                    -not (Get-Command $_ -CommandType Function -ErrorAction SilentlyContinue)
                })

                if ($faltantes.Count -gt 0) {
                    Write-Host "`n[ERRO] A criacao da assinatura esta incompleta. Funcoes ausentes: $($faltantes -join ', ')." -ForegroundColor Red
                }
                else {
                    Invoke-CriarAssinaturaEmail
                }
            }
            '2' {
                $faltantes = @($dependenciasGeradorSenha | Where-Object {
                    -not (Get-Command $_ -CommandType Function -ErrorAction SilentlyContinue)
                })

                if ($faltantes.Count -gt 0) {
                    Write-Host "`n[ERRO] O gerador de senha esta incompleto. Funcoes ausentes: $($faltantes -join ', ')." -ForegroundColor Red
                }
                else {
                    $resultadoGerador = Invoke-GeradorSenha
                    $pularPausaDeRetorno = $resultadoGerador -is [string] -and $resultadoGerador -eq 'VoltarAoMenu'
                }
            }
            '3' {
                # O submenu de proxy e carregado como modulo; sua opcao 5 retorna
                # desta funcao ao menu principal sem encerrar o processo PowerShell.
                $faltantes = @($dependenciasProxy | Where-Object {
                    -not (Get-Command $_ -CommandType Function -ErrorAction SilentlyContinue)
                })

                if ($faltantes.Count -gt 0) {
                    Write-Host "`n[ERRO] A configuracao de proxy esta incompleta. Funcoes ausentes: $($faltantes -join ', ')." -ForegroundColor Red
                }
                else {
                    $resultadoProxy = Invoke-MenuProxy
                    $pularPausaDeRetorno = $resultadoProxy -is [string] -and $resultadoProxy -eq 'VoltarAoMenu'
                }
            }
            default {
                # Nao tratar entrada desconhecida como uma opcao valida.
                Write-Host "`nOpcao invalida. Pressione Enter ou escolha 0, 1, 2 ou 3." -ForegroundColor Yellow
            }
        }
    }
    catch {
        # Erros de execucao sao apresentados sem encerrar a sessao ou converter
        # a falha em uma saida de sucesso.
        Write-Host "`n[ERRO] A opcao nao foi concluida: $($_.Exception.Message)" -ForegroundColor Red
    }

    # Pausar preserva mensagens; retornos explicitos ao menu dispensam outra confirmacao.
    if ($opcao -ne '0' -and -not $pularPausaDeRetorno) {
        Read-Host "`nPressione Enter para voltar ao menu" | Out-Null
    }
}
