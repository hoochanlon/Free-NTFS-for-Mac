# Guia do Nigate

## Capítulo 1. Primeiros passos

Comece pelo que o Nigate faz e pelos riscos; depois confira se as dependências estão prontas.

### Sobre o Nigate e cuidados de segurança

O Nigate é um app nativo do macOS, desenvolvido com Swift e SwiftUI. Ele identifica partições NTFS por meio dos serviços de disco do macOS. Por padrão, o Nigate usa o `ntfs-3g` com o macFUSE para gravar nos volumes.

| Método de montagem | Sistema | Requisitos |
| --- | --- | --- |
| ntfs-3g (compatibilidade), padrão | macOS 14+ | macFUSE e `ntfs-3g`. O `fswatch` é opcional. |
| FSKit (experimental) | macOS 15.4+ | Na versão atual, a opção aparece em cinza e não pode ser selecionada. A assinatura do app não inclui a permissão exigida pelo FSKit. |

O FSKit muda apenas o método de montagem. O reparo e a formatação ainda podem exigir ferramentas externas.

> [!IMPORTANT]
> A montagem, o reparo e a formatação podem afetar os dados do disco. Antes de começar, faça um backup dos arquivos importantes. Durante as transferências, não desconecte a unidade nem force o encerramento do app. O `ntfsfix` corrige apenas alguns tipos de problema no NTFS e não substitui o `chkdsk` do Windows.

O app não desativa o Gatekeeper nem altera os ajustes globais de segurança. Antes de instalar o macFUSE ou uma extensão do sistema, verifique se o instalador vem de uma fonte confiável.

Com a opção **Por senha (padrão)**, o Nigate recebe sua senha de administrador e a encaminha ao macOS para verificação. Se você escolher **Pelo sistema**, o macOS verifica sua identidade diretamente e o Nigate não recebe a senha. Versões compiladas a partir do código-fonte ou com assinatura ad hoc não oferecem essa segunda opção.

### Primeiros passos e dependências

1. Em **Dependências do sistema**, selecione **Verificar dependências**. Para usar o método padrão, escolha **Instalar dependências com um clique** e siga as instruções do Terminal e do macOS para instalar os componentes que faltam, inclusive Xcode Command Line Tools e Homebrew, se necessário.
2. Após a instalação ou a aprovação da extensão do macFUSE, selecione **Verificar dependências** de novo. Confira se o `ntfs-3g` e o macFUSE estão prontos. Na versão atual, pule a etapa do FSKit no capítulo 2.
3. Conecte a unidade, selecione **Atualizar** em **Dispositivos NTFS** e confira o nome e o identificador do volume. Para gravar em um volume somente leitura, clique em **Leitura e gravação** e autorize a operação quando solicitado.

## Capítulo 2. Preparar o Mac

> [!IMPORTANT]
> As capturas de tela e a animação deste capítulo ilustram versões antigas. Não são instruções de instalação. Não copie os comandos nem os ajustes de segurança das imagens.

### Buscar atualizações

Há três maneiras de verificar se há uma nova versão do Nigate:

- **Barra de menus:** na parte superior da tela, escolha Nigate → Buscar atualizações.
- **Sobre:** clique em {sf:info.circle} no canto superior direito da janela principal e depois em “Buscar atualizações”.
- **Barra de título:** mantenha o **ícone do Nigate** pressionado no canto superior esquerdo da janela principal por cerca de 3,5 segundos. Quando o ícone começar a mudar de cor, continue pressionando até que a busca comece. Pressionar o nome do app ao lado não inicia a busca.

O Nigate avisa se você já estiver usando a versão mais recente. Se houver uma atualização, leia as notas da versão no painel de atualização e siga estas etapas:

1. Escolha GitHub para baixar diretamente ou GH-Proxy para usar um proxy de terceiros e clique em “Baixar atualização”. Se você trocar de fonte, o download recomeçará do zero. Você pode fechar o painel sem interromper o download. Clique no indicador de progresso na barra de título para reabri-lo.
2. O Nigate verifica o arquivo DMG da sua edição e o salva na pasta Downloads. A opção “Abrir DMG” apenas abre a imagem de disco, sem encerrar nem substituir o Nigate.
3. Aguarde o fim das transferências de arquivos e das operações de disco. Pressione `⌘Q` para encerrar o Nigate, faça uma cópia de segurança da versão anterior e arraste a nova versão da imagem de disco para a pasta Aplicativos.

Comparar a soma de verificação SHA-256 com a fornecida pelo GitHub não basta para confirmar a identidade de quem publicou o app. A verificação da assinatura da versão não equivale à autenticação da Apple. Consulte as [orientações da Apple para abrir apps com segurança](https://support.apple.com/pt-br/102445).

### Verificar a origem do download

Se a fonte não for confiável ou o macOS informar que o app está danificado, não o abra. Baixe outra cópia na página oficial de versões e verifique o arquivo. Se o aviso persistir, não force a abertura.

![](images/1.jpg)

### Autorizar apenas o Nigate

Se o único aviso for que o macOS não consegue verificar o desenvolvedor e você já tiver confirmado que o app é confiável, acesse **Ajustes do Sistema → Privacidade e Segurança** após tentar abri-lo. Se a opção **Abrir Mesmo Assim** aparecer, use-a só para o Nigate. Mantenha o Gatekeeper ativado.

![](images/2.jpg)

![](images/3.jpg)

![](images/4.jpg)

### Aprovar a extensão do macFUSE

Se o macOS bloquear a extensão durante a instalação do macFUSE, confira a origem do instalador e os dados do desenvolvedor. Só aprove a extensão conforme as orientações do sistema se os dados corresponderem à versão oficial. Salve seu trabalho antes de reiniciar o Mac, se necessário.

![](images/5.jpg)

![](images/6.jpg)

![](images/7.jpg)

#### Política de segurança da inicialização em um Mac com chip da Apple

**Segurança Reduzida não equivale a desativar a Proteção da Integridade do Sistema (SIP) e não faz parte da instalação padrão do Nigate.** Só avalie se é preciso mudar a política de segurança da inicialização se a sua versão do macFUSE exigir uma extensão do kernel. Consulte a documentação oficial da Apple e do macFUSE e mantenha a SIP ativada.

![](images/8.jpg)

![](images/9.gif)

![](images/10.jpg)

![](images/11.jpg)

![](images/12.jpg)

![](images/13.jpg)

![](images/14.jpg)

![](images/15.jpg)

![](images/16.jpg)

![](images/17.jpg)

### Ativar a extensão do FSKit do Nigate (somente em versões autorizadas)

Pule esta etapa na versão atual. Mesmo que você ative a extensão, o FSKit continuará indisponível.

Se a sua versão do Nigate foi assinada com a permissão do FSKit e você usa o macOS 15.4 ou posterior, acesse **Ajustes do Sistema → Geral → Itens de Início de Sessão e Extensões → Extensões do Sistema de Arquivos**. Ative **Nigate**, volte ao app e clique em **Verificar dependências**. Aguarde até que o status do FSKit mude para **Disponível** e só então escolha **Ajustes → Experimental → Método de montagem → FSKit**.

![](images/18.jpg)

## Capítulo 3. Entender o disco

**Como identificar o formato:** selecione o volume no Utilitário de Disco. O Nigate só lista volumes NTFS, por isso os volumes APFS e exFAT não aparecem. **Não formate o disco para que o Nigate o reconheça.**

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

### Qual é a diferença entre memória e armazenamento? <!-- toc: Memória e armazenamento -->

O espaço disponível no cartão do Nigate indica **quanto espaço ainda há no volume para salvar arquivos**, não quanta memória livre o Mac tem. Quando você abre uma foto, o app processa a imagem na memória. Se você salvar as alterações em um disco externo, fechar o app e ejetar o disco, poderá abrir a foto editada quando conectar o disco novamente.

<!-- carousel -->
![A memória RAM é uma área de trabalho temporária, enquanto o disco armazena arquivos a longo prazo](images/19.jpg)
![Comparação de velocidade, capacidade e durabilidade de discos rígidos (HDD), SSDs SATA, SSDs M.2 NVMe e unidades externas](images/20.jpg)
![Usos e taxas de transferência típicas dos discos WD Green, WD Blue, WD Black, WD Red e WD Purple](images/21.jpg)
![Guia de compra de SSDs: classificação das marcas e comparação dos tipos de memória flash NAND](images/22.jpg)

| Característica | Memória (RAM) | Armazenamento (SSD / HDD) |
| --- | --- | --- |
| **Função** | Armazena temporariamente os programas e dados em uso pela CPU | Guarda o sistema, os apps e os arquivos a longo prazo |
| **Sem energia** | Os dados na memória se perdem | Os dados gravados são preservados |
| **Velocidade de leitura e gravação** | O tempo de acesso costuma ser de nanossegundos | Um SSD NVMe pode atingir milhares de MB/s em leitura e gravação sequenciais. Um HDD costuma ser mais lento |
| **Capacidades comuns** | 16 GB, 32 GB | 512 GB, 1 TB, 2 TB ou mais |
| **O que influencia** | A fluidez ao usar vários apps ao mesmo tempo | A velocidade de inicialização e carregamento, quantos apps você pode instalar e quantos arquivos pode guardar |
| **Tipos comuns** | Módulos DDR4 ou DDR5 ou memória integrada à placa-mãe | SSD M.2 NVMe, SSD SATA, disco rígido mecânico |

### O que significam as cores dos discos rígidos? <!-- toc: Cores dos discos WD -->

A Western Digital (WD) usa cores para diferenciar suas linhas de produtos. Elas não têm relação com os indicadores de status do Nigate. **A etiqueta do disco indica para que ele foi projetado. Para saber se é possível gravar dados no volume agora, consulte o cartão do volume.**

| Linha | Foco | Rotação típica | Carga de trabalho | Usos comuns | Preço relativo |
| --- | --- | --- | --- | --- | --- |
| **WD Green (verde)** | Economia de energia | Cerca de 5.400 rpm | Uso leve e intermitente | Dados pouco acessados, downloads | Baixo |
| **WD Blue (azul)** | Uso doméstico geral | 5.400 ou 7.200 rpm | Leitura e gravação no dia a dia | Computadores de casa e do escritório | Baixo |
| **WD Red / Red Plus / Red Pro (vermelho)** | NAS | Aproximadamente 5.400 a 7.200 rpm | Operação contínua, otimizada para RAID | NAS com várias baias, como os da Synology e da QNAP | Médio a alto |
| **WD Black (preto)** | Alto desempenho | Geralmente 7.200 rpm | Leitura e gravação frequentes de arquivos grandes | Jogos, edição de vídeo, estações de trabalho | Alto |

O disco roxo (WD Purple), mostrado na terceira imagem do carrossel acima, foi projetado para gravação contínua, como a de vídeos de câmeras de segurança. As velocidades e os preços apresentados servem apenas como referência. A rotação e o prazo de garantia variam conforme o modelo. **Não dá para saber quanto tempo um disco vai durar só pela cor.**

## Capítulo 4. Interface e status

A barra de título, a barra de menus e os cartões de volume usam os mesmos ícones e cores.

### Olho cibernético

Na barra de ferramentas superior, clique em {icon:cyber-eye} **Olho cibernético** para abrir as **Configurações do plano de fundo**. Para aplicar este tema, vá até **Planos de fundo incluídos** e selecione a cena noturna destacada com uma borda azul na imagem abaixo. Se preferir usar uma imagem ou um vídeo seu como plano de fundo, clique em **Adicionar imagem ou vídeo**.

![](images/cyber-eye.jpg)
<figcaption>As imagens de fundo das primeiras versões vieram de um vídeo de [{icon:bilibili} @保安队长叶大宝 ↗](https://www.bilibili.com/video/BV1pSkmzYE1e) e dos comentários do vídeo.</figcaption>

### Guia de ícones

**Navegação**

<!-- icon-grid -->
- {sf:puzzlepiece.extension} Dependências
- {sf:externaldrive} Dispositivos NTFS
- {sf:questionmark.circle} Ajuda
- {sf:gearshape} Ajustes

**Barra de título**

<!-- icon-grid -->
- {sf:cup.and.saucer.fill} Prevenção de repouso
- {sf:lock.shield} Proteção de estado
- {sf:power} Encerrar
- {sf:heart.fill} Apoio
- {icon:cyber-eye} Olho cibernético
- {sf:info.circle} Sobre
- {sf:sun.max.fill} Aparência clara
- {sf:moon.fill} Aparência escura

Clique na xícara para alternar entre os modos de prevenção de repouso. Para ativar ou desativar a proteção de estado, pressione e segure o escudo ou deslize-o.

**Indicador de estado**: o ponto pequeno ao lado do título.

<!-- status-legend -->
- {sf:circle.fill:green} Verde: todos os volumes montados em leitura e gravação
- {sf:circle.fill:orange} Laranja: todos os volumes montados em somente leitura
- {sf:circle.fill:gray} Cinza: nada montado (nenhum volume NTFS reconhecido ou todos desmontados)
- {sf:circle.fill:red} Vermelho: falta uma dependência essencial (somente barra de título; o ícone da barra de menus não fica vermelho por isso)

Vários estados aparecem em segmentos de largura igual, da esquerda para a direita: verde, laranja e depois cinza, independentemente da quantidade de volumes. A coloração do ícone da barra de menus está na próxima seção.

**Ações do dispositivo**

<!-- icon-grid -->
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
- Cancelar, dispensar o diálogo ou fechar a janela interrompe o anel. Se os avisos da Dynamic Island e os de cancelamento estiverem ativados, o nome da operação cancelada aparecerá por alguns instantes. O aviso só indica que você cancelou a confirmação. Ele não desfaz ações já executadas.
- Se você confirmar, o anel continua até o fim da formatação do disco inteiro.

## Capítulo 5. Usar a lista de volumes

Quando você conecta uma unidade NTFS, o Nigate a examina e lista os volumes reconhecidos em **Dispositivos NTFS**. Cada cartão mostra o nome do volume, o identificador do disco ou da partição que o contém, o ponto de montagem, o espaço disponível e a capacidade total do volume. Selecione **Atualizar** para buscar dispositivos novamente. Os controles de ações em lote permitem montar volumes, restaurar o modo somente leitura, desmontar volumes ou ejetar os discos correspondentes, conforme as ações disponíveis.

**Grupos de volumes:** quando o grupo está recolhido, o número de volumes, a capacidade e o espaço usado incluem apenas os volumes NTFS do disco. Expandir ou recolher o grupo não muda o alcance das ações. **Ejetar todos desconecta todos os volumes de cada disco afetado, inclusive os que não são NTFS.** Salve os arquivos e aguarde o fim das transferências.

### O que cada ação faz

- **Somente leitura**: você pode ler os arquivos, mas não pode alterá-los. A Inicialização Rápida ou a hibernação do Windows pode deixar o sistema de arquivos em um estado inseguro. Desligue o Windows por completo antes de reconectar a unidade ao Mac.
- **Leitura e gravação**: feche os apps que estiverem usando o volume, selecione **Leitura e gravação** e autorize a operação quando solicitado. O Nigate monta o volume de novo com o método escolhido. Se a montagem com o FSKit falhar, o Nigate não muda automaticamente para o `ntfs-3g`.
- **Voltar ao modo somente leitura**: o Nigate remonta o volume em modo somente leitura de acordo com o método escolhido. Isso não repara o volume nem desfaz as gravações anteriores.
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

Com essa opção ativada, o Nigate verifica os volumes NTFS mesmo com a janela fechada. A montagem automática pode exigir autorização de administrador.

| Estado do volume NTFS | O que o Nigate faz |
| --- | --- |
| Montado em modo somente leitura | Tenta montá-lo de novo para leitura e gravação. |
| Já permite gravação ou não está montado | Ignora o volume. |
| Você selecionou **Voltar ao modo somente leitura** ou o reparo manual foi bem-sucedido | Mantém o volume em modo somente leitura durante a conexão atual até você selecionar **Leitura e gravação**. |

## Capítulo 6. Ajustes do app

Abertura no login, idioma, aparência e prevenção de repouso ficam aqui.

### Ajustes

Em **Geral**, escolha o idioma da interface e configure as opções **Abrir ao iniciar sessão** e **Aba ao iniciar**.

Em **Ajustes → Status e avisos**, você pode ativar ou desativar cada opção separadamente:

- **Avisos na Dynamic Island**: no alto da janela principal, você vê quantos itens do lote já foram processados em relação ao total e um resumo das tarefas simultâneas. Os avisos de falha têm prioridade e indicam os nomes dos volumes afetados. Os avisos de sucesso em sequência são agrupados.
- **Mostrar cancelamentos na Dynamic Island**: vem desativado por padrão. Quando esta opção e **Avisos na Dynamic Island** estão ativados, o nome da operação cancelada aparece por alguns instantes.
- **Anel de progresso na barra de menus**: vem ativado por padrão. Ao desativá-lo, você oculta apenas o anel da barra de menus.
- **Status dinâmico na barra de menus**: o ícone muda de cor conforme o estado de montagem dos discos e pulsa suavemente durante a leitura, gravação ou exclusão de dados.

Em **Ajustes → Operações e segurança**, escolha como o Nigate deve guardar sua senha de administrador:

- **Lembrar a senha nesta sessão** (padrão): o Nigate mantém a senha criptografada apenas na memória e a apaga quando você encerra o app. Fechar a janela não encerra o Nigate.
- **Lembrar a senha permanentemente**: o Nigate só salva a senha nas Chaves do macOS se você escolher essa opção explicitamente. O macOS pode pedir autorização.

Na janela de senha, você também pode marcar **Lembrar a senha** e escolher como salvá-la. Se desmarcar a caixa, o Nigate usará a senha apenas na operação atual, sem salvá-la no cache nem nas Chaves.

Em ambos os casos, bloquear a tela não apaga a senha. Para apagá-la a qualquer momento, clique em **Esquecer a senha atual**. Com `--fresh`, não é possível salvar a senha permanentemente.

A autorização pelo sistema exige uma instalação protegida na pasta Aplicativos, com assinatura de um certificado Developer ID válido, driver dedicado e serviço auxiliar. Instale e gerencie o **Serviço auxiliar de autorização** em **Ajustes → Experimental**. Após a aprovação no macOS, acesse **Método de autorização** na mesma seção e selecione novamente **Pelo sistema**. A mudança apaga a senha memorizada.

Esse método só funciona com partições NTFS externas com identificador verificável. Com o `ntfs-3g`, você só pode montá-las para leitura e gravação, desmontá-las ou restaurar o modo somente leitura. O Nigate não muda automaticamente para a autorização por senha.

Se você ativar **Manter a autorização nesta sessão**, a autorização expirará quando você encerrar o Nigate por completo ou perder a conexão com o serviço auxiliar. Você pode clicar em **Revogar autorização** a qualquer momento. O macOS ainda pode pedir que você confirme sua identidade novamente.

Em **Operações e segurança**, a opção **Confirmar operações em lote** vem ativada por padrão. O Nigate só pede confirmação quando a operação envolve vários dispositivos. Vários volumes do mesmo dispositivo contam como um único dispositivo.

Em **Operações e segurança → Modo de repouso**, escolha **Permitir repouso**, **Impedir repouso de forma inteligente** ou **Nunca entrar em repouso**. O Nigate lembra sua escolha.

A **Proteção de estado** impede que você altere o modo de repouso nos ajustes, na barra de título e na barra de menus. Por padrão, a proteção dura até você encerrar o Nigate. Para ativá-la sempre que abrir o app, ative **Restaurar a proteção ao abrir o Nigate** logo abaixo.

Se você desativar apenas essa opção, a proteção continuará ativa na sessão atual. Se desativar a **Proteção de estado** ou desbloquear o modo pelo escudo na barra de título da janela principal ou no painel da barra de menus, a restauração automática também será desativada.

O **Método de montagem** padrão é o `ntfs-3g` (compatibilidade) com o macFUSE. Na versão atual, o FSKit (indisponível) aparece em cinza e não pode ser selecionado. Você só pode escolhê-lo se a assinatura do app incluir a permissão do FSKit e a extensão estiver pronta (capítulo 2).

**Ferramenta de linha de comando: iniciador integrado `nigate`**

Ao executar o Nigate a partir do código-fonte, use `swift run nigate --help` na raiz do projeto para ver os comandos disponíveis. Não é preciso criar um link global. `-i` e `-u` alteram dependências compartilhadas do sistema. As opções `--uninstall-cli` e `--uninstall` da tabela exigem que o app esteja instalado.

**Prévia de alertas** (somente em compilações de depuração do SwiftPM): execute `swift run nigate --preview-alerts` sem outras opções para simular os avisos da janela principal, da barra de menus e da Dynamic Island.

Execute os comandos no Terminal. O comando `nigate` não monta volumes.

| Comando | Resultado |
| --- | --- |
| `nigate` | Abre a janela principal. |
| `nigate -d` ou `nigate --devices` | Abre **Dispositivos NTFS**. |
| `nigate -s` ou `nigate --settings` | Abre **Ajustes**. |
| `nigate -i` ou `nigate --install-deps` | Instala as dependências de leitura e gravação em NTFS no terminal atual. |
| `nigate -u` ou `nigate --uninstall-deps` | Remove `ntfs-3g`, macFUSE e `fswatch`. Mantém o Homebrew e as ferramentas de linha de comando do Xcode. |
| `nigate --uninstall-cli` | Remove apenas o link simbólico `/usr/local/bin/nigate` se ele apontar para esta edição. Mantém o app, os ajustes e as dependências. |
| `nigate --uninstall` | Primeiro, encerre o Nigate por completo na barra de menus. Após a confirmação no Terminal, o comando move o app vinculado do local padrão para o Lixo e remove o link do comando. |
| `nigate -h` ou `nigate --help` | Mostra como usar o comando no Terminal. |
| `nigate -v` ou `nigate --version` | Mostra a versão. |

Esses comandos funcionam nas edições Full e Lite. Os locais de instalação padrão são `/Applications/Nigate.app` (Full) e `/Applications/Nigate-Lite.app` (Lite).

Se a outra edição continuar instalada, `nigate --uninstall` mantém os dados compartilhados e as dependências. Ao remover a última cópia, o comando apaga os ajustes do Nigate, os planos de fundo personalizados, os caches e o item de início de sessão do usuário atual. O Terminal pergunta separadamente se você quer remover `ntfs-3g`, macFUSE e `fswatch`. Pressione Return para mantê-los.

Ejete todos os volumes FUSE antes de remover dependências. Execute `nigate -u` sem `sudo`. A opção `--uninstall` mantém o Homebrew e as ferramentas de linha de comando do Xcode instaladas separadamente. Para removê-los, execute `nigate -u` antes de desinstalar o app, com `--with-homebrew` para o Homebrew ou `--with-clt` para as ferramentas. Você pode combinar as opções: `nigate -u --with-homebrew --with-clt`. Para cada item, digite `y` para confirmar ou pressione Return para mantê-lo.

**Atenção:** remover o Homebrew também apaga os demais pacotes instalados por ele. Remover as ferramentas de linha de comando do Xcode pode afetar o Homebrew, o Git e a compilação, mas não remove o Xcode.

`nigate -i` usa o instalador do app para instalar as ferramentas de linha de comando do Xcode, o Homebrew, o macFUSE e o `ntfs-3g` conforme necessário. Também tenta instalar o utilitário opcional `fswatch`. Execute o comando sem `sudo`, siga as instruções do sistema e verifique as dependências novamente no Nigate.

Na primeira vez que você abre o app no local padrão, o Nigate tenta criar um link simbólico em `/usr/local/bin/nigate` se o iniciador for executável e o caminho estiver livre. Abrir o app a partir de uma imagem de disco não conta como primeira tentativa. Se a instalação da ferramenta de linha de comando exigir autorização de administrador, o macOS a solicita separadamente. O Nigate não recebe sua senha nessa instalação.

Em **Ajustes** → **Operações e segurança** → **Ferramenta de linha de comando**, escolha **Instalar**. Se a ferramenta já estiver instalada, você também pode desinstalá-la ali. Arrastar o app para fora do local padrão deixa um link quebrado. Depois de reinstalar o Nigate, você pode corrigir nessa mesma tela um link quebrado deixado pela outra edição. O Nigate não sobrescreve outros comandos.

Se houver um alias antigo, escolha **Instalar e reparar** ou **Reparar alias**. O reparo transforma em comentário a linha de `~/.zshrc` com o alias antigo que aponta para `nigate.shortcut`. Depois, feche e reabra o Terminal.

Fechar a janela não encerra o Nigate. Ele continua disponível na barra de menus. Use o ícone na barra de menus para reabrir a janela ou gerenciar dispositivos NTFS. As preferências de idioma e aparência são salvas automaticamente. Você também pode controlar a prevenção de repouso pela barra de título.

**Planos de fundo personalizados**: clique em {icon:cyber-eye} **Olho cibernético** na barra de ferramentas superior e escolha **Adicionar imagem ou vídeo** em **Configurações do plano de fundo**. O limite é de 10 MB por imagem e 200 MB por vídeo. Você pode ter até 11 planos de fundo personalizados no total, sem contar os incluídos no app. Se o conteúdo do arquivo for idêntico, o app não importará a imagem de novo, mesmo que você mude o nome do arquivo. Ao atingir o limite, use **Apagar plano de fundo** para remover primeiro um plano de fundo personalizado antigo.

Para apagar vários planos de fundo de uma só vez, clique em **Selecionar vários** na seção **Planos de fundo personalizados**. Marque as imagens ou os vídeos que deseja apagar ou clique em **Selecionar tudo**. Clique em **Apagar seleção** e confirme. Só as cópias salvas no app são apagadas. Os arquivos originais ficam intactos.

### Prevenção de repouso e proteção de estado

Clique na xícara de café na barra de título para alternar entre **Permitir repouso → Nunca entrar em repouso → Prevenção inteligente de repouso → Permitir repouso**. A prevenção inteligente de repouso é o modo padrão. A proteção de estado bloqueia esse controle.

- **Permitir repouso**: o Nigate não impede que o sistema entre em repouso.
- **Nunca entrar em repouso**: impede o repouso por inatividade o tempo todo, mesmo quando a unidade está ociosa. Use esse modo para tarefas demoradas.
- **Prevenção inteligente de repouso**: monitora apenas os volumes NTFS montados. O Nigate impede o repouso enquanto detecta atividade nesses volumes e volta a permiti-lo cerca de 20 segundos após o fim da atividade. Se não houver volumes NTFS montados, o Nigate não bloqueia o repouso.

A prevenção de repouso termina quando você encerra o app. Por padrão, a proteção de estado usa a opção “Deslizar”. Na barra de título da janela principal ou no painel da barra de menus, arraste o escudo para a direita para bloquear o modo de repouso ou para a esquerda para desbloqueá-lo. Se preferir, selecione “Segurar por 3 s” em Ajustes → Status e avisos. Esse recurso ajuda a evitar alterações acidentais, mas não protege os discos contra falhas ou perda de dados.

## Capítulo 7. Solução de problemas

### Por que meu volume não aparece?

Confira o formato no Utilitário de Disco. O Nigate só cria cartões para volumes NTFS reconhecidos, não para APFS ou exFAT. Se for NTFS, clique em **Atualizar** e expanda o grupo do disco.

### Por que meu volume está em modo somente leitura?

Por padrão, o macOS monta volumes NTFS em modo somente leitura. Confira se o método de montagem escolhido está pronto e selecione **Leitura e gravação**. Se você usou a Inicialização Rápida ou a hibernação do Windows, desligue o Windows por completo antes de reconectar a unidade ao Mac.

### A montagem falha ou excede o tempo limite

Aguarde o fim das transferências, clique em **Atualizar** e depois em **Verificar dependências**. Feche os apps que estiverem usando o volume e confira se há autorizações pendentes. Se o FSKit não estiver disponível, veja se o macFUSE e o `ntfs-3g` estão prontos e escolha manualmente **Ajustes → Experimental → Método de montagem → ntfs-3g (compatibilidade)**.

### Por que não consigo escolher o FSKit?

A assinatura da versão atual do Nigate não inclui a permissão exigida pelo FSKit. Por isso, a opção continua em cinza mesmo que você ative a extensão. Você não precisa pagar por uma conta de desenvolvedor da Apple. Use o método padrão, `ntfs-3g` com macFUSE.

#### FSKit para desenvolvedores

O autor tem um orçamento limitado e, por enquanto, não consegue pagar a anuidade do Apple Developer Program. [Discussão sobre assinatura de código para o FSKit (xntfs #8)](https://github.com/HuanchuanTech/xntfs/issues/8#issuecomment-6810632539)

Por padrão, o script de compilação não inclui a extensão do FSKit no pacote do app. Para incluí-la, você precisa participar do Apple Developer Program e assinar o app e a extensão com seu certificado Developer ID. Uma assinatura ad hoc não é suficiente. Instale um perfil de provisionamento para a extensão que inclua a autorização para o módulo do FSKit (`com.apple.developer.fskit.fsmodule`).

No Terminal, exporte as seguintes variáveis de ambiente:

- `DEVELOPER_ID_APPLICATION`: nome da sua identidade de assinatura “Developer ID Application”
- `DEVELOPMENT_TEAM`: ID da sua equipe de desenvolvimento da Apple
- `FSKIT_PROVISIONING_PROFILE_SPECIFIER`: nome do perfil instalado para a extensão

Na raiz do repositório, execute o seguinte comando:

```sh
FSKIT_RESTRICTED_ENTITLEMENTS=1 macos/Scripts/build.sh
```

Copie o app `Nigate.app` que você acabou de compilar para `/Applications`. Confira se a extensão está em `Contents/Extensions` dentro do pacote do app. Para verificar se o macOS registrou a extensão, execute:

```sh
pluginkit -m -v -p com.apple.fskit.fsmodule | grep -i nigate
```

Mesmo que o comando não retorne nenhum resultado, a extensão pode estar no pacote. O registro, por si só, não garante que ela esteja pronta para uso. Confira o status do FSKit no Nigate:

- **Extensão não detectada**: confirme se o Mac usa o macOS 15.4 ou posterior e se a extensão instalada foi assinada corretamente.
- **Ainda não ativado**: ative o Nigate nos Ajustes do Sistema (capítulo 2).
- **Temporariamente indisponível**: clique de novo em **Verificar dependências**. Só escolha o FSKit quando o status mudar para **Disponível**.

### Erro `Resource busy` ou `umount: Operation not permitted`

Feche as janelas do Finder e os apps que estiverem usando o volume. Se o macOS negar acesso, confira em **Privacidade e Segurança** as permissões solicitadas pelo Nigate e conceda apenas as necessárias para a operação. Se o problema persistir, anote o erro e procure suporte. Não execute comandos destrutivos.

### Por que o volume está no modo somente leitura após o reparo?

Isso é normal após um reparo manual bem-sucedido. Para gravar, selecione **Leitura e gravação**. O `ntfsfix` só corrige alguns problemas. Se necessário, verifique a unidade com o `chkdsk` no Windows. Se não conseguir acessar dados importantes, pare de gravar na unidade e priorize a recuperação dos dados.

### Por que o macFUSE está indisponível se o Homebrew indica que está instalado?

O registro de instalação do Homebrew não garante que as bibliotecas do macFUSE estejam completas. Atualize ou reinstale uma versão compatível da fonte oficial, confira a aprovação da extensão (capítulo 2) e clique em **Verificar dependências**.

### Onde está meu dispositivo após a desmontagem?

A desmontagem apenas desfaz a montagem do sistema de arquivos. O dispositivo continua conectado. Atualize a lista de dispositivos para montá-lo novamente. Use **Ejetar** antes de desconectá-lo.

### Fechar a janela encerra o Nigate?

Não. O Nigate continua na barra de menus. Aguarde o fim das operações de disco e selecione **Encerrar** nesse menu.

### Por que `nigate` ainda abre um atalho antigo?

Um alias antigo pode ter prioridade sobre o iniciador. Confira **Ferramenta de linha de comando** (capítulo 6), repare o alias e reabra o Terminal.

Para obter mais ajuda, consulte a [central de solução de problemas](https://github.com/hoochanlon/Free-NTFS-for-Mac/issues). Ao relatar um problema, informe a versão do macOS, os detalhes do dispositivo, a operação realizada e a mensagem de erro completa. Nunca inclua senhas nem o conteúdo de arquivos pessoais.
