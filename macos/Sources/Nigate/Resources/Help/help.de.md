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

### Nach Updates suchen

Sie können auf drei Wegen nach einer neuen Version von Nigate suchen:

- **Menüleiste:** Wählen Sie am oberen Bildschirmrand „Nigate → Nach Updates suchen“.
- **Über:** Klicken Sie oben rechts im Hauptfenster auf {sf:info.circle} und dann auf „Nach Updates suchen“.
- **Titelleiste:** Halten Sie das **Nigate-Symbol** oben links im Hauptfenster etwa 3,5 Sekunden lang gedrückt. Wenn sich die Farbe ändert, halten Sie die Maustaste weiter gedrückt, bis die Suche beginnt. Der App-Name daneben reagiert nicht auf langes Drücken.

Nigate meldet, wenn Ihre Version aktuell ist. Ist ein Update verfügbar, lesen Sie die Versionshinweise im Update-Fenster und gehen Sie wie folgt vor:

1. Wählen Sie GitHub für den direkten Download oder GH-Proxy für den Download über einen Drittanbieter und klicken Sie auf „Update laden“. Wenn Sie die Quelle wechseln, beginnt der Download von vorn. Sie können das Fenster schließen, ohne den Download zu unterbrechen. Klicken Sie auf die Fortschrittsanzeige in der Titelleiste, um es wieder zu öffnen.
2. Nigate prüft die DMG-Datei für Ihre Ausgabe und speichert sie im Ordner „Downloads“. Mit „Image öffnen“ öffnen Sie nur das Image. Nigate wird weder beendet noch ersetzt.
3. Warten Sie, bis alle Dateiübertragungen und Datenträgervorgänge abgeschlossen sind. Beenden Sie Nigate mit `⌘Q`, sichern Sie die alte Version und ziehen Sie die neue aus dem Image in den Ordner „Programme“.

Der Abgleich mit der SHA-256-Prüfsumme von GitHub allein bestätigt nicht die Identität des Herausgebers. Die Prüfung der Release-Signatur ersetzt keine Beglaubigung durch Apple. Siehe [Apples Hinweise zum sicheren Öffnen von Apps](https://support.apple.com/de-de/102445).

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

<!-- icon-grid -->
- {sf:puzzlepiece.extension} Abhängigkeiten
- {sf:externaldrive} NTFS-Geräte
- {sf:questionmark.circle} Hilfe
- {sf:gearshape} Einstellungen

**Titelleiste**

<!-- icon-grid -->
- {sf:cup.and.saucer.fill} Ruhezustandsschutz
- {sf:lock.shield} Statusschutz
- {sf:power} Beenden
- {sf:heart.fill} Unterstützung
- {icon:cyber-eye} Cyberauge
- {sf:info.circle} Über die App
- {sf:sun.max.fill} Helles Erscheinungsbild
- {sf:moon.fill} Dunkles Erscheinungsbild

Mit jedem Klick auf die Tasse wechseln Sie zum nächsten Modus des Ruhezustandsschutzes. Halten Sie das Schildsymbol gedrückt oder ziehen Sie es, um den Statusschutz ein- oder auszuschalten.

**Statuspunkt**: der kleine Punkt neben dem Titel.

<!-- status-legend -->
- {sf:circle.fill:green} Grün: alle eingehängten Volumes mit Lese-/Schreibzugriff
- {sf:circle.fill:orange} Orange: alle eingehängten Volumes schreibgeschützt
- {sf:circle.fill:gray} Grau: nichts eingehängt (kein NTFS-Volume erkannt oder alle ausgehängt)
- {sf:circle.fill:red} Rot: fehlende Kernabhängigkeit (nur Titelleiste; das Menüleistensymbol wird dafür nicht rot)

Mehrere Zustände erscheinen in gleich breiten Segmenten von links nach rechts: grün, orange, dann grau, unabhängig von der Anzahl der Volumes. Die Einfärbung des Menüleistensymbols steht im nächsten Abschnitt.

**Geräteaktionen**

<!-- icon-grid -->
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
