# =============================================================================
# Consultar-RenovarLogin.ps1 - Consulta e redefinicao de senha no Active Directory
# =============================================================================
#
# RESPONSABILIDADE
# ----------------
# Esta opcao consulta a conta pelo SamAccountName e permite:
#   [1] Apenas consultar
#   [2] Redefinir senha temporaria
#   [3] Reativar usuario sem alterar senha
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

function Read-EscolhaSimNao {
    <#
    .SYNOPSIS
        Le uma resposta S/N e repete ate receber uma resposta reconhecida.

    .PARAMETER Pergunta
        Texto especifico exibido ao operador.
    #>
    param (
        [Parameter(Mandatory = $true)]
        [string]$Pergunta
    )

    while ($true) {
        $resposta = (Read-Host $Pergunta).Trim()
        if ($resposta -match '^(s|sim)$') { return $true }
        if ($resposta -match '^(n|nao|não)$') { return $false }
        Write-Host 'Resposta invalida. Digite S ou N.' -ForegroundColor Yellow
    }
}

function Read-EscolhaTrocaNoProximoLogon {
    <#
    .SYNOPSIS
        Pergunta se o usuario devera trocar a senha no proximo logon.
    #>
    return Read-EscolhaSimNao -Pergunta 'Exigir troca da senha no proximo logon? (S/N)'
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
        Write-Host '[1] Gerar senha temporaria padrao'
        Write-Host '[2] Digitar senha manual (confirmacao oculta)'
        Write-Host '[0] Cancelar redefinicao'
        $opcao = (Read-Host 'Como deseja definir a senha?').Trim()

        switch ($opcao) {
            '1' {
                $textoSenha = New-SenhaTemporaria -Configuracao (New-ConfiguracaoSenhaPadrao)
                $senhaSegura = ConvertTo-SecureString -String $textoSenha -AsPlainText -Force
                return [PSCustomObject]@{
                    SecureString = $senhaSegura
                    ExibirSenha  = $textoSenha
                }
            }
            '2' {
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
                Write-Host 'Opcao invalida. Escolha 0, 1 ou 2.' -ForegroundColor Yellow
            }
        }
    }
}

function Invoke-RedefinirSenhaAD {
    <#
    .SYNOPSIS
        Redefine a senha e aplica as escolhas de logon e reativacao.
    #>
    param (
        [Parameter(Mandatory = $true)]
        [ValidateNotNull()]
        $UsuarioAD
    )

    $senhaEscolhida = Read-SenhaParaRedefinicao
    if ($null -eq $senhaEscolhida) {
        Write-Host 'Redefinicao cancelada. Nenhuma senha foi alterada.' -ForegroundColor Yellow
        return $null
    }

    $senhaSegura = $senhaEscolhida.SecureString
    $usuario = [string]$UsuarioAD.SamAccountName
    try {
        $trocarNoProximoLogon = Read-EscolhaTrocaNoProximoLogon
        $reativarDesbloquear = Read-EscolhaSimNao -Pergunta 'Reativar/desbloquear a conta agora? (S/N)'
        $confirmar = Read-EscolhaSimNao -Pergunta "Confirmar redefinicao da senha de '$usuario'? (S/N)"
        if (-not $confirmar) {
            Write-Host 'Redefinicao cancelada. Nenhuma senha foi alterada.' -ForegroundColor Yellow
            return $null
        }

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

function Invoke-ReativarUsuarioSemAlterarSenha {
    <#
    .SYNOPSIS
        Reativa/desbloqueia o usuario no AD sem alterar a senha atual.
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
    }
    catch {
        Write-Host "`n[ERRO] Falha ao reativar o usuario '$usuario': $($_.Exception.Message)" -ForegroundColor Red
        return $null
    }

    Write-Host "`nUsuario '$usuario' reativado/desbloqueado sem alterar a senha." -ForegroundColor Green

    try {
        return Get-ContaADPorLogin -Login $usuario
    }
    catch {
        Write-Host "`n[ERRO] Usuario reativado, mas nao foi possivel atualizar os dados exibidos: $($_.Exception.Message)" -ForegroundColor Red
        return $null
    }
}

function Invoke-ConsultarRenovarLogin {
    <#
    .SYNOPSIS
        Executa a consulta de conta e oferece consulta, redefinicao ou reativacao.
    #>
    if (-not (Initialize-ActiveDirectory)) { return }

    $usuarioAD = Read-ContaADSelecionada
    if ($null -eq $usuarioAD) { return }

    Write-Host "`n--- Dados da conta ---" -ForegroundColor Cyan
    Show-ContaAD -UsuarioAD $usuarioAD

    while ($true) {
        Write-Host '[1] Apenas consultar'
        Write-Host '[2] Redefinir senha temporaria'
        Write-Host '[3] Reativar usuario sem alterar senha'
        Write-Host '[0] Voltar ao menu'
        $opcao = (Read-Host 'Escolha').Trim()

        switch ($opcao) {
            '0' { return }
            '1' { return }
            '2' {
                $usuarioAtualizado = Invoke-RedefinirSenhaAD -UsuarioAD $usuarioAD
                if ($null -ne $usuarioAtualizado) {
                    Write-Host "`n--- Dados atualizados ---" -ForegroundColor Green
                    Show-ContaAD -UsuarioAD $usuarioAtualizado
                }
                return
            }
            '3' {
                $usuarioAtualizado = Invoke-ReativarUsuarioSemAlterarSenha -UsuarioAD $usuarioAD
                if ($null -ne $usuarioAtualizado) {
                    Write-Host "`n--- Dados atualizados ---" -ForegroundColor Green
                    Show-ContaAD -UsuarioAD $usuarioAtualizado
                }
                return
            }
            default {
                Write-Host 'Opcao invalida. Escolha 0, 1, 2 ou 3.' -ForegroundColor Yellow
            }
        }
    }
}