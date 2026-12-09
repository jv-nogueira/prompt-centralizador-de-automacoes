# =============================================================================
# AD-Helpers.ps1  —  Funções auxiliares compartilhadas do Active Directory
# =============================================================================
#
# RESPONSABILIDADE DESTE ARQUIVO
# --------------------------------
# Centraliza funções de AD reutilizadas por mais de uma opção do menu.
# Manter aqui evita duplicação de código e garante que alterações (ex.: mudar
# quais propriedades são consultadas) se propaguem para todos os módulos.
#
# QUEM DEPENDE DESTE ARQUIVO
# ---------------------------
# Opcao-1-ConsultarRenovarLogin\Consultar-RenovarLogin.ps1
# Opcao-3-GeradorSenha\Gerador-SenhaAD.ps1
#
# COMO ADICIONAR PROPRIEDADES À CONSULTA DO AD
# -----------------------------------------------
# 1. Adicione o nome técnico da propriedade no array $script:PropriedadesContaAD.
# 2. Em ConvertTo-DadosLegiveisContaAD, adicione a chave no PSCustomObject
#    retornado, com o valor formatado para leitura humana.
# 3. Pronto — a nova propriedade aparecerá na tela sempre que a conta for exibida.
#
# ESCOPO DAS VARIÁVEIS
# ----------------------
# O prefixo $script: faz com que a variável exista no escopo do arquivo que foi
# dot-sourced (este), não no escopo global da sessão. Isso evita colisões com
# variáveis de mesmo nome em outros módulos.
# =============================================================================

#region ── Lista centralizada de propriedades AD ─────────────────────────────
# Esta lista define QUAIS propriedades o Active Directory devolve na consulta.
# O Get-ADUser por padrão retorna apenas um conjunto básico; propriedades como
# PasswordExpired, LockedOut e msDS-UserPasswordExpiryTimeComputed precisam ser
# explicitamente solicitadas.
#
# ATENÇÃO: Adicionar propriedades desnecessárias aumenta o tráfego de rede em
# ambientes com AD remoto. Inclua apenas o que é exibido ou avaliado na tela.
$script:PropriedadesContaAD = @(
    'PasswordExpired'                     # $true se a senha expirou
    'PasswordNeverExpires'                # $true se a política "nunca expirar" está ativa
    'PasswordLastSet'                     # DateTime da última troca de senha
    'LockedOut'                           # $true se a conta está bloqueada por tentativas falhas
    'Enabled'                             # $true se a conta está ativa no AD
    'Description'			  # Descrição da conta
    'msDS-UserPasswordExpiryTimeComputed' # Atributo calculado: data/hora exata da expiração da senha
                                          # Retorna Int64 (ticks de FileTime). Veja ConvertTo-DadosLegiveisContaAD.
)
#endregion

#region ── Get-ContaADPorLogin ────────────────────────────────────────────────
function Get-ContaADPorLogin {
    <#
    .SYNOPSIS
        Consulta um usuário no Active Directory pelo SamAccountName (login de rede).

    .DESCRIPTION
        Wrapper sobre Get-ADUser que solicita apenas as propriedades definidas em
        $script:PropriedadesContaAD. Retorna $null se o usuário não for encontrado,
        ou lança uma exceção terminante se houver falha de comunicação com o AD.

    .PARAMETER Login
        O SamAccountName (login de rede) do colaborador. Não aceita e-mail, UPN
        ou nome completo — apenas o login curto (ex.: "jsilva").

    .OUTPUTS
        Microsoft.ActiveDirectory.Management.ADUser ou $null.

    .NOTES
        O filtro usa a sintaxe de scriptblock ({ SamAccountName -eq $Login })
        para prevenir injeção de filtro LDAP. Não concatene strings aqui.
    #>
    param (
        [Parameter(Mandatory = $true)]
        [ValidateNotNullOrEmpty()]
        [string]$Login
    )

    # O uso de -Filter com scriptblock é mais seguro que -Filter "Sam -eq '$Login'"
    # porque o PS interpola a variável sem expor a string ao parser LDAP.
    # -ErrorAction Stop converte erros não-terminantes (ex.: DC indisponível) em
    # exceções que o chamador pode capturar com try/catch.
    Get-ADUser -Filter { SamAccountName -eq $Login } `
        -Properties $script:PropriedadesContaAD `
        -ErrorAction Stop |
        Select-Object -First 1
    # Select-Object -First 1: previne retorno duplo em ambientes com múltiplas
    # florestas ou réplicas com sincronização pendente.
}
#endregion

#region ── ConvertTo-DadosLegiveisContaAD ────────────────────────────────────
function ConvertTo-DadosLegiveisContaAD {
    <#
    .SYNOPSIS
        Converte um objeto ADUser em um PSCustomObject com rótulos e valores
        legíveis por humanos, prontos para exibição na tela do Service Desk.

    .DESCRIPTION
        Traduz nomes técnicos de atributos (ex.: PasswordExpired) para rótulos
        em português e converte tipos complexos (Int64 de FileTime, DateTime) para
        strings formatadas. Toda formatação de exibição passa por aqui — assim,
        alterar o formato de uma data ou o rótulo de um campo não exige buscar
        o ponto de exibição em vários arquivos.

    .PARAMETER UsuarioAD
        Objeto ADUser retornado por Get-ContaADPorLogin ou Get-ADUser.

    .OUTPUTS
        PSCustomObject com as propriedades formatadas.

    .NOTES
        msDS-UserPasswordExpiryTimeComputed é um atributo calculado pelo DC. Ele
        retorna Int64 no formato Windows FileTime (100-nanosecond intervals since
        Jan 1, 1601). O valor 0 ou Int64.MaxValue indica "nunca expira". Usamos
        [datetime]::FromFileTime() para converter para DateTime local.
    #>
    param (
        [Parameter(Mandatory = $true)]
        [ValidateNotNull()]
        $UsuarioAD
    )

    # ── Cálculo da data de expiração da senha ────────────────────────────────
    # O atributo msDS-UserPasswordExpiryTimeComputed pode ser:
    #   - $null           : propriedade não solicitada (não deve ocorrer aqui)
    #   - 0               : senha nunca foi definida ou expiração não calculada
    #   - [int64]::MaxValue (9223372036854775807): senha nunca expira pela política
    #   - Outro Int64 > 0 : data de expiração real em ticks de FileTime
    $valorExpiracaoSenha = $UsuarioAD.'msDS-UserPasswordExpiryTimeComputed'

    if ($null -ne $valorExpiracaoSenha -and
        [int64]$valorExpiracaoSenha -gt 0 -and
        [int64]$valorExpiracaoSenha -ne [int64]::MaxValue) {
        try {
            # FromFileTime converte ticks para DateTime no fuso horário local.
            $dataExpiracao = ([datetime]::FromFileTime([int64]$valorExpiracaoSenha)).ToString('dd/MM/yyyy HH:mm:ss')
        }
        catch {
            # Valor fora do intervalo válido de DateTime: exibe aviso amigável.
            # Não deixe uma exceção aqui impedir a exibição dos outros campos.
            $dataExpiracao = 'Indisponivel'
        }
    }
    else {
        $dataExpiracao = 'Sem data de expiracao / Nao expira'
    }

    # ── Cálculo da última troca de senha ────────────────────────────────────
    # PasswordLastSet é DateTime. Pode ser [datetime]::MinValue (01/01/0001)
    # quando a senha nunca foi alterada (conta criada pelo AD sem forçar troca).
    if ($null -ne $UsuarioAD.PasswordLastSet -and
        $UsuarioAD.PasswordLastSet -ne [datetime]::MinValue) {
        $ultimaAlteracaoSenha = ([datetime]$UsuarioAD.PasswordLastSet).ToString('dd/MM/yyyy HH:mm:ss')
    }
    else {
        $ultimaAlteracaoSenha = 'Nunca alterada'
    }

    # ── Montagem do objeto de exibição ──────────────────────────────────────
    # As chaves (rótulos) são os textos exibidos na tela. Altere-os livremente
    # sem afetar a lógica de negócio, pois as opções do menu acessam este objeto
    # apenas para exibição (Format-List), não por nome de propriedade.

    $esc = [char]27

    [PSCustomObject]@{
        'Nome completo'         = $UsuarioAD.Name
        'Login de rede'         = $UsuarioAD.SamAccountName
        'Descricao'             = $UsuarioAD.Description
        'Status da conta'       = if ($UsuarioAD.Enabled)             { "$esc[32mHabilitado$esc[0m" } else { "$esc[31mDesabilitado$esc[0m" }
        'Status de logon'       = if ($UsuarioAD.LockedOut)           { "$esc[31mBloqueado$esc[0m" }  else { "$esc[32mDesbloqueado$esc[0m" }
        'Status da senha'        = if ($UsuarioAD.PasswordExpired)       { "$esc[31mExpirado$esc[0m" } else { "$esc[32mValido$esc[0m" } 
        'Senha nunca expira'    = if ($UsuarioAD.PasswordNeverExpires)  { 'Sim' }           else { 'Nao' }
        'Ultima troca de senha' = $ultimaAlteracaoSenha
        'Expiracao da senha'    = $dataExpiracao
    }
}
#endregion