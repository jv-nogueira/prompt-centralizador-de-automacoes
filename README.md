==============================================================
  GESTAO-TAREFAS - Automacao Service Desk
  PowerShell 5.1 | Windows 10/11
==============================================================

COMO INICIAR
------------
Clique duas vezes em:
  Iniciar-Gestao-AD.bat

ESTRUTURA DO PROJETO
--------------------
Gestao-Tarefas\
|-- Iniciar-Gestao-AD.bat
|-- README.txt
|-- Core\
|   \-- Menu-Principal.ps1
|-- Compartilhados\
|   |-- AD-Helpers.ps1
|   \-- Password-Helpers.ps1
|-- Opcao-1-ConsultarRenovarLogin\
|   \-- Consultar-RenovarLogin.ps1
|-- Opcao-2-CriarAssinatura\
|   |-- Criar-AssinaturaEmail.ps1
|   |-- Criar.Assinatura.bat
|   |-- Assinatura.ps1
|   |-- Assinatura2024.png
|   |-- Assinatura2024__.png
|   \-- Aller_Rg.ttf
|-- Opcao-3-GeradorSenha\
|   \-- Gerador-SenhaAD.ps1
\-- Opcao-4-ConfigurarProxy\
    |-- Iniciar-Menu-Proxy.bat
    \-- scripts\
        \-- menu-proxy.ps1

Responsabilidades:
  - Core: carrega modulos, valida dependencias e exibe o menu principal.
  - Compartilhados: funcoes reutilizadas de AD e geracao segura de senhas.
  - Opcao-1: consulta contas e, mediante confirmacao, redefine senha no AD.
  - Opcao-2: cria a imagem de assinatura de e-mail.
  - Opcao-3: gera e exibe uma senha local; nao consulta nem altera o AD.
  - Opcao-4: consulta e altera as configuracoes de proxy do usuario.


OPCAO [1] - CONSULTAR / REDEFINIR SENHA DE REDE
-----------------------------------------------
1. Informe o login de rede do colaborador (SamAccountName).
2. O sistema consulta e exibe os dados formatados da conta.
3. Escolha uma acao:
     [Enter] Redefinir senha temporaria
     [0] Voltar ao menu
4. Na redefinicao, escolha uma das formas:
     [Enter] Gerar senha temporaria padrao de 10 caracteres.
     [1] Digitar uma senha manualmente, com entrada oculta e confirmacao.
     [0] Voltar ao menu
5. Deixar como padrão para a pessoa não trocar a senha no proximo logon e deixar como padrão para desbloquear a conta:
     [Enter] Confirme a operacao
     [1] Personalizar trocar a senha no próximo logon e desbloquear conta
     [0] Voltar ao menu

Senha manual:
  - E solicitada duas vezes com entrada oculta; as duas digitacoes precisam
    coincidir.
  - A senha nao e exibida novamente pelo sistema. A politica configurada no
    dominio Active Directory valida a complexidade e pode rejeitar a senha.

Reativacao/desbloqueio:
  - Quando solicitada, o sistema executa Set-ADUser com
    ChangePasswordAtLogon = $true e depois $false, chama Unlock-ADAccount e
    executa Enable-ADAccount se a consulta indicar que a conta esta desativada.
  - A alternancia de ChangePasswordAtLogon e mantida por compatibilidade com
    o procedimento operacional. Como a alternancia termina em $false, o sistema
    reaplica ao final a escolha do operador sobre troca no proximo logon.
  - Cada comando e uma alteracao separada no AD; uma falha posterior nao desfaz
    automaticamente as etapas que ja foram concluidas. A mensagem de erro
    informa quando a senha pode ja ter sido redefinida.


OPCAO [2] - CRIAR ASSINATURA DE E-MAIL
--------------------------------------
Executa o criador de assinatura e salva a imagem no perfil do operador.
O template PNG e a fonte TTF devem permanecer na pasta da Opcao 2.

[0] Voltar ao menu


OPCAO [3] - GERAR SENHA
-----------------------

1. Padrao: 10 caracteres; maiusculas, minusculas, numeros, simbolos (@#)
  [Enter] Usar o padrao
  [1]     Personalizar
  [0]     Cancelar e voltar ao menu
2. Senha gerada: JpsAE@5727
  [Enter] Voltar ao menu
  [1] Gerar outra senha

Esta opcao somente gera e exibe uma senha. Ela:
  - Aceita comprimento de 8 a 30 caracteres; o padrao e 10.
  - Permite incluir maiusculas, minusculas, numeros e simbolos @#.
  - Usa geracao criptograficamente segura e garante ao menos um caractere de
    cada categoria selecionada.
  - Exclui caracteres ambiguos: l, o, I, O, 0 e 1.
  - Salva na área de transferência automaticamente

As funcoes criptograficas ficam em Compartilhados\Password-Helpers.ps1. A
Opcao 1 reutiliza o mesmo gerador para a senha temporaria.

OPCAO [4] - CONFIGURAR PROXY
----------------------------
O submenu opera sobre a chave Internet Settings do usuario interativo:
  [1] Ver status do proxy.
  [2] Ativar o proxy padrao 127.0.0.1:8888.
  [3] Desabilitar o proxy, mantendo servidor e excecoes configurados.
  [4] Limpar os valores ProxyServer e ProxyOverride.
  [5] Voltar ao menu principal sem encerrar o sistema.

O nome e SID do usuario alvo sao exibidos antes das opcoes. Se o Windows nao
conseguir identificar o usuario interativo, o sistema informa que usara a
identidade do processo; confira o usuario mostrado antes de alterar valores.
O arquivo Opcao-4-ConfigurarProxy\Iniciar-Menu-Proxy.bat continua disponivel
para iniciar o submenu diretamente, fora do menu principal.


REQUISITOS E PERMISSOES
-----------------------
Requisitos gerais:
  - Windows 10/11 e Windows PowerShell 5.1.

Somente para a Opcao 1:
  - RSAT / modulo ActiveDirectory instalado e disponivel.
  - Permissao para localizar e ler as propriedades exibidas da conta.
  - Para redefinir senha: permissao de Reset Password.
  - Para configurar troca no proximo logon: permissao para alterar a
    propriedade correspondente da conta.
  - Para desbloquear/reativar: permissao de desbloqueio e, quando aplicavel,
    permissao de habilitar a conta.

Para a Opcao 4:
  - Perfil do usuario alvo carregado no Windows e permissao para alterar os
    valores de Internet Settings desse usuario.


MANUTENCAO
----------
Para adicionar uma opcao:
  1. Crie uma pasta Opcao-NomeDaFuncionalidade.
  2. Crie nela um script PowerShell com uma funcao Invoke-NomeDaFuncao.
  3. Adicione o caminho do modulo e suas dependencias em
     Core\Menu-Principal.ps1.
  4. Atualize esta estrutura e a documentacao da opcao neste README.

==============================================================
