# =============================================================================
# Password-Helpers.ps1 - Funcoes compartilhadas para gerar senhas seguras
# =============================================================================
#
# RESPONSABILIDADE
# ----------------
# Este arquivo contem somente configuracao e geracao de senhas; nao consulta
# nem altera o Active Directory. A Opcao 3 o utiliza para gerar senhas, e a
# Opcao 1 reutiliza o mesmo gerador ao preparar uma senha temporaria.
#
# MANUTENCAO
# ----------
# Para alterar conjuntos de caracteres, edite as categorias em
# New-SenhaTemporaria. Os caracteres ambiguos l, o, I, O, 0 e 1 foram excluidos.
# Para alterar o padrao de tamanho ou categorias, edite New-ConfiguracaoSenhaPadrao.
# =============================================================================

function Get-IndiceAleatorioSeguro {
    <#
    .SYNOPSIS
        Retorna um indice entre zero e Limite - 1 usando fonte criptografica.

    .NOTES
        O descarte dos valores fora da faixa evita o vies de modulo. Mantenha
        RandomNumberGenerator em vez de usar Get-Random para senhas.
    #>
    param (
        [Parameter(Mandatory = $true)]
        [ValidateRange(1, 2147483647)]
        [int]$Limite
    )

    # Cada chamada cria e libera seu proprio gerador para nao manter recursos
    # criptograficos abertos entre operacoes do menu.
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    try {
        $bytes = New-Object byte[] 4
        $tamanhoFaixa = [uint64]4294967296
        $faixaAceitavel = $tamanhoFaixa - ($tamanhoFaixa % [uint64]$Limite)

        # Rejeita valores no final da faixa de 32 bits quando ela nao e divisivel
        # pelo limite. Assim cada indice tem exatamente a mesma probabilidade.
        do {
            $rng.GetBytes($bytes)
            $valor = [BitConverter]::ToUInt32($bytes, 0)
        } while ([uint64]$valor -ge $faixaAceitavel)

        return [int]([uint64]$valor % [uint64]$Limite)
    }
    finally {
        # Dispose tambem e executado se a leitura aleatoria gerar uma excecao.
        $rng.Dispose()
    }
}

function Get-CaractereAleatorioSeguro {
    <#
    .SYNOPSIS
        Escolhe um caractere de uma cadeia sem introduzir vies de modulo.

    .PARAMETER Caracteres
        Conjunto de caracteres permitido para a categoria solicitada.
    #>
    param (
        [Parameter(Mandatory = $true)]
        [ValidateNotNullOrEmpty()]
        [string]$Caracteres
    )

    # O indice criptografico e compartilhado com o embaralhamento da senha.
    $indice = Get-IndiceAleatorioSeguro -Limite $Caracteres.Length
    return [string]$Caracteres[$indice]
}

function New-ConfiguracaoSenhaPadrao {
    <#
    .SYNOPSIS
        Cria a configuracao padrao de 10 caracteres com todas as categorias.

    .NOTES
        Retorna dados, nao executa nenhuma acao no Active Directory.
    #>
    [PSCustomObject]@{
        Comprimento = 10
        Maiusculas  = $true
        Minusculas  = $true
        Numeros     = $true
        Simbolos    = $true
    }
}

function New-SenhaTemporaria {
    <#
    .SYNOPSIS
        Gera uma senha que contem ao menos um caractere de cada categoria ativa.

    .PARAMETER Configuracao
        Objeto com Comprimento e as flags Maiusculas, Minusculas, Numeros e Simbolos.
    #>
    param (
        [Parameter(Mandatory = $true)]
        [ValidateNotNull()]
        $Configuracao
    )

    # A faixa de tamanho e validada tambem aqui para proteger chamadores que nao
    # vieram do menu interativo. O gerador aceita somente o requisito de 8 a 30.
    if ($Configuracao.Comprimento -lt 8 -or $Configuracao.Comprimento -gt 30) {
        throw 'O comprimento da senha deve estar entre 8 e 30 caracteres.'
    }

    # Cada cadeia exclui caracteres visualmente semelhantes em impressao e leitura.
    $categorias = @()
    if ($Configuracao.Maiusculas) { $categorias += 'ABCDEFGHJKLMNPQRSTUVWXYZ' }
    if ($Configuracao.Minusculas) { $categorias += 'abcdefghijkmnpqrstuvwxyz' }
    if ($Configuracao.Numeros)    { $categorias += '23456789' }
    if ($Configuracao.Simbolos)   { $categorias += '@#' }

    # Sem categorias nao existe conjunto permitido para escolher; informar o erro
    # e preferivel a retornar uma senha vazia ou incompleta.
    if ($categorias.Count -eq 0) {
        throw 'Selecione ao menos uma categoria de caracteres para gerar a senha.'
    }

    # Garante que seja possivel incluir um caractere obrigatorio de cada categoria.
    if ($Configuracao.Comprimento -lt $categorias.Count) {
        throw 'O comprimento da senha e menor que o numero de categorias selecionadas.'
    }

    # Adiciona primeiro um caractere garantido por categoria e completa o tamanho
    # com o conjunto combinado; o embaralhamento abaixo remove a ordem previsivel.
    $todosCaracteres = $categorias -join ''
    $senha = New-Object 'System.Collections.Generic.List[char]'
    foreach ($categoria in $categorias) {
        [void]$senha.Add([char](Get-CaractereAleatorioSeguro -Caracteres $categoria))
    }
    while ($senha.Count -lt $Configuracao.Comprimento) {
        [void]$senha.Add([char](Get-CaractereAleatorioSeguro -Caracteres $todosCaracteres))
    }

    # Fisher-Yates com indices criptograficos: embaralha os caracteres garantidos
    # para que as categorias nao fiquem previsivelmente no inicio da senha.
    for ($indice = $senha.Count - 1; $indice -gt 0; $indice--) {
        $troca = Get-IndiceAleatorioSeguro -Limite ($indice + 1)
        $temporario = $senha[$indice]
        $senha[$indice] = $senha[$troca]
        $senha[$troca] = $temporario
    }

    return -join $senha.ToArray()
}
