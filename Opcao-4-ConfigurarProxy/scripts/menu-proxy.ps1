# =============================================================================
# menu-proxy.ps1 - Opcao 4: consultar e configurar o proxy do usuario
# =============================================================================
#
# RESPONSABILIDADE
# ----------------
# Define as funcoes do submenu de proxy. O item 5 retorna ao menu principal;
# este arquivo nao executa o submenu quando e carregado pelo Menu-Principal.ps1.
# =============================================================================


function Get-TargetProxyRegistryPath {
    <#
    .SYNOPSIS
        Localiza o hive de Internet Settings do usuario interativo.

    .DESCRIPTION
        Win32_ComputerSystem.UserName e preferido porque o menu pode estar
        elevado com outra identidade. Se a consulta nao estiver disponivel,
        usa a identidade do processo e avisa o operador para evitar surpresa.
    #>
    try {
        # A consulta ao sistema identifica a sessao interativa da maquina local.
        $computador = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop
        if (-not [string]::IsNullOrWhiteSpace($computador.UserName)) {
            $conta = New-Object System.Security.Principal.NTAccount($computador.UserName)
            $sid = $conta.Translate([System.Security.Principal.SecurityIdentifier]).Value
            $caminhoRegistro = "Registry::HKEY_USERS\$sid\Software\Microsoft\Windows\CurrentVersion\Internet Settings"

            # HKEY_USERS contem somente hives carregados; nao criar o caminho de
            # outro usuario caso a sessao dele nao esteja carregada.
            if (Test-Path -LiteralPath $caminhoRegistro) {
                return [PSCustomObject]@{
                    Path     = $caminhoRegistro
                    UserName = $computador.UserName
                    SID      = $sid
                }
            }

            # Hive ausente pode indicar sessao desconectada ou perfil descarregado.
            Write-Warning "O perfil do usuario interativo $($computador.UserName) nao esta carregado; sera usado o usuario do processo."
        }
        else {
            # Servicos e sessoes sem usuario interativo nao devem parecer uma
            # deteccao bem-sucedida; o fallback sera identificado na tela.
            Write-Warning 'O Windows nao retornou um usuario interativo; sera usado o usuario do processo.'
        }
    }
    catch {
        # O fallback e intencional, mas precisa ser visivel pois pode apontar
        # para a conta administrativa usada para iniciar o processo elevado.
        Write-Warning "Nao foi possivel identificar o usuario interativo: $($_.Exception.Message)"
    }

    # Fallback para o usuario do processo. O aviso acima e exibido apenas quando
    # a consulta ao usuario interativo falhou; a tela tambem mostra este alvo.
    $identidadeAtual = [System.Security.Principal.WindowsIdentity]::GetCurrent()
    $sidAtual = $identidadeAtual.User.Value
    $caminhoAtual = "Registry::HKEY_USERS\$sidAtual\Software\Microsoft\Windows\CurrentVersion\Internet Settings"

    if (-not (Test-Path -LiteralPath $caminhoAtual)) {
        throw "A chave Internet Settings nao esta carregada para $($identidadeAtual.Name)."
    }

    return [PSCustomObject]@{
        Path     = $caminhoAtual
        UserName = $identidadeAtual.Name
        SID      = $sidAtual
    }
}

function Set-ProxyRegistryValue {
    <#
    .SYNOPSIS
        Cria ou atualiza um valor tipado na chave de proxy selecionada.

    .PARAMETER PropertyType
        Tipo suportado pelo submenu: String ou DWord.
    #>
    param (
        [Parameter(Mandatory = $true)]
        [string]$Path,
        [Parameter(Mandatory = $true)]
        [string]$Name,
        [Parameter(Mandatory = $true)]
        $Value,
        [Parameter(Mandatory = $true)]
        [ValidateSet('String', 'DWord')]
        [string]$PropertyType
    )

    # Revalidar o caminho antes de cada escrita evita que um hive descarregado
    # seja tratado como uma configuracao aplicada com sucesso.
    if (-not (Test-Path -LiteralPath $Path)) {
        throw "A chave de registro nao esta disponivel: $Path"
    }

    # New-ItemProperty -Force cria o valor se necessario e atualiza o existente;
    # o tipo explicito mantem ProxyEnable como DWORD e os campos de texto String.
    New-ItemProperty `
        -LiteralPath $Path `
        -Name $Name `
        -Value $Value `
        -PropertyType $PropertyType `
        -Force `
        -ErrorAction Stop | Out-Null
}

function Invoke-MenuProxy {
    <#
    .SYNOPSIS
        Exibe o submenu de proxy; a opcao 5 retorna ao chamador.

    .NOTES
        Como o menu principal chama esta funcao, usar return no item 5 e
        essencial: break encerraria apenas o switch e deixaria o loop ativo.
    #>
    try {
        # Resolve e exibe o usuario antes de qualquer alteracao para que o
        # operador confirme que o hive correto esta sendo administrado.
        $alvo = Get-TargetProxyRegistryPath
    }
    catch {
        Write-Host "`n[ERRO] Nao foi possivel localizar o perfil para configurar o proxy: $($_.Exception.Message)" -ForegroundColor Red
        return
    }

    Write-Host "`nUsuario alvo: $($alvo.UserName) ($($alvo.SID))" -ForegroundColor DarkGray

    # O submenu continua ativo ate a opcao 5, que devolve o controle ao menu pai.
    while ($true) {
        Write-Host '[1] Ver status do proxy'
        Write-Host '[2] Ativar proxy'
        Write-Host '[3] Desabilitar proxy'
        Write-Host '[4] Limpar proxy'
        Write-Host '[5] Voltar ao menu principal'

	Write-Host ''

        $opcao = (Read-Host 'Digite 1, 2, 3, 4 ou 5').Trim()
        switch ($opcao) {
            '1' {
                try {
                    # Consulta somente; se a chave estiver ausente, nao cria
                    # valores implicitamente apenas para mostrar o status.
                    if (-not (Test-Path -LiteralPath $alvo.Path)) {
                        throw "A chave de registro nao foi encontrada para $($alvo.UserName)."
                    }

                    $configuracao = Get-ItemProperty -LiteralPath $alvo.Path -ErrorAction Stop
                    $habilitado = if ($null -ne $configuracao.ProxyEnable) {
                        [int]$configuracao.ProxyEnable
                    }
                    else {
                        0
                    }

                    # Propriedades calculadas traduzem o DWORD para leitura humana.
                    [PSCustomObject]@{
                        UsuarioCurrent   = $alvo.UserName
                        ProxyEnable        = if ($habilitado -eq 1) { 'Ativado' } else { 'Desativado' }
                        ProxyServer   = $configuracao.ProxyServer
                        ProxyOverride = $configuracao.ProxyOverride
                    } | Format-List | Out-Host
                }
                catch {
                    Write-Host "`n[ERRO] Nao foi possivel consultar o proxy: $($_.Exception.Message)" -ForegroundColor Red
                }
            }
            '2' {
                try {
                    # Habilitar evita ativar um proxy
                    Set-ProxyRegistryValue -Path $alvo.Path -Name 'ProxyEnable' -Value 1 -PropertyType DWord
                    Write-Host "Proxy ativado para $($alvo.UserName)." -ForegroundColor Green
                }
                catch {
                    Write-Host "`n[ERRO] Nao foi possivel ativar o proxy; verifique os valores da chave: $($_.Exception.Message)" -ForegroundColor Red
                }
            }
            '3' {
                try {
                    # Desativar mantem servidor e excecoes salvos para uso futuro.
                    Set-ProxyRegistryValue -Path $alvo.Path -Name 'ProxyEnable' -Value 0 -PropertyType DWord
                    Write-Host "Proxy desabilitado para $($alvo.UserName)." -ForegroundColor Green
                }
                catch {
                    Write-Host "`n[ERRO] Nao foi possivel desabilitar o proxy: $($_.Exception.Message)" -ForegroundColor Red
                }
            }
            '4' {
                try {
                    # Limpar tambem as excecoes evita manter valores antigos
                    # associados ao servidor removido; ProxyEnable nao e alterado.
                    Set-ProxyRegistryValue -Path $alvo.Path -Name 'ProxyOverride' -Value '' -PropertyType String
                    Set-ProxyRegistryValue -Path $alvo.Path -Name 'ProxyServer' -Value '' -PropertyType String
                    Write-Host "Servidor e excecoes do proxy limpos para $($alvo.UserName)." -ForegroundColor Green
                }
                catch {
                    Write-Host "`n[ERRO] Nao foi possivel limpar todos os valores do proxy; verifique o estado atual: $($_.Exception.Message)" -ForegroundColor Red
                }
            }
            '5' {
                # Sair da funcao, nao apenas do switch; o menu principal continua aberto.
                Write-Host 'Voltando ao menu principal...' -ForegroundColor Cyan
                return
            }
            default {
                # Rejeitar entradas desconhecidas sem alterar a configuracao.
                Write-Host 'Opcao invalida. Digite 1, 2, 3, 4 ou 5.' -ForegroundColor Yellow
            }
        }
    }
}
