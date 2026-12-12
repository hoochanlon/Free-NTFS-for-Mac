# Guia do Nigate

## Sobre o Nigate e cuidados de segurança

O Nigate é um app nativo do macOS, desenvolvido com Swift e SwiftUI. Ele requer o macOS 14 ou posterior, identifica partições NTFS por meio dos serviços de disco do macOS e usa o MacFUSE em conjunto com o `ntfs-3g` para montá-las em modo de leitura e gravação.

A montagem, o reparo e a formatação podem afetar os dados do disco. Antes de começar, faça um backup dos arquivos importantes. Durante as transferências, não desconecte a unidade nem force o encerramento do app. O `ntfsfix` corrige apenas alguns tipos de problema no NTFS e não substitui o `chkdsk` do Windows.

O app não desativa o Gatekeeper nem altera os ajustes globais de segurança. Ao instalar o MacFUSE ou uma extensão do sistema, siga as instruções do macOS e verifique se o instalador vem de uma fonte confiável.

## Primeiros passos e dependências

1. Abra **Dependências** e selecione **Verificar dependências** para conferir o estado do macOS, do Xcode Command Line Tools, do Homebrew, do MacFUSE, do `ntfs-3g` e do `fswatch` (opcional).
2. Para montar volumes em modo de leitura e gravação, é preciso ter o macOS 14 ou posterior, o MacFUSE e o `ntfs-3g`. A lista de dependências explica para que serve cada um dos demais componentes e indica se ele é obrigatório.
3. A opção **Instalar todas as dependências** instala apenas os componentes que faltam: Xcode Command Line Tools, Homebrew, MacFUSE, `ntfs-3g` e `fswatch` (opcional). O macOS pode exibir a janela de um instalador e pedir uma senha. Aprove a extensão do sistema do MacFUSE somente quando o macOS solicitar.
4. Após a instalação ou a aprovação, verifique as dependências novamente. A montagem de volumes NTFS para leitura e gravação e as ações relacionadas só ficam disponíveis quando o MacFUSE e o `ntfs-3g` estão prontos para uso. Se o macOS informar que o app está danificado ou se você precisar ativar extensões do sistema de arquivos ou aprovar uma extensão do kernel, consulte as próximas seções.

## Noções básicas sobre o Mac

### Diferença entre tirar um único app da quarentena e desativar o Gatekeeper em todo o sistema

#### “O arquivo está danificado e deve ser movido para o Lixo”

Como [a Apple controla a execução de softwares transferidos](https://developer.apple.com/developer-id/), ao abrir um app baixado, você pode ver a mensagem “Este software está danificado e deve ser movido para o Lixo”. Escolha Cancelar.

![](images/1.png)

Em **Aplicativos → Terminal**, execute este comando para tirar o app da quarentena:

```bash
xattr -cr /Applications/nigate.app
```

![](images/2.png)

Siga as instruções da imagem.

![](images/3.png)

#### Permitir apps de qualquer origem

Para desativar o Gatekeeper em todo o sistema, execute:

```bash
sudo spctl --master-disable
```

Quando aparecer a mensagem `Globally disabling the assessment system needs to be confirmed in System Settings.`, siga as instruções da imagem.

![](images/4.png)

#### Resumo

`xattr -cr`: liberação pontual, mais precisa e segura — desbloqueia apenas este app. (⭐⭐⭐⭐⭐ opção preferencial)

`spctl --master-disable`: desativação em todo o sistema, de alto risco — remove por completo essa barreira de segurança do Mac. (⭐⭐⭐ não recomendado, mas pode ser usado por profissionais de TI)

### Permitir extensões do kernel de terceiros

Quando aparecer o aviso de que uma extensão do sistema foi bloqueada, abra **Privacidade e Segurança** nos Ajustes do Sistema e permita a extensão do sistema de “Benjamin Fleischer”.

![](images/bc-3.png)

Na seção Segurança de Privacidade e Segurança, clique na opção para ativar a extensão do sistema.

![](images/bc-1.png)

Em seguida, o macOS solicitará que você desligue o Mac e entre na Recuperação do macOS. Clique em **Desligar** e siga as etapas da seção Desativar a SIP, abaixo.

![](images/bc-2.png)

### Desativar a SIP

SIP é a sigla em inglês para Proteção da Integridade do Sistema (System Integrity Protection). Esse recurso, também conhecido como Rootless, limita até mesmo o controle da conta root sobre o sistema. A SIP vem ativada por padrão. A imagem abaixo mostra que ela está ativada.

![](images/6.png)

Com o Mac desligado, mantenha o botão liga/desliga pressionado até aparecer a mensagem **Carregando opções de inicialização**.

![](images/7.gif)

Continue pressionando o botão liga/desliga.

![](images/8.png)

Agora você pode soltar o botão liga/desliga.

![](images/9.png)

Selecione uma conta, clique em **Seguinte** e digite a senha do Mac.

![](images/10.png)

Clique em **Opções** e prossiga.

![](images/11.png)

Na barra de menus, escolha **Utilitários → Utilitário de Segurança da Inicialização**.

![](images/12.png)

Como alternativa, abra o Terminal, execute `csrutil disable` e reinicie o Mac (método 2).

Para continuar com o método 1, clique em **Política de Segurança**.

![](images/13.png)

Selecione **Segurança Reduzida**, ative **Permitir que o usuário gerencie extensões do kernel de desenvolvedores identificados** e confirme.

![](images/14.png)

No Terminal, execute `csrutil status` para verificar se a SIP está ativada ou desativada.

![](images/15.png)

### Ativar extensões do sistema de arquivos

Nos Ajustes do Sistema, em **Geral**, acesse **Itens de Início de Sessão e Extensões → Extensões → Por Categoria → Extensões do Sistema de Arquivos**. Clique no ícone de informações desse item ou execute o comando abaixo para ir direto a essa tela. Em seguida, ative o ntfs-3g (se estiver na lista), o macFUSE e as opções relacionadas.

```shell
open "x-apple.systempreferences:com.apple.ExtensionsPreferences?extensionPointIdentifier=com.apple.fskit.fsmodule"
```

![](images/5.png)

## Dispositivos e operações

Quando você conecta uma unidade NTFS, o Nigate a examina e lista os volumes reconhecidos em **Dispositivos NTFS**. Cada cartão mostra o nome do volume, o identificador do dispositivo, o ponto de montagem, o espaço disponível e a capacidade total. Selecione **Atualizar** para buscar dispositivos novamente. Os controles de ações em lote permitem montar, restaurar o modo somente leitura, desmontar ou ejetar os dispositivos compatíveis com cada ação.

### Guia de ícones

- **Navegação**: a peça de quebra-cabeça abre Dependências, o disco abre Dispositivos NTFS, o ponto de interrogação abre Ajuda e a engrenagem abre Ajustes.
- **Barra de título**: clique na xícara de café para alternar entre os modos de prevenção de repouso. Mantenha o escudo pressionado por 3 segundos para ativar ou desativar a proteção de estado. O símbolo de energia encerra o app, o coração abre Apoiar o autor, o símbolo de informações abre Sobre e o sol ou a lua alterna a aparência.
- **Indicador de estado**: o ponto na barra de título e o ícone na barra de menus usam as mesmas cores. Verde indica que todos os dispositivos montados estão em modo de leitura e gravação. Laranja indica que todos os dispositivos montados estão em modo somente leitura. Cinza indica que não há nada montado, seja porque nenhum dispositivo NTFS foi reconhecido, seja porque só há volumes desmontados. Quando há mais de um estado, o ponto é dividido em partes iguais, sempre nesta ordem, da esquerda para a direita: verde (leitura e gravação), laranja (somente leitura) e cinza (desmontado). O tamanho das partes não varia conforme o número de dispositivos. Se faltar alguma dependência essencial, o ponto na barra de título fica vermelho.
- **Ações do dispositivo**: a seta circular atualiza a lista, o lápis monta o volume para leitura e gravação, o olho restaura o modo somente leitura, o símbolo de ejeção desmonta o volume e o disco com um X ejeta o dispositivo. A chave de boca e a chave de fenda indicam a ação de reparar, o cursor de texto indica a de renomear, o disco interno indica a de formatar e a seta curva indica a de redefinir. No cartão do dispositivo, o ícone do disco e o texto de estado ficam verdes para leitura e gravação, laranja para somente leitura e cinza quando o volume está desmontado. Cada ícone de ação vem acompanhado de um texto descritivo.

- **Somente leitura**: você pode ler os arquivos, mas não pode alterá-los. A Inicialização Rápida ou a hibernação do Windows pode deixar o sistema de arquivos em um estado inseguro. Desligue o Windows por completo antes de reconectar a unidade ao Mac.
- **Montar para leitura e gravação**: selecione **Leitura e gravação** e autorize a operação como administrador. O Nigate desmonta o volume atual antes de montá-lo com o `ntfs-3g`. Antes de começar, feche os apps que estiverem usando o volume.
- **Restaurar somente leitura**: desfaz a montagem para leitura e gravação e solicita ao macOS que monte o volume em modo somente leitura. A escolha manual impede temporariamente que a montagem automática reverta essa alteração.
- **Desmontar**: desmonta o sistema de arquivos, mas mantém o dispositivo conectado. Atualize a lista de dispositivos para montá-lo novamente.
- **Ejetar**: solicita ao macOS que ejete o dispositivo. Aguarde a conclusão bem-sucedida da operação antes de desconectá-lo. Primeiro, feche os apps que estiverem usando a unidade.
- **Redefinir**: use esta opção se o sistema indicar que o dispositivo está ocupado. O Nigate desmonta a partição, executa o `ntfsfix` e tenta montá-la em modo somente leitura. É preciso obter autorização de administrador, e o reparo pode colocar os dados em risco.
- **Reparar**: executa o `ntfsfix` para fazer reparos limitados no sistema de arquivos e tenta restaurar o modo de montagem anterior. Se a operação falhar, anote o erro e evite repetir as tentativas de reparo em unidades com dados importantes.
- **Renomear**: digite um novo nome para o volume. O Nigate desmonta o dispositivo, atualiza o rótulo NTFS e o nome da partição e restaura o modo anterior, seja somente leitura ou leitura e gravação. O nome deve ter de 1 a 32 caracteres e não pode conter `\\ / : * ? " < > |`. Não transfira arquivos durante essa operação.

### Diferença entre desmontar e ejetar

| Ação | Montagem do sistema de arquivos | Conexão do dispositivo | Como usar novamente |
| --- | --- | --- | --- |
| Desmontar | Desfeita | O dispositivo continua conectado | Atualize a lista e monte o volume novamente |
| Ejetar | Desfeita ao ejetar o dispositivo | O sistema recebe uma solicitação para desconectar o dispositivo | Reconecte o dispositivo |

Desmontar uma unidade não é o mesmo que desconectá-la com segurança. Use **Ejetar** e aguarde a confirmação antes de desconectar a unidade.

## Formatação

A formatação apaga todas as partições e todos os dados do disco inteiro. Não é possível desfazer essa operação. O Nigate recria o disco inteiro com um mapa de partição GPT e um sistema de arquivos NTFS, em vez de apagar apenas o volume selecionado. Antes de começar, faça um backup e confira se a unidade selecionada e a capacidade indicada estão corretas.

Por segurança, a formatação só é permitida quando o macOS confirma que o destino é um disco físico externo inteiro e não é o disco de inicialização. Discos internos, virtuais ou sintetizados e imagens de disco não podem ser formatados. As informações sobre o dispositivo, a partição e o protocolo devem estar completas e ser coerentes entre si. Se alguma informação estiver ausente, for desconhecida ou entrar em conflito com outra, a formatação será bloqueada. Durante a formatação, não desconecte a unidade, não desligue o Mac nem force o encerramento do app.

## Montagem automática para leitura e gravação

Ao buscar dispositivos, o Nigate identifica os volumes NTFS que **já estão montados e em modo somente leitura** e os monta novamente para leitura e gravação. A janela do app não precisa estar aberta. Os dispositivos desmontados, os que já estão em modo de leitura e gravação e os que não foram reconhecidos ficam de fora. A montagem automática pode solicitar autorização de administrador.

Quando você restaura manualmente o modo somente leitura ou usa **Redefinir**, o Nigate registra essa escolha para a conexão atual e não volta imediatamente ao modo de leitura e gravação. Se depois você montar o volume manualmente para leitura e gravação, essa escolha será apagada.

## Prevenção de repouso e proteção de estado

Clique na xícara de café na barra de título para alternar entre **Permitir repouso → Nunca entrar em repouso → Prevenção inteligente de repouso → Permitir repouso**. A prevenção inteligente de repouso é o modo padrão. A proteção de estado bloqueia esse controle.

- **Permitir repouso**: o Nigate não impede que o sistema entre em repouso.
- **Nunca entrar em repouso**: impede o repouso por inatividade o tempo todo, mesmo quando a unidade está ociosa. Use esse modo para tarefas demoradas.
- **Prevenção inteligente de repouso**: monitora apenas os discos montados. O Nigate impede o repouso enquanto detecta atividade nos discos e volta a permiti-lo cerca de 20 segundos após o fim da atividade. Se não houver discos montados, o Nigate não bloqueia o repouso continuamente.

A prevenção de repouso termina quando você encerra o app. Para ativar ou desativar a proteção de estado, mantenha o escudo da barra de título pressionado por 3 segundos. Esse recurso ajuda a evitar alterações acidentais, mas não protege os discos contra falhas ou perda de dados.

## Ajustes

Na página **Ajustes**, você pode escolher se o Nigate deve lembrar a senha de administrador até o encerramento do app e se deve abrir ao iniciar a sessão. Também pode escolher a página inicial, o idioma da interface e a aparência, além de ativar as dicas que aparecem ao passar o cursor sobre os botões. Essas dicas vêm desativadas por padrão. A senha fica na memória apenas durante a sessão atual e não é salva nas Chaves. Você pode desativar essa opção ou fazer com que o Nigate esqueça a senha a qualquer momento.

Fechar a janela não encerra o Nigate. Ele continua disponível na barra de menus. Use o ícone na barra de menus para reabrir a janela ou gerenciar dispositivos NTFS. As preferências de idioma e aparência são salvas automaticamente. Você também pode controlar a prevenção de repouso pela barra de título.

## Solução de problemas

### Por que meu volume está em modo somente leitura?

Por padrão, o macOS monta volumes NTFS em modo somente leitura. Na página Dependências, verifique se o MacFUSE e o `ntfs-3g` estão prontos para uso e selecione **Leitura e gravação**. Se você usou a Inicialização Rápida ou a hibernação do Windows, primeiro reconecte a unidade ao computador com Windows e desligue o sistema por completo.

### A montagem falha ou excede o tempo limite

Verifique novamente as dependências, feche os outros apps que estiverem usando a unidade e confirme se a operação foi autorizada por um administrador. Um desligamento incorreto do Windows também pode deixar o sistema de arquivos em um estado inconsistente. Se o tempo limite for excedido, atualize a lista de dispositivos antes de tentar novamente. Evite repetir a operação durante transferências de arquivos.

### Erro `Resource busy`

Feche as janelas do Finder e os apps que estiverem usando o volume. Em seguida, selecione **Redefinir** no cartão do dispositivo. O Nigate desmonta a partição, executa o `ntfsfix` e tenta montá-la novamente em modo somente leitura. É necessária autorização de administrador. Antes de começar, faça um backup dos dados importantes. Se o problema persistir, anote o erro e procure suporte em vez de executar comandos destrutivos no Terminal sem ter certeza do identificador do disco.

### `umount: Operation not permitted` mesmo com a senha correta

Esse erro não indica que a senha está incorreta. Para montar um volume em modo de leitura e gravação, é preciso desmontá-lo primeiro. Nas versões mais recentes do macOS, o Disk Arbitration costuma negar a execução de `sudo umount`. Nesse caso, o Nigate usa `diskutil unmount`. Se a operação continuar falhando:

1. Feche as janelas do Finder e os apps que estiverem usando o disco.
2. Em **Ajustes do Sistema → Privacidade e Segurança**, permita que o Nigate acesse **Volumes Removíveis**.
3. Se necessário, conceda também **Acesso Total ao Disco**. Em seguida, encerre o Nigate por completo e abra-o novamente.
4. Digite a senha de início de sessão do Mac, não a senha do iCloud nem um PIN separado da tela de bloqueio.

### O reparo não restaurou o acesso de leitura e gravação

Os recursos do `ntfsfix` são limitados. Em alguns casos, ele só consegue reparar parte dos metadados. No Windows, use o `chkdsk` com privilégios de administrador para verificar a unidade. Se você não conseguir acessar dados importantes, pare de gravar na unidade e priorize a recuperação dos dados.

### O MacFUSE está desatualizado ou a extensão foi bloqueada após uma atualização do macOS

Na página Dependências, expanda a seção MacFUSE e siga as instruções de atualização. Aprove a extensão verificada em **Ajustes do Sistema → Privacidade e Segurança**. Os nomes das opções variam de acordo com a versão do macOS. Não deixe o Gatekeeper desativado. Se alguma etapa da documentação exigir uma alteração temporária nos ajustes de segurança, siga as orientações do aviso e restaure o ajuste logo em seguida. Se um Mac com chip da Apple ainda não conseguir carregar a extensão do kernel, consulte a seção **Desativar a SIP** acima.

### Onde está meu dispositivo após a desmontagem?

A desmontagem apenas desfaz a montagem do sistema de arquivos. O dispositivo continua conectado. Atualize a lista de dispositivos para montá-lo novamente. Use **Ejetar** antes de desconectá-lo.

Para obter mais ajuda, consulte a [central de solução de problemas](https://github.com/hoochanlon/Free-NTFS-for-Mac/issues/9). Ao relatar um problema, informe a versão do macOS, os detalhes do dispositivo, a operação realizada e a mensagem de erro completa. Nunca inclua senhas nem o conteúdo de arquivos pessoais.
