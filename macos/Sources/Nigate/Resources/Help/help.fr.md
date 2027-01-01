# Guide de Nigate

## Chapitre 1. Prise en main

Commencez par le rôle de Nigate et les risques, puis vérifiez que les dépendances sont prêtes.

### Présentation et précautions d’emploi

Nigate est une app native pour macOS, développée avec Swift et SwiftUI. Les services de gestion des disques de macOS lui permettent de détecter les volumes NTFS. Par défaut, Nigate utilise `ntfs-3g` avec macFUSE pour les monter en lecture et en écriture.

| Moteur de montage | Système | Prérequis |
| --- | --- | --- |
| ntfs-3g (compatibilité), par défaut | macOS 14+ | macFUSE et `ntfs-3g` ; `fswatch` est facultatif. |
| FSKit (expérimental) | macOS 15.4+ | Dans la version actuelle, l’option est grisée et ne peut pas être sélectionnée. La signature de l’app ne contient pas le droit requis par FSKit. |

FSKit ne change que la méthode de montage. La réparation et le formatage peuvent toujours nécessiter des outils externes.

> [!IMPORTANT]
> Le montage, la réparation et le formatage peuvent affecter les données du disque. Sauvegardez d’abord vos fichiers importants. Pendant les transferts, ne débranchez pas le disque et ne forcez pas la fermeture de l’app. `ntfsfix` ne corrige qu’un nombre limité de problèmes liés au système de fichiers NTFS et ne remplace pas l’utilitaire `chkdsk` de Windows.

L’app ne désactive pas Gatekeeper et ne modifie pas les réglages de sécurité globaux. Lorsque vous installez MacFUSE ou une extension système, suivez les instructions de macOS et assurez-vous que le programme d’installation provient d’une source fiable.

Avec le mode **Par mot de passe (par défaut)**, Nigate reçoit votre mot de passe administrateur et le transmet à macOS pour vérification. En mode **Par le système**, macOS vérifie directement votre identité et Nigate ne reçoit pas votre mot de passe. Ce mode n’est pas disponible dans les versions compilées à partir du code source ou signées ad hoc.

### Première utilisation et dépendances

1. Dans **Dépendances système**, cliquez sur **Vérifier les dépendances**. Pour le moteur par défaut, cliquez sur **Installer les dépendances** et suivez les indications de Terminal et de macOS pour ajouter les composants manquants, dont les Xcode Command Line Tools et Homebrew si nécessaire.
2. Après l’installation ou l’autorisation de l’extension macFUSE, cliquez de nouveau sur **Vérifier les dépendances**. Vérifiez que `ntfs-3g` et macFUSE sont prêts. Dans la version actuelle, passez l’étape consacrée à FSKit au chapitre 2.
3. Branchez le disque, cliquez sur **Actualiser** dans **Périphériques NTFS** et vérifiez le nom et l’identifiant du volume. Pour écrire sur un volume en lecture seule, cliquez sur **Lecture et écriture** et autorisez l’opération à l’invite.

## Chapitre 2. Préparer le Mac

> [!IMPORTANT]
> Les captures d’écran et l’animation de ce chapitre illustrent d’anciennes versions. Ce ne sont pas des instructions d’installation. Ne reproduisez ni les commandes ni les réglages de sécurité illustrés.

### Rechercher les mises à jour

Vous pouvez vérifier si une nouvelle version de Nigate est disponible de trois façons :

- **Barre des menus :** en haut de l’écran, choisissez « Nigate → Rechercher les mises à jour ».
- **À propos :** cliquez sur {sf:info.circle} en haut à droite de la fenêtre principale, puis sur « Rechercher les mises à jour ».
- **Barre de titre :** cliquez sur l’**icône de Nigate** en haut à gauche de la fenêtre principale et maintenez le bouton enfoncé environ 3,5 secondes. Lorsque l’icône commence à changer de couleur, attendez que la recherche démarre avant de relâcher le bouton. Un clic prolongé sur le nom de l’app n’a aucun effet.

Nigate vous indique si votre version est à jour. Si une mise à jour est disponible, consultez les notes de version dans le panneau de mise à jour, puis procédez ainsi :

1. Choisissez GitHub pour un téléchargement direct ou GH-Proxy pour passer par un proxy tiers, puis cliquez sur « Télécharger la mise à jour ». Si vous changez de source, le téléchargement reprend depuis le début. Vous pouvez fermer le panneau sans interrompre le téléchargement. Cliquez sur l’indicateur de progression dans la barre de titre pour le rouvrir.
2. Nigate vérifie le fichier DMG correspondant à votre édition et l’enregistre dans le dossier Téléchargements. « Ouvrir le DMG » ouvre l’image disque sans quitter ni remplacer Nigate.
3. Attendez la fin des transferts de fichiers et des opérations sur les disques, puis quittez Nigate avec `⌘Q`. Sauvegardez l’ancienne version et faites glisser la nouvelle depuis l’image disque vers le dossier Applications.

La comparaison avec la somme de contrôle SHA-256 fournie par GitHub ne suffit pas à confirmer l’identité de l’éditeur. La vérification de la signature de la version ne vaut pas notarisation par Apple. Consultez les [conseils d’Apple pour ouvrir des apps en toute sécurité](https://support.apple.com/fr-fr/102445).

### Nigate ne s’ouvre pas

Vérifiez la provenance de l’app. Si la source n’est pas fiable ou si macOS signale que l’app est endommagée, arrêtez-vous. Téléchargez à nouveau Nigate depuis la page officielle des versions et vérifiez le téléchargement. Si l’alerte persiste, ne forcez pas l’ouverture.

![](images/1.jpg)

Si macOS indique seulement qu’il ne peut pas vérifier le développeur et que vous avez confirmé la fiabilité de l’app, ouvrez **Réglages Système → Confidentialité et sécurité** après la première tentative d’ouverture. Si l’option **Ouvrir quand même** apparaît, utilisez-la uniquement pour Nigate. Laissez Gatekeeper activé.

![](images/2.jpg)

![](images/3.jpg)

![](images/4.jpg)

### Autoriser l’extension macFUSE

Si macOS bloque l’extension à l’installation, vérifiez que la source du programme d’installation et le développeur correspondent à ceux de la version officielle. Suivez alors les instructions actuelles de macOS pour autoriser cette extension. Enregistrez votre travail avant tout redémarrage demandé.

![](images/5.jpg)

![](images/6.jpg)

![](images/7.jpg)

#### Sécurité au démarrage sur les Mac avec puce Apple

**Le mode « Sécurité réduite » ne désactive pas la protection de l’intégrité du système (SIP) et ne fait pas partie de l’installation normale de Nigate.** Si votre version de macFUSE exige réellement le chargement d’une extension du noyau, consultez les consignes officielles d’Apple et de macFUSE pour déterminer s’il faut modifier la politique de sécurité au démarrage. Laissez la SIP activée.

![](images/8.jpg)

![](images/9.gif)

![](images/10.jpg)

![](images/11.jpg)

![](images/12.jpg)

![](images/13.jpg)

**Ces anciens écrans de récupération de macOS servent uniquement de repères. Ne reproduisez pas ces réglages.**

![](images/14.jpg)

![](images/15.jpg)

![](images/16.jpg)

![](images/17.jpg)

### Activer l’extension FSKit de Nigate (versions autorisées uniquement)

Ignorez cette étape dans la version actuelle. FSKit reste indisponible même si vous activez l’extension.

Si votre version de Nigate est signée avec le droit requis par FSKit et que vous utilisez macOS 15.4 ou une version ultérieure, ouvrez **Réglages Système → Général → Ouverture et extensions → Extensions de système de fichiers**. Activez **Nigate**, revenez dans l’app et cliquez sur **Vérifier les dépendances**. Attendez que l’état de FSKit passe à **Disponible**, puis choisissez **Réglages → Expérimental → Moteur de montage → FSKit**.

![](images/18.jpg)

## Chapitre 3. Comprendre les disques

**Deux fiches de volume ne correspondent pas forcément à deux périphériques.** Par exemple, `Untitled` (`disk6s2`) et `Untitled 1` (`disk6s3`) se trouvent sur le même disque externe, `disk6`. Pour désactiver temporairement le premier volume, choisissez « Démonter ». Pour débrancher le disque, choisissez « Éjecter » : les deux volumes seront démontés ensemble.

### Du périphérique aux fichiers : comment lire une fiche ?

| Terme | Exemple | Signification |
| --- | --- | --- |
| Périphérique (disque entier) | `disk6` | Ici, le disque externe que vous branchez au Mac. Il peut contenir plusieurs partitions. |
| Table de partition | GPT | Indique les partitions présentes sur le disque, leur emplacement et leur taille. |
| Partition | `disk6s2` | Une partie de l’espace du disque, ici la deuxième partition. |
| Système de fichiers | NTFS | Détermine comment les fichiers et les dossiers sont organisés dans cet espace. Parmi les autres formats courants figurent exFAT et APFS. |
| Volume | `Untitled` | Un espace de stockage que vous pouvez monter séparément pour y enregistrer des fichiers. Ici, c’est le volume NTFS de la deuxième partition. |
| Nom du volume | `Untitled` | Le nom affiché pour le volume. Vous pouvez le modifier. Plusieurs volumes peuvent porter le même nom. |
| Identifiant | `disk6s2` | Le code que macOS utilise actuellement pour distinguer les disques ou les partitions. La fiche indique celui de la partition ou du disque qui contient le volume. |
| Point de montage | `/Volumes/Untitled` | Le chemin qui donne accès aux fichiers une fois le volume monté. Après le démontage, le volume et ses fichiers restent sur le disque. |

**Monter un volume**, c’est permettre à macOS de l’intégrer à l’arborescence des dossiers pour que vous puissiez l’ouvrir dans le Finder. Un volume monté peut être en lecture seule ou en lecture et écriture. « Démonté » ne signifie ni que le volume est en lecture seule ni que le périphérique est débranché.

**Vérifiez le format** dans Utilitaire de disque. Les volumes APFS et exFAT n’ont pas de fiche, car ils ne sont pas au format NTFS. **Ne formatez pas un disque dans le seul but de le faire apparaître dans Nigate.**

### Que signifient /dev/disk4, disk4s1 et disk4s2 ?

| Notation | Signification |
| --- | --- |
| `disk4`, `/dev/disk4` | Le premier est l’identifiant du disque entier, le second est le chemin du périphérique dans le système. Le `4` est un numéro attribué par macOS, pas celui du port USB. |
| `disk4s1` | Sur un disque partitionné de façon classique, `s1` désigne la partition nº 1. Il peut s’agir de la partition système EFI, qui ne contient généralement pas de fichiers personnels. |
| `disk4s2`, `/dev/disk4s2` | La partition nº 2 du même disque et son chemin. `s2` ne signifie pas « deuxième volume NTFS » et n’indique pas le type de système de fichiers. |
| `/dev/disk6 (external, physical)` | Un autre disque. `external` signifie « externe » et `physical`, « physique ». Les précisions entre parenthèses ne font pas partie du chemin. |

Les chemins sous `/dev/` désignent des disques ou des partitions. Pour ouvrir vos fichiers, passez par le point de montage sous `/Volumes/`. **Les numéros ne sont pas permanents.** Après un débranchement suivi d’un rebranchement ou un redémarrage du Mac, `disk4` peut devenir `disk6`. Un autre périphérique peut alors reprendre l’ancien numéro.

Il n’y a pas toujours un volume par partition. Un volume NTFS peut occuper tout un disque non partitionné. À l’inverse, plusieurs volumes peuvent partager l’espace d’un même conteneur APFS. Si la mention `synthesized` apparaît, il s’agit d’un disque logique créé par macOS. Son numéro seul ne permet pas de savoir à quel disque physique il correspond.

### Comment vérifier si deux volumes se trouvent sur le même disque ?

**Dans Utilitaire de disque :** choisissez Présentation > Afficher tous les appareils, puis déployez le disque externe. Vérifiez si les deux volumes figurent sous le même périphérique de premier niveau. Vérifiez aussi le modèle et la capacité totale du disque. La fiche indique la capacité du volume, qui peut différer de celle du disque entier.

**Dans Terminal :** exécutez `diskutil list`. Cette commande affiche des informations sans modifier le disque. Voici un exemple simplifié. Les numéros et les capacités peuvent être différents sur votre Mac.

```text
/dev/disk6 (external, physical):
   #: TYPE                  NAME         SIZE       IDENTIFIER
   0: GUID_partition_scheme             *128.0 GB   disk6
   1: EFI                   EFI           209.7 MB  disk6s1
   2: Microsoft Basic Data  Untitled       70.0 GB  disk6s2
   3: Microsoft Basic Data  Untitled 1     57.8 GB  disk6s3
```

1. Dans la colonne `IDENTIFIER`, tout à droite, repérez `disk6s2`, l’identifiant indiqué sur la fiche. Remontez jusqu’à l’en-tête : `disk6s2` et `disk6s3` figurent tous deux sous `/dev/disk6`. En revanche, `disk5s2` appartient à un autre disque. Même si le nom est identique, ce n’est pas le même volume.
2. La ligne `0` indique le schéma de partition et la capacité totale du disque, pas un volume supplémentaire. La ligne `1` correspond à la partition système EFI, qui ne figure généralement pas dans la liste des volumes NTFS.
3. `Microsoft Basic Data` désigne un type de partition. Cette mention ne suffit pas à confirmer que le volume est au format NTFS. Exécutez `diskutil info disk6s2` en remplaçant `disk6s2` par votre identifiant. Consultez `Part of Whole` (disque auquel appartient la partition, ici `disk6`), `File System Personality` (système de fichiers) et `Mount Point` (point de montage). Cette commande aussi se limite à lire les informations.

### Quand vous sélectionnez un volume, que se passe-t-il pour les autres ?

Supposons que vous utilisiez la fiche de `Untitled` (`disk6s2`). L’autre volume s’appelle `Untitled 1` (`disk6s3`).

| Votre objectif | Commande | Effet |
| --- | --- | --- |
| Modifier l’accès en écriture | Lecture et écriture / Repasser en lecture seule | Seul le mode de montage du volume sélectionné change. L’autre volume n’est pas modifié. |
| Désactiver temporairement un volume | Démonter | Seul `Untitled` est démonté. Vous pouvez continuer à utiliser `Untitled 1`. Le périphérique reste branché. |
| Débrancher le disque | Éjecter | Tous les volumes de `disk6` sont démontés ensemble. Fermez d’abord les fichiers et attendez la fin des transferts. Ne débranchez le disque qu’une fois l’éjection confirmée. |
| Effacer tout le disque | Formater | Nigate recrée la table de partition de `disk6`. **Toutes les partitions et toutes les données sont effacées sans possibilité d’annuler l’opération.** Sauvegardez d’abord les fichiers importants de l’ensemble du disque. |

**Les fenêtres Éjecter et Formater listent les partitions de données détectées sur le même disque et leurs formats, lorsqu’ils sont reconnus.** Avant de confirmer, vérifiez l’identifiant du disque entier dans le titre et les noms des volumes en dessous. Pour démonter un seul volume, annulez et choisissez **Démonter**. **Si vous voulez formater une seule partition, vous devez annuler.** Utilisez ensuite Gestion des disques dans Windows et vérifiez soigneusement la partition sélectionnée.

### Partitions mixtes

Un disque peut contenir à la fois des partitions de données NTFS et d’autres formats. Par exemple, `disk5` contient Ventoy (disk5s1 · ExFAT) et SanDisk (disk5s2 · NTFS). Les partitions réservées telles qu’EFI ne rendent pas à elles seules un disque mixte.

`Windows_NTFS` est un type de partition. Pour vérifier le système de fichiers réel, consultez le champ **File System Personality** dans la sortie de `diskutil info` pour chaque partition.

Seuls les volumes NTFS ont une fiche d’actions, donc ici seul SanDisk en a une. Le cadre commun et le badge `disk5` regroupent les fiches par disque physique. Le badge **ExFAT** désigne une autre partition du même disque (Ventoy), pas le format ni les droits d’accès de SanDisk. Lorsque le groupe est réduit, l’espace utilisé ne compte que les volumes NTFS.

Passer en **Lecture et écriture** ou choisir **Démonter** n’affecte que SanDisk. **Éjecter** déconnecte tout le périphérique, y compris Ventoy. **Formater efface définitivement toutes les partitions et données de `disk5`, y compris les partitions absentes de la liste. Sauvegardez d’abord l’ensemble du disque.** Dans les deux fenêtres, vérifiez que la cible est le disque entier (`disk5`), et non une partition comme `disk5s2`.

### Quelle est la différence entre mémoire vive et stockage ? <!-- toc: Mémoire vive et stockage -->

L’espace disponible indiqué sur la fiche d’un volume dans Nigate correspond à **la place qu’il reste sur ce volume pour vos fichiers**, et non à la mémoire vive disponible sur votre Mac. Lorsque vous ouvrez une photo, l’app la traite en mémoire vive. Enregistrez vos modifications sur un disque externe, quittez l’app, puis éjectez le disque. Vous pourrez rouvrir la photo modifiée la prochaine fois que vous brancherez le disque.

<!-- carousel -->
![La mémoire vive (RAM) sert d’espace de travail temporaire, tandis que le disque conserve les fichiers à long terme](images/19.jpg)
![Comparaison de la vitesse, de la capacité et de la durabilité des disques durs (HDD), des SSD SATA, des SSD M.2 NVMe et des disques externes](images/20.jpg)
![Usages et débits typiques des disques WD Green, WD Blue, WD Black, WD Red et WD Purple](images/21.jpg)
![Guide d’achat des SSD : classement des marques et comparaison des types de mémoire flash NAND](images/22.jpg)

| Critère | Mémoire vive (RAM) | Stockage (SSD / HDD) |
| --- | --- | --- |
| **Rôle** | Contient temporairement les programmes et les données utilisés par le processeur | Conserve le système, les apps et les fichiers à long terme |
| **Hors tension** | Les données sont perdues | Les données enregistrées sont conservées |
| **Vitesse de lecture et d’écriture** | Temps d’accès généralement de l’ordre de la nanoseconde | Les SSD NVMe peuvent atteindre plusieurs milliers de Mo/s en lecture et en écriture séquentielles. Les HDD sont généralement plus lents. |
| **Capacités courantes** | 16 Go, 32 Go | 512 Go, 1 To, 2 To ou plus |
| **Effet principal** | Fluidité lorsque plusieurs apps fonctionnent en même temps | Vitesse de démarrage et de chargement, nombre d’apps et de fichiers que le disque peut contenir |
| **Types courants** | Barrettes DDR4 ou DDR5, ou mémoire intégrée à la carte mère | SSD M.2 NVMe, SSD SATA, disque dur mécanique (HDD) |

### Que signifient les couleurs des disques durs ? <!-- toc: Couleurs des disques WD -->

Western Digital (WD) utilise des couleurs pour distinguer ses gammes de produits. Elles n’ont aucun lien avec les voyants d’état de Nigate. **L’étiquette indique l’usage prévu du disque. La fiche du volume vous indique si vous pouvez actuellement y écrire.**

| Gamme | Orientation | Vitesse de rotation courante | Charge de travail | Usages typiques | Prix relatif |
| --- | --- | --- | --- | --- | --- |
| **WD Green** | Économies d’énergie | Environ 5 400 tr/min | Utilisation légère et occasionnelle | Données rarement consultées, téléchargements | Bas |
| **WD Blue** | Usage domestique polyvalent | 5 400 ou 7 200 tr/min | Lectures et écritures quotidiennes | Ordinateurs personnels, bureautique | Bas |
| **WD Red / Red Plus / Red Pro** | NAS | Environ 5 400 à 7 200 tr/min | Fonctionnement en continu, optimisé pour le RAID | NAS à plusieurs baies, notamment Synology et QNAP | Moyen à élevé |
| **WD Black** | Hautes performances | Généralement 7 200 tr/min | Lecture et écriture fréquentes de fichiers volumineux | Jeux, montage vidéo, stations de travail | Élevé |

Le WD Purple, présenté sur la troisième image du carrousel ci-dessus, est conçu pour l’écriture en continu, notamment pour les enregistrements de vidéosurveillance. Les vitesses et les prix sont donnés à titre indicatif. La vitesse de rotation et la durée de la garantie dépendent du modèle. **La couleur seule ne permet pas d’estimer la durée de vie d’un disque dur.**

## Chapitre 4. Interface et états

La barre de titre, la barre des menus et les fiches de volume partagent les mêmes icônes et couleurs.

### Œil cybernétique

Dans la barre d’outils en haut de la fenêtre, cliquez sur {icon:cyber-eye} **Œil cybernétique** pour ouvrir les **Réglages de l’arrière-plan**. Pour appliquer ce thème, sélectionnez dans **Arrière-plans intégrés** la scène de nuit encadrée en bleu ci-dessous. Pour utiliser votre propre image ou vidéo comme arrière-plan, cliquez sur **Ajouter une image ou une vidéo**.

![](images/cyber-eye.jpg)
<figcaption>Les fonds d’écran intégrés aux premières versions proviennent d’une vidéo de [{icon:bilibili} @保安队长叶大宝 ↗](https://www.bilibili.com/video/BV1pSkmzYE1e) et de ses commentaires.</figcaption>

### Guide des icônes

**Navigation**

<!-- icon-grid -->
- {sf:puzzlepiece.extension} Dépendances
- {sf:externaldrive} Périphériques NTFS
- {sf:questionmark.circle} Aide
- {sf:gearshape} Réglages

**Barre de titre**

<!-- icon-grid -->
- {sf:cup.and.saucer.fill} Blocage de la veille
- {sf:lock.shield} Protection de l’état
- {sf:power} Quitter
- {sf:heart.fill} Soutien
- {icon:cyber-eye} Œil cybernétique
- {sf:info.circle} À propos
- {sf:sun.max.fill} Apparence claire
- {sf:moon.fill} Apparence sombre

Cliquez sur la tasse pour faire défiler les modes de blocage de la veille. Pour activer ou désactiver la protection de l’état, faites un appui long sur le bouclier ou faites-le glisser.

**Pastille d’état** : le petit indicateur à côté du titre.

<!-- status-legend -->
- {sf:circle.fill:green} Vert : tous les volumes montés en lecture et écriture
- {sf:circle.fill:orange} Orange : tous les volumes montés en lecture seule
- {sf:circle.fill:gray} Gris : rien n’est monté (aucun volume NTFS reconnu ou tous démontés)
- {sf:circle.fill:red} Rouge : dépendance essentielle manquante (barre de titre uniquement ; l’icône de la barre des menus ne devient pas rouge pour cela)

Plusieurs états apparaissent en segments de largeur égale de gauche à droite : vert, orange, puis gris, quel que soit le nombre de volumes. La coloration de l’icône de la barre des menus est décrite à la section suivante.

**Actions sur les périphériques**

<!-- icon-grid -->
- {sf:arrow.clockwise} Actualiser
- {sf:externaldrive} Monter
- {sf:pencil} Lecture et écriture
- {sf:eye} Rétablir la lecture seule
- {sf:eject} Démonter le volume
- {sf:externaldrive.badge.xmark} Éjecter tout le périphérique
- {sf:wrench.and.screwdriver} Réparer
- {sf:character.cursor.ibeam} Renommer
- {sf:internaldrive} Formater tout le disque

Chaque icône d’action a un libellé. L’icône du disque et le libellé d’état sur chaque fiche sont verts en lecture et écriture, orange en lecture seule et gris si le volume n’est pas monté.

### Indicateur d’état dynamique

Dans la barre des menus, l’icône de Nigate change de couleur selon l’état de montage des disques. Les couleurs forment des bandes de même largeur sur l’icône, de gauche à droite, dans le même ordre que les pastilles de la barre de titre. Lors de la lecture, de l’écriture ou de la suppression de données, la bande correspondante s’éclaircit et s’assombrit progressivement. Cliquez sur l’icône pour ouvrir la liste des volumes. Fermer la fenêtre principale laisse l’application dans la barre des menus.

Si vous désactivez l’option **État dynamique dans la barre des menus** dans **Réglages → État et indications** ou si la liste ne contient encore aucun volume NTFS, l’icône conserve sa couleur d’origine. Avec **Réduire les animations** dans Accessibilité, l’icône change encore de couleur, mais ne pulse plus.

- **Blanc** : tous les volumes montés sont en lecture et écriture, et aucun transfert n’est en cours.
- **Pulsation verte** (blanc vers vert) : un volume en lecture et écriture lit, écrit ou copie.
- **Orange** : tous les volumes montés sont en lecture seule. Une activité sur un volume en lecture seule fait pulser la bande orange du clair au sombre ; elle ne devient pas verte.
- **Gris** : aucun volume NTFS n’est monté.
- **Bandes vert / orange / gris** : plusieurs états de montage se partagent des segments égaux de gauche à droite, quel que soit le nombre de volumes. Les bandes actives pulsent.
- **Pulsation rouge** (blanc vers rouge) : des fichiers sont en cours de suppression. Si un transfert a lieu en même temps, l’icône est verte à gauche et rouge à droite, et les deux bandes pulsent. Le rouge de la barre de titre signale une dépendance essentielle manquante ; ce n’est pas le rouge de la barre des menus.

### Anneau de progression

Pendant le montage, la copie ou le démontage, Nigate affiche la progression dans la fenêtre principale et un petit arc tourne autour de l’ouverture de l’icône dans la barre des menus.

Dans **Réglages → État et indications**, l’option **Anneau de progression dans la barre des menus** est activée par défaut. La désactiver masque uniquement l’arc, sans affecter l’affichage de la progression dans la fenêtre principale, l’indicateur d’activité du disque ni l’opération elle-même.

Le formatage fonctionne un peu différemment :

- Après **Formater**, **l’anneau apparaît dès que la confirmation s’affiche**. Le disque n’est pas encore effacé ; l’anneau indique seulement que Nigate attend la confirmation.
- Si vous annulez, fermez la boîte de dialogue ou la fenêtre, l’anneau s’arrête. Si les notifications et les avis d’annulation de la Dynamic Island sont activés, le nom de l’opération annulée apparaît brièvement en haut de la fenêtre. Cet avis confirme seulement que vous avez fermé la demande de confirmation. Il n’annule aucune action déjà exécutée.
- Après confirmation, l’anneau reste jusqu’à la fin du formatage du disque entier.

## Chapitre 5. Utiliser la liste des volumes

Lorsque vous branchez un disque NTFS, Nigate l’analyse et répertorie les volumes reconnus dans **Périphériques NTFS**. Chaque fiche indique le nom du volume, son identifiant, son point de montage, son espace disponible et sa capacité totale. Cliquez sur **Actualiser** pour relancer l’analyse. Les commandes groupées permettent de monter plusieurs volumes, de les repasser en lecture seule ou de les démonter, selon les opérations disponibles. L’éjection concerne toujours des disques entiers.

**Groupe replié** : seuls les volumes NTFS comptent dans le nombre de volumes et l’espace utilisé. Replier ou déplier le groupe ne change pas la portée des actions. **Tout éjecter déconnecte tous les volumes de chaque disque concerné, même ceux qui ne sont pas au format NTFS.** Enregistrez vos fichiers et attendez la fin des transferts.

### Signification des actions

- **Lecture seule** : vous pouvez lire les fichiers, mais pas les modifier. Le démarrage rapide ou la mise en veille prolongée de Windows peuvent laisser le système de fichiers dans un état qui ne permet pas de l’utiliser en toute sécurité. Arrêtez complètement Windows avant de rebrancher le disque sur votre Mac.
- **Lecture et écriture** : fermez les apps qui utilisent le volume, puis autorisez l’opération à l’invite. Nigate remonte le volume avec le moteur choisi. Si le montage avec FSKit échoue, Nigate ne passe pas automatiquement à `ntfs-3g`.
- **Repasser en lecture seule** : le moteur actuel remonte le volume en lecture seule, sans le réparer ni annuler les écritures déjà effectuées.
- **Démonter** : le système de fichiers est démonté, mais le périphérique reste connecté. Actualisez la liste des périphériques pour pouvoir remonter le volume.
- **Éjecter** : Nigate demande à macOS d’éjecter le périphérique. Attendez que macOS confirme la réussite de l’opération avant de le débrancher. Fermez au préalable les apps qui utilisent le disque.
- **Réparer** : sauvegardez d’abord vos données, car la réparation peut entraîner leur perte. Avec l’autorisation d’un administrateur, Nigate démonte le volume, ce qui interrompt les lectures et écritures en cours, puis effectue des réparations de base avec `ntfsfix`. En cas de succès, le volume est toujours remonté en lecture seule. Pour écrire, activez manuellement **Lecture et écriture**. En cas d’échec, notez l’erreur et évitez les tentatives répétées si vos données sont importantes.
- **Renommer** : saisissez un nouveau nom de volume. Nigate démonte le périphérique, met à jour l’étiquette NTFS et le nom de la partition, puis rétablit le mode précédent (lecture seule ou lecture et écriture). Le nom doit comporter de 1 à 32 caractères et ne peut contenir aucun des caractères suivants : `\\ / : * ? " < > |`. Ne transférez pas de fichiers pendant cette opération.

### Différence entre démonter et éjecter

| Action | Montage du système de fichiers | Connexion du périphérique | Pour le réutiliser |
| --- | --- | --- | --- |
| Démonter | Système de fichiers démonté | Le périphérique reste connecté | Actualisez la liste, puis remontez le volume |
| Éjecter | Système de fichiers démonté lors de l’éjection | Nigate demande au système de déconnecter le périphérique | Rebranchez le périphérique |

Démonter un volume ne suffit pas pour débrancher un disque en toute sécurité. Cliquez sur **Éjecter** et attendez la confirmation avant de débrancher le disque.

### Formatage

Le formatage efface toutes les partitions et toutes les données du disque entier. Cette opération est irréversible. Nigate recrée une table de partition GPT et un système de fichiers NTFS sur l’ensemble du disque. L’app ne se contente pas d’effacer le volume sélectionné. Sauvegardez d’abord vos données, puis vérifiez que vous avez sélectionné le bon disque et que sa capacité correspond à celle attendue.

Par mesure de sécurité, le formatage n’est autorisé que si macOS confirme que la cible est un disque physique externe entier et qu’il ne s’agit ni du disque de démarrage, ni d’un disque interne, virtuel ou synthétisé, ni d’une image disque. Les informations sur le périphérique, les partitions et le protocole doivent être complètes et cohérentes. Toute information manquante, inconnue ou contradictoire bloque le formatage. Pendant le formatage, ne débranchez pas le disque, n’éteignez pas le Mac et ne forcez pas la fermeture de l’app.

### Montage automatique en lecture et en écriture

Nigate analyse les volumes même si la fenêtre est fermée. Vérifiez l’opération si macOS demande une autorisation d’administrateur.

| État du volume NTFS | Montage automatique |
| --- | --- |
| Monté en lecture seule | Nigate tente de le remonter en lecture et en écriture. |
| Déjà accessible en écriture ou non monté | Nigate l’ignore sans changer son état. |
| Retour manuel en lecture seule ou réparation manuelle réussie | Le volume reste en lecture seule pour cette connexion, sauf si vous choisissez **Lecture et écriture**. |

## Chapitre 6. Réglages de l’app

Ouverture à la connexion, langue, apparence et gestion de la veille se règlent ici.

### Réglages

Dans **Général**, choisissez la langue de l’interface et réglez les options **Ouvrir avec la session** et **Onglet à ouvrir au lancement**.

Dans **État et indications**, les **Notifications de la Dynamic Island** affichent la progression en haut de la fenêtre principale. Elles indiquent le nombre d’éléments traités sur le total du lot et résument les tâches simultanées. Les erreurs s’affichent en priorité avec le nom des volumes concernés. Les messages de réussite rapprochés sont regroupés.

**Afficher les annulations dans la Dynamic Island** est désactivé par défaut et nécessite ces notifications pour indiquer brièvement l’opération annulée. **Anneau de progression dans la barre des menus** (activé par défaut) et **État dynamique dans la barre des menus** se règlent séparément.

Dans **Réglages → Opérations et sécurité**, choisissez comment Nigate mémorise votre mot de passe administrateur :

- **Mémoriser le mot de passe pour cette session** (par défaut) : Nigate le conserve chiffré en mémoire vive uniquement et l’efface lorsque vous quittez l’app. Fermer la fenêtre ne suffit pas pour quitter Nigate.
- **Toujours mémoriser le mot de passe** : Nigate ne l’enregistre dans le trousseau de macOS que si vous choisissez explicitement cette option. macOS peut vous demander une autorisation.

Vous pouvez aussi cocher **Mémoriser le mot de passe** dans la boîte de dialogue de saisie et choisir le mode de mémorisation. Si vous décochez la case, Nigate utilise le mot de passe uniquement pour l’opération en cours, sans le mettre en cache ni l’enregistrer dans le trousseau.

Dans les deux cas, le verrouillage de l’écran n’efface pas le mot de passe. Cliquez à tout moment sur **Oublier le mot de passe actuel** pour l’effacer. La mémorisation permanente n’est pas disponible avec `--fresh`.

L’autorisation par le système exige une installation protégée dans Applications, signée avec un certificat Developer ID valide et incluant le pilote dédié et le service auxiliaire. Installez et gérez le **Service auxiliaire d’autorisation** dans **Réglages → Expérimental**. Après approbation dans macOS, ouvrez **Mode d’autorisation** dans la même section et sélectionnez à nouveau **Par le système**. Le changement efface le mot de passe mémorisé.

Ce mode ne prend en charge que les partitions NTFS externes avec un identifiant vérifiable. Avec `ntfs-3g`, vous pouvez uniquement les monter en lecture et écriture, les démonter ou les remettre en lecture seule. Nigate ne revient pas automatiquement à l’autorisation par mot de passe.

Avec **Conserver l’autorisation pour cette session**, l’autorisation expire dès que vous quittez complètement Nigate ou que la connexion au service auxiliaire est interrompue. Vous pouvez cliquer à tout moment sur **Révoquer l’autorisation**. macOS peut encore vous demander de confirmer votre identité.

Dans **Opérations et sécurité**, l’option **Confirmer les opérations par lot** est activée par défaut. Nigate ne demande confirmation que si plusieurs périphériques sont concernés. Plusieurs volumes d’un même périphérique comptent pour un seul périphérique.

Dans **Opérations et sécurité → Mode de veille**, choisissez **Autoriser la mise en veille**, **Maintien en éveil intelligent** ou **Jamais de mise en veille**. Nigate mémorise votre choix.

Le **Verrouillage du mode actuel** empêche de changer de mode dans les réglages, la barre de titre et la barre des menus. Par défaut, il reste actif jusqu’à la fermeture de Nigate. Pour verrouiller le mode chaque fois que vous ouvrez Nigate, activez **Rétablir le verrouillage à chaque lancement** juste en dessous.

Si vous désactivez uniquement cette option, le mode reste verrouillé pour la session en cours. Si vous désactivez le **Verrouillage du mode actuel** ou déverrouillez le mode à l’aide du bouclier dans la barre de titre de la fenêtre principale ou dans le panneau de la barre des menus, le rétablissement automatique est également désactivé.

Le **Moteur de montage** par défaut est `ntfs-3g` (compatibilité) avec macFUSE. Dans la version actuelle, FSKit (indisponible) est grisé et ne peut pas être sélectionné. Pour le choisir, il faut une version signée avec le droit requis et une extension prête à l’emploi (chapitre 2).

**Outil en ligne de commande : le lanceur intégré `nigate`**

Si vous exécutez Nigate depuis les sources, lancez `swift run nigate --help` à la racine du projet pour afficher les commandes disponibles. Aucun lien global n’est nécessaire. `-i` et `-u` modifient les dépendances partagées du système. Les options `--uninstall-cli` et `--uninstall` du tableau nécessitent une app installée.

**Aperçu des alertes** (version de débogage SwiftPM uniquement) : exécutez `swift run nigate --preview-alerts` sans autre option pour simuler les alertes de la fenêtre principale, de la barre des menus et de la Dynamic Island.

Exécutez les commandes dans Terminal. `nigate` ne monte pas de volumes.

| Commande | Effet |
| --- | --- |
| `nigate` | Ouvre la fenêtre principale. |
| `nigate -d` ou `nigate --devices` | Ouvre **Périphériques NTFS**. |
| `nigate -s` ou `nigate --settings` | Ouvre **Réglages**. |
| `nigate -i` ou `nigate --install-deps` | Installe les dépendances de lecture et d’écriture NTFS dans le terminal actuel. |
| `nigate -u` ou `nigate --uninstall-deps` | Supprime `ntfs-3g`, macFUSE et `fswatch`. Conserve Homebrew et les outils en ligne de commande de Xcode. |
| `nigate --uninstall-cli` | Supprime uniquement le lien symbolique `/usr/local/bin/nigate`, à condition qu’il pointe vers cette édition. L’app, les réglages et les dépendances sont conservés. |
| `nigate --uninstall` | Quittez d’abord complètement Nigate depuis la barre des menus. Après confirmation dans Terminal, la commande déplace l’app ciblée de son emplacement standard vers la Corbeille et supprime le lien associé. |
| `nigate -h` ou `nigate --help` | Affiche l’aide dans Terminal. |
| `nigate -v` ou `nigate --version` | Affiche la version. |

Ces commandes sont disponibles dans les deux éditions. Les emplacements standard sont `/Applications/Nigate.app` (Full) et `/Applications/Nigate-Lite.app` (Lite).

Si l’autre édition reste installée, `nigate --uninstall` conserve les données partagées et les dépendances. La désinstallation de la dernière copie supprime les réglages de Nigate, les arrière-plans personnalisés, les caches et l’élément d’ouverture de session de l’utilisateur actuel. Une invite distincte vous propose de supprimer `ntfs-3g`, macFUSE et `fswatch`. Appuyez sur Retour pour les conserver.

Éjectez tous les volumes FUSE avant de supprimer des dépendances. Exécutez `nigate -u` sans `sudo`. La commande `--uninstall` conserve Homebrew et les outils en ligne de commande de Xcode installés séparément. Pour les supprimer, exécutez `nigate -u` avant de désinstaller l’app, avec `--with-homebrew` pour Homebrew ou `--with-clt` pour les outils. Vous pouvez combiner les deux : `nigate -u --with-homebrew --with-clt`. Pour chaque élément, tapez `y` pour confirmer ou appuyez sur Retour pour le conserver.

**Attention :** la suppression de Homebrew efface aussi les autres paquets qu’il a installés. Celle des outils en ligne de commande de Xcode peut affecter Homebrew, Git et la compilation, mais ne supprime pas Xcode.

`nigate -i` utilise le programme d’installation de l’app pour installer au besoin les outils en ligne de commande Xcode, Homebrew, macFUSE et `ntfs-3g`. Il tente aussi d’installer l’utilitaire facultatif `fswatch`. Exécutez la commande sans `sudo`, suivez les instructions du système, puis vérifiez à nouveau les dépendances dans Nigate.

Au premier lancement depuis l’emplacement standard, Nigate tente de créer un lien symbolique à l’emplacement `/usr/local/bin/nigate` si celui-ci est libre et si le lanceur est exécutable. Un lancement depuis une image disque ne compte pas. Si l’installation de l’outil en ligne de commande exige une autorisation d’administrateur, macOS la demande séparément. Nigate ne reçoit alors pas votre mot de passe.

Dans **Réglages** → **Opérations et sécurité** → **Outil en ligne de commande**, cliquez sur **Installer**. Si l’outil est déjà installé, vous pouvez aussi le désinstaller ici. Déplacer l’app dans le Finder laisse un lien brisé. Après avoir réinstallé Nigate, vous pouvez réparer ici un lien brisé laissé par l’autre édition. Nigate n’écrase aucune autre commande.

En présence d’un ancien alias, cliquez sur **Installer et réparer** ou **Réparer l’alias**. La réparation met en commentaire l’ancien alias qui pointe vers `nigate.shortcut` dans `~/.zshrc`. Rouvrez ensuite Terminal.

Lorsque vous fermez la fenêtre, Nigate reste dans la barre des menus. Cliquez sur son icône pour rouvrir la fenêtre ou gérer les périphériques NTFS. Vos choix de langue et d’apparence sont enregistrés automatiquement. Vous pouvez aussi gérer la mise en veille depuis la barre de titre.

**Arrière-plans personnalisés** : cliquez sur {icon:cyber-eye} **Œil cybernétique** dans la barre d’outils en haut de la fenêtre, puis sur **Ajouter une image ou une vidéo** dans **Réglages de l’arrière-plan**. Comptez au maximum 10 Mo par image et 200 Mo par vidéo. La limite est de 11 arrière-plans personnalisés au total, hors arrière-plans intégrés. Si le contenu du fichier est identique, l’app n’importe pas l’image une deuxième fois, même si vous renommez le fichier. Une fois cette limite atteinte, retirez d’abord un ancien arrière-plan personnalisé avec **Supprimer l’arrière-plan**.

Pour supprimer plusieurs arrière-plans, cliquez sur **Sélection multiple** dans **Arrière-plans personnalisés**. Cochez les images ou les vidéos à supprimer ou cliquez sur **Tout sélectionner**. Cliquez sur **Supprimer la sélection**, puis confirmez. Seules les copies dans l’app sont supprimées. Les fichiers d’origine restent intacts.

### Gestion de la mise en veille et protection de l’état

Cliquez sur la tasse de café dans la barre de titre pour faire défiler les modes dans cet ordre : **Autoriser la mise en veille → Ne jamais mettre en veille → Gestion intelligente de la veille → Autoriser la mise en veille**. La gestion intelligente de la veille est activée par défaut. La protection de l’état verrouille cette commande.

- **Autoriser la mise en veille** : Nigate n’empêche pas le Mac de se mettre en veille.
- **Ne jamais mettre en veille** : Nigate empêche en permanence la mise en veille automatique du Mac pour cause d’inactivité, même lorsque le disque est inactif. Utilisez ce mode pour les tâches de longue durée.
- **Gestion intelligente de la veille** : Nigate surveille uniquement les volumes NTFS montés. Les lectures et écritures empêchent la mise en veille jusqu’à environ 20 secondes après la fin de l’activité. Sans volume NTFS monté, ce mode ne maintient pas le Mac éveillé.

Lorsque vous quittez l’app, Nigate cesse d’empêcher la mise en veille. Par défaut, la protection de l’état se règle en faisant glisser le bouclier dans la barre de titre de la fenêtre principale ou dans le panneau de la barre des menus. Faites-le glisser vers la droite pour verrouiller le mode de veille ou vers la gauche pour le déverrouiller. Si vous préférez un appui long, choisissez « Maintenir 3 s » dans Réglages → État et indications. Cette protection permet d’éviter les modifications accidentelles, mais ne protège pas les disques contre les pannes ou la perte de données.

## Chapitre 7. Dépannage

### Pourquoi le volume apparaît-il dans le Finder mais pas dans Nigate ?

Vérifiez le format dans Utilitaire de disque. Seuls les volumes NTFS reconnus ont une fiche, contrairement aux volumes APFS et exFAT. Pour un volume NTFS, cliquez sur **Actualiser** et dépliez le groupe du disque.

### Pourquoi mon volume est-il en lecture seule ?

C’est le mode par défaut de macOS pour NTFS. Vérifiez que le moteur choisi est prêt, puis cliquez sur **Lecture et écriture**. Après un démarrage rapide ou une mise en veille prolongée de Windows, rebranchez le disque au PC et arrêtez complètement Windows.

### Échec du montage ou dépassement du délai d’attente

Attendez la fin des transferts, cliquez sur **Actualiser**, puis sur **Vérifier les dépendances**. Vérifiez que le volume est libre et les autorisations nécessaires accordées. Si FSKit est indisponible, assurez-vous que macFUSE et `ntfs-3g` sont prêts, puis choisissez manuellement **Réglages → Expérimental → Moteur de montage → ntfs-3g (compatibilité)**.

### Pourquoi ne puis-je pas choisir FSKit ?

La signature de la version actuelle de Nigate ne contient pas le droit requis par FSKit. L’option reste donc grisée même si vous activez l’extension. Vous n’avez pas besoin d’un compte développeur Apple payant. Utilisez le moteur par défaut, `ntfs-3g` avec macFUSE.

#### FSKit pour les développeurs

L’auteur dispose d’un budget limité et ne peut pas payer la cotisation annuelle à l’Apple Developer Program pour le moment. [Discussion sur la signature pour FSKit (xntfs #8)](https://github.com/HuanchuanTech/xntfs/issues/8#issuecomment-6810632539)

Par défaut, le script de compilation n’inclut pas l’extension FSKit dans l’app. Pour l’inclure, vous devez être membre de l’Apple Developer Program et signer l’app et l’extension avec votre certificat Developer ID. Une signature ad hoc ne suffit pas. Installez un profil d’approvisionnement pour l’extension qui inclut l’autorisation requise pour le module FSKit (`com.apple.developer.fskit.fsmodule`).

Dans Terminal, exportez les variables d’environnement suivantes :

- `DEVELOPER_ID_APPLICATION` : nom de votre identité de signature « Developer ID Application »
- `DEVELOPMENT_TEAM` : identifiant de votre équipe de développement Apple
- `FSKIT_PROVISIONING_PROFILE_SPECIFIER` : nom du profil installé pour l’extension

À la racine du dépôt, exécutez la commande suivante :

```sh
FSKIT_RESTRICTED_ENTITLEMENTS=1 macos/Scripts/build.sh
```

Copiez l’app `Nigate.app` ainsi créée dans `/Applications`. Vérifiez que l’extension se trouve dans `Contents/Extensions` à l’intérieur du paquet de l’app. Pour savoir si macOS l’a enregistrée, exécutez :

```sh
pluginkit -m -v -p com.apple.fskit.fsmodule | grep -i nigate
```

Si la commande ne renvoie rien, l’extension peut tout de même être présente dans le paquet. Un résultat confirme son enregistrement, mais ne garantit pas qu’elle soit utilisable. Consultez l’état de FSKit dans Nigate :

- **Extension non détectée** : vérifiez que vous utilisez macOS 15.4 ou une version ultérieure et que l’extension installée est correctement signée.
- **Pas encore activé** : activez Nigate dans Réglages Système (chapitre 2).
- **Temporairement indisponible** : cliquez de nouveau sur **Vérifier les dépendances**. Ne choisissez FSKit que lorsque son état passe à **Disponible**.

### `Resource busy` ou `umount: Operation not permitted`

Fermez les fenêtres du Finder et les apps qui utilisent le volume. Le second message ne signifie pas forcément que le mot de passe est incorrect. Si macOS signale une restriction d’accès, vérifiez uniquement l’autorisation requise pour les volumes amovibles. Si l’erreur persiste, notez le message complet au lieu de forcer le démontage à plusieurs reprises.

### Pourquoi le volume est-il en lecture seule après la réparation ?

Après une réparation manuelle réussie, cliquez sur **Lecture et écriture** pour écrire à nouveau. `ntfsfix` ne corrige que certains problèmes. Au besoin, utilisez `chkdsk` sous Windows. **Si des données importantes sont inaccessibles, cessez toute écriture et donnez la priorité à leur récupération.**

### Pourquoi macFUSE est-il indisponible alors que Homebrew le dit installé ?

L’enregistrement de l’installation dans Homebrew ne garantit pas que les bibliothèques de macFUSE sont intactes. Mettez à jour ou réinstallez une version compatible depuis la source officielle, vérifiez l’autorisation de l’extension (chapitre 2), puis cliquez sur **Vérifier les dépendances**.

### Où est passé mon périphérique après le démontage ?

Le périphérique reste connecté. Actualisez la liste pour remonter le volume. Cliquez sur **Éjecter** avant de débrancher le périphérique.

### Fermer la fenêtre suffit-il pour quitter Nigate ?

Non, Nigate reste actif dans la barre des menus. Attendez la fin des opérations sur les disques, puis choisissez **Quitter** dans ce menu.

### Pourquoi `nigate` ouvre-t-il encore l’ancien raccourci ?

Un ancien alias peut avoir priorité sur le lanceur. Consultez **Outil en ligne de commande** (chapitre 6), réparez l’alias et rouvrez Terminal.

Pour obtenir de l’aide supplémentaire, consultez le [centre de dépannage](https://github.com/hoochanlon/Free-NTFS-for-Mac/issues). Lorsque vous signalez un problème, précisez la version de macOS, les caractéristiques du périphérique et l’opération effectuée, puis joignez le message d’erreur complet. Ne communiquez jamais de mots de passe ni le contenu de vos fichiers personnels.
