# =============================================================================
# Criar-AssinaturaEmail.ps1  —  Opção 2: Criar assinatura de e-mail
# =============================================================================
#
# RESPONSABILIDADE DESTE ARQUIVO
# --------------------------------
# Localiza e executa o BAT lançador da assinatura (Criar.Assinatura.bat), que
# por sua vez executa Assinatura.ps1 dentro da pasta Opcao-2-CriarAssinatura\.
#
# ESTRUTURA DE ARQUIVOS DESTA OPÇÃO
# ------------------------------------
#
#   Opcao-2-CriarAssinatura\
#   ├── Criar-AssinaturaEmail.ps1    ← este arquivo (carregado pelo menu)
#   ├── Criar.Assinatura.bat         ← lançador manual (clique duplo) e do menu
#   ├── Assinatura.ps1               ← lógica de geração da imagem de assinatura
#   ├── Assinatura2024.png           ← template base da assinatura (imagem)
#   ├── Assinatura2024__.png         ← variação do template (caso necessário)
#   └── Aller_Rg.ttf                 ← fonte customizada da assinatura
#
# POR QUE USAR UM BAT INTERMEDIÁRIO?
# ------------------------------------
# O Assinatura.ps1 usa $MyInvocation.MyCommand.Path para localizar a fonte (.ttf)
# e o template (.png) na mesma pasta que ele. Executar o PS1 diretamente via
# Start-Process garante que %~dp0 e $MyInvocation resolvam corretamente,
# independente de qual pasta o usuário estava ao abrir o menu.
#
# COMO ATUALIZAR O TEMPLATE DA ASSINATURA
# -----------------------------------------
# 1. Substitua Assinatura2024.png por uma nova imagem mantendo o mesmo nome,
#    OU edite a variável $signatureImagePath dentro de Assinatura.ps1.
# 2. Se a posição do texto mudar, ajuste $x e $y em Assinatura.ps1.
# 3. Nenhuma alteração neste arquivo (Criar-AssinaturaEmail.ps1) é necessária.
#
# DEPENDÊNCIAS
# -------------
# - cmd.exe ($env:ComSpec) — disponível em todos os Windows
# - Criar.Assinatura.bat na mesma pasta que este arquivo
# =============================================================================

#region ── Resolução de caminho do lançador ───────────────────────────────────
# $PSScriptRoot é o caminho desta pasta (Opcao-2-CriarAssinatura\).
# Usamos isso para localizar o BAT que está na mesma pasta.
#
# POR QUE NÃO USAR CAMINHO RELATIVO DIRETO?
# -------------------------------------------
# Quando o Menu-Principal.ps1 faz dot-sourcing deste arquivo, o $PSScriptRoot
# de cada arquivo dot-sourced aponta para a pasta DO ARQUIVO, não do chamador.
# Portanto, $PSScriptRoot aqui é sempre Opcao-2-CriarAssinatura\, correto.
$script:CaminhoLancaAssinatura = Join-Path $PSScriptRoot 'Criar.Assinatura.bat'
#endregion

#region ── Invoke-CriarAssinaturaEmail (ponto de entrada da Opção 2) ─────────
function Invoke-CriarAssinaturaEmail {
    <#
    .SYNOPSIS
        Executa o BAT de criação de assinatura dentro da janela atual do menu.

    .DESCRIPTION
        1. Verifica se Criar.Assinatura.bat existe nesta pasta.
        2. Executa via cmd.exe com -NoNewWindow para manter o fluxo no console
           atual (o operador não vê uma nova janela abrir e fechar).
        3. Aguarda o processo terminar (-Wait) e verifica o código de saída.

    .NOTES
        A flag -NoNewWindow garante que os prompts do Assinatura.ps1 (Read-Host,
        pause) apareçam no mesmo console do menu. Sem ela, o PS1 abriria em
        segundo plano e encerraria sem interação.

        O argumento '/d /c ""path""' para cmd.exe:
          /d  : desativa AutoRun (evita que scripts de início do cmd interfiram)
          /c  : executa o comando e fecha cmd
          ""  : aspas duplas duplas são necessárias quando o caminho tem espaços
                e é passado como parte de uma string de argumentos para cmd.
    #>

    # Verificação de existência do BAT antes de tentar executar
    if (-not (Test-Path -LiteralPath $script:CaminhoLancaAssinatura -PathType Leaf)) {
        Write-Host "`nO lançador da assinatura nao foi encontrado:" -ForegroundColor Red
        Write-Host "  $script:CaminhoLancaAssinatura"              -ForegroundColor Yellow
        Write-Host "`nVerifique se os arquivos da Opcao 2 estao completos:" -ForegroundColor Yellow
        Write-Host "  Opcao-2-CriarAssinatura\Criar.Assinatura.bat"
        Write-Host "  Opcao-2-CriarAssinatura\Assinatura.ps1"
        Write-Host "  Opcao-2-CriarAssinatura\Assinatura2024.png"
        Write-Host "  Opcao-2-CriarAssinatura\Aller_Rg.ttf"
        return
    }

    # Pasta de trabalho para o BAT: a própria pasta da opção.
    # Isso garante que %~dp0 dentro do BAT aponte para Opcao-2-CriarAssinatura\.
    $pastaBat = Split-Path -Parent $script:CaminhoLancaAssinatura

    # Monta os argumentos para cmd.exe.
    # O formato '"/d /c ""{0}"""' produz: /d /c ""C:\...\Criar.Assinatura.bat""
    # As aspas duplas duplas são o escape do cmd para caminhos com espaços.
    $argumentosCmd = '/d /c ""{0}""' -f $script:CaminhoLancaAssinatura

    try {
        $processo = Start-Process `
            -FilePath       $env:ComSpec `
            -ArgumentList   $argumentosCmd `
            -WorkingDirectory $pastaBat `
            -NoNewWindow `
            -Wait `
            -PassThru `
            -ErrorAction Stop

        # Verifica o código de saída do BAT.
        # O BAT retorna 0 (sucesso) ou o código de erro do PowerShell interno.
        if ($processo.ExitCode -ne 0) {
            Write-Host "`nO script de assinatura terminou com codigo $($processo.ExitCode)." -ForegroundColor Red
            Write-Host "Verifique se a fonte e a imagem template estao na pasta correta."   -ForegroundColor Yellow
            return
        }

        Write-Host "`nProcesso de criacao da assinatura concluido com sucesso." -ForegroundColor Green
    }
    catch {
        Write-Host "`nErro ao iniciar o script de assinatura: $($_.Exception.Message)" -ForegroundColor Red
    }
}
#endregion