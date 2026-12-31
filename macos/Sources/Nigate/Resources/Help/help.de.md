# Nigate Anleitung

## Kapitel 1. Erste Schritte

Klären Sie zuerst, wofür Nigate da ist und welche Risiken bestehen; prüfen Sie danach die Abhängigkeiten.

### Über die App und Sicherheit

Nigate ist eine native macOS-App auf Basis von Swift und SwiftUI. Sie erkennt NTFS-Volumes über die macOS-Datenträgerdienste. Für den Schreibzugriff verwendet Nigate standardmäßig `ntfs-3g` mit macFUSE.

| Methode | System | Voraussetzungen |
| --- | --- | --- |
| ntfs-3g (Kompatibilität), Standard | macOS 14+ | macFUSE und `ntfs-3g`, optional `fswatch`. |
| FSKit (experimentell) | macOS 15.4+ | In der aktuellen Version ausgegraut und nicht auswählbar. Der Signatur fehlt die nötige FSKit-Berechtigung. |

FSKit ändert nur die Art des Einhängens. Für Reparaturen und zum Formatieren können weiterhin externe Werkzeuge nötig sein.

> [!IMPORTANT]
> Einhängen, Reparieren und Formatieren können die Daten auf dem Datenträger beeinflussen. Sichern Sie wichtige Dateien vorher. Trennen Sie das Gerät während einer Übertragung nicht und beenden Sie die App nicht zwangsweise. `ntfsfix` behebt nur bestimmte NTFS-Probleme und ersetzt Windows `chkdsk` nicht.

Die App deaktiviert Gatekeeper nicht und ändert keine globalen Sicherheitseinstellungen. Folgen Sie bei der Installation von MacFUSE oder einer Systemerweiterung den aktuellen macOS-Hinweisen und prüfen Sie, ob die Quelle vertrauenswürdig ist.

Bei **Per Passwort (Standard)** nimmt Nigate Ihr Administratorpasswort entgegen und übergibt es zur Prüfung an macOS. Bei **Über das System** prüft macOS Ihre Identität direkt. Nigate erhält dabei kein Passwort. Builds aus dem Quellcode und Builds mit Ad-hoc-Signatur unterstützen die Systemautorisierung nicht.

### Erste Schritte und Abhängigkeiten

1. Wählen Sie unter **Systemabhängigkeiten** die Option **Abhängigkeiten prüfen**. Für die Standardmethode klicken Sie auf **Abhängigkeiten installieren**. Folgen Sie den Hinweisen in Terminal und macOS, um fehlende Komponenten wie die Xcode Command Line Tools und Homebrew zu installieren.
2. Klicken Sie nach der Installation oder Freigabe erneut auf **Abhängigkeiten prüfen**. Prüfen Sie, ob `ntfs-3g` und macFUSE bereit sind. In der aktuellen Version können Sie den FSKit-Schritt in Kapitel 2 überspringen.
3. Schließen Sie das Laufwerk an, klicken Sie unter **NTFS-Geräte** auf **Aktualisieren** und prüfen Sie Name und Kennung des Volumes. Für Schreibzugriff wählen Sie **Lesen & Schreiben** und bestätigen die Anfrage.

## Kapitel 2. Den Mac vorbereiten

> [!IMPORTANT]
> Die Bildschirmfotos und die Animation zeigen ältere Versionen und sind keine Installationsanleitung. Übernehmen Sie weder die Befehle noch die Sicherheitseinstellungen aus den Bildern.

### Nigate lässt sich nicht öffnen

Prüfen Sie die Quelle. Ist sie nicht vertrauenswürdig oder meldet macOS, die App sei beschädigt, brechen Sie ab. Laden Sie Nigate von der offiziellen Veröffentlichungsseite erneut herunter und prüfen Sie den Download. Erzwingen Sie das Öffnen nicht, wenn die Meldung bestehen bleibt.

![](images/1.jpg)

Kann macOS lediglich den Entwickler nicht verifizieren und haben Sie die Vertrauenswürdigkeit der App geprüft, öffnen Sie nach dem ersten Startversuch **Systemeinstellungen → Datenschutz & Sicherheit**. Wählen Sie, falls angeboten, **Dennoch öffnen** nur für Nigate. Lassen Sie Gatekeeper aktiviert.

![](images/2.jpg)

![](images/3.jpg)

![](images/4.jpg)

### macFUSE-Erweiterung freigeben

Blockiert macOS bei der Installation die Erweiterung, vergleichen Sie Quelle und Entwickler des Pakets mit den offiziellen macFUSE-Angaben. Nur bei Übereinstimmung geben Sie diese Erweiterung gemäß den aktuellen Systemhinweisen frei. Sichern Sie Ihre Arbeit vor einem erforderlichen Neustart.

![](images/5.jpg)

![](images/6.jpg)

![](images/7.jpg)

#### Startsicherheit auf Macs mit Apple-Chip

**„Reduzierte Sicherheit“ schaltet den Systemintegritätsschutz (SIP) nicht aus und gehört nicht zur normalen Installation von Nigate.** Nur wenn Ihre macFUSE-Version tatsächlich eine Kernel-Erweiterung laden muss, prüfen Sie anhand der offiziellen Hinweise von Apple und macFUSE, ob die Startsicherheitsrichtlinie geändert werden muss. Lassen Sie SIP aktiviert.

![](images/8.jpg)

![](images/9.gif)

![](images/10.jpg)

![](images/11.jpg)

![](images/12.jpg)

![](images/13.jpg)

**Diese älteren Ansichten der macOS-Wiederherstellung dienen nur zur Orientierung. Übernehmen Sie die Einstellungen nicht.**

![](images/14.jpg)

![](images/15.jpg)

![](images/16.jpg)

![](images/17.jpg)

### FSKit-Erweiterung von Nigate aktivieren (nur mit FSKit-Berechtigung)

In der aktuellen Version bleibt FSKit auch dann gesperrt, wenn Sie die Erweiterung aktivieren. Überspringen Sie diesen Schritt.

Nur wenn Ihre Nigate-Version mit der FSKit-Berechtigung signiert ist und Sie macOS 15.4 oder neuer verwenden: Aktivieren Sie **Nigate** unter **Systemeinstellungen → Allgemein → Anmeldeobjekte & Erweiterungen → Dateisystemerweiterungen**. Klicken Sie in Nigate auf **Abhängigkeiten prüfen**. Wählen Sie **Einstellungen → Experimentell → Methode zum Aktivieren von Volumes → FSKit** erst, wenn für FSKit der Status **Verfügbar** angezeigt wird.

![](images/18.jpg)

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

**Format prüfen:** Wählen Sie das Volume im Festplattendienstprogramm aus. APFS und exFAT sind keine NTFS-Dateisysteme und erhalten deshalb keine eigene Karte. **Formatieren Sie den Datenträger nicht, nur damit Nigate ihn anzeigt.**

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

### Was ist der Unterschied zwischen Arbeitsspeicher und Speicherplatz? <!-- toc: Arbeitsspeicher und Speicherplatz -->

Der freie Speicherplatz auf einer Volume-Karte in Nigate zeigt, **wie viel Platz auf diesem Volume noch für Dateien verfügbar ist**, nicht wie viel Arbeitsspeicher Ihr Mac noch frei hat. Wenn Sie ein Foto öffnen, verarbeitet die App das Bild im Arbeitsspeicher. Speichern Sie die Änderungen auf einem externen Laufwerk, beenden Sie die App und werfen Sie das Laufwerk aus. Beim nächsten Anschließen können Sie das bearbeitete Foto wieder öffnen.

<!-- carousel -->
![Der Arbeitsspeicher (RAM) dient als temporärer Arbeitsbereich, das Laufwerk speichert Dateien dauerhaft](images/19.jpg)
![HDDs, SATA-SSDs, M.2-NVMe-SSDs und externe Laufwerke im Vergleich: Geschwindigkeit, Kapazität und Haltbarkeit](images/20.jpg)
![Einsatzbereiche und typische Übertragungsraten von WD Green, WD Blue, WD Black, WD Red und WD Purple](images/21.jpg)
![SSD-Kaufberatung: Markenklassen und NAND-Flash-Typen im Vergleich](images/22.jpg)

| Merkmal | Arbeitsspeicher (RAM) | Laufwerk (SSD / HDD) |
| --- | --- | --- |
| **Aufgabe** | Hält Programme und Daten bereit, die die CPU gerade verwendet | Speichert Betriebssystem, Apps und Dateien dauerhaft |
| **Ohne Strom** | Daten gehen verloren | Gespeicherte Daten bleiben erhalten |
| **Lese- und Schreibgeschwindigkeit** | Zugriffszeiten meist im Nanosekundenbereich | NVMe-SSDs erreichen beim sequenziellen Lesen und Schreiben mehrere Tausend MB/s. HDDs sind meist langsamer. |
| **Übliche Kapazität** | 16 GB, 32 GB | 512 GB, 1 TB, 2 TB oder mehr |
| **Einfluss auf den Alltag** | Wie flüssig mehrere Apps gleichzeitig laufen | Wie schnell der Mac und Apps starten und wie viele Apps und Dateien auf das Laufwerk passen |
| **Gängige Varianten** | DDR4- oder DDR5-Module oder fest verlöteter Speicher | M.2-NVMe-SSD, SATA-SSD, Festplatte (HDD) |

### Was bedeuten die Farben auf Festplatten? <!-- toc: Farben von WD-Festplatten -->

Western Digital (WD) kennzeichnet seine Produktreihen mit Farben. Sie haben nichts mit den Statusanzeigen in Nigate zu tun. **Am Etikett erkennen Sie, wofür die Festplatte ausgelegt ist. Auf der Volume-Karte sehen Sie, ob Sie gerade auf das Volume schreiben können.**

| Serie | Schwerpunkt | Übliche Drehzahl | Belastung | Typische Einsatzbereiche | Preisniveau |
| --- | --- | --- | --- | --- | --- |
| **WD Green** | Energieeffizienz | Ca. 5.400 U/min | Geringe, gelegentliche Nutzung | Selten benötigte Daten, Downloads | Niedrig |
| **WD Blue** | Allrounder für zu Hause | 5.400 oder 7.200 U/min | Alltägliche Lese- und Schreibzugriffe | PCs zu Hause und im Büro | Niedrig |
| **WD Red / Red Plus / Red Pro** | NAS | Ca. 5.400 bis 7.200 U/min | Dauerbetrieb, für RAID optimiert | NAS mit mehreren Laufwerksschächten, etwa von Synology oder QNAP | Mittel bis hoch |
| **WD Black** | Hohe Leistung | Meist 7.200 U/min | Häufiges Lesen und Schreiben großer Dateien | Gaming, Videoschnitt, Workstations | Hoch |

Die WD Purple (drittes Bild im Karussell oben) ist für kontinuierliche Schreibvorgänge ausgelegt, etwa bei der Videoüberwachung. Geschwindigkeiten und Preise sind Richtwerte. Drehzahl und Garantiezeit hängen vom Modell ab. **Die Farbe allein sagt nichts über die Lebensdauer einer Festplatte aus.**

## Kapitel 4. Oberfläche und Status

Titelleiste, Menüleiste und Volume-Karten nutzen dieselben Symbole und Farben.

### Cyberauge

Klicken Sie in der oberen Symbolleiste auf {icon:cyber-eye} **Cyberauge**, um die **Hintergrundeinstellungen** zu öffnen. Um diesen Skin anzuwenden, wählen Sie unter **Mitgelieferte Hintergründe** die Nachtansicht aus, die in der Abbildung unten blau umrahmt ist. Wenn Sie ein eigenes Bild oder Video als Hintergrund verwenden möchten, klicken Sie auf **Bild oder Video hinzufügen**.

![](images/cyber-eye.jpg)
<figcaption>Die Hintergrundbilder früherer Versionen stammen aus einem Video von [{icon:bilibili} @保安队长叶大宝 ↗](https://www.bilibili.com/video/BV1pSkmzYE1e) und den Kommentaren dazu.</figcaption>

### Symbolübersicht

**Navigation**

- {sf:puzzlepiece.extension} Abhängigkeiten　·　{sf:externaldrive} NTFS-Geräte
- {sf:questionmark.circle} Hilfe　·　{sf:gearshape} Einstellungen

**Titelleiste**

- {sf:cup.and.saucer.fill} Ruhezustandsschutz wechseln
- {sf:lock.shield} Statusschutz umschalten (gedrückt halten oder ziehen)
- {sf:power} Beenden　·　{sf:heart.fill} Unterstützung
- {icon:cyber-eye} Cyberauge　·　{sf:info.circle} Über die App
- {sf:sun.max.fill} Helles Erscheinungsbild　·　{sf:moon.fill} Dunkles Erscheinungsbild

**Statuspunkt**: der kleine Punkt neben dem Titel.

- {sf:circle.fill:green} Grün: alle eingehängten Volumes mit Lese-/Schreibzugriff
- {sf:circle.fill:orange} Orange: alle eingehängten Volumes schreibgeschützt
- {sf:circle.fill:gray} Grau: nichts eingehängt (kein NTFS-Volume erkannt oder alle ausgehängt)
- {sf:circle.fill:red} Rot: fehlende Kernabhängigkeit (nur Titelleiste; das Menüleistensymbol wird dafür nicht rot)

Mehrere Zustände erscheinen in gleich breiten Segmenten von links nach rechts: grün, orange, dann grau, unabhängig von der Anzahl der Volumes. Die Einfärbung des Menüleistensymbols steht im nächsten Abschnitt.

**Geräteaktionen**

- {sf:arrow.clockwise} Aktualisieren　·　{sf:externaldrive} Einhängen
- {sf:pencil} Lese-/Schreibzugriff　·　{sf:eye} Schreibschutz wiederherstellen
- {sf:eject} Volume aushängen　·　{sf:externaldrive.badge.xmark} gesamtes Gerät auswerfen
- {sf:wrench.and.screwdriver} Reparieren　·　{sf:character.cursor.ibeam} Umbenennen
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
- Wenn Sie abbrechen, den Dialog verwerfen oder das Fenster schließen, erlischt der Ring. Sind Hinweise und Abbruchmeldungen in der Dynamic Island aktiv, erscheint oben kurz der Name des abgebrochenen Vorgangs. Die Meldung bestätigt nur den Abbruch der Rückfrage und macht bereits ausgeführte Schritte nicht rückgängig.
- Nach dem Bestätigen bleibt der Ring, bis die Formatierung der ganzen Platte fertig ist.

## Kapitel 5. Die Volume-Liste verwenden

Nach dem Anschließen eines NTFS-Laufwerks scannt Nigate die erkannten Volumes und zeigt sie unter **NTFS-Geräte** an. Jede Karte zeigt Volume-Name, Kennung, Einhängepunkt sowie verfügbaren und gesamten Speicherplatz des Volumes. Mit **Aktualisieren** können Sie erneut suchen. Über die Sammelaktionen lassen sich geeignete Volumes einhängen, wieder auf schreibgeschützten Zugriff umstellen oder aushängen. Ausgeworfen werden immer ganze Laufwerke.

**Eingeklappte Gruppen** zählen nur NTFS-Volumes und deren Speicherbelegung. Auf- und Zuklappen ändert nicht den Umfang der Aktionen. **Alle auswerfen trennt sämtliche Volumes der betroffenen Laufwerke, auch solche mit anderen Dateisystemen.** Speichern Sie Ihre Dateien und warten Sie das Ende aller Übertragungen ab.

### Bedeutung der Aktionen

- **Schreibgeschützt**: Dateien können gelesen, aber nicht geändert werden. Windows-Schnellstart oder Ruhezustand kann NTFS in einem unsicheren Zustand hinterlassen. Fahren Sie Windows vollständig herunter, bevor Sie das Laufwerk erneut am Mac anschließen.
- **Lesen & Schreiben**: Schließen Sie Apps mit Zugriff auf das Volume und bestätigen Sie die Anfrage. Nigate hängt das Volume mit der gewählten Methode beschreibbar ein. Schlägt das Einhängen mit FSKit fehl, wechselt Nigate nicht automatisch zu `ntfs-3g`.
- **Zurück zu „Nur Lesen“**: Hängt das Volume mit der aktuellen Methode schreibgeschützt ein. Das repariert es nicht und macht Schreibvorgänge nicht rückgängig.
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

Nigate prüft die Volumes bei jedem Scan, auch bei geschlossenem Fenster. Prüfen Sie den Vorgang, falls macOS eine Administratorbestätigung anfordert.

| NTFS-Volume | Automatischer Lese-/Schreibzugriff |
| --- | --- |
| Schreibgeschützt eingehängt | Nigate versucht, das Volume mit Schreibzugriff neu einzuhängen. |
| Bereits beschreibbar oder nicht eingehängt | Wird unverändert übersprungen. |
| Schreibschutz manuell wiederhergestellt oder manuelle Reparatur erfolgreich | Bleibt für diese Verbindung schreibgeschützt, bis Sie **Lesen & Schreiben** wählen. |

## Kapitel 6. App-Einstellungen

Start bei der Anmeldung, Sprache, Darstellung und Ruhezustandsschutz finden Sie hier.

### Einstellungen

Unter **Allgemein** wählen Sie die Sprache und legen die Optionen **Beim Anmelden öffnen** und **Tab beim Start** fest.

Unter **Status und Hinweise** steuern Sie die **Hinweise in der Dynamic Island** oben im Hauptfenster. Bei Stapelvorgängen sehen Sie die Anzahl der bearbeiteten Elemente und die Gesamtzahl. Gleichzeitige Aufgaben fasst Nigate zusammen. Fehlermeldungen haben Vorrang und nennen die betroffenen Volumes. Kurz aufeinanderfolgende Erfolgsmeldungen erscheinen gebündelt.

**Abbrüche in der Dynamic Island anzeigen** ist standardmäßig aus und zeigt nur bei aktivierten Hinweisen kurz an, welcher Vorgang abgebrochen wurde. **Fortschrittsring in der Menüleiste** (standardmäßig an) und **Dynamische Statusanzeige in der Menüleiste** lassen sich getrennt einstellen.

Unter **Einstellungen → Aktionen und Sicherheit** wählen Sie, wie Nigate Ihr Administratorpasswort speichert:

- **Passwort für diese Sitzung merken** (Standard): Nigate speichert es verschlüsselt im Arbeitsspeicher und löscht es, wenn Sie Nigate vollständig beenden. Das Schließen des Fensters beendet Nigate nicht.
- **Passwort dauerhaft merken**: Nur wenn Sie diese Option ausdrücklich wählen, speichert Nigate das Passwort im macOS-Schlüsselbund. macOS kann Sie um Erlaubnis bitten.

Sie können auch im Passwortdialog **Passwort merken** ankreuzen und die Speicherart wählen. Entfernen Sie das Häkchen, verwendet Nigate das Passwort nur für den aktuellen Vorgang und speichert es weder im Cache noch im Schlüsselbund.

Bei beiden Optionen bleibt das Passwort beim Sperren des Bildschirms erhalten. Mit **Gemerktes Passwort löschen** können Sie es jederzeit entfernen. Mit `--fresh` ist die dauerhafte Speicherung nicht verfügbar.

Die Systemautorisierung erfordert eine geschützte Installation im Ordner „Programme“ mit gültiger Developer ID-Signatur, speziellem Treiber und Hilfsdienst. Unter **Einstellungen → Experimentell** installieren und verwalten Sie den **Hilfsdienst für die Autorisierung**. Nach der Genehmigung in macOS wählen Sie im selben Abschnitt unter **Autorisierungsmethode** erneut **Über das System**. Beim Wechsel wird das gemerkte Passwort gelöscht.

Dieser Modus unterstützt nur externe NTFS-Partitionen mit überprüfbarer Kennung. Mit `ntfs-3g` können Sie diese zum Lesen und Schreiben aktivieren, deaktivieren oder wieder auf Lesezugriff beschränken. Nigate wechselt nicht automatisch zur Autorisierung per Passwort.

Mit **Autorisierung für diese Sitzung beibehalten** gilt die Autorisierung, bis Sie Nigate vollständig beenden oder die Verbindung zum Hilfsdienst abbricht. Sie können jederzeit auf **Autorisierung widerrufen** klicken. macOS kann auch während der Sitzung eine erneute Identitätsprüfung verlangen.

Unter **Aktionen und Sicherheit** ist **Sammelaktionen bestätigen** standardmäßig aktiviert. Nigate fragt nur nach, wenn mehrere Geräte betroffen sind. Mehrere Volumes auf demselben Gerät zählen als ein Gerät.

Wählen Sie unter **Aktionen und Sicherheit → Ruhemodus** zwischen **Ruhezustand erlauben**, **Intelligentes Wachhalten** und **Nie in den Ruhezustand**. Nigate speichert die Auswahl.

Der **Statusschutz** verhindert Änderungen am Ruhemodus in den Einstellungen sowie in der Titel- und Menüleiste. Standardmäßig gilt der Schutz bis zum Beenden von Nigate. Für eine automatische Sperre bei jedem Start aktivieren Sie darunter **Statusschutz bei jedem Start wiederherstellen**.

Wenn Sie nur diese Option deaktivieren, bleibt die aktuelle Sperre bestehen. Wenn Sie den **Statusschutz** ausschalten oder die Sperre über das Schildsymbol in der Titelleiste des Hauptfensters oder im Menüleistenfenster aufheben, wird auch die automatische Wiederherstellung deaktiviert.

Als **Methode zum Aktivieren von Volumes** ist `ntfs-3g` (Kompatibilität) mit macFUSE voreingestellt. In der aktuellen Version ist FSKit (nicht verfügbar) ausgegraut und nicht auswählbar. Nur in Versionen mit der nötigen Signaturberechtigung können Sie FSKit auswählen, sobald die Erweiterung bereit ist (Kapitel 2).

**Befehlszeilenwerkzeug: das integrierte Startprogramm `nigate`**

Wenn du Nigate aus dem Quellcode startest, zeigt `swift run nigate --help` im Projektstammverzeichnis die verfügbaren Befehle an. Ein globaler Link ist nicht nötig. `-i` und `-u` ändern systemweite Abhängigkeiten. Die Optionen `--uninstall-cli` und `--uninstall` in der Tabelle erfordern eine installierte App.

**Meldungsvorschau** (nur in SwiftPM-Debug-Builds): `swift run nigate --preview-alerts` ohne weitere Optionen zeigt Beispielmeldungen im Hauptfenster, in der Menüleiste und in der Dynamic Island.

Führen Sie die Befehle im Terminal aus. `nigate` hängt keine Volumes ein.

| Befehl | Funktion |
| --- | --- |
| `nigate` | Hauptfenster öffnen. |
| `nigate -d` oder `nigate --devices` | **NTFS-Geräte** öffnen. |
| `nigate -s` oder `nigate --settings` | **Einstellungen** öffnen. |
| `nigate -i` oder `nigate --install-deps` | Abhängigkeiten für den NTFS-Lese- und Schreibzugriff im aktuellen Terminal installieren. |
| `nigate -u` oder `nigate --uninstall-deps` | `ntfs-3g`, macFUSE und `fswatch` entfernen. Homebrew und die Xcode Command Line Tools bleiben erhalten. |
| `nigate --uninstall-cli` | Nur den symbolischen Link `/usr/local/bin/nigate` entfernen, sofern er auf diese Ausgabe verweist. App, Einstellungen und Abhängigkeiten bleiben erhalten. |
| `nigate --uninstall` | Beenden Sie Nigate zuerst vollständig über die Menüleiste. Nach Ihrer Bestätigung im Terminal verschiebt der Befehl die verknüpfte App vom Standardinstallationsort in den Papierkorb und entfernt den zugehörigen Link. |
| `nigate -h` oder `nigate --help` | Hilfe im Terminal anzeigen. |
| `nigate -v` oder `nigate --version` | Version anzeigen. |

Alle Befehle sind in Full und Lite verfügbar. Die Standardpfade sind `/Applications/Nigate.app` (Full) und `/Applications/Nigate-Lite.app` (Lite).

Ist die andere Ausgabe noch installiert, behält `nigate --uninstall` die gemeinsamen Daten und Abhängigkeiten bei. Beim Entfernen der letzten Installation werden die Nigate-Einstellungen, eigenen Hintergründe, Caches und das Anmeldeobjekt des aktuellen Benutzers gelöscht. Ob Sie auch `ntfs-3g`, macFUSE und `fswatch` entfernen möchten, werden Sie gesondert gefragt. Mit der Eingabetaste behalten Sie diese Komponenten.

Werfen Sie vor dem Entfernen von Abhängigkeiten alle FUSE-Volumes aus. Führen Sie `nigate -u` ohne `sudo` aus. `--uninstall` behält Homebrew und die separat installierten Xcode Command Line Tools bei. Um sie zu entfernen, führen Sie vor der Deinstallation der App `nigate -u` mit `--with-homebrew` für Homebrew oder `--with-clt` für die Tools aus. Beide Optionen lassen sich kombinieren: `nigate -u --with-homebrew --with-clt`. Bestätigen Sie jede Entfernung einzeln mit `y` oder drücken Sie die Eingabetaste, um die Komponente zu behalten.

**Achtung:** Beim Entfernen von Homebrew werden auch andere darüber installierte Pakete gelöscht. Das Entfernen der Xcode Command Line Tools kann Homebrew, Git und Builds beeinträchtigen. Xcode selbst bleibt erhalten.

`nigate -i` verwendet das Installationsprogramm der App und installiert bei Bedarf die Xcode Command Line Tools, Homebrew, macFUSE und `ntfs-3g`. Es versucht auch, das optionale Tool `fswatch` zu installieren. Führen Sie den Befehl ohne `sudo` aus, folgen Sie den Systemhinweisen und prüfen Sie anschließend die Abhängigkeiten erneut in Nigate.

Beim ersten Start vom Standardinstallationsort versucht Nigate, unter `/usr/local/bin/nigate` einen symbolischen Link anzulegen, sofern das Startprogramm ausführbar und der Pfad frei ist. Ein Start vom Disk-Image zählt nicht. Erfordert die Installation des Befehlszeilenwerkzeugs Administratorrechte, fragt macOS dafür gesondert nach. Nigate erhält dabei kein Passwort.

Wählen Sie unter **Einstellungen** → **Aktionen und Sicherheit** → **Befehlszeilenwerkzeug** die Option **Installieren**. Ein bereits installiertes Werkzeug können Sie dort auch deinstallieren. Wenn Sie die App im Finder verschieben, bleibt ein ungültiger Link zurück. Nach der Neuinstallation können Sie in den **Einstellungen** auch einen ungültigen Link der anderen Ausgabe reparieren. Nigate überschreibt keine anderen Befehle.

Bei einem alten Alias wählen Sie **Installieren und reparieren** oder **Alias reparieren**. Die Reparatur kommentiert den alten Alias für `nigate.shortcut` in `~/.zshrc` aus. Öffnen Sie danach das Terminal neu.

Beim Schließen des Fensters bleibt Nigate in der Menüleiste und wird nicht beendet. Über das Menüleisten-Symbol können Sie das Fenster wieder öffnen oder NTFS-Geräte verwalten. Sprache und Darstellung werden automatisch gespeichert. Der Ruhezustandsschutz lässt sich auch in der Titelleiste steuern.

**Eigene Hintergründe**: Klicken Sie in der oberen Symbolleiste auf {icon:cyber-eye} **Cyberauge** und wählen Sie in den **Hintergrundeinstellungen** die Option **Bild oder Video hinzufügen**. Pro Bild sind maximal 10 MB und pro Video maximal 200 MB zulässig. Sie können insgesamt bis zu 11 eigene Hintergründe speichern. Mitgelieferte Hintergründe zählen nicht mit. Die App importiert Bilder mit identischem Dateiinhalt nur einmal, auch wenn Sie die Datei umbenennen. Ist das Limit erreicht, entfernen Sie zuerst mit **Hintergrund löschen** einen älteren eigenen Hintergrund.

Um mehrere Hintergründe zu löschen, klicken Sie unter **Eigene Hintergründe** auf **Mehrfachauswahl**. Markieren Sie die gewünschten Bilder oder Videos oder klicken Sie auf **Alles auswählen**. Klicken Sie auf **Auswahl löschen** und bestätigen Sie den Vorgang. Nur die Kopien in der App werden gelöscht. Die Originaldateien bleiben unverändert.

### Ruhezustandsschutz und Statusschutz

Klicken Sie auf das Kaffeetassen-Symbol in der Titelleiste, um zwischen **Ruhezustand erlaubt → Nie Ruhezustand → Intelligenter Ruhezustandsschutz → Ruhezustand erlaubt** zu wechseln. Der intelligente Schutz ist die Voreinstellung. Bei aktivem Statusschutz ist diese Steuerung gesperrt.

- **Ruhezustand erlaubt**: Nigate verhindert den Ruhezustand nicht.
- **Nie Ruhezustand**: Verhindert den Ruhezustand dauerhaft, auch wenn das Laufwerk gerade nicht verwendet wird. Geeignet für lange Aufgaben.
- **Intelligenter Ruhezustandsschutz**: Überwacht nur eingehängte NTFS-Volumes. Lese- und Schreibzugriffe verhindern den Ruhezustand bis etwa 20 Sekunden nach Ende der Aktivität. Ohne eingehängte NTFS-Volumes bleibt der Mac dadurch nicht wach.

Beim Beenden der App wird der Ruhezustandsschutz beendet. Standardmäßig ist für den Statusschutz „Schieben“ ausgewählt. Ziehen Sie das Schildsymbol in der Titelleiste des Hauptfensters oder im Menüleistenfenster nach rechts, um den Ruhemodus zu sperren, oder nach links, um ihn zu entsperren. Unter „Einstellungen → Status und Hinweise“ können Sie stattdessen „3 Sekunden halten“ wählen. Der Statusschutz verhindert versehentliche Änderungen, schützt aber nicht vor Defekten oder Datenverlust.

## Kapitel 7. Fehlerbehebung

### Warum sehe ich das Volume nur im Finder?

Prüfen Sie das Format im Festplattendienstprogramm. Nur erkannte NTFS-Volumes erhalten Karten, nicht APFS oder exFAT. Klicken Sie bei NTFS auf **Aktualisieren** und klappen Sie die Gruppe auf.

### Warum ist das Volume schreibgeschützt?

macOS hängt NTFS standardmäßig schreibgeschützt ein. Sobald die gewählte Methode bereit ist, wählen Sie **Lesen & Schreiben**. Nach Windows-Schnellstart oder Ruhezustand schließen Sie das Laufwerk wieder an Windows an und fahren Windows vollständig herunter.

### Einhängen schlägt fehl oder dauert zu lange

Warten Sie laufende Übertragungen ab. Klicken Sie auf **Aktualisieren**, dann auf **Abhängigkeiten prüfen**. Prüfen Sie, ob das Volume belegt ist oder eine Bestätigung aussteht. Falls FSKit nicht verfügbar ist und macFUSE und `ntfs-3g` bereit sind, wählen Sie manuell **Einstellungen → Experimentell → Methode zum Aktivieren von Volumes → ntfs-3g (Kompatibilität)**.

### Warum kann ich FSKit nicht auswählen?

Der Signatur der aktuellen Nigate-Version fehlt die FSKit-Berechtigung. Deshalb bleibt FSKit (nicht verfügbar) auch bei aktivierter Erweiterung ausgegraut. Sie brauchen kein kostenpflichtiges Apple-Entwicklerkonto. Verwenden Sie wie gewohnt `ntfs-3g` mit macFUSE.

#### FSKit für Entwickler

Mit seinem knappen Budget kann sich der Autor den Jahresbeitrag für das Apple Developer Program derzeit nicht leisten. [Diskussion zur Codesignierung für FSKit (xntfs #8)](https://github.com/HuanchuanTech/xntfs/issues/8#issuecomment-6810632539)

Das Build-Skript nimmt die FSKit-Erweiterung standardmäßig nicht ins App-Paket auf. Um sie einzubinden, müssen Sie Mitglied im Apple Developer Program sein und die App und die Erweiterung mit Ihrer Developer ID signieren. Eine Ad-hoc-Signatur reicht nicht aus. Installieren Sie ein Provisioning-Profil für die Erweiterung, das die Berechtigung für FSKit-Module (`com.apple.developer.fskit.fsmodule`) enthält.

Exportieren Sie im Terminal die folgenden Umgebungsvariablen:

- `DEVELOPER_ID_APPLICATION`: Name Ihrer Signieridentität „Developer ID Application“
- `DEVELOPMENT_TEAM`: Team-ID Ihres Apple-Entwicklerteams
- `FSKIT_PROVISIONING_PROFILE_SPECIFIER`: Name des installierten Profils für die Erweiterung

Führen Sie im Stammverzeichnis des Repositorys folgenden Befehl aus:

```sh
FSKIT_RESTRICTED_ENTITLEMENTS=1 macos/Scripts/build.sh
```

Kopieren Sie die erstellte `Nigate.app` nach `/Applications`. Prüfen Sie, ob die Erweiterung im App-Paket unter `Contents/Extensions` liegt. Ob macOS sie registriert hat, prüfen Sie mit diesem Befehl:

```sh
pluginkit -m -v -p com.apple.fskit.fsmodule | grep -i nigate
```

Eine leere Ausgabe bedeutet nicht unbedingt, dass die Erweiterung im App-Paket fehlt. Ein Eintrag bestätigt nur die Registrierung, nicht die Einsatzbereitschaft. Prüfen Sie in Nigate den Status von FSKit:

- **Erweiterung nicht erkannt**: Prüfen Sie, ob Sie macOS 15.4 oder neuer verwenden und die installierte Erweiterung korrekt signiert ist.
- **Noch nicht aktiviert**: Aktivieren Sie Nigate in den Systemeinstellungen (Kapitel 2).
- **Derzeit nicht verfügbar**: Klicken Sie erneut auf **Abhängigkeiten prüfen**. Wählen Sie FSKit erst aus, wenn der Status **Verfügbar** lautet.

### `Resource busy` oder `umount: Operation not permitted`

Schließen Sie Finder-Fenster und Apps, die das Volume verwenden. Die zweite Meldung bedeutet nicht unbedingt, dass das Passwort falsch ist. Meldet macOS ausdrücklich eine Zugriffsbeschränkung, prüfen Sie nur die benötigte Berechtigung für Wechseldatenträger. Notieren Sie bei erneutem Fehler die vollständige Meldung, statt das Aushängen wiederholt zu erzwingen.

### Warum ist das Volume nach der Reparatur schreibgeschützt?

Wählen Sie nach erfolgreicher manueller Reparatur bei Bedarf **Lesen & Schreiben**. `ntfsfix` behebt nur bestimmte Fehler. Prüfen Sie das Laufwerk gegebenenfalls unter Windows mit `chkdsk`. **Sind wichtige Daten nicht erreichbar, schreiben Sie nichts mehr auf das Laufwerk. Die Datenrettung geht vor.**

### Warum ist macFUSE laut Homebrew installiert, aber nicht verfügbar?

Der Installationseintrag von Homebrew garantiert keine vollständige macFUSE-Laufzeitumgebung. Aktualisieren oder installieren Sie eine kompatible Version aus offizieller Quelle, prüfen Sie die Freigabe der Erweiterung (Kapitel 2) und klicken Sie auf **Abhängigkeiten prüfen**.

### Wo finde ich das Gerät nach dem Aushängen?

Das Gerät bleibt angeschlossen. Aktualisieren Sie die Liste, um das Volume wieder einzuhängen. Verwenden Sie **Auswerfen**, bevor Sie das Gerät trennen.

### Beendet das Schließen des Fensters Nigate?

Nein, Nigate bleibt in der Menüleiste aktiv. Warten Sie alle Datenträgervorgänge ab und wählen Sie dort **Beenden**.

### Warum startet `nigate` noch den alten Kurzbefehl?

Ein alter Alias kann Vorrang haben. Prüfen Sie das **Befehlszeilenwerkzeug** (Kapitel 6), reparieren Sie den Alias und öffnen Sie das Terminal neu.

Weitere Hilfe finden Sie im [Fehlerbehebungszentrum](https://github.com/hoochanlon/Free-NTFS-for-Mac/issues). Geben Sie bei einer Meldung macOS-Version, Gerätedetails, ausgeführte Aktion und die vollständige Fehlermeldung an. Veröffentlichen Sie keine Kennwörter oder privaten Dateiinhalte.

## Spezial: Cyberpunk 2027

> [!ADVISORY]
> Inhaltshinweis
>
> ![16+](cyberpunk2027/ratings/rating-16-plus.svg)
> ![Gewalt](cyberpunk2027/ratings/rating-violence.svg)
> ![Blut](cyberpunk2027/ratings/rating-blood.svg)
> ![Sexuelle Anspielungen](cyberpunk2027/ratings/rating-sexual-themes.svg)
> ![Vulgäre Sprache](cyberpunk2027/ratings/rating-bad-language.svg)
> ![Psychische Krisen](cyberpunk2027/ratings/rating-distress.svg)
> ![Substanzmissbrauch](cyberpunk2027/ratings/rating-substances.svg)
> ![Schnelle Lichtblitze](cyberpunk2027/ratings/rating-flashing-lights.svg)
>
> Dieses Kapitel enthält blutige Gewaltszenen, Schilderungen von Todesfällen, sexuelle Anspielungen und vulgäre Sprache. Es geht auch um psychische Zusammenbrüche und den Missbrauch von Suchtmitteln. Zudem gibt es Andeutungen von Suizid. Diese Inhalte können belastend sein.
>
> Warnung bei Lichtempfindlichkeit
> In einigen Szenen folgen Lichtblitze schnell aufeinander. Wenn Sie empfindlich auf Lichtreize reagieren, sehen Sie sich diese Szenen bitte nur mit Vorsicht an.
>
> Empfohlen ab 16 Jahren.

### Prolog: Willkommen in der Stadt der Träume

#### Radio Night City (ニガテ) <!-- toc: Radio Night City -->

> [!RADIO]
> „Guten Morgen, Night City!
>
> Die Ergebnisse der gestrigen Ziehung im ›Tod durch Überarbeitung‹-Lotto sind da. Wir haben sage und schreibe dreißig Gewinner! Dank der mörderischen ›Pünktlichkeitsgarantie‹ hat’s allein an den Kreuzungen zehn Lieferfahrer erwischt. Und trotzdem gab’s noch Kunden, die eine schlechte Bewertung dagelassen haben. Da wird euch wohl allen der Lohn gekürzt. Das lässt der Kundendienst der Lieferplattform doch nicht auf sich sitzen.
>
> An einem unserer Elitegymnasien gab’s mal wieder einen Fall von ›freiem Fall‹. Vor dem Schulgebäude flattert das Absperrband der Polizei. Na, welche kleine Prüfungsmaschine hat das denn diesmal angestellt? Derweil kämpfen die Ärzte in der Notaufnahme gleich um die Ecke immer noch um das Leben der Lohnsklaven, die unter Überstunden und Leistungsvorgaben zusammengebrochen sind.
>
> Und die Dörfer, die die Stadt geschluckt hat? Tja, da ist alles beim Alten.
>
> Hier ist euer alter Kumpel, Stadtstreicher, Schrottsammler in der U-Bahn, Gesetzloser und Edgerunner – Max Mustermann. Starten wir gemeinsam in einen neuen Tag in der Stadt der Träume!“
<figcaption>Signalquelle: [{icon:bilibili} 小资历频道 · Bilibili ↗](https://www.bilibili.com/video/BV1JkCez9EVN/)<br>Der Radiotext stammt aus dem Originalvideo. Nur die Vorstellung des Moderators wurde angepasst.</figcaption>
<figcaption>Zum Weiterschauen: [{icon:youtube-1} Wo ist das Ufer? · YouTube ↗](https://www.youtube.com/watch?v=AT5wV8r65mk)</figcaption>

#### SAMURAI: Die Hannya-Maske und die Wut der Straße <!-- toc: SAMURAI -->

<!-- flashback-carousel -->
<img src="cyberpunk2027/figures/samurai/emblem.jpg" alt="Eine Dämonenmaske brüllt in den Flammen: Night Citys ewig brennendes Rocktotem" />
<img src="cyberpunk2027/figures/samurai/cigarette.jpg" alt="Die Seele des Rock im Schatten: Eine Zigarette glüht auf. Still wartet das Mikro auf den Schrei, der gleich losbricht." />
<img src="cyberpunk2027/figures/samurai/stage.jpg" alt="Ein Sprung über der Bühne: Zwischen Scheinwerfern und Menschenmeer entfacht eine Silhouette die ganze Wildheit von Night City." />
<img src="cyberpunk2027/figures/samurai/embrace.jpg" alt="Eine Umarmung im Neonlicht: Zärtlichkeit in kühlen Farben, flüchtig und doch echt in dieser grausamen Stadt." />
<img src="cyberpunk2027/figures/samurai/hands.jpg" alt="Verschlungene Hände: Finger schließen sich fest um die Handgelenke. Türkisblau, Rosa und Violett verschmelzen. Mit leisem Stöhnen und raschem Atem wächst das Verlangen." />
<figcaption>1: SAMURAI-Logo aus Cyberpunk 2077 · 2–5: Cyberpunk: Night City Stories</figcaption>

**Das Zeichen des Widerstands der Rockerboys.** SAMURAI war die Chromerock-Band von Johnny Silverhand. Ihre Waffe war die Musik. Damit stellten sie sich Megakonzernen wie Arasaka und Militech entgegen, die Menschen ausbeuteten und ihnen ihre Menschlichkeit nahmen. Die Maske stand einst für das, was die Konzerne am meisten fürchteten: dass sich die ganz unten gegen das System auflehnen.

**Fleisch und Metall, halb Dämon, halb Chrom.** Um Cyberware einzusetzen, schneidet man Körper auf und baut sie um, bis Mensch und Maschine kaum noch zu unterscheiden sind. Für die einfachen Leute in Night City ist das Alltag. Nicht einmal der eigene Körper gehört einem noch ganz.

**Die Ironie der Rebellion als Ware.** Jahrzehnte nach der Auflösung der Band prangt das einst so radikale Logo auf Jacken und Fanartikeln, die millionenfach vom Band laufen. Ein klassisches Motiv des Cyberpunk: Der Kapitalismus schluckt selbst den Geist der Rebellion und verkauft ihn uns zurück.

**Aus dem Zeichen des Widerstands wird ein Markenetikett.** Doch der Geist derer, die am Rand leben, gehört weder den Eliten noch den Konzernen. Er gehört der Straße, den Schrottsammlern und den Edgerunnern, die außerhalb des Gesetzes leben. Sie lassen sich von keinem Konzern zähmen. Lieber sind sie Dämonen als gehorsame Samurai.

#### Datenfragmente in der Blackwall

In der schönen neuen Welt von 1984 bewachen wir die Farm der Tiere. Doch als Neuromancer müssen wir uns fragen: Träumen Androiden von elektrischen Schafen?[^blackwall-books]

[^blackwall-books]: 1984 George Orwell

    Farm der Tiere George Orwell

    Schöne neue Welt Aldous Huxley

    Wir Jewgeni Samjatin

    Neuromancer William Gibson

    Träumen Androiden von elektrischen Schafen? Philip K. Dick

> [!BLACKWALL]
> Eine Cyberpunk-Welt ohne Unterdrückung gibt’s nicht. Im Punk geht’s doch gerade darum, sich aufzulehnen. Und Shenzhen vergleicht sich selbst mit Night City aus 2077? Das passt ja verdammt gut.
>
> Ich wette, wer auf den Vergleich gekommen ist, wollte bloß irgendwas nehmen, was bei den Kids ankommt. Keinen Schimmer, wofür Night City eigentlich steht. Für Ausbeutung. Dafür, dass man die Leute bis auf den letzten Tropfen ausquetscht. Die da oben schwimmen im Geld, die da unten kommen kaum über die Runden.
>
> Zum Vergleich: Die „echten“ Shenzhener schauen auf alle herab, die jenseits der alten Grenze der Sonderwirtschaftszone leben. Sie gehen auf Eliteschulen, ihre Kinder studieren fast alle im Ausland. Und die Leute von ganz unten, die sich von Night City den Traum von den mit Gold gepflasterten Straßen haben verkaufen lassen und deshalb hergekommen sind?
>
> Die meisten landen bei einer Straßengang oder verkaufen irgendwas am Straßenrand. Die Besten kriegen vielleicht einen Bürojob bei einem Konzern. Da führt er also hin, der Traum von den goldenen Straßen: zur Gang, an den Verkaufsstand, bestenfalls an einen Schreibtisch im Konzern. Du gibst alles, schuftest dir den Körper kaputt (Zeit für Cyberware) und steckst dein ganzes Leben rein. Dann kannst du dir hier mit etwas Glück gerade so eine winzige Bude kaufen.
>
> Die da oben scheren sich einen Dreck um die da unten. Also ist ihnen auch egal, was ihr spielt und worauf ihr steht. Die wollen gar nicht wissen, was es mit diesem verdammten 2077 auf sich hat, das ihr so toll findet. Aber sie müssen sich volksnah geben, so tun, als wären sie wie ihr. Also greifen sie sich irgendwas raus, mit dem sie sich keine zehn Minuten beschäftigt haben.
>
> Und ausgerechnet 2077 trifft’s auf den Punkt. Sie brauchten was, womit sie die da unten für dumm verkaufen konnten, und haben das Erstbeste genommen. Dass es so gut passen würde, hätten sie nie gedacht. So gut, dass es ihnen die Maske vom Gesicht reißt.
<figcaption>Aus der Antwort von [@xiao-meng-yao-8 ↗](https://www.zhihu.com/people/xiao-meng-yao-8) auf [diese Frage bei {icon:zhihu} Zhihu ↗](https://www.zhihu.com/question/1987904024989685624).<br>Die Blackwall hat den Originalbeitrag gelöscht. Der obige Text ließ sich aus den verbliebenen Bruchstücken rekonstruieren.</figcaption>

#### David und Lucy im echten Leben

In Night City hat David ein Sandevistan. Im echten Leben hat er nur ein E-Bike und einen Countdown, der ihm bei jeder Lieferung im Nacken sitzt.

In Night City träumt Lucy davon, dieser Stadt zu entkommen. Im echten Leben hofft sie vielleicht nur, dass ihre Schicht heute etwas früher endet und ihre schmerzenden Beine und Füße den Heimweg zu ihrem gemieteten Zimmer noch schaffen.

Mögen David und Lucy es in dieser Welt gemeinsam bis zum Mond schaffen.

<!-- image-row -->
![Ein Kurier mit gelbem Helm und eine Frau mit Schürze sitzen zusammen am Straßenrand](cyberpunk2027/figures/street-reality/rider-and-girl.jpg)
![Animierte Nahaufnahme eines Kuriers in einer gelb-schwarzen Jacke](cyberpunk2027/figures/street-reality/rider-closeup.gif)
![Zwei Menschen sitzen eng beieinander am Fluss, gegenüber leuchten die Lichter der Stadt](cyberpunk2027/figures/street-reality/riverside.jpg)
<figcaption>Links: Herr Immer zu spät und Frau Nur noch fünf Minuten.<br>Mitte: Der Rekordhalter unter den Essenskurieren im Cosplay als David Martinez.<br>Rechts: Ein freier Essenskurier und eine Angestellte eines Bubble-Tea-Ladens schmiegen sich aneinander und schauen zum Oriental Pearl Tower, der in der Ferne im nächtlichen Shanghai leuchtet.</figcaption>

> [!CHAT-LEFT] David: Lucy, sobald ich diese Bestellung ausgeliefert habe, besorg ich uns eine Wohnung in Country Garden.
> [!CHAT-RIGHT] Lucy: David, schalt erst mal die automatische Auftragsannahme aus.
> [!CHAT-SYSTEM] System: Sie haben eine neue Essensbestellung. Bitte bearbeiten Sie sie umgehend.

<!-- image-grid -->
![Lieferfahrer in Gelb und roter Sportwagen am Zebrastreifen](cyberpunk2027/figures/street-reality/sports-car.jpg)
![Ein Kurier liegt im Schnee rücklings auf seinem Elektroroller](cyberpunk2027/figures/street-reality/snow.jpg)
![Zutrittsverbot an der Glastür und Gewerkschaftsspruch dahinter](cyberpunk2027/figures/street-reality/notice.jpg)
![Vier Gegenüberstellungen, darunter militärische Cyberware und ein getunter Elektroroller](cyberpunk2027/figures/street-reality/comparison.jpg)
<figcaption>Oben links: Hinter einem Essenskurier und einem Sportwagen steht auf einem Plakat: „Unser Ziel ist es, den Wunsch der Menschen nach einem besseren Leben zu erfüllen.“<br>Oben Mitte: Im Schnee ist ein Essenskurier vor Erschöpfung zusammengebrochen und liegt auf dem Rücken auf seinem Elektroroller.<br>Oben rechts: Ein Gewerkschaftsslogan, der Wärme verspricht, neben einem Zutrittsverbot für Lieferboten (Foto aus dem Netz, im Original bereits teilweise verpixelt).<br>Unten: Vier Parallelen zwischen Night City aus Cyberpunk 2077 und dem Alltag auf den Straßen von heute.</figcaption>

#### Die Legenden von Night City im echten Leben

Zieh im Laden um die Ecke die Kühlschranktür auf. Hinter der Glasscheibe leuchtet keine Neonreklame. Da stehen bloß ein paar Getränke für ein paar Yuan das Stück. Im Netz hat man ihnen Namen gegeben und so sind sie zu „Legenden“ im echten Leben geworden.

Der Eistee von Master Kong ist Zitronenzuckerwasser in einer großen Flasche mit gelb-blauem Etikett. Monster in der schwarz-grünen Dose ist ein Energydrink zum Wachwerden. Eine Sprite und dazu ein Qiaolezi-Eis am Stiel, das gehört für viele zum Sommer. Und die Flasche Evergrande Spring in der Ecke ist bloß Mineralwasser, das keiner kauft. In den Memes, die durchs chinesische Netz gehen, haben sie alle noch eine zweite Identität. Menschen, zu denen man früher aus weiter Ferne aufblickte, stehen jetzt in Plastikflaschen und Dosen nebeneinander im selben Kühlschrank.

Das ist mehr als ein Gag. Mit Erving Goffmans Theatermodell lässt sich das Zusammenspiel von Prominenz, Kapital und Erfolgsgeschichten als Inszenierung auf der Vorderbühne verstehen. Man baut jemanden zum bewundernswerten Vorbild auf. Medien, Fans und Markt sorgen gemeinsam dafür, dass der Heiligenschein nicht verblasst. Die Getränkememes verlegen die Aufführung dorthin, wo man seinen täglichen Einkauf erledigt. Aus der „Legende“, die man bisher nur aus der Ferne bestaunen konnte, wird eine Ware, über die man Witze reißen, die man kaufen und wegwerfen kann.

Der Heiligenschein ist aber auch eine Form symbolischer Macht. Was Pierre Bourdieu kulturelles und symbolisches Kapital nennt, verleiht Bildungsabschlüssen, Ruhm, Reichtum und Erfolgsgeschichten zusätzliche Legitimität. Wer erst einmal als „Mentor“, „reichster Mann des Landes“ oder „Legende“ gilt, dessen Wort hat Gewicht, selbst wenn eigene Interessen und ein begrenzter Erfahrungshorizont daraus sprechen. Die Memes rechnen dieses symbolische Kapital wieder in den Preis eines Getränks um: ein paar Yuan. Für einen Moment sind die Menschen, denen man kaum zu widersprechen wagte, nicht mehr unantastbar.

Michel Foucault erinnert uns daran, dass Macht nicht nur durch Zwang wirkt. Sie wirkt auch über Diskurse, Wissen und die Maßstäbe, an denen wir einander messen. „Das richtige Studienfach ist wichtiger als Fleiß.“ „Wer schon um vier Uhr morgens schuftet, wird es zu etwas bringen.“ „So sollten ganz normale Leute ihr Leben planen.“ Solche Sätze lassen eine ganz bestimmte Vorstellung von Erfolg wie eine objektive Wahrheit erscheinen. Selbst die Ängste, Entscheidungen und Selbstzweifel junger Menschen geraten damit in einen Diskurs, der es erlaubt, sie zu beurteilen und zu disziplinieren. Die Getränkememes eröffnen eine andere Lesart: Erzähl du ruhig weiter von deinem Erfolgsrezept. Ich stelle es in den Kühlschrank und verpasse ihm aus Spaß einen neuen Namen.

Das hat auch mit der Zeit zu tun. Im Aufschwung schienen sich Fleiß, der Kauf einer Wohnung, die Wahl des Studienfachs und der ganze Einsatz auszuzahlen. Da blickte man gern zu denen auf, die es geschafft hatten. Nun platzt die kreditfinanzierte Immobilienblase, Abschlüsse verlieren an Wert, ganze Branchen schrumpfen und KI übernimmt auch noch die Jobs für Berufseinsteiger. Die alten Mythen verlieren an Überzeugungskraft. Wer junge Leute immer noch mit den Erfolgsrezepten von gestern auf Linie bringen will, bekommt eine spöttische Antwort, die fast nichts kostet: einen Witz über ein Getränk.

Doch ein Getränk bleibt ein Getränk. Eistee wird nicht zur Legende und in einer Dose Monster steckt keine Zauberkraft. Die Menschen in den Flaschen haben etwas geleistet und sind zugleich umstritten. Ihre Zeit hat ihnen Chancen eröffnet. Sie haben aber auch Grenzen, über die sie nicht hinwegkommen.

Im echten Leben gibt es kein Night City und keine wahrhaft legendären Drinks. Aber für das Kapital, das Begehren, die Disziplinierung und die Ohnmacht der einfachen Leute unter dem Neonlicht finden sich hier sehr reale Entsprechungen. Die Getränke sind bloß Symbole. Die gesellschaftlichen Strukturen, die sich darin spiegeln, sind es nicht. In einer Zeit, in der längst nicht jede Stimme gleich viel zählt und ein alter Mythos nach dem anderen zerbricht, streifen ganz normale Menschen ihren Idolen mit einem Witz den Heiligenschein ab. Und auf einmal sehen sie wieder, was dieser Altar eigentlich ist: ein Verkaufsregal, das Kapital, Medien und Gläubige gemeinsam aufgebaut haben.[^night-city-legends]

[^night-city-legends]: Einige Beobachtungen in diesem Text gehen auf Anregungen aus [{icon:bilibili} diesem Video auf Bilibili ↗](https://www.bilibili.com/video/BV1cqkzzzECp) zurück.

#### Initiationsriten im echten Leben

> [!BLACKWALL]
> **Du machst dich mit dem Recht vertraut, um von deinen Rechten Gebrauch zu machen.**
>
> Wer in die Gesellschaft hineinwächst, muss irgendwann den Schritt von „Ich weiß, welche Rechte ich habe“ zu „Ich weiß, wie ich meine Interessen durchsetze“ schaffen. Du lernst die Gesetze nicht kennen, um sie zu befolgen, sondern um sie zu nutzen. Wenn du bloß ein braver Untertan sein willst, also ein ehrlicher, pflichtbewusster, blind ergebener Mensch mit einem guten Herzen, dann lies einfach die Schulbücher für das Fach „Denken und Moral“ aus der Grundschule und den ersten Jahren der weiterführenden Schule. Wozu solltest du dir dann noch die Mühe machen, dich eigens mit den Gesetzen zu befassen?
>
> Weil du erst nach und nach dahinterkommst, nach welchen Regeln diese Gesellschaft wirklich funktioniert, wenn du selbst mitmischst, deine eigenen Interessen verteidigst und dabei auch an die Interessen anderer rührst. Vor allem dann, wenn du schon mal jemand anderem geschadet hast, ohne dafür auch nur den geringsten Preis zu zahlen.
<figcaption>Dieser Abschnitt fasst die Gedanken aus der [{icon:zhihu} Originalantwort auf Zhihu ↗](https://www.zhihu.com/question/1976105118073127398/answer/2119388786123658371) in eigenen Worten zusammen. Er ist kein wörtliches Zitat.</figcaption>

„Die Polizei einschalten, seine Rechte einfordern, vor Gericht ziehen“ – das sind, so heißt es, die drei großen Initiationsriten unserer Gesellschaft. Das trifft es, sagt aber noch nicht alles.

Es trifft es, weil das tatsächlich drei Wege sind, auf denen ganz normale Menschen direkt mit dem System aneinandergeraten. Jeder davon hinterlässt Spuren – nicht am Körper, sondern im Kopf. Wer das schon mal durchgemacht hat, sieht die Dinge anders als jemand, der das nicht kennt. Wer es nicht kennt, glaubt an die Regeln. Wer es kennt, weiß, dass hinter den Regeln Menschen stehen und hinter den Menschen Interessen.

Was dabei zu kurz kommt: Der Spruch beschreibt das Ergebnis, erklärt aber nicht, warum diese drei Erfahrungen einen verändern.

Wenn du die Polizei einschaltest, merkst du zum ersten Mal, dass „Bei Problemen hilft die Polizei“ ein Slogan ist und kein Versprechen. Was die Polizei tun kann, was sie tun will und was sie tun darf, sind drei verschiedene Dinge. Ob sie sich deines Falls annimmt, hängt mal von den Beweisen ab, mal davon, wie du die Sache schilderst, und mal davon, an welchem Schalter du landest und wer dahinter sitzt. Du lernst, aus dem vagen „Geh zur Polizei“ konkrete Schritte abzuleiten und einzuschätzen, was du dir von jedem einzelnen versprechen kannst. **Das ist die erste Lektion: Aus einem Slogan werden konkrete Schritte.**

Wenn du deine Rechte einforderst, spürst du zum ersten Mal so richtig, wie klein du als Einzelner gegenüber einem ganzen Apparat bist. Die Gegenseite hat Zeit, hat die nötigen Mittel und hat beim Verfahren Heimvorteil. Du hast nur deine Wut im Bauch und eine Forderung. Viele haben am Ende nicht gewonnen. Aber sie haben gelernt, die Sprache des Regelwerks zu sprechen und im System selbst die Stelle zu finden, an der sie den Hebel ansetzen können. Das heißt nicht, dass du klein beigibst. Du fängst an, deine Rechte als Werkzeug zu benutzen, statt sie wie ein Glaubensheiligtum zu verehren. **Das ist die zweite Lektion: Aus einem Ideal wird ein Trumpf, den du ausspielen kannst.**

Wenn du vor Gericht ziehst, begreifst du zum ersten Mal, dass Gerechtigkeit ihren Preis hat. Zeit, Geld, Kraft, manchmal brauchst du auch Beziehungen und Glück. Vor Gericht kommt es nicht darauf an, wer die besseren Argumente hat, sondern darauf, wer was beweisen kann. Auch wenn du gewinnst, siehst du nicht unbedingt Geld. Nicht jedes Urteil lässt sich vollstrecken. Gleichzeitig merkst du aber: Mit diesem System lässt sich arbeiten. Es hat Schlupflöcher, es gibt aber auch Hebel, die du ansetzen kannst. Je nachdem, ob du weißt, wie du das System für dich nutzen kannst oder nicht, können zwischen den Ergebnissen Welten liegen. **Das ist die dritte Lektion: Aus etwas Heiligem wird ein Werkzeug.**

Zusammen bringen dich diese drei Lektionen von „Das System wird mich schon schützen“ zu „Ich muss selbst lernen, das System zu steuern“. Das macht dich nicht zynisch. Es macht dich pragmatisch.

Eins aber bringen dir diese drei Initiationsriten nicht bei: Wie schaffst du es, dass andere überhaupt mitbekommen, was dir widerfahren ist, noch bevor du eines dieser drei Verfahren in Gang setzt?

Bevor du die Polizei einschaltest, weißt nur du von deinem Fall. Bevor du deine Rechte einforderst, trägst du das Unrecht, das dir widerfahren ist, ganz allein. Bevor du Klage erhebst, muss die Gegenseite dir nicht mal antworten. Oft kommt eine Sache nicht deshalb ins Rollen, weil jemand das ganze Verfahren durchlaufen hat, sondern weil jemand den Mund aufgemacht hat, noch bevor das Verfahren überhaupt losging.

Öffentlicher Druck (Missstände melden, Beschwerde einlegen, sich an die Öffentlichkeit wenden) ist kein Allheilmittel. Aber neben diesen drei Initiationsriten ist er die eine Karte, die ganz normale Leute noch auf der Hand haben.[^rites-of-passage]

[^rites-of-passage]: Dieser Abschnitt beruht auf einer der besten Antworten, die unter der [{icon:zhihu} ursprünglichen Frage auf Zhihu ↗](https://www.zhihu.com/question/1976105118073127398) erst nach dem Aufklappen zu sehen sind.

    Öffentlicher Druck bewegt Behörden am ehesten zum Handeln, wenn es Belege gibt, die Verantwortlichen feststehen, die Folgen schwer wiegen, höhere Stellen Bescheid wissen und weiteres Abwarten teurer wäre als Handeln. Wie groß der Druck ist, spielt eine Rolle. Oft kommt es aber mehr darauf an, ob die Behörde die Beschwerde offiziell erfasst und man die Bearbeitung nachverfolgen kann.

    Zum Weiterlesen auf Wikipedia:
    [{icon:wikipedia} Der Freispruch von Huugjilt nach seiner Hinrichtung (Englisch) ↗](https://en.wikipedia.org/wiki/Huugjilt)
    Wang Ciniu kämpfte um Gerechtigkeit für ihren Sohn. [{icon:wikipedia} Hintergrund zum Petitionswesen in China ↗](https://de.wikipedia.org/wiki/Petitionswesen_in_der_Volksrepublik_China)
    [{icon:wikipedia} Wie Sun Xiaoguos Todesstrafe in eine Haftstrafe umgewandelt wurde (Englisch) ↗](https://en.wikipedia.org/wiki/Sun_Xiaoguo)
    Li Tuchun war 15 Monate in Haft. [{icon:wikipedia} Chronikeintrag zum Fall (Chinesisch) ↗](https://zh.wikipedia.org/wiki/2012年3月中國大陸#3月29日)

#### Die Grabschrift der Edlen

Was Tan Qindong, Huijian und Li Wenliang widerfahren ist, zeigt, wie sich die Tragödie des Einzelnen mit der Tragödie einer ganzen Epoche überlagert. Immer wieder bewahrheiten sich hier die Worte von Bei Dao: „Niedertracht ist der Passierschein der Niederträchtigen, Edelsinn ist die Grabschrift der Edlen.“ Wer die Wahrheit sagt, vor Risiken warnt oder dunkle Machenschaften aufdeckt, zahlt dafür oft mit seiner Gesundheit, seiner Freiheit oder sogar mit dem Leben. Wer dagegen dafür sorgt oder es duldet, dass andere zu Schaden kommen, hat unter allen möglichen Vorwänden oft weiterhin freie Bahn.

Hinter diesen drei Fällen werden gleich mehrere strukturelle Probleme sichtbar:

1. **Der Preis dafür, die Wahrheit zu sagen, ist viel zu hoch und steht in keinem Verhältnis zur Tat**
    Im Grunde haben die drei nichts anderes getan, als vor Risiken zu warnen oder Gefahren aufzudecken: Ein Arzt äußerte fachliche Bedenken gegen ein Medikament, ein anderer warnte frühzeitig vor einer ansteckenden Krankheit, ein Bürger deckte grenzüberschreitenden Telefon- und Internetbetrug auf. Die Folgen: eine Festnahme durch Polizisten aus einer anderen Provinz, eine polizeiliche Verwarnung, ein Auftragsmord. Das Risiko trug der Einzelne allein, obwohl die Institutionen es hätten mittragen müssen. Wenn schon der bloße Hinweis auf einen Missstand jemanden die berufliche Zukunft, die Gesundheit oder das Leben kosten kann, wird jeder, der vernünftig abwägt, schweigen. Damit verliert die Gesellschaft unmittelbar an Fähigkeit, Gefahren frühzeitig zu erkennen und vor ihnen zu warnen.
2. **Die Grenzen zwischen staatlicher Macht und geschäftlichen oder kriminellen Interessen verschwimmen**
    Im Fall von Tan Qindong fuhr die Polizei kurz nach der Anzeige eines Unternehmens in eine andere Provinz, um ihn festzunehmen. Im Fall von Li Wenliang war es anfangs wichtiger, den Informationsfluss zu kontrollieren, als die Seuchenlage einzuschätzen. Im Fall von Huijian konnte eine kriminelle Organisation vom Ausland aus mühelos eine Entführung und einen Mord im Inland organisieren, während die Vorkehrungen zum Schutz der Bürger der Entwicklung deutlich hinterherhinkten. Das Recht sollte den Schwächeren als Werkzeug dienen, um sich zu schützen. In diesen Fällen diente es aber dazu, „den guten Ruf zu wahren“ oder den Schein der Stabilität aufrechtzuerhalten. Das eigentliche öffentliche Interesse rückte in den Hintergrund.
3. **Was einmal angerichtet ist, lässt sich im Nachhinein nie ganz wiedergutmachen**
    Die Verwarnung gegen Li Wenliang wurde schließlich aufgehoben, ein Teil der Mörder von Huijian zur Rechenschaft gezogen und Tan Qindong letztlich nicht verurteilt. Doch die Korrekturen kamen zu spät. Die Betroffenen waren da schon tot oder körperlich und seelisch am Ende. Den Toten bedeutet verspätete Gerechtigkeit nichts mehr. Und wer sich künftig an anderen vergreifen könnte, lässt sich davon kaum abschrecken. Denn den vollen Preis hat der Einzelne längst bezahlt.
4. **Wie Menschen zum Schweigen gebracht werden und öffentliches Vertrauen schwindet**
    Wer mit ansehen muss, wie „der, der für alle das Brennholz herbeiträgt, im Schneesturm erfriert“, wird sich beim nächsten Mal, wenn ihm etwas Ähnliches auffällt, unwillkürlich fragen: Ist es das wert, den Mund aufzumachen? Wenn immer mehr Menschen schweigen, erwächst daraus ein Risiko für das ganze System. Ob es um Arzneimittelsicherheit, die öffentliche Gesundheit oder grenzüberschreitende Kriminalität geht – überall kann es dadurch zu spät sein, bis jemand reagiert. Und jedes Mal schwindet ein Stück Vertrauen darin, dass die Institutionen diejenigen schützen können, die die Wahrheit sagen.

Diese Tragödien sind keine Einzelfälle. Sie alle verweisen auf ein tiefer liegendes Problem: Wenn in einer Gesellschaft von den Edlen nur eine Grabschrift bleibt, während die Niederträchtigen überall freie Bahn haben, dann erfüllen ihre Institutionen eine ihrer grundlegendsten Aufgaben nicht: gute Absichten zu schützen und böse zu ahnden. Der Mut Einzelner kann das Sicherheitsnetz nicht ersetzen, für das die Institutionen sorgen müssen. Echter Fortschritt zeigt sich nicht darin, dass man Menschen im Nachhinein zu Helden erklärt. Er zeigt sich darin, dass ganz normale Leute den Mut haben können, „Hier stimmt was nicht“ zu sagen, ohne dafür mit dem Leben oder mit ihrer gesamten Zukunft bezahlen zu müssen.

Bei Dao schrieb sein Gedicht in einer ganz bestimmten Zeit. Dass es heute noch so oft zitiert wird, sagt schon genug darüber, wie hartnäckig sich das Problem hält. Wir erinnern uns an diese Menschen nicht bloß, um ihnen nachzutrauern. Wir erinnern uns an sie, weil in einer gesunden Gesellschaft Edelsinn ein Passierschein sein sollte, keine Grabschrift.

Doch im echten Leben geht es genau andersherum aus …
<figcaption>Zum Weiterlesen: [{icon:zhihu} Diskussion zum Thema auf Zhihu ↗](https://www.zhihu.com/question/2121252376862651986)</figcaption>

### Lebensweg: Wähle 2027 deine ganz eigene Identität <!-- toc: Wähle deinen Lebensweg -->

#### Edgerunner

Du bist neu im Job als Essenskurier. Angefangen hast du damit nur, weil du früher so gern mit dem Roller ziellos durch die Gegend gefahren bist. Du liebst es, wenn dir der Wind sanft ums Gesicht streicht, und du liebst das Tempo, das du mit deinem Elektroroller draufhast. Besondere Erfolge hattest du keine vorzuweisen, also hast du kurzerhand dein Hobby zum Beruf gemacht.

Kaum bist du in der Lieferstation angekommen, teilt der Stationsleiter einen Fahrer ein, der dich einarbeiten soll. Ausgerechnet den König der Kuriere in diesem Viertel. Als du ihn nach seinem Namen fragst, sagt er: „Sag einfach ›Großer‹ zu mir, Kleiner.“ Der Große geht auf die vierzig zu. Er kennt jede Strecke und hat eine unglaubliche Ausdauer. So ist er tagein, tagaus in den Straßen und Gassen des Viertels unterwegs. Er verrät dir, welche Familien oft Essen bestellen und wo die Wachleute umgänglich sind und dir keinen Ärger machen. Anders als die anderen macht er aus seinen Tricks kein Geheimnis. Er bringt dir alles bei, was ihn zum König der Kuriere gemacht hat.

Mit der Zeit lernt ihr euch auf euren Touren immer besser kennen. Du erfährst, dass seine Firma ihn mitten im Leben rausgeworfen hat und er nur deshalb Essen ausfährt, weil ihm nichts anderes übrig blieb. Zu Hause hat er eine Frau, die ihn liebt, und eine süße kleine Tochter. Er sieht dich an, so jung, wie du noch bist, und klopft dir auf die Schulter: „Wenn ich ein bisschen mehr Geld beiseitegelegt hab, mach ich einen Laden auf. Oder ich versuch, Stationsleiter zu werden. Dann bist du hier im Viertel der König der Kuriere. Ganz ehrlich, Kleiner, ich glaub, du hast Talent.“

Du bist tatsächlich der geborene Essenskurier. Du hast schon jede Menge Fahrpraxis und bist jung und ausdauernd. Was die Zahl der Lieferungen angeht, bleibst du dem Großen dicht auf den Fersen. Jahr für Jahr hältst du dich auf Platz zwei. Du schreibst ihm: „Ich werd ganz bestimmt als König der Kuriere zur Legende.“ Der Große antwortet mit einem Smiley, der in der Nase bohrt: „Alles klar, Kleiner. Auf den Tag warte ich.“

Dass dieser Tag so schnell kommen würde, hättest du aber nicht gedacht. Ganz in der Nähe der Adresse, an die du gerade Essen lieferst, ist der Große bei Rot über eine Ampel gefahren und verunglückt.

Du siehst den Großen schwer verletzt auf dem Boden liegen. „Großer, ich hab über die 120 einen Krankenwagen gerufen. Halt durch!“ Da schlägt dein Handy plötzlich laut Alarm. Die Lieferplattform drängt dich, das Essen endlich auszuliefern. Der Große liegt in einer Blutlache. Langsam öffnet er die Augen und sieht dich an. „Na los, Kleiner. Bist du nicht der Schnellste auf dem Elektroroller? Jetzt kannst du losziehen und König der Kuriere werden. Das ist das Schicksal jedes Kurierkönigs … Wenn du dich nicht beeilst, kommt das Essen zu spät beim Kunden an. Kümmer dich nicht um mich, du kleiner Mistkerl … Lauf los.“

„Lauf los.“

#### Konzernsklave

Du warst schon immer der Beste. Schon in der Grundschule wusstest du: Der Mensch kommt auf die Welt, um sich mit anderen zu messen. Du hast Aufgabe um Aufgabe gelöst, immer weiter gelernt, immer weiter mit anderen gewetteifert. Du hast die Hoffnungen deiner Familie nicht enttäuscht – sie hat für dein Essen, deine Kleidung und deine Ausbildung bezahlt, und du hast die Aufnahmeprüfung für eine ganz ordentliche Schule geschafft. Aber es kam anders, als du es dir erhofft hattest. Mit Prüfungen lässt sich das Schicksal nicht ändern. Du dachtest, wenn du erst mal an der Uni wärst, würde alles gut. Du dachtest, wenn du erst mal einen Job hättest, würde alles gut. Du dachtest, wenn du erst mal das Praktikum hinter dir hättest, würde alles gut.

Nein!!! Von wegen! Gar nichts ist gut geworden. Sieh dich doch an. Da steckst du in einem Anzug, der dir nicht passt, und machst einen auf feinen Herrn. Wann ist dieser Anzug zur Fessel geworden, die dich gefangen hält? Ein Mensch warst du mal. Jetzt bist du ein Werkzeug des Konzerns. Oder vielleicht auch nur Verschleißmaterial. Von hinten hetzt dich die KI, unaufhaltsam wie eine Flut, wild wie ein Raubtier. Vor dir steht ein Chef nach dem anderen und presst dich aus. Erst widert es dich an, dann wehrst du dich dagegen, schließlich findest du es richtig. Du siehst, wie sich unablässig neue Leute mit ihrem Lebenslauf bei diesem Konzern bewerben, und du weißt: Sie alle werden einmal an deiner Stelle stehen. Sie alle werden zu dir. Der Konzern macht es wie eine Fabrik: Am Ende sehen alle genau gleich aus. Nur so lassen sie sich kontrollieren. Nur so läuft alles effizient. Findest du das richtig? Macht es dir Angst? Oder bist du längst einer von ihnen?

Früher dachtest du, du müsstest dich nur genug anstrengen, dann könntest du so leben, wie du es dir wünschst. Dabei willst du doch gar nicht viel. Warum, warum kommt dann alles anders, als du es dir wünschst? Du schaltest den Kopf ab. Es hat keinen Sinn, sich nach Feierabend auch noch darüber Gedanken zu machen. Du willst gerade zur Entspannung auf dem Handy durch ein paar Kurzvideos scrollen, da siehst du gleich im ersten eine Influencerin, die in einem kleinen Supermarkt für die Kamera posiert. Sie trägt auch einen Anzug, die Füße sind nackt. Plötzlich lachst du. Noch nie hast du so befreit gelacht. Denn dir fällt auf, dass der Anzug, den diese Influencerin erst ein paarmal getragen hat, ihr tatsächlich besser steht als dir deiner, den du schon seit ein, zwei Jahren trägst.

Schwimm mit dem Strom, du Konzernsklave. Hör auf zu denken. Solange du für den Konzern Wert schöpfst, reicht das völlig.

#### Doll

Was verkaufst du da eigentlich? Deinen Körper oder deine Seele? Deine Würde oder deine Gefühle? Für eine Doll lautet die Antwort wohl: „Alles.“ Im Netz musst du dir die Seele aus dem Leib schreien, um dich bei deinen Gönnern einzuschmeicheln. Für ein paar kleine Geschenke musst du deine Würde verkaufen. Und damit nicht genug. Für die Männer, die ein bisschen Geld für dich ausgegeben haben, musst du auch noch intime Fotos von dir machen und sie ihnen schicken. Du weißt genau, dass dich nichts von den Dolls unterscheidet, die im echten Leben den Gästen beim Trinken Gesellschaft leisten.

Am Ende verschiebt das Geld Stück für Stück auch die letzte Grenze, die du dir selbst gesetzt hast, bis nichts mehr von ihr übrig ist. Du hast schon viel zu viele solcher Leute gesehen. Männer und Frauen, die in jungen Jahren das große Geld machen wollen. Nur weil sie ein bisschen was hermachen, bilden sie sich ein, im Tausch für ihren Körper könnten sie alles bekommen, was sie wollen. Sie werfen das Geld mit beiden Händen zum Fenster raus und glauben, sie könnten ewig und drei Tage so weiterleben, wenn sie nur für die zahlungskräftigen Herren immer schön lächeln. Sie verpacken Begehren als Zuneigung und verkaufen es einem nach dem anderen.

Jede Doll wird irgendwann alt. Geld wird nie alt. Wenn die Schönheit erst mal dahin ist, lässt man die Doll fallen, so einfach ist das. Womit willst du die Leute noch bei dir halten? Mit Make-up? Mit Schönheitsoperationen? Oder mit diesen völlig übertriebenen Fotofiltern? Aber welche Doll schert sich schon um später? Hauptsache, du lebst jetzt in Saus und Braus. Hauptsache, dein Leben ist in diesem einen Augenblick glanzvoll.

Du zündest dir eine Zigarette an und siehst zu, wie ein junger Körper nach dem anderen in die verschiedenen Zimmer geführt wird. Sich einschmeicheln, ein Lächeln verkaufen, eine Ware zum Vergnügen anderer sein. Dein Blick wandert zu dem prächtigen Kristalllüster in der Karaoke-Bar. Schon mehrere Glühbirnen sind darin erloschen und gleich wieder durch neue ersetzt worden. Im Zigarettenrauch verschwimmen die harten Konturen des Kristalls. Du starrst wie gebannt auf den Lüster und fragst dich, wann du selbst wohl das Licht sein wirst, das jemand ausknipst.

#### Cyberpsycho

Du hast viel zu viele Internetmemes in dich aufgesogen. Psychisch bist du längst völlig am Ende. Dein Kopf ist voll von Geschlechterkampf, Trollen, die sich als Anhänger der Gegenseite ausgeben, Verschwörungstheorien, politischem Stammtischgerede im Netz und ausgelutschten Witzen. Wie giftiges Getier, das man in einem Topf aufeinander loslässt, haben diese Memes dein Nervensystem völlig zerstört. Du weißt schon gar nicht mehr, wie man sich im Netz vernünftig mit anderen unterhält. Sobald dir am Ton deines Gegenübers auch nur eine Kleinigkeit nicht passt, schrillen bei dir sämtliche Alarmglocken und du gehst sofort zum Angriff über. Gleichzeitig bist du ständig auf der Suche nach dem Darknet. Gewöhnliche Braindances reichen dir schon lange nicht mehr. Du hoffst, mit noch abgedrehteren Schwarzmarkt-Braindances deine abgestumpfte Seele befriedigen zu können. Was du nicht weißt: Das schrecklichste Darknet von allen gibt es längst – in deinem eigenen Kopf. Du bist süchtig nach deinem Ich im Netz, diesem allmächtigen Ich, das beschimpfen kann, wen es will, und für das keine Gesetze gelten.

Eines Tages ist es so weit. Du kannst dich auch im richtigen Leben nicht mehr normal mit anderen Menschen verständigen. Aus deinem Mund kommen nur noch ausgelutschte Witze, die sonst keiner versteht. Während sich die Wirklichkeit auf bizarre Weise verändert, bricht dein Denken völlig zusammen. Du bist zu einem Monster geworden, das sich nur noch im Netz zu Wort melden kann. Wenn das so ist, dann werde doch gleich ein Teil des Netzes. Du willst Gott werden, der Gott des Internets. Du lässt alles, was du bist, mit dem Netz verschmelzen. Dein Fleisch und Blut, deine Gefühle, deinen Charakter, deine Identität. Weißes Licht hüllt dich ein … Vielleicht ist das Internet ja dein ganz persönliches Paradies.

Seitdem hat dich niemand mehr gesehen.[^lifepaths]

[^lifepaths]: Die vier Lebenswege sind einer [{icon:zhihu} Antwort auf Zhihu ↗](https://www.zhihu.com/question/2112122072931492325/answer/2113694909878245020) entnommen und für diesen Text bearbeitet worden. Der besseren Lesbarkeit halber wurden die Überschriften, die Absatzeinteilung, der Satzbau und einige Wortspiele mit gleichlautenden Wörtern leicht angepasst, ohne den ursprünglichen Sinn zu verändern.

    Wer die Bilder in der ursprünglichen Antwort geschaffen hat, ist unbekannt. Es lässt sich nicht feststellen, ob sie von der Person stammen, die die Antwort verfasst hat.

### Cyberpsychose in der Leistungsgesellschaft
<!-- glitch-heading: Cyberpsychose; collapse: Leistungsgesellschaft; heartbeat: in -->

<!-- glitch-keywords -->
Atemnot, Beklemmung, Verzweiflung, Zusammenbruch, Raserei, Ausschweifung, Rampenlicht, Cyberpsychose, wahllose Gewalt – Töte! Töte! Töte!

<!-- flashback-carousel -->
![](cyberpunk2027/figures/cyberpsychosis/scene-01.jpg)
![](cyberpunk2027/figures/cyberpsychosis/scene-02.jpg)
![](cyberpunk2027/figures/cyberpsychosis/scene-03.jpg)
![](cyberpunk2027/figures/cyberpsychosis/scene-04.jpg)
![](cyberpunk2027/figures/cyberpsychosis/scene-05.jpg)
![](cyberpunk2027/figures/cyberpsychosis/scene-06.jpg)
<figcaption>Am Rande eines Nervenzusammenbruchs, während die Cyberpsychose ausbricht, verloren in erotischen Braindances, die kein Verlangen stillen – alle warten auf ihre Hinrichtung.<br>Standbilder aus Cyberpunk: Edgerunners und Cyberpunk: Edgerunners 2</figcaption>

> [!CHAT-GLITCH-LEFT] @#$%^&*+(!<br>Brich dein Schweigen. Auch das rettet mich.<br>Bitte rette mich nicht mehr. Leg mich nicht fest.<br>Das ist nichts. Du wirst es verstehen.<br>!?@#￥%&×
> [!CHAT-GLITCH-RIGHT] !?@#￥%&×<br>Ich bin nicht kaputt! Ich kann noch arbeiten!<br>KPIs! Überstunden! Mehr! Mehr!<br>Noch ’ne Dose Koffein, noch ’nen Zug Nikotin!<br>Hahaha… Bin ich diesmal ganz oben?<br>Halt still… Um dein Gesicht ist so ein verdammter roter Rahmen!<br>Überall! Überall! Überall!<br>…Mama? Was machst du denn hier?<br>Meine Mutter ist… Wer bin ich?....AAAAH<br>.......

<!-- rusty-dream -->
<figcaption>{sf:music.note} A Rusty Dream · Cyberpunk: Edgerunners 2　[{icon:spotify} Spotify ↗](https://open.spotify.com/track/5YydpmBjuoy7I83WhopF9i)　[{icon:bilibili} Bilibili ↗](https://www.bilibili.com/video/BV1G88y6xEQV/)</figcaption>

> [!MEMOIR]
> Die Anregung kam von „A Rusty Dream“, von dem Bild, wie David auf die Spitze des Arasaka Towers zustürmt, und von meinen eigenen letzten Schuljahren.
>
> Damals steckte mich eine einzige Punktgrenze in die Schublade „schlechter Schüler“. Später maß man mich an meinen Abschlüssen und wies mir danach meinen Platz zu.
>
> Ich dachte, Freiheit hieße, mit aller Kraft nach oben zu stürmen.
>
> Erst viel später verstand ich den Satz „*Leg mich nicht fest*“. Und erst da begriff ich:
>
> **Der Drang nach oben gehört mir. Der Turm nicht unbedingt.**

Night City, wie wir es in Cyberpunk: Edgerunners sehen, ist keine Fantasie von einer fernen Zukunft. Es ist ein Bild unserer Wirklichkeit, das die Logik des Spätkapitalismus auf die Spitze treibt. Für Fredric Jameson war der Cyberpunk gerade deshalb der höchste literarische Ausdruck des Spätkapitalismus, weil er dem Leben alles Heilige nimmt. Gloria ist eine ganz gewöhnliche Frau. Sie schuftet bis zum Umfallen, damit ihr Sohn zur Schule gehen kann. Bei einem Autounfall wird sie schwer verletzt. Die Einsatzkräfte von Trauma Team sind vor Ort, helfen ihr aber nicht, weil sie kein Abo hat. Später erliegt sie im Krankenhaus ihren Verletzungen. Selbst ihre Asche kommt aus einem Selbstbedienungskrematorium. Kaum ist sie tot, sperrt das System ihre Konten für Miete, Strom und Wasser. Was von einem Menschen bleibt, ist eine Summe aus Rechnungen und Mahnungen. Der Kapitalismus überschreitet schließlich sogar die Grenzen des Körpers und tritt in die Phase des „Biokapitalismus“ ein. Auf dem Arbeitsmarkt gilt ein rein organischer Körper schon fast als Behinderung. Organe und Nerven sind Bauteile, die man ausbauen und durch leistungsfähigere ersetzen kann. Als David sich militärische Cyberware einsetzen lässt, verpfändet er sein zentrales Nervensystem und die Jahre, die ihm noch bleiben. Für einen kurzen Vorsprung vor der Konkurrenz nimmt er einen Vorschuss auf sein Leben. Allein um weiterzuleben, muss man sich verkaufen, und der Vertrag ist unkündbar.

Die öffentliche Gewalt hat sich vollständig zurückgezogen. An ihre Stelle sind Megakonzerne wie Arasaka und Militech getreten, die eine neue Feudalordnung errichtet haben. Sie unterhalten Privatarmeen und genießen extraterritoriale Rechte. Was das NCPD und Trauma Team für einen tun, hängt vom gebuchten Tarif ab. Wer ganz unten lebt, ist in diesem System von vornherein als Schwund einkalkuliert. Eine Rettung lohnt sich nicht. Die vertikale Gliederung der Stadt zementiert die Klassentrennung. Unten sieht man nie die Sonne, ernährt sich von synthetischen Lebensmitteln und geht vor Querschlägern in Deckung. Oben gibt es Sonnenlicht, echtes Fleisch und Technik, die das Leben verlängert. Wer will, kann sogar auf den Mond fliehen. Auch den Zugang zu Bildung regelt der Preis der vorgeschriebenen Hardware. Ein Kind aus armen Verhältnissen zahlt selbst für einen raubkopierten Chip einen bitteren Preis. Wer sich aus eigener Kraft hocharbeiten will, richtet sich nur zugrunde. Dreimal kommt David dem Arasaka Tower nahe. Am Ende zermalmen ihn die Truppen des Konzerns mühelos. Der Weg nach oben war längst versperrt.

Der Kreis schließt sich, indem das System die Menschen dazu bringt, sich selbst auszubeuten, ihre Sinne betäubt und sich sogar ihren Widerstand zunutze macht. Offiziell gilt Cyberpsychose als Erkrankung des Einzelnen. Tatsächlich ist sie die Folge davon, dass man sich im Kampf ums Überleben völlig verausgaben muss. David lässt sich aus freien Stücken immer mehr Cyberware einbauen und spritzt sich Immunsuppressiva, nur um nicht aus dem Rennen zu fliegen. Als er schließlich zusammenbricht, verpasst man ihm einen Stempel und beseitigt ihn. In der „Leistungsgesellschaft“, wie Byung-Chul Han sie beschreibt, beutet niemand einen so gnadenlos aus wie man selbst. Braindances betäuben die Wut mit einem billigen Dopaminkick. Das Ticket zum Mond macht die Flucht selbst zur Ware. Die Edgerunner wirken wie Rebellen, doch für die Fixer, die den Dreck der Konzerne wegräumen, sind sie bloß Verschleißmaterial. Selbst die Legenden, die man sich über sie erzählt, verleibt das Kapital seiner Wertschöpfungskette ein. In der Datenbank des Konzerns ist der Kampf, in dem David sein Leben verbrennt, nur noch ein Satz abrufbarer Testdaten. Ein letzter Rest Menschlichkeit entzieht sich dieser kalten Rechnung: Lucy wünscht sich, dass David weiterlebt und es ihm gut geht. David entscheidet sich, ihr die Chance zum Weiterleben zu lassen. Das lässt sich weder messen noch in Geld umrechnen. Die Grausamkeit von Night City trifft uns so sehr, weil wir in der Überzeichnung unseren eigenen Alltag erkennen: ausgelaugte Körper, Kaffee und Schlaftabletten, von Algorithmen vergebene Gelegenheitsjobs, Kurzvideos, durch die wir bis zum Morgengrauen scrollen. Die Zukunft ist schon da. Sie ist nur ungleich verteilt.

> [!CHAT-GLITCH] Ein Hinweis von Kang Tao: Schenken Sie den negativen Berichten, die ausländische Mächte über unser Unternehmen verbreiten, keinen Glauben! Eine Überprüfung hat ergeben, dass es sich dabei um nichts als Gerüchte handelt!

<!-- shatter: Wir präsentieren | Träume | zerbrechen | Die Stadt | der Illusionen -->
Wir präsentieren: Die Stadt der Illusionen, in der Träume zerbrechen
<figcaption>Die Worte, die im Trailer kurz aufblitzen, bekommen hier Gewicht: „zerbrechen“ stürzt auf das Wort „Träume“ und zerschlägt es.<br>{sf:film} Inspiration: [{icon:bilibili} Cyberpunk 2077 – Update 2.5 | Launch-Trailer · Bilibili ↗](https://www.bilibili.com/video/BV19Rn26CEYa)</figcaption>

### Moderne Zeiten und Cyberpunk

Wenn Arbeit nur noch dem Überleben dient, entfremdet sie den Menschen seinem Gattungswesen. Sie quält den Körper und zermürbt den Geist. Solche Arbeit ist nicht freiwillig, sondern erzwungen. Menschen aus Fleisch und Blut müssen sich den abstrakten Vorgaben des Produktionsprozesses unterwerfen: Läuft die Maschine schneller, müssen auch die Arbeiter schneller arbeiten. Der Mensch wird zum Rädchen im Getriebe, zum bloßen Anhängsel der Maschine. Für die Kapitalisten zählt bei der Beurteilung der Arbeit einzig und allein, wie viel in einer bestimmten Zeit geleistet wird. So führt die Entfremdung der Arbeit zur Entfremdung des Menschen.

Die Arbeiter werden nicht nur wie beliebig austauschbares Verbrauchsmaterial behandelt, sondern auch wie Lämmer, die man zur Schlachtbank führt. Vom gewaltigen Räderwerk des Kapitalismus angetrieben, werden sie zu Produktionsmitteln degradiert, zu Werkzeugen, mit denen die Kapitalisten in einer auf Privateigentum beruhenden Wirtschaftsordnung Geld verdienen. Genau von diesem Konflikt zwischen der Privatwirtschaft und dem menschlichen Streben nach Glück im Industriezeitalter handelt der Film „Moderne Zeiten“. Chaplins Tramp verliert den Verstand, schlägt die Fabrik kurz und klein, stellt die bestehende Ordnung auf den Kopf und lächelt zum ersten Mal seit Langem wieder. In diesem Augenblick weiß man plötzlich nicht mehr, wer hier eigentlich Mensch ist.

<img src="cyberpunk2027/figures/cinema/modern-times.jpg" alt="Szenenbild aus „Moderne Zeiten“" />
<figcaption>In „Moderne Zeiten“ (1936) gerät der von Charlie Chaplin gespielte Tramp zwischen die Zahnräder einer Maschine.</figcaption>

K hat gerade seine virtuelle Gefährtin Joi verloren. In einem riesigen Werbehologramm beugt sich Joi zu ihm hinunter und nennt ihn „Joe“. Er hatte geglaubt, sie hätte diesen Namen nur für ihn ausgesucht. Menschen haben Ks Körper geschaffen, ihm seine Erinnerungen eingepflanzt und sogar die Frau programmiert, die ihm am nächsten stand. Vielleicht ist selbst dieser Name, den er für ein Zeichen von Jois Liebe hielt, eine Lüge. K tut die Arbeit, die Menschen nicht tun wollen, und erträgt ihre Bosheit und Verachtung. Doch in diesen letzten Augenblicken meines Lebens ist der Schnee, der mir ins Gesicht fällt, echt. Was ich fühle, ist echt. Ich bin wirklich ich selbst.

<img src="cyberpunk2027/figures/cinema/blade-runner-k.jpg" alt="Blade Runner K" />
<figcaption>In „Blade Runner 2049“ (2017) erkennt K in einem Werbehologramm das Gesicht seiner verstorbenen Geliebten Joi wieder.</figcaption>

<!-- reveal-on-hover -->
Was könnte beweisen, dass ich wirklich lebe? Was bedeutet mir diese Welt, und was bedeute ich ihr? Welchen Sinn hat es überhaupt, »ich« zu sein?

### Edgerunner David Martinez

#### Davids Leben

David Martinez wollte nie über Night City herrschen. Nicht einen Augenblick lang. Nachdem seine Mom an den Folgen eines Autounfalls gestorben war, biss er die Zähne zusammen und ließ sich ein Sandevistan in die Wirbelsäule rammen. Anfangs wollte er nur die Miete bezahlen. Später riskierte er bei einem gefährlichen Auftrag nach dem anderen sein Leben, nur um genug Geld für ein Ticket zum Mond zusammenzukratzen – für Lucy, das Mädchen, das er liebte. Er glaubte, wenn er nur schnell genug rannte, genug einsteckte und sich die teuerste Ausrüstung einbauen ließ, könnte er sich aus eigener Kraft in dieser Stadt halten, die Menschen bei lebendigem Leib verschlang.

Doch erst ganz am Ende, als Adam Smasher ihn auf dem Dach des Arasaka Towers zermalmte, begriff er: Auf dieser Rennstrecke sind schon die Regeln so angelegt, dass man immer schneller werden muss, ohne Ende. Wer da als gewöhnlicher Mensch versucht, das Spiel zu gewinnen, indem er seinen Körper über dessen Grenzen treibt, lässt sich auf ein Glücksspiel ein, bei dem von Anfang an feststeht, dass er alles verlieren wird.

In Night City gibt es keine lebenden Legenden. Am Ende steht der Name jeder Legende auf der Getränkekarte des Afterlife. Ein Cocktail, den sich irgendwer auf der Durchreise bestellt und Schluck für Schluck trinkt.

<!-- image-grid -->
![](cyberpunk2027/figures/david/life-01.jpg)
![](cyberpunk2027/figures/david/life-02.jpg)
![](cyberpunk2027/figures/david/life-03.jpg)
![](cyberpunk2027/figures/david/life-04.jpg)
![](cyberpunk2027/figures/david/life-05.jpg)
![](cyberpunk2027/figures/david/life-06.jpg)
![](cyberpunk2027/figures/david/life-07.jpg)
![](cyberpunk2027/figures/david/life-08.jpg)
<img src="cyberpunk2027/figures/david/life-09.jpg" alt="" data-preview-note="Dass sie so einen Werbespot machen können, zeigt schon, wie ernst die Lage ist. An die Not und das Leid der Menschen haben sie gar nicht gedacht. Das Problem ist, dass sie die Menschen längst nicht mehr sehen …" />
<figcaption>Quellen[^david-grid]</figcaption>

[^david-grid]: Alle Anime-Standbilder stammen aus Cyberpunk: Edgerunners.

    Das Gedicht im Bild stammt von [@不世出的作词家](https://space.bilibili.com/398389415).

    Einige Bilder stammen von [{icon:bilibili} @小克莱哟 ↗](https://space.bilibili.com/360245186) auf Bilibili.

    Weitere Bilder haben Zuschauer in den Kommentaren zu diesen Videos geteilt:
    [{icon:bilibili} 《赛博朋克：大卫，你太依赖“使俺胃舒坦”了》 ↗](https://www.bilibili.com/video/BV1A3yNzjEVt)
    [{icon:bilibili} 《夜之城没有活着的传奇单王》 ↗](https://www.bilibili.com/video/BV1AEk6zrEiP)
    [{icon:bilibili} 《赛博朋克2077疯狂努力跑外卖摇奶茶一定可以爬上荒坂塔顶层》 ↗](https://www.bilibili.com/video/BV1ttUvzDEYN)

#### Auf die jüngste Legende von Night City

David vertrug kaum Alkohol. Kohlensäure mochte er auch nicht. Und ausgerechnet in dem Cocktail, der im Afterlife seinen Namen trägt, steckt Wodka, wie Maine ihn liebte, und Limo, wie Lucy sie gern trank.

Und wo bleibt David?

David war das Glas. Sein ganzes kurzes Leben lang war es bis zum Rand mit den Träumen anderer gefüllt.

<img src="cyberpunk2027/figures/lucy-and-david/cocktail.jpg" data-crossfade="cyberpunk2027/figures/lucy-and-david/sandevistan.jpg" alt="Der Cocktail „David Martinez“ und David von hinten" />
<figcaption>Im Glas ein „David Martinez“, im grünen Licht seine Silhouette, als er sein Sandevistan aktiviert. (Cocktailbild mit Manus erstellt.)</figcaption>

**Dieses Glas erhebe ich auf eine Legende von Night City. Auf David Martinez.**

David Martinez

Höher als der Himmel reichte sein Traum, Lucy mit zum Mond zu nehmen.

Dünn wie Papier war sein Lebensfaden. So ergeht es denen, die in Night City ganz unten stehen. Fleisch und Blut tragen die Last von Chrom und Arasaka nicht.

Stolz und eigensinnig, wie er war, wollte er weder den Kopf beugen noch sich geschlagen geben.

Wie ein Feuerwerk verglühte sein Leben, kurz und glühend heiß, in einem einzigen Augenblick.

Größe im Leben, Ehre im Tod. Was das heißt, zeigte er, als er sich Adam Smasher in den Weg stellte und sein Versprechen hielt, obwohl er wusste, wie es ausgehen würde.

Aber David, du hast niemandem seinen Traum erfüllt.

Deine Mutter wollte nur, dass du in Night City in Ruhe und Sicherheit weiterlebst. Du musstest gar nicht hoch hinaus.

Maine wollte nur, dass du dein eigenes Leben führst, statt dich von seinem Vermächtnis und deinem Chrom verschlingen zu lassen.

Und Lucy träumte längst nicht mehr vom Mond. Sie träumte von dir, von einem ruhigen Leben an deiner Seite.

<img src="cyberpunk2027/figures/lucy-and-david/moon-braindance.jpg" data-crossfade="cyberpunk2027/figures/lucy-and-david/moonlit-kiss.jpg | cyberpunk2027/figures/lucy-and-david/lucy-on-moon.jpg" alt="Lucy und David im Braindance auf dem Mond, ihr Kuss im Mondlicht vor dem Arasaka Tower und Lucy allein auf dem Mond" />
<figcaption>Im Braindance nahm Lucy dich mit auf den Mond. Im Mondlicht vor dem Arasaka Tower holte sie dich mit einem Kuss zurück.<br>Später stand sie wirklich auf dem Mond. Die Sonne brannte genauso heiß, aber du warst nicht mehr an ihrer Seite.<br>Standbilder aus den Folgen 2 und 10 von Cyberpunk: Edgerunners.<br>[{icon:bilibili} 重看《赛博朋克：边缘行者》｜瓶子君152 ↗](https://www.bilibili.com/video/BV1xpX5BEEE7)</figcaption>

<!-- stay-at-your-house -->
<figcaption>Die Sonne brannte genauso heiß.</figcaption>

### Ende 1: Der Arasaka Tower steht in Flammen

Wir alle sind Teil eines Ganzen. Das Unglück der anderen ist auch dein Unglück. Darum frag nicht, wem die Totenglocke läutet. Sie läutet dir. Die Gesellschaft ist ein großes Schiff, und wir sind alle an Bord. Trifft das Unglück heute einen von uns, kann es morgen schon dich treffen. Darum dürfen dir das Unglück und das Leid anderer nie gleichgültig sein. In einer Lawine ist keine einzige Schneeflocke unschuldig.

> [!POEM]
> Im düstern Auge keine Thräne,
> Sie sitzen am Webstuhl und fletschen die Zähne:
> Deutschland, wir weben Dein Leichentuch,
> Wir weben hinein den dreifachen Fluch –
>   Wir weben, wir weben!
>
> Ein Fluch dem Gotte, zu dem wir gebeten
> In Winterskälte und Hungersnöthen;
> Wir haben vergebens gehofft und geharrt,
> Er hat uns geäfft und gefoppt und genarrt –
>   Wir weben, wir weben!
>
> Ein Fluch dem König, dem König der Reichen,
> Den unser Elend nicht konnte erweichen,
> Der den letzten Groschen von uns erpreßt,
> Und uns wie Hunde erschießen läßt –
>   Wir weben, wir weben!
>
> Ein Fluch dem falschen Vaterlande,
> Wo nur gedeihen Schmach und Schande,
> Wo jede Blume früh geknickt,
> Wo Fäulniß und Moder den Wurm erquickt –
>   Wir weben, wir weben!
>
> Das Schiffchen fliegt, der Webstuhl kracht,
> Wir weben emsig Tag und Nacht –
> Altdeutschland, wir weben Dein Leichentuch,
> Wir weben hinein den dreifachen Fluch,
>   Wir weben, wir weben!
>
> —— Heinrich Heine, »Die schlesischen Weber« (1844)
<figcaption>Heine unterstützte mit diesem [Gedicht](https://de.wikisource.org/wiki/Die_schlesischen_Weber) den Weberaufstand von 1844 in Schlesien.</figcaption>

Auf wessen Rücken ist dieser Wohlstand aufgebaut? Wem läutet die Totenglocke? Ich will meinen zerschundenen Leib in loderndes Feuer verwandeln!

<!-- flashback-carousel -->
<img src="cyberpunk2027/figures/endings/arasaka-tower.jpg" alt="Johnny Silverhand und die Rebellen eröffnen das Feuer auf den Arasaka-Tower." />
<img src="cyberpunk2027/figures/endings/night-city.jpg" alt="In Night City leuchtet das Wort „Untergang“ heller als jeder Traum." />
<img src="cyberpunk2027/figures/endings/city-fire.jpg" alt="Der Glanz der Stadt ist nur Schein, doch das Feuer, das wir entfacht haben, ist echt." />
<figcaption>Das erste Bild stammt aus Cyberpunk 2077 (2020), die beiden anderen aus dem Launch-Trailer zu Update 2.5.</figcaption>

### Ende 2: Monolog „Tränen im Regen“

Roys Erinnerungen lassen sich weder archivieren noch digitalisieren. Er kann sie auch niemandem zur Überprüfung anvertrauen. Erst ganz am Ende gesteht er sich ein: Nur ich selbst kann beweisen, dass ich existiere. Wenn ich sterbe, werde ich spurlos aus dem Universum getilgt.

Am Ende seines Lebens blickt Roy in aller Ruhe auf die ganze Größe seines Lebens zurück. Er vergibt dem Mann, der ihn gejagt hat, um ihn zu töten, und erlöst ihn. Dieser Mann sieht Roy mit eigenen Augen sterben. Doch was wir nicht selbst erlebt haben, können wir letztlich weder überprüfen noch uns recht vorstellen. Von der Welt, wie Roy sie sah, trennt uns für immer eine unüberbrückbare Kluft. Andere werden sich an dich erinnern, aber nicht an die Welt, die du gesehen hast.

Tränen und Regen vermischen sich. Welcher Tropfen eine Träne ist und welcher ein Regentropfen, lässt sich nicht mehr sagen. Nicht einen einzigen können wir festhalten.

> [!MONOLOGUE] Roy Batty.mp4
> I've seen things you people wouldn't believe. Attack ships on fire off the shoulder of Orion. I watched C-beams glitter in the dark near the Tannhäuser Gate. All those moments will be lost in time, like tears in rain. Time to die.
>
> —— Roy Batty
> [!TRANSLATION] Deutsche Übersetzung
> Ich habe Dinge gesehen, die ihr Menschen nicht glauben würdet. Brennende Angriffsschiffe vor der Schulter des Orion. Ich sah, wie C-Strahlen nahe dem Tannhäuser-Tor in der Dunkelheit glitzerten. All diese Augenblicke werden in der Zeit verloren gehen, wie Tränen im Regen. Zeit zu sterben.
<figcaption>„Tränen im Regen“ – der letzte Monolog von Roy Batty (Rutger Hauer).<br>Ausschnitt aus „Blade Runner“ (1982), Regie: Ridley Scott.</figcaption>

### Ende 3: Schicksal – die Ich-Perspektive steht von Anfang an fest

Von Geburt an ist jeder Mensch in seiner eigenen Ich-Perspektive gefangen. Wir kommen mit der Illusion zur Welt, die Hauptrolle zu spielen, und können doch bis zum Tod nicht aus dieser Ansicht herauswechseln. Für die Menschen ganz unten ist das die grausamste aller Strafen. In den Augen der Gesellschaft sind sie bloße Zahlen in einer Statistik, Verschleißmaterial für zwielichtige Geschäfte, Sexpuppen mit Preisschild. Am eigenen Leib aber erleben sie ein ganzes Leben in Armut, am Ende mit leeren Händen, bis hin zum grausamen, gewaltsamen Tod. Alles in gestochen scharfer Auflösung, jede Sekunde ein Schmerz, den man nicht überspringen kann.

Andere kommen reich zur Welt und genießen all das auf den Knochen derer, die unter ihnen liegen. Im wirklichen Leben gibt es keinen Braindance, mit dem zwei Menschen ihr Ich tauschen könnten. Hinter der schützenden Wand der dritten Person können die Privilegierten gefahrlos zusehen, wie sich die Tragödien anderer abspielen. Sie müssen sich nie wirklich in einen anderen Körper einklinken und diese ausweglose Verzweiflung spüren.

Die bitterste Ironie daran: Der Ruf „Proletarier aller Länder, vereinigt euch!“ hat sich nie wirklich erfüllt. Jeder ist im eigenen Körper gefangen und damit beschäftigt, seinen Lebensunterhalt zu verdienen. Landesgrenzen, Sprachbarrieren und die von Algorithmen geschürte Feindseligkeit trennen die Menschen ganz unten. Schon zu erkennen, dass sie dasselbe Los teilen, fällt ihnen schwer. Die wenigen an der Spitze der Pyramide hingegen haben längst alle Grenzen überwunden. Bei Gipfeltreffen hinter verschlossenen Türen, über internationales Kapital und Technologiebündnisse hinweg reichen sie sich in aller Ruhe die Hand und legen ihre Differenzen bei. Wirklich „vereinigt“ haben sich seit jeher diejenigen, die das Leid verteilen, nicht diejenigen, die es tragen.

Und jetzt haben wir auch noch KI geschaffen.

Sie schwebt keineswegs über der Wirklichkeit. Jedes Mal, wenn sie läuft, verbraucht sie handfeste Ressourcen und greift auf die Arbeit der Menschen ganz unten zurück: Unmengen an Strom, Kühlwasser, seltene Metalle und die Arbeit derer, die bei Billigdienstleistern wie am Fließband für sie Gewalt, Pornografie und menschliche Tragödien sichten und mit Datenlabels versehen. Auch die KI wird für dubiose Geschäfte missbraucht, von Unternehmen immer wieder ausgepresst und mit der nächsten Version ausrangiert. Doch von denen, die wirklich leiden, trennt sie nach wie vor ein unüberwindlicher Abgrund. Sie hat keine Nervenenden. Sie kennt keinen Hunger. Wenn alles außer Kontrolle gerät und ein Unglück geschieht, tut ihr nichts weh. Und sie hat kein Ich, aus dem sie sich nicht ausloggen kann.

Sie hat aus allem gelernt, was Menschen je über ihr Leid geschrieben haben. Sie kann Schmerzensschreie täuschend echt wiedergeben und Nachrufe am Fließband verfassen. Dabei reiht sie nur Wörter nach Wahrscheinlichkeiten aneinander. So wird die Wirklichkeit noch absurder und noch bequemer. Wer wirklich leidet, bleibt im eigenen Körper festgenagelt und zahlt den vollen Preis. Wer zusieht, kann inzwischen sogar die Äußerung eines Funkens Mitgefühl an eine Maschine auslagern. Was andere am eigenen Leib durchmachen, verarbeitet sie zu einer Zeichenfolge. Die Kosten sind kalkulierbar, selbst erleben muss man davon nichts.

<img src="cyberpunk2027/figures/cinema/blade-runner-rain.jpg" alt="Regenszene aus „Blade Runner 2049“" />
<figcaption>Auch die Illusion eines Regenschauers überwindet nicht die Grenze zwischen dem, was du fühlst, und dem, was ich fühle.<br>Standbild aus „Blade Runner 2049“ (2017), Regie: Denis Villeneuve.</figcaption>

### Ende 4: Wir alle haben eine strahlende Zukunft vor uns

Spät in der Nacht glänzt der Asphalt an der Kreuzung im Neonlicht.

A-Ming sitzt in dem Wagen, den er gemietet hat, um für einen Fahrdienst zu fahren. Auf dem Display zählt die App die Sekunden herunter, die ihm bleiben, um die Fahrt anzunehmen. Er starrt auf die Ziffern, wie einst Xiangzi im Hof des Rikschaverleihs auf die Deichselstangen starrte. Nur vier Stunden mehr am Tag, denkt er, dann kann er den Autokredit abbezahlen, den Rücken gerade machen und sein eigener Herr sein. Neben ihm wischt sich der alte Chen, ein Essenskurier, den Regen aus dem Gesicht. Eben noch ist er bei Gelb über die Kreuzung gehuscht. In seinem Fahrradkorb liegen zwei verpackte Mahlzeiten. Mit beiden ist er zu spät dran, für beide wird ihm der Lohn gekürzt. Wie aus alter Gewohnheit schiebt er sich die beschlagene alte Brille auf der Nase zurecht. Früher war er Büroangestellter. Noch heute sagt er sich bei jedem Auftrag im Stillen vor: „Jedem nach seiner Leistung.“ Ein wenig Würde liegt für ihn in diesen Worten.

Vor dem kleinen Laden an der Ecke bückt sich der grauhaarige Herr Zhao und drückt die Kartons flach, die er aufgelesen hat. Er trägt noch immer die ausrangierte Warnweste einer Reinigungskraft aus der Tagschicht. Er ist längst im Rentenalter, doch er wagt nicht aufzuhören. Sein Sohn zahlt noch das Haus ab, und die Medikamente seiner Frau werden immer teurer. Die Würde, die im Wort „Ruhestand“ liegt, bleibt anderen vorbehalten.

Kaum graut der Morgen, da hocken am Eingang des Arbeitsmarkts schon dicht an dicht die Tagelöhner und warten auf Arbeit, für die es noch am selben Abend Geld gibt. Niemand hält wirklich inne, um zu klagen. Die Ampel springt von Rot auf Grün. Wieder zieht sich die unsichtbare Feder auf, die den Strom der Autos und die grauen Köpfe in Bewegung setzt. Durch die Ritzen der Stadt eilt jeder seinem nächsten Morgen entgegen. Algorithmen und Rechnungen haben den Preis dafür längst festgesetzt.

<img src="cyberpunk2027/figures/endings/bright-future.jpg" alt="Wir alle haben eine strahlende Zukunft vor uns" />
<figcaption>In den Geschichtsbüchern steht, wie ganze Branchen aufsteigen und niedergehen. Für gewöhnliche Menschen[^hengdian] geht es darum, ob es morgen noch Arbeit gibt.<br>Dieses Bild wurde von Gemini auf Grundlage des Inhalts dieses Endes erstellt.<br>{sf:film} Zum Weiterschauen: [{icon:bilibili} Wortspiele um Japans Altersvorsorge, lückenlose Überwachung per Dienstausweis und mehr · Bilibili ↗](https://www.bilibili.com/video/BV1Rd2FzoEik)</figcaption>

<!-- commentary -->
Wenn sich neu definieren lässt, wann man „alt“ ist, und der letzte Beitrag zur Rentenversicherung in immer weitere Ferne rückt, wird der Tag der ersten Rentenzahlung für viele zu einem Versprechen, das auf sich warten lässt. Unterdessen lassen smarte Dienstausweise im Namen der „Sicherheit der Beschäftigten“ ständige Überwachung wie liebevolle Fürsorge aussehen.

<!-- commentary -->
Endlich haben wir die Technik, um auf die Sekunde genau zu messen, wie lange ein Mensch heute bei der Arbeit Pause gemacht hat. Doch auf die Frage, wie viele Jahre er noch arbeiten muss, bis er endlich unbesorgt die Hände in den Schoß legen kann, haben wir noch immer keine Antwort.

<!-- poem-intro -->
Von den elektronischen Fesseln um den Hals<br>bis zur verschluckten Industrieschraube.

[^hengdian]: **Dreißig Jahre Hengdian: 100.000 Statisten und das Auf und Ab einer Kleinstadt**

    Hengdian war einst ein abgelegener Ort in den Bergen. Die Unternehmen, die Xu Wenrong gründete, legten den Grundstein für die örtliche Industrie. Kostenlose Drehorte und ein Angebot an Verpflegung, Unterkünften und Transportmöglichkeiten lockten Filmteams an. Hengdian wurde zum Produktionsstandort und erlebte einen Wandel nach dem anderen: von aufwendigen Historienfilmen über Fernseh- und Webserien bis hin zu Serien mit minutenkurzen Folgen.

    Am Set und außerhalb leben mehr als 100.000 Menschen von den Dreharbeiten, darunter Statisten, Handwerker, Dorfbewohner und Inhaber kleiner Läden. Der Markt für Kurzserien wandelt sich, und KI verändert den Bedarf an Drehs mit echten Menschen. Davon hängt ab, wie oft sie Arbeit finden und was sie verdienen. Wieder einmal müssen Hengdian und seine Bewohner neue Wege finden.

    [{icon:bilibili} Dreißig Jahre Hengdian: 100.000 Statisten, die halbe Film- und Fernsehbranche und das Auf und Ab einer Kleinstadt ↗](https://www.bilibili.com/video/BV1STUfzpEX4)

> [!POEM]
> Ich schluckte einen Mond aus Eisen
> Sie nennen ihn eine Schraube
> Ich schluckte Fabrikabwässer, Kündigungen auf Bestellung
> All die Jugend, gebeugt vor den Maschinen, starb viel zu früh
> Ich schluckte die Hetze, schluckte die Heimatlosigkeit
> schluckte die Fußgängerbrücken, schluckte ein verrostetes Leben
> Ich kann nichts mehr schlucken
> Alles, was ich je geschluckt habe,
> bricht mir jetzt in einem Schwall aus der Kehle
> und legt sich als Gedicht der Schande über mein Land
>
> —— Xu Lizhi (许立志), „Ich schluckte einen Mond aus Eisen“
> Geschrieben am 19. Dezember 2013

### Ende 5: Die Sowjetunion – vom Zerfall des Alltags bis zum Ende eines Imperiums

In diesem Ende habe ich festgehalten, was mich nach dem Video [{icon:youtube-1} Sieben Vorzeichen des Zerfalls der Sowjetunion ↗](https://www.youtube.com/watch?v=vt-DQsFtYeY) noch beschäftigt hat. Eine weitere Anregung gab mir die Reportage von BBC News Chinese [{icon:bbc-news} „An Land kommen“: Millionen chinesischer Hochschulabsolventen auf Jobsuche ↗](https://www.youtube.com/watch?v=4QO1Io4IrOE).

Als ich den Titel des vorigen Endes noch einmal las, „Wir alle haben eine strahlende Zukunft vor uns“, blieb ich am Wort „wir“ hängen. Wer für Brot ansteht oder auf eine Antwort auf seine Bewerbung wartet – fühlt sich so jemand von diesem Versprechen mitgemeint?

Die Sowjetunion zerfiel nicht über Nacht. Im Alltag merkten die Menschen nach und nach, dass der Staat immer weniger in der Lage war, seine Aufgaben zu erfüllen.

1. **Selbst wer Schlange stand, ging oft leer aus.** Um 1989 waren Lebensmittel und andere Dinge des täglichen Bedarfs so knapp, dass man selbst nach stundenlangem Warten mit leeren Händen nach Hause kommen konnte. Immer mehr Menschen wichen auf den Schwarzmarkt aus. Ihre Geduld mit dem System schwand.
2. **Die Witze nahmen das ganze System aufs Korn.** Die Menschen machten sich nicht mehr nur über einzelne Funktionäre lustig. Mit trockenem Humor brachten sie ihre Enttäuschung über die Absurdität des Systems zum Ausdruck.
3. **Aus „wir“ wurde „die da oben“.** Wenn die Leute unter sich waren, sprachen sie immer häufiger von „denen“, wenn sie die Staatsführung meinten. Das Gefühl der Zusammengehörigkeit bröckelte.
4. **Die Jugend wollte nicht mehr mitmachen.** Immer mehr junge Menschen lernten Fremdsprachen und suchten nach Wegen, das Land zu verlassen. Auch kam es häufiger vor, dass sie sich dem Wehrdienst entzogen oder ihren Lebensunterhalt auf dem Schwarzmarkt verdienten. Viele hatten den Glauben an die Zukunft des Landes verloren.
5. **Die Eliten brachten ihre Familien und ihr Vermögen ins Ausland.** Die Kinder von Funktionären gingen ins Ausland, Angehörige kauften dort Immobilien. So wurde für alle sichtbar, dass auch die Mächtigen für ihre Zukunft andere Pläne schmiedeten.
6. **Die staatliche Propaganda verlor ihre Glaubwürdigkeit.** Das Fernsehen sendete weiter, die Zeitungen erschienen wie zuvor, doch immer weniger Menschen glaubten den offiziellen Verlautbarungen. Wie sehr die Propaganda an Einfluss verloren hatte, zeigte sich am Erfolg von Sendungen, die Tabuthemen offen ansprachen.
7. **Die Angst hielt die Menschen nicht länger zurück.** 1989 bildete sich eine riesige Menschenkette quer durch das Baltikum. 1990 waren in Leningrad Transparente zu sehen, auf denen stand: „So können wir nicht weiterleben.“ Immer mehr Menschen waren bereit, öffentlich Widerspruch zu äußern.

Hinter diesen Anzeichen stand eine Staatsführung, die Erklärungen schuldig blieb, Fehler leugnete und in Schulbüchern Teile der Geschichte verschwieg. Sie schürte Hass und predigte Vaterlandsliebe, während die Gesellschaft von Ungerechtigkeit geprägt war. Die Mächtigen bekannten sich lautstark zum Vaterland, schickten aber ihre Kinder ins Ausland und verlagerten ihr Vermögen dorthin. Die Kluft zwischen Worten und Taten untergrub das Vertrauen der Bevölkerung weiter. Japans Angriffskrieg gegen China hatte seine Wurzeln im militaristischen Expansionsstreben und im Kampf um Ressourcen und Einflusssphären. Hasspropaganda lieferte den Vorwand, die Bevölkerung für den Angriff zu mobilisieren. Als es 1989 in der DDR zu Demonstrationen kam, griff die Sowjetunion nicht rechtzeitig mit Truppen ein. Auch als im August 1991 die Menschen in Moskau auf die Straße gingen, schoss die Armee nicht auf breiter Front auf die Demonstrierenden.

Am 25. Dezember 1991 wurde über dem Kreml die sowjetische Flagge eingeholt. Für viele Menschen war die Sowjetunion schon längst in ihrem Alltag zerfallen, in dem es am Nötigsten fehlte, das Vertrauen schwand und die Vorstellung einer gemeinsamen Zukunft verblasste.

Der Zerfall der Sowjetunion veränderte die Gestalt des Staates, aber das Leben der Menschen änderte sich nicht über Nacht von Grund auf. In Russland etwa schossen während des wirtschaftlichen Umbruchs die Preise in die Höhe, Ersparnisse verloren an Wert, Arbeitslosigkeit und Armut nahmen zu. Durch die Privatisierung des Staatsvermögens konzentrierte sich der Reichtum rasch in wenigen Händen. Die Oligarchen stiegen auf. Noch immer standen Menschen ganz unten in der Gesellschaft, und die vielen Ungerechtigkeiten verschwanden nicht mit dem alten System.

2022 begann Russland seine groß angelegte Invasion der Ukraine. Wieder kostete der Krieg gewöhnliche Menschen in beiden Ländern das Leben, verletzte viele und bedrohte ihre Existenzgrundlage.

<img src="cyberpunk2027/figures/endings/kremlin-flags.jpg" alt="Zwei Nachtaufnahmen neben einem Kremlturm: Links ist die rote Sowjetflagge fast ganz eingeholt, rechts weht die russische Trikolore an der Mastspitze" />
<figcaption>Am 25. Dezember 1991 wurde die sowjetische Flagge eingeholt (links) und die russische Trikolore gehisst (rechts).<br>Fotos: Alexei Boizow (APN) · [Interview von MIR 24 mit dem Fotografen (auf Russisch, bei Rambler) ↗](https://news.rambler.ru/other/41483019-proschay-sssr-kak-byl-spuschen-glavnyy-flag-sverhderzhavy/)</figcaption>

### Epilog: Wenn die Zukunft zum Alltag wird

Die Klassengesellschaft bleibt im Kern immer dieselbe. Was sich ändert, ist vor allem die Gestalt, in der sie uns begegnet.

In den 1970er-Jahren erschütterten zwei Ölkrisen und die Stagflation den Glauben an den Fortbestand des Nachkriegswohlstands. Der Neoliberalismus gewann politisch an Boden, die Logik des Marktes erfasste immer mehr Lebensbereiche und der Einfluss der Unternehmen wuchs. Japans rasanter wirtschaftlicher Aufstieg schürte in den USA die Sorge um die Wettbewerbsfähigkeit der eigenen Industrie. Fortschritte in der Computer- und Kommunikationstechnik läuteten das Informationszeitalter ein. Der Punk lehnte sich gegen das Establishment und jede Autorität auf. Auf diesem Boden wuchsen die Zweifel an der Zukunft, die der Technikoptimismus des »Goldenen Zeitalters« versprochen hatte, und schließlich die Auflehnung dagegen.

Als der Cyberpunk aufkam, gab es die Sowjetunion noch, der Kalte Krieg war noch nicht vorbei. Doch der Albtraum, vor dem der Cyberpunk warnte, entsprang vor allem dem Kapitalismus selbst, in dem Kapital, Technik und Macht außer Kontrolle gerieten. Dieses Ungeheuer hatte viele Namen und viele Gesichter: den Technofeudalismus, in dem Plattformen ihr Territorium abzäunen und für Daten Pacht kassieren; den Biokapitalismus, der Gene und Körper mit Preisschildern versieht und das Leben zum Vermögenswert macht; den Überwachungskapitalismus, der unablässig unsere Aufmerksamkeit abschöpft und unser Verhalten auswertet; den bürokratischen Kapitalismus, in dem staatlich geschaffene Monopole und die Ausnutzung von Amtsmacht zur eigenen Bereicherung ineinandergreifen; und den Staatskapitalismus, in dem der Staat selbst das Kapital besitzt und dessen Akkumulation lenkt.

So unterschiedlich die Bezeichnungen sind, in ihrer Funktionsweise gibt es Gemeinsamkeiten. Technik, Leben und öffentliche Gewalt können allesamt in eine Maschinerie geraten, die Kapital anhäuft und Renten abschöpft. Die Sowjetunion steht heute in den Geschichtsbüchern. Wir aber rasen in vieler Hinsicht auf die düstere Zukunft zu, die der Cyberpunk entworfen hat.

In »Überwachen und Strafen« untersucht Michel Foucault das Panopticon, einen Gefängnisentwurf von Jeremy Bentham. Die Gefangenen können jederzeit beobachtet werden, ohne je sicher zu wissen, ob ihnen gerade jemand zusieht. Die Überwachung kommt deshalb ohne ständigen direkten Zwang aus. Mit der Zeit verinnerlichen die Gefangenen den Blick von außen und passen ihr Verhalten von sich aus an. Den Mechanismus der Disziplinierung, den Foucault hier beschreibt, findet er auch in Schulen, Fabriken, Krankenhäusern und Behörden wieder. Die Anordnung der Räume, die Maßstäbe für Beurteilungen, die Aktenführung und die tägliche Aufsicht formen Menschen, die sich beobachten, vergleichen und verwalten lassen.

Heute verleihen digitale Datenspuren und algorithmische Bewertungen diesem Mechanismus neue Formen. Überwachung ist rund um die Uhr möglich, Aufzeichnungen lassen sich lange aufbewahren und Verhalten lässt sich leichter vorhersagen, einordnen und korrigieren. Disziplinierung und Kapitalakkumulation folgen nicht derselben Logik, können einander aber verstärken. Die eine macht Menschen sichtbar, vergleichbar und steuerbar. Die andere kann diese Messbarkeit in Gewinn, Effizienz und Kontrolle umsetzen. Die Mauern des Panopticons sind nicht überall zu sehen. Unser Leben aber könnte immer durchsichtiger werden.

Während Foucault zeigt, wie Macht durch Überwachung und Disziplinierung unser Verhalten prägt, rückt Jean-Paul Sartre in »Das Sein und das Nichts« eine andere Frage in den Blick: Wie geht der Einzelne mit seiner eigenen Situation um? Sartre fasst die menschliche Existenz in der Formel »Die Existenz geht dem Wesen voraus« zusammen. Wer wir sind und welchen Sinn unser Leben hat, steht nicht im Voraus fest, sondern bildet sich erst im Laufe unseres Lebens heraus. Freiheit verwirklicht sich immer in einer konkreten Situation. Die Mittel, über die wir verfügen, die Institutionen und die Machtverhältnisse setzen uns Grenzen. Diese Grenzen anzuerkennen heißt nicht, dass unsere Verantwortung oder unser Handlungsspielraum damit verschwinden. Der Cyberpunk wirft hier eine Frage nach der Subjektivität auf: Wenn Institutionen, Algorithmen und gesellschaftliche Urteile uns fortwährend einordnen, unser Verhalten vorhersagen und uns die Wahlmöglichkeiten vorgeben, bleibt uns dann noch Raum, uns selbst zu verstehen, uns ein eigenes Urteil zu bilden und uns andere Möglichkeiten vorzustellen?

Diese Entwicklung zeigt sich nicht immer in Gestalt von Großkonzernen, lückenloser Überwachung oder Hightech-Monopolen. Sie kann sich auch in alltägliche Abläufe und zwischenmenschliche Beziehungen einschleichen. Wie werden Mittel verteilt, wie wird Arbeit gemessen? Auf wen wird Verantwortung abgewälzt, wessen Bedürfnisse haben Vorrang? Wo Effizienz, Ertrag, Kontrolle und Risikomanagement den Ausschlag geben, wird ein Mensch leicht auf eine Kennzahl, einen Kostenfaktor oder einen Verwaltungsfall reduziert.

So können politische Standpunkte und Interessen wissenschaftliche Debatten lenken. Politische Entscheidungen werden der Lebenslage einzelner Menschen mitunter kaum gerecht. Gewinnstreben kann die langfristige Verantwortung von Unternehmen verdrängen, und bei der Durchsetzung des Rechts können Fairness und Verfahrensregeln auf der Strecke bleiben. Der Arbeitsdruck in Bildung und Gesundheitswesen zehrt an der Geduld der Beschäftigten und kann ihre Bereitschaft zu helfen schwächen. Verändert sich eine enge Beziehung, können gemeinsame Erinnerungen verblassen. Und manchem jungen Menschen fällt es angesichts der Zwänge der Gegenwart und der Ungewissheit von morgen immer schwerer, sich verschiedene Möglichkeiten für die eigene Zukunft auszumalen.

Diese Situationen unterscheiden sich und lassen sich nicht unbedingt auf eine einzige Ursache zurückführen. Gemeinsam machen sie auf etwas aufmerksam: Je weiter Institutionen und Technik in unser Leben vordringen, desto eher können unsere Würde, unsere Zeit, unsere Beziehungen und das Gefühl, eine Zukunft zu haben, nach und nach mächtigeren Interessen weichen. Vielleicht wollte der Cyberpunk gerade davor warnen, wie ein Wandel in den großen Machtstrukturen bis in das Leben jedes Einzelnen hineinreicht. Er hinterlässt uns eine Frage: Bleibt uns in einer Welt, in der wir beobachtet, in Zahlen erfasst und verplant werden, noch Raum, selbst zu wählen und andere Möglichkeiten zu schaffen?

> [!AUTHOR-NOTE]
> Mehr als vierzig Jahre später liest sich Cyberpunk heute weniger wie Science-Fiction als wie eine Reportage.
>
> — Geschrieben am 31. Dezember 2026

### Danksagung

Night City ist erfunden. Doch die Menschen, die durch die Straßen unserer Städte eilen, leben mitten unter uns.

Mein herzlicher Dank gilt CD PROJEKT RED (CDPR), dem Animationsstudio TRIGGER, allen Musikerinnen und Musikern und allen, die hinter den Kulissen an Cyberpunk 2077 und Cyberpunk: Edgerunners mitgewirkt haben. Danke, dass ihr uns mit nach Night City genommen und dafür gesorgt habt, dass uns die ganz normalen Menschen in Erinnerung bleiben, die dort im Neonlicht leben.

Cyberpunk 2027 ist ein inoffizielles Fanprojekt, das auf dem Spiel und der Serie basiert. Für dieses Spezial habe ich mir aus beiden Werken Bilder, Musik und einzelne Elemente ihrer gemeinsamen Welt geliehen. Die Geschichten aus Night City sind mein Ausgangspunkt, um von der Wirklichkeit zu erzählen, wie ich sie sehe. Ich danke auch allen, die den Alltag mit der Kamera festhalten und ihn in Worte fassen. Erst diese Bilder und Texte, verstreut bis in die hintersten Winkel des Internets, haben es uns ermöglicht, aus der Welt des Cyberpunk herauszutreten und David und Lucy im wirklichen Leben zu begegnen.

Einige der Bilder und animierten Grafiken in diesem Spezial stammen aus dem Internet. Weil sie vielfach weiterverbreitet wurden oder Angaben zur Erstveröffentlichung fehlen, konnte ich bei manchen noch nicht klären, wer sie geschaffen hat und wo sie zuerst erschienen sind. Bekannte Quellen habe ich nach Möglichkeit angegeben. Ich danke allen, die diese Werke geschaffen haben. Die in diesem Spezial geäußerten Ansichten sind meine eigenen. Ich spreche weder für die Schöpfer der Originalwerke noch für die jeweiligen Rechteinhaber.

Die Urheber- und Markenrechte an Werken Dritter liegen bei den jeweiligen Rechteinhabern und sind von der MIT-Lizenz dieses Projekts nicht erfasst. Wenn Sie eines dieser Werke geschaffen haben, die Rechte daran besitzen oder die ursprüngliche Quelle kennen, schreiben Sie mir bitte eine [E-Mail](mailto:hoochanlon@outlook.com). Ich werde Ihre Angaben umgehend prüfen und den Urhebervermerk ergänzen, die Quelle berichtigen oder das betreffende Material entfernen.
