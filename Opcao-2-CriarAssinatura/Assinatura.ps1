# =============================================================================
# Assinatura.ps1  —  Geração da imagem de assinatura de e-mail
# =============================================================================
#
# RESPONSABILIDADE DESTE ARQUIVO
# --------------------------------
# Recebe os dados do colaborador (nome, cargo, e-mail, etc.) via prompts
# interativos e "imprime" o texto sobre a imagem template da assinatura,
# salvando o resultado em Imagens\Assinatura\<Nome>.png na máquina do usuário.
#
# COMO FUNCIONA (PASSO A PASSO)
# --------------------------------
# 1. Localiza a imagem template (Assinatura2024.png) e a fonte (Aller_Rg.ttf)
#    na mesma pasta que este script.
# 2. Carrega a imagem em memória via System.Drawing.
# 3. Cria os objetos de fonte e pincel com as cores da identidade visual.
# 4. Desenha cada campo (nome, cargo, e-mail, etc.) na posição configurada.
# 5. Salva a imagem resultante na pasta de Imagens do usuário atual.
#
# COMO AJUSTAR POSIÇÕES DO TEXTO
# --------------------------------
# Variáveis de posição:
#   $x           : posição horizontal (em pixels) do início do texto
#   $y           : posição vertical inicial (calculada a partir da base da imagem)
#   $lineSpacing : espaçamento entre linhas maiores (nome, cargo, email)
#   $lineSpacingSmall : espaçamento entre linhas menores (telefone, ramal, celular)
#
# Para ajustar: abra a imagem template em um editor (ex.: Paint, Figma),
# identifique as coordenadas X e Y da área de texto, e atualize as variáveis.
#
# COMO ALTERAR CORES
# -------------------
# As cores usam o modelo RGB (Red, Green, Blue), valores de 0 a 255.
# Exemplo: New-Brush 94 112 136 = R:94 G:112 B:136 (azul-acinzentado).
# Para converter hex (#5E7088) para RGB: R=0x5E=94, G=0x70=112, B=0x88=136.
#
# COMO ALTERAR FONTES
# --------------------
# A fonte é carregada de Aller_Rg.ttf via PrivateFontCollection.
# Para usar outra fonte: coloque o arquivo .ttf na mesma pasta e atualize
# a variável $fontPath.
# Para usar uma fonte do sistema (já instalada): substitua o bloco
# PrivateFontCollection por: $fontFamily = New-Object System.Drawing.FontFamily("Arial")
#
# DEPENDÊNCIAS
# -------------
# - System.Drawing (nativo no .NET Framework do Windows — sem instalação)
# - Assinatura2024.png   (template base)
# - Aller_Rg.ttf         (fonte personalizada)
# =============================================================================

#region ── Localização dos arquivos de recurso ────────────────────────────────
# Split-Path + $MyInvocation.MyCommand.Path: retorna o diretório deste script.
# Usamos $MyInvocation (não $PSScriptRoot) porque este script pode ser chamado
# pelo BAT via -File, onde $PSScriptRoot às vezes não é definido em PS 5.1
# dependendo da versão do host.
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path

# Caminhos dos recursos. Se você renomear os arquivos, atualize apenas aqui.
$signatureImagePath = Join-Path $scriptDir 'Assinatura2024.png'
$fontPath           = Join-Path $scriptDir 'Aller_Rg.ttf'

# Verifica se os recursos existem antes de tentar carregá-los.
# Isso evita exceções .NET com mensagens pouco claras para o operador.
if (-not (Test-Path -LiteralPath $signatureImagePath)) {
    Write-Host "[ERRO] Template de assinatura nao encontrado: $signatureImagePath" -ForegroundColor Red
    exit 1
}
if (-not (Test-Path -LiteralPath $fontPath)) {
    Write-Host "[ERRO] Arquivo de fonte nao encontrado: $fontPath" -ForegroundColor Red
    exit 1
}
#endregion

#region ── Coleta de dados do colaborador ─────────────────────────────────────
# Read-Host exibe um prompt e aguarda a digitação do operador.
# Os campos opcionais (telefone, ramal, celular) são verificados com
# [string]::IsNullOrEmpty antes de serem desenhados na imagem.
Write-Host "`n=== Criacao de Assinatura de E-mail ===" -ForegroundColor Cyan
$nome     = Read-Host 'Digite o Nome completo'
$cargo    = Read-Host 'Digite o Cargo'
$email    = Read-Host 'Digite o e-mail'
$telefone = Read-Host 'Digite o Telefone (opcional pressione Enter para pular)'
$ramal    = Read-Host 'Digite o Ramal   (opcional pressione Enter para pular)'
$celular  = Read-Host 'Digite o Celular  (opcional pressione Enter para pular)'
#endregion

#region ── Carregamento do System.Drawing e da fonte ─────────────────────────
# Add-Type -AssemblyName carrega uma DLL do .NET Framework para uso no PS.
# System.Drawing é o namespace de GDI+ (gráficos 2D nativo do Windows).
Add-Type -AssemblyName System.Drawing

# PrivateFontCollection permite usar fontes sem instalá-las no sistema.
# A fonte é carregada em memória apenas para esta execução do script.
$privateFonts = New-Object System.Drawing.Text.PrivateFontCollection
$privateFonts.AddFontFile($fontPath)
$fontFamily = $privateFonts.Families[0]  # Pega a primeira (e única) família da coleção

# Carrega a imagem template como objeto Bitmap (editável).
# [System.Drawing.Image]::FromFile cria uma cópia em memória — o arquivo
# original não é modificado. A imagem final será salva em outro caminho.
$image    = [System.Drawing.Image]::FromFile($signatureImagePath)
$graphics = [System.Drawing.Graphics]::FromImage($image)

# Melhora a qualidade de renderização do texto sobre a imagem.
# SmoothingMode.AntiAlias suaviza as bordas dos caracteres.
# TextRenderingHint.AntiAlias usa antialiasing sem hinting de fonte (melhor
# resultado para fontes decorativas como a Aller).
$graphics.SmoothingMode        = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$graphics.TextRenderingHint    = [System.Drawing.Text.TextRenderingHint]::AntiAlias
#endregion

#region ── Funções auxiliares de fonte e pincel ───────────────────────────────
function New-Font {
    <#
    .SYNOPSIS
        Cria um objeto Font do System.Drawing.

    .PARAMETER fontFamily  Família de fonte (objeto FontFamily).
    .PARAMETER fontSize    Tamanho em pontos tipográficos.
    .PARAMETER fontStyle   Estilo: Regular, Bold, Italic, etc.
    #>
    param($fontFamily, $fontSize, $fontStyle)
    return New-Object System.Drawing.Font($fontFamily, $fontSize, $fontStyle)
}

function New-Brush {
    <#
    .SYNOPSIS
        Cria um pincel sólido com a cor RGB especificada.

    .PARAMETER r  Componente vermelho (0–255).
    .PARAMETER g  Componente verde   (0–255).
    .PARAMETER b  Componente azul    (0–255).
    #>
    param([int]$r, [int]$g, [int]$b)
    return New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb($r, $g, $b))
}
#endregion

#region ── Configurações de fonte e cor ──────────────────────────────────────
# Tamanhos e estilos de cada campo. Ajuste os valores para mudar a aparência.
#
# FontStyle:
#   Regular = 0,  Bold = 1,  Italic = 2,  BoldItalic = Bold -bor Italic = 3
#
# Cores (RGB):
#   nome  : 94 112 136  → azul-acinzentado (cor principal da identidade)
#   cargo : 167 166 166 → cinza médio
#   email : 150 150 150 → cinza claro
#   tel/ramal/cel : 150 150 150 → cinza claro (igual ao e-mail)

$nomeFont          = New-Font $fontFamily 14 ([System.Drawing.FontStyle]::Bold)
$cargoFont         = New-Font $fontFamily 10 ([System.Drawing.FontStyle]::Bold -bor [System.Drawing.FontStyle]::Italic)
$emailFont         = New-Font $fontFamily  9 ([System.Drawing.FontStyle]::Regular)
$telefoneRamalFont = New-Font $fontFamily  9 ([System.Drawing.FontStyle]::Regular)

$nomeBrush         = New-Brush  94 112 136
$cargoBrush        = New-Brush 167 166 166
$emailBrush        = New-Brush 150 150 150
$telefoneRamalBrush= New-Brush 150 150 150
#endregion

#region ── Posicionamento do texto ────────────────────────────────────────────
# $x : margem esquerda do bloco de texto (em pixels a partir da borda esquerda)
# $y : posição vertical inicial, medida a partir da base da imagem ($image.Height)
#
# Como ajustar:
#   - Abra Assinatura2024.png no Paint e mova o mouse até o início da área de texto.
#   - A barra de status mostra as coordenadas X,Y em pixels.
#   - Atualize $x com o valor X e calcule $y = $image.Height - <valor Y da base>.
$x        = 195
$y        = $image.Height - 132  # 132 px acima da base da imagem

$lineSpacing      = 25  # Espaçamento entre nome, cargo e e-mail
$lineSpacingSmall = 16  # Espaçamento entre telefone, ramal e celular
$currentY         = $y  # Posição vertical atual (incrementada a cada linha)
#endregion

#region ── Desenho do texto na imagem ────────────────────────────────────────
# Graphics.DrawString(texto, fonte, pincel, x, y) desenha o texto na posição
# especificada. Cada chamada avança $currentY pelo espaçamento configurado.

$graphics.DrawString($nome,  $nomeFont,  $nomeBrush,  $x, $currentY)
$currentY += $lineSpacing

$graphics.DrawString($cargo, $cargoFont, $cargoBrush, $x, $currentY)
$currentY += $lineSpacing

$graphics.DrawString($email, $emailFont, $emailBrush, $x, $currentY)
$currentY += $lineSpacing

# Telefone e Ramal são exibidos na mesma linha quando ambos forem informados.
# Se apenas um deles for informado, apenas esse aparece.
if (-not [string]::IsNullOrEmpty($telefone) -or -not [string]::IsNullOrEmpty($ramal)) {
    $linhaRamal = ''
    if (-not [string]::IsNullOrEmpty($telefone)) { $linhaRamal  = $telefone }
    if (-not [string]::IsNullOrEmpty($telefone) -and -not [string]::IsNullOrEmpty($ramal)) {
        $linhaRamal += '  '  # Espaço entre telefone e ramal
    }
    if (-not [string]::IsNullOrEmpty($ramal)) { $linhaRamal += "Ramal: $ramal" }

    $graphics.DrawString($linhaRamal, $telefoneRamalFont, $telefoneRamalBrush, $x, $currentY)
    $currentY += $lineSpacingSmall
}

# Celular ocupa sua própria linha
if (-not [string]::IsNullOrEmpty($celular)) {
    $graphics.DrawString($celular, $telefoneRamalFont, $telefoneRamalBrush, $x, $currentY)
}
#endregion

#region ── Salvamento da imagem resultante ────────────────────────────────────
# A imagem é salva em: C:\Users\<usuario>\Pictures\Assinatura\<nome>.png
# [System.Environment]::GetFolderPath('MyPictures') retorna o caminho correto
# para qualquer idioma do Windows (en-US, pt-BR, etc.), sem hardcode de caminho.
$imagensPath    = [System.Environment]::GetFolderPath('MyPictures')
$assinaturaPath = Join-Path $imagensPath 'Assinatura'

# Cria a subpasta "Assinatura" se ela não existir.
if (-not (Test-Path -Path $assinaturaPath)) {
    New-Item -ItemType Directory -Path $assinaturaPath | Out-Null
}

# Nome do arquivo final: o nome do colaborador + .png.
# Caracteres inválidos para nome de arquivo NÃO são tratados aqui — se necessário,
# adicione: $nomeArquivo = $nome -replace '[\\/:*?"<>|]', '_'
$newImagePath = Join-Path $assinaturaPath "$nome.png"

# Salva a imagem editada no disco.
$image.Save($newImagePath, [System.Drawing.Imaging.ImageFormat]::Png)

Write-Host "`nAssinatura criada com sucesso!" -ForegroundColor Green
Write-Host "Arquivo salvo em: $newImagePath"  -ForegroundColor Cyan
#endregion

#region ── Liberação de recursos .NET ────────────────────────────────────────
# Dispose() libera os handles de GDI+ e previne vazamento de memória.
# A ordem importa: libere Graphics antes de Image.
$graphics.Dispose()
$image.Dispose()
#endregion