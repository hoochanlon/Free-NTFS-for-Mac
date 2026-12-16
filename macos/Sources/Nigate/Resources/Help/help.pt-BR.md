# Guia do Nigate

## Capítulo 1. Primeiros passos

Comece pelo que o Nigate faz e pelos riscos; depois confira se as dependências estão prontas.

### Sobre o Nigate e cuidados de segurança

O Nigate é um app nativo do macOS, desenvolvido com Swift e SwiftUI. Ele requer o macOS 14 ou posterior, identifica partições NTFS por meio dos serviços de disco do macOS e usa o MacFUSE em conjunto com o `ntfs-3g` para montá-las em modo de leitura e gravação.

> [!IMPORTANT]
> A montagem, o reparo e a formatação podem afetar os dados do disco. Antes de começar, faça um backup dos arquivos importantes. Durante as transferências, não desconecte a unidade nem force o encerramento do app. O `ntfsfix` corrige apenas alguns tipos de problema no NTFS e não substitui o `chkdsk` do Windows.

O app não desativa o Gatekeeper nem altera os ajustes globais de segurança. Ao instalar o MacFUSE ou uma extensão do sistema, siga as instruções do macOS e verifique se o instalador vem de uma fonte confiável.

### Primeiros passos e dependências

1. Abra **Dependências** e selecione **Verificar dependências** para conferir o estado do macOS, do Xcode Command Line Tools, do Homebrew, do MacFUSE, do `ntfs-3g` e do `fswatch` (opcional).
2. Para montar volumes em modo de leitura e gravação, é preciso ter o macOS 14 ou posterior, o MacFUSE e o `ntfs-3g`. A lista de dependências explica para que serve cada um dos demais componentes e indica se ele é obrigatório.
3. A opção **Instalar todas as dependências** instala apenas os componentes que faltam: Xcode Command Line Tools, Homebrew, MacFUSE, `ntfs-3g` e `fswatch` (opcional). O macOS pode exibir a janela de um instalador e pedir uma senha. Aprove a extensão do sistema do MacFUSE somente quando o macOS solicitar.
4. Após a instalação ou a aprovação, verifique as dependências novamente. A montagem de volumes NTFS para leitura e gravação e as ações relacionadas só ficam disponíveis quando o MacFUSE e o `ntfs-3g` estão prontos para uso. Se o macOS informar que o app está danificado ou se você precisar ativar extensões do sistema de arquivos ou aprovar uma extensão do kernel, consulte as próximas seções.

## Capítulo 2. Preparar o Mac

### Diferença entre tirar um único app da quarentena e desativar o Gatekeeper em todo o sistema

#### “O arquivo está danificado e deve ser movido para o Lixo”

Como [a Apple controla a execução de softwares transferidos](https://developer.apple.com/developer-id/), ao abrir um app baixado, você pode ver a mensagem “Este software está danificado e deve ser movido para o Lixo”. Escolha Cancelar.

![](images/1.jpg)

Em **Aplicativos → Terminal**, execute este comando para tirar o app da quarentena:

```bash
xattr -cr /Applications/nigate.app
```

![](images/2.jpg)

Siga as instruções da imagem.

![](images/3.jpg)

#### Permitir apps de qualquer origem

Para desativar o Gatekeeper em todo o sistema, execute:

```bash
sudo spctl --master-disable
```

Quando aparecer a mensagem `Globally disabling the assessment system needs to be confirmed in System Settings.`, siga as instruções da imagem.

![](images/4.jpg)

#### Resumo

`xattr -cr`: liberação pontual, mais precisa e segura — desbloqueia apenas este app. (⭐⭐⭐⭐⭐ opção preferencial)

`spctl --master-disable`: desativação em todo o sistema, de alto risco — remove por completo essa barreira de segurança do Mac. (⭐⭐⭐ não recomendado, mas pode ser usado por profissionais de TI)

### Permitir extensões do kernel de terceiros

Quando aparecer o aviso de que uma extensão do sistema foi bloqueada, abra **Privacidade e Segurança** nos Ajustes do Sistema e permita a extensão do sistema de “Benjamin Fleischer”.

![](images/bc-3.jpg)

Na seção Segurança de Privacidade e Segurança, clique na opção para ativar a extensão do sistema.

![](images/bc-1.jpg)

Em seguida, o macOS solicitará que você desligue o Mac e entre na Recuperação do macOS. Clique em **Desligar** e siga as etapas da seção Desativar a SIP, abaixo.

![](images/bc-2.jpg)

### Desativar a SIP

SIP é a sigla em inglês para Proteção da Integridade do Sistema (System Integrity Protection). Esse recurso, também conhecido como Rootless, limita até mesmo o controle da conta root sobre o sistema. A SIP vem ativada por padrão. A imagem abaixo mostra que ela está ativada.

![](images/6.jpg)

Com o Mac desligado, mantenha o botão liga/desliga pressionado até aparecer a mensagem **Carregando opções de inicialização**.

![](images/7.gif)

Continue pressionando o botão liga/desliga.

![](images/8.jpg)

Agora você pode soltar o botão liga/desliga.

![](images/9.jpg)

Selecione uma conta, clique em **Seguinte** e digite a senha do Mac.

![](images/10.jpg)

Clique em **Opções** e prossiga.

![](images/11.jpg)

Na barra de menus, escolha **Utilitários → Utilitário de Segurança da Inicialização**.

![](images/12.jpg)

Como alternativa, abra o Terminal, execute `csrutil disable` e reinicie o Mac (método 2).

Para continuar com o método 1, clique em **Política de Segurança**.

![](images/13.jpg)

Selecione **Segurança Reduzida**, ative **Permitir que o usuário gerencie extensões do kernel de desenvolvedores identificados** e confirme.

![](images/14.jpg)

No Terminal, execute `csrutil status` para verificar se a SIP está ativada ou desativada.

![](images/15.jpg)

### Ativar extensões do sistema de arquivos

Nos Ajustes do Sistema, em **Geral**, acesse **Itens de Início de Sessão e Extensões → Extensões → Por Categoria → Extensões do Sistema de Arquivos**. Clique no ícone de informações desse item ou execute o comando abaixo para ir direto a essa tela. Em seguida, ative o ntfs-3g (se estiver na lista), o macFUSE e as opções relacionadas.

```shell
open "x-apple.systempreferences:com.apple.ExtensionsPreferences?extensionPointIdentifier=com.apple.fskit.fsmodule"
```

![](images/5.jpg)

## Capítulo 3. Entender o disco

**Dois cartões de volume nem sempre indicam dois dispositivos.** Por exemplo, `Untitled` (`disk6s2`) e `Untitled 1` (`disk6s3`) estão no mesmo disco externo, `disk6`. Se quiser parar de usar só o primeiro volume por um tempo, escolha “Desmontar”. Para desconectar o disco do Mac, escolha “Ejetar”. Os dois volumes serão desconectados juntos.

### Do dispositivo aos arquivos: o que significam os dados do cartão?

| Termo | Exemplo | O que significa |
| --- | --- | --- |
| Dispositivo (disco inteiro) | `disk6` | Neste caso, é o disco externo que você conecta ao Mac. Ele pode ter várias partições. |
| Tabela de partições | GPT | Indica quais partições existem no disco, onde cada uma começa e quanto espaço ocupa. |
| Partição | `disk6s2` | Uma parte do espaço do disco. Neste exemplo, é a partição de número 2. |
| Sistema de arquivos | NTFS | A forma de organizar arquivos e pastas nesse espaço. Outros formatos comuns são exFAT e APFS. |
| Volume | `Untitled` | Unidade de armazenamento que você pode montar separadamente para guardar arquivos. Aqui, é o volume NTFS da partição 2. |
| Nome do volume (rótulo) | `Untitled` | O nome que aparece na tela. Você pode alterá-lo, e vários volumes podem ter o mesmo nome. |
| Identificador | `disk6s2` | Código que o macOS usa no momento para distinguir discos ou partições. O cartão mostra o identificador do disco ou da partição que contém o volume. |
| Ponto de montagem | `/Volumes/Untitled` | Caminho para acessar os arquivos do volume depois de montá-lo. Ao desmontá-lo, o volume e os arquivos continuam no disco. |

**Montar** um volume é fazer com que o macOS o inclua na estrutura de pastas para que você possa abri-lo no Finder. Um volume montado pode estar no modo somente leitura ou no modo de leitura e gravação. Desmontar um volume não é o mesmo que colocá-lo no modo somente leitura nem desconectar o dispositivo.

### Como interpretar /dev/disk4, disk4s1 e disk4s2

| Exemplo | Como interpretar |
| --- | --- |
| `disk4`, `/dev/disk4` | O primeiro é o identificador do disco inteiro. O segundo é o caminho do dispositivo no sistema. O `4` é um número atribuído pelo macOS, não o número da porta USB. |
| `disk4s1` | Em um disco com partições convencionais, `s1` indica a partição de número 1. Ela pode ser a partição do sistema EFI e não conter arquivos do usuário. |
| `disk4s2`, `/dev/disk4s2` | A partição de número 2 do mesmo disco e o caminho do dispositivo correspondente. `s2` não significa “segundo volume NTFS” nem indica o tipo de sistema de arquivos. |
| `/dev/disk6 (external, physical)` | Outro disco. `external` indica que ele é externo e `physical`, que é físico. O texto entre parênteses não faz parte do caminho. |

Os caminhos em `/dev/` apontam para discos ou partições. Para abrir os arquivos, use o ponto de montagem em `/Volumes/`. **O número não é permanente**: ao reconectar o disco ou reiniciar o Mac, o que era `disk4` pode passar a ser `disk6`, e outro dispositivo pode receber o número anterior.

Nem sempre há um volume por partição. Um volume NTFS pode ocupar um disco inteiro sem partições, e um contêiner APFS pode conter vários volumes que compartilham espaço. Se aparecer `synthesized` (disco lógico criado pelo sistema), não dá para identificar o disco físico correspondente só pelo número.

### Como saber se dois volumes estão no mesmo disco?

**No Utilitário de Disco:** escolha “Visualizar” > “Mostrar Todos os Dispositivos” e expanda o disco externo. Veja se os dois volumes aparecem sob o mesmo dispositivo no nível mais alto da lista. Confira também o modelo e a capacidade total do disco. A capacidade exibida no cartão é a do volume e pode ser diferente da capacidade do disco inteiro.

**No Terminal:** execute `diskutil list`. Este exemplo é simplificado. Os números e as capacidades podem ser diferentes no seu Mac. O comando apenas mostra informações, sem alterar o disco.

```text
/dev/disk6 (external, physical):
   #: TYPE                  NAME         SIZE       IDENTIFIER
   0: GUID_partition_scheme             *128.0 GB   disk6
   1: EFI                   EFI           209.7 MB  disk6s1
   2: Microsoft Basic Data  Untitled       70.0 GB  disk6s2
   3: Microsoft Basic Data  Untitled 1     57.8 GB  disk6s3
```

1. Na coluna `IDENTIFIER`, à direita, procure `disk6s2`, o identificador do cartão. Veja o cabeçalho acima: tanto `disk6s2` quanto `disk6s3` estão no grupo `/dev/disk6`. Já `disk5s2` pertence a outro disco. Mesmo que o nome seja igual, não é o mesmo volume.
2. A linha `0` mostra o esquema de partições e a capacidade total do disco, não outro volume. A linha `1` corresponde à partição do sistema EFI, que normalmente não aparece na lista de volumes NTFS.
3. `Microsoft Basic Data` é um tipo de partição. Essa informação, por si só, não confirma que o volume é NTFS. Execute `diskutil info disk6s2` (substitua `disk6s2` pelo seu identificador) e confira `Part of Whole` (disco ao qual a partição pertence, aqui `disk6`), `File System Personality` (sistema de arquivos) e `Mount Point` (ponto de montagem). Esse comando também só consulta informações.

### Ao selecionar um volume, o que será afetado?

Suponha que você esteja usando o cartão de `Untitled` (`disk6s2`) e que o outro volume seja `Untitled 1` (`disk6s3`).

| O que você quer fazer | O que escolher | O que acontece |
| --- | --- | --- |
| Alterar o acesso aos arquivos | Leitura e gravação / Restaurar o modo somente leitura | Só muda o modo de montagem do volume selecionado. O outro não é afetado. |
| Parar de usar um volume temporariamente | Desmontar | Só `Untitled` é desmontado. Você pode continuar usando `Untitled 1` e o dispositivo permanece conectado. |
| Desconectar o disco do Mac | Ejetar | Todos os volumes de `disk6` são desconectados juntos. Primeiro, feche os arquivos e aguarde o fim das transferências. Só desconecte o disco depois de confirmar que a ejeção foi concluída. |
| Apagar o disco inteiro | Formatar | O Nigate recria a tabela de partições de `disk6` e **apaga todas as partições e todos os dados. Não é possível desfazer essa ação.** Antes, faça backup dos arquivos importantes de todo o disco. |

**As caixas Ejetar e Formatar listam as partições de dados detectadas no mesmo disco e os respectivos formatos, quando reconhecidos.** Antes de confirmar, confira o identificador do disco inteiro no título e os nomes dos volumes logo abaixo. Se quiser desmontar apenas um volume, cancele e escolha **Desmontar**. **Se quiser formatar apenas uma partição, você deve cancelar.** Use o Gerenciamento de Disco no Windows e confira com cuidado qual partição você selecionou.

### Partições mistas

Um disco pode ter partições de dados NTFS e de outros formatos. Por exemplo, `disk5` contém Ventoy (disk5s1 · ExFAT) e SanDisk (disk5s2 · NTFS). Partições reservadas como EFI, sozinhas, não tornam um disco misto.

`Windows_NTFS` é um tipo de partição. Para conferir o sistema de arquivos real, veja o campo **File System Personality** na saída de `diskutil info` de cada partição.

Só volumes NTFS têm cartões de ação, portanto neste exemplo só o SanDisk tem um. A borda compartilhada e o selo `disk5` agrupam os cartões pelo disco físico. O selo **ExFAT** refere-se a outra partição nesse disco (Ventoy), não ao formato nem às permissões do SanDisk. Quando o grupo está recolhido, o uso de espaço conta apenas volumes NTFS.

Alternar para **Leitura e gravação** ou escolher **Desmontar** afeta somente o SanDisk. **Ejetar** desconecta o dispositivo inteiro, inclusive o Ventoy. **Formatar apaga de forma permanente todas as partições e dados de `disk5`, inclusive as que não aparecem na lista. Faça backup do disco inteiro primeiro.** Em qualquer uma das duas caixas, confira se o destino é o disco inteiro (`disk5`), não uma partição como `disk5s2`.

## Capítulo 4. Interface e status

A barra de título, a barra de menus e os cartões de volume usam os mesmos ícones e cores.

### Guia de ícones

**Navegação**

- {sf:puzzlepiece.extension} Dependências
- {sf:externaldrive} Dispositivos NTFS
- {sf:questionmark.circle} Ajuda
- {sf:gearshape} Ajustes

**Barra de título**

- {sf:cup.and.saucer.fill} Modos de prevenção de repouso
- {sf:lock.shield} Proteção de estado (pressione e segure por 3 segundos)
- {sf:power} Encerrar
- {sf:heart.fill} Apoio
- {icon:cyber-eye} Olho cibernético
- {sf:info.circle} Sobre
- {sf:sun.max.fill} Aparência clara
- {sf:moon.fill} Aparência escura

**Indicador de estado**: o ponto pequeno ao lado do título.

- {sf:circle.fill:green} Verde: todos os volumes montados em leitura e gravação
- {sf:circle.fill:orange} Laranja: todos os volumes montados em somente leitura
- {sf:circle.fill:gray} Cinza: nada montado (nenhum volume NTFS reconhecido ou todos desmontados)
- {sf:circle.fill:red} Vermelho: falta uma dependência essencial (somente barra de título; o ícone da barra de menus não fica vermelho por isso)

Vários estados aparecem em segmentos de largura igual, da esquerda para a direita: verde, laranja e depois cinza, independentemente da quantidade de volumes. A coloração do ícone da barra de menus está na próxima seção.

**Ações do dispositivo**

- {sf:arrow.clockwise} Atualizar
- {sf:externaldrive} Montar
- {sf:pencil} Leitura e gravação
- {sf:eye} Restaurar somente leitura
- {sf:eject} Desmontar volume
- {sf:externaldrive.badge.xmark} Ejetar o dispositivo inteiro
- {sf:wrench.and.screwdriver} Reparar
- {sf:character.cursor.ibeam} Renomear
- {sf:internaldrive} Formatar o disco inteiro

Cada ícone de ação tem um rótulo de texto. O ícone do disco e o texto de estado em cada cartão ficam verdes para leitura e gravação, laranja para somente leitura e cinza quando o volume está desmontado.

### Indicador de status dinâmico

O ícone do Nigate na barra de menus muda de cor conforme o estado de montagem dos discos. As cores aparecem no ícone em faixas de mesma largura, da esquerda para a direita, na mesma ordem dos pontos da barra de título. Durante a leitura, gravação ou exclusão de dados, o brilho da faixa correspondente aumenta e diminui suavemente. Clique no ícone para abrir a lista de volumes. Fechar a janela principal deixa o app na barra de menus.

Se você desativar **Status dinâmico na barra de menus** em **Ajustes → Status e avisos** ou se a lista ainda não tiver volumes NTFS, o ícone permanece na cor original. Com **Reduzir movimento** em Acessibilidade, o ícone ainda muda de cor, mas não pulsa.

- **Branco**: todos os volumes montados estão em leitura e gravação e não há transferência.
- **Pulso verde** (branco para verde): um volume de leitura e gravação está lendo, gravando ou copiando.
- **Laranja**: todos os volumes montados estão em somente leitura. Atividade em um volume somente leitura faz a faixa laranja pulsar do claro ao escuro; ela não fica verde.
- **Cinza**: nenhum volume NTFS está montado.
- **Faixas verde / laranja / cinza**: vários estados de montagem compartilham segmentos iguais da esquerda para a direita, independentemente da quantidade. Faixas ativas pulsam.
- **Pulso vermelho** (branco para vermelho): arquivos estão sendo excluídos. Se também houver transferência, o ícone fica verde à esquerda e vermelho à direita, e as duas faixas pulsam. O vermelho da barra de título indica uma dependência essencial ausente; não é o mesmo vermelho da barra de menus.

### Anel de progresso

Durante a montagem, a cópia ou a desmontagem, a janela principal mostra o progresso da operação e um pequeno arco contorna o orifício do ícone na barra de menus.

Em **Ajustes → Status e avisos**, a opção **Anel de progresso na barra de menus** vem ativada por padrão. Desativá-la oculta apenas o arco. Isso não afeta o indicador de progresso da janela principal, o indicador de atividade do disco nem a operação em andamento.

Na formatação, o anel funciona de outra forma:

- Depois de **Formatar**, **o anel aparece assim que a confirmação é exibida**. O disco ainda não está sendo apagado; o anel só indica que o Nigate espera a confirmação.
- Cancelar, dispensar o diálogo ou fechar a janela interrompe o anel.
- Se você confirmar, o anel continua até o fim da formatação do disco inteiro.

## Capítulo 5. Usar a lista de volumes

Quando você conecta uma unidade NTFS, o Nigate a examina e lista os volumes reconhecidos em **Dispositivos NTFS**. Cada cartão mostra o nome do volume, o identificador do disco ou da partição que o contém, o ponto de montagem, o espaço disponível e a capacidade total do volume. Selecione **Atualizar** para buscar dispositivos novamente. Os controles de ações em lote permitem montar volumes, restaurar o modo somente leitura, desmontar volumes ou ejetar os discos correspondentes, conforme as ações disponíveis.

### O que cada ação faz

- **Somente leitura**: você pode ler os arquivos, mas não pode alterá-los. A Inicialização Rápida ou a hibernação do Windows pode deixar o sistema de arquivos em um estado inseguro. Desligue o Windows por completo antes de reconectar a unidade ao Mac.
- **Montar para leitura e gravação**: selecione **Leitura e gravação** e autorize a operação como administrador. O Nigate desmonta o volume atual antes de montá-lo com o `ntfs-3g`. Antes de começar, feche os apps que estiverem usando o volume.
- **Restaurar somente leitura**: desfaz a montagem para leitura e gravação e solicita ao macOS que monte o volume em modo somente leitura. A escolha manual impede temporariamente que a montagem automática reverta essa alteração.
- **Desmontar**: desmonta o sistema de arquivos, mas mantém o dispositivo conectado. Atualize a lista de dispositivos para montá-lo novamente.
- **Ejetar**: solicita ao macOS que ejete o dispositivo. Aguarde a conclusão bem-sucedida da operação antes de desconectá-lo. Primeiro, feche os apps que estiverem usando a unidade.
- **Reparar**: faça um backup antes de começar, pois há risco de perda de dados. Com autorização de administrador, o Nigate desmonta o volume, interrompendo as leituras e gravações em andamento, e executa o `ntfsfix` para corrigir problemas básicos. Se o reparo for bem-sucedido, o volume sempre será montado no modo somente leitura. Para gravar, ative **Leitura e gravação** manualmente. Se o reparo falhar, anote o erro e evite repetir a operação em unidades com dados importantes.
- **Renomear**: digite um novo nome para o volume. O Nigate desmonta o dispositivo, atualiza o rótulo NTFS e o nome da partição e restaura o modo anterior, seja somente leitura ou leitura e gravação. O nome deve ter de 1 a 32 caracteres e não pode conter `\\ / : * ? " < > |`. Não transfira arquivos durante essa operação.

### Diferença entre desmontar e ejetar

| Ação | Montagem do sistema de arquivos | Conexão do dispositivo | Como usar novamente |
| --- | --- | --- | --- |
| Desmontar | Desfeita | O dispositivo continua conectado | Atualize a lista e monte o volume novamente |
| Ejetar | Desfeita ao ejetar o dispositivo | O sistema recebe uma solicitação para desconectar o dispositivo | Reconecte o dispositivo |

Desmontar uma unidade não é o mesmo que desconectá-la com segurança. Use **Ejetar** e aguarde a confirmação antes de desconectar a unidade.

### Formatação

A formatação apaga todas as partições e todos os dados do disco inteiro. Não é possível desfazer essa operação. O Nigate recria o disco inteiro com um mapa de partição GPT e um sistema de arquivos NTFS, em vez de apagar apenas o volume selecionado. Antes de começar, faça um backup e confira se a unidade selecionada e a capacidade indicada estão corretas.

Por segurança, a formatação só é permitida quando o macOS confirma que o destino é um disco físico externo inteiro e não é o disco de inicialização. Discos internos, virtuais ou sintetizados e imagens de disco não podem ser formatados. As informações sobre o dispositivo, a partição e o protocolo devem estar completas e ser coerentes entre si. Se alguma informação estiver ausente, for desconhecida ou entrar em conflito com outra, a formatação será bloqueada. Durante a formatação, não desconecte a unidade, não desligue o Mac nem force o encerramento do app.

### Montagem automática para leitura e gravação

Ao buscar dispositivos, o Nigate identifica os volumes NTFS que **já estão montados e em modo somente leitura** e os monta novamente para leitura e gravação. A janela do app não precisa estar aberta. Os dispositivos desmontados, os que já estão em modo de leitura e gravação e os que não foram reconhecidos ficam de fora. A montagem automática pode solicitar autorização de administrador.

Voltar ao modo somente leitura muda o modo de montagem sem reparar o volume. Após essa escolha manual ou um reparo manual bem-sucedido, o volume permanece no modo somente leitura durante a conexão atual até que você ative **Leitura e gravação** manualmente.

## Capítulo 6. Ajustes do app

Abertura no login, idioma, aparência e prevenção de repouso ficam aqui.

### Ajustes

Em **Geral**, escolha o idioma da interface e configure as opções **Abrir ao iniciar sessão** e **Aba ao iniciar**.

Em **Ajustes → Status e avisos**, você pode ativar ou desativar cada opção separadamente:

- **Avisos na Dynamic Island**: mostra o progresso das operações e mensagens temporárias na parte superior da janela principal.
- **Anel de progresso na barra de menus**: vem ativado por padrão. Ao desativá-lo, você oculta apenas o anel da barra de menus.
- **Status dinâmico na barra de menus**: o ícone muda de cor conforme o estado de montagem dos discos e pulsa suavemente durante a leitura, gravação ou exclusão de dados.

Em **Operações e segurança**, ative **Lembrar a senha até encerrar o app** para reutilizar a senha de administrador na montagem de volumes e em outras operações. A senha fica apenas na memória até você encerrar o app e não é salva nas Chaves. O botão **Esquecer a senha atual**, à direita de **Senha atual**, fica desativado quando não há senha na memória. Se você desativar a opção de lembrar a senha ou apagar a senha da memória, o Nigate voltará a solicitá-la na próxima vez que precisar de autorização.

Em **Operações e segurança**, a opção **Confirmar operações em lote** vem ativada por padrão. O Nigate só pede confirmação quando a operação envolve vários dispositivos. Vários volumes do mesmo dispositivo contam como um único dispositivo.

A seção **Avançado** fica recolhida por padrão. Clique em qualquer ponto da linha do título para expandir ou recolher a seção. A opção **Impedir repouso de forma inteligente** controla apenas o modo inteligente (ícone verde-azulado). Para selecionar **Nunca entrar em repouso** (ícone marrom), clique na xícara de café na barra de título.

O **Método de montagem** padrão é `ntfs-3g` (compatibilidade). O FSKit requer o macOS 15.4 ou posterior e a extensão do FSKit do Nigate instalada e ativada. Mesmo depois de ativá-la nos Ajustes do Sistema, você só poderá escolher o FSKit quando a extensão estiver pronta.

Fechar a janela não encerra o Nigate. Ele continua disponível na barra de menus. Use o ícone na barra de menus para reabrir a janela ou gerenciar dispositivos NTFS. As preferências de idioma e aparência são salvas automaticamente. Você também pode controlar a prevenção de repouso pela barra de título.

**Planos de fundo personalizados**: clique em {icon:cyber-eye} **Olho cibernético** na barra de ferramentas superior e escolha **Adicionar imagem ou vídeo** em **Configurações do plano de fundo**. O limite é de 10 MB por imagem e 200 MB por vídeo. Você pode ter até 11 planos de fundo personalizados no total, sem contar os incluídos no app. Se o conteúdo do arquivo for idêntico, o app não importará a imagem de novo, mesmo que você mude o nome do arquivo. Ao atingir o limite, use **Apagar plano de fundo** para remover primeiro um plano de fundo personalizado antigo.

Para apagar vários planos de fundo de uma só vez, clique em **Selecionar vários** na seção **Planos de fundo personalizados**. Marque as imagens ou os vídeos que deseja apagar ou clique em **Selecionar tudo**. Clique em **Apagar seleção** e confirme. Só as cópias salvas no app são apagadas. Os arquivos originais ficam intactos.

### Prevenção de repouso e proteção de estado

Clique na xícara de café na barra de título para alternar entre **Permitir repouso → Nunca entrar em repouso → Prevenção inteligente de repouso → Permitir repouso**. A prevenção inteligente de repouso é o modo padrão. A proteção de estado bloqueia esse controle.

- **Permitir repouso**: o Nigate não impede que o sistema entre em repouso.
- **Nunca entrar em repouso**: impede o repouso por inatividade o tempo todo, mesmo quando a unidade está ociosa. Use esse modo para tarefas demoradas.
- **Prevenção inteligente de repouso**: monitora apenas os discos montados. O Nigate impede o repouso enquanto detecta atividade nos discos e volta a permiti-lo cerca de 20 segundos após o fim da atividade. Se não houver discos montados, o Nigate não bloqueia o repouso continuamente.

A prevenção de repouso termina quando você encerra o app. Para ativar ou desativar a proteção de estado, mantenha o escudo da barra de título pressionado por 3 segundos. Esse recurso ajuda a evitar alterações acidentais, mas não protege os discos contra falhas ou perda de dados.

## Capítulo 7. Solução de problemas

### Por que meu volume está em modo somente leitura?

Por padrão, o macOS monta volumes NTFS em modo somente leitura. Na página Dependências, verifique se o MacFUSE e o `ntfs-3g` estão prontos para uso e selecione **Leitura e gravação**. Se você usou a Inicialização Rápida ou a hibernação do Windows, primeiro reconecte a unidade ao computador com Windows e desligue o sistema por completo.

### A montagem falha ou excede o tempo limite

Verifique novamente as dependências, feche os outros apps que estiverem usando a unidade e confirme se a operação foi autorizada por um administrador. Um desligamento incorreto do Windows também pode deixar o sistema de arquivos em um estado inconsistente. Se o tempo limite for excedido, atualize a lista de dispositivos antes de tentar novamente. Evite repetir a operação durante transferências de arquivos.

### Erro `Resource busy`

Feche as janelas do Finder e os apps que estiverem usando o volume e tente a operação original novamente. Se suspeitar de um problema no sistema de arquivos, faça um backup dos dados importantes antes de selecionar **Reparar** no cartão do dispositivo e autorizar a operação como administrador. Se o problema persistir, anote o erro e procure suporte em vez de executar comandos destrutivos no Terminal sem ter certeza do identificador do disco.

### `umount: Operation not permitted` mesmo com a senha correta

Esse erro não indica que a senha está incorreta. Para montar um volume em modo de leitura e gravação, é preciso desmontá-lo primeiro. Nas versões mais recentes do macOS, o Disk Arbitration costuma negar a execução de `sudo umount`. Nesse caso, o Nigate usa `diskutil unmount`. Se a operação continuar falhando:

1. Feche as janelas do Finder e os apps que estiverem usando o disco.
2. Em **Ajustes do Sistema → Privacidade e Segurança**, permita que o Nigate acesse **Volumes Removíveis**.
3. Se necessário, conceda também **Acesso Total ao Disco**. Em seguida, encerre o Nigate por completo e abra-o novamente.
4. Digite a senha de início de sessão do Mac, não a senha do iCloud nem um PIN separado da tela de bloqueio.

### Por que o volume está no modo somente leitura após o reparo?

Isso é normal após um reparo manual bem-sucedido. Para gravar, ative **Leitura e gravação** manualmente. Se não conseguir, considere as limitações da ferramenta. Os recursos do `ntfsfix` são limitados. Em alguns casos, ele só consegue reparar parte dos metadados. No Windows, use o `chkdsk` com privilégios de administrador para verificar a unidade. Se você não conseguir acessar dados importantes, pare de gravar na unidade e priorize a recuperação dos dados.

### O MacFUSE está desatualizado ou a extensão foi bloqueada após uma atualização do macOS

Na página Dependências, expanda a seção MacFUSE e siga as instruções de atualização. Aprove a extensão verificada em **Ajustes do Sistema → Privacidade e Segurança**. Os nomes das opções variam de acordo com a versão do macOS. Não deixe o Gatekeeper desativado. Se alguma etapa da documentação exigir uma alteração temporária nos ajustes de segurança, siga as orientações do aviso e restaure o ajuste logo em seguida. Se um Mac com chip da Apple ainda não conseguir carregar a extensão do kernel, consulte a seção **Desativar a SIP** acima.

### Onde está meu dispositivo após a desmontagem?

A desmontagem apenas desfaz a montagem do sistema de arquivos. O dispositivo continua conectado. Atualize a lista de dispositivos para montá-lo novamente. Use **Ejetar** antes de desconectá-lo.

Para obter mais ajuda, consulte a [central de solução de problemas](https://github.com/hoochanlon/Free-NTFS-for-Mac/issues/9). Ao relatar um problema, informe a versão do macOS, os detalhes do dispositivo, a operação realizada e a mensagem de erro completa. Nunca inclua senhas nem o conteúdo de arquivos pessoais.

## Especial: Cyberpunk 2027

### Mude o plano de fundo com o Olho cibernético

Na barra de ferramentas superior, clique em {icon:cyber-eye} **Olho cibernético** para abrir as **Configurações do plano de fundo**. Para aplicar este tema, vá até **Planos de fundo incluídos** e selecione a cena noturna destacada com uma borda azul na imagem abaixo. Se preferir usar uma imagem ou um vídeo seu como plano de fundo, clique em **Adicionar imagem ou vídeo**.

![Prévia do tema aplicado com o Olho cibernético](images/cyberpunk2027.jpg)

### Assim que eu entregar esse pedido

> [!CHAT-LEFT] David: Lucy, assim que eu entregar esse pedido, eu arrumo um apê pra gente no Country Garden.
> [!CHAT-RIGHT] Lucy: David, primeiro desliga o aceite automático de pedidos.
> [!CHAT-SYSTEM] Sistema: Você recebeu um novo pedido de entrega de comida. Atenda o pedido o quanto antes.

![Vista da rua](images/street2027.jpg)

### Além de Night City

Em Night City, David tem um Sandevistan. Na vida real, ele só tem uma moto elétrica e uma contagem regressiva que o faz correr como se a vida dele dependesse de cada entrega.

Em Night City, Lucy sonha em fugir da cidade. Na vida real, talvez ela só queira que o turno de hoje acabe um pouco mais cedo e que as pernas e os pés doloridos ainda aguentem a caminhada de volta até o quarto que ela aluga.

Que neste mundo David e Lucy possam ir juntos à Lua.

### O último monólogo

Nunca passou pela cabeça de David Martinez dominar Night City. Nem por um segundo. No começo, quando cerrou os dentes e deixou que enfiassem à força um Sandevistan na sua coluna, ele só queria terminar de pagar as mensalidades da escola e o aluguel. A mãe dele tinha se matado de trabalhar pra dar conta dessas despesas. Mais tarde, se ele arriscava a vida pegando um serviço de alto risco atrás do outro, era só pra juntar dinheiro suficiente pra dar a Lucy, a garota que ele amava, uma passagem pra Lua. Achava que, se corresse rápido o bastante, aguentasse o tranco e instalasse no corpo o equipamento mais caro, conseguiria escapar por esforço próprio daquela cidade que devorava as pessoas vivas.

Mas foi só no fim, quando Adam Smasher o esmagou no topo da Torre Arasaka, que ele entendeu: numa pista de corrida em que as próprias regras foram feitas para te obrigar a acelerar sem parar, tentar ganhar o jogo levando o corpo além do limite é, para uma pessoa comum, uma aposta em que ela está fadada a perder tudo.
