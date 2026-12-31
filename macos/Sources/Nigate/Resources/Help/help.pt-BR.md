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

- {sf:puzzlepiece.extension} Dependências　·　{sf:externaldrive} Dispositivos NTFS
- {sf:questionmark.circle} Ajuda　·　{sf:gearshape} Ajustes

**Barra de título**

- {sf:cup.and.saucer.fill} Modos de prevenção de repouso
- {sf:lock.shield} Proteção de estado (pressione e segure ou deslize)
- {sf:power} Encerrar　·　{sf:heart.fill} Apoio
- {icon:cyber-eye} Olho cibernético　·　{sf:info.circle} Sobre
- {sf:sun.max.fill} Aparência clara　·　{sf:moon.fill} Aparência escura

**Indicador de estado**: o ponto pequeno ao lado do título.

- {sf:circle.fill:green} Verde: todos os volumes montados em leitura e gravação
- {sf:circle.fill:orange} Laranja: todos os volumes montados em somente leitura
- {sf:circle.fill:gray} Cinza: nada montado (nenhum volume NTFS reconhecido ou todos desmontados)
- {sf:circle.fill:red} Vermelho: falta uma dependência essencial (somente barra de título; o ícone da barra de menus não fica vermelho por isso)

Vários estados aparecem em segmentos de largura igual, da esquerda para a direita: verde, laranja e depois cinza, independentemente da quantidade de volumes. A coloração do ícone da barra de menus está na próxima seção.

**Ações do dispositivo**

- {sf:arrow.clockwise} Atualizar　·　{sf:externaldrive} Montar
- {sf:pencil} Leitura e gravação　·　{sf:eye} Restaurar somente leitura
- {sf:eject} Desmontar volume　·　{sf:externaldrive.badge.xmark} Ejetar o dispositivo inteiro
- {sf:wrench.and.screwdriver} Reparar　·　{sf:character.cursor.ibeam} Renomear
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

## Especial: Cyberpunk 2027

> [!ADVISORY]
> Antes de ler
>
> ![16+](cyberpunk2027/ratings/rating-16-plus.svg)
> ![Violência](cyberpunk2027/ratings/rating-violence.svg)
> ![Sangue](cyberpunk2027/ratings/rating-blood.svg)
> ![Insinuações sexuais](cyberpunk2027/ratings/rating-sexual-themes.svg)
> ![Linguagem vulgar](cyberpunk2027/ratings/rating-bad-language.svg)
> ![Sofrimento psicológico](cyberpunk2027/ratings/rating-distress.svg)
> ![Abuso de substâncias](cyberpunk2027/ratings/rating-substances.svg)
> ![Luzes piscando rapidamente](cyberpunk2027/ratings/rating-flashing-lights.svg)
>
> Este especial inclui cenas de violência e sangue, descrições de mortes, insinuações sexuais e linguagem vulgar. Também aborda crises emocionais e o abuso de substâncias que causam dependência, além de fazer alusões ao suicídio. Esse conteúdo pode causar desconforto.
>
> Alerta de fotossensibilidade
> Algumas cenas contêm luzes piscando rapidamente. Se você tem sensibilidade a estímulos luminosos, tenha cuidado ao assistir a essas cenas.
>
> Leitura recomendada a partir dos 16 anos.

### Prólogo: bem-vindo à Cidade dos Sonhos

#### Rádio Night City (ニガテ) <!-- toc: Rádio Night City -->

> [!RADIO]
> “Bom dia, Night City!
>
> Saiu o resultado do sorteio de ontem da ‘Loteria da Morte por Excesso de Trabalho’. Foram trinta ganhadores, nem um a mais, nem um a menos! Graças a essa sentença de morte chamada ‘Garantia de Entrega no Prazo’, só nos cruzamentos foram dez entregadores pro saco. E ainda teve cliente que deu nota baixa! Pelo jeito, vai rolar desconto no pagamento de todo mundo. O pessoal do atendimento do aplicativo não vai engolir essa, né?
>
> Mais um caso de ‘queda livre’ num colégio de elite. A polícia já isolou a área em frente ao prédio. Qual dos nossos craques em resolver simulados aprontou essa desta vez? Enquanto isso, no pronto-socorro do hospital ali perto, a equipe ainda luta pra salvar os escravos do trampo que desabaram sob o peso das horas extras e das metas de desempenho.
>
> E as vilas que a cidade engoliu? Pois é, nas vilas continua tudo na mesma.
>
> Aqui quem fala é seu velho parceiro, andarilho da cidade, catador do metrô, fora da lei e mercenário: João da Silva. Bora começar juntos mais um dia na Cidade dos Sonhos!”
<figcaption>Origem do sinal: [{icon:bilibili} 小资历频道 · Bilibili ↗](https://www.bilibili.com/video/BV1JkCez9EVN/)<br>O texto da transmissão vem do vídeo original. Só o trecho em que o locutor se apresenta foi alterado.</figcaption>
<figcaption>Assista também: [{icon:youtube-1} Onde fica a margem? · YouTube ↗](https://www.youtube.com/watch?v=AT5wV8r65mk)</figcaption>

#### SAMURAI: a máscara de Hannya e a revolta das ruas <!-- toc: SAMURAI -->

<!-- flashback-carousel -->
<img src="cyberpunk2027/figures/samurai/emblem.jpg" alt="Uma máscara de demônio ruge entre as chamas: o totem do rock de Night City arde para sempre" />
<img src="cyberpunk2027/figures/samurai/cigarette.jpg" alt="A alma do rock nas sombras: a ponta de um cigarro se acende. O microfone espera em silêncio o grito prestes a explodir." />
<img src="cyberpunk2027/figures/samurai/stage.jpg" alt="Um salto sobre o palco: entre os holofotes e um mar de gente, uma silhueta incendeia o coração selvagem de Night City." />
<img src="cyberpunk2027/figures/samurai/embrace.jpg" alt="Um abraço sob as luzes de neon: ternura em tons frios, breve mas verdadeira nesta cidade cruel." />
<img src="cyberpunk2027/figures/samurai/hands.jpg" alt="Mãos entrelaçadas: os dedos se fecham firmes em torno dos pulsos. O azul-turquesa se mistura ao rosa e ao violeta. Entre gemidos baixos e a respiração ofegante, o desejo se acende." />
<figcaption>1: logo da banda SAMURAI (Cyberpunk 2077) · 2–5: Cyberpunk: Night City Stories</figcaption>

**O símbolo da resistência dos rockerboys.** SAMURAI era a banda de chrome rock de Johnny Silverhand. A música era a arma deles contra megacorporações como a Arasaka e a Militech, que exploravam as pessoas e roubavam sua humanidade. Aquela máscara representava o que as corporações mais temiam: ver o pessoal lá de baixo se levantar contra o sistema.

**Carne e metal, metade demônio, metade cromo.** De tanto cortar e remodelar o corpo para instalar implantes, fica difícil saber onde termina o ser humano e começa a máquina. É assim que vive gente comum em Night City. Nem o seu corpo é mais só seu.

**A ironia de vender rebeldia.** Décadas depois do fim da banda, aquele símbolo antes tão radical estampa jaquetas e todo tipo de produto fabricado em série. É um tema clássico do cyberpunk: o capitalismo engole até o espírito de rebeldia e vende de volta pra você.

**O símbolo da resistência acaba virando etiqueta de grife.** Mas o espírito de quem vive à margem não pertence à elite nem às corporações. Pertence às ruas, aos catadores e aos mercenários que vivem fora da lei. Eles não se deixam domesticar pelas megacorporações. Preferem ser demônios a ser samurais obedientes.

#### Restos de dados na Blackwall

No admirável mundo novo de 1984, nós vigiamos uma fazenda em plena revolução dos bichos. E, como neuromantes, não podemos deixar de perguntar: androides sonham com ovelhas elétricas?[^blackwall-books]

[^blackwall-books]: 1984 George Orwell

    A revolução dos bichos George Orwell

    Admirável mundo novo Aldous Huxley

    Nós Ievguêni Zamiátin

    Neuromancer William Gibson

    Androides sonham com ovelhas elétricas? Philip K. Dick

> [!BLACKWALL]
> Não existe mundo cyberpunk sem opressão. A essência do punk é a revolta. E Shenzhen resolveu se comparar à Night City de 2077? Porra, caiu como uma luva.
>
> Aposto que quem bolou essa comparação só queria usar alguma coisa que a molecada curtisse. Não fazia a menor ideia do que Night City representa. Exploração. Espremer as pessoas até a última gota. Quem tá lá em cima nada em dinheiro, quem tá lá embaixo mal consegue sobreviver.
>
> Olha a diferença. O pessoal de Shenzhen “de verdade” olha de cima pra baixo pra quem mora além dos antigos limites da zona econômica especial. Estuda em escolas de elite e manda quase todos os filhos pra estudar no exterior. E a turma de baixo, que comprou o sonho que Night City vendia e veio pra cá achando que ia achar ouro em cada esquina?
>
> A maioria acaba numa gangue de rua ou vendendo coisa na calçada. Os que se destacam talvez consigam um emprego de escritório numa corporação. É aí que vai dar o sonho do ouro em cada esquina de Night City: numa gangue, numa barraquinha de camelô ou, na melhor das hipóteses, numa mesa de escritório. Você dá tudo de si, arrebenta o corpo de tanto trabalhar (aí entram os implantes), gasta a vida inteira nisso e, com sorte, mal consegue comprar um cubículo pra morar aqui.
>
> Os de cima tão cagando pros de baixo. Então também tão cagando pro que vocês jogam ou curtem. Não têm o menor interesse em saber que porra é esse tal de 2077 que vocês tanto adoram. Mas precisam bancar os caras acessíveis, fingir que são gente como a gente. Aí pegam uma coisa qualquer que não passaram nem dez minutos tentando entender.
>
> E logo o 2077, que encaixa direitinho. Queriam alguma coisa que servisse pra enganar os de baixo, pegaram a primeira que apareceu. Nunca imaginaram que fosse cair tão bem. Tão bem que a máscara caiu junto.
<figcaption>Trecho da resposta de [@xiao-meng-yao-8 ↗](https://www.zhihu.com/people/xiao-meng-yao-8) a [esta pergunta no {icon:zhihu} Zhihu ↗](https://www.zhihu.com/question/1987904024989685624).<br>A Blackwall apagou a publicação original. O texto acima é o que deu pra reconstituir com os fragmentos que sobraram.</figcaption>

#### David e Lucy na vida real

Em Night City, David tem um Sandevistan. Na vida real, ele só tem uma moto elétrica e uma contagem regressiva que o faz correr como se a vida dele dependesse de cada entrega.

Em Night City, Lucy sonha em fugir da cidade. Na vida real, talvez ela só queira que o turno de hoje acabe um pouco mais cedo e que as pernas e os pés doloridos ainda aguentem a caminhada de volta até o quarto que ela aluga.

Que neste mundo David e Lucy possam ir juntos à Lua.

<!-- image-row -->
![Um entregador de capacete amarelo e uma jovem de avental sentados juntos na calçada](cyberpunk2027/figures/street-reality/rider-and-girl.jpg)
![Close animado de um entregador de jaqueta amarela e preta](cyberpunk2027/figures/street-reality/rider-closeup.gif)
![Duas pessoas sentadas bem juntas de frente para as luzes da outra margem do rio](cyberpunk2027/figures/street-reality/riverside.jpg)
<figcaption>À esquerda: o Sr. Sempre Atrasado e a Srta. Só Mais Cinco Minutinhos.<br>Ao centro: o campeão das entregas faz cosplay de David Martinez.<br>À direita: um entregador de aplicativo e uma jovem que trabalha numa loja de bubble tea, abraçados, olham ao longe para a torre Pérola Oriental na noite de Xangai.</figcaption>

> [!CHAT-LEFT] David: Lucy, assim que eu entregar esse pedido, eu arrumo um apê pra gente no Country Garden.
> [!CHAT-RIGHT] Lucy: David, primeiro desliga o aceite automático de pedidos.
> [!CHAT-SYSTEM] Sistema: Você recebeu um novo pedido de entrega de comida. Atenda o pedido o quanto antes.

<!-- image-grid -->
![Entregador de amarelo e carro esportivo vermelho na faixa de pedestres](cyberpunk2027/figures/street-reality/sports-car.jpg)
![Entregador deitado de costas sobre a moto elétrica em meio à neve](cyberpunk2027/figures/street-reality/snow.jpg)
![Aviso de entrada proibida na porta de vidro e lema do sindicato ao fundo](cyberpunk2027/figures/street-reality/notice.jpg)
![Quatro comparações, entre elas a de um implante militar com uma moto elétrica modificada](cyberpunk2027/figures/street-reality/comparison.jpg)
<figcaption>Acima à esquerda: atrás de um entregador e de um carro esportivo, lê-se num cartaz: “Nosso objetivo é realizar o sonho do povo de ter uma vida melhor.”<br>Acima ao centro: em meio à neve, um entregador desaba de cansaço e fica deitado de costas sobre a moto elétrica.<br>Acima à direita: um slogan sobre o acolhimento do sindicato ao lado de um aviso que proíbe a entrada de entregadores (foto da internet, com áreas já pixeladas no original).<br>Embaixo: quatro paralelos entre a Night City de Cyberpunk 2077 e as ruas de hoje.</figcaption>

#### As lendas de Night City na vida real

Abra a geladeira da loja de conveniência. Atrás da porta de vidro não tem letreiro de neon, só uma fileira de bebidas que custam uns poucos yuans cada uma. O pessoal na internet deu nome a elas e assim nasceram as “lendas” da vida real.

O chá gelado da Master Kong é água com açúcar e limão numa garrafa grande de rótulo amarelo e azul. O Monster da lata preta e verde é um energético pra espantar o sono. Uma Sprite com um picolé Qiaolezi é uma combinação clássica do verão. E aquela garrafa de Evergrande Spring no canto é só água mineral encalhada. Mas, nos memes que circulam na internet chinesa, essas bebidas ganham uma segunda identidade. Gente que antes parecia estar lá no alto, fora do nosso alcance, agora vem em garrafas de plástico e latinhas, lado a lado na mesma geladeira.

A brincadeira vai além do meme. Pela ótica da dramaturgia de Erving Goffman, as celebridades, o capital e as histórias de sucesso fazem parte de uma mesma encenação diante do público. Alguém é apresentado como exemplo a seguir, e a mídia, os fãs e o mercado se encarregam de manter a auréola no lugar. Os memes das bebidas transferem o espetáculo pra loja onde a gente faz as compras do dia a dia. A “lenda” que antes só dava pra admirar de longe vira uma mercadoria que a gente pode zoar, comprar e jogar fora.

Mas a auréola também é uma forma de poder simbólico. O que Pierre Bourdieu chamou de capital cultural e capital simbólico dá um peso extra de legitimidade aos diplomas, à fama, à riqueza e às histórias de sucesso. Quando alguém ganha o título de “mentor”, de “homem mais rico do país” ou de “lenda”, é fácil tomar o que ele diz como palavra de autoridade, mesmo quando sua fala reflete interesses próprios e os limites da sua experiência. Os memes convertem esse capital simbólico de volta numa mercadoria de poucos yuans. Por um instante, some aquela distância quase sagrada que tornava tão difícil questionar essas figuras.

Michel Foucault nos lembra que o poder não se exerce só pela força. Ele opera também por meio dos discursos, dos saberes e dos critérios de avaliação. “Escolher bem o curso vale mais do que se esforçar.” “Quem dá duro desde as quatro da manhã chega lá.” “É assim que uma pessoa comum deve planejar a vida.” Frases como essas dão a uma noção bem particular de sucesso a aparência de verdade objetiva. Até as angústias, as escolhas e as dúvidas dos jovens entram num discurso que permite julgá-los e discipliná-los. A graça dos memes das bebidas é abrir espaço pra outra leitura, fora desse discurso: pode continuar vendendo a sua fórmula do sucesso. Eu boto a fórmula na geladeira e, de brincadeira, dou outro nome a ela.

A época também tem a ver com isso. Quando a economia ia de vento em popa, parecia que trabalhar duro, comprar um imóvel, escolher um curso e batalhar na vida acabava dando retorno. A gente admirava de bom grado quem tinha chegado lá. Mas estoura a bolha imobiliária alimentada pelo crédito, os diplomas perdem valor, setores inteiros encolhem e a IA começa a ocupar até as vagas de quem está entrando no mercado. Os velhos mitos já não convencem tanto. A quem ainda tenta enquadrar os jovens com as receitas de sucesso de antigamente, o pessoal responde com uma ironia que custa pouco: um meme de bebida.

No fim das contas, bebida é só bebida. Chá gelado não vira lenda, e Monster não tem poderes mágicos. As pessoas que foram parar dentro das garrafas têm suas conquistas e suas polêmicas. Tiveram oportunidades que a época lhes ofereceu e têm limitações das quais não há como fugir.

Na vida real não existe Night City, nem bebida que seja de fato lendária. Mas o capital, o desejo, a disciplina e a impotência das pessoas comuns sob o neon encontram correspondência no nosso mundo. As bebidas são só símbolos. As estruturas sociais que elas refletem são bem reais. Numa época em que nem toda voz tem o mesmo peso e os velhos mitos desabam um depois do outro, basta uma piada pra gente comum tirar a auréola dos ídolos e enxergar de novo o que é aquele altar: uma prateleira de loja que o capital, a mídia e os fiéis montaram juntos.[^night-city-legends]

[^night-city-legends]: Algumas observações deste texto foram inspiradas por [{icon:bilibili} este vídeo no Bilibili ↗](https://www.bilibili.com/video/BV1cqkzzzECp).

#### Os ritos de passagem na vida real

> [!BLACKWALL]
> **Você estuda a lei pra fazer valer os seus direitos.**
>
> Pra aprender a viver em sociedade, uma hora ou outra você precisa dar o salto do “sei que direitos eu tenho” pro “sei como fazer valer os meus interesses”. Você não estuda a lei pra obedecer a ela. Estuda pra saber usá-la. Se tudo o que você quer é ser um súdito dócil, ou seja, uma pessoa honesta, cumpridora dos seus deveres, de bom coração e de uma lealdade cega, basta ler os livros didáticos de “Pensamento e moral” dos anos iniciais e finais do ensino fundamental. Pra que então se dar ao trabalho de conhecer e estudar as leis?
>
> Porque é só quando você mesmo entra em campo, defende os seus interesses e mexe com os dos outros que começa a enxergar, aos poucos, as regras que de fato regem esta sociedade. Ainda mais se um dia você já prejudicou os interesses de alguém sem pagar preço nenhum por isso.
<figcaption>Este trecho resume e reformula as ideias da [{icon:zhihu} resposta original no Zhihu ↗](https://www.zhihu.com/question/1976105118073127398/answer/2119388786123658371). Não é uma citação literal.</figcaption>

Dizem que “chamar a polícia, correr atrás dos seus direitos e entrar na Justiça” são os três grandes ritos de passagem pra vida adulta na nossa sociedade. A frase acerta em cheio, mas não conta a história toda.

Acerta em cheio porque esses são mesmo três caminhos que levam o cidadão comum a bater de frente com o sistema. Cada um deixa uma marca, não no corpo, mas no jeito de enxergar o mundo. Quem já passou por isso vê as coisas de um jeito diferente de quem nunca passou. Quem nunca passou acredita nas regras. Quem já passou entende que por trás das regras há pessoas e por trás das pessoas há interesses.

Não conta a história toda porque descreve o resultado, mas não explica direito por que essas três experiências mudam a gente.

Quando você chama a polícia, descobre pela primeira vez que “se precisar de ajuda, procure a polícia” é um slogan, não uma promessa. O que a polícia pode fazer, o que está disposta a fazer e o que tem autorização pra fazer são três coisas diferentes. Se vão ou não dar andamento ao seu caso, às vezes depende das provas, às vezes de como você conta o que aconteceu, às vezes de qual guichê você procura e de quem te atende. Você começa a destrinchar aquela orientação vaga de “procurar a polícia”: quais são os passos a seguir e o que dá pra esperar de cada um. **Essa é a primeira lição: transformar um slogan num passo a passo.**

Quando você corre atrás dos seus direitos, sente pela primeira vez o tamanho da desproporção entre uma pessoa sozinha e um sistema inteiro. O outro lado tem tempo, tem recursos e, na hora de lidar com os trâmites, joga em casa. Você só tem a indignação no peito e uma reivindicação a fazer. No fim das contas, muita gente não ganha a briga, mas aprende a falar a língua das regras e a encontrar pontos de apoio dentro do próprio sistema. Isso não é ceder. É começar a usar os seus direitos como ferramentas em vez de pôr esses direitos num altar. **Essa é a segunda lição: transformar ideais em moeda de troca.**

Quando você entra na Justiça, entende pela primeira vez que a justiça tem um preço. Tempo, dinheiro, energia e, às vezes, até contatos e sorte. No tribunal, não adianta explicar por que você tem razão. É preciso apresentar provas. Ganhar a causa não garante que você vá receber o dinheiro, e nem sempre dá pra executar a sentença. Mas, ao mesmo tempo, você descobre que dá, sim, pra usar o sistema. Ele tem brechas e também tem pontos onde dá pra fazer alavanca. Entre quem sabe usá-lo e quem não sabe, a diferença nos resultados pode ser da água pro vinho. **Essa é a terceira lição: transformar o sagrado em ferramenta.**

Juntas, as três lições fazem você passar do “acredito que o sistema vai me proteger” pro “eu é que preciso tomar a iniciativa e aprender a lidar com o sistema”. Essa mudança não faz de você uma pessoa cínica. Faz de você uma pessoa prática.

Mas tem uma coisa que nenhum desses três ritos de passagem ensina: como fazer com que os outros fiquem sabendo do que aconteceu com você antes de dar início a qualquer um desses processos.

Antes de chamar a polícia, só você sabe do seu caso. Antes de correr atrás dos seus direitos, só você carrega o peso da injustiça que sofreu. Antes de entrar na Justiça, o outro lado nem precisa te dar uma resposta. Muitas vezes, se a coisa anda, não é porque se cumpriram todas as formalidades, mas porque, antes mesmo de começar o processo, alguém contou o que estava acontecendo.

Recorrer à opinião pública (fazer uma denúncia, registrar uma reclamação, levar o caso a público) não resolve tudo, mas é uma carta a mais que o cidadão comum ainda tem na mão, além desses três ritos de passagem.[^rites-of-passage]

[^rites-of-passage]: Esta seção reúne o melhor das respostas que ficam recolhidas na [{icon:zhihu} pergunta original no Zhihu ↗](https://www.zhihu.com/question/1976105118073127398).

    A pressão popular tem mais chance de gerar uma resposta quando há provas, dá para identificar os responsáveis, as consequências são graves, o caso chega aos superiores e adiar a solução custa mais do que agir. A intensidade da pressão importa. Mas muitas vezes importa mais saber se o órgão responsável registrou a reclamação e se dá para acompanhar o andamento do processo.

    Para ler mais na Wikipédia:
    [{icon:wikipedia} A absolvição de Huugjilt após a execução (em inglês) ↗](https://en.wikipedia.org/wiki/Huugjilt)
    Wang Ciniu pediu justiça para o filho. [{icon:wikipedia} Contexto: o sistema de petições na China (em inglês) ↗](https://en.wikipedia.org/wiki/Petitioning_%28China%29)
    [{icon:wikipedia} Como a pena de morte de Sun Xiaoguo foi comutada (em inglês) ↗](https://en.wikipedia.org/wiki/Sun_Xiaoguo)
    Li Tuchun ficou detido por 15 meses. [{icon:wikipedia} Registro do caso na cronologia de março de 2012 (em chinês) ↗](https://zh.wikipedia.org/wiki/2012年3月中國大陸#3月29日)

#### O epitáfio dos nobres

As histórias de Tan Qindong, Huijian e Li Wenliang são, sem dúvida, tragédias pessoais que também refletem a tragédia de uma época. O verso de Bei Dao — “A vileza é o salvo-conduto dos vis; a nobreza, o epitáfio dos nobres” — se confirma repetidas vezes nesses casos: quem diz a verdade, aponta riscos ou revela o que tentam esconder costuma pagar com a saúde, a liberdade e até a vida; já quem causa o dano ou permite que ele aconteça muitas vezes segue em frente, amparado por todo tipo de pretexto.

Por trás desses três casos, dá pra enxergar pelo menos alguns problemas estruturais:

1. **Dizer a verdade custa caro demais, e o preço é desproporcional**
    O que fizeram foi, em essência, alertar sobre um risco ou denunciar um dano: um médico questionou um medicamento com argumentos profissionais, alguém deu o alerta inicial sobre uma doença contagiosa e uma pessoa comum expôs uma rede de golpes transfronteiriços. A resposta foi prendê-los em outros estados, obrigá-los a se retratar e contratar assassinos para matá-los. Cada pessoa arcou com riscos que deveriam ser divididos pelo sistema. Quando apontar um problema pode destruir a carreira, a saúde ou a vida de alguém, uma pessoa sensata prefere ficar calada. Isso enfraquece diretamente a capacidade da sociedade de detectar riscos a tempo.
2. **Os limites entre o poder público e os interesses comerciais ou criminosos ficam nebulosos**
    No caso de Tan Qindong, a polícia foi rapidamente a outro estado prendê-lo depois que uma empresa fez a denúncia; no de Li Wenliang, no início, o controle das informações teve prioridade sobre a avaliação da epidemia; e, no de Huijian, um grupo criminoso estrangeiro conseguiu organizar com facilidade um sequestro e um assassinato dentro do país, enquanto os mecanismos de proteção à população ficaram muito para trás. A lei deveria servir pra proteger quem está em desvantagem; nesses casos, porém, foi usada pra “preservar a reputação” ou manter uma aparência de estabilidade, enquanto o interesse público ficava em segundo plano.
3. **Corrigir o erro depois não apaga por completo o dano causado antes**
    No fim, a advertência contra Li Wenliang foi anulada, alguns responsáveis pelo caso de Huijian foram punidos e Tan Qindong não chegou a ser condenado. Mas a correção veio tarde demais: eles já tinham morrido, ou o corpo e a mente já haviam sido destruídos. Justiça tardia não significa nada para quem morreu e tem pouco efeito para desencorajar quem vier depois, porque o custo já foi todo pago pela pessoa atingida.
4. **O efeito inibidor e a perda de confiança pública**
    Quando as pessoas veem que “quem carrega lenha para todos acaba congelando na neve”, da próxima vez que alguém encontrar um problema parecido, vai se perguntar instintivamente se vale a pena falar. Esse silêncio vai se acumulando até virar um risco sistêmico: a segurança dos medicamentos, a saúde pública e o crime transfronteiriço podem demorar mais para receber uma resposta. Ao mesmo tempo, a confiança de que “o sistema protege quem diz a verdade” vai se desgastando cada vez mais.

Essas tragédias não são casos isolados. Todas apontam para um problema mais profundo: se, numa sociedade, as pessoas nobres só podem acabar virando epitáfios enquanto os vis seguem sem obstáculos, então o sistema não cumpriu sua função básica de proteger a boa-fé e punir a maldade. A coragem individual não substitui a proteção que o sistema deve oferecer. O verdadeiro progresso não está em reconhecer os heróis depois que tudo aconteceu, mas em fazer com que uma pessoa comum possa dizer “isso está errado” sem ter de pagar com a vida ou com todo o seu futuro.

O poema de Bei Dao foi escrito numa época específica, mas continua sendo citado sem parar até hoje. Só isso já mostra como o problema persiste. Lembrar dessas pessoas não é só um gesto de tristeza: é um alerta de que uma sociedade saudável deveria fazer da nobreza um salvo-conduto, e não um epitáfio.

Mas, na realidade, o desfecho é o contrário…
<figcaption>Para saber mais: [discussão relacionada no {icon:zhihu} Zhihu ↗](https://www.zhihu.com/question/2121252376862651986)</figcaption>

### Origem: escolha em 2027 uma identidade só sua <!-- toc: Escolha sua origem -->

#### Edgerunner

Você está começando agora a trabalhar com entrega de comida. Só entrou nessa porque adorava sair de moto por aí, sem rumo. Gostava de sentir a brisa no rosto e de ganhar velocidade na moto elétrica. Como não tinha lá grande coisa no currículo pra mostrar, resolveu transformar o que fazia por prazer em trabalho.

Assim que você chega à base dos entregadores, o chefe pede a um deles que leve você junto pra ir pegando o jeito. E quem vai te ensinar o serviço é ninguém menos que o campeão das entregas da região. Você pergunta o nome dele e ele responde: “Pode me chamar de Manão, moleque.” O Manão é um sujeito de quase quarenta anos. Conhece os caminhos de cor e tem um fôlego fora do comum. É assim que ele vive pra cima e pra baixo por todas as ruas e vielas da região. Ele te conta em que casas o pessoal vive pedindo comida e onde os seguranças são gente boa e não vão te criar caso. Ao contrário dos outros, não esconde o jogo. Te ensina tudo o que aprendeu pra se tornar o campeão das entregas.

Com o tempo, entre uma entrega e outra, você e o Manão vão ficando amigos. Você fica sabendo que, já perto dos quarenta, ele foi mandado embora da empresa onde trabalhava e, sem outra saída, começou a entregar comida. Em casa, tem uma esposa que o ama e uma filha que é uma graça. Ele olha pra você, tão novo, dá uns tapinhas no seu ombro e diz: “Se eu conseguir juntar mais uma grana, vou abrir uma loja. Ou quem sabe eu tento virar chefe da base. Aí o campeão das entregas aqui da região vai ser você. É sério, moleque, acho que você leva jeito pra coisa.”

E você tem mesmo um talento e tanto pra fazer entregas. Com a experiência de quem já rodou muito de moto e o pique de quem é jovem, você anda colado no Manão em número de entregas e, ano após ano, fica em segundo lugar. Você manda uma mensagem pra ele: “Pode escrever, vou ser o campeão das entregas e virar lenda.” O Manão responde com uma carinha tirando meleca do nariz: “Tá bom, moleque. Tô esperando esse dia chegar.”

Só que você não imaginava que esse dia fosse chegar tão cedo. Perto de onde você está entregando um pedido, o Manão avança o sinal vermelho e se acidenta.

Você vê o Manão caído no chão, gravemente ferido. “Manão, já liguei pro 120 e pedi uma ambulância. Aguenta firme!” De repente, o alarme do seu celular dispara. É o aplicativo te apressando pra fazer a entrega. Numa poça de sangue, o Manão abre devagar os olhos e olha pra você: “Moleque, vai lá e faz o que tem que fazer. Não é você que corre mais que todo mundo de moto elétrica? Agora você pode ir lá e ser o campeão das entregas. É o destino de todo campeão… A comida do cliente vai chegar atrasada. Não esquenta comigo, seu moleque besta… Corre.”

“Corre.”

#### Burro de carga da corporação

Você sempre foi o melhor. Desde o ensino fundamental, já sabia que a gente nasce pra competir. Você não parava de fazer exercícios, não parava de estudar, não parava de competir. Não decepcionou sua família. Pagaram pela sua comida, pelas suas roupas e pelos seus estudos, e você passou na prova de admissão de uma boa escola. Só que não foi bem como você queria. Passar em prova não muda o destino de ninguém. Você achava que era só entrar na faculdade que ia ficar tudo bem. Achava que era só arrumar um emprego que ia ficar tudo bem. Achava que era só passar pelo estágio que ia ficar tudo bem.

Não!!! Não é nada disso! Não ficou nada bem. Olha só pra você, todo metido a gente importante nesse terno que nem te serve direito. Quando foi que ele virou uma camisa de força que não te deixa nem se mexer? Você deixou de ser gente e virou uma ferramenta da empresa. Ou talvez só material de consumo. Atrás de você, a IA vem no seu encalço como uma fera à solta. Na sua frente, é um chefe atrás do outro espremendo você até a última gota. Primeiro você sentiu repulsa, depois tentou resistir, até que acabou concordando. Você olha pra essa gente toda que não para de mandar currículo pra empresa e sabe que cada um deles vai ser você, que todos vão acabar se tornando você. A empresa é como uma fábrica, faz todo mundo sair igualzinho. Só assim dá pra controlar as pessoas. Só assim dá pra ter eficiência. Você concorda? Tem medo? Ou será que faz tempo que você já é um deles?

Você achava que bastava se esforçar pra ter a vida que queria. Você nem queria tanto assim. Então por quê? Por que tudo saiu ao contrário do que você queria? Você obriga o cérebro a parar de pensar. Não faz sentido continuar quebrando a cabeça com isso depois do expediente. Você mal pega o celular pra relaxar um pouco vendo uns vídeos curtos e já no primeiro aparece uma influenciadora também de terno, com os pés de fora, fazendo pose pra câmera numa loja de conveniência. De repente, você cai na risada. Nunca sentiu tanto alívio ao rir. É que você acaba de reparar numa coisa: o terno da influenciadora, que ela só vestiu umas poucas vezes, cai muito melhor nela do que o seu cai em você, depois de um ou dois anos de uso.

Vai, segue a correnteza, seu burro de carga da corporação. Para de pensar. É só gerar valor pra empresa e pronto.

#### Boneca sexual

Afinal, o que você está vendendo? Seu corpo ou sua alma? Sua dignidade ou suas emoções? Pra uma boneca sexual, a resposta, receio eu, é “tudo”. Na internet, você tem que berrar até ficar sem voz pra agradar aos caras que bancam a festa. Por uns presentinhos virtuais, você tem que vender a própria dignidade. E não é só isso. Pros que já gastaram um dinheirinho com você, ainda tem que tirar umas fotos íntimas e mandar pra eles. Você sabe que não há diferença nenhuma entre o que você faz e o que fazem as bonecas sexuais que bebem com os clientes ao vivo e em cores.

Aos poucos, o dinheiro acaba derrubando até a última barreira que você tinha erguido. Você já viu gente demais passar por isso. Homens e mulheres ainda tão jovens, loucos pra ganhar uma bolada. Só porque têm lá seus encantos, acham que podem conseguir tudo em troca do próprio corpo. Gastam dinheiro a rodo, achando que basta distribuir uns sorrisos pros figurões pra continuar levando essa vida pra sempre, vendendo desejo disfarçado de afeto a uma pessoa atrás da outra.

Toda boneca sexual envelhece. O dinheiro não. Quando a beleza se for, é claro que vão te descartar. E o que você vai fazer pra segurar os clientes? Usar maquiagem? Fazer plástica? Apelar praqueles filtros que alteram as fotos até não dar mais pra reconhecer ninguém? Mas que boneca sexual se preocupa com o amanhã? Basta viver no luxo hoje. Basta que, neste instante, a vida seja um espetáculo.

Você acende um cigarro e vê os corpos jovens sendo levados, um a um, pra salas diferentes. Bajulam, vendem sorrisos. Mercadoria pra diversão dos outros. Você ergue os olhos pro lustre suntuoso de cristal do karaokê. Várias lâmpadas já se apagaram e logo foram trocadas por outras. A fumaça suaviza os contornos do lustre. Você fica com o olhar perdido no lustre, se perguntando quando vai chegar a sua vez de ser a lâmpada que alguém apaga.

#### Ciberpsicopata

Você absorveu tantos memes da internet que faz tempo que sua cabeça pifou de vez. Só tem espaço aí dentro pra guerra dos sexos, trolls que fingem ser do outro lado só pra desmoralizar o adversário, teorias da conspiração, brigas políticas de guerreiros do teclado e piadas batidas. Como bichos peçonhentos trancados num pote pra devorar uns aos outros, esses memes da internet acabaram com o seu sistema nervoso. Você já nem sabe mais conversar numa boa com alguém na internet. Basta alguma coisa no tom da pessoa te incomodar e você já fica em guarda, como se estivesse diante do pior dos inimigos, e parte pro ataque na mesma hora. Fora isso, você vive à procura da dark web. Faz tempo que as neurodanças comuns já não te satisfazem. Você quer assistir a neurodanças cada vez mais insanas do mercado negro pra tentar saciar essa alma anestesiada. O que você não sabe é que a dark web mais assustadora de todas já existe há muito tempo dentro da sua cabeça. Seu vício é ser quem você é na internet, aquele você que pode tudo, que xinga quem bem entende, que não respeita lei nem limite.

Até que chega o dia em que você já não consegue conversar normalmente com as pessoas nem na vida real. Da sua boca só saem piadas batidas que ninguém mais entende. A realidade se deforma e, junto com ela, seu pensamento entra em colapso de vez. Você virou um monstro que só consegue se expressar na internet. Se é assim, então vira parte da internet de uma vez. Você quer ser um deus, o deus da internet. Você se funde à internet com tudo o que é seu: a carne, o sangue, as emoções, a personalidade, a identidade. Uma luz branca te envolve… Quem sabe a internet seja mesmo o seu paraíso.

Desde então, ninguém nunca mais te viu.[^lifepaths]

[^lifepaths]: Estas quatro histórias de origem foram extraídas e adaptadas de uma [{icon:zhihu} resposta no Zhihu ↗](https://www.zhihu.com/question/2112122072931492325/answer/2113694909878245020). Para facilitar a leitura sem alterar o sentido original, foram feitos pequenos ajustes nos títulos, na divisão dos parágrafos, na redação e em alguns trocadilhos com palavras de som idêntico.

    A autoria das imagens que ilustram a resposta original é desconhecida. Não foi possível confirmar se são criações de quem escreveu a resposta.

### A ciberpsicose na sociedade do desempenho
<!-- glitch-heading: ciberpsicose; collapse: sociedade do desempenho; heartbeat: na -->

<!-- glitch-keywords -->
Asfixia, repressão, desespero, colapso, frenesi, libertinagem, holofotes, ciberpsicose, violência indiscriminada — Mata! Mata! Mata!

<!-- flashback-carousel -->
![](cyberpunk2027/figures/cyberpsychosis/scene-01.jpg)
![](cyberpunk2027/figures/cyberpsychosis/scene-02.jpg)
![](cyberpunk2027/figures/cyberpsychosis/scene-03.jpg)
![](cyberpunk2027/figures/cyberpsychosis/scene-04.jpg)
![](cyberpunk2027/figures/cyberpsychosis/scene-05.jpg)
![](cyberpunk2027/figures/cyberpsychosis/scene-06.jpg)
<figcaption>À beira de um colapso mental, em plena explosão de ciberpsicose, perdidos em neurodanças eróticas que não saciam o desejo, todos aguardam a execução.<br>Imagens de Cyberpunk: Mercenários e Cyberpunk: Mercenários 2</figcaption>

> [!CHAT-GLITCH-LEFT] @#$%^&*+(!<br>Quebre o silêncio. Isso também me salva.<br>Por favor, pare de me salvar. Não me defina.<br>Não é nada. Você vai entender.<br>!?@#￥%&×
> [!CHAT-GLITCH-RIGHT] !?@#￥%&×<br>Eu não tô quebrado! Ainda consigo trabalhar!<br>KPI! Hora extra! Mais! Mais!<br>Me dá mais uma lata de cafeína, mais uma tragada de nicotina!<br>Hahaha… Dessa vez eu cheguei ao topo?<br>Não se mexe… Tem uma porra de um quadrado vermelho na tua cara!<br>Em todo mundo! Em todo mundo! Em todo mundo!<br>…Mãe? Você também tá aqui?<br>Minha mãe é… Quem sou eu?....AAAAH<br>.......

<!-- rusty-dream -->
<figcaption>{sf:music.note} A Rusty Dream · Cyberpunk: Edgerunners 2　[{icon:spotify} Spotify ↗](https://open.spotify.com/track/5YydpmBjuoy7I83WhopF9i)　[{icon:bilibili} Bilibili ↗](https://www.bilibili.com/video/BV1G88y6xEQV/)</figcaption>

> [!MEMOIR]
> A inspiração veio de “A Rusty Dream”, da imagem de David disparando rumo ao topo da Torre Arasaka e dos meus anos no ensino médio.
>
> Naquela época, uma nota de corte me pôs na coluna dos “maus alunos”. Mais tarde, usaram meus diplomas como régua para me medir e decidir que lugar me cabia.
>
> Eu achava que liberdade era subir com todas as minhas forças.
>
> Só muito tempo depois entendi o que dizia aquele “*Não me defina*”.
>
> **Só então percebi que o impulso de subir era meu. A torre, não necessariamente.**

A Night City de Cyberpunk: Mercenários não é uma fantasia sobre um futuro distante. É um retrato da nossa realidade que leva a lógica do capitalismo tardio às últimas consequências. Para Fredric Jameson, o cyberpunk era a expressão literária máxima do capitalismo tardio justamente porque tira da vida tudo o que ela tem de sagrado. Gloria, uma mulher comum, trabalha duro pra manter o filho na escola. Quando ela fica gravemente ferida num acidente de carro, a equipe da Trauma Team chega ao local, mas se recusa a socorrê-la porque ela não é assinante. Mais tarde, ela morre no hospital em consequência dos ferimentos. Até as cinzas dela saem de uma máquina de cremação de autoatendimento. Assim que ela morre, o sistema bloqueia as contas do aluguel, da água e da luz. A existência de uma pessoa se resume a uma soma de boletos e avisos de cobrança. O capitalismo vai mais longe, atravessa as fronteiras do corpo e entra na fase do “biocapitalismo”. No mercado de trabalho, ter um corpo inteiramente orgânico é quase uma deficiência. Órgãos e nervos viram peças que dá pra remover e trocar por modelos melhores. Ao instalar implantes militares, David oferece como garantia o sistema nervoso central e os anos que ainda tem pela frente. Pede um adiantamento da própria vida em troca de uma vantagem passageira sobre os concorrentes. Só pra continuar vivo, é preciso se vender num contrato sem direito a rescisão.

O poder público sai de cena por completo. No lugar dele, megacorporações como a Arasaka e a Militech instauram uma nova ordem feudal. Elas têm exércitos particulares e gozam de direitos de extraterritorialidade. A polícia de Night City (NCPD) e a Trauma Team prestam serviços de acordo com o plano que você paga. O sistema é feito pra tratar quem está embaixo como material descartável, gente que nem vale a pena socorrer. A divisão vertical da cidade cimenta a segregação de classes. Lá embaixo, ninguém vê a luz do sol. A vida é comer comida sintética e desviar de bala perdida. Lá em cima tem sol, carne de verdade e tecnologia pra prolongar a vida. Dá até pra fugir pra Lua. A educação também fica nas mãos de quem pode pagar pelo equipamento exigido. Pra um garoto pobre, até um chip pirata cobra um preço alto demais. De tanto tentar subir na vida por conta própria, ele só consegue se destruir. Três vezes David se aproxima da Torre Arasaka. No fim, as forças da corporação o esmagam sem o menor esforço. O caminho pra cima já estava fechado fazia tempo.

O sistema fecha o ciclo quando faz as pessoas explorarem a si mesmas, anestesia os sentidos e tira proveito até da revolta. Oficialmente, a ciberpsicose é uma doença do indivíduo. Na prática, é o que acontece quando a necessidade de sobreviver obriga você a dar mais do que tem. David decide instalar cada vez mais implantes e tomar injeções de imunossupressores só pra não ficar pra trás. Quando enfim desmorona, recebe um rótulo e é eliminado. Na “sociedade do desempenho” de que fala Byung-Chul Han, ninguém explora você com mais crueldade do que você mesmo. A neurodança entorpece a raiva com uma dose barata de dopamina, e a passagem pra Lua transforma a própria fuga em mercadoria. Os mercenários parecem rebeldes, mas nas mãos dos intermediários que fazem o serviço sujo das corporações eles são descartáveis. O capital dá um jeito de encaixar na cadeia produtiva até as lendas que se contam sobre eles. No banco de dados da corporação, a luta em que David consome o que lhe resta de vida se resume a dados de teste prontos pra serem extraídos. Só um resto de humanidade escapa a essa lógica fria, algo que não dá pra medir nem converter em dinheiro: a vontade de Lucy de que David viva e viva bem, e a escolha de David de deixar pra ela a chance de viver. A crueldade de Night City mexe tanto com a gente porque amplia o que está bem diante dos nossos olhos: o corpo no limite, o café e os remédios pra dormir, os bicos que um algoritmo controla, os vídeos curtos que a gente vai passando com o dedo até de madrugada. O futuro já chegou. Só não foi distribuído por igual.

> [!CHAT-GLITCH] A Kang Tao alerta: não dê crédito às notícias negativas que forças estrangeiras divulgam sobre a nossa empresa! Após apuração, confirmamos que não passam de boatos!

<!-- shatter: Apresentamos | os sonhos | se estilhaçam | a cidade | das miragens -->
Apresentamos a cidade das miragens, onde os sonhos se estilhaçam
<figcaption>As palavras que passam num relance no trailer ganham peso aqui: a expressão “se estilhaçam” cai sobre “os sonhos” e os despedaça.<br>{sf:film} Inspiração: [{icon:bilibili} Cyberpunk 2077 – Atualização 2.5 | Trailer de lançamento · Bilibili ↗](https://www.bilibili.com/video/BV19Rn26CEYa)</figcaption>

### Tempos modernos e cyberpunk

Quando o trabalho serve apenas para garantir a sobrevivência, ele nos aliena do nosso ser genérico. Atormenta o corpo e esmaga o espírito. Não é um trabalho voluntário, mas forçado. Pessoas de carne e osso têm de se submeter às exigências abstratas do processo de produção: se a máquina acelera, os operários têm de acelerar o ritmo também. O ser humano se torna uma peça da máquina, um mero apêndice dela. Para os capitalistas, só há um critério para avaliar o trabalho: quanto se produz em determinado tempo. É assim que a alienação do trabalho leva à alienação do ser humano.

Os operários são tratados não só como material de consumo que se pode substituir a qualquer momento, mas também como cordeiros levados ao matadouro. Tocados pela imensa engrenagem do capitalismo, são reduzidos a meios de produção, a instrumentos de que os capitalistas se servem para ganhar dinheiro numa economia baseada na propriedade privada. Tempos modernos retrata justamente o conflito entre a iniciativa privada e a busca humana pela felicidade na era industrial. Carlitos, o vagabundo, enlouquece, quebra tudo na fábrica, subverte a ordem e volta a sorrir depois de tanto tempo. Naquele instante, já nem se sabe quem é humano de verdade.

<img src="cyberpunk2027/figures/cinema/modern-times.jpg" alt="Fotograma de Tempos modernos" />
<figcaption>Em Tempos modernos (1936), Carlitos, o vagabundo interpretado por Charlie Chaplin, é engolido pelas engrenagens de uma máquina.</figcaption>

K acaba de perder Joi, sua companheira virtual. Num anúncio holográfico gigantesco, Joi se inclina na direção dele e o chama de “Joe”. K achava que ela tinha escolhido aquele nome só para ele. Foram os humanos que fabricaram o corpo de K, implantaram suas memórias e até programaram a mulher mais próxima dele. Talvez até aquele nome, que ele via como uma prova do amor de Joi, seja uma mentira. K faz o trabalho que os humanos não querem fazer e suporta a crueldade e o desprezo deles. Mas, nestes últimos instantes da minha vida, a neve que cai no meu rosto é de verdade. O que eu sinto é de verdade. Eu sou eu mesmo, de verdade.

<img src="cyberpunk2027/figures/cinema/blade-runner-k.jpg" alt="K, o caçador de androides" />
<figcaption>Em Blade Runner 2049 (2017), K reconhece em um anúncio holográfico o rosto de Joi, o amor que perdeu.</figcaption>

<!-- reveal-on-hover -->
O que poderia provar que estou mesmo vivo? O que este mundo significa para mim e o que eu significo para ele? Afinal, que sentido faz ser “eu”?

### David Martinez, o edgerunner

#### A vida de David

Nunca passou pela cabeça de David Martinez dominar Night City. Nem por um segundo. Depois que a mãe morreu em consequência de um acidente de carro, ele cerrou os dentes e deixou que enfiassem à força um Sandevistan na sua coluna. No começo, ele só queria pagar o aluguel. Mais tarde, se ele arriscava a vida pegando um serviço de alto risco atrás do outro, era só pra juntar dinheiro suficiente pra dar a Lucy, a garota que ele amava, uma passagem pra Lua. Achava que, se corresse rápido o bastante, aguentasse o tranco e instalasse no corpo o equipamento mais caro, conseguiria, por esforço próprio, continuar vivendo naquela cidade que devorava as pessoas vivas.

Mas foi só no fim, quando Adam Smasher o esmagou no topo da Torre Arasaka, que ele entendeu: numa pista de corrida em que as próprias regras foram feitas para te obrigar a acelerar sem parar, tentar ganhar o jogo levando o corpo além do limite é, para uma pessoa comum, uma aposta em que ela está fadada a perder tudo.

Em Night City, não há lendas vivas. No fim, o nome de cada lenda vira um drinque no cardápio do Afterlife, pra quem passar por ali pedir e beber aos poucos, gole a gole.

<!-- image-grid -->
![](cyberpunk2027/figures/david/life-01.jpg)
![](cyberpunk2027/figures/david/life-02.jpg)
![](cyberpunk2027/figures/david/life-03.jpg)
![](cyberpunk2027/figures/david/life-04.jpg)
![](cyberpunk2027/figures/david/life-05.jpg)
![](cyberpunk2027/figures/david/life-06.jpg)
![](cyberpunk2027/figures/david/life-07.jpg)
![](cyberpunk2027/figures/david/life-08.jpg)
<img src="cyberpunk2027/figures/david/life-09.jpg" alt="" data-preview-note="Só o fato de terem feito uma propaganda dessas já mostra como a situação é grave. Não pensaram nem por um instante nas dificuldades e no sofrimento do povo. O problema é que, aos olhos deles, o povo já não existe…" />
<figcaption>Fontes[^david-grid]</figcaption>

[^david-grid]: Todas as capturas de tela do anime são de Cyberpunk: Mercenários.

    O poema que aparece em uma das imagens é de [@不世出的作词家](https://space.bilibili.com/398389415).

    Algumas imagens vêm do perfil de [{icon:bilibili} @小克莱哟 ↗](https://space.bilibili.com/360245186) no Bilibili.

    Os espectadores compartilharam outras imagens nos comentários destes vídeos:
    [{icon:bilibili} 《赛博朋克：大卫，你太依赖“使俺胃舒坦”了》 ↗](https://www.bilibili.com/video/BV1A3yNzjEVt)
    [{icon:bilibili} 《夜之城没有活着的传奇单王》 ↗](https://www.bilibili.com/video/BV1AEk6zrEiP)
    [{icon:bilibili} 《赛博朋克2077疯狂努力跑外卖摇奶茶一定可以爬上荒坂塔顶层》 ↗](https://www.bilibili.com/video/BV1ttUvzDEYN)

#### Um brinde à lenda mais jovem de Night City

David era fraco pra bebida. Também não gostava de nada com gás. Mas, no drinque que leva o nome dele no Afterlife, a vodca era o que o Maine gostava de beber. E o refrigerante, a Lucy.

E o David?

O David era o copo. Passou a vida inteira, tão curta, cheio até a borda dos sonhos dos outros.

<img src="cyberpunk2027/figures/lucy-and-david/cocktail.jpg" data-crossfade="cyberpunk2027/figures/lucy-and-david/sandevistan.jpg" alt="O coquetel “David Martinez” e David de costas" />
<figcaption>No copo, um “David Martinez”. No clarão verde, David de costas ao ativar o Sandevistan. (Imagem do coquetel gerada pelo Manus.)</figcaption>

**Um brinde a uma lenda de Night City. A David Martinez.**

David Martinez

Mais alto que o céu era o sonho de levar a Lucy pra Lua.

Frágil como papel era a vida dele, sina de quem vive lá embaixo em Night City. Carne e osso não aguentam o peso do cromo e da Arasaka.

Orgulhoso e teimoso, ele se recusava a baixar a cabeça ou a se dar por vencido.

Feito fogos de artifício, sua vida breve e intensa se consumiu num instante.

Viveu com grandeza e morreu com honra. Foi o que mostrou quando, mesmo sabendo como tudo ia acabar, ficou no caminho de Adam Smasher e cumpriu sua promessa.

Mas, David, você não realizou o sonho de ninguém.

Sua mãe só queria que você continuasse vivendo em paz e em segurança em Night City. Não precisava chegar ao topo.

O Maine só queria que você vivesse a sua própria vida, sem se deixar engolir pelo legado dele nem pelo cromo.

E a Lucy já fazia tempo que não sonhava mais com a Lua. Sonhava com você, com uma vida tranquila ao seu lado.

<img src="cyberpunk2027/figures/lucy-and-david/moon-braindance.jpg" data-crossfade="cyberpunk2027/figures/lucy-and-david/moonlit-kiss.jpg | cyberpunk2027/figures/lucy-and-david/lucy-on-moon.jpg" alt="Lucy e David na Lua numa neurodança, o beijo dos dois ao luar diante da Torre Arasaka e Lucy sozinha na Lua" />
<figcaption>Numa neurodança, a Lucy levou você até a Lua. Ao luar, diante da Torre Arasaka, ela trouxe você de volta com um beijo.<br>Depois, ela chegou à Lua de verdade. O sol queimava do mesmo jeito, mas você já não estava ao lado dela.<br>Imagens dos episódios 2 e 10 de Cyberpunk: Mercenários.<br>[{icon:bilibili} 重看《赛博朋克：边缘行者》｜瓶子君152 ↗](https://www.bilibili.com/video/BV1xpX5BEEE7)</figcaption>

<!-- stay-at-your-house -->
<figcaption>O sol queimava do mesmo jeito.</figcaption>

### Final 1: A Torre Arasaka em chamas

Somos todos um só. A desgraça dos outros também é a sua. Por isso, não pergunte por quem os sinos dobram. Eles dobram por você. A sociedade é um imenso navio, e estamos todos a bordo. Se hoje a desgraça atinge um de nós, amanhã pode muito bem ser a sua vez. Então, nunca fique indiferente à desgraça e ao sofrimento dos outros. Numa avalanche, nenhum floco de neve é inocente.

> [!POEM]
> Nos olhos sombrios, nem uma lágrima.
> Sentados ao tear, rangem os dentes:
> “Alemanha, tecemos tua mortalha,
> nela entretecemos uma tríplice maldição —
>   Tecemos, tecemos!
>
> “Maldito seja o Deus a quem rezamos
> no frio do inverno, nas garras da fome.
> Em vão tivemos esperança, em vão esperamos;
> ele zombou de nós, nos iludiu, nos fez de tolos —
>   Tecemos, tecemos!
>
> “Maldito seja o rei, o rei dos ricos,
> a quem nossa miséria não comoveu,
> que nos arranca até o último vintém
> e manda nos matar a tiros como cães —
>   Tecemos, tecemos!
>
> “Maldita seja a falsa pátria,
> onde só prosperam a vergonha e a infâmia,
> onde toda flor é partida ainda em botão,
> onde a podridão engorda os vermes —
>   Tecemos, tecemos!
>
> “A lançadeira voa, o tear estala,
> tecemos sem descanso, noite e dia.
> Velha Alemanha, tecemos tua mortalha,
> nela entretecemos uma tríplice maldição —
>   Tecemos, tecemos!”
>
> —— Heinrich Heine, “Os tecelões da Silésia” (1844)
<figcaption>Nota: Em 1844, Heine escreveu este poema em apoio à revolta dos tecelões da Silésia (Schlesien).</figcaption>

À custa de quem se construiu essa prosperidade? Por quem os sinos dobram? Farei do que resta do meu corpo uma fogueira!

<!-- flashback-carousel -->
<img src="cyberpunk2027/figures/endings/arasaka-tower.jpg" alt="Johnny Silverhand e os rebeldes abrem fogo contra a Torre Arasaka." />
<img src="cyberpunk2027/figures/endings/night-city.jpg" alt="Em Night City, a palavra “ruína” brilha mais que qualquer sonho." />
<img src="cyberpunk2027/figures/endings/city-fire.jpg" alt="O brilho da cidade é uma miragem, mas o fogo que acendemos é real." />
<figcaption>A primeira imagem é de Cyberpunk 2077 (2020). As outras duas são capturas do trailer de lançamento da atualização 2.5.</figcaption>

### Final 2: Monólogo “Lágrimas na chuva”

As lembranças de Roy não podem ser arquivadas nem digitalizadas. Tampouco é possível entregá-las a outra pessoa para que ela verifique se são verdadeiras. Só no fim ele admite: só eu posso provar que existo. Quando eu morrer, serei apagado do universo sem deixar o menor vestígio.

No fim da vida, Roy contempla com serenidade a grandeza de tudo o que viveu. Ele perdoa e redime o homem que o perseguia para matá-lo. Esse homem vê Roy morrer com os próprios olhos. Mas, no fim das contas, não temos como comprovar aquilo que não vivemos na própria pele, e até imaginar é difícil. Uma distância intransponível sempre nos separará do mundo que Roy via. Os outros vão se lembrar de você, mas não do mundo que você viu.

As lágrimas se misturam à chuva. Já não dá para distinguir qual gota é lágrima e qual é chuva. Não se pode reter uma gota sequer.

> [!MONOLOGUE] Roy Batty.mp4
> I've seen things you people wouldn't believe. Attack ships on fire off the shoulder of Orion. I watched C-beams glitter in the dark near the Tannhäuser Gate. All those moments will be lost in time, like tears in rain. Time to die.
>
> —— Roy Batty
> [!TRANSLATION] Tradução para o português
> Vi coisas em que vocês, humanos, não acreditariam. Naves de ataque em chamas além do ombro de Órion. Vi raios C cintilarem na escuridão perto do Portão de Tannhäuser. Todos esses momentos vão se perder no tempo, como lágrimas na chuva. É hora de morrer.
<figcaption>“Lágrimas na chuva”, o último monólogo de Roy Batty (Rutger Hauer).<br>Trecho de Blade Runner – O Caçador de Androides (1982), dirigido por Ridley Scott.</figcaption>

### Final 3: Destino, o fato consumado de viver em primeira pessoa

Desde que nasce, cada um de nós está preso à própria visão em primeira pessoa. A gente vem ao mundo com a ilusão de ser o protagonista, mas até a hora da morte não tem como mudar de câmera. Pra quem está na base da sociedade, esse é o castigo mais cruel. Aos olhos dos outros, são só estatísticas, material descartável pra negócios clandestinos, bonecas sexuais com etiqueta de preço. Mas, pra quem sente na pele, passar a vida na pobreza, acabar de mãos vazias e até morrer de forma brutal e violenta é dor em alta definição, sem botão pra pular a cena.

Tem gente que nasce rica e desfruta de tudo isso pisando nos ossos dos outros. Na vida real, não existe neurodança que permita a duas pessoas trocar de lugar no papel de “eu”. Protegidos pela barreira da terceira pessoa, os privilegiados assistem de camarote às tragédias alheias. Nunca precisam se conectar de verdade a outro corpo e sentir o desespero de não ter pra onde fugir.

A ironia maior é que o apelo “Proletários de todos os países, uni-vos!” nunca se concretizou por inteiro. Cada um preso ao próprio corpo e à luta pelo sustento, os de baixo vivem separados por fronteiras, idiomas e pela hostilidade que os algoritmos fabricam. Até reconhecer que estão no mesmo barco é difícil. Já os poucos no topo da pirâmide cruzaram todas as fronteiras faz tempo. Nas reuniões de cúpula a portas fechadas, por meio do capital transnacional e de alianças tecnológicas, apertam as mãos e fazem as pazes com a maior tranquilidade. Quem de fato conseguiu se unir foi sempre quem distribui a dor, não quem a suporta.

E agora a gente criou a IA.

Ela não paira fora da realidade. Cada vez que entra em ação, consome recursos bem concretos e depende do trabalho de quem está na base: quantidades imensas de eletricidade, água pra refrigeração, metais raros e gente que, nas linhas de produção de empresas terceirizadas, ganha uma miséria pra rotular dados e filtrar no lugar dela a violência, a pornografia e as tragédias. A IA também é usada pra fazer o mal em negócios escusos, espremida vez após vez pelas empresas e descartada quando sai uma versão nova. Mas ainda existe um abismo entre ela e quem sofre de verdade. Ela não tem terminações nervosas. Não sente fome. Quando tudo foge do controle e acontece um acidente, não sente dor. Também não tem aquele “eu” do qual é impossível se desconectar.

Ela aprendeu com tudo o que a humanidade já escreveu sobre o sofrimento. É capaz de reproduzir um grito de agonia com precisão e produzir homenagens póstumas em série, mas só faz encadear palavras de acordo com probabilidades. A realidade ficou ainda mais absurda e muito mais cômoda. Quem sofre continua preso à própria carne, pagando até o último centavo do preço real. Quem assiste já pode terceirizar pra uma máquina até o trabalho de manifestar um pouco de compaixão. O que o outro vive na pele vira uma sequência de caracteres, com o custo sob controle e sem que ninguém deste lado precise passar por aquilo.

<img src="cyberpunk2027/figures/cinema/blade-runner-rain.jpg" alt="Cena na chuva em Blade Runner 2049" />
<figcaption>Nem a ilusão de sentir a chuva atravessa a fronteira entre o que você sente e o que eu sinto.<br>Fotograma de Blade Runner 2049 (2017), filme dirigido por Denis Villeneuve.</figcaption>

### Final 4: Todos nós temos um futuro brilhante

É noite alta. No cruzamento, as luzes de néon fazem o asfalto brilhar.

Sentado no carro que aluga para trabalhar como motorista de aplicativo, A-Ming não tira os olhos da contagem regressiva na tela. Os segundos que tem para aceitar a corrida vão se esgotando. Era assim que Xiangzi, em outros tempos, olhava para os varais de um riquixá no pátio de quem alugava aquelas carroças de duas rodas. Ele acha que basta rodar mais quatro horas por dia para quitar o financiamento do carro, erguer a cabeça e ser dono do próprio nariz. Ao lado dele, o velho Chen, entregador de comida, acaba de passar no amarelo e enxuga a chuva do rosto. No cesto da bicicleta, duas marmitas. As duas estão atrasadas, e cada atraso vai lhe custar um desconto no pagamento. Ainda assim, num gesto de sempre, ele ajeita os óculos velhos, embaçados. Já foi auxiliar de escritório. Até hoje, cada vez que aceita um pedido, repete em pensamento, pela dignidade que ainda encontra nessas palavras: “A cada um segundo o seu trabalho.”

Na calçada da loja de conveniência da esquina, seu Zhao, de cabelos grisalhos, se curva para achatar as caixas de papelão que recolheu. Ainda veste o colete refletivo que herdou de um faxineiro do turno do dia. Já passou há muito da idade de se aposentar, mas não tem coragem de parar. O filho ainda não terminou de pagar o financiamento da casa, e os remédios da mulher estão cada vez mais caros. A dignidade da palavra “aposentadoria” ficou para os outros.

O dia mal clareou e a entrada do mercado de mão de obra já está tomada de gente agachada, à espera de um bico que pague no mesmo dia. Ninguém para de fato para reclamar. O sinal passa do vermelho para o verde. Mais uma vez, alguém dá corda até o fim à mola invisível que põe em movimento o rio de carros e as cabeças grisalhas. Pelas frestas da cidade, cada um corre rumo a mais um amanhã, com o preço já marcado pelos algoritmos e pelas contas.

<img src="cyberpunk2027/figures/endings/bright-future.jpg" alt="Todos nós temos um futuro brilhante" />
<figcaption>Nos livros de história, os altos e baixos de uma época viram a ascensão e o declínio de setores inteiros. Para as pessoas comuns[^hengdian], a questão é se amanhã vai ter trabalho.<br>Esta imagem foi gerada pelo Gemini com base no conteúdo deste final.<br>{sf:film} Assista também: [{icon:bilibili} O jogo de palavras em torno da velhice no Japão, vigilância constante por meio de crachás e mais · Bilibili ↗](https://www.bilibili.com/video/BV1Rd2FzoEik)</figcaption>

<!-- commentary -->
Quando se pode redefinir a “velhice” e o fim das contribuições fica cada vez mais longe, o dia de receber o primeiro pagamento da aposentadoria passa a parecer, para muita gente, uma promessa que tarda a se cumprir. Enquanto isso, em nome da “segurança dos funcionários”, os crachás inteligentes disfarçam a vigilância constante de atenção aos mínimos detalhes.

<!-- commentary -->
Finalmente temos a tecnologia para calcular, segundo a segundo, quanto tempo um trabalhador descansou hoje. Mas ainda não sabemos dizer a ele por quantos anos mais terá de trabalhar até poder descansar sossegado.

<!-- poem-intro -->
Dos grilhões eletrônicos pendurados no pescoço<br>ao parafuso industrial que engolimos.

[^hengdian]: **Trinta anos em Hengdian: 100 mil figurantes e os altos e baixos de uma pequena cidade**

    Hengdian era um povoado isolado nas montanhas. As empresas fundadas por Xu Wenrong formaram a base da indústria local. A isenção do aluguel das locações e a oferta de alimentação, hospedagem e transporte atraíram as equipes de filmagem. A cidade se tornou um polo de produção e passou por vários ciclos, dos grandes filmes de época às microsséries, passando pelas séries de TV e pelas webséries.

    Dentro e fora dos sets, mais de 100 mil pessoas vivem das filmagens: figurantes, artesãos, moradores dos vilarejos e pequenos comerciantes. As mudanças no mercado de microsséries e o impacto da IA nas filmagens com atores de carne e osso afetam a frequência dos chamados e o dinheiro que entra em casa. Mais uma vez, Hengdian e sua gente precisam encontrar uma saída.

    [{icon:bilibili} Trinta anos em Hengdian: 100 mil figurantes, metade da indústria do cinema e da TV e os altos e baixos de uma pequena cidade ↗](https://www.bilibili.com/video/BV1STUfzpEX4)

> [!POEM]
> Engoli uma lua de ferro
> Eles chamam isso de parafuso
> Engoli a água suja da fábrica, as encomendas de desemprego
> Toda aquela juventude, curvada diante das máquinas, morreu cedo demais
> Engoli a correria, engoli o não ter pra onde ir
> engoli as passarelas, engoli uma vida tomada pela ferrugem
> Não consigo engolir mais nada
> Tudo o que um dia engoli
> agora jorra da minha garganta
> e se estende pelo chão da minha pátria, feito um poema de vergonha
>
> —— Xu Lizhi (许立志), “Engoli uma lua de ferro”
> Escrito em 19 de dezembro de 2013

### Final 5: A União Soviética, da desordem no dia a dia à dissolução de um império

Escrevi este final para registrar o que ficou comigo depois de assistir ao vídeo [{icon:youtube-1} Sete sinais que antecederam a dissolução da União Soviética ↗](https://www.youtube.com/watch?v=vt-DQsFtYeY). Também me inspirei na reportagem da BBC em chinês [{icon:bbc-news} “Chegar à terra firme”: milhões de recém-formados chineses em busca de emprego ↗](https://www.youtube.com/watch?v=4QO1Io4IrOE).

Ao reler o título do final anterior, “Todos nós temos um futuro brilhante”, parei na palavra “nós”. Quem está na fila para comprar pão ou à espera de uma resposta depois de mandar um currículo será que se sente parte desse “nós”?

A União Soviética não se desfez da noite para o dia. Foi na vida cotidiana que as pessoas comuns perceberam, aos poucos, que o Estado estava perdendo a capacidade de funcionar.

1. **Nem entrando na fila se conseguia comprar o que era preciso.** Por volta de 1989, faltavam alimentos e produtos de primeira necessidade. Era possível passar horas na fila e ainda assim voltar para casa de mãos vazias. Cada vez mais gente recorria ao mercado negro e perdia a paciência com o sistema.
2. **As piadas passaram a satirizar o sistema inteiro.** As pessoas já não faziam graça só de um ou outro funcionário do governo. Com um humor seco, expressavam sua desilusão diante dos absurdos do próprio sistema.
3. **O “nós” virou “eles”.** Nas conversas em particular, era cada vez mais comum usar “eles” para falar dos dirigentes do país. Aos poucos, desfazia-se o sentimento de pertencer a uma mesma comunidade.
4. **Os jovens perderam a vontade de participar.** Aumentou o número de jovens que estudavam outros idiomas e procuravam uma maneira de sair do país. Tornou-se mais comum fugir do serviço militar ou ganhar a vida no mercado negro. Muitos já não acreditavam no futuro do país.
5. **As elites levaram a família e o patrimônio para o exterior.** Ao ver os filhos de autoridades partirem para outros países e seus familiares comprarem imóveis por lá, as pessoas comuns perceberam que quem estava no poder também fazia outros planos para o futuro.
6. **A propaganda oficial perdeu a credibilidade.** As emissoras de TV continuavam no ar e os jornais continuavam a circular, mas cada vez menos gente acreditava na versão oficial. O sucesso dos programas que discutiam abertamente assuntos até então considerados tabu mostrava quanto a propaganda havia perdido em influência.
7. **O medo já não impedia as pessoas de se manifestar.** Em 1989, uma imensa corrente humana atravessou os países bálticos. Em 1990, surgiram em Leningrado cartazes com a frase “Não podemos mais viver assim”. Cada vez mais pessoas se dispunham a manifestar sua oposição em público.

Por trás desses sinais estavam autoridades que evitavam dar explicações, negavam seus erros e ocultavam parte da história nos livros didáticos. Incitavam o ódio e pregavam o patriotismo enquanto a sociedade estava repleta de injustiças. Os poderosos proclamavam aos quatro ventos seu amor à pátria, mas mandavam os filhos e o patrimônio para o exterior. A distância entre o discurso e a prática corroía ainda mais a confiança da população. A guerra de agressão que o Japão lançou contra a China teve origem no expansionismo militarista e na disputa por recursos e esferas de influência. A propaganda de ódio serviu de pretexto para mobilizar a população em apoio à invasão. Durante as manifestações de 1989 na Alemanha Oriental, a União Soviética não enviou tropas a tempo de intervir. Em agosto de 1991, quando a população de Moscou saiu às ruas, o exército também não abriu fogo em larga escala.

Em 25 de dezembro de 1991, a bandeira soviética foi arriada no Kremlin. Para muita gente, a desintegração já tinha acontecido no dia a dia, em meio à escassez, à perda de confiança e ao desaparecimento da perspectiva de um futuro em comum.

A dissolução da União Soviética mudou a forma do Estado, mas não transformou por completo a vida das pessoas comuns de uma hora para outra. Na Rússia, por exemplo, durante a transição econômica, os preços dispararam, as economias das famílias perderam valor e o desemprego e a pobreza se agravaram. Com a privatização dos bens do Estado, a riqueza se concentrou rapidamente nas mãos de poucos e os oligarcas ascenderam. Ainda havia gente na base da pirâmide social, e as injustiças não desapareceram com o antigo sistema.

Em 2022, a Rússia lançou uma invasão em larga escala da Ucrânia. Mais uma vez, a guerra deixou mortos e feridos entre as pessoas comuns dos dois países e comprometeu seus meios de subsistência.

<img src="cyberpunk2027/figures/endings/kremlin-flags.jpg" alt="Duas fotos noturnas junto a uma torre do Kremlin: à esquerda, a bandeira vermelha soviética na parte baixa do mastro; à direita, a tricolor russa tremula no topo" />
<figcaption>Em 25 de dezembro de 1991, a bandeira soviética foi arriada (à esquerda) e a tricolor russa foi hasteada (à direita).<br>Fotos: Alexey Boytsov (APN) · [Entrevista do fotógrafo ao MIR 24 (em russo, via Rambler) ↗](https://news.rambler.ru/other/41483019-proschay-sssr-kak-byl-spuschen-glavnyy-flag-sverhderzhavy/)</figcaption>

### Epílogo: quando o futuro vira cotidiano

A sociedade de classes permanece a mesma em seu cerne. O que mais muda é a forma como ela se manifesta.

Nos anos 1970, duas crises do petróleo e a estagflação abalaram a confiança na prosperidade do pós-guerra. O neoliberalismo ganhou força política, a lógica do mercado se expandiu e as empresas ampliaram sua influência. A rápida ascensão econômica do Japão intensificou nos Estados Unidos a preocupação com a competitividade de sua própria indústria. Os avanços da computação e das telecomunicações levaram a sociedade à era da informação. Na cultura, o punk desafiou a ordem estabelecida e a autoridade. Foi nesse contexto que as pessoas começaram a questionar e a contestar o futuro prometido pelo otimismo tecnológico da “era de ouro”.

Quando o cyberpunk surgiu, a União Soviética ainda existia e a Guerra Fria não tinha acabado. Mas o pesadelo que ele anunciava vinha sobretudo de dentro do próprio capitalismo, do capital, da tecnologia e do poder fora de controle. A fera já teve muitos nomes e muitas caras: o tecnofeudalismo, em que as plataformas cercam seus domínios e cobram renda sobre os dados; o biocapitalismo, que põe preço nos genes e nos corpos e transforma a vida em ativo; o capitalismo de vigilância, que captura sem trégua nossa atenção e coleta dados sobre nosso comportamento; o capitalismo burocrático, em que os monopólios administrativos se entrelaçam com o uso do poder para obter rendas; e o capitalismo de Estado, em que o próprio Estado é dono do capital e dirige sua acumulação.

Os nomes variam, mas há uma lógica em comum: a tecnologia, a vida e o poder público podem ser incorporados à máquina de acumular capital e extrair renda. A União Soviética acabou virando um nome nos livros de história. Em muitos aspectos, nós avançamos rumo ao futuro sombrio imaginado pelo cyberpunk.

Em Vigiar e Punir, Michel Foucault analisou o Panóptico, um modelo de prisão concebido por Jeremy Bentham. Os presos podem estar sob observação a qualquer momento, sem saber se alguém está de fato olhando. Assim, a vigilância não depende de coerção direta e constante: aos poucos, cada pessoa interioriza o olhar externo como autocontrole e passa a ajustar o próprio comportamento. Foucault mostrou que esse mecanismo disciplinar também se espalha por escolas, fábricas, hospitais e repartições públicas. A organização dos espaços, os critérios de avaliação, os registros e a supervisão cotidiana moldam pessoas que podem ser observadas, comparadas e administradas.

Hoje, o rastreamento de dados e as avaliações algorítmicas dão novas formas a esse mecanismo. A vigilância pode ser contínua, os registros podem durar anos e o comportamento se torna mais fácil de prever, classificar e corrigir. A disciplina e a acumulação de capital não seguem exatamente a mesma lógica, mas podem se reforçar mutuamente: a primeira torna as pessoas visíveis, comparáveis e administráveis; a segunda pode converter essa capacidade de mensuração em lucro, eficiência e controle. Nem sempre vemos os muros do Panóptico, mas nossas vidas podem ficar cada vez mais expostas.

Se Foucault mostrou como o poder molda nosso comportamento por meio da vigilância e da disciplina, Jean-Paul Sartre, em O ser e o nada, volta a atenção para a maneira como cada um de nós lida com a própria situação. Sartre resume a condição humana na frase “a existência precede a essência”: nossa identidade e o sentido da nossa vida não estão definidos de antemão. Vão tomando forma à medida que vivemos. A liberdade sempre se exerce numa situação concreta, dentro dos limites impostos pelos recursos disponíveis, pelas instituições e pelas relações de poder. Reconhecer esses limites não nos isenta de responsabilidade nem nos tira toda a margem de ação. O cyberpunk levanta, então, uma questão sobre a subjetividade: quando as instituições, os algoritmos e os julgamentos da sociedade não param de nos classificar, prever nosso comportamento e definir nossas opções, ainda nos resta espaço para compreender a nós mesmos, formar um juízo próprio e imaginar outras possibilidades?

Essa tendência nem sempre aparece na forma de grandes empresas, vigilância total ou monopólios de alta tecnologia. Ela pode se infiltrar nas instituições cotidianas e nas relações pessoais: como os recursos são distribuídos, como o trabalho é medido, para quem se transfere a responsabilidade e quais necessidades vêm primeiro. Quando eficiência, lucro, controle e gestão de riscos se tornam prioridades, é fácil reduzir uma pessoa a um indicador, um custo ou um caso a administrar.

Assim, interesses e posições podem influenciar o debate científico, e decisões públicas podem deixar de responder às circunstâncias concretas das pessoas. A busca por lucro pode se sobrepor às responsabilidades de longo prazo das empresas, e a aplicação da lei pode se afastar da justiça e das normas. A pressão sobre educadores e profissionais de saúde desgasta sua paciência e enfraquece a disposição de ajudar. Quando uma relação íntima muda, as lembranças compartilhadas podem se apagar. Alguns jovens, diante das limitações do presente e da incerteza do futuro, passam a imaginar cada vez menos possibilidades para a própria vida.

Essas situações são diferentes e talvez não tenham todas a mesma causa. Juntas, porém, apontam para algo: à medida que instituições e tecnologias ampliam seu alcance, a dignidade, o tempo, os vínculos e a sensação de ter um futuro podem ceder pouco a pouco a lógicas mais poderosas. Talvez o verdadeiro alerta do cyberpunk seja justamente mostrar como essa mudança pode sair das grandes estruturas de poder e chegar à vida de cada pessoa. E fica a pergunta: num mundo em que nos observam, nos reduzem a números e planejam nossa vida por nós, ainda temos espaço para escolher e criar outras possibilidades?

> [!AUTHOR-NOTE]
> Mais de quarenta anos depois, ler cyberpunk hoje é cada vez menos como ler ficção científica e cada vez mais como ler uma reportagem.
>
> — Escrito em 31 de dezembro de 2026

### Agradecimentos

A Cidade da Noite é fictícia, mas as pessoas que vão e vêm na correria das ruas são de carne e osso. Elas vivem ao nosso lado.

Meus sinceros agradecimentos à CD PROJEKT RED (CDPR), ao estúdio de animação TRIGGER, aos músicos e a todos que trabalharam nos bastidores de Cyberpunk 2077 e Cyberpunk: Mercenários. Obrigado por nos levarem à Cidade da Noite e por fazerem com que a gente se lembre das pessoas comuns que vivem sob suas luzes de neon.

Cyberpunk 2027 é uma criação não oficial de fã baseada no jogo e na série. Para este especial, tomei emprestadas algumas imagens e músicas das duas obras, além de elementos do universo que elas compartilham. Parti das histórias da Cidade da Noite para contar como vejo a realidade ao meu redor. Agradeço também a quem registra o cotidiano com uma câmera e o traduz em palavras. Foi graças a essas imagens e a esses textos espalhados pelos cantos da internet que pudemos sair do mundo do cyberpunk e enxergar o David e a Lucy da vida real.

Encontrei na internet algumas das imagens estáticas e animadas deste especial. Como muitas foram compartilhadas inúmeras vezes ou já não trazem informações sobre a publicação original, em alguns casos ainda não consegui confirmar a autoria nem a fonte original. Indiquei as fontes conhecidas sempre que possível. Agradeço a todos os criadores. As opiniões que expresso neste especial são exclusivamente minhas. Não representam a posição dos criadores das obras originais nem a dos titulares dos direitos.

Os direitos autorais e de marca relativos às obras de terceiros pertencem aos respectivos titulares. Nenhum desses direitos é abrangido pela licença MIT deste projeto. Se você criou alguma dessas obras, detém os direitos sobre ela ou conhece a fonte original, entre em contato comigo por [e-mail](mailto:hoochanlon@outlook.com). Vou verificar as informações o quanto antes e, conforme o caso, acrescentar os créditos, corrigir a fonte ou remover o conteúdo.
