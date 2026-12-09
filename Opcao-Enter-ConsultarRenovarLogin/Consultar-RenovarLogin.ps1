# =============================================================================
# Consultar-RenovarLogin.ps1 - Consulta e redefinicao de senha no Active Directory
# =============================================================================
#
# RESPONSABILIDADE
# ----------------
# Esta opcao consulta a conta pelo SamAccountName e permite:
#   [Enter] Reativar login de rede
#   [1] Redefinir senha temporaria
#   [0] Voltar ao menu
#
# DEPENDENCIAS
# ------------
# Compartilhados\AD-Helpers.ps1:
#   Get-ContaADPorLogin e ConvertTo-DadosLegiveisContaAD
# Compartilhados\Password-Helpers.ps1:
#   New-ConfiguracaoSenhaPadrao e New-SenhaTemporaria
#
# MANUTENCAO
# ----------
# Ajuste mensagens e menus neste arquivo. Mantenha comandos AD usando o login
# validado da conta selecionada, nunca uma string criada de dados nao confiaveis.
# =============================================================================

function Initialize-ActiveDirectory {
    <#
    .SYNOPSIS
        Carrega RSAT e verifica os cmdlets usados nesta opcao.

    .OUTPUTS
        Booleano indicando se a inicializacao foi concluida.
    #>
    try {
        # Importar explicitamente torna o erro de RSAT ausente mais claro do que
        # aguardar uma falha apenas quando o operador ja iniciou uma alteracao.
        Import-Module ActiveDirectory -ErrorAction Stop

        foreach ($cmdlet in @('Get-ADUser', 'Set-ADAccountPassword', 'Set-ADUser', 'Unlock-ADAccount', 'Enable-ADAccount')) {
            if (-not (Get-Command $cmdlet -ErrorAction SilentlyContinue)) {
                throw "O cmdlet $cmdlet nao esta disponivel no modulo ActiveDirectory."
            }
        }

        return $true
    }
    catch {
        # O menu permanece aberto; a mensagem informa o requisito que falta.
        Write-Host "`n[ERRO] Nao foi possivel inicializar o Active Directory: $($_.Exception.Message)" -ForegroundColor Red
        return $false
    }
}

function Read-ContaADSelecionada {
    <#
    .SYNOPSIS
        Solicita o SamAccountName e consulta a conta no AD.

    .OUTPUTS
        Usuario do AD ou $null quando a consulta foi cancelada ou falhou.
    #>
    $login = (Read-Host 'Informe o login de rede (SamAccountName)').Trim()
    if ([string]::IsNullOrWhiteSpace($login)) {
        Write-Host 'Login vazio. Operacao cancelada.' -ForegroundColor Yellow
        return $null
    }

    try {
        $usuarioAD = Get-ContaADPorLogin -Login $login
        if ($null -eq $usuarioAD) {
            Write-Host "Nenhuma conta encontrada para o login '$login'." -ForegroundColor Yellow
        }
        return $usuarioAD
    }
    catch {
        Write-Host "`n[ERRO] Falha ao consultar o Active Directory: $($_.Exception.Message)" -ForegroundColor Red
        return $null
    }
}

function Show-ContaAD {
    <#
    .SYNOPSIS
        Exibe os atributos da conta com os rotulos amigaveis compartilhados.
    #>
    param (
        [Parameter(Mandatory = $true)]
        [ValidateNotNull()]
        $UsuarioAD
    )

    ConvertTo-DadosLegiveisContaAD -UsuarioAD $UsuarioAD | Format-List | Out-Host
}

function Read-EscolhaSimNaoOuVoltar {
    <#
    .SYNOPSIS
        Le uma resposta S/N ou permite voltar sem iniciar alteracoes no AD.

    .PARAMETER Pergunta
        Texto especifico exibido ao operador.
    #>
    param (
        [Parameter(Mandatory = $true)]
        [string]$Pergunta
    )

    while ($true) {
        $resposta = (Read-Host "$Pergunta (S/N; 0 para voltar)").Trim()
        if ($resposta -match '^(s|sim)$') { return $true }
        if ($resposta -match '^(n|nao|não)$') { return $false }
        if ($resposta -eq '0') { return $null }
        Write-Host 'Resposta invalida. Digite S, N ou 0.' -ForegroundColor Yellow
    }
}

function Test-SecureStringIgual {
    <#
    .SYNOPSIS
        Compara dois SecureString sem converter a senha para texto gerenciado.

    .NOTES
        Os BSTRs sao liberados e sobrescritos em finally, inclusive em erro.
    #>
    param (
        [Parameter(Mandatory = $true)]
        [System.Security.SecureString]$Primeira,
        [Parameter(Mandatory = $true)]
        [System.Security.SecureString]$Segunda
    )

    if ($Primeira.Length -ne $Segunda.Length) { return $false }

    $primeiraPtr = [IntPtr]::Zero
    $segundaPtr = [IntPtr]::Zero
    try {
        $primeiraPtr = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($Primeira)
        $segundaPtr = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($Segunda)

        for ($indice = 0; $indice -lt $Primeira.Length; $indice++) {
            $offset = $indice * 2
            $primeiroCaractere = [System.Runtime.InteropServices.Marshal]::ReadInt16($primeiraPtr, $offset)
            $segundoCaractere = [System.Runtime.InteropServices.Marshal]::ReadInt16($segundaPtr, $offset)
            if ($primeiroCaractere -ne $segundoCaractere) { return $false }
        }

        return $true
    }
    finally {
        if ($primeiraPtr -ne [IntPtr]::Zero) {
            [System.Runtime.InteropServices.Marshal]::ZeroFreeBSTR($primeiraPtr)
        }
        if ($segundaPtr -ne [IntPtr]::Zero) {
            [System.Runtime.InteropServices.Marshal]::ZeroFreeBSTR($segundaPtr)
        }
    }
}

function Read-SenhaManualConfirmada {
    <#
    .SYNOPSIS
        Solicita senha manual duas vezes com entrada oculta.
    #>
    while ($true) {
        $senha = Read-Host 'Digite a senha manual (entrada oculta)' -AsSecureString
        if ($senha.Length -eq 0) {
            $senha.Dispose()
            Write-Host 'A senha nao pode ficar vazia. Tente novamente.' -ForegroundColor Yellow
            continue
        }

        try {
            $confirmacao = Read-Host 'Digite a senha novamente para confirmar' -AsSecureString
        }
        catch {
            $senha.Dispose()
            throw
        }

        try {
            $senhasIguais = Test-SecureStringIgual -Primeira $senha -Segunda $confirmacao
        }
        catch {
            $senha.Dispose()
            $confirmacao.Dispose()
            throw
        }

        if ($senhasIguais) {
            $confirmacao.Dispose()
            return $senha
        }

        $senha.Dispose()
        $confirmacao.Dispose()
        Write-Host 'As senhas nao conferem. Digite novamente.' -ForegroundColor Yellow
    }
}

function Read-SenhaParaRedefinicao {
    <#
    .SYNOPSIS
        Permite escolher entre senha temporaria gerada e senha manual.
    #>
    while ($true) {
        Write-Host '[Enter] Gerar senha temporaria padrao'
        Write-Host '[1]     Digitar senha manual (confirmacao oculta)'
        Write-Host '[0]     Voltar ao menu'
        $opcao = (Read-Host 'Como deseja definir a senha?').Trim()

        switch ($opcao) {
            '' {
                $textoSenha = New-SenhaTemporaria -Configuracao (New-ConfiguracaoSenhaPadrao)
                $senhaSegura = ConvertTo-SecureString -String $textoSenha -AsPlainText -Force
                return [PSCustomObject]@{
                    SecureString = $senhaSegura
                    ExibirSenha  = $textoSenha
                }
            }
            '1' {
                $senhaSegura = Read-SenhaManualConfirmada
                return [PSCustomObject]@{
                    SecureString = $senhaSegura
                    ExibirSenha  = $null
                }
            }
            '0' {
                return $null
            }
            default {
                Write-Host 'Opcao invalida. Pressione Enter, 1 ou 0.' -ForegroundColor Yellow
            }
        }
    }
}

function Invoke-ReativarLoginSemAlterarSenhaAD {
    <#
    .SYNOPSIS
        Desbloqueia e reativa o login sem alterar a senha atual da conta.
    #>
    param (
        [Parameter(Mandatory = $true)]
        [ValidateNotNull()]
        $UsuarioAD
    )

    $usuario = [string]$UsuarioAD.SamAccountName

    try {
        Set-ADUser -Identity $usuario -ChangePasswordAtLogon $true -ErrorAction Stop
        Set-ADUser -Identity $usuario -ChangePasswordAtLogon $false -ErrorAction Stop
        Unlock-ADAccount -Identity $usuario -ErrorAction Stop

        if (-not $UsuarioAD.Enabled) {
            Enable-ADAccount -Identity $usuario -ErrorAction Stop
        }
    }
    catch {
        Write-Host "`n[ERRO] Falha ao reativar/desbloquear o login '$usuario': $($_.Exception.Message)" -ForegroundColor Red
        return $null
    }

    Write-Host "`nLogin '$usuario' reativado/desbloqueado sem alterar a senha." -ForegroundColor Green

    try {
        return Get-ContaADPorLogin -Login $usuario
    }
    catch {
        Write-Host "`n[ERRO] O login foi reativado, mas nao foi possivel atualizar os dados da conta: $($_.Exception.Message)" -ForegroundColor Red
        return $null
    }
}

function Invoke-RedefinirSenhaAD {
    <#
    .SYNOPSIS
        Redefine a senha com configuracao padrao ou personalizada da conta.
    #>
    param (
        [Parameter(Mandatory = $true)]
        [ValidateNotNull()]
        $UsuarioAD
    )

    $senhaEscolhida = Read-SenhaParaRedefinicao
    if ($null -eq $senhaEscolhida) {
        Write-Host 'Redefinicao cancelada. Nenhuma senha foi alterada.' -ForegroundColor Yellow
        return 'VoltarAoMenu'
    }

    $senhaSegura = $senhaEscolhida.SecureString
    $usuario = [string]$UsuarioAD.SamAccountName
    try {
        $opcoesRedefinicao = $null
        while ($null -eq $opcoesRedefinicao) {
            Write-Host "`nTroca no proximo logon: nao (padrao)"
            Write-Host 'Desbloquear/reativar conta: sim (padrao)'
            Write-Host ''
            Write-Host '[Enter] Confirmar a operacao'
            Write-Host '[1]     Personalizar troca no proximo logon e desbloqueio'
            Write-Host '[0]     Voltar ao menu'
            $opcao = (Read-Host 'Escolha').Trim()

            switch ($opcao) {
                '' {
                    $opcoesRedefinicao = [PSCustomObject]@{
                        TrocarNoProximoLogon = $false
                        ReativarDesbloquear  = $true
                    }
                }
                '1' {
                    $trocarNoProximoLogon = Read-EscolhaSimNaoOuVoltar -Pergunta 'Exigir troca da senha no proximo logon?'
                    if ($null -eq $trocarNoProximoLogon) {
                        Write-Host 'Redefinicao cancelada. Nenhuma senha foi alterada.' -ForegroundColor Yellow
                        return 'VoltarAoMenu'
                    }

                    $reativarDesbloquear = Read-EscolhaSimNaoOuVoltar -Pergunta 'Desbloquear/reativar a conta?'
                    if ($null -eq $reativarDesbloquear) {
                        Write-Host 'Redefinicao cancelada. Nenhuma senha foi alterada.' -ForegroundColor Yellow
                        return 'VoltarAoMenu'
                    }

                    $opcoesRedefinicao = [PSCustomObject]@{
                        TrocarNoProximoLogon = $trocarNoProximoLogon
                        ReativarDesbloquear  = $reativarDesbloquear
                    }
                }
                '0' {
                    Write-Host 'Redefinicao cancelada. Nenhuma senha foi alterada.' -ForegroundColor Yellow
                    return 'VoltarAoMenu'
                }
                default {
                    Write-Host 'Opcao invalida. Pressione Enter, 1 ou 0.' -ForegroundColor Yellow
                }
            }
        }

        $trocarNoProximoLogon = $opcoesRedefinicao.TrocarNoProximoLogon
        $reativarDesbloquear = $opcoesRedefinicao.ReativarDesbloquear

        try {
            Set-ADAccountPassword -Identity $usuario -Reset -NewPassword $senhaSegura -ErrorAction Stop
        }
        catch {
            Write-Host "`n[ERRO] A redefinicao da senha falhou: $($_.Exception.Message)" -ForegroundColor Red
            return $null
        }

        if (-not [string]::IsNullOrEmpty($senhaEscolhida.ExibirSenha)) {
            Write-Host "`nSenha temporaria gerada: $($senhaEscolhida.ExibirSenha)" -ForegroundColor Green
        }
        else {
            Write-Host "`nSenha manual aplicada ao login '$usuario'." -ForegroundColor Green
        }

        if ($reativarDesbloquear) {
            try {
                Set-ADUser -Identity $usuario -ChangePasswordAtLogon $true -ErrorAction Stop
                Set-ADUser -Identity $usuario -ChangePasswordAtLogon $false -ErrorAction Stop
                Unlock-ADAccount -Identity $usuario -ErrorAction Stop

                if (-not $UsuarioAD.Enabled) {
                    Enable-ADAccount -Identity $usuario -ErrorAction Stop
                }
            }
            catch {
                Write-Host "`n[ERRO] A senha foi redefinida, mas a reativacao/desbloqueio falhou ou ficou parcial: $($_.Exception.Message)" -ForegroundColor Red
                return $null
            }
        }

        try {
            Set-ADUser -Identity $usuario -ChangePasswordAtLogon $trocarNoProximoLogon -ErrorAction Stop
        }
        catch {
            Write-Host "`n[ERRO] A senha foi redefinida, mas nao foi possivel aplicar a escolha de troca no proximo logon: $($_.Exception.Message)" -ForegroundColor Red
            return $null
        }

        try {
            return Get-ContaADPorLogin -Login $usuario
        }
        catch {
            Write-Host "`n[ERRO] A senha foi redefinida, mas nao foi possivel atualizar os dados da conta: $($_.Exception.Message)" -ForegroundColor Red
            return $null
        }
    }
    finally {
        if ($null -ne $senhaSegura) {
            $senhaSegura.Dispose()
        }
    }
}

function Invoke-ConsultarRenovarLogin {
    <#
    .SYNOPSIS
        Consulta a conta e oferece redefinicao de senha ou retorno ao menu.
    #>
    if (-not (Initialize-ActiveDirectory)) { return }

    $usuarioAD = Read-ContaADSelecionada
    if ($null -eq $usuarioAD) { return }

    Write-Host "`n--- Dados da conta ---" -ForegroundColor Cyan
    Show-ContaAD -UsuarioAD $usuarioAD

    while ($true) {
        Write-Host '[Enter] Reativar login sem alterar a senha'
        Write-Host '[1] Alterar a senha'
        Write-Host '[0] Voltar ao menu'
	Write-Host ''
        $opcao = (Read-Host 'Escolha').Trim()
	Write-Host ""

        switch ($opcao) {
            '0' { return 'VoltarAoMenu' }
	    '' {
                $usuarioAtualizado = Invoke-ReativarLoginSemAlterarSenhaAD -UsuarioAD $usuarioAD
                if ($null -ne $usuarioAtualizado) {
                    Write-Host "`n--- Dados atualizados ---" -ForegroundColor Green
                    Show-ContaAD -UsuarioAD $usuarioAtualizado
                }
                return
            }
            '1' {
                $usuarioAtualizado = Invoke-RedefinirSenhaAD -UsuarioAD $usuarioAD
                if ($usuarioAtualizado -is [string] -and $usuarioAtualizado -eq 'VoltarAoMenu') {
                    return $usuarioAtualizado
                }

                if ($null -ne $usuarioAtualizado) {
                    Write-Host "`n--- Dados atualizados ---" -ForegroundColor Green
                    Show-ContaAD -UsuarioAD $usuarioAtualizado
                }
                return
            }
            default {
                Write-Host 'Opcao invalida. Digite novamente' -ForegroundColor Yellow
            }
        }
    }
}