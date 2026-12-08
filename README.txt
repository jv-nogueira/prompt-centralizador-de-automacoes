==============================================================
  GESTAO-TAREFAS - Automacao Service Desk
  PowerShell 5.1 | Windows 10/11
==============================================================

COMO INICIAR
------------
Clique duas vezes em:
  Iniciar-Gestao-AD.bat

Ou abra o CMD/PowerShell e execute:
  cd I:\Equipe\Scripts\Gestao-Tarefas
  .\Iniciar-Gestao-AD.bat

O caminho da pasta pode estar em uma unidade local ou de rede. O menu calcula
seus caminhos a partir dos proprios arquivos, sem depender da unidade atual.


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
     [1] Apenas consultar
     [2] Redefinir senha temporaria
     [0] Voltar ao menu
4. Na redefinicao, escolha uma das formas:
     [1] Gerar senha temporaria padrao de 10 caracteres.
     [2] Digitar uma senha manualmente, com entrada oculta e confirmacao.
5. Informe se a pessoa deve trocar a senha no proximo logon.
6. Opcionalmente, escolha reativar/desbloquear a conta e confirme a operacao.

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


OPCAO [3] - GERAR SENHA
-----------------------
Esta opcao somente gera e exibe uma senha para o operador copiar e usar. Ela:
  - Nao solicita login, nao importa RSAT e nao consulta nem altera o Active
    Directory.
  - Aceita comprimento de 8 a 30 caracteres; o padrao e 10.
  - Permite incluir maiusculas, minusculas, numeros e simbolos @#.
  - Usa geracao criptograficamente segura e garante ao menos um caractere de
    cada categoria selecionada.
  - Exclui caracteres ambiguos: l, o, I, O, 0 e 1.
  - Nao salva a senha gerada em arquivo ou configuracao.

As funcoes criptograficas ficam em Compartilhados\Password-Helpers.ps1. A
Opcao 1 reutiliza o mesmo gerador para a senha temporaria, sem transferir
responsabilidade de AD para a Opcao 3.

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
  - Acesso de leitura a pasta do projeto (inclusive em unidade de rede).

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

Para alterar categorias ou caracteres de senha, edite
Compartilhados\Password-Helpers.ps1. Para alterar a interacao e os prompts do
gerador, edite Opcao-3-GeradorSenha\Gerador-SenhaAD.ps1.
Para alterar o servidor proxy padrao ou as opcoes do submenu, edite
Opcao-4-ConfigurarProxy\scripts\menu-proxy.ps1.


ERROS E CODIGO DE SAIDA
-----------------------
O lancador Iniciar-Gestao-AD.bat inicia o menu com PowerShell sem perfil e
captura o codigo de saida. O menu usa [Environment]::Exit() no erro de
inicializacao para evitar o codigo 255 que ocorria com "exit 1" em alguns
hosts do Windows PowerShell 5.1. Erros durante uma opcao sao exibidos e o
menu permanece aberto para que o operador possa ler a mensagem.


SUPORTE
-------
Para permissoes ou politica de senhas do dominio, consulte o administrador
responsavel pelo Active Directory.
==============================================================
