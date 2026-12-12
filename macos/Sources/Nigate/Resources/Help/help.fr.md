# Guide de Nigate

## Présentation et précautions d’emploi

Nigate est une app native pour macOS, développée avec Swift et SwiftUI. Elle nécessite macOS 14 ou une version ultérieure. Elle détecte les partitions NTFS à l’aide des services de gestion des disques de macOS et les monte en lecture et en écriture grâce à MacFUSE et à `ntfs-3g`.

Le montage, la réparation et le formatage peuvent affecter les données du disque. Sauvegardez d’abord vos fichiers importants. Pendant les transferts, ne débranchez pas le disque et ne forcez pas la fermeture de l’app. `ntfsfix` ne corrige qu’un nombre limité de problèmes liés au système de fichiers NTFS et ne remplace pas l’utilitaire `chkdsk` de Windows.

L’app ne désactive pas Gatekeeper et ne modifie pas les réglages de sécurité globaux. Lorsque vous installez MacFUSE ou une extension système, suivez les instructions de macOS et assurez-vous que le programme d’installation provient d’une source fiable.

## Première utilisation et dépendances

1. Ouvrez **Dépendances**, puis cliquez sur **Vérifier les dépendances** pour vérifier l’état de macOS, de Xcode Command Line Tools, de Homebrew, de MacFUSE, de `ntfs-3g` et de `fswatch` (facultatif).
2. Le montage en lecture et en écriture nécessite macOS 14 ou une version ultérieure, MacFUSE et `ntfs-3g`. La liste des dépendances indique à quoi sert chacun des autres composants et s’il est obligatoire ou facultatif.
3. Le bouton **Installer toutes les dépendances** permet d’installer les composants manquants parmi Xcode Command Line Tools, Homebrew, MacFUSE, `ntfs-3g` et `fswatch` (facultatif). Les composants déjà présents sont ignorés. macOS peut ouvrir une fenêtre d’installation et vous demander un mot de passe. N’autorisez l’extension système de MacFUSE que lorsque macOS vous y invite.
4. Après l’installation ou l’autorisation, vérifiez à nouveau les dépendances. Le montage des volumes NTFS en lecture et en écriture et les opérations associées restent indisponibles tant que MacFUSE et `ntfs-3g` ne sont pas prêts à l’emploi. Si macOS indique que l’app est endommagée ou si vous devez activer des extensions de système de fichiers ou autoriser une extension du noyau, consultez les sections suivantes.

## Les bases à connaître sur Mac

### Lever la quarantaine d’une seule app ou désactiver Gatekeeper sur tout le Mac

#### « Le fichier est endommagé et doit être placé dans la corbeille »

Comme [Apple contrôle les logiciels transférés sur le Mac](https://developer.apple.com/developer-id/), il se peut qu’à l’ouverture d’une app téléchargée, le message « Ce logiciel est endommagé et doit être placé dans la corbeille » s’affiche. Cliquez sur Annuler.

![](images/1.png)

Dans **Applications → Terminal**, exécutez la commande suivante pour lever la quarantaine :

```bash
xattr -cr /Applications/nigate.app
```

![](images/2.png)

Suivez les indications de la capture d’écran.

![](images/3.png)

#### Autoriser les apps de n’importe quelle provenance

Pour désactiver Gatekeeper sur tout le Mac, exécutez la commande suivante :

```bash
sudo spctl --master-disable
```

Lorsque le message `Globally disabling the assessment system needs to be confirmed in System Settings.` s’affiche, suivez les indications de la capture d’écran.

![](images/4.png)

#### En résumé

`xattr -cr` : cette autorisation ciblée est plus sûre, car elle ne débloque que cette app. (⭐⭐⭐⭐⭐ méthode à privilégier)

`spctl --master-disable` : cette désactivation globale présente un risque élevé, car elle supprime tout contrôle de Gatekeeper sur le Mac. (⭐⭐⭐ méthode déconseillée, mais utilisable par les professionnels de l’informatique)

### Autoriser les extensions du noyau de développeurs tiers

Lorsque la zone de dialogue « Extension système bloquée » s’affiche, ouvrez **Confidentialité et sécurité** dans Réglages Système et autorisez l’extension système de « Benjamin Fleischer ».

![](images/bc-3.png)

Dans la section Sécurité de la rubrique Confidentialité et sécurité, cliquez sur le bouton permettant d’activer l’extension système.

![](images/bc-1.png)

Vous êtes alors invité à éteindre votre Mac et à le démarrer en mode de récupération. Cliquez sur **Éteindre**, puis suivez les étapes de la section « Désactiver la SIP » ci-dessous.

![](images/bc-2.png)

### Désactiver la SIP

La protection de l’intégrité du système (SIP, de l’anglais « System Integrity Protection »), aussi appelée « Rootless », limite le contrôle exercé sur le système, même par le compte root. Elle est activée par défaut. La capture d’écran ci-dessous montre qu’elle est bien activée.

![](images/6.png)

Une fois le Mac éteint, maintenez le bouton d’alimentation enfoncé jusqu’à ce que le message **Chargement des options de démarrage** s’affiche.

![](images/7.gif)

Maintenez le bouton d’alimentation enfoncé.

![](images/8.png)

Vous pouvez maintenant relâcher le bouton d’alimentation.

![](images/9.png)

Sélectionnez un compte, cliquez sur **Suivant**, puis saisissez le mot de passe du Mac.

![](images/10.png)

Cliquez sur **Options**, puis continuez.

![](images/11.png)

Dans la barre des menus, choisissez **Utilitaires → Utilitaire Sécurité au démarrage**.

![](images/12.png)

Vous pouvez aussi ouvrir Terminal, exécuter `csrutil disable`, puis redémarrer le Mac (méthode 2).

Pour poursuivre avec la méthode 1, cliquez sur **Règlement de sécurité**.

![](images/13.png)

Sélectionnez **Sécurité réduite**, cochez **Autoriser la gestion par les utilisateurs des extensions du noyau provenant de développeurs identifiés**, puis confirmez.

![](images/14.png)

Dans Terminal, exécutez `csrutil status` pour savoir si la SIP est activée ou désactivée.

![](images/15.png)

### Activer les extensions de système de fichiers

Dans **Général**, ouvrez **Ouverture et extensions → Extensions → Par catégorie → Extensions de système de fichiers**. Cliquez sur l’icône d’information en regard de cette rubrique ou exécutez la commande ci-dessous pour y accéder directement. Activez ensuite ntfs-3g (s’il figure dans la liste), macFUSE et les options associées.

```shell
open "x-apple.systempreferences:com.apple.ExtensionsPreferences?extensionPointIdentifier=com.apple.fskit.fsmodule"
```

![](images/5.png)

## Comprendre les disques : périphériques, partitions, volumes et identifiants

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

**La fenêtre de confirmation ne répertorie que les volumes NTFS détectés, pas tout le contenu du disque.** Même si un seul volume apparaît, l’éjection démonte aussi les volumes d’autres formats présents sur ce disque. Le formatage efface même les partitions absentes de la liste. Avant de confirmer, vérifiez l’identifiant du disque entier dans le titre et les noms des volumes en dessous. Pour démonter un seul volume, annulez et choisissez « Démonter ». Pour formater une seule partition, annulez et utilisez l’outil Gestion des disques de Windows. Vérifiez soigneusement la partition sélectionnée.

## Périphériques et opérations

Lorsque vous branchez un disque NTFS, Nigate l’analyse et répertorie les volumes reconnus dans **Périphériques NTFS**. Chaque fiche indique le nom du volume, son identifiant, son point de montage, son espace disponible et sa capacité totale. Cliquez sur **Actualiser** pour relancer l’analyse. Les commandes groupées permettent de monter plusieurs volumes, de les repasser en lecture seule ou de les démonter, selon les opérations disponibles. L’éjection concerne toujours des disques entiers.

### Guide des icônes

- **Navigation** : la pièce de puzzle ouvre la page Dépendances, le disque ouvre la page Périphériques NTFS, le point d’interrogation ouvre l’aide et la roue dentée ouvre les réglages.
- **Barre de titre** : cliquez sur la tasse de café pour passer d’un mode de gestion de la veille à l’autre. Maintenez le bouton en forme de bouclier enfoncé pendant 3 secondes pour activer ou désactiver la protection de l’état. Le symbole d’alimentation permet de quitter l’app, le cœur ouvre la page Soutenir l’auteur, le symbole d’information ouvre la page À propos et le soleil ou la lune permet de changer d’apparence.
- **Pastille d’état** : les couleurs sont les mêmes dans la barre de titre et sur l’icône de la barre des menus. Le vert indique que tous les périphériques montés sont accessibles en lecture et en écriture, et l’orange qu’ils sont tous en lecture seule. Le gris indique qu’aucun volume n’est monté, notamment si aucun périphérique NTFS n’est reconnu ou s’il ne reste que des volumes démontés. Si plusieurs états coexistent, la pastille est divisée en parts égales, toujours dans le même ordre de gauche à droite : vert (lecture et écriture), orange (lecture seule), puis gris (non monté). La taille des parts ne dépend pas du nombre de périphériques. Si une dépendance essentielle manque, la pastille de la barre de titre est rouge.
- **Actions sur les périphériques** : la flèche circulaire permet d’actualiser la liste, le crayon de monter le volume en lecture et en écriture, l’œil de rétablir la lecture seule, le symbole d’éjection de démonter le volume et le disque marqué d’une croix d’éjecter le périphérique. La clé et le tournevis servent à réparer, le curseur de texte à renommer, le disque interne à formater et la flèche incurvée à réinitialiser. Sur chaque fiche, l’icône du disque et le libellé d’état sont verts en lecture et en écriture, orange en lecture seule et gris si le volume n’est pas monté. Chaque icône d’action est accompagnée d’un libellé.

- **Lecture seule** : vous pouvez lire les fichiers, mais pas les modifier. Le démarrage rapide ou la mise en veille prolongée de Windows peuvent laisser le système de fichiers dans un état qui ne permet pas de l’utiliser en toute sécurité. Arrêtez complètement Windows avant de rebrancher le disque sur votre Mac.
- **Montage en lecture et en écriture** : cliquez sur **Lecture et écriture** et autorisez l’opération en tant qu’administrateur. Nigate démonte le volume existant avant de le remonter à l’aide de `ntfs-3g`. Fermez au préalable les apps qui utilisent le volume.
- **Rétablir la lecture seule** : Nigate démonte le volume accessible en lecture et en écriture et demande à macOS de le remonter en lecture seule. Lorsque vous choisissez ce mode manuellement, le montage automatique respecte temporairement votre choix.
- **Démonter** : le système de fichiers est démonté, mais le périphérique reste connecté. Actualisez la liste des périphériques pour pouvoir remonter le volume.
- **Éjecter** : Nigate demande à macOS d’éjecter le périphérique. Attendez que macOS confirme la réussite de l’opération avant de le débrancher. Fermez au préalable les apps qui utilisent le disque.
- **Réinitialiser** : utilisez cette option si le périphérique est signalé comme occupé. Nigate démonte la partition, exécute `ntfsfix`, puis tente de la remonter en lecture seule. L’autorisation d’un administrateur est requise et la réparation présente un risque pour les données.
- **Réparer** : Nigate exécute `ntfsfix` pour effectuer des réparations limitées sur le système de fichiers, puis tente de rétablir le mode de montage précédent. En cas d’échec, notez l’erreur et évitez de multiplier les tentatives de réparation si le disque contient des données importantes.
- **Renommer** : saisissez un nouveau nom de volume. Nigate démonte le périphérique, met à jour l’étiquette NTFS et le nom de la partition, puis rétablit le mode précédent (lecture seule ou lecture et écriture). Le nom doit comporter de 1 à 32 caractères et ne peut contenir aucun des caractères suivants : `\\ / : * ? " < > |`. Ne transférez pas de fichiers pendant cette opération.

### Différence entre démonter et éjecter

| Action | Montage du système de fichiers | Connexion du périphérique | Pour le réutiliser |
| --- | --- | --- | --- |
| Démonter | Système de fichiers démonté | Le périphérique reste connecté | Actualisez la liste, puis remontez le volume |
| Éjecter | Système de fichiers démonté lors de l’éjection | Nigate demande au système de déconnecter le périphérique | Rebranchez le périphérique |

Démonter un volume ne suffit pas pour débrancher un disque en toute sécurité. Cliquez sur **Éjecter** et attendez la confirmation avant de débrancher le disque.

## Formatage

Le formatage efface toutes les partitions et toutes les données du disque entier. Cette opération est irréversible. Nigate recrée une table de partition GPT et un système de fichiers NTFS sur l’ensemble du disque. L’app ne se contente pas d’effacer le volume sélectionné. Sauvegardez d’abord vos données, puis vérifiez que vous avez sélectionné le bon disque et que sa capacité correspond à celle attendue.

Par mesure de sécurité, le formatage n’est autorisé que si macOS confirme que la cible est un disque physique externe entier et qu’il ne s’agit ni du disque de démarrage, ni d’un disque interne, virtuel ou synthétisé, ni d’une image disque. Les informations sur le périphérique, les partitions et le protocole doivent être complètes et cohérentes. Toute information manquante, inconnue ou contradictoire bloque le formatage. Pendant le formatage, ne débranchez pas le disque, n’éteignez pas le Mac et ne forcez pas la fermeture de l’app.

## Montage automatique en lecture et en écriture

Lors de l’analyse, Nigate repère les volumes NTFS **déjà montés et actuellement en lecture seule** et les remonte en lecture et en écriture. La fenêtre de l’app n’a pas besoin d’être ouverte. Les périphériques non montés, déjà accessibles en lecture et en écriture ou non reconnus sont exclus. Le montage automatique peut nécessiter l’autorisation d’un administrateur.

Si vous rétablissez manuellement la lecture seule ou cliquez sur **Réinitialiser**, Nigate mémorise votre choix de la lecture seule pour la connexion en cours. Le périphérique ne repasse donc pas immédiatement en lecture et en écriture. Si vous le remontez ensuite manuellement en lecture et en écriture, ce choix est annulé.

## Gestion de la mise en veille et protection de l’état

Cliquez sur la tasse de café dans la barre de titre pour faire défiler les modes dans cet ordre : **Autoriser la mise en veille → Ne jamais mettre en veille → Gestion intelligente de la veille → Autoriser la mise en veille**. La gestion intelligente de la veille est activée par défaut. La protection de l’état verrouille cette commande.

- **Autoriser la mise en veille** : Nigate n’empêche pas le Mac de se mettre en veille.
- **Ne jamais mettre en veille** : Nigate empêche en permanence la mise en veille automatique du Mac pour cause d’inactivité, même lorsque le disque est inactif. Utilisez ce mode pour les tâches de longue durée.
- **Gestion intelligente de la veille** : Nigate surveille uniquement les disques montés. Dès qu’une activité est détectée sur un disque, Nigate empêche la mise en veille, puis l’autorise à nouveau environ 20 secondes après la fin de l’activité. Si aucun disque n’est monté, Nigate ne bloque pas la mise en veille en continu.

Lorsque vous quittez l’app, Nigate cesse d’empêcher la mise en veille. Pour activer ou désactiver la protection de l’état, maintenez le bouton en forme de bouclier de la barre de titre enfoncé pendant 3 secondes. Cette protection permet d’éviter les modifications accidentelles, mais ne protège pas les disques contre les pannes ou la perte de données.

## Réglages

Sur la page **Réglages**, vous pouvez choisir de mémoriser le mot de passe administrateur jusqu’à ce que vous quittiez l’app, de lancer Nigate à l’ouverture de session et d’afficher des infobulles au survol des boutons. Vous pouvez également choisir la page de démarrage, la langue de l’interface et l’apparence. Les infobulles sont désactivées par défaut. Le mot de passe est conservé en mémoire uniquement pour la session en cours et n’est pas enregistré dans le trousseau. Vous pouvez à tout moment désactiver cette option ou demander à Nigate d’oublier le mot de passe.

Lorsque vous fermez la fenêtre, Nigate reste dans la barre des menus. Cliquez sur son icône pour rouvrir la fenêtre ou gérer les périphériques NTFS. Vos choix de langue et d’apparence sont enregistrés automatiquement. Vous pouvez aussi gérer la mise en veille depuis la barre de titre.

## Dépannage

### Pourquoi mon volume est-il en lecture seule ?

Par défaut, macOS monte les volumes NTFS en lecture seule. Sur la page Dépendances, vérifiez que MacFUSE et `ntfs-3g` sont prêts à l’emploi, puis cliquez sur **Lecture et écriture**. Si vous avez utilisé le démarrage rapide ou la mise en veille prolongée de Windows, rebranchez d’abord le disque sur l’ordinateur Windows et arrêtez complètement Windows.

### Échec du montage ou dépassement du délai d’attente

Vérifiez à nouveau les dépendances, fermez les autres apps qui utilisent le disque et assurez-vous que vous avez autorisé l’opération en tant qu’administrateur. Un arrêt incorrect de Windows peut aussi entraîner des incohérences dans le système de fichiers. Si le délai d’attente est dépassé, actualisez la liste des périphériques avant de réessayer. Évitez de multiplier les tentatives pendant les transferts de fichiers.

### Erreur `Resource busy`

Fermez les fenêtres du Finder et les apps qui utilisent le volume, puis cliquez sur **Réinitialiser** sur la fiche du périphérique. Nigate démonte la partition, exécute `ntfsfix`, puis tente de la remonter en lecture seule. L’autorisation d’un administrateur est requise. Sauvegardez d’abord vos données importantes. Si l’opération échoue à nouveau, notez l’erreur et demandez de l’aide plutôt que d’exécuter dans Terminal des commandes susceptibles d’effacer des données sans avoir la certitude que l’identifiant correspond au bon disque.

### Erreur `umount: Operation not permitted` même avec le bon mot de passe

Le mot de passe n’est pas en cause. Pour monter le volume en lecture et en écriture, Nigate doit d’abord le démonter. Dans les versions récentes de macOS, le service Disk Arbitration refuse souvent la commande `sudo umount`. Nigate utilise alors `diskutil unmount`. Si l’opération échoue encore :

1. Fermez les fenêtres du Finder et les apps qui utilisent le disque.
2. Dans **Réglages Système → Confidentialité et sécurité**, autorisez Nigate à accéder aux **Volumes amovibles**.
3. Si nécessaire, accordez-lui aussi l’**Accès complet au disque**, puis quittez complètement Nigate et rouvrez l’app.
4. Saisissez le mot de passe d’ouverture de session de votre Mac, et non votre mot de passe iCloud ni un code PIN distinct pour l’écran verrouillé.

### La réparation n’a pas rétabli l’accès en lecture et en écriture

Les possibilités de `ntfsfix` sont limitées. Il se peut que l’utilitaire ne répare qu’une partie des métadonnées. Sous Windows, vérifiez le disque en exécutant `chkdsk` en tant qu’administrateur. Si des données importantes sont inaccessibles, cessez toute écriture sur le disque et donnez la priorité à la récupération des données.

### MacFUSE n’est plus à jour ou son extension est bloquée après une mise à jour de macOS

Sur la page Dépendances, développez la rubrique MacFUSE et suivez les instructions de mise à niveau. Autorisez l’extension vérifiée dans **Réglages Système → Confidentialité et sécurité**. Les intitulés varient selon la version de macOS. Ne laissez pas Gatekeeper désactivé. Si une étape de la documentation nécessite de modifier temporairement un réglage de sécurité, respectez l’avertissement associé et rétablissez le réglage aussitôt après. Si votre Mac avec puce Apple ne parvient toujours pas à charger l’extension du noyau, consultez la section **Désactiver la SIP** ci-dessus.

### Où est passé mon périphérique après le démontage ?

Le démontage ne concerne que le système de fichiers. Le périphérique reste connecté. Actualisez la liste des périphériques pour pouvoir remonter le volume. Cliquez sur **Éjecter** avant de débrancher le périphérique.

Pour obtenir de l’aide supplémentaire, consultez le [centre de dépannage](https://github.com/hoochanlon/Free-NTFS-for-Mac/issues/9). Lorsque vous signalez un problème, précisez la version de macOS, les caractéristiques du périphérique et l’opération effectuée, puis joignez le message d’erreur complet. Ne communiquez jamais de mots de passe ni le contenu de vos fichiers personnels.
