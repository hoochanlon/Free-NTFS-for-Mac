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

Dans **État et indications**, les **Notifications de la Dynamic Island** affichent la progression et les messages en haut de la fenêtre. **Afficher les annulations dans la Dynamic Island** est désactivé par défaut et nécessite ces notifications pour indiquer brièvement l’opération annulée. **Anneau de progression dans la barre des menus** (activé par défaut) et **État dynamique dans la barre des menus** se règlent séparément.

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
> ![16+](images/cyberpunk2027/ratings/rating-16-plus.svg)
> ![Violence](images/cyberpunk2027/ratings/rating-violence.svg)
> ![Sang](images/cyberpunk2027/ratings/rating-blood.svg)
> ![Allusions sexuelles](images/cyberpunk2027/ratings/rating-sexual-themes.svg)
> ![Langage grossier](images/cyberpunk2027/ratings/rating-bad-language.svg)
> ![Détresse psychologique](images/cyberpunk2027/ratings/rating-distress.svg)
> ![Abus de substances](images/cyberpunk2027/ratings/rating-substances.svg)
> ![Flashs lumineux rapides](images/cyberpunk2027/ratings/rating-flashing-lights.svg)
>
> Ce chapitre contient des scènes de violence avec du sang, des descriptions de morts, des allusions sexuelles et des propos grossiers. Il évoque aussi des crises psychologiques et l’abus de substances addictives, et fait allusion au suicide. Ces contenus peuvent heurter la sensibilité de certaines personnes.
>
> Risque lié à la photosensibilité
> Certaines scènes comportent des flashs lumineux rapides. Si vous êtes sensible aux stimulations lumineuses, faites preuve de prudence en regardant ces images.
>
> Lecture recommandée à partir de 16 ans.

### Changer l’arrière-plan avec l’Œil cybernétique

Dans la barre d’outils en haut de la fenêtre, cliquez sur {icon:cyber-eye} **Œil cybernétique** pour ouvrir les **Réglages de l’arrière-plan**. Pour appliquer ce thème, sélectionnez dans **Arrière-plans intégrés** la scène de nuit encadrée en bleu ci-dessous. Pour utiliser votre propre image ou vidéo comme arrière-plan, cliquez sur **Ajouter une image ou une vidéo**.

![](images/cyberpunk2027/figures/2027-01.jpg)
<figcaption>Les fonds d’écran intégrés aux premières versions proviennent d’une vidéo de [{icon:bilibili} @保安队长叶大宝 ↗](https://www.bilibili.com/video/BV1pSkmzYE1e) et de ses commentaires.</figcaption>

### Radio Night City (ニガテ) <!-- toc: Radio Night City -->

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

### SAMURAI : le masque de Hannya et la rage de la rue <!-- toc: SAMURAI -->

<!-- flashback-carousel -->
<img src="images/cyberpunk2027/figures/2027-02.jpg" alt="Un masque de démon rugit dans les flammes : le totem du rock de Night City brûle à jamais" />
<img src="images/cyberpunk2027/figures/2027-03.jpg" alt="L’âme du rock dans l’ombre : le bout d’une cigarette rougeoie. Le micro attend en silence le cri qui va jaillir." />
<img src="images/cyberpunk2027/figures/2027-04.jpg" alt="Un bond au-dessus de la scène : entre les projecteurs et la marée humaine, une silhouette embrase toute la démesure de Night City." />
<img src="images/cyberpunk2027/figures/2027-05.jpg" alt="Une étreinte sous les néons : une tendresse aux teintes froides, fugace mais bien réelle dans cette ville cruelle." />
<img src="images/cyberpunk2027/figures/2027-06.jpg" alt="Mains enlacées : les doigts se referment sur les poignets. Le cyan se mêle au rose et au violet. Entre doux gémissements et souffles courts, le désir monte." />
<figcaption>1 : logo de SAMURAI (Cyberpunk 2077) · 2–5 : Cyberpunk: Night City Stories</figcaption>

**L’emblème de la révolte des rockerboys.** SAMURAI, c’était le groupe de chrome rock de Johnny Silverhand. La musique était leur arme contre les mégacorpos comme Arasaka et Militech, qui exploitaient les gens et les dépouillaient de leur humanité. Ce masque incarnait autrefois ce que les corpos redoutaient le plus : voir ceux d’en bas se dresser contre le système.

**De chair et de métal, mi-démon, mi-machine.** À force de tailler dans les corps et de les remodeler à coups d’implants, on ne sait plus où finit l’humain et où commence la machine. C’est le quotidien des gens ordinaires de Night City. Même leur corps ne leur appartient plus tout à fait.

**L’ironie d’une révolte à vendre.** Des décennies après la séparation du groupe, ce logo autrefois radical s’étale sur des blousons et des produits dérivés fabriqués en série. Le capitalisme va jusqu’à digérer l’esprit de révolte pour nous le revendre. C’est un grand classique du cyberpunk.

**Le symbole de la résistance finit en étiquette de marque.** Mais l’esprit de ceux qui vivent en marge n’appartient ni aux élites ni aux corpos. Il appartient à la rue, aux chiffonniers et aux edgerunners qui vivent hors la loi. Pas question de se laisser dresser par une mégacorpo. Plutôt devenir des démons que des samouraïs dociles.

### David et Lucy dans la vraie vie

À Night City, David a un Sandevistan. Dans la vraie vie, il n’a qu’un vélo électrique et un compte à rebours qui le talonne sans répit à chaque livraison.

À Night City, Lucy rêve de s’échapper de cette ville. Dans la vraie vie, elle espère peut-être simplement finir son service un peu plus tôt aujourd’hui et que ses jambes et ses pieds endoloris tiendront encore le temps de rentrer à pied dans la chambre qu’elle loue.

Puissent David et Lucy, dans ce monde, aller ensemble sur la Lune.

<!-- image-row -->
![](images/cyberpunk2027/figures/2027-07.jpg)
![](images/cyberpunk2027/figures/2027-08.gif)
![](images/cyberpunk2027/figures/2027-09.jpg)

> [!CHAT-LEFT] David : Lucy, dès que j’ai livré cette commande, je nous trouve un appart à Country Garden.
> [!CHAT-RIGHT] Lucy : David, commence par désactiver l’acceptation automatique des commandes.
> [!CHAT-SYSTEM] Système : Vous avez une nouvelle commande de repas à livrer. Merci de la traiter sans tarder.

<!-- image-row -->
![](images/cyberpunk2027/figures/2027-10.jpg)
![](images/cyberpunk2027/figures/2027-11.jpg)
![](images/cyberpunk2027/figures/2027-12.jpg)

![](images/cyberpunk2027/figures/2027-13.jpg)

### La cyberpsychose dans la société de la performance
<!-- glitch-heading: cyberpsychose; collapse: société de la performance; heartbeat: dans -->

<!-- glitch-keywords -->
Asphyxie, désespoir, effondrement, folie, feux de la rampe, cyberpsychose, violence aveugle — Tue ! Tue ! Tue !

> [!CHAT-GLITCH-LEFT] @#$%^&*+(!<br>Brise le silence. C’est aussi me sauver.<br>Ne me sauve plus, je t’en prie. Ne me définis pas.<br>Ce n’est rien. Tu comprendras.<br>!?@#￥%&×
> [!CHAT-GLITCH-RIGHT] !?@#￥%&×<br>Je suis pas en panne ! Je peux encore bosser !<br>Les KPI ! Les heures sup’ ! Encore ! Encore !<br>Encore une canette de caféine, une taffe de nicotine !<br>Hahaha… Cette fois, je suis au sommet ?<br>Bouge pas… Y a un putain de cadre rouge autour de ta tête !<br>Partout ! Partout ! Partout !<br>…Maman ? Toi aussi, t’es là ?<br>Ma mère, c’est… Je suis qui ?....AAAAH<br>.......

<!-- shatter: Voici | les rêves | volent en éclats | la cité | des mirages -->
Voici la cité des mirages où les rêves volent en éclats

![](images/cyberpunk2027/figures/2027-14.jpg)
<figcaption>Image tirée de Cyberpunk 2077, 2020. Source : CD Projekt Red</figcaption>

La ville de Night City que dépeint Cyberpunk: Edgerunners n’est pas une fantaisie sur un avenir lointain. C’est un portrait de notre monde qui pousse la logique du capitalisme tardif jusqu’à ses dernières conséquences. Si Fredric Jameson voyait dans le cyberpunk l’expression littéraire suprême du capitalisme tardif, c’est précisément parce qu’il dépouille la vie de tout ce qu’elle a de sacré. Gloria, une femme comme tant d’autres, s’échine à payer les études de son fils. Grièvement blessée dans un accident de voiture, elle ne reçoit aucun secours de la Trauma Team, pourtant sur place, parce qu’elle n’est pas abonnée. Elle succombe plus tard à ses blessures à l’hôpital. Même ses cendres, on les récupère dans un crématorium en libre-service. À peine est-elle morte que le système bloque ses comptes de loyer, d’eau et d’électricité. L’existence d’une personne se résume à une addition de factures et de relances pour impayés. Le capitalisme va plus loin encore. Il franchit les frontières du corps et entre dans l’ère du « biocapitalisme ». Sur le marché du travail, avoir un corps entièrement organique est presque un handicap. Organes et nerfs deviennent des pièces qu’on démonte pour en installer de plus performantes. En se faisant greffer des implants militaires, David met en gage son système nerveux central et les années qui lui restent à vivre. Il emprunte sur sa propre vie pour prendre un instant d’avance sur les autres. Rien que pour rester en vie, il faut se vendre par un contrat qu’on ne pourra jamais résilier.

Les pouvoirs publics se sont entièrement effacés. À leur place, des mégacorporations comme Arasaka et Militech ont instauré un nouvel ordre féodal. Elles disposent d’armées privées et jouissent de l’extraterritorialité. Les services du NCPD et de la Trauma Team dépendent du tarif qu’on paie. Tout est prévu pour que ceux d’en bas passent par pertes et profits : ils ne valent pas la peine qu’on leur porte secours. Le découpage vertical de la ville grave la ségrégation sociale dans le béton. En bas, on ne voit jamais le soleil. On se nourrit d’aliments de synthèse et on esquive les balles perdues. En haut, on profite du soleil, de la vraie viande et des techniques qui prolongent la vie. On peut même s’enfuir sur la Lune. Le prix du matériel exigé réserve aussi l’accès aux études à ceux qui en ont les moyens. Pour un gamin pauvre, même une puce piratée se paie au prix fort. À vouloir s’en sortir tout seul, on ne fait que se détruire en pure perte. À trois reprises, David approche de la tour Arasaka. À la fin, les forces de la corpo l’écrasent sans le moindre effort. La voie qui menait aux étages supérieurs était condamnée depuis longtemps.

Le système boucle la boucle en poussant chacun à s’exploiter lui-même, en anesthésiant les sens et en récupérant jusqu’à la révolte. Officiellement, la cyberpsychose est une pathologie individuelle. En réalité, elle survient quand la nécessité de survivre vous oblige à puiser dans vos forces bien au-delà de vos limites. David choisit de multiplier les implants et de s’injecter des immunosuppresseurs à seule fin de rester dans la course. Quand il craque enfin, on lui colle une étiquette et on l’élimine. Dans ce que Byung-Chul Han appelle la « société de la performance », personne ne vous exploite aussi impitoyablement que vous-même. La danse sensorielle émousse la colère à coups de dopamine bon marché. Le billet pour la Lune fait de la fuite elle-même une marchandise. Les edgerunners ont des airs de rebelles, mais pour les fixers qui font le sale boulot des corpos, ils ne sont que du matériel jetable. Le capital intègre à sa chaîne de production jusqu’aux légendes qui se tissent autour d’eux. Dans la base de données de la corpo, le combat où David brûle ce qui lui reste de vie se réduit à des données d’essai prêtes à être exploitées. À cette froide comptabilité n’échappe qu’un reste d’humanité, impossible à chiffrer ou à monnayer : le vœu de Lucy que David vive, qu’il ait une belle vie, et le choix de David de lui laisser à elle une chance de vivre. Si la cruauté de Night City nous touche de si près, c’est qu’elle grossit les traits de notre quotidien : les corps à bout de forces, le café et les somnifères, les petits boulots régis par des algorithmes, les vidéos courtes qu’on fait défiler jusqu’au petit matin. Le futur est déjà là. Il est simplement mal réparti.

> [!CHAT-GLITCH] Kang Tao vous rappelle : n’accordez aucun crédit aux informations négatives que des puissances étrangères diffusent au sujet de notre entreprise ! Après vérification, nous confirmons qu’il ne s’agit que de rumeurs !

### Les Temps modernes et le cyberpunk

Quand le travail ne sert plus qu’à survivre, il rend l’être humain étranger à son propre être générique. Il torture le corps et brise l’esprit. Ce n’est pas un travail volontaire, mais un travail forcé. Des êtres de chair et de sang doivent se plier aux exigences abstraites du processus de production : dès que la machine accélère, les ouvriers doivent suivre la cadence. L’être humain devient un rouage de la machine, un simple appendice de celle-ci. Aux yeux des capitalistes, le travail ne se juge qu’à un seul critère : la quantité produite en un temps donné. C’est ainsi que l’aliénation du travail conduit à l’aliénation de l’être humain.

Les ouvriers sont traités non seulement comme des consommables que l’on remplace à volonté, mais aussi comme des agneaux qu’on mène à l’abattoir. Poussés par l’immense machinerie du capitalisme, ils sont réduits à l’état de moyens de production, d’outils dont les capitalistes se servent pour gagner de l’argent dans une économie fondée sur la propriété privée. Les Temps modernes met en scène précisément ce conflit entre l’entreprise privée et la quête du bonheur à l’ère industrielle. Pris de folie, Charlot saccage l’usine, bouleverse l’ordre établi et retrouve un sourire qu’on ne lui avait pas vu depuis longtemps. À cet instant, on ne sait soudain plus qui est véritablement humain.

<img src="images/cyberpunk2027/figures/2027-15.jpg" alt="Photogramme du film Les Temps modernes" />
<figcaption>Dans Les Temps modernes (1936), Charlot, interprété par Charlie Chaplin, est happé par les engrenages d’une machine.</figcaption>

K vient de perdre Joi, sa compagne virtuelle. Dans une immense publicité holographique, Joi se penche vers lui et l’appelle « Joe ». Il croyait qu’elle avait choisi ce prénom rien que pour lui. Les humains ont fabriqué le corps de K, lui ont implanté ses souvenirs et ont même programmé la femme qui lui était la plus proche. Ce prénom, dans lequel il voyait une preuve de l’amour de Joi, n’était peut-être lui aussi qu’un mensonge. K fait le travail dont les humains ne veulent pas et subit leur méchanceté et leur mépris. Mais en ces derniers instants de ma vie, la neige qui tombe sur mon visage est bien réelle. Ce que je ressens est bien réel. Je suis vraiment moi-même.

<img src="images/cyberpunk2027/figures/2027-16.jpg" alt="Le Blade Runner K" />
<figcaption>Dans Blade Runner 2049 (2017), K reconnaît dans une publicité holographique le visage de Joi, sa compagne disparue.</figcaption>

<!-- reveal-on-hover -->
Qu’est-ce qui pourrait prouver que je suis vraiment en vie ? Que représente ce monde pour moi, et moi pour lui ? Au fond, qu’est-ce que ça veut dire, être « moi » ?

### David Martinez, l’edgerunner

#### La vie de David

David Martinez n’a jamais songé à régner sur Night City. Pas une seule seconde. Après la mort de sa mère des suites d’un accident de voiture, il a serré les dents et s’est fait enfoncer un Sandevistan dans la colonne vertébrale. Au début, il voulait juste payer le loyer. Plus tard, s’il a risqué sa peau en enchaînant les contrats les plus dangereux, c’était juste pour mettre assez d’argent de côté pour offrir à Lucy, la fille qu’il aimait, un billet pour la Lune. Il croyait qu’en courant assez vite, en encaissant assez de coups et en se faisant greffer le matériel le plus cher, il pourrait, à force de travail, rester dans cette ville qui dévorait les gens tout crus.

Mais ce n’est qu’à la toute fin, quand Adam Smasher l’a broyé sur le toit de la tour Arasaka, qu’il a compris : sur une piste où les règles mêmes de la course sont conçues pour qu’on ne cesse jamais d’accélérer, tenter de gagner la partie en poussant son corps au-delà de ses limites, pour le commun des mortels, c’est faire un pari où l’on est sûr de tout perdre.

À Night City, il n’y a pas de légendes vivantes. Au bout du compte, chaque légende donne son nom à un cocktail sur la carte de l’Afterlife, qu’un inconnu de passage commande et sirote.

<!-- image-grid -->
![](images/cyberpunk2027/figures/2027-17.jpg)
![](images/cyberpunk2027/figures/2027-18.jpg)
![](images/cyberpunk2027/figures/2027-19.jpg)
![](images/cyberpunk2027/figures/2027-20.jpg)
![](images/cyberpunk2027/figures/2027-21.jpg)
![](images/cyberpunk2027/figures/2027-22.jpg)
![](images/cyberpunk2027/figures/2027-23.jpg)
![](images/cyberpunk2027/figures/2027-24.jpg)
![](images/cyberpunk2027/figures/2027-25.jpg)
<figcaption>Sources et remerciements[^david-grid]</figcaption>

[^david-grid]: Toutes les captures de l’anime sont tirées de Cyberpunk: Edgerunners.

    Le poème qui figure sur l’une des images est de [@不世出的作词家](https://space.bilibili.com/398389415).

    Certaines images proviennent du compte Bilibili de [{icon:bilibili} @小克莱哟 ↗](https://space.bilibili.com/360245186).

    Des internautes ont partagé d’autres images dans les commentaires de ces vidéos :
    [{icon:bilibili} « 赛博朋克：大卫，你太依赖“使俺胃舒坦”了 » ↗](https://www.bilibili.com/video/BV1A3yNzjEVt)
    [{icon:bilibili} « 夜之城没有活着的传奇单王 » ↗](https://www.bilibili.com/video/BV1AEk6zrEiP)

#### À la mémoire de la plus jeune légende de Night City

David ne tenait pas l’alcool. Il n’aimait pas non plus les boissons gazeuses. Pourtant, dans le cocktail qui porte son nom à l’Afterlife, la vodka, c’était ce que préférait Maine. Et le soda, c’était le péché mignon de Lucy.

Et David, dans tout ça ?

David, c’était le verre. Toute sa courte vie, il a été rempli à ras bord des rêves des autres.

<img src="images/cyberpunk2027/Lucy and David/David Martinez/2076-1.jpg" data-crossfade="images/cyberpunk2027/Lucy and David/David Martinez/2076-2.jpg" alt="Le cocktail « David Martinez » et David vu de dos" />
<figcaption>Dans le verre, un « David Martinez ». Dans la lueur verte, sa silhouette de dos quand il active son Sandevistan. (Image du cocktail générée par Manus.)<br>[{icon:bilibili} 《赛博朋克：边缘行者》官方 MV ↗](https://www.bilibili.com/video/BV1LB4y1E7iD) (BGM: I Really Want to Stay At Your House)</figcaption>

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

<img src="images/cyberpunk2027/Lucy and David/I really want to stay at your house/2076-1.jpg" data-crossfade="images/cyberpunk2027/Lucy and David/I really want to stay at your house/2076-2.jpg | images/cyberpunk2027/Lucy and David/I really want to stay at your house/2076-3.jpg" alt="Lucy et David sur la Lune en danse sensorielle, leur baiser au clair de lune devant la tour Arasaka, puis Lucy seule sur la Lune" />
<figcaption>Dans une danse sensorielle, Lucy t’a emmené sur la Lune. Au clair de lune, devant la tour Arasaka, elle t’a ramené à elle d’un baiser.<br>Plus tard, elle a posé le pied sur la Lune pour de vrai. Le soleil brûlait tout autant, mais tu n’étais plus à ses côtés.<br>Images tirées des épisodes 2 et 10 de Cyberpunk: Edgerunners.<br>[{icon:bilibili} 重看《赛博朋克：边缘行者》｜瓶子君152 ↗](https://www.bilibili.com/video/BV1xpX5BEEE7)</figcaption>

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
<img src="images/cyberpunk2027/figures/2027-26.jpg" alt="Johnny Silverhand et les insurgés ouvrent le feu sur la tour Arasaka." />
<img src="images/cyberpunk2027/figures/2027-27.jpg" alt="À Night City, le mot « Ruine » brille plus fort que tous les rêves." />
<img src="images/cyberpunk2027/figures/2027-28.jpg" alt="L’éclat de la ville n’est qu’un mirage, mais le feu qu’on a allumé est bien réel." />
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

<img src="images/cyberpunk2027/figures/2027-29.jpg" alt="Scène sous la pluie dans Blade Runner 2049" />
<figcaption>Même l’illusion d’une averse ne franchit pas la frontière entre ce que tu ressens et ce que je ressens.<br>Image tirée de Blade Runner 2049 (2017), réalisé par Denis Villeneuve.</figcaption>

### Fin 4 : Nous avons tous un avenir radieux

Au cœur de la nuit, au carrefour, les néons font luire l’asphalte.

Assis dans la voiture qu’il loue pour travailler comme chauffeur de VTC, A-Ming regarde s’égrener sur l’écran les secondes qui lui restent pour accepter une course. Il les fixe comme jadis Xiangzi fixait les brancards d’un pousse-pousse dans la cour du loueur. Il se dit qu’il lui suffit de rouler quatre heures de plus par jour pour finir de rembourser le crédit de la voiture et pouvoir enfin relever la tête, être son propre maître. À côté de lui, le vieux Chen, qui livre des repas, vient de passer de justesse à l’orange. Il s’essuie le visage ruisselant de pluie. Dans son panier, deux repas en boîte. Pour chacun, on lui retiendra une partie de sa paie à cause du retard. Et pourtant, il a toujours ce geste familier de remonter sur son nez ses vieilles lunettes embuées. Autrefois employé de bureau, il se répète encore tout bas, à chaque commande qu’il accepte : « À chacun selon son travail. » Il y a dans ces mots un peu de sa dignité.

Devant la supérette du coin, le vieux Zhao, les cheveux grisonnants, se penche pour aplatir les cartons qu’il a ramassés. Il porte encore le gilet réfléchissant dont s’est défait un agent d’entretien de l’équipe de jour. Il a depuis longtemps passé l’âge de toucher sa pension, mais il n’ose pas s’arrêter. Son fils n’a pas fini de rembourser son prêt immobilier et les médicaments de sa femme coûtent toujours plus cher. La dignité que recèle le mot « retraite », c’est pour les autres.

Le jour pointe à peine qu’à l’entrée du marché du travail, les journaliers se pressent déjà, accroupis, dans l’attente d’une embauche pour la journée, avec la paie le soir même. Personne ne s’arrête vraiment pour se plaindre. Le feu passe du rouge au vert. On remonte à fond, une fois de plus, le ressort invisible qui met en branle le flot des voitures et les têtes grises. Par les interstices de la ville, chacun se hâte vers un nouveau lendemain dont les algorithmes et les factures ont déjà fixé le prix.

<img src="images/cyberpunk2027/figures/2027-30.jpg" alt="Nous avons tous un avenir radieux" />
<figcaption>Cette image a été générée par Gemini à partir du contenu de cette fin.</figcaption>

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

### Sources des images et remerciements

Night City est une ville fictive, mais les personnes qui courent dans ses rues sont bien réelles.

Merci à celles et ceux qui enregistrent la vie avec une caméra et l’expriment avec des mots. Ce sont ces images et ces textes dispersés dans les recoins d’Internet qui nous ont permis de voir les vrais David et Lucy au-delà du monde cyberpunk.

Une partie des images et animations de cet épisode spécial a été collectée sur Internet. En raison de nombreux republications ou de l’absence d’informations sur la publication d’origine, l’auteur et la première source de certains contenus n’ont pas encore pu être confirmés. Les sources connues sont indiquées dans la mesure du possible ; nous remercions tous les créateurs.

Les droits d’auteur des œuvres de tiers concernées appartiennent à leurs ayants droit et ne sont pas couverts par la licence MIT de ce projet.

Si vous êtes l’auteur, l’ayant droit ou connaissez la source d’origine d’un contenu, contactez-nous par [e-mail](mailto:hoochanlon@outlook.com). Nous vérifierons les informations et ajouterons l’attribution, corrigerons la source ou retirerons le contenu si nécessaire.
