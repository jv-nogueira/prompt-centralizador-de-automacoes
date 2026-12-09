# =============================================================================
# Gerador-Senha.ps1 - Opcao 3: geracao local de senha para uso do operador
# =============================================================================
#
# RESPONSABILIDADE
# ----------------
# Coleta as preferencias do operador no console, gera uma senha seguindo a
# logica exata definida (alfabetos sem caracteres ambiguos e distribuicao por
# etapas), exibe o resultado na tela e copia a senha para a area de transferencia.
# Nao consulta nem altera o Active Directory.
#
# LOGICA DE GERACAO (ESPELHADA DO JS)
# ------------------------------------
# 1. Conjuntos sem caracteres ambiguos:
#    - Minusculas : abcdefghijkmnpqrstuvwxyz (sem 'l' e 'o')
#    - Maiusculas : ABCDEFGHJKLMNPQRSTUVWXYZ (sem 'I' e 'O')
#    - Numeros    : 123456789                (sem '0')
#    - Simbolos   : @#
# 2. Quantidades:
#    - Letras  : metade inteira do tamanho (Floor(len / 2)) se houver letra marcada
#    - Simbolos: 1 caractere se simbolos estiver marcado
#    - Numeros : o restante do tamanho; se numeros nao estiver marcado, o restante
#                vai para letras (se houver) ou para simbolos (se houver)
# 3. Montagem:
#    - Passo 1: garante 1 maiuscula e/ou 1 minuscula (se marcadas), completa o
#               bloco de letras, embaralha esse bloco e adiciona a senha
#    - Passo 2: adiciona os simbolos na sequencia
#    - Passo 3: adiciona os numeros na sequencia
#
# MANUTENCAO
# ----------
# - Tamanho minimo/maximo e padrao: ajuste em Read-ComprimentoSenha e
#   New-ConfiguracaoSenhaPadrao.
# - Conjuntos de caracteres e regras de quantidade: ajuste em New-SenhaTemporaria.
# =============================================================================

function New-ConfiguracaoSenhaPadrao {
    <#
    .SYNOPSIS
        Define a configuracao inicial padrao da geracao de senha.
    #>
    # Altere aqui os valores padrao caso queira outro tamanho ou outras flags iniciais.
    [PSCustomObject]@{
        Comprimento = 10
        Maiusculas  = $true
        Minusculas  = $true
        Numeros     = $true
        Simbolos    = $true
    }
}

function Get-Lowercase {
    <#
    .SYNOPSIS
        Retorna uma letra minuscula aleatoria sem caracteres ambiguos ('l', 'o').
    #>
    $lowerLetters = 'abcdefghijkmnpqrstuvwxyz'
    # Get-Random com -Minimum e -Maximum (exclusivo) e compativel com PS 5.1.
    $indice = Get-Random -Minimum 0 -Maximum $lowerLetters.Length
    return [string]$lowerLetters[$indice]
}

function Get-Uppercase {
    <#
    .SYNOPSIS
        Retorna uma letra maiuscula aleatoria sem caracteres ambiguos ('I', 'O').
    #>
    $upperLetters = 'ABCDEFGHJKLMNPQRSTUVWXYZ'
    $indice = Get-Random -Minimum 0 -Maximum $upperLetters.Length
    return [string]$upperLetters[$indice]
}

function Get-Number {
    <#
    .SYNOPSIS
        Retorna um digito numerico aleatorio sem o zero ('0').
    #>
    $numbers = '123456789'
    $indice = Get-Random -Minimum 0 -Maximum $numbers.Length
    return [string]$numbers[$indice]
}

function Get-Symbol {
    <#
    .SYNOPSIS
        Retorna um simbolo aleatorio do conjunto '@#'.
    #>
    $symbols = '@#'
    $indice = Get-Random -Minimum 0 -Maximum $symbols.Length
    return [string]$symbols[$indice]
}

function New-SenhaTemporaria {
    <#
    .SYNOPSIS
        Gera uma senha seguindo exatamente a logica de distribuicao e montagem.

    .PARAMETER Configuracao
        Objeto com Comprimento, Maiusculas, Minusculas, Numeros e Simbolos.
    #>
    param (
        [Parameter(Mandatory = $true)]
        [ValidateNotNull()]
        $Configuracao
    )

    $hasUpper = [bool]$Configuracao.Maiusculas
    $hasLower = [bool]$Configuracao.Minusculas
    $hasNumber = [bool]$Configuracao.Numeros
    $hasSymbol = [bool]$Configuracao.Simbolos

    # Indica se ao menos um tipo de letra foi selecionado.
    $hasLetters = $hasUpper -or $hasLower

    # Garante que pelo menos uma categoria esteja ativa antes de calcular.
    if (-not $hasUpper -and -not $hasLower -and -not $hasNumber -and -not $hasSymbol) {
        throw 'Marque pelo menos uma opcao!'
    }

    $len = [int]$Configuracao.Comprimento
    $password = ''

    $qtLetters = 0
    $qtSymbols = 0
    $qtNumbers = 0

    # 1. Quantidade de letras (50% do comprimento, arredondado para baixo)
    if ($hasLetters) {
        $qtLetters = [int][math]::Floor($len / 2)
    }

    # 2. Quantidade de simbolos (somente 1 quando habilitado)
    if ($hasSymbol) {
        $qtSymbols = 1
    }

    $caracteresAlocados = $qtLetters + $qtSymbols

    # 3. Quantidade de numeros (o restante); se desativado, redistribui o restante
    if ($hasNumber) {
        $qtNumbers = $len - $caracteresAlocados
        if ($qtNumbers -lt 0) {
            $qtNumbers = 0
        }
    }
    else {
        $restante = $len - $caracteresAlocados
        if ($restante -gt 0) {
            if ($hasLetters) {
                $qtLetters += $restante
            }
            elseif ($hasSymbol) {
                $qtSymbols += $restante
            }
        }
    }

    # --- MONTAGEM DAS LETRAS (PASSO 1) ---
    if ($qtLetters -gt 0) {
        $letrasGeradas = New-Object 'System.Collections.Generic.List[string]'

        # Garante ao menos uma maiuscula se a opcao estiver marcada
        if ($hasUpper) {
            $letrasGeradas.Add((Get-Uppercase))
        }

        # Garante ao menos uma minuscula se a opcao estiver marcada
        if ($hasLower) {
            $letrasGeradas.Add((Get-Lowercase))
        }

        # Preenche o restante ate qtLetters sorteando entre as letras permitidas
        for ($i = $letrasGeradas.Count; $i -lt $qtLetters; $i++) {
            if ($hasUpper -and $hasLower) {
                if ((Get-Random -Minimum 0.0 -Maximum 1.0) -lt 0.5) {
                    $letrasGeradas.Add((Get-Uppercase))
                }
                else {
                    $letrasGeradas.Add((Get-Lowercase))
                }
            }
            elseif ($hasUpper) {
                $letrasGeradas.Add((Get-Uppercase))
            }
            elseif ($hasLower) {
                $letrasGeradas.Add((Get-Lowercase))
            }
        }

        # Embaralha o bloco de letras usando Fisher-Yates (compativel com PS 5.1)
        for ($i = $letrasGeradas.Count - 1; $i -gt 0; $i--) {
            $j = Get-Random -Minimum 0 -Maximum ($i + 1)
            $temp = $letrasGeradas[$i]
            $letrasGeradas[$i] = $letrasGeradas[$j]
            $letrasGeradas[$j] = $temp
        }

        $password += ($letrasGeradas -join '')
    }

    # --- MONTAGEM DOS SIMBOLOS (PASSO 2) ---
    for ($i = 0; $i -lt $qtSymbols; $i++) {
        $password += (Get-Symbol)
    }

    # --- MONTAGEM DOS NUMEROS (PASSO 3) ---
    for ($i = 0; $i -lt $qtNumbers; $i++) {
        $password += (Get-Number)
    }

    return $password
}

function Read-ComprimentoSenha {
    <#
    .SYNOPSIS
        Solicita um tamanho valido de senha entre 8 e 30 caracteres.

    .OUTPUTS
        Inteiro entre 8 e 30. Enter seleciona o padrao de 10 caracteres.
    #>
    while ($true) {
        # Enter mantem 10 para agilizar o atendimento no Service Desk.
        $entrada = (Read-Host 'Comprimento da senha (8 a 30) - Enter mantem 10').Trim()
        if ([string]::IsNullOrWhiteSpace($entrada)) { return 10 }

        # TryParse evita erro de conversao quando o operador digita texto.
        $comprimento = 0
        if ([int]::TryParse($entrada, [ref]$comprimento) -and
            $comprimento -ge 8 -and $comprimento -le 30) {
            return $comprimento
        }

        Write-Host 'Valor invalido. Digite um numero inteiro entre 8 e 30.' -ForegroundColor Yellow
    }
}

function Read-CategoriaSenha {
    <#
    .SYNOPSIS
        Pergunta se a categoria indicada deve permanecer selecionada.
    #>
    param (
        [Parameter(Mandatory = $true)]
        [string]$NomeCategoria,
        [Parameter(Mandatory = $true)]
        [bool]$SelecionadaPorPadrao
    )

    while ($true) {
        $estadoPadrao = if ($SelecionadaPorPadrao) { 'S' } else { 'N' }
        $resposta = (Read-Host "$NomeCategoria? (S/N; Enter mantem $estadoPadrao)").Trim()

        if ([string]::IsNullOrWhiteSpace($resposta)) { return $SelecionadaPorPadrao }
        if ($resposta -match '^(s|sim)$') { return $true }
        if ($resposta -match '^(n|nao|não)$') { return $false }

        Write-Host 'Resposta invalida. Digite S, N ou pressione Enter.' -ForegroundColor Yellow
    }
}

function Format-ResumoConfiguracaoSenha {
    <#
    .SYNOPSIS
        Cria um resumo legivel das escolhas do operador.
    #>
    param (
        [Parameter(Mandatory = $true)]
        [ValidateNotNull()]
        $Configuracao
    )

    $categorias = @()
    if ($Configuracao.Maiusculas) { $categorias += 'maiusculas' }
    if ($Configuracao.Minusculas) { $categorias += 'minusculas' }
    if ($Configuracao.Numeros)    { $categorias += 'numeros' }
    if ($Configuracao.Simbolos)   { $categorias += 'simbolos (@#)' }

    return "$($Configuracao.Comprimento) caracteres; $($categorias -join ', ')"
}

function Read-ConfiguracaoSenha {
    <#
    .SYNOPSIS
        Le o padrao, uma configuracao personalizada ou o cancelamento.
    #>
    $configuracaoPadrao = New-ConfiguracaoSenhaPadrao

    while ($true) {
        Write-Host "`nPadrao: $(Format-ResumoConfiguracaoSenha -Configuracao $configuracaoPadrao)"
        Write-Host '[Enter] Usar o padrao'
        Write-Host '[1]     Personalizar'
        Write-Host '[0]     Voltar ao menu principal'
        $opcao = (Read-Host 'Escolha').Trim()

        switch ($opcao) {
            '' {
                return $configuracaoPadrao
            }
            '0' {
                return $null
            }
            '1' {
                $comprimento = Read-ComprimentoSenha

                while ($true) {
                    $maiusculas = Read-CategoriaSenha -NomeCategoria 'Incluir letras maiusculas' -SelecionadaPorPadrao $configuracaoPadrao.Maiusculas
                    $minusculas = Read-CategoriaSenha -NomeCategoria 'Incluir letras minusculas' -SelecionadaPorPadrao $configuracaoPadrao.Minusculas
                    $numeros    = Read-CategoriaSenha -NomeCategoria 'Incluir numeros'            -SelecionadaPorPadrao $configuracaoPadrao.Numeros
                    $simbolos   = Read-CategoriaSenha -NomeCategoria 'Incluir simbolos (@#)'      -SelecionadaPorPadrao $configuracaoPadrao.Simbolos

                    if ($maiusculas -or $minusculas -or $numeros -or $simbolos) {
                        return [PSCustomObject]@{
                            Comprimento = $comprimento
                            Maiusculas  = $maiusculas
                            Minusculas  = $minusculas
                            Numeros     = $numeros
                            Simbolos    = $simbolos
                        }
                    }

                    Write-Host 'Marque pelo menos uma opcao!' -ForegroundColor Yellow
                }
            }
            default {
                Write-Host 'Opcao invalida. Pressione Enter, 1 ou 0.' -ForegroundColor Yellow
            }
        }
    }
}

function Invoke-GeradorSenha {
    <#
    .SYNOPSIS
        Gera uma senha local, copia-a para a area de transferencia e a exibe.
    #>
    $configuracao = Read-ConfiguracaoSenha
    if ($null -eq $configuracao) {
        Write-Host "`nOperacao cancelada. Nenhuma senha foi gerada." -ForegroundColor Yellow
        return 'VoltarAoMenu'
    }

    while ($true) {
        try {
            $senha = New-SenhaTemporaria -Configuracao $configuracao
        }
        catch {
            Write-Host "`n[ERRO] Nao foi possivel gerar a senha: $($_.Exception.Message)" -ForegroundColor Red
            return
        }

        Write-Host "`nConfiguracao: $(Format-ResumoConfiguracaoSenha -Configuracao $configuracao)" -ForegroundColor Cyan
        Write-Host "Senha gerada: $senha" -ForegroundColor Green

        try {
            Set-Clipboard -Value $senha -ErrorAction Stop
            Write-Host 'Senha copiada para a area de transferencia.' -ForegroundColor Green
        }
        catch {
            Write-Host "`n[ERRO] Nao foi possivel copiar a senha para a area de transferencia: $($_.Exception.Message)" -ForegroundColor Red
        }

        Write-Host '[Enter] Voltar ao menu'
        Write-Host '[1]     Gerar outra senha'
        while ($true) {
            $opcao = (Read-Host 'Escolha').Trim()
            if ([string]::IsNullOrWhiteSpace($opcao)) { return 'VoltarAoMenu' }
            if ($opcao -eq '1') { break }
            Write-Host 'Opcao invalida. Pressione Enter ou digite 1.' -ForegroundColor Yellow
        }
    }
}