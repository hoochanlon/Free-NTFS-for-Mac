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

Unter **Status und Hinweise** steuern Sie die **Hinweise in der Dynamic Island** oben im Hauptfenster. **Abbrüche in der Dynamic Island anzeigen** ist standardmäßig aus und zeigt nur bei aktivierten Hinweisen kurz an, welcher Vorgang abgebrochen wurde. **Fortschrittsring in der Menüleiste** (standardmäßig an) und **Dynamische Statusanzeige in der Menüleiste** lassen sich getrennt einstellen.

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
> ![16+](images/cyberpunk2027/ratings/rating-16-plus.svg)
> ![Gewalt](images/cyberpunk2027/ratings/rating-violence.svg)
> ![Blut](images/cyberpunk2027/ratings/rating-blood.svg)
> ![Sexuelle Anspielungen](images/cyberpunk2027/ratings/rating-sexual-themes.svg)
> ![Vulgäre Sprache](images/cyberpunk2027/ratings/rating-bad-language.svg)
> ![Psychische Krisen](images/cyberpunk2027/ratings/rating-distress.svg)
> ![Substanzmissbrauch](images/cyberpunk2027/ratings/rating-substances.svg)
> ![Schnelle Lichtblitze](images/cyberpunk2027/ratings/rating-flashing-lights.svg)
>
> Dieses Kapitel enthält blutige Gewaltszenen, Schilderungen von Todesfällen, sexuelle Anspielungen und vulgäre Sprache. Es geht auch um psychische Zusammenbrüche und den Missbrauch von Suchtmitteln. Zudem gibt es Andeutungen von Suizid. Diese Inhalte können belastend sein.
>
> Warnung bei Lichtempfindlichkeit
> In einigen Szenen folgen Lichtblitze schnell aufeinander. Wenn Sie empfindlich auf Lichtreize reagieren, sehen Sie sich diese Szenen bitte nur mit Vorsicht an.
>
> Empfohlen ab 16 Jahren.

### Mit dem Cyberauge den Hintergrund ändern

Klicken Sie in der oberen Symbolleiste auf {icon:cyber-eye} **Cyberauge**, um die **Hintergrundeinstellungen** zu öffnen. Um diesen Skin anzuwenden, wählen Sie unter **Mitgelieferte Hintergründe** die Nachtansicht aus, die in der Abbildung unten blau umrahmt ist. Wenn Sie ein eigenes Bild oder Video als Hintergrund verwenden möchten, klicken Sie auf **Bild oder Video hinzufügen**.

![](images/cyberpunk2027/figures/2027-01.jpg)
<figcaption>Die Hintergrundbilder früherer Versionen stammen aus einem Video von [{icon:bilibili} @保安队长叶大宝 ↗](https://www.bilibili.com/video/BV1pSkmzYE1e) und den Kommentaren dazu.</figcaption>

### Radio Night City (ニガテ) <!-- toc: Radio Night City -->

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

### SAMURAI: Die Hannya-Maske und die Wut der Straße <!-- toc: SAMURAI -->

<!-- flashback-carousel -->
<img src="images/cyberpunk2027/figures/2027-02.jpg" alt="Eine Dämonenmaske brüllt in den Flammen: Night Citys ewig brennendes Rocktotem" />
<img src="images/cyberpunk2027/figures/2027-03.jpg" alt="Die Seele des Rock im Schatten: Eine Zigarette glüht auf. Still wartet das Mikro auf den Schrei, der gleich losbricht." />
<img src="images/cyberpunk2027/figures/2027-04.jpg" alt="Ein Sprung über der Bühne: Zwischen Scheinwerfern und Menschenmeer entfacht eine Silhouette die ganze Wildheit von Night City." />
<img src="images/cyberpunk2027/figures/2027-05.jpg" alt="Eine Umarmung im Neonlicht: Zärtlichkeit in kühlen Farben, flüchtig und doch echt in dieser grausamen Stadt." />
<img src="images/cyberpunk2027/figures/2027-06.jpg" alt="Verschlungene Hände: Finger schließen sich fest um die Handgelenke. Türkisblau, Rosa und Violett verschmelzen. Mit leisem Stöhnen und raschem Atem wächst das Verlangen." />
<figcaption>1: SAMURAI-Logo aus Cyberpunk 2077 · 2–5: Cyberpunk: Night City Stories</figcaption>

**Das Zeichen des Widerstands der Rockerboys.** SAMURAI war die Chromerock-Band von Johnny Silverhand. Ihre Waffe war die Musik. Damit stellten sie sich Megakonzernen wie Arasaka und Militech entgegen, die Menschen ausbeuteten und ihnen ihre Menschlichkeit nahmen. Die Maske stand einst für das, was die Konzerne am meisten fürchteten: dass sich die ganz unten gegen das System auflehnen.

**Fleisch und Metall, halb Dämon, halb Chrom.** Um Cyberware einzusetzen, schneidet man Körper auf und baut sie um, bis Mensch und Maschine kaum noch zu unterscheiden sind. Für die einfachen Leute in Night City ist das Alltag. Nicht einmal der eigene Körper gehört einem noch ganz.

**Die Ironie der Rebellion als Ware.** Jahrzehnte nach der Auflösung der Band prangt das einst so radikale Logo auf Jacken und Fanartikeln, die millionenfach vom Band laufen. Ein klassisches Motiv des Cyberpunk: Der Kapitalismus schluckt selbst den Geist der Rebellion und verkauft ihn uns zurück.

**Aus dem Zeichen des Widerstands wird ein Markenetikett.** Doch der Geist derer, die am Rand leben, gehört weder den Eliten noch den Konzernen. Er gehört der Straße, den Schrottsammlern und den Edgerunnern, die außerhalb des Gesetzes leben. Sie lassen sich von keinem Konzern zähmen. Lieber sind sie Dämonen als gehorsame Samurai.

### David und Lucy im echten Leben

In Night City hat David ein Sandevistan. Im echten Leben hat er nur ein E-Bike und einen Countdown, der ihm bei jeder Lieferung im Nacken sitzt.

In Night City träumt Lucy davon, dieser Stadt zu entkommen. Im echten Leben hofft sie vielleicht nur, dass ihre Schicht heute etwas früher endet und ihre schmerzenden Beine und Füße den Heimweg zu ihrem gemieteten Zimmer noch schaffen.

Mögen David und Lucy es in dieser Welt gemeinsam bis zum Mond schaffen.

<!-- image-row -->
![](images/cyberpunk2027/figures/2027-07.jpg)
![](images/cyberpunk2027/figures/2027-08.gif)
![](images/cyberpunk2027/figures/2027-09.jpg)

> [!CHAT-LEFT] David: Lucy, sobald ich diese Bestellung ausgeliefert habe, besorg ich uns eine Wohnung in Country Garden.
> [!CHAT-RIGHT] Lucy: David, schalt erst mal die automatische Auftragsannahme aus.
> [!CHAT-SYSTEM] System: Sie haben eine neue Essensbestellung. Bitte bearbeiten Sie sie umgehend.

<!-- image-row -->
![](images/cyberpunk2027/figures/2027-10.jpg)
![](images/cyberpunk2027/figures/2027-11.jpg)
![](images/cyberpunk2027/figures/2027-12.jpg)

![](images/cyberpunk2027/figures/2027-13.jpg)

### Cyberpsychose in der Leistungsgesellschaft
<!-- glitch-heading: Cyberpsychose; collapse: Leistungsgesellschaft; heartbeat: in -->

<!-- glitch-keywords -->
Atemnot, Verzweiflung, Zusammenbruch, Wahnsinn, Rampenlicht, Cyberpsychose, wahllose Gewalt – Töte! Töte! Töte!

> [!CHAT-GLITCH-LEFT] @#$%^&*+(!<br>Brich dein Schweigen. Auch das rettet mich.<br>Bitte rette mich nicht mehr. Leg mich nicht fest.<br>Das ist nichts. Du wirst es verstehen.<br>!?@#￥%&×
> [!CHAT-GLITCH-RIGHT] !?@#￥%&×<br>Ich bin nicht kaputt! Ich kann noch arbeiten!<br>KPIs! Überstunden! Mehr! Mehr!<br>Noch ’ne Dose Koffein, noch ’nen Zug Nikotin!<br>Hahaha… Bin ich diesmal ganz oben?<br>Halt still… Um dein Gesicht ist so ein verdammter roter Rahmen!<br>Überall! Überall! Überall!<br>…Mama? Was machst du denn hier?<br>Meine Mutter ist… Wer bin ich?....AAAAH<br>.......

<!-- shatter: Wir präsentieren | Träume | zerbrechen | Die Stadt | der Illusionen -->
Wir präsentieren: Die Stadt der Illusionen, in der Träume zerbrechen

![](images/cyberpunk2027/figures/2027-14.jpg)
<figcaption>Screenshot aus Cyberpunk 2077, 2020. Bildquelle: CD Projekt Red</figcaption>

Night City, wie wir es in Cyberpunk: Edgerunners sehen, ist keine Fantasie von einer fernen Zukunft. Es ist ein Bild unserer Wirklichkeit, das die Logik des Spätkapitalismus auf die Spitze treibt. Für Fredric Jameson war der Cyberpunk gerade deshalb der höchste literarische Ausdruck des Spätkapitalismus, weil er dem Leben alles Heilige nimmt. Gloria ist eine ganz gewöhnliche Frau. Sie schuftet bis zum Umfallen, damit ihr Sohn zur Schule gehen kann. Bei einem Autounfall wird sie schwer verletzt. Die Einsatzkräfte von Trauma Team sind vor Ort, helfen ihr aber nicht, weil sie kein Abo hat. Später erliegt sie im Krankenhaus ihren Verletzungen. Selbst ihre Asche kommt aus einem Selbstbedienungskrematorium. Kaum ist sie tot, sperrt das System ihre Konten für Miete, Strom und Wasser. Was von einem Menschen bleibt, ist eine Summe aus Rechnungen und Mahnungen. Der Kapitalismus überschreitet schließlich sogar die Grenzen des Körpers und tritt in die Phase des „Biokapitalismus“ ein. Auf dem Arbeitsmarkt gilt ein rein organischer Körper schon fast als Behinderung. Organe und Nerven sind Bauteile, die man ausbauen und durch leistungsfähigere ersetzen kann. Als David sich militärische Cyberware einsetzen lässt, verpfändet er sein zentrales Nervensystem und die Jahre, die ihm noch bleiben. Für einen kurzen Vorsprung vor der Konkurrenz nimmt er einen Vorschuss auf sein Leben. Allein um weiterzuleben, muss man sich verkaufen, und der Vertrag ist unkündbar.

Die öffentliche Gewalt hat sich vollständig zurückgezogen. An ihre Stelle sind Megakonzerne wie Arasaka und Militech getreten, die eine neue Feudalordnung errichtet haben. Sie unterhalten Privatarmeen und genießen extraterritoriale Rechte. Was das NCPD und Trauma Team für einen tun, hängt vom gebuchten Tarif ab. Wer ganz unten lebt, ist in diesem System von vornherein als Schwund einkalkuliert. Eine Rettung lohnt sich nicht. Die vertikale Gliederung der Stadt zementiert die Klassentrennung. Unten sieht man nie die Sonne, ernährt sich von synthetischen Lebensmitteln und geht vor Querschlägern in Deckung. Oben gibt es Sonnenlicht, echtes Fleisch und Technik, die das Leben verlängert. Wer will, kann sogar auf den Mond fliehen. Auch den Zugang zu Bildung regelt der Preis der vorgeschriebenen Hardware. Ein Kind aus armen Verhältnissen zahlt selbst für einen raubkopierten Chip einen bitteren Preis. Wer sich aus eigener Kraft hocharbeiten will, richtet sich nur zugrunde. Dreimal kommt David dem Arasaka Tower nahe. Am Ende zermalmen ihn die Truppen des Konzerns mühelos. Der Weg nach oben war längst versperrt.

Der Kreis schließt sich, indem das System die Menschen dazu bringt, sich selbst auszubeuten, ihre Sinne betäubt und sich sogar ihren Widerstand zunutze macht. Offiziell gilt Cyberpsychose als Erkrankung des Einzelnen. Tatsächlich ist sie die Folge davon, dass man sich im Kampf ums Überleben völlig verausgaben muss. David lässt sich aus freien Stücken immer mehr Cyberware einbauen und spritzt sich Immunsuppressiva, nur um nicht aus dem Rennen zu fliegen. Als er schließlich zusammenbricht, verpasst man ihm einen Stempel und beseitigt ihn. In der „Leistungsgesellschaft“, wie Byung-Chul Han sie beschreibt, beutet niemand einen so gnadenlos aus wie man selbst. Braindances betäuben die Wut mit einem billigen Dopaminkick. Das Ticket zum Mond macht die Flucht selbst zur Ware. Die Edgerunner wirken wie Rebellen, doch für die Fixer, die den Dreck der Konzerne wegräumen, sind sie bloß Verschleißmaterial. Selbst die Legenden, die man sich über sie erzählt, verleibt das Kapital seiner Wertschöpfungskette ein. In der Datenbank des Konzerns ist der Kampf, in dem David sein Leben verbrennt, nur noch ein Satz abrufbarer Testdaten. Ein letzter Rest Menschlichkeit entzieht sich dieser kalten Rechnung: Lucy wünscht sich, dass David weiterlebt und es ihm gut geht. David entscheidet sich, ihr die Chance zum Weiterleben zu lassen. Das lässt sich weder messen noch in Geld umrechnen. Die Grausamkeit von Night City trifft uns so sehr, weil wir in der Überzeichnung unseren eigenen Alltag erkennen: ausgelaugte Körper, Kaffee und Schlaftabletten, von Algorithmen vergebene Gelegenheitsjobs, Kurzvideos, durch die wir bis zum Morgengrauen scrollen. Die Zukunft ist schon da. Sie ist nur ungleich verteilt.

> [!CHAT-GLITCH] Ein Hinweis von Kang Tao: Schenken Sie den negativen Berichten, die ausländische Mächte über unser Unternehmen verbreiten, keinen Glauben! Eine Überprüfung hat ergeben, dass es sich dabei um nichts als Gerüchte handelt!

### Moderne Zeiten und Cyberpunk

Wenn Arbeit nur noch dem Überleben dient, entfremdet sie den Menschen seinem Gattungswesen. Sie quält den Körper und zermürbt den Geist. Solche Arbeit ist nicht freiwillig, sondern erzwungen. Menschen aus Fleisch und Blut müssen sich den abstrakten Vorgaben des Produktionsprozesses unterwerfen: Läuft die Maschine schneller, müssen auch die Arbeiter schneller arbeiten. Der Mensch wird zum Rädchen im Getriebe, zum bloßen Anhängsel der Maschine. Für die Kapitalisten zählt bei der Beurteilung der Arbeit einzig und allein, wie viel in einer bestimmten Zeit geleistet wird. So führt die Entfremdung der Arbeit zur Entfremdung des Menschen.

Die Arbeiter werden nicht nur wie beliebig austauschbares Verbrauchsmaterial behandelt, sondern auch wie Lämmer, die man zur Schlachtbank führt. Vom gewaltigen Räderwerk des Kapitalismus angetrieben, werden sie zu Produktionsmitteln degradiert, zu Werkzeugen, mit denen die Kapitalisten in einer auf Privateigentum beruhenden Wirtschaftsordnung Geld verdienen. Genau von diesem Konflikt zwischen der Privatwirtschaft und dem menschlichen Streben nach Glück im Industriezeitalter handelt der Film „Moderne Zeiten“. Chaplins Tramp verliert den Verstand, schlägt die Fabrik kurz und klein, stellt die bestehende Ordnung auf den Kopf und lächelt zum ersten Mal seit Langem wieder. In diesem Augenblick weiß man plötzlich nicht mehr, wer hier eigentlich Mensch ist.

<img src="images/cyberpunk2027/figures/2027-15.jpg" alt="Szenenbild aus „Moderne Zeiten“" />
<figcaption>In „Moderne Zeiten“ (1936) gerät der von Charlie Chaplin gespielte Tramp zwischen die Zahnräder einer Maschine.</figcaption>

K hat gerade seine virtuelle Gefährtin Joi verloren. In einem riesigen Werbehologramm beugt sich Joi zu ihm hinunter und nennt ihn „Joe“. Er hatte geglaubt, sie hätte diesen Namen nur für ihn ausgesucht. Menschen haben Ks Körper geschaffen, ihm seine Erinnerungen eingepflanzt und sogar die Frau programmiert, die ihm am nächsten stand. Vielleicht ist selbst dieser Name, den er für ein Zeichen von Jois Liebe hielt, eine Lüge. K tut die Arbeit, die Menschen nicht tun wollen, und erträgt ihre Bosheit und Verachtung. Doch in diesen letzten Augenblicken meines Lebens ist der Schnee, der mir ins Gesicht fällt, echt. Was ich fühle, ist echt. Ich bin wirklich ich selbst.

<img src="images/cyberpunk2027/figures/2027-16.jpg" alt="Blade Runner K" />
<figcaption>In „Blade Runner 2049“ (2017) erkennt K in einem Werbehologramm das Gesicht seiner verstorbenen Geliebten Joi wieder.</figcaption>

<!-- reveal-on-hover -->
Was könnte beweisen, dass ich wirklich lebe? Was bedeutet mir diese Welt, und was bedeute ich ihr? Welchen Sinn hat es überhaupt, »ich« zu sein?

### Edgerunner David Martinez

#### Davids Leben

David Martinez wollte nie über Night City herrschen. Nicht einen Augenblick lang. Nachdem seine Mom an den Folgen eines Autounfalls gestorben war, biss er die Zähne zusammen und ließ sich ein Sandevistan in die Wirbelsäule rammen. Anfangs wollte er nur die Miete bezahlen. Später riskierte er bei einem gefährlichen Auftrag nach dem anderen sein Leben, nur um genug Geld für ein Ticket zum Mond zusammenzukratzen – für Lucy, das Mädchen, das er liebte. Er glaubte, wenn er nur schnell genug rannte, genug einsteckte und sich die teuerste Ausrüstung einbauen ließ, könnte er sich aus eigener Kraft in dieser Stadt halten, die Menschen bei lebendigem Leib verschlang.

Doch erst ganz am Ende, als Adam Smasher ihn auf dem Dach des Arasaka Towers zermalmte, begriff er: Auf dieser Rennstrecke sind schon die Regeln so angelegt, dass man immer schneller werden muss, ohne Ende. Wer da als gewöhnlicher Mensch versucht, das Spiel zu gewinnen, indem er seinen Körper über dessen Grenzen treibt, lässt sich auf ein Glücksspiel ein, bei dem von Anfang an feststeht, dass er alles verlieren wird.

In Night City gibt es keine lebenden Legenden. Am Ende steht der Name jeder Legende auf der Getränkekarte des Afterlife. Ein Cocktail, den sich irgendwer auf der Durchreise bestellt und Schluck für Schluck trinkt.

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
<figcaption>Quellen und Danksagung[^david-grid]</figcaption>

[^david-grid]: Alle Anime-Standbilder stammen aus Cyberpunk: Edgerunners.

    Das Gedicht im Bild stammt von [@不世出的作词家](https://space.bilibili.com/398389415).

    Einige Bilder stammen von [{icon:bilibili} @小克莱哟 ↗](https://space.bilibili.com/360245186) auf Bilibili.

    Weitere Bilder haben Zuschauer in den Kommentaren zu diesen Videos geteilt:
    [{icon:bilibili} 《赛博朋克：大卫，你太依赖“使俺胃舒坦”了》 ↗](https://www.bilibili.com/video/BV1A3yNzjEVt)
    [{icon:bilibili} 《夜之城没有活着的传奇单王》 ↗](https://www.bilibili.com/video/BV1AEk6zrEiP)

#### Auf die jüngste Legende von Night City

David vertrug kaum Alkohol. Kohlensäure mochte er auch nicht. Und ausgerechnet in dem Cocktail, der im Afterlife seinen Namen trägt, steckt Wodka, wie Maine ihn liebte, und Limo, wie Lucy sie gern trank.

Und wo bleibt David?

David war das Glas. Sein ganzes kurzes Leben lang war es bis zum Rand mit den Träumen anderer gefüllt.

<img src="images/cyberpunk2027/Lucy and David/David Martinez/2076-1.jpg" data-crossfade="images/cyberpunk2027/Lucy and David/David Martinez/2076-2.jpg" alt="Der Cocktail „David Martinez“ und David von hinten" />
<figcaption>Im Glas ein „David Martinez“, im grünen Licht seine Silhouette, als er sein Sandevistan aktiviert. (Cocktailbild mit Manus erstellt.)<br>[{icon:bilibili} 《赛博朋克：边缘行者》官方 MV ↗](https://www.bilibili.com/video/BV1LB4y1E7iD) (BGM: I Really Want to Stay At Your House)</figcaption>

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

<img src="images/cyberpunk2027/Lucy and David/I really want to stay at your house/2076-1.jpg" data-crossfade="images/cyberpunk2027/Lucy and David/I really want to stay at your house/2076-2.jpg | images/cyberpunk2027/Lucy and David/I really want to stay at your house/2076-3.jpg" alt="Lucy und David im Braindance auf dem Mond, ihr Kuss im Mondlicht vor dem Arasaka Tower und Lucy allein auf dem Mond" />
<figcaption>Im Braindance nahm Lucy dich mit auf den Mond. Im Mondlicht vor dem Arasaka Tower holte sie dich mit einem Kuss zurück.<br>Später stand sie wirklich auf dem Mond. Die Sonne brannte genauso heiß, aber du warst nicht mehr an ihrer Seite.<br>Standbilder aus den Folgen 2 und 10 von Cyberpunk: Edgerunners.<br>[{icon:bilibili} 重看《赛博朋克：边缘行者》｜瓶子君152 ↗](https://www.bilibili.com/video/BV1xpX5BEEE7)</figcaption>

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
<img src="images/cyberpunk2027/figures/2027-26.jpg" alt="Johnny Silverhand und die Rebellen eröffnen das Feuer auf den Arasaka-Tower." />
<img src="images/cyberpunk2027/figures/2027-27.jpg" alt="In Night City leuchtet das Wort „Untergang“ heller als jeder Traum." />
<img src="images/cyberpunk2027/figures/2027-28.jpg" alt="Der Glanz der Stadt ist nur Schein, doch das Feuer, das wir entfacht haben, ist echt." />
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

<img src="images/cyberpunk2027/figures/2027-29.jpg" alt="Regenszene aus „Blade Runner 2049“" />
<figcaption>Auch die Illusion eines Regenschauers überwindet nicht die Grenze zwischen dem, was du fühlst, und dem, was ich fühle.<br>Standbild aus „Blade Runner 2049“ (2017), Regie: Denis Villeneuve.</figcaption>

### Ende 4: Wir alle haben eine strahlende Zukunft vor uns

Spät in der Nacht glänzt der Asphalt an der Kreuzung im Neonlicht.

A-Ming sitzt in dem Wagen, den er gemietet hat, um für einen Fahrdienst zu fahren. Auf dem Display zählt die App die Sekunden herunter, die ihm bleiben, um die Fahrt anzunehmen. Er starrt auf die Ziffern, wie einst Xiangzi im Hof des Rikschaverleihs auf die Deichselstangen starrte. Nur vier Stunden mehr am Tag, denkt er, dann kann er den Autokredit abbezahlen, den Rücken gerade machen und sein eigener Herr sein. Neben ihm wischt sich der alte Chen, ein Essenskurier, den Regen aus dem Gesicht. Eben noch ist er bei Gelb über die Kreuzung gehuscht. In seinem Fahrradkorb liegen zwei verpackte Mahlzeiten. Mit beiden ist er zu spät dran, für beide wird ihm der Lohn gekürzt. Wie aus alter Gewohnheit schiebt er sich die beschlagene alte Brille auf der Nase zurecht. Früher war er Büroangestellter. Noch heute sagt er sich bei jedem Auftrag im Stillen vor: „Jedem nach seiner Leistung.“ Ein wenig Würde liegt für ihn in diesen Worten.

Vor dem kleinen Laden an der Ecke bückt sich der grauhaarige Herr Zhao und drückt die Kartons flach, die er aufgelesen hat. Er trägt noch immer die ausrangierte Warnweste einer Reinigungskraft aus der Tagschicht. Er ist längst im Rentenalter, doch er wagt nicht aufzuhören. Sein Sohn zahlt noch das Haus ab, und die Medikamente seiner Frau werden immer teurer. Die Würde, die im Wort „Ruhestand“ liegt, bleibt anderen vorbehalten.

Kaum graut der Morgen, da hocken am Eingang des Arbeitsmarkts schon dicht an dicht die Tagelöhner und warten auf Arbeit, für die es noch am selben Abend Geld gibt. Niemand hält wirklich inne, um zu klagen. Die Ampel springt von Rot auf Grün. Wieder zieht sich die unsichtbare Feder auf, die den Strom der Autos und die grauen Köpfe in Bewegung setzt. Durch die Ritzen der Stadt eilt jeder seinem nächsten Morgen entgegen. Algorithmen und Rechnungen haben den Preis dafür längst festgesetzt.

<img src="images/cyberpunk2027/figures/2027-30.jpg" alt="Wir alle haben eine strahlende Zukunft vor uns" />
<figcaption>Dieses Bild wurde von Gemini auf Grundlage des Inhalts dieses Endes erstellt.</figcaption>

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

### Bildquellen und Danksagung

Night City ist fiktiv, aber die Menschen, die durch die Straßen der Stadt eilen, sind real.

Danke an alle, die das Leben mit Bildern festhalten und mit Worten ausdrücken. Diese Bilder und Texte, die über die Winkel des Internets verstreut sind, haben uns ermöglicht, den echten David und die echte Lucy jenseits der Cyberpunk-Welt zu sehen.

Ein Teil der Bilder und Animationen dieses Spezialteils wurde aus dem Internet zusammengetragen. Wegen mehrfacher Weiterveröffentlichungen oder fehlender Angaben zur ursprünglichen Veröffentlichung konnten die Urheber und ersten Quellen mancher Materialien noch nicht bestätigt werden. Bekannte Quellen sind nach Möglichkeit angegeben; allen Urhebern gilt unser Dank.

Die Urheberrechte an den betreffenden Werken Dritter liegen bei den jeweiligen Rechteinhabern und sind nicht durch die MIT-Lizenz dieses Projekts abgedeckt.

Wenn Sie Urheber, Rechteinhaber oder Kenner der ursprünglichen Quelle eines Materials sind, kontaktieren Sie mich bitte per [E-Mail](mailto:hoochanlon@outlook.com). Ich werde die Angaben prüfen, die Urheberangabe ergänzen, die Quelle korrigieren oder das Material gegebenenfalls entfernen.
