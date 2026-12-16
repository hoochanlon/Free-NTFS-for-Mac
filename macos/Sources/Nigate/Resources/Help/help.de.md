# Nigate Anleitung

## Kapitel 1. Erste Schritte

Klären Sie zuerst, wofür Nigate da ist und welche Risiken bestehen; prüfen Sie danach die Abhängigkeiten.

### Über die App und Sicherheit

Nigate ist eine native macOS-App auf Basis von Swift und SwiftUI und benötigt macOS 14 oder neuer. NTFS-Partitionen werden über die macOS-Datenträgerdienste erkannt; für den Lese-/Schreibzugriff verwendet die App MacFUSE und `ntfs-3g`.

> [!IMPORTANT]
> Einhängen, Reparieren und Formatieren können die Daten auf dem Datenträger beeinflussen. Sichern Sie wichtige Dateien vorher. Trennen Sie das Gerät während einer Übertragung nicht und beenden Sie die App nicht zwangsweise. `ntfsfix` behebt nur bestimmte NTFS-Probleme und ersetzt Windows `chkdsk` nicht.

Die App deaktiviert Gatekeeper nicht und ändert keine globalen Sicherheitseinstellungen. Folgen Sie bei der Installation von MacFUSE oder einer Systemerweiterung den aktuellen macOS-Hinweisen und prüfen Sie, ob die Quelle vertrauenswürdig ist.

### Erste Schritte und Abhängigkeiten

1. Öffnen Sie **Abhängigkeiten** und wählen Sie **Abhängigkeiten prüfen**, um macOS, Xcode Command Line Tools, Homebrew, MacFUSE, `ntfs-3g` und das optionale `fswatch` zu überprüfen.
2. Für NTFS-Lese-/Schreibzugriff sind macOS 14 oder neuer, MacFUSE und `ntfs-3g` erforderlich. Zweck und Status der weiteren Komponenten werden in der Liste angezeigt.
3. **Alles installieren** richtet fehlende Xcode Command Line Tools, Homebrew, MacFUSE, `ntfs-3g` und optional `fswatch` der Reihe nach ein; Vorhandenes wird übersprungen. macOS kann ein Installationsfenster zeigen und nach dem Passwort fragen. Die MacFUSE-Systemerweiterung nur nach den macOS-Hinweisen freigeben.
4. Prüfen Sie die Abhängigkeiten nach Installation und Freigabe erneut. NTFS-Lese-/Schreibzugriff und zugehörige Aktionen sind erst möglich, wenn MacFUSE und `ntfs-3g` bereit sind. Wenn macOS die App als beschädigt blockiert oder Dateisystem- bzw. Kernel-Erweiterungen bestätigt werden müssen, lesen Sie die folgenden Abschnitte.

## Kapitel 2. Den Mac vorbereiten

### Quarantäne nur für eine App entfernen vs Gatekeeper global deaktivieren

#### „Die Datei ist beschädigt, in den Papierkorb legen“

Weil [Apple übertragene Software hinter einem Installationsschutz hält](https://developer.apple.com/developer-id/), kann beim Start die Meldung erscheinen, die Software sei beschädigt und gehöre in den Papierkorb. Wählen Sie Abbrechen.

![](images/1.jpg)

Unter **App → Terminal** heben Sie die Quarantäne mit diesem Befehl auf:

```bash
xattr -cr /Applications/nigate.app
```

![](images/2.jpg)

Gehen Sie wie im Screenshot vor.

![](images/3.jpg)

#### Beliebige Quellen erlauben

Gatekeeper global deaktivieren:

```bash
sudo spctl --master-disable
```

Erscheint `Globally disabling the assessment system needs to be confirmed in System Settings.`, folgen Sie dem Screenshot.

![](images/4.jpg)

#### Kurzfassung

`xattr -cr`: gezielt freigeben, präzise und sicherer — behebt nur das aktuelle App-Problem. (⭐⭐⭐⭐⭐ bevorzugt)

`spctl --master-disable`: global aus, sehr hohes Risiko — das Sicherheitstor des Mac wird vollständig geöffnet. (⭐⭐⭐ nicht empfohlen, aber für IT-Fachleute nutzbar)

### Kernel-Erweiterungen von Drittanbietern zulassen

Wenn der Dialog **System Extension Blocked** erscheint, öffnen Sie in den Systemeinstellungen **Datenschutz & Sicherheit** und erlauben Sie die Systemerweiterung von „Benjamin Fleischer“.

![](images/bc-3.jpg)

Klicken Sie im Bereich Sicherheit unter Datenschutz & Sicherheit, um die Systemerweiterung zu aktivieren.

![](images/bc-1.jpg)

Anschließend werden Sie aufgefordert, den Mac auszuschalten und in den Wiederherstellungsmodus zu wechseln. Klicken Sie auf **Ausschalten** und fahren Sie mit dem Abschnitt **SIP deaktivieren** fort.

![](images/bc-2.jpg)

### SIP deaktivieren

SIP steht für System Integrity Protection (Systemintegritätsschutz). Damit soll selbst das Root-Konto das System nicht vollständig kontrollieren können; das Verfahren heißt auch Rootless. SIP ist standardmäßig eingeschaltet. Wie im Screenshot zu sehen, ist das hier eindeutig der Fall.

![](images/6.jpg)

Halten Sie nach dem Herunterfahren die Ein/Aus-Taste gedrückt, bis **Startoptionen werden geladen** erscheint.

![](images/7.gif)

Halten Sie die Ein/Aus-Taste weiter gedrückt.

![](images/8.jpg)

Jetzt können Sie die Taste loslassen.

![](images/9.jpg)

Wählen Sie das Konto, klicken Sie auf **Weiter** und geben Sie das Mac-Passwort ein.

![](images/10.jpg)

Klicken Sie auf **Optionen** und fahren Sie fort.

![](images/11.jpg)

Wählen Sie in der Menüleiste **Dienstprogramme → Startsicherheitsdienstprogramm**.

![](images/12.jpg)

Alternativ können Sie im Terminal `csrutil disable` eingeben, den Vorgang beenden und den Mac neu starten (Methode 2).

Wir bleiben bei Methode 1 und klicken auf **Sicherheitsrichtlinie**.

![](images/13.jpg)

Setzen Sie die Richtlinie auf **Reduzierte Sicherheit**, aktivieren Sie **Benutzerverwaltung von Kernel-Erweiterungen identifizierter Entwickler zulassen** und bestätigen Sie.

![](images/14.jpg)

Mit `csrutil status` im Terminal sehen Sie, ob SIP disable oder enable ist.

![](images/15.jpg)

### Dateisystemerweiterungen aktivieren

Öffnen Sie in den **Allgemein**-Einstellungen nacheinander **Anmeldeobjekte & Erweiterungen** > **Erweiterungen** > **Nach Kategorie** > **Dateisystemerweiterungen**. Klicken Sie anschließend auf das Informationssymbol des Eintrags, oder springen Sie mit dem folgenden Befehl zu **Dateisystemerweiterungen**, und aktivieren Sie ntfs-3g (falls vorhanden), macFUSE und verwandte Optionen.

```shell
open "x-apple.systempreferences:com.apple.ExtensionsPreferences?extensionPointIdentifier=com.apple.fskit.fsmodule"
```

![](images/5.jpg)

## Kapitel 3. Datenträger verstehen

**Zwei Volume-Karten bedeuten nicht unbedingt zwei Geräte.** So liegen `Untitled` (`disk6s2`) und `Untitled 1` (`disk6s3`) beide auf dem externen Laufwerk `disk6`. Möchten Sie nur das erste Volume vorübergehend deaktivieren, wählen Sie „Aushängen“. Möchten Sie das Laufwerk vom Mac trennen, wählen Sie „Auswerfen“. Dabei werden beide Volumes ausgehängt.

### Vom Gerät zur Datei: Was steht auf der Karte?

| Begriff | Beispiel | Bedeutung |
| --- | --- | --- |
| Gerät (gesamtes Laufwerk) | `disk6` | Hier ist das externe Laufwerk gemeint, das Sie an den Mac anschließen. Es kann mehrere Partitionen enthalten. |
| Partitionstabelle | GPT | Hält fest, welche Partitionen es auf dem Laufwerk gibt, wo sie liegen und wie groß sie sind. |
| Partition | `disk6s2` | Ein abgegrenzter Bereich auf dem Laufwerk, hier die zweite Partition. |
| Dateisystem | NTFS | Legt fest, wie Dateien und Ordner in diesem Bereich organisiert sind. Weitere gängige Formate sind exFAT und APFS. |
| Volume | `Untitled` | Eine Speichereinheit, die Sie einzeln einhängen und zum Speichern von Dateien nutzen können. Hier ist es das NTFS-Volume auf der zweiten Partition. |
| Volume-Name | `Untitled` | Der angezeigte Name des Volumes. Sie können ihn ändern. Mehrere Volumes können denselben Namen haben. |
| Kennung | `disk6s2` | Damit unterscheidet macOS derzeit Laufwerke oder Partitionen. Die Karte zeigt die Kennung der Partition oder des Laufwerks, auf der bzw. dem das Volume liegt. |
| Einhängepunkt | `/Volumes/Untitled` | Pfad, über den Sie nach dem Einhängen auf die Dateien zugreifen. Beim Aushängen bleiben das Volume und seine Dateien auf dem Laufwerk. |

Beim **Einhängen** bindet macOS das Volume in die Ordnerstruktur ein, sodass Sie es im Finder öffnen können. Ein eingehängtes Volume kann schreibgeschützt sein oder Lese- und Schreibzugriff erlauben. „Ausgehängt“ bedeutet weder „schreibgeschützt“ noch „vom Mac getrennt“.

### Was bedeuten /dev/disk4, disk4s1 und disk4s2?

| Schreibweise | Bedeutung |
| --- | --- |
| `disk4`, `/dev/disk4` | Das Erste ist die Kennung des gesamten Laufwerks, das Zweite sein Gerätepfad im System. Die `4` vergibt macOS. Sie steht nicht für den USB-Anschluss. |
| `disk4s1` | Auf einem gewöhnlich partitionierten Laufwerk steht `s1` für Partition 1. Das kann die EFI-Systempartition sein, die normalerweise keine persönlichen Dateien enthält. |
| `disk4s2`, `/dev/disk4s2` | Partition 2 desselben Laufwerks und ihr Gerätepfad. `s2` bedeutet nicht „zweites NTFS-Volume“ und sagt nichts über das Dateisystem aus. |
| `/dev/disk6 (external, physical)` | Ein anderes Laufwerk. `external` bedeutet „extern“, `physical` bedeutet „physisch“. Der Hinweis in Klammern gehört nicht zum Pfad. |

Pfade unter `/dev/` verweisen auf Laufwerke oder Partitionen. Ihre Dateien öffnen Sie über den Einhängepunkt unter `/Volumes/`. **Die Nummern können sich ändern.** Nach erneutem Anschließen oder einem Neustart kann aus `disk4` etwa `disk6` werden. Die alte Nummer kann dann zu einem anderen Gerät gehören.

Nicht jeder Partition entspricht genau ein Volume. Ein NTFS-Volume kann ein ganzes Laufwerk ohne Partitionstabelle belegen. In einem APFS-Container können sich mehrere Volumes den Speicherplatz teilen. Bei `synthesized` (einem von macOS erzeugten logischen Laufwerk) lässt sich das physische Laufwerk nicht allein an der Nummer erkennen.

### Wie erkenne ich, ob zwei Volumes auf demselben Laufwerk liegen?

**Im Festplattendienstprogramm:** Wählen Sie „Darstellung“ > „Alle Geräte einblenden“ und klappen Sie das externe Laufwerk auf. Prüfen Sie, ob beide Volumes unter demselben Gerät auf der obersten Ebene stehen. Vergleichen Sie auch das Modell und die Gesamtkapazität des Laufwerks. Die Karte zeigt die Kapazität des Volumes, nicht unbedingt die des gesamten Laufwerks.

**Im Terminal:** Geben Sie `diskutil list` ein. Der Befehl zeigt nur Informationen an und ändert nichts am Laufwerk. Hier ein vereinfachtes Beispiel. Auf Ihrem Mac können die Nummern und Größen abweichen.

```text
/dev/disk6 (external, physical):
   #: TYPE                  NAME         SIZE       IDENTIFIER
   0: GUID_partition_scheme             *128.0 GB   disk6
   1: EFI                   EFI           209.7 MB  disk6s1
   2: Microsoft Basic Data  Untitled       70.0 GB  disk6s2
   3: Microsoft Basic Data  Untitled 1     57.8 GB  disk6s3
```

1. Suchen Sie ganz rechts unter `IDENTIFIER` nach `disk6s2`, der Kennung auf der Karte. Schauen Sie dann nach oben: `disk6s2` und `disk6s3` stehen beide unter `/dev/disk6`. `disk5s2` gehört dagegen zu einem anderen Laufwerk. Auch bei gleichem Namen ist es ein anderes Volume.
2. Zeile `0` zeigt das Partitionsschema und die Gesamtkapazität des Laufwerks, kein weiteres Volume. Zeile `1` zeigt die EFI-Systempartition. Sie erscheint normalerweise nicht in der Liste der NTFS-Volumes.
3. `Microsoft Basic Data` ist ein Partitionstyp. Daraus allein lässt sich nicht erkennen, ob das Volume NTFS verwendet. Geben Sie `diskutil info disk6s2` mit Ihrer eigenen Kennung ein. Prüfen Sie `Part of Whole` (zugehöriges Laufwerk, hier `disk6`), `File System Personality` (Dateisystem) und `Mount Point` (Einhängepunkt). Auch dieser Befehl liest nur Informationen aus.

### Sie wählen ein Volume aus – was ist davon betroffen?

Angenommen, Sie wählen eine Aktion auf der Karte von `Untitled` (`disk6s2`). Das andere Volume heißt `Untitled 1` (`disk6s3`).

| Ziel | Aktion | Auswirkung |
| --- | --- | --- |
| Schreibzugriff ändern | Lesen/Schreiben / Schreibschutz wiederherstellen | Nur der Zugriffsmodus des ausgewählten Volumes ändert sich. Das andere Volume bleibt unverändert. |
| Ein Volume vorübergehend deaktivieren | Aushängen | Nur `Untitled` wird ausgehängt. `Untitled 1` bleibt nutzbar. Das Gerät bleibt angeschlossen. |
| Laufwerk vom Mac trennen | Auswerfen | Alle Volumes auf `disk6` werden ausgehängt. Schließen Sie zuerst alle Dateien und warten Sie, bis alle Übertragungen abgeschlossen sind. Ziehen Sie das Kabel erst nach erfolgreichem Auswerfen ab. |
| Gesamtes Laufwerk löschen | Formatieren | Nigate erstellt die Partitionstabelle von `disk6` neu. **Dabei werden alle Partitionen und Daten unwiderruflich gelöscht.** Sichern Sie vorher alle wichtigen Dateien auf dem gesamten Laufwerk. |

**Die Dialoge Auswerfen und Formatieren listen die auf demselben Laufwerk erkannten Datenpartitionen und deren Formate, soweit erkannt.** Prüfen Sie vor der Bestätigung die Kennung des gesamten Laufwerks im Titel und die Volume-Namen darunter. Möchten Sie nur ein Volume aushängen, brechen Sie ab und wählen Sie **Aushängen**. **Wenn Sie nur eine Partition formatieren möchten, müssen Sie abbrechen.** Verwenden Sie danach die Datenträgerverwaltung in Windows und prüfen Sie genau, welche Partition Sie auswählen.

### Gemischte Partitionen

Ein Laufwerk kann sowohl NTFS- als auch Nicht-NTFS-Datenpartitionen enthalten. Beispiel: `disk5` enthält Ventoy (disk5s1 · ExFAT) und SanDisk (disk5s2 · NTFS). Reservierte Partitionen wie EFI allein machen ein Laufwerk nicht gemischt.

`Windows_NTFS` ist ein Partitionstyp. Das tatsächliche Dateisystem steht im Feld **File System Personality** in der Ausgabe von `diskutil info` für jede Partition.

Nur NTFS-Volumes erhalten Aktionskarten, daher hat hier nur SanDisk eine. Der gemeinsame Rahmen und das Abzeichen `disk5` gruppieren Karten nach physischem Laufwerk. Das Abzeichen **ExFAT** bezieht sich auf eine andere Partition auf demselben Laufwerk (Ventoy), nicht auf Format oder Zugriffsrechte von SanDisk. Bei eingeklappter Gruppe zählt der Speicherplatz nur NTFS-Volumes.

**Lese-/Schreibzugriff** oder **Aushängen** betrifft nur SanDisk. **Auswerfen** trennt das gesamte Gerät, einschließlich Ventoy. **Formatieren löscht unwiderruflich alle Partitionen und Daten auf `disk5`, auch nicht aufgeführte Partitionen. Sichern Sie zuerst das gesamte Laufwerk.** Prüfen Sie in beiden Dialogen, dass das Ziel das gesamte Laufwerk (`disk5`) ist, nicht eine Partition wie `disk5s2`.

## Kapitel 4. Oberfläche und Status

Titelleiste, Menüleiste und Volume-Karten nutzen dieselben Symbole und Farben.

### Symbolübersicht

**Navigation**

- {sf:puzzlepiece.extension} Abhängigkeiten
- {sf:externaldrive} NTFS-Geräte
- {sf:questionmark.circle} Hilfe
- {sf:gearshape} Einstellungen

**Titelleiste**

- {sf:cup.and.saucer.fill} Ruhezustandsschutz wechseln
- {sf:lock.shield} Statusschutz umschalten (3 Sekunden gedrückt halten)
- {sf:power} Beenden
- {sf:heart.fill} Unterstützung
- {icon:cyber-eye} Cyberauge
- {sf:info.circle} Über die App
- {sf:sun.max.fill} Helles Erscheinungsbild
- {sf:moon.fill} Dunkles Erscheinungsbild

**Statuspunkt**: der kleine Punkt neben dem Titel.

- {sf:circle.fill:green} Grün: alle eingehängten Volumes mit Lese-/Schreibzugriff
- {sf:circle.fill:orange} Orange: alle eingehängten Volumes schreibgeschützt
- {sf:circle.fill:gray} Grau: nichts eingehängt (kein NTFS-Volume erkannt oder alle ausgehängt)
- {sf:circle.fill:red} Rot: fehlende Kernabhängigkeit (nur Titelleiste; das Menüleistensymbol wird dafür nicht rot)

Mehrere Zustände erscheinen in gleich breiten Segmenten von links nach rechts: grün, orange, dann grau, unabhängig von der Anzahl der Volumes. Die Einfärbung des Menüleistensymbols steht im nächsten Abschnitt.

**Geräteaktionen**

- {sf:arrow.clockwise} Aktualisieren
- {sf:externaldrive} Einhängen
- {sf:pencil} Lese-/Schreibzugriff
- {sf:eye} Schreibschutz wiederherstellen
- {sf:eject} Volume aushängen
- {sf:externaldrive.badge.xmark} gesamtes Gerät auswerfen
- {sf:wrench.and.screwdriver} Reparieren
- {sf:character.cursor.ibeam} Umbenennen
- {sf:internaldrive} gesamtes Laufwerk formatieren

Jedes Aktionssymbol hat eine Textbezeichnung. Laufwerkssymbol und Status auf der Karte sind grün bei Lese-/Schreibzugriff, orange bei Schreibschutz und grau bei ausgehängt.

### Dynamische Statusanzeige

Das Nigate-Symbol in der Menüleiste ändert je nach Aktivierungsstatus der Volumes seine Farbe. Die gleich breiten Farbsegmente sind von links nach rechts in derselben Reihenfolge angeordnet wie die Punkte in der Titelleiste. Beim Lesen, Schreiben oder Löschen von Daten wird das entsprechende Segment sanft abwechselnd heller und dunkler. Ein Klick öffnet die Volume-Liste. Nach dem Schließen des Fensters bleibt die App in der Menüleiste.

Ist die Option **Dynamische Statusanzeige in der Menüleiste** unter **Einstellungen → Status und Hinweise** ausgeschaltet oder sind noch keine NTFS-Volumes in der Liste, bleibt das Symbol ungefärbt. Bei aktivierter Option **Bewegung reduzieren** in der Bedienungshilfe ändert sich die Farbe weiterhin, ohne zu pulsieren.

- **Weiß**: alle eingehängten Volumes mit Lese-/Schreibzugriff und kein Transfer.
- **Grünes Pulsieren** (weiß nach grün): ein Volume mit Lese-/Schreibzugriff liest, schreibt oder kopiert.
- **Orange**: alle eingehängten Volumes schreibgeschützt. Aktivität auf einem schreibgeschützten Volume lässt das orange Segment hell-dunkel pulsieren, nicht grün werden.
- **Grau**: kein NTFS-Volume eingehängt.
- **Grün / orange / grau**: gemischte Zustände teilen sich gleich breite Segmente von links nach rechts, unabhängig von der Anzahl. Aktive Segmente pulsieren.
- **Rotes Pulsieren** (weiß nach rot): Dateien werden gelöscht. Läuft gleichzeitig ein Transfer, ist das Symbol links grün und rechts rot; beide Segmente pulsieren. Rot in der Titelleiste bedeutet eine fehlende Kernabhängigkeit, nicht dasselbe wie Rot in der Menüleiste.

### Fortschrittsring

Beim Einhängen, Kopieren oder Aushängen zeigt Nigate den Fortschritt im Hauptfenster an. Gleichzeitig läuft ein kurzer Bogen um die Öffnung im USB-Symbol in der Menüleiste.

Die Option **Fortschrittsring in der Menüleiste** ist unter **Einstellungen → Status und Hinweise** standardmäßig aktiviert. Wenn Sie die Option deaktivieren, verschwindet nur der Bogen. Die Fortschrittsanzeige im Hauptfenster, die Anzeige der Laufwerksaktivität und der Vorgang selbst bleiben davon unberührt.

Beim Formatieren gibt es eine Besonderheit:

- Nach **Formatieren** erscheint der Ring **sobald der Bestätigungsdialog da ist**. Die Platte wird noch nicht gelöscht; der Ring bedeutet nur, dass Nigate auf die Bestätigung wartet.
- Abbrechen, den Dialog schließen oder das Fenster schließen beendet den Ring.
- Nach dem Bestätigen bleibt der Ring, bis die Formatierung der ganzen Platte fertig ist.

## Kapitel 5. Die Volume-Liste verwenden

Nach dem Anschließen eines NTFS-Laufwerks scannt Nigate die erkannten Volumes und zeigt sie unter **NTFS-Geräte** an. Jede Karte zeigt Volume-Name, Kennung, Einhängepunkt sowie verfügbaren und gesamten Speicherplatz des Volumes. Mit **Aktualisieren** können Sie erneut suchen. Über die Sammelaktionen lassen sich geeignete Volumes einhängen, wieder auf schreibgeschützten Zugriff umstellen oder aushängen. Ausgeworfen werden immer ganze Laufwerke.

### Bedeutung der Aktionen

- **Schreibgeschützt**: Dateien können gelesen, aber nicht geändert werden. Windows-Schnellstart oder Ruhezustand kann NTFS in einem unsicheren Zustand hinterlassen. Fahren Sie Windows vollständig herunter, bevor Sie das Laufwerk erneut am Mac anschließen.
- **Lese-/Schreibzugriff**: Wählen Sie **Lese-/Schreibzugriff** und bestätigen Sie den Administratoreingriff. Das vorhandene Mount wird entfernt und das Volume anschließend mit `ntfs-3g` eingehängt. Schließen Sie zuerst Apps, die auf das Volume zugreifen.
- **Schreibschutz wiederherstellen**: Entfernt das Lese-/Schreib-Mount und lässt macOS das Volume schreibgeschützt einhängen. Die manuelle Auswahl verhindert vorübergehend, dass Auto-Einhängen den Modus wieder ändert.
- **Aushängen**: Entfernt nur das Dateisystem-Mount; das Gerät bleibt angeschlossen. Aktualisieren Sie die Liste, um es erneut einzuhängen.
- **Auswerfen**: Bittet macOS, das Gerät auszuwerfen. Warten Sie auf den erfolgreichen Abschluss, bevor Sie es trennen. Schließen Sie vorher Apps, die das Laufwerk verwenden.
- **Reparieren**: Sichern Sie Ihre Daten vorher, da Daten verloren gehen können. Nach Bestätigung durch einen Administrator hängt Nigate das Volume aus, unterbricht damit laufende Lese- und Schreibvorgänge und behebt mit `ntfsfix` einfache Fehler. Danach wird das Volume bei Erfolg immer schreibgeschützt eingehängt. Aktivieren Sie den Schreibzugriff bei Bedarf manuell. Notieren Sie bei einem Fehler die Meldung und vermeiden Sie wiederholte Reparaturversuche bei wichtigen Daten.
- **Umbenennen**: Geben Sie eine neue Volume-Bezeichnung ein. Nigate hängt das Gerät aus, aktualisiert NTFS-Bezeichnung und Partitionsnamen und stellt den vorherigen Schreibschutz- oder Lese-/Schreibmodus wieder her. Der Name muss 1 bis 32 Zeichen lang sein und darf `\\ / : * ? " < > |` nicht enthalten. Währenddessen keine Dateien übertragen.

### Aushängen oder auswerfen

| Aktion | Dateisystem-Mount | Geräteverbindung | Erneute Verwendung |
| --- | --- | --- | --- |
| Aushängen | Entfernt | Bleibt verbunden | Aktualisieren und erneut einhängen |
| Auswerfen | Zusammen mit dem Gerät entfernt | System wird um Trennung gebeten | Gerät erneut anschließen |

Aushängen ist nicht dasselbe wie sicheres Trennen. Verwenden Sie vor dem Abziehen **Auswerfen** und warten Sie auf die Bestätigung.

### Formatieren

Beim Formatieren werden alle Partitionen und Daten des gesamten Datenträgers unwiderruflich gelöscht. Nigate erstellt eine GPT-Partitionstabelle und ein NTFS-Dateisystem für den ganzen Datenträger; es wird nicht nur das ausgewählte Volume geleert. Sichern Sie vorher Ihre Daten und prüfen Sie Ziellaufwerk und Kapazität.

Aus Sicherheitsgründen ist das Formatieren nur erlaubt, wenn macOS das Ziel als externe physische Festplatte bestätigt, die weder Startvolume noch intern, virtuell, Abbild oder synthetisch ist. Geräte-, Partitions- und Protokollangaben müssen vorhanden und konsistent sein. Fehlende, unbekannte oder widersprüchliche Angaben führen zur Ablehnung. Trennen Sie das Laufwerk nicht und beenden Sie die App während des Vorgangs nicht.

### Automatischer Lese-/Schreibzugriff

Beim Scan verarbeitet Nigate NTFS-Volumes, die **bereits eingehängt und aktuell schreibgeschützt** sind, und hängt sie mit Schreibzugriff neu ein. Das Fenster muss nicht geöffnet sein. Nicht eingehängte, bereits beschreibbare oder nicht erkannte Geräte sind keine Kandidaten. Für automatische Einhängeaktionen kann eine Administratorbestätigung erforderlich sein.

Das Wiederherstellen des Schreibschutzes ändert nur den Mount-Modus, ohne das Volume zu reparieren. Danach und nach einer erfolgreichen manuellen Reparatur bleibt das Volume für die aktuelle Verbindung schreibgeschützt, bis Sie den Schreibzugriff manuell aktivieren.

## Kapitel 6. App-Einstellungen

Start bei der Anmeldung, Sprache, Darstellung und Ruhezustandsschutz finden Sie hier.

### Einstellungen

Unter **Allgemein** wählen Sie die Sprache und legen die Optionen **Beim Anmelden öffnen** und **Tab beim Start** fest.

Unter **Status und Hinweise** können Sie die Optionen **Hinweise in der Dynamic Island**, **Fortschrittsring in der Menüleiste** und **Dynamische Statusanzeige in der Menüleiste** unabhängig voneinander ein- und ausschalten. Die Dynamic Island zeigt oben im Hauptfenster den Fortschritt von Vorgängen und kurze Meldungen an. Der Ring ist standardmäßig aktiviert. Beim Deaktivieren wird nur der Ring in der Menüleiste ausgeblendet.

Aktivieren Sie unter **Aktionen und Sicherheit** die Option **Passwort bis zum Beenden merken**, damit Nigate das Administratorpasswort beim Aktivieren von Volumes und bei anderen Aktionen wiederverwenden kann. Nigate behält es nur bis zum Beenden im Arbeitsspeicher und legt es nicht im Schlüsselbund ab. Solange kein Passwort im Speicher vorliegt, ist die Taste **Gemerktes Passwort löschen** rechts neben **Aktuelles Passwort** deaktiviert. Wenn Sie die Option ausschalten oder das Passwort löschen, fragt Nigate bei der nächsten Autorisierung erneut danach.

Unter **Aktionen und Sicherheit** ist **Sammelaktionen bestätigen** standardmäßig aktiviert. Nigate fragt nur nach, wenn mehrere Geräte betroffen sind. Mehrere Volumes auf demselben Gerät zählen als ein Gerät.

**Erweitert** ist standardmäßig eingeklappt. Klicken Sie zum Auf- oder Zuklappen auf eine beliebige Stelle in der Überschriftszeile. Der Schalter **Intelligentes Wachhalten** steuert nur den intelligenten Modus (türkis). Für **Nie Ruhezustand** (kaffeebraun) klicken Sie auf die Kaffeetasse in der Titelleiste.

Als **Methode zum Aktivieren von Volumes** ist `ntfs-3g` (Kompatibilität) voreingestellt. FSKit erfordert macOS 15.4 oder neuer sowie die installierte und aktivierte FSKit-Erweiterung von Nigate. Auch nach der Aktivierung in den Systemeinstellungen können Sie FSKit erst auswählen, wenn die Erweiterung einsatzbereit ist.

Beim Schließen des Fensters bleibt Nigate in der Menüleiste und wird nicht beendet. Über das Menüleisten-Symbol können Sie das Fenster wieder öffnen oder NTFS-Geräte verwalten. Sprache und Darstellung werden automatisch gespeichert. Der Ruhezustandsschutz lässt sich auch in der Titelleiste steuern.

**Eigene Hintergründe**: Klicken Sie in der oberen Symbolleiste auf {icon:cyber-eye} **Cyberauge** und wählen Sie in den **Hintergrundeinstellungen** die Option **Bild oder Video hinzufügen**. Pro Bild sind maximal 10 MB und pro Video maximal 200 MB zulässig. Sie können insgesamt bis zu 11 eigene Hintergründe speichern. Mitgelieferte Hintergründe zählen nicht mit. Die App importiert Bilder mit identischem Dateiinhalt nur einmal, auch wenn Sie die Datei umbenennen. Ist das Limit erreicht, entfernen Sie zuerst mit **Hintergrund löschen** einen älteren eigenen Hintergrund.

Um mehrere Hintergründe zu löschen, klicken Sie unter **Eigene Hintergründe** auf **Mehrfachauswahl**. Markieren Sie die gewünschten Bilder oder Videos oder klicken Sie auf **Alles auswählen**. Klicken Sie auf **Auswahl löschen** und bestätigen Sie den Vorgang. Nur die Kopien in der App werden gelöscht. Die Originaldateien bleiben unverändert.

### Ruhezustandsschutz und Statusschutz

Klicken Sie auf das Kaffeetassen-Symbol in der Titelleiste, um zwischen **Ruhezustand erlaubt → Nie Ruhezustand → Intelligenter Ruhezustandsschutz → Ruhezustand erlaubt** zu wechseln. Der intelligente Schutz ist die Voreinstellung. Bei aktivem Statusschutz ist diese Steuerung gesperrt.

- **Ruhezustand erlaubt**: Nigate verhindert den Ruhezustand nicht.
- **Nie Ruhezustand**: Verhindert den Ruhezustand dauerhaft, auch wenn das Laufwerk gerade nicht verwendet wird. Geeignet für lange Aufgaben.
- **Intelligenter Ruhezustandsschutz**: Überwacht nur eingehängte Datenträger. Bei Festplattenaktivität wird der Ruhezustand verhindert; etwa 20 Sekunden nach Ende der Aktivität wieder erlaubt. Ohne eingehängte Datenträger wird er nicht dauerhaft verhindert.

Beim Beenden der App wird der Ruhezustandsschutz beendet. Halten Sie das Schildsymbol in der Titelleiste 3 Sekunden gedrückt, um den Statusschutz ein- oder auszuschalten. Er verhindert versehentliche Änderungen, schützt aber nicht vor Defekten oder Datenverlust.

## Kapitel 7. Fehlerbehebung

### Warum ist das Volume schreibgeschützt?

macOS hängt NTFS standardmäßig schreibgeschützt ein. Prüfen Sie auf der Seite **Abhängigkeiten**, ob MacFUSE und `ntfs-3g` bereit sind, und wählen Sie dann **Lese-/Schreibzugriff**. Falls Windows-Schnellstart oder Ruhezustand verwendet wurde, schließen Sie das Laufwerk an Windows an und fahren Sie Windows vollständig herunter.

### Einhängen schlägt fehl oder läuft in ein Timeout

Prüfen Sie die Abhängigkeiten erneut, schließen Sie andere Apps mit Zugriff auf das Laufwerk und kontrollieren Sie die Administratorbestätigung. Ein nicht ordnungsgemäß beendetes Windows kann ebenfalls Inkonsistenzen verursachen. Aktualisieren Sie nach einem Timeout die Geräteliste, bevor Sie es erneut versuchen, und wiederholen Sie den Vorgang nicht während einer Übertragung.

### Fehler `Resource busy`

Schließen Sie Finder-Fenster und Apps, die das Volume verwenden, und wiederholen Sie den ursprünglichen Vorgang. Vermuten Sie einen Dateisystemfehler, sichern Sie zuerst wichtige Daten. Wählen Sie dann **Reparieren** auf der Gerätekarte und bestätigen Sie als Administrator. Falls der Fehler bestehen bleibt, notieren Sie ihn und wenden Sie sich an den Support, statt destruktive Terminalbefehle auf eine unsichere Gerätekennung anzuwenden.

### `umount: Operation not permitted` trotz richtigem Passwort

Das Passwort ist nicht falsch. Vor dem Lese-/Schreibzugriff muss das vorhandene Volume ausgehängt werden. Auf neueren macOS-Versionen lehnt Disk Arbitration `sudo umount` oft ab; Nigate verwendet dann `diskutil unmount`. Falls es weiterhin fehlschlägt:

1. Finder-Fenster und Apps mit Zugriff auf den Datenträger schließen.
2. Unter **Systemeinstellungen → Datenschutz & Sicherheit** Nigate den Zugriff auf Wechseldatenträger erlauben.
3. Bei Bedarf vollen Festplattenzugriff erteilen, Nigate vollständig beenden und neu starten.
4. Das macOS-Anmeldepasswort verwenden, nicht das iCloud-Passwort oder eine separate Sperrbildschirm-PIN.

### Warum ist das Volume nach der Reparatur schreibgeschützt?

Nach erfolgreicher manueller Reparatur ist das normal. Aktivieren Sie den Schreibzugriff bei Bedarf manuell. Falls das nicht gelingt, beachten Sie Folgendes: `ntfsfix` hat nur begrenzte Fähigkeiten und kann möglicherweise nur einige Metadaten reparieren. Prüfen Sie das Laufwerk unter Windows mit Administratorrechten mit `chkdsk`. Sind wichtige Daten nicht erreichbar, schreiben Sie nichts mehr auf das Laufwerk und priorisieren Sie die Datenrettung.

### MacFUSE ist nach einem macOS-Upgrade veraltet oder die Erweiterung wird blockiert

Klappen Sie MacFUSE auf der Seite **Abhängigkeiten** auf und folgen Sie dort den Schritten zum Aktualisieren der offiziellen Version. Bestätigen Sie die verifizierte Erweiterung unter **Systemeinstellungen → Datenschutz & Sicherheit**. Die Bezeichnungen unterscheiden sich je nach macOS-Version. Lassen Sie Gatekeeper nicht dauerhaft deaktiviert. Falls die Anleitung eine vorübergehende Sicherheitsänderung verlangt, beachten Sie den Warnhinweis und stellen Sie die Einstellung sofort danach wieder her. Kann ein Mac mit Apple-Chip die Kernel-Erweiterung weiterhin nicht laden, siehe **SIP deaktivieren** oben.

### Wo finde ich das Gerät nach dem Aushängen?

Aushängen entfernt nur das Dateisystem-Mount; das Gerät bleibt angeschlossen. Aktualisieren Sie die Liste, um es wieder einzuhängen. Verwenden Sie **Auswerfen**, bevor Sie es trennen.

Weitere Hilfe finden Sie im [Fehlerbehebungszentrum](https://github.com/hoochanlon/Free-NTFS-for-Mac/issues/9). Geben Sie bei einer Meldung macOS-Version, Gerätedetails, ausgeführte Aktion und die vollständige Fehlermeldung an. Veröffentlichen Sie keine Kennwörter oder privaten Dateiinhalte.

## Spezial: Cyberpunk 2027

### Mit dem Cyberauge den Hintergrund ändern

Klicken Sie in der oberen Symbolleiste auf {icon:cyber-eye} **Cyberauge**, um die **Hintergrundeinstellungen** zu öffnen. Um diesen Skin anzuwenden, wählen Sie unter **Mitgelieferte Hintergründe** die Nachtansicht aus, die in der Abbildung unten blau umrahmt ist. Wenn Sie ein eigenes Bild oder Video als Hintergrund verwenden möchten, klicken Sie auf **Bild oder Video hinzufügen**.

![Vorschau eines mit dem Cyberauge ausgewählten Skins](images/cyberpunk2027.jpg)

### Sobald ich diese Bestellung ausgeliefert habe

> [!CHAT-LEFT] David: Lucy, sobald ich diese Bestellung ausgeliefert habe, besorg ich uns eine Wohnung in Country Garden.
> [!CHAT-RIGHT] Lucy: David, schalt erst mal die automatische Auftragsannahme aus.
> [!CHAT-SYSTEM] System: Sie haben eine neue Essensbestellung. Bitte bearbeiten Sie sie umgehend.

![Straßenszene](images/street2027.jpg)

### Jenseits von Night City

In Night City hat David ein Sandevistan. Im echten Leben hat er nur ein E-Bike und einen Countdown, der ihm bei jeder Lieferung im Nacken sitzt.

In Night City träumt Lucy davon, dieser Stadt zu entkommen. Im echten Leben hofft sie vielleicht nur, dass ihre Schicht heute etwas früher endet und ihre schmerzenden Beine und Füße den Heimweg zu ihrem gemieteten Zimmer noch schaffen.

Mögen David und Lucy es in dieser Welt gemeinsam bis zum Mond schaffen.

### Der letzte Monolog

David Martinez wollte nie über Night City herrschen. Nicht einen Augenblick lang. Als er anfangs die Zähne zusammenbiss und sich ein Sandevistan in die Wirbelsäule rammen ließ, wollte er nur den Rest des Schulgelds und der Miete bezahlen, für die sich seine Mom zu Tode geschuftet hatte. Später riskierte er bei einem gefährlichen Auftrag nach dem anderen sein Leben, nur um genug Geld für ein Ticket zum Mond zusammenzukratzen – für Lucy, das Mädchen, das er liebte. Er glaubte, wenn er nur schnell genug rannte, genug einsteckte und sich die teuerste Ausrüstung einbauen ließ, könnte er aus eigener Kraft dieser Stadt entkommen, die Menschen bei lebendigem Leib verschlang.

Doch erst ganz am Ende, als Adam Smasher ihn auf dem Dach des Arasaka Towers zermalmte, begriff er: Auf dieser Rennstrecke sind schon die Regeln so angelegt, dass man immer schneller werden muss, ohne Ende. Wer da als gewöhnlicher Mensch versucht, das Spiel zu gewinnen, indem er seinen Körper über dessen Grenzen treibt, lässt sich auf ein Glücksspiel ein, bei dem von Anfang an feststeht, dass er alles verlieren wird.
