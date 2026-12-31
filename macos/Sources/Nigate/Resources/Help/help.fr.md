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

- {sf:puzzlepiece.extension} Dépendances　·　{sf:externaldrive} Périphériques NTFS
- {sf:questionmark.circle} Aide　·　{sf:gearshape} Réglages

**Barre de titre**

- {sf:cup.and.saucer.fill} Modes de gestion de la veille
- {sf:lock.shield} Protection de l’état (appui long ou glissement)
- {sf:power} Quitter　·　{sf:heart.fill} Soutien
- {icon:cyber-eye} Œil cybernétique　·　{sf:info.circle} À propos
- {sf:sun.max.fill} Apparence claire　·　{sf:moon.fill} Apparence sombre

**Pastille d’état** : le petit indicateur à côté du titre.

- {sf:circle.fill:green} Vert : tous les volumes montés en lecture et écriture
- {sf:circle.fill:orange} Orange : tous les volumes montés en lecture seule
- {sf:circle.fill:gray} Gris : rien n’est monté (aucun volume NTFS reconnu ou tous démontés)
- {sf:circle.fill:red} Rouge : dépendance essentielle manquante (barre de titre uniquement ; l’icône de la barre des menus ne devient pas rouge pour cela)

Plusieurs états apparaissent en segments de largeur égale de gauche à droite : vert, orange, puis gris, quel que soit le nombre de volumes. La coloration de l’icône de la barre des menus est décrite à la section suivante.

**Actions sur les périphériques**

- {sf:arrow.clockwise} Actualiser　·　{sf:externaldrive} Monter
- {sf:pencil} Lecture et écriture　·　{sf:eye} Rétablir la lecture seule
- {sf:eject} Démonter le volume　·　{sf:externaldrive.badge.xmark} Éjecter tout le périphérique
- {sf:wrench.and.screwdriver} Réparer　·　{sf:character.cursor.ibeam} Renommer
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

## Édition spéciale : Cyberpunk 2027

> [!ADVISORY]
> Avertissement
>
> ![16+](cyberpunk2027/ratings/rating-16-plus.svg)
> ![Violence](cyberpunk2027/ratings/rating-violence.svg)
> ![Sang](cyberpunk2027/ratings/rating-blood.svg)
> ![Allusions sexuelles](cyberpunk2027/ratings/rating-sexual-themes.svg)
> ![Langage grossier](cyberpunk2027/ratings/rating-bad-language.svg)
> ![Détresse psychologique](cyberpunk2027/ratings/rating-distress.svg)
> ![Abus de substances](cyberpunk2027/ratings/rating-substances.svg)
> ![Flashs lumineux rapides](cyberpunk2027/ratings/rating-flashing-lights.svg)
>
> Ce chapitre contient des scènes de violence avec du sang, des descriptions de morts, des allusions sexuelles et des propos grossiers. Il évoque aussi des crises psychologiques et l’abus de substances addictives, et fait allusion au suicide. Ces contenus peuvent heurter la sensibilité de certaines personnes.
>
> Risque lié à la photosensibilité
> Certaines scènes comportent des flashs lumineux rapides. Si vous êtes sensible aux stimulations lumineuses, faites preuve de prudence en regardant ces images.
>
> Lecture recommandée à partir de 16 ans.

### Prologue : bienvenue dans la ville des rêves

#### Radio Night City (ニガテ) <!-- toc: Radio Night City -->

> [!RADIO]
> « Bonjour, Night City !
>
> Les résultats du loto de la “mort par surmenage” d’hier sont tombés. Trente gagnants, tout rond ! Merci à la fameuse garantie “Livré à l’heure”, une vraie tueuse : rien qu’aux carrefours, dix livreurs y ont laissé leur peau. Et malgré ça, il y a encore des clients qui ont laissé de mauvaises notes. À mon avis, vous allez tous avoir droit à une retenue sur salaire. Le service client de la plateforme ne va quand même pas laisser passer ça !
>
> Encore une “chute libre” dans un lycée d’élite. La police a bouclé les abords du bâtiment. Alors, c’est l’œuvre de quelle petite machine à passer des concours, cette fois ? Pendant ce temps, aux urgences de l’hôpital voisin, on se bat toujours pour sauver les forçats du boulot qui se sont écroulés sous le poids des heures sup et des objectifs de performance.
>
> Et les villages engloutis par la ville ? Eh bien, dans les villages, rien ne change.
>
> Au micro, votre vieux pote, vagabond des rues, chiffonnier du métro, hors-la-loi et edgerunner : Jean Dupont. Allez, c’est parti pour une nouvelle journée ensemble dans la ville des rêves ! »
<figcaption>Source du signal : [{icon:bilibili} 小资历频道 · Bilibili ↗](https://www.bilibili.com/video/BV1JkCez9EVN/)<br>Le texte de l’émission est tiré de la vidéo originale. Seul le passage où l’animateur se présente a été modifié.</figcaption>
<figcaption>À voir aussi : [{icon:youtube-1} Où est le rivage ? · YouTube ↗](https://www.youtube.com/watch?v=AT5wV8r65mk)</figcaption>

#### SAMURAI : le masque de Hannya et la rage de la rue <!-- toc: SAMURAI -->

<!-- flashback-carousel -->
<img src="cyberpunk2027/figures/samurai/emblem.jpg" alt="Un masque de démon rugit dans les flammes : le totem du rock de Night City brûle à jamais" />
<img src="cyberpunk2027/figures/samurai/cigarette.jpg" alt="L’âme du rock dans l’ombre : le bout d’une cigarette rougeoie. Le micro attend en silence le cri qui va jaillir." />
<img src="cyberpunk2027/figures/samurai/stage.jpg" alt="Un bond au-dessus de la scène : entre les projecteurs et la marée humaine, une silhouette embrase toute la démesure de Night City." />
<img src="cyberpunk2027/figures/samurai/embrace.jpg" alt="Une étreinte sous les néons : une tendresse aux teintes froides, fugace mais bien réelle dans cette ville cruelle." />
<img src="cyberpunk2027/figures/samurai/hands.jpg" alt="Mains enlacées : les doigts se referment sur les poignets. Le cyan se mêle au rose et au violet. Entre doux gémissements et souffles courts, le désir monte." />
<figcaption>1 : logo de SAMURAI (Cyberpunk 2077) · 2–5 : Cyberpunk: Night City Stories</figcaption>

**L’emblème de la révolte des rockerboys.** SAMURAI, c’était le groupe de chrome rock de Johnny Silverhand. La musique était leur arme contre les mégacorpos comme Arasaka et Militech, qui exploitaient les gens et les dépouillaient de leur humanité. Ce masque incarnait autrefois ce que les corpos redoutaient le plus : voir ceux d’en bas se dresser contre le système.

**De chair et de métal, mi-démon, mi-machine.** À force de tailler dans les corps et de les remodeler à coups d’implants, on ne sait plus où finit l’humain et où commence la machine. C’est le quotidien des gens ordinaires de Night City. Même leur corps ne leur appartient plus tout à fait.

**L’ironie d’une révolte à vendre.** Des décennies après la séparation du groupe, ce logo autrefois radical s’étale sur des blousons et des produits dérivés fabriqués en série. Le capitalisme va jusqu’à digérer l’esprit de révolte pour nous le revendre. C’est un grand classique du cyberpunk.

**Le symbole de la résistance finit en étiquette de marque.** Mais l’esprit de ceux qui vivent en marge n’appartient ni aux élites ni aux corpos. Il appartient à la rue, aux chiffonniers et aux edgerunners qui vivent hors la loi. Pas question de se laisser dresser par une mégacorpo. Plutôt devenir des démons que des samouraïs dociles.

#### Fragments de données dans le Blackwall

En 1984, dans le meilleur des mondes, nous veillons sur la ferme des animaux. Mais en tant que neuromanciens, nous ne pouvons nous empêcher de nous demander : les androïdes rêvent-ils de moutons électriques ?[^blackwall-books]

[^blackwall-books]: 1984 George Orwell

    La Ferme des animaux George Orwell

    Le Meilleur des mondes Aldous Huxley

    Nous autres Evgueni Zamiatine

    Neuromancien William Gibson

    Les androïdes rêvent-ils de moutons électriques ? Philip K. Dick

> [!BLACKWALL]
> Dans un univers cyberpunk, il y a forcément de l’oppression. L’esprit punk, c’est la révolte. Alors Shenzhen qui se compare à la Night City de 2077, putain, qu’est-ce que c’est bien trouvé !
>
> À mon avis, la personne qui a pondu cette comparaison voulait juste dénicher un truc qui plaît aux ados. Pas la moindre idée de ce que représente Night City. L’exploitation. Des gens qu’on presse comme des citrons. En haut, ça roule sur l’or, en bas, on a du mal à joindre les deux bouts.
>
> Regardez les « vrais » gens de Shenzhen. Ils prennent de haut ceux qui vivent au-delà de l’ancienne limite de la zone économique spéciale. Ils fréquentent les écoles d’élite et leurs gosses partent presque tous étudier à l’étranger. Et les petites gens qui ont cru au rêve que leur vendait Night City et qui ont débarqué ici en pensant que les rues étaient pavées d’or ?
>
> La plupart finissent dans un gang ou vendent des bricoles sur le trottoir. Les meilleurs décrochent un boulot de bureau dans une corpo. Les voilà, les rues pavées d’or de Night City : un gang, un bout de trottoir, au mieux un bureau dans une corpo. Tu donnes tout, tu te bousilles la santé au boulot (c’est là qu’interviennent les implants), tu y passes ta vie entière et, avec un peu de chance, t’as tout juste de quoi t’acheter un placard à balais ici.
>
> Ceux d’en haut se foutent de ceux d’en bas. Alors à quoi vous jouez, ce que vous aimez, ils s’en foutent aussi. Ils n’ont aucune envie de savoir ce que c’est que ce putain de 2077 qui vous plaît tant. Mais il faut bien avoir l’air accessible, faire comme si on était tous pareils. Alors ils ont pris un truc au hasard, sans y consacrer dix minutes.
>
> Et il a fallu que ça tombe sur 2077, qui colle à la perfection. Ils cherchaient de quoi embobiner ceux d’en bas, ils ont pris le premier truc venu. Jamais ils n’auraient imaginé que ça collerait aussi bien. Au point de faire tomber le masque.
<figcaption>D’après la réponse de [@xiao-meng-yao-8 ↗](https://www.zhihu.com/people/xiao-meng-yao-8) à [cette question sur {icon:zhihu} Zhihu ↗](https://www.zhihu.com/question/1987904024989685624).<br>Le Blackwall a effacé le message d’origine. Le texte ci-dessus a été reconstitué à partir des fragments qui ont survécu.</figcaption>

#### David et Lucy dans la vraie vie

À Night City, David a un Sandevistan. Dans la vraie vie, il n’a qu’un vélo électrique et un compte à rebours qui le talonne sans répit à chaque livraison.

À Night City, Lucy rêve de s’échapper de cette ville. Dans la vraie vie, elle espère peut-être simplement finir son service un peu plus tôt aujourd’hui et que ses jambes et ses pieds endoloris tiendront encore le temps de rentrer à pied dans la chambre qu’elle loue.

Puissent David et Lucy, dans ce monde, aller ensemble sur la Lune.

<!-- image-row -->
![Un livreur au casque jaune et une femme en tablier assis ensemble au bord de la rue](cyberpunk2027/figures/street-reality/rider-and-girl.jpg)
![Gros plan animé sur un livreur en veste jaune et noire](cyberpunk2027/figures/street-reality/rider-closeup.gif)
![Deux personnes assises l’une contre l’autre face aux lumières de l’autre rive](cyberpunk2027/figures/street-reality/riverside.jpg)
<figcaption>À gauche : Monsieur Toujours en retard et Mademoiselle Encore cinq minutes.<br>Au centre : le champion des livraisons en cosplay de David Martinez.<br>À droite : un livreur indépendant et une employée d’une boutique de bubble tea, blottis l’un contre l’autre, contemplent au loin la tour Perle de l’Orient dans la nuit de Shanghai.</figcaption>

> [!CHAT-LEFT] David : Lucy, dès que j’ai livré cette commande, je nous trouve un appart à Country Garden.
> [!CHAT-RIGHT] Lucy : David, commence par désactiver l’acceptation automatique des commandes.
> [!CHAT-SYSTEM] Système : Vous avez une nouvelle commande de repas à livrer. Merci de la traiter sans tarder.

<!-- image-grid -->
![Un livreur en jaune et une voiture de sport rouge au passage piéton](cyberpunk2027/figures/street-reality/sports-car.jpg)
![Sous la neige, un livreur étendu sur son scooter électrique, le visage tourné vers le ciel](cyberpunk2027/figures/street-reality/snow.jpg)
![Une interdiction d’entrer sur la porte vitrée et un slogan syndical à l’intérieur](cyberpunk2027/figures/street-reality/notice.jpg)
![Quatre comparaisons, dont celle du cyberware militaire avec un scooter électrique modifié](cyberpunk2027/figures/street-reality/comparison.jpg)
<figcaption>En haut à gauche : derrière un livreur et une voiture de sport, une affiche proclame : « Notre objectif est de répondre aux aspirations du peuple à une vie meilleure. »<br>En haut au centre : sous la neige, un livreur s’est effondré de fatigue et se retrouve allongé sur le dos sur son scooter électrique.<br>En haut à droite : un slogan sur la chaleur humaine du syndicat côtoie un panneau interdisant l’entrée aux livreurs (photo trouvée en ligne, déjà en partie pixellisée à l’origine).<br>En bas : quatre parallèles entre la Night City de Cyberpunk 2077 et les rues d’aujourd’hui.</figcaption>

#### Les légendes de Night City dans la vraie vie

Ouvre le frigo de la supérette du coin. Derrière la porte vitrée, pas d’enseigne au néon. Rien qu’une rangée de boissons à quelques yuans pièce. Les internautes leur ont donné des noms et en ont fait les « légendes » de la vraie vie.

Le thé glacé Master Kong, c’est de l’eau sucrée au citron dans une grande bouteille à l’étiquette jaune et bleue. La canette noire et verte de Monster, c’est une boisson énergisante pour se réveiller. Un Sprite avec une glace Qiaolezi en bâtonnet, c’est un classique de l’été. Et l’Evergrande Spring qui traîne dans un coin, c’est juste une bouteille d’eau minérale qui ne trouve pas preneur. Dans les mèmes qui circulent sur le Net chinois, ces boissons ont une seconde identité. Des gens qui semblaient jadis au-dessus du commun des mortels se retrouvent en bouteilles en plastique et en canettes, côte à côte dans le même frigo.

La blague va plus loin qu’il n’y paraît. Si l’on emprunte à Erving Goffman sa métaphore théâtrale, les célébrités, les capitaux et les récits de réussite participent tous d’une même mise en scène. On fabrique des modèles à admirer, et les médias, les fans et le marché s’emploient de concert à préserver leur auréole. Les mèmes sur les boissons transportent le spectacle à la supérette, là où l’on fait ses courses. La « légende » qu’on ne pouvait que contempler de loin devient un produit dont on peut se moquer, qu’on peut acheter, puis jeter.

Mais l’auréole est aussi une forme de pouvoir symbolique. Ce que Pierre Bourdieu appelle le capital culturel et le capital symbolique confère un surcroît de légitimité aux diplômes, à la renommée, à la fortune et aux récits de réussite. Une fois qu’on a fait de quelqu’un un « mentor », « l’homme le plus riche du pays » ou une « légende », sa parole fait facilement autorité, même quand elle porte la marque de ses intérêts et des limites de son expérience. Les mèmes reconvertissent ce capital symbolique en un produit à quelques yuans. Le temps d’une plaisanterie, la distance qui rendait ces figures presque sacrées et leur parole si difficile à contester s’efface.

Michel Foucault nous rappelle que le pouvoir ne s’exerce pas seulement par la contrainte. Il passe aussi par les discours, les savoirs et les critères d’évaluation. « Bien choisir sa filière compte plus que de travailler dur. » « Si tu te mets au travail dès quatre heures du matin, tu réussiras. » « Voilà comment les gens ordinaires devraient organiser leur vie. » À force de les entendre, on finit par prendre une certaine idée de la réussite pour une vérité objective. Les angoisses, les choix et les doutes des jeunes se trouvent ainsi pris dans un discours qui permet de les juger et de les discipliner. Tout l’intérêt de ces mèmes, c’est de proposer une autre lecture, en dehors de ce discours : tu peux continuer à me vendre ta recette du succès. Moi, je peux la mettre au frais et lui trouver un drôle de nom.

L’époque y est pour quelque chose. En période de croissance, les efforts, l’achat d’un logement, le choix d’une filière, les années à se démener, tout semblait finir par payer. On admirait volontiers ceux qui avaient réussi. Mais la bulle immobilière alimentée par le crédit éclate, les diplômes se dévaluent, des secteurs entiers se contractent et l’IA commence à remplacer les débutants. Les vieux mythes perdent de leur force. À ceux qui veulent encore faire rentrer les jeunes dans le rang avec les recettes d’hier, les gens répondent par une pointe d’ironie qui ne coûte presque rien : un mème sur une boisson.

Reste qu’une boisson n’est qu’une boisson. Le thé glacé ne deviendra pas une légende et le Monster n’a rien de magique. Les gens qu’on a mis en bouteille ont des réussites à leur actif et des controverses à leur nom. Leur époque leur a offert des occasions à saisir. Ils ont aussi des limites auxquelles ils ne peuvent échapper.

Dans la vraie vie, il n’y a ni Night City ni boisson vraiment légendaire. Mais le capital, le désir, la discipline et le sentiment d’impuissance des gens ordinaires sous les néons ont tous leur pendant dans notre quotidien. Les boissons ne sont que des symboles. Les structures sociales qu’elles reflètent sont bien réelles. À une époque où toutes les voix n’ont pas le même poids et où les vieux mythes s’effondrent les uns après les autres, une plaisanterie suffit aux gens ordinaires pour faire tomber les auréoles. Alors ils voient de nouveau l’autel pour ce qu’il est : une étagère de magasin montée à plusieurs mains par le capital, les médias et les fidèles.[^night-city-legends]

[^night-city-legends]: Certaines observations de ce texte sont inspirées de [{icon:bilibili} cette vidéo sur Bilibili ↗](https://www.bilibili.com/video/BV1cqkzzzECp).

#### Les rites de passage dans la vraie vie

> [!BLACKWALL]
> **Si tu apprends le droit, c’est pour te servir de tes droits.**
>
> Apprendre à vivre en société, c’est forcément, à un moment donné, passer de « Je sais quels sont mes droits » à « Je sais comment faire valoir mes intérêts ». Si tu étudies la loi, ce n’est pas pour lui obéir, c’est pour t’en servir. Si tout ce que tu veux, c’est être un bon petit sujet docile, quelqu’un d’honnête, de consciencieux, de bon et d’une loyauté aveugle, les manuels de « Pensée et morale » de l’école primaire et du collège te suffiront. Pourquoi, alors, te donner la peine de te renseigner sur les lois et de les étudier ?
>
> Parce que pour commencer à discerner les règles qui régissent vraiment cette société, il faut que tu sois toi-même descendu dans l’arène, que tu aies défendu tes propres intérêts et que tu te sois aussi frotté à ceux des autres. Surtout le jour où tu as lésé quelqu’un sans avoir à en payer le moindre prix.
<figcaption>Ce passage résume et reformule les idées de la [{icon:zhihu} réponse originale sur Zhihu ↗](https://www.zhihu.com/question/1976105118073127398/answer/2119388786123658371). Il ne s’agit pas d’une citation mot pour mot.</figcaption>

« Faire appel à la police, faire valoir ses droits, saisir la justice » : voilà, dit-on, les trois grands rites de passage à l’âge adulte dans notre société. C’est juste, mais ça ne dit pas tout.

C’est juste parce que ce sont bien trois occasions pour les gens ordinaires de se retrouver face à face avec le système. Chacune laisse des traces. Pas sur le corps, mais dans la tête. Ceux qui sont passés par là ne voient pas les choses comme ceux qui n’en ont jamais fait l’expérience. Ceux qui n’y sont jamais passés croient aux règles. Les autres ont compris que derrière les règles, il y a des gens, et derrière ces gens, des intérêts.

Ça ne dit pas tout parce que la formule décrit le résultat sans expliquer ce qui, dans ces trois expériences, te change à ce point.

Quand tu fais appel à la police, tu découvres pour la première fois que « En cas de problème, adressez-vous à la police », c’est un slogan, pas une promesse. Ce que la police peut faire, ce qu’elle veut bien faire et ce qu’elle a le droit de faire, ce sont trois choses différentes. Qu’elle accepte ou non de se saisir de ton affaire, ça dépend parfois des preuves, parfois de la façon dont tu racontes les faits, parfois du guichet où tu te présentes et de la personne sur qui tu tombes. Tu apprends à décomposer ce vague « Va voir la police » en démarches précises et à savoir ce que tu peux attendre de chacune. **Première leçon : passer du slogan au mode d’emploi.**

Quand tu fais valoir tes droits, tu mesures vraiment pour la première fois à quel point tu pèses peu, tout seul, face à la machine. En face, ils ont du temps, des moyens et, sur le terrain de la procédure, ils jouent à domicile. Toi, tu n’as que ta colère et une revendication. Au bout du compte, beaucoup n’ont pas gagné. Mais ils ont appris à parler le langage des règlements et à trouver des points d’appui au sein même du système. Ce n’est pas céder. C’est commencer à te servir de tes droits comme d’outils au lieu de leur vouer un culte. **Deuxième leçon : faire d’un idéal un atout à jouer.**

Quand tu saisis la justice, tu comprends pour la première fois que la justice a un prix. Du temps, de l’argent, de l’énergie. Parfois, il faut aussi des relations et de la chance. Au tribunal, il ne s’agit pas d’avoir raison, il s’agit d’apporter des preuves. Tu peux gagner ton procès sans jamais voir la couleur de ton argent. Un jugement n’est pas toujours suivi d’exécution. Mais tu découvres aussi que ce système, tu peux t’en servir. Il a ses failles, il a aussi ses leviers. Entre celui qui sait s’en servir et celui qui ne sait pas, le résultat peut être le jour et la nuit. **Troisième leçon : faire de ce qui était sacré un outil.**

À elles trois, ces leçons te font passer de « Le système va me protéger » à « C’est à moi de prendre les commandes du système ». Ça ne fait pas de toi un cynique. Ça te rend pragmatique.

Il y a pourtant une chose que ces trois rites de passage ne t’apprennent pas : comment faire pour que les autres voient ce qui t’est arrivé avant même que tu entames l’une de ces trois démarches ?

Avant que tu fasses appel à la police, personne d’autre que toi n’est au courant de ton affaire. Avant que tu fasses valoir tes droits, tu portes seul le poids de l’injustice que tu as subie. Avant que tu saisisses la justice, la partie adverse n’a même pas à te répondre. Bien souvent, si les choses bougent, ce n’est pas parce qu’on est allé au bout de la procédure. C’est parce que quelqu’un a parlé avant même qu’elle ne commence.

Faire pression en mobilisant l’opinion publique (signaler des abus, déposer une réclamation, porter l’affaire sur la place publique), ça ne résout pas tout. Mais en dehors de ces trois rites de passage, c’est la carte qu’il reste à jouer aux gens ordinaires.[^rites-of-passage]

[^rites-of-passage]: Cette section s’inspire de l’une des meilleures réponses de la rubrique repliée par défaut sous la [{icon:zhihu} question d’origine sur Zhihu ↗](https://www.zhihu.com/question/1976105118073127398).

    La pression de l’opinion a le plus de chances de faire réagir les autorités quand les faits sont étayés, les responsabilités claires, les conséquences graves, la hiérarchie au courant et qu’agir coûte moins cher que de laisser traîner l’affaire. L’ampleur de la mobilisation compte. Mais ce qui compte souvent davantage, c’est que l’administration enregistre la réclamation et qu’on puisse en suivre le traitement.

    Pour aller plus loin sur Wikipédia :
    [{icon:wikipedia} Huugjilt, innocenté après son exécution (en anglais) ↗](https://en.wikipedia.org/wiki/Huugjilt)
    Wang Ciniu a réclamé justice pour son fils. [{icon:wikipedia} Contexte : le droit de pétition en Chine (en anglais) ↗](https://en.wikipedia.org/wiki/Petitioning_%28China%29)
    [{icon:wikipedia} Comment la peine de mort de Sun Xiaoguo a été commuée (en anglais) ↗](https://en.wikipedia.org/wiki/Sun_Xiaoguo)
    Li Tuchun a passé quinze mois en détention. [{icon:wikipedia} Mention de l’affaire dans la chronologie de mars 2012 (en chinois) ↗](https://zh.wikipedia.org/wiki/2012年3月中國大陸#3月29日)

#### L’épitaphe des âmes nobles

Dans ce qu’ont vécu Tan Qindong, Huijian et Li Wenliang, à la tragédie de chacun se superpose celle de toute une époque. À chaque fois se vérifient ces vers de Bei Dao : « La bassesse est le laissez-passer des êtres vils, la noblesse est l’épitaphe des âmes nobles. » Ceux qui disent la vérité, qui signalent un risque, qui dévoilent des manœuvres obscures le paient souvent de leur santé, de leur liberté, voire de leur vie. Ceux qui, à l’inverse, encouragent ou tolèrent ces agissements continuent bien souvent, sous les prétextes les plus divers, à passer sans encombre.

Ces trois affaires révèlent au moins quatre problèmes de fond dans le fonctionnement de nos institutions :

1. **Dire la vérité coûte bien trop cher, et le prix à payer est sans commune mesure avec les faits**
    Au fond, tous trois n’ont fait que signaler un risque ou mettre au jour un danger : un médecin a émis des réserves d’ordre médical sur un médicament, un autre a donné l’alerte dès les premiers signes d’une maladie contagieuse, un simple citoyen a révélé l’existence d’escroqueries transfrontalières par téléphone et sur Internet. Résultat : une arrestation par des policiers venus d’une autre province, une réprimande de la police, un assassinat commandité. Chacun a assumé seul des risques que les institutions auraient dû partager avec lui. Quand le simple fait de signaler un problème peut briser une carrière, ruiner une santé ou coûter la vie, quiconque fait le calcul choisit de se taire. C’est la capacité même de la société à donner l’alerte à temps qui s’en trouve directement affaiblie.
2. **La frontière se brouille entre la puissance publique et les intérêts commerciaux ou criminels**
    Dans l’affaire Tan Qindong, à peine l’entreprise avait-elle déposé plainte que la police se rendait dans une autre province pour l’arrêter. Dans l’affaire Li Wenliang, la priorité, au début, a été de contrôler la circulation de l’information plutôt que d’évaluer la situation épidémique. Dans l’affaire Huijian, un groupe criminel basé à l’étranger a pu organiser sans difficulté un enlèvement et un meurtre sur le territoire national, alors que les dispositifs censés assurer la sécurité des citoyens accusaient un retard manifeste. La loi devrait être un outil au service des plus faibles. Dans ces affaires, elle a servi à « préserver une réputation » ou à maintenir une apparence de stabilité. L’intérêt général, lui, est passé au second plan.
3. **Rectifier le tir après coup ne répare jamais tout le mal déjà fait**
    La réprimande infligée à Li Wenliang a fini par être annulée, certains des assassins de Huijian ont dû répondre de leurs actes et Tan Qindong n’a finalement pas été condamné. Mais tout cela est venu trop tard. Les uns étaient déjà morts, les autres brisés, physiquement et moralement. Une justice tardive n’a plus aucun sens pour les morts. Et elle ne dissuade guère ceux qui pourraient à leur tour commettre de tels actes, puisque la personne qui en a été victime en a déjà payé le prix fort, à elle seule.
4. **La peur de parler et l’érosion de la confiance du public**
    Quand on a vu « celui qui porte le bois pour que tous se chauffent mourir de froid dans la tourmente », la prochaine fois qu’on découvre un problème du même ordre, on se demande instinctivement : est-ce que ça vaut la peine de parler ? À force de s’accumuler, ces silences font courir un risque à la société tout entière. Qu’il s’agisse de la sécurité des médicaments, de la santé publique ou de la criminalité transfrontalière, ils peuvent retarder la riposte. Et chaque fois, le public croit un peu moins à la capacité des institutions de protéger ceux qui disent la vérité.

Ces tragédies ne sont pas des cas isolés. Elles soulèvent toutes une question plus profonde : si, dans une société, il ne reste des âmes nobles qu’une épitaphe tandis que les êtres vils passent partout sans encombre, c’est que les institutions ne remplissent pas vraiment leur mission première : protéger la bienveillance et sanctionner la malveillance. Le courage de chacun ne saurait remplacer le filet de sécurité que les institutions doivent garantir. Le véritable progrès, ce n’est pas de reconnaître après coup qu’on a eu affaire à des héros. C’est de permettre à des gens ordinaires d’oser dire « Là, il y a un problème » sans avoir à y laisser leur vie ou à sacrifier toute leur existence.

Le poème de Bei Dao est né dans le contexte bien particulier d’une époque. Qu’on le cite encore si souvent aujourd’hui en dit long sur la persistance du problème. Si nous gardons en mémoire ces trois hommes, ce n’est pas simplement pour nous émouvoir de leur sort. C’est pour nous rappeler que dans une société saine, la noblesse devrait être un laissez-passer, pas une épitaphe.

Mais dans la vraie vie, c’est tout le contraire qui se passe…
<figcaption>Pour aller plus loin : [{icon:zhihu} discussion sur le sujet sur Zhihu ↗](https://www.zhihu.com/question/2121252376862651986)</figcaption>

### Origines : en 2027, choisis une identité qui n’appartient qu’à toi <!-- toc: Choisis tes origines -->

#### Edgerunner

Tu débutes dans la livraison de repas à domicile. Si tu t’es lancé là-dedans, c’est tout simplement que tu adorais te balader à vélo, au hasard des rues. Tu aimais la caresse du vent sur ton visage et la griserie de la vitesse sur ton vélo électrique. Comme tu n’avais pas grand-chose d’autre à faire valoir, tu as décidé de faire de ton passe-temps ton métier.

À peine arrivé au dépôt, tu vois le responsable demander à l’un des livreurs de t’emmener en tournée pour te mettre dans le bain. Et celui qui va te montrer les ficelles, c’est le champion des livraisons du secteur en personne. Quand tu lui demandes son nom, il te répond : « T’as qu’à m’appeler Grand Frère, petit. » Grand Frère approche de la quarantaine. Il connaît les itinéraires par cœur et, avec son endurance hors du commun, il sillonne sans relâche les rues et les ruelles du quartier. Il te dit quelles familles se font souvent livrer à manger, à quelles adresses les vigiles sont sympas et ne te feront pas d’histoires. Contrairement aux autres, il ne garde rien pour lui. Tout ce qu’il a appris pour devenir le champion des livraisons, il te le transmet.

Au fil des tournées, Grand Frère et toi, vous vous liez d’amitié. Tu apprends qu’à bientôt quarante ans, il s’est fait virer de sa boîte et qu’il n’a eu d’autre choix que de se mettre à livrer des repas. À la maison, il a une femme qui l’aime et une fille adorable. Il te regarde, toi qui es si jeune, et te tapote l’épaule : « Si j’arrive à mettre un peu plus de côté, j’ouvrirai une boutique. Ou alors, je vais essayer de passer chef de dépôt. Et là, le champion des livraisons du secteur, ce sera toi. Je te le dis franchement, petit, je trouve que t’as du talent. »

Et c’est vrai que pour livrer des repas, tu as un don. Avec tous les kilomètres que tu as déjà dans les jambes et la vigueur de la jeunesse, tu talonnes Grand Frère au nombre de commandes livrées. Année après année, tu occupes la deuxième place. Tu lui envoies un message : « Tu verras, je serai un champion des livraisons qui entrera dans la légende. » Grand Frère te répond par un émoji qui se cure le nez : « Ça marche, petit. J’attends ce jour-là. »

Seulement, tu n’imaginais pas que ce jour viendrait si vite. Tout près de l’endroit où tu livres une commande, Grand Frère grille un feu rouge et a un accident.

Tu vois Grand Frère étendu par terre, grièvement blessé. « Grand Frère, j’ai appelé le 120, j’ai demandé une ambulance. Tiens bon ! » Soudain, l’alarme de ton téléphone se met à hurler. C’est la plateforme qui te presse de livrer ta commande. Dans une mare de sang, Grand Frère ouvre lentement les yeux et te regarde : « Petit, vas-y, fais ce que t’as à faire. C’est pas toi le plus rapide à vélo électrique ? Tu peux y aller, maintenant, devenir le champion des livraisons. C’est le sort de tous les champions… Le repas du client va arriver en retard. T’occupe pas de moi, p’tit con… Fonce. »

« Fonce. »

#### Bête de somme de la corpo

Tu as toujours été le meilleur. Dès l’école primaire, tu le savais : on vient au monde pour se mesurer aux autres. Tu enchaînais les exercices, tu étudiais sans relâche, tu ne cessais de te mesurer aux autres. Tu n’as pas déçu les espoirs de ta famille. Elle a payé pour te nourrir, t’habiller et te faire faire des études, et toi, tu as réussi le concours d’entrée d’une école tout à fait honorable. Seulement, rien ne s’est passé comme prévu. Les examens ne changent pas le cours d’une vie. Tu te disais qu’une fois à la fac, ça irait. Tu te disais qu’une fois que tu aurais trouvé du travail, ça irait. Tu te disais qu’une fois ton stage terminé, ça irait.

Non !!! Pas du tout ! Rien ne va. Regarde-toi un peu, à jouer les messieurs dans ce costume qui n’est même pas à ta taille. Depuis quand ce costume est-il devenu une camisole de force qui t’entrave au moindre geste ? Tu as cessé d’être un être humain pour devenir un outil au service de ta boîte. Ou peut-être même un simple consommable. Derrière toi, l’IA te traque comme une bête féroce. Devant toi, les chefs se succèdent pour te presser jusqu’à la dernière goutte. D’abord, ça te révulsait. Puis tu t’es débattu. Et tu as fini par trouver ça normal. Tu regardes tous ces gens qui n’en finissent pas d’envoyer leur CV à ta boîte et tu sais que chacun d’eux, ce sera toi. Qu’ils vont tous devenir toi. Ta boîte, c’est une usine qui fait sortir tout le monde du même moule. C’est le seul moyen de tenir les gens en main. Le seul moyen d’être efficace. Tu es d’accord ? Ça te fait peur ? Ou ça fait déjà longtemps que tu es l’un des leurs ?

Tu croyais qu’il suffisait de travailler dur pour avoir la vie que tu voulais. Tu ne demandais pourtant pas la lune. Alors pourquoi, pourquoi est-ce que tout est allé de travers ? Tu forces ton cerveau à s’arrêter de penser. À quoi bon continuer à te torturer avec ces questions une fois sorti du boulot ? Tu sors ton téléphone pour te détendre un peu en faisant défiler quelques vidéos courtes. Dès la première, tu tombes sur une influenceuse qui prend la pose dans une supérette, en costume comme toi, les pieds à l’air. D’un coup, tu éclates de rire. Jamais un fou rire ne t’avait autant soulagé. C’est que tu viens de t’apercevoir d’une chose : le costume que cette influenceuse n’a porté que quelques fois lui va bien mieux que le tien, que tu portes depuis un an ou deux.

Allez, laisse-toi porter par le courant, bête de somme de la corpo. Arrête de penser. Tant que tu crées de la valeur pour la corpo, ça suffit.

#### Poupée sexuelle

Au fond, qu’est-ce que tu vends ? Ton corps ou ton âme ? Ta dignité ou tes émotions ? Pour une poupée sexuelle, la réponse, j’en ai bien peur, c’est « tout ». Sur Internet, il faut que tu t’égosilles pour plaire à ceux qui délient les cordons de leur bourse. Pour quelques petits cadeaux virtuels, il faut que tu vendes ta dignité. Et ce n’est pas tout. À ceux qui ont dépensé un peu d’argent pour toi, il faut aussi que tu envoies des photos intimes que tu prends à leur intention. Tu le sais bien, il n’y a pas la moindre différence entre ce que tu fais et ce que font les poupées sexuelles qui tiennent compagnie aux clients autour d’un verre, en chair et en os.

Même la dernière limite que tu t’étais fixée, l’argent finira, petit à petit, par en venir à bout. Tu en as trop vu, des gens comme ça. Des hommes et des femmes encore tout jeunes qui rêvent de décrocher le gros lot. Sous prétexte qu’ils ont un peu de charme, ils s’imaginent que leur corps leur permettra de tout obtenir. Ils jettent l’argent par les fenêtres, persuadés qu’il leur suffira de faire du charme à ces messieurs fortunés pour continuer à vivre ainsi indéfiniment, à vendre aux uns puis aux autres du désir sous couvert de tendresse.

Une poupée sexuelle, ça finit toujours par vieillir. L’argent, lui, ne vieillit pas. Le jour où ta beauté se fane, on se débarrasse de toi, forcément. Et pour retenir tes clients, qu’est-ce qu’il te reste ? Le maquillage ? La chirurgie esthétique ? Ces filtres qui retouchent les photos jusqu’à te rendre méconnaissable ? Mais quelle poupée sexuelle se soucie du lendemain ? Du moment qu’aujourd’hui tu roules sur l’or, du moment qu’à cet instant précis tu vis une vie éblouissante, ça te suffit.

Tu allumes une cigarette et tu regardes ces jeunes corps qu’on emmène un à un dans différentes salles. Des courbettes, des sourires à vendre. De la marchandise pour distraire le client. Tu lèves les yeux vers le somptueux lustre en cristal du karaoké. Plusieurs ampoules se sont déjà éteintes, aussitôt remplacées. La fumée estompe les contours du lustre. Le regard perdu dans ses cristaux, tu te demandes quand ce sera ton tour d’être cette ampoule qu’on éteint.

#### Cyberpsycho

Tu as absorbé tellement de mèmes sur Internet que tu as complètement craqué depuis longtemps. Tu as la tête pleine de querelles entre hommes et femmes, de trolls qui se font passer pour des gens du camp adverse pour les discréditer, de théories du complot, de polémiques politiques entre guerriers du clavier et de vannes éculées. Comme des bestioles venimeuses qu’on enferme dans une jarre pour qu’elles s’entre-dévorent, ces mèmes ont fini par te détruire le système nerveux. Tu ne sais plus discuter tranquillement avec qui que ce soit sur Internet. Il suffit que le ton de quelqu’un te déplaise pour que tu te mettes sur le pied de guerre, comme si tu avais en face de toi ton pire ennemi, et que tu lui sautes aussitôt à la gorge. Et tu cherches toujours à mettre la main sur le dark web. Ça fait longtemps que les danses sensorielles ordinaires ne te suffisent plus. Tu voudrais en voir de plus démentes encore, des danses sensorielles du marché noir, pour rassasier ton âme engourdie. Ce que tu ignores, c’est que le dark web le plus terrifiant qui soit, ça fait déjà longtemps qu’il est dans ta tête. Tu es accro à celui que tu es sur Internet, à ce double tout-puissant qui peut insulter qui bon lui semble et ne connaît ni foi ni loi.

Et puis un jour, tu n’arrives plus à parler normalement aux gens dans la vraie vie. Il ne te sort plus de la bouche que des vannes éculées que les autres ne comprennent pas. La réalité se déforme et ta pensée s’effondre pour de bon. Tu es devenu un monstre qui ne peut plus s’exprimer que sur Internet. Puisque c’est comme ça, autant faire partie intégrante d’Internet. Tu veux devenir un dieu, le dieu d’Internet. Tout ce qui fait de toi ce que tu es se fond dans Internet : ta chair, ton sang, tes émotions, ton caractère, ton identité. Une lumière blanche t’enveloppe… Et si Internet, c’était ça, ton paradis ?

Depuis ce jour, personne ne t’a jamais revu.[^lifepaths]

[^lifepaths]: Ces quatre récits d’origine sont des extraits adaptés d’une [{icon:zhihu} réponse sur Zhihu ↗](https://www.zhihu.com/question/2112122072931492325/answer/2113694909878245020). Pour faciliter la lecture sans trahir le sens du texte original, les titres, le découpage en paragraphes, la formulation de certaines phrases et quelques jeux de mots fondés sur des homophones ont été légèrement remaniés.

    On ignore qui a réalisé les illustrations de la réponse originale. Impossible de confirmer qu’elles sont l’œuvre de la personne qui a rédigé cette réponse.

### La cyberpsychose dans la société de la performance
<!-- glitch-heading: cyberpsychose; collapse: société de la performance; heartbeat: dans -->

<!-- glitch-keywords -->
Asphyxie, oppression, désespoir, effondrement, frénésie, débauche, feux de la rampe, cyberpsychose, violence aveugle — Tue ! Tue ! Tue !

<!-- flashback-carousel -->
![](cyberpunk2027/figures/cyberpsychosis/scene-01.jpg)
![](cyberpunk2027/figures/cyberpsychosis/scene-02.jpg)
![](cyberpunk2027/figures/cyberpsychosis/scene-03.jpg)
![](cyberpunk2027/figures/cyberpsychosis/scene-04.jpg)
![](cyberpunk2027/figures/cyberpsychosis/scene-05.jpg)
![](cyberpunk2027/figures/cyberpsychosis/scene-06.jpg)
<figcaption>Au bord de la crise de nerfs, tandis que la cyberpsychose éclate, perdus dans des danses sensorielles érotiques qui n’assouvissent aucun désir, tous attendent leur exécution.<br>Images tirées de Cyberpunk: Edgerunners et de Cyberpunk: Edgerunners 2</figcaption>

> [!CHAT-GLITCH-LEFT] @#$%^&*+(!<br>Brise le silence. C’est aussi me sauver.<br>Ne me sauve plus, je t’en prie. Ne me définis pas.<br>Ce n’est rien. Tu comprendras.<br>!?@#￥%&×
> [!CHAT-GLITCH-RIGHT] !?@#￥%&×<br>Je suis pas en panne ! Je peux encore bosser !<br>Les KPI ! Les heures sup’ ! Encore ! Encore !<br>Encore une canette de caféine, une taffe de nicotine !<br>Hahaha… Cette fois, je suis au sommet ?<br>Bouge pas… Y a un putain de cadre rouge autour de ta tête !<br>Partout ! Partout ! Partout !<br>…Maman ? Toi aussi, t’es là ?<br>Ma mère, c’est… Je suis qui ?....AAAAH<br>.......

<!-- rusty-dream -->
<figcaption>{sf:music.note} A Rusty Dream · Cyberpunk: Edgerunners 2　[{icon:spotify} Spotify ↗](https://open.spotify.com/track/5YydpmBjuoy7I83WhopF9i)　[{icon:bilibili} Bilibili ↗](https://www.bilibili.com/video/BV1G88y6xEQV/)</figcaption>

> [!MEMOIR]
> L’inspiration m’est venue de « A Rusty Dream », de l’image de David qui fonce vers le sommet de la tour Arasaka et de mes années de lycée.
>
> À l’époque, une note seuil suffisait à me ranger dans la case « mauvais élève ». Plus tard, on m’a jugé à l’aune de mes diplômes et assigné une place en conséquence.
>
> Je croyais alors qu’être libre, c’était foncer de toutes mes forces vers le sommet.
>
> Il m’a fallu des années pour entendre ce que voulait dire « *Ne me définis pas* » et pour comprendre que l’élan qui me poussait vers le haut m’appartenait.
>
> **La tour, pas forcément.**

La ville de Night City que dépeint Cyberpunk: Edgerunners n’est pas une fantaisie sur un avenir lointain. C’est un portrait de notre monde qui pousse la logique du capitalisme tardif jusqu’à ses dernières conséquences. Si Fredric Jameson voyait dans le cyberpunk l’expression littéraire suprême du capitalisme tardif, c’est précisément parce qu’il dépouille la vie de tout ce qu’elle a de sacré. Gloria, une femme comme tant d’autres, s’échine à payer les études de son fils. Grièvement blessée dans un accident de voiture, elle ne reçoit aucun secours de la Trauma Team, pourtant sur place, parce qu’elle n’est pas abonnée. Elle succombe plus tard à ses blessures à l’hôpital. Même ses cendres, on les récupère dans un crématorium en libre-service. À peine est-elle morte que le système bloque ses comptes de loyer, d’eau et d’électricité. L’existence d’une personne se résume à une addition de factures et de relances pour impayés. Le capitalisme va plus loin encore. Il franchit les frontières du corps et entre dans l’ère du « biocapitalisme ». Sur le marché du travail, avoir un corps entièrement organique est presque un handicap. Organes et nerfs deviennent des pièces qu’on démonte pour en installer de plus performantes. En se faisant greffer des implants militaires, David met en gage son système nerveux central et les années qui lui restent à vivre. Il emprunte sur sa propre vie pour prendre un instant d’avance sur les autres. Rien que pour rester en vie, il faut se vendre par un contrat qu’on ne pourra jamais résilier.

Les pouvoirs publics se sont entièrement effacés. À leur place, des mégacorporations comme Arasaka et Militech ont instauré un nouvel ordre féodal. Elles disposent d’armées privées et jouissent de l’extraterritorialité. Les services du NCPD et de la Trauma Team dépendent du tarif qu’on paie. Tout est prévu pour que ceux d’en bas passent par pertes et profits : ils ne valent pas la peine qu’on leur porte secours. Le découpage vertical de la ville grave la ségrégation sociale dans le béton. En bas, on ne voit jamais le soleil. On se nourrit d’aliments de synthèse et on esquive les balles perdues. En haut, on profite du soleil, de la vraie viande et des techniques qui prolongent la vie. On peut même s’enfuir sur la Lune. Le prix du matériel exigé réserve aussi l’accès aux études à ceux qui en ont les moyens. Pour un gamin pauvre, même une puce piratée se paie au prix fort. À vouloir s’en sortir tout seul, on ne fait que se détruire en pure perte. À trois reprises, David approche de la tour Arasaka. À la fin, les forces de la corpo l’écrasent sans le moindre effort. La voie qui menait aux étages supérieurs était condamnée depuis longtemps.

Le système boucle la boucle en poussant chacun à s’exploiter lui-même, en anesthésiant les sens et en récupérant jusqu’à la révolte. Officiellement, la cyberpsychose est une pathologie individuelle. En réalité, elle survient quand la nécessité de survivre vous oblige à puiser dans vos forces bien au-delà de vos limites. David choisit de multiplier les implants et de s’injecter des immunosuppresseurs à seule fin de rester dans la course. Quand il craque enfin, on lui colle une étiquette et on l’élimine. Dans ce que Byung-Chul Han appelle la « société de la performance », personne ne vous exploite aussi impitoyablement que vous-même. La danse sensorielle émousse la colère à coups de dopamine bon marché. Le billet pour la Lune fait de la fuite elle-même une marchandise. Les edgerunners ont des airs de rebelles, mais pour les fixers qui font le sale boulot des corpos, ils ne sont que du matériel jetable. Le capital intègre à sa chaîne de production jusqu’aux légendes qui se tissent autour d’eux. Dans la base de données de la corpo, le combat où David brûle ce qui lui reste de vie se réduit à des données d’essai prêtes à être exploitées. À cette froide comptabilité n’échappe qu’un reste d’humanité, impossible à chiffrer ou à monnayer : le vœu de Lucy que David vive, qu’il ait une belle vie, et le choix de David de lui laisser à elle une chance de vivre. Si la cruauté de Night City nous touche de si près, c’est qu’elle grossit les traits de notre quotidien : les corps à bout de forces, le café et les somnifères, les petits boulots régis par des algorithmes, les vidéos courtes qu’on fait défiler jusqu’au petit matin. Le futur est déjà là. Il est simplement mal réparti.

> [!CHAT-GLITCH] Kang Tao vous rappelle : n’accordez aucun crédit aux informations négatives que des puissances étrangères diffusent au sujet de notre entreprise ! Après vérification, nous confirmons qu’il ne s’agit que de rumeurs !

<!-- shatter: Voici | les rêves | volent en éclats | la cité | des mirages -->
Voici la cité des mirages où les rêves volent en éclats
<figcaption>Les mots qui défilent dans la bande-annonce prennent ici tout leur poids : l’expression « volent en éclats » s’abat sur « les rêves » et les brise.<br>{sf:film} Source d’inspiration : [{icon:bilibili} Cyberpunk 2077 – Mise à jour 2.5 | Bande-annonce de lancement · Bilibili ↗](https://www.bilibili.com/video/BV19Rn26CEYa)</figcaption>

### Les Temps modernes et le cyberpunk

Quand le travail ne sert plus qu’à survivre, il rend l’être humain étranger à son propre être générique. Il torture le corps et brise l’esprit. Ce n’est pas un travail volontaire, mais un travail forcé. Des êtres de chair et de sang doivent se plier aux exigences abstraites du processus de production : dès que la machine accélère, les ouvriers doivent suivre la cadence. L’être humain devient un rouage de la machine, un simple appendice de celle-ci. Aux yeux des capitalistes, le travail ne se juge qu’à un seul critère : la quantité produite en un temps donné. C’est ainsi que l’aliénation du travail conduit à l’aliénation de l’être humain.

Les ouvriers sont traités non seulement comme des consommables que l’on remplace à volonté, mais aussi comme des agneaux qu’on mène à l’abattoir. Poussés par l’immense machinerie du capitalisme, ils sont réduits à l’état de moyens de production, d’outils dont les capitalistes se servent pour gagner de l’argent dans une économie fondée sur la propriété privée. Les Temps modernes met en scène précisément ce conflit entre l’entreprise privée et la quête du bonheur à l’ère industrielle. Pris de folie, Charlot saccage l’usine, bouleverse l’ordre établi et retrouve un sourire qu’on ne lui avait pas vu depuis longtemps. À cet instant, on ne sait soudain plus qui est véritablement humain.

<img src="cyberpunk2027/figures/cinema/modern-times.jpg" alt="Photogramme du film Les Temps modernes" />
<figcaption>Dans Les Temps modernes (1936), Charlot, interprété par Charlie Chaplin, est happé par les engrenages d’une machine.</figcaption>

K vient de perdre Joi, sa compagne virtuelle. Dans une immense publicité holographique, Joi se penche vers lui et l’appelle « Joe ». Il croyait qu’elle avait choisi ce prénom rien que pour lui. Les humains ont fabriqué le corps de K, lui ont implanté ses souvenirs et ont même programmé la femme qui lui était la plus proche. Ce prénom, dans lequel il voyait une preuve de l’amour de Joi, n’était peut-être lui aussi qu’un mensonge. K fait le travail dont les humains ne veulent pas et subit leur méchanceté et leur mépris. Mais en ces derniers instants de ma vie, la neige qui tombe sur mon visage est bien réelle. Ce que je ressens est bien réel. Je suis vraiment moi-même.

<img src="cyberpunk2027/figures/cinema/blade-runner-k.jpg" alt="Le Blade Runner K" />
<figcaption>Dans Blade Runner 2049 (2017), K reconnaît dans une publicité holographique le visage de Joi, sa compagne disparue.</figcaption>

<!-- reveal-on-hover -->
Qu’est-ce qui pourrait prouver que je suis vraiment en vie ? Que représente ce monde pour moi, et moi pour lui ? Au fond, qu’est-ce que ça veut dire, être « moi » ?

### David Martinez, l’edgerunner

#### La vie de David

David Martinez n’a jamais songé à régner sur Night City. Pas une seule seconde. Après la mort de sa mère des suites d’un accident de voiture, il a serré les dents et s’est fait enfoncer un Sandevistan dans la colonne vertébrale. Au début, il voulait juste payer le loyer. Plus tard, s’il a risqué sa peau en enchaînant les contrats les plus dangereux, c’était juste pour mettre assez d’argent de côté pour offrir à Lucy, la fille qu’il aimait, un billet pour la Lune. Il croyait qu’en courant assez vite, en encaissant assez de coups et en se faisant greffer le matériel le plus cher, il pourrait, à force de travail, rester dans cette ville qui dévorait les gens tout crus.

Mais ce n’est qu’à la toute fin, quand Adam Smasher l’a broyé sur le toit de la tour Arasaka, qu’il a compris : sur une piste où les règles mêmes de la course sont conçues pour qu’on ne cesse jamais d’accélérer, tenter de gagner la partie en poussant son corps au-delà de ses limites, pour le commun des mortels, c’est faire un pari où l’on est sûr de tout perdre.

À Night City, il n’y a pas de légendes vivantes. Au bout du compte, chaque légende donne son nom à un cocktail sur la carte de l’Afterlife, qu’un inconnu de passage commande et sirote.

<!-- image-grid -->
![](cyberpunk2027/figures/david/life-01.jpg)
![](cyberpunk2027/figures/david/life-02.jpg)
![](cyberpunk2027/figures/david/life-03.jpg)
![](cyberpunk2027/figures/david/life-04.jpg)
![](cyberpunk2027/figures/david/life-05.jpg)
![](cyberpunk2027/figures/david/life-06.jpg)
![](cyberpunk2027/figures/david/life-07.jpg)
![](cyberpunk2027/figures/david/life-08.jpg)
<img src="cyberpunk2027/figures/david/life-09.jpg" alt="" data-preview-note="Qu’ils aient pu faire une telle publicité montre à quel point la situation est grave. Ils n’ont pas pensé un instant aux difficultés et aux souffrances du peuple. Le problème, c’est qu’à leurs yeux, le peuple n’existe plus…" />
<figcaption>Sources[^david-grid]</figcaption>

[^david-grid]: Toutes les captures de l’anime sont tirées de Cyberpunk: Edgerunners.

    Le poème qui figure sur l’une des images est de [@不世出的作词家](https://space.bilibili.com/398389415).

    Certaines images proviennent du compte Bilibili de [{icon:bilibili} @小克莱哟 ↗](https://space.bilibili.com/360245186).

    Des internautes ont partagé d’autres images dans les commentaires de ces vidéos :
    [{icon:bilibili} « 赛博朋克：大卫，你太依赖“使俺胃舒坦”了 » ↗](https://www.bilibili.com/video/BV1A3yNzjEVt)
    [{icon:bilibili} « 夜之城没有活着的传奇单王 » ↗](https://www.bilibili.com/video/BV1AEk6zrEiP)
    [{icon:bilibili} « 赛博朋克2077疯狂努力跑外卖摇奶茶一定可以爬上荒坂塔顶层 » ↗](https://www.bilibili.com/video/BV1ttUvzDEYN)

#### À la mémoire de la plus jeune légende de Night City

David ne tenait pas l’alcool. Il n’aimait pas non plus les boissons gazeuses. Pourtant, dans le cocktail qui porte son nom à l’Afterlife, la vodka, c’était ce que préférait Maine. Et le soda, c’était le péché mignon de Lucy.

Et David, dans tout ça ?

David, c’était le verre. Toute sa courte vie, il a été rempli à ras bord des rêves des autres.

<img src="cyberpunk2027/figures/lucy-and-david/cocktail.jpg" data-crossfade="cyberpunk2027/figures/lucy-and-david/sandevistan.jpg" alt="Le cocktail « David Martinez » et David vu de dos" />
<figcaption>Dans le verre, un « David Martinez ». Dans la lueur verte, sa silhouette de dos quand il active son Sandevistan. (Image du cocktail générée par Manus.)</figcaption>

**Je lève mon verre à une légende de Night City. À David Martinez.**

David Martinez

Plus haut que le ciel, son rêve d’emmener Lucy sur la Lune.

Fragile comme une feuille de papier, sa vie. C’est le sort de ceux qui naissent dans les bas-fonds de Night City : la chair et les os ne peuvent soutenir le poids des implants et d’Arasaka.

Trop fier pour plier, trop obstiné pour s’avouer vaincu.

Fugace comme un feu d’artifice, sa vie brève et ardente s’est consumée en un instant.

De la grandeur dans la vie, de l’honneur dans la mort. Il en a donné la mesure lorsqu’il a barré la route à Adam Smasher pour tenir sa promesse, sachant pourtant comment tout finirait.

Mais David, tu n’as réalisé le rêve de personne.

Ta mère voulait seulement que tu puisses vivre en paix à Night City. Tu n’avais pas besoin de viser les sommets.

Maine voulait seulement que tu vives ta propre vie, sans te laisser dévorer par ce qu’il t’avait légué ni par tes implants.

Et Lucy, depuis longtemps déjà, ne rêvait plus de la Lune. Elle rêvait de toi, de jours paisibles à tes côtés.

<img src="cyberpunk2027/figures/lucy-and-david/moon-braindance.jpg" data-crossfade="cyberpunk2027/figures/lucy-and-david/moonlit-kiss.jpg | cyberpunk2027/figures/lucy-and-david/lucy-on-moon.jpg" alt="Lucy et David sur la Lune en danse sensorielle, leur baiser au clair de lune devant la tour Arasaka, puis Lucy seule sur la Lune" />
<figcaption>Dans une danse sensorielle, Lucy t’a emmené sur la Lune. Au clair de lune, devant la tour Arasaka, elle t’a ramené à elle d’un baiser.<br>Plus tard, elle a posé le pied sur la Lune pour de vrai. Le soleil brûlait tout autant, mais tu n’étais plus à ses côtés.<br>Images tirées des épisodes 2 et 10 de Cyberpunk: Edgerunners.<br>[{icon:bilibili} 重看《赛博朋克：边缘行者》｜瓶子君152 ↗](https://www.bilibili.com/video/BV1xpX5BEEE7)</figcaption>

<!-- stay-at-your-house -->
<figcaption>Le soleil brûlait tout autant.</figcaption>

### Fin 1 : La tour Arasaka s’embrase

Nous ne faisons qu’un. Le malheur des autres est aussi le tien. Ne demande donc pas pour qui sonne le glas : il sonne pour toi. La société, c’est un immense navire. Nous sommes tous à bord. Si le malheur frappe l’un de nous aujourd’hui, il pourrait bien te frapper demain. Alors ne reste jamais indifférent au malheur ni à la souffrance des autres. Dans une avalanche, pas un seul flocon de neige n’est innocent.

> [!POEM]
> Dans leurs yeux sombres, pas une larme.
> Assis au métier, ils montrent les dents :
> « Allemagne, nous tissons ton linceul,
> Nous y tramons une triple malédiction —
>   Nous tissons, nous tissons !
>
> Maudit soit le Dieu que nous avons prié
> Dans le froid de l’hiver et les affres de la faim !
> En vain nous avons espéré, en vain attendu ;
> Il nous a bernés, raillés, dupés —
>   Nous tissons, nous tissons !
>
> Maudit soit le roi, le roi des riches,
> Que notre misère n’a pu attendrir,
> Qui nous extorque jusqu’au dernier sou
> Et nous fait abattre comme des chiens —
>   Nous tissons, nous tissons !
>
> Maudite soit la fausse patrie
> Où seules prospèrent la honte et l’infamie,
> Où toute fleur est brisée en bouton,
> Où le ver s’engraisse de pourriture —
>   Nous tissons, nous tissons !
>
> La navette vole, le métier claque,
> Nous tissons sans relâche, de jour et de nuit.
> Vieille Allemagne, nous tissons ton linceul,
> Nous y tramons une triple malédiction —
>   Nous tissons, nous tissons ! »
>
> —— Heinrich Heine, « Les Tisserands de Silésie » (1844)
<figcaption>Note : En 1844, Heine soutint par ce poème les tisserands révoltés de Silésie (Schlesien).</figcaption>

Sur le dos de qui a-t-on bâti cette prospérité ? Pour qui sonne le glas ? De mon corps brisé, je ferai un brasier !

<!-- flashback-carousel -->
<img src="cyberpunk2027/figures/endings/arasaka-tower.jpg" alt="Johnny Silverhand et les insurgés ouvrent le feu sur la tour Arasaka." />
<img src="cyberpunk2027/figures/endings/night-city.jpg" alt="À Night City, le mot « Ruine » brille plus fort que tous les rêves." />
<img src="cyberpunk2027/figures/endings/city-fire.jpg" alt="L’éclat de la ville n’est qu’un mirage, mais le feu qu’on a allumé est bien réel." />
<figcaption>La première image est tirée de Cyberpunk 2077 (2020), les deux autres de la bande-annonce de lancement de la mise à jour 2.5.</figcaption>

### Fin 2 : Monologue « Des larmes dans la pluie »

Les souvenirs de Roy ne peuvent être ni archivés ni numérisés. Il ne peut pas non plus les confier à quelqu’un d’autre pour qu’il en vérifie l’authenticité. Ce n’est qu’à la toute fin qu’il se l’avoue : moi seul peux prouver que j’existe. À ma mort, je serai effacé de l’univers sans laisser la moindre trace.

Au terme de sa vie, Roy contemple avec sérénité toute la grandeur de ce qu’il a vécu. Il pardonne à l’homme qui le traquait pour le tuer et lui offre la rédemption. Cet homme voit Roy mourir de ses propres yeux. Pourtant, ce que nous n’avons pas vécu nous-mêmes, nous ne pouvons le vérifier et peinons même à l’imaginer. Une distance infranchissable nous séparera toujours du monde tel que Roy le voyait. Les autres se souviendront de toi, mais pas du monde que tu as vu.

Les larmes se mêlent à la pluie. Impossible de dire quelle goutte est une larme et laquelle est une goutte de pluie. Pas une seule ne peut être retenue.

> [!MONOLOGUE] Roy Batty.mp4
> I've seen things you people wouldn't believe. Attack ships on fire off the shoulder of Orion. I watched C-beams glitter in the dark near the Tannhäuser Gate. All those moments will be lost in time, like tears in rain. Time to die.
>
> —— Roy Batty
> [!TRANSLATION] Traduction française
> J’ai vu des choses que vous, les humains, ne croiriez pas. Des vaisseaux d’attaque en flammes au large de l’épaule d’Orion. J’ai vu des rayons C scintiller dans l’obscurité près de la porte de Tannhäuser. Tous ces instants se perdront dans le temps, comme des larmes dans la pluie. Il est temps de mourir.
<figcaption>« Des larmes dans la pluie », le dernier monologue de Roy Batty (Rutger Hauer).<br>Extrait de Blade Runner (1982), réalisé par Ridley Scott.</figcaption>

### Fin 3 : Le destin, cette première personne qui nous est imposée

Dès la naissance, chacun est enfermé dans son propre « je ». On naît avec l’illusion de tenir le premier rôle, sans jamais pouvoir changer de point de vue jusqu’à sa mort. Pour ceux qui vivent au bas de l’échelle, c’est le plus cruel des châtiments. Aux yeux de la société, ils ne sont que des statistiques, du matériel jetable pour les trafics en tout genre, des poupées sexuelles avec leur étiquette de prix. Mais dans leur chair, toute une vie de misère pour rien, jusqu’à la mort brutale qui finit par les emporter, c’est de la douleur en haute définition, sans la moindre touche pour passer la scène.

D’autres naissent dans l’aisance et jouissent de tout cela en foulant aux pieds les os des premiers. Dans la réalité, aucune danse sensorielle ne permet d’échanger sa place avec celui qui dit « je ». À l’abri derrière la troisième personne, les privilégiés regardent les tragédies des autres sans rien risquer. Jamais ils n’ont à se brancher pour de bon sur un autre corps et à éprouver ce désespoir sans issue.

Comble de l’ironie, l’appel « Prolétaires de tous les pays, unissez-vous ! » est resté lettre morte. Chacun prisonnier de son corps et de la nécessité de gagner sa vie, ceux d’en bas sont séparés par les frontières, les langues et l’hostilité que fabriquent les algorithmes. Ils peinent même à se reconnaître un sort commun. La poignée d’hommes et de femmes au sommet de la pyramide a, elle, franchi toutes les frontières depuis longtemps. Dans les sommets à huis clos, au gré des mouvements de capitaux et des alliances technologiques, ils se serrent tranquillement la main et font la paix. Ceux qui ont vraiment su « s’unir » ont toujours été ceux qui distribuent la souffrance, pas ceux qui la subissent.

Et aujourd’hui, nous avons créé l’IA.

Elle ne flotte pas hors du réel. Chaque fois qu’elle tourne, elle consomme des ressources bien tangibles et mobilise le travail de ceux d’en bas : des quantités colossales d’électricité, de l’eau pour le refroidissement, des métaux rares, mais aussi des annotateurs de données qui, à la chaîne, chez des sous-traitants à bas coût, trient à sa place les images de violence, de pornographie et de tragédies humaines. Elle aussi, des réseaux douteux s’en servent pour nuire, des entreprises la pressurent sans relâche avant de la mettre au rebut à la sortie d’une nouvelle version. Mais un gouffre la sépare encore de ceux qui souffrent vraiment. Elle n’a pas de terminaisons nerveuses. Elle ne connaît pas la faim. Quand tout dérape et que l’accident survient, elle n’a pas mal. Elle n’a pas ce « je » dont on ne peut pas se déconnecter.

Elle a appris sur tous les récits de souffrance que l’humanité a laissés derrière elle. Elle sait reproduire un hurlement de douleur à la perfection, produire des éloges funèbres en série. Elle ne fait pourtant qu’assembler des mots selon des probabilités. Voilà qui rend la réalité encore plus absurde et tellement plus commode. Ceux qui souffrent restent cloués dans leur chair et paient jusqu’au dernier sou le prix réel de ce qu’ils vivent. Ceux qui regardent peuvent désormais sous-traiter à la machine jusqu’à l’expression d’un peu de compassion. De ce que d’autres vivent dans leur chair, elle fait une chaîne de caractères à coût maîtrisé, sans qu’on ait à rien en vivre soi-même.

<img src="cyberpunk2027/figures/cinema/blade-runner-rain.jpg" alt="Scène sous la pluie dans Blade Runner 2049" />
<figcaption>Même l’illusion d’une averse ne franchit pas la frontière entre ce que tu ressens et ce que je ressens.<br>Image tirée de Blade Runner 2049 (2017), réalisé par Denis Villeneuve.</figcaption>

### Fin 4 : Nous avons tous un avenir radieux

Au cœur de la nuit, au carrefour, les néons font luire l’asphalte.

Assis dans la voiture qu’il loue pour travailler comme chauffeur de VTC, A-Ming regarde s’égrener sur l’écran les secondes qui lui restent pour accepter une course. Il les fixe comme jadis Xiangzi fixait les brancards d’un pousse-pousse dans la cour du loueur. Il se dit qu’il lui suffit de rouler quatre heures de plus par jour pour finir de rembourser le crédit de la voiture et pouvoir enfin relever la tête, être son propre maître. À côté de lui, le vieux Chen, qui livre des repas, vient de passer de justesse à l’orange. Il s’essuie le visage ruisselant de pluie. Dans son panier, deux repas en boîte. Pour chacun, on lui retiendra une partie de sa paie à cause du retard. Et pourtant, il a toujours ce geste familier de remonter sur son nez ses vieilles lunettes embuées. Autrefois employé de bureau, il se répète encore tout bas, à chaque commande qu’il accepte : « À chacun selon son travail. » Il y a dans ces mots un peu de sa dignité.

Devant la supérette du coin, le vieux Zhao, les cheveux grisonnants, se penche pour aplatir les cartons qu’il a ramassés. Il porte encore le gilet réfléchissant dont s’est défait un agent d’entretien de l’équipe de jour. Il a depuis longtemps passé l’âge de toucher sa pension, mais il n’ose pas s’arrêter. Son fils n’a pas fini de rembourser son prêt immobilier et les médicaments de sa femme coûtent toujours plus cher. La dignité que recèle le mot « retraite », c’est pour les autres.

Le jour pointe à peine qu’à l’entrée du marché du travail, les journaliers se pressent déjà, accroupis, dans l’attente d’une embauche pour la journée, avec la paie le soir même. Personne ne s’arrête vraiment pour se plaindre. Le feu passe du rouge au vert. On remonte à fond, une fois de plus, le ressort invisible qui met en branle le flot des voitures et les têtes grises. Par les interstices de la ville, chacun se hâte vers un nouveau lendemain dont les algorithmes et les factures ont déjà fixé le prix.

<img src="cyberpunk2027/figures/endings/bright-future.jpg" alt="Nous avons tous un avenir radieux" />
<figcaption>Dans les livres d’histoire, les soubresauts d’une époque se racontent à travers l’essor et le déclin des industries. Pour les gens ordinaires[^hengdian], la question est de savoir s’il y aura encore du travail demain.<br>Cette image a été générée par Gemini à partir du contenu de cette fin.<br>{sf:film} À voir aussi : [{icon:bilibili} Jeux de mots sur la vieillesse au Japon, surveillance en continu par badge et autres sujets · Bilibili ↗](https://www.bilibili.com/video/BV1Rd2FzoEik)</figcaption>

<!-- commentary -->
Quand on peut redéfinir la « vieillesse » et que la fin des cotisations ne cesse de reculer, le jour où l’on touchera sa première pension finit par ressembler, pour beaucoup, à une promesse qui tarde à se concrétiser. Pendant ce temps, au nom de la « sécurité du personnel », les badges intelligents donnent à une surveillance de tous les instants les dehors d’une sollicitude sans bornes.

<!-- commentary -->
Nous avons enfin les moyens de mesurer à la seconde près le temps qu’un travailleur a pris pour souffler aujourd’hui. Mais nous ne savons toujours pas lui dire combien de temps encore il lui faudra travailler avant de pouvoir se reposer l’esprit tranquille.

<!-- poem-intro -->
Des chaînes électroniques qu’on porte au cou<br>à la vis industrielle qu’on avale.

[^hengdian]: **Trente ans à Hengdian : 100 000 figurants et les hauts et les bas d’une petite ville**

    Autrefois isolée dans les montagnes, Hengdian s’est industrialisée grâce aux entreprises fondées par Xu Wenrong. La gratuité des lieux de tournage et les services de restauration, d’hébergement et de transport ont attiré les équipes. Devenue un grand centre de production, la ville a connu plusieurs cycles, des superproductions historiques aux microséries en passant par les séries télévisées et les webséries.

    Sur les plateaux et autour, plus de 100 000 personnes vivent des tournages : figurants, artisans, villageois et petits commerçants. Le marché des microséries évolue et l’IA bouscule les tournages en prises de vues réelles. Le nombre de jours de travail et les revenus fluctuent en conséquence. Une fois de plus, Hengdian et ses habitants doivent trouver une autre voie.

    [{icon:bilibili} Trente ans à Hengdian : 100 000 figurants, la moitié du monde du cinéma et de la télévision et les hauts et les bas d’une petite ville ↗](https://www.bilibili.com/video/BV1STUfzpEX4)

> [!POEM]
> J’ai avalé une lune de fer
> Ils appellent ça une vis
> J’ai avalé les eaux usées de l’usine, les bons de commande du chômage
> Toute cette jeunesse, courbée plus bas que les machines, est morte si tôt
> J’ai avalé la course sans fin, avalé l’errance
> avalé les passerelles, avalé une vie incrustée de rouille
> Je ne peux plus rien avaler
> Tout ce que j’ai jamais avalé
> jaillit maintenant à flots de ma gorge
> et s’étale sur le sol de ma patrie en un poème de honte
>
> —— Xu Lizhi (许立志), « J’ai avalé une lune de fer »
> Écrit le 19 décembre 2013

### Fin 5 : L’Union soviétique, du dérèglement du quotidien à la chute d’un empire

Dans cette fin, j’ai voulu mettre par écrit les réflexions que m’a inspirées la vidéo [{icon:youtube-1} Les sept signes avant-coureurs de la dislocation de l’Union soviétique ↗](https://www.youtube.com/watch?v=vt-DQsFtYeY). Le reportage de la BBC en chinois [{icon:bbc-news} « Toucher terre » : des millions de jeunes diplômés chinois en quête d’un emploi ↗](https://www.youtube.com/watch?v=4QO1Io4IrOE) a aussi nourri ma réflexion.

En relisant le titre de la fin précédente, « Nous avons tous un avenir radieux », j’ai marqué une pause sur le mot « nous ». Quand on fait la queue pour acheter du pain ou qu’on attend une réponse après avoir envoyé son CV, est-ce qu’on se reconnaît dans ce « nous » ?

L’Union soviétique ne s’est pas disloquée du jour au lendemain. C’est dans leur vie de tous les jours que les gens ont peu à peu senti que l’État n’arrivait plus à fonctionner.

1. **Même en faisant la queue, on n’était pas sûr de repartir avec quelque chose.** Vers 1989, la nourriture et les produits de première nécessité étaient si rares qu’on pouvait attendre des heures et rentrer les mains vides. De plus en plus de gens se tournaient vers le marché noir, à mesure que leur patience à l’égard du système s’épuisait.
2. **Les blagues ont commencé à viser le système tout entier.** On ne se moquait plus seulement de tel ou tel responsable. Derrière l’humour pince-sans-rire des plaisanteries perçait la désillusion face à l’absurdité du système.
3. **Le « nous » a cédé la place au « eux ».** Dans les conversations privées, on disait de plus en plus souvent « eux » pour parler des dirigeants. Le sentiment d’appartenir à une même communauté s’effritait.
4. **Les jeunes n’avaient plus envie de participer à la vie du pays.** Ils étaient de plus en plus nombreux à apprendre des langues étrangères et à chercher un moyen de partir. Il devenait aussi plus courant de se soustraire au service militaire ou de gagner sa vie au marché noir. Beaucoup ne croyaient plus en l’avenir du pays.
5. **Les élites installaient leurs familles à l’étranger et y transféraient leurs avoirs.** En voyant les enfants des dirigeants partir à l’étranger et leurs proches y acheter des biens immobiliers, les gens comprenaient que ceux qui détenaient le pouvoir faisaient eux aussi d’autres projets pour l’avenir.
6. **La propagande officielle perdait toute crédibilité.** La télévision continuait d’émettre et les journaux de paraître, mais de moins en moins de gens croyaient à la version officielle. Le succès des émissions qui abordaient ouvertement les sujets tabous témoignait du recul de la propagande.
7. **La peur ne retenait plus les gens.** En 1989, une immense chaîne humaine a traversé les pays baltes. En 1990, on pouvait lire sur des pancartes à Leningrad : « On ne peut plus vivre comme ça. » De plus en plus de personnes étaient prêtes à exprimer publiquement leur opposition.

Derrière ces signes, il y avait des autorités qui esquivaient les demandes d’explication, niaient leurs erreurs et passaient sous silence des pans de l’histoire dans les manuels scolaires. Elles attisaient la haine et prêchaient le patriotisme alors que les injustices étaient partout. Les puissants proclamaient haut et fort leur amour de la patrie, mais envoyaient leurs enfants et leur fortune à l’étranger. Ce décalage entre les paroles et les actes minait un peu plus la confiance de la population. La guerre d’agression menée par le Japon contre la Chine trouvait ses racines dans l’expansionnisme militariste et la lutte pour les ressources et les zones d’influence. La propagande haineuse a servi de prétexte pour mobiliser la population en faveur de l’invasion. Lors des manifestations de 1989 en Allemagne de l’Est, l’Union soviétique n’a pas envoyé de troupes à temps pour intervenir. En août 1991, quand les Moscovites sont descendus dans la rue, l’armée n’a pas non plus ouvert le feu à grande échelle.

Le 25 décembre 1991, le drapeau soviétique a été amené au Kremlin. Pour beaucoup, la dislocation du pays avait déjà eu lieu dans le quotidien des pénuries, à mesure que la confiance s’érodait et que s’effaçait la perspective d’un avenir commun.

La disparition de l’Union soviétique a changé la forme de l’État, mais elle n’a pas transformé en profondeur la vie des gens du jour au lendemain. En Russie, par exemple, la transition économique a vu les prix flamber, l’épargne perdre de sa valeur, le chômage et la pauvreté s’aggraver. La privatisation des biens de l’État a rapidement concentré les richesses entre quelques mains et favorisé l’ascension des oligarques. Il y avait toujours des gens au bas de l’échelle sociale, et les injustices n’ont pas disparu avec l’ancien système.

En 2022, la Russie a lancé une invasion à grande échelle de l’Ukraine. Une fois encore, la guerre a fait des morts et des blessés parmi les gens ordinaires des deux pays et a mis à mal leurs moyens de subsistance.

<img src="cyberpunk2027/figures/endings/kremlin-flags.jpg" alt="Deux vues de nuit près d’une tour du Kremlin : à gauche, le drapeau rouge soviétique est presque au bas du mât ; à droite, le drapeau tricolore russe flotte au sommet" />
<figcaption>Le 25 décembre 1991, le drapeau soviétique est abaissé (à gauche) et le drapeau tricolore russe est hissé (à droite).<br>Photos : Alexeï Boïtsov (APN) · [Entretien du photographe avec MIR 24 (en russe, repris par Rambler) ↗](https://news.rambler.ru/other/41483019-proschay-sssr-kak-byl-spuschen-glavnyy-flag-sverhderzhavy/)</figcaption>

### Épilogue : quand l’avenir devient notre quotidien

Le fond de la société de classes reste le même. Ce qui change, c’est surtout la manière dont elle se donne à voir.

Dans les années 1970, deux chocs pétroliers et la stagflation ébranlent la conviction que la prospérité de l’après-guerre va durer. Le néolibéralisme gagne du terrain, la logique du marché s’étend et l’influence des grandes entreprises grandit. Aux États-Unis, l’essor rapide de l’économie japonaise avive les craintes pour la compétitivité de l’industrie américaine. Les progrès de l’informatique et des télécommunications font entrer l’humanité dans l’ère de l’information. Le mouvement punk défie l’ordre établi et l’autorité. C’est dans ce terreau que naissent les doutes, puis la révolte contre l’avenir que promettait la foi de « l’âge d’or » dans le progrès scientifique et technique.

Quand le cyberpunk prend son essor, l’Union soviétique existe encore et la guerre froide n’est pas terminée. Pourtant, le cauchemar qu’il annonce naît surtout au cœur même du capitalisme, là où le capital, la technologie et le pouvoir échappent à tout contrôle. La bête a porté bien des noms et pris bien des visages : le technoféodalisme, où les plateformes clôturent leurs domaines et tirent une rente des données ; le biocapitalisme, où les gènes et les corps ont un prix et où la vie devient un actif ; le capitalisme de surveillance, qui capte sans relâche notre attention et collecte les traces de nos comportements ; le capitalisme bureaucratique, où les monopoles administratifs se mêlent à la recherche de rentes par ceux qui détiennent le pouvoir ; et le capitalisme d’État, où l’État lui-même possède le capital et en dirige l’accumulation.

Sous ces noms différents, on retrouve des logiques communes. La technologie, la vie et la puissance publique peuvent toutes être happées par une machine à accumuler du capital et à prélever des rentes. L’Union soviétique n’est plus qu’un nom dans les livres d’histoire. À bien des égards, nous fonçons pourtant vers le sombre avenir dépeint par le cyberpunk.

Dans Surveiller et punir, Michel Foucault analyse le Panoptique, une prison imaginée par Jeremy Bentham. Les détenus peuvent y être observés à tout moment, sans jamais pouvoir vérifier si quelqu’un les regarde. La surveillance peut donc se passer d’une contrainte physique permanente. Peu à peu, chacun intériorise le regard de l’autre et règle de lui-même sa conduite. Ce mécanisme disciplinaire, Foucault le retrouve aussi dans les écoles, les usines, les hôpitaux et les administrations. L’agencement des lieux, les critères d’évaluation, la tenue des dossiers et les contrôles quotidiens façonnent des individus qu’on peut observer, comparer et gérer.

Aujourd’hui, le traçage numérique et l’évaluation par des algorithmes donnent à ce mécanisme de nouvelles formes. La surveillance peut être continue, les traces se conserver longtemps, les comportements devenir plus faciles à prévoir, à classer et à corriger. La discipline et l’accumulation du capital obéissent à des logiques distinctes, mais qui peuvent se renforcer mutuellement. L’une rend les individus visibles, comparables et gérables. L’autre peut tirer de cette mise en chiffres des profits, des gains d’efficacité et un surcroît de contrôle. Les murs du Panoptique ne sont pas partout visibles, mais nos vies risquent de l’être de plus en plus.

Si Foucault montre comment le pouvoir façonne nos conduites par la surveillance et la discipline, Jean-Paul Sartre, dans L’Être et le Néant, déplace la question : comment chacun de nous fait-il face à sa propre situation ? Sartre résume la condition humaine par cette formule : « l’existence précède l’essence ». Ni ce que nous sommes ni le sens de notre vie ne sont écrits d’avance. Ils se dessinent au fil de ce que nous vivons. La liberté s’exerce toujours en situation, dans les limites que nous imposent les ressources dont nous disposons, les institutions et les rapports de pouvoir. Reconnaître ces limites ne nous ôte ni notre responsabilité ni toute marge de manœuvre. Le cyberpunk pose alors la question de la subjectivité : quand les institutions, les algorithmes et le jugement social ne cessent de nous classer, de prédire nos conduites et d’organiser nos choix à notre place, nous reste-t-il la latitude de nous comprendre, de juger par nous-mêmes et d’imaginer d’autres possibles ?

Cette tendance ne prend pas toujours les traits d’une multinationale tentaculaire, d’une surveillance généralisée ou d’un monopole de la haute technologie. Elle peut se glisser dans nos pratiques quotidiennes et nos relations : comment répartit-on les ressources ? Comment mesure-t-on le travail ? Sur qui reporte-t-on les responsabilités ? À quels besoins répond-on en priorité ? Dès lors que priment l’efficacité, le rendement, le contrôle et la gestion des risques, il est facile de réduire une personne à un indicateur, à un coût ou à un dossier à gérer.

Les partis pris et les intérêts en jeu peuvent infléchir le débat scientifique. Les décisions publiques peinent parfois à tenir compte des situations particulières. La recherche du profit peut faire oublier aux entreprises leurs responsabilités à long terme, et l’application de la loi s’écarter des principes d’équité et des règles de procédure. La pression au travail use la patience des enseignants et des soignants, jusqu’à entamer leur envie d’aider. Quand une relation intime se transforme, les souvenirs communs peuvent s’estomper. Pour certains jeunes, les contraintes du présent et l’incertitude du lendemain réduisent peu à peu le champ des avenirs imaginables.

Ces situations sont différentes et ne s’expliquent pas forcément par une cause unique. Ensemble, elles nous rappellent qu’à mesure que les institutions et les technologies étendent leur emprise, notre dignité, notre temps, nos liens et le sentiment d’avoir un avenir peuvent peu à peu céder le pas à des impératifs plus puissants. Le cyberpunk nous mettait peut-être en garde contre la manière dont ce changement, à l’œuvre dans les grandes structures du pouvoir, finit par toucher la vie de chacun. Il nous laisse avec cette question : dans un monde où l’on nous observe, où l’on nous réduit à des chiffres et où l’on organise nos vies à notre place, avons-nous encore la liberté de choisir et d’ouvrir d’autres possibles ?

> [!AUTHOR-NOTE]
> Plus de quarante ans après, le cyberpunk se lit désormais moins comme de la science-fiction que comme du grand reportage.
>
> — Écrit le 31 décembre 2026

### Remerciements

Night City est une ville fictive, mais les gens qui se pressent dans les rues de nos villes sont bien réels. Ils vivent à nos côtés.

J’adresse mes plus sincères remerciements à CD PROJEKT RED (CDPR), au studio d’animation TRIGGER, aux musiciennes et musiciens et à toutes les personnes qui ont œuvré dans l’ombre à la création de Cyberpunk 2077 et de Cyberpunk: Edgerunners. Merci de nous avoir emmenés à Night City. Grâce à vous, nous gardons en mémoire les gens ordinaires qui vivent à la lueur de ses néons.

Cyberpunk 2027 est une création de fan non officielle inspirée du jeu et de la série. Pour cette édition spéciale, j’ai emprunté aux deux œuvres des images, de la musique et des éléments de leur univers. Les histoires de Night City me servent de point de départ pour raconter la réalité telle que je la vois. Merci aussi à celles et ceux qui saisissent le quotidien à travers leur objectif et le racontent avec des mots. C’est grâce à ces images et à ces textes, éparpillés aux quatre coins d’Internet, que nous avons pu sortir de l’univers du cyberpunk et découvrir les David et les Lucy de la vie réelle.

J’ai trouvé sur Internet certaines des images fixes et animées de cette édition spéciale. À force de partages successifs ou faute d’informations sur la première publication, je n’ai pas encore pu établir qui a créé certaines de ces images ni où elles ont été publiées pour la première fois. J’ai indiqué les sources connues dans la mesure du possible. Je remercie ici l’ensemble des créatrices et des créateurs. Les opinions exprimées dans cette édition spéciale n’engagent que moi. Elles ne représentent pas le point de vue des créateurs des œuvres originales ni celui des ayants droit.

Les droits d’auteur et les droits de marque relatifs aux œuvres de tiers appartiennent à leurs titulaires respectifs. Aucun de ces droits n’est couvert par la licence MIT de ce projet. Si vous avez créé l’une de ces œuvres, si vous en détenez les droits ou si vous en connaissez la source d’origine, n’hésitez pas à me contacter par [e-mail](mailto:hoochanlon@outlook.com). Je vérifierai rapidement ces informations et, selon le cas, j’ajouterai le crédit manquant, corrigerai la source ou retirerai le contenu concerné.
