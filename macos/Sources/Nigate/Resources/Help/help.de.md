# Nigate Anleitung

## Über die App und Sicherheit

Nigate ist eine native macOS-App auf Basis von Swift und SwiftUI und benötigt macOS 14 oder neuer. NTFS-Partitionen werden über die macOS-Datenträgerdienste erkannt; für den Lese-/Schreibzugriff verwendet die App MacFUSE und `ntfs-3g`.

Einhängen, Reparieren und Formatieren können die Daten auf dem Datenträger beeinflussen. Sichern Sie wichtige Dateien vorher. Trennen Sie das Gerät während einer Übertragung nicht und beenden Sie die App nicht zwangsweise. `ntfsfix` behebt nur bestimmte NTFS-Probleme und ersetzt Windows `chkdsk` nicht.

Die App deaktiviert Gatekeeper nicht und ändert keine globalen Sicherheitseinstellungen. Folgen Sie bei der Installation von MacFUSE oder einer Systemerweiterung den aktuellen macOS-Hinweisen und prüfen Sie, ob die Quelle vertrauenswürdig ist.

## Erste Schritte und Abhängigkeiten

1. Öffnen Sie **Abhängigkeiten** und wählen Sie **Abhängigkeiten prüfen**, um macOS, Xcode Command Line Tools, Homebrew, MacFUSE, `ntfs-3g` und das optionale `fswatch` zu überprüfen.
2. Für NTFS-Lese-/Schreibzugriff sind macOS 14 oder neuer, MacFUSE und `ntfs-3g` erforderlich. Zweck und Status der weiteren Komponenten werden in der Liste angezeigt.
3. **Alles installieren** richtet fehlende Xcode Command Line Tools, Homebrew, MacFUSE, `ntfs-3g` und optional `fswatch` der Reihe nach ein; Vorhandenes wird übersprungen. macOS kann ein Installationsfenster zeigen und nach dem Passwort fragen. Die MacFUSE-Systemerweiterung nur nach den macOS-Hinweisen freigeben.
4. Prüfen Sie die Abhängigkeiten nach Installation und Freigabe erneut. NTFS-Lese-/Schreibzugriff und zugehörige Aktionen sind erst möglich, wenn MacFUSE und `ntfs-3g` bereit sind. Wenn macOS die App als beschädigt blockiert oder Dateisystem- bzw. Kernel-Erweiterungen bestätigt werden müssen, lesen Sie die folgenden Abschnitte.

## Unverzichtbares Mac-Wissen

### Quarantäne nur für eine App entfernen vs Gatekeeper global deaktivieren

#### „Die Datei ist beschädigt, in den Papierkorb legen“

Weil [Apple übertragene Software hinter einem Installationsschutz hält](https://developer.apple.com/developer-id/), kann beim Start die Meldung erscheinen, die Software sei beschädigt und gehöre in den Papierkorb. Wählen Sie Abbrechen.

![](images/1.png)

Unter **App → Terminal** heben Sie die Quarantäne mit diesem Befehl auf:

```bash
xattr -cr /Applications/nigate.app
```

![](images/2.png)

Gehen Sie wie im Screenshot vor.

![](images/3.png)

#### Beliebige Quellen erlauben

Gatekeeper global deaktivieren:

```bash
sudo spctl --master-disable
```

Erscheint `Globally disabling the assessment system needs to be confirmed in System Settings.`, folgen Sie dem Screenshot.

![](images/4.png)

#### Kurzfassung

`xattr -cr`: gezielt freigeben, präzise und sicherer — behebt nur das aktuelle App-Problem. (⭐⭐⭐⭐⭐ bevorzugt)

`spctl --master-disable`: global aus, sehr hohes Risiko — das Sicherheitstor des Mac wird vollständig geöffnet. (⭐⭐⭐ nicht empfohlen, aber für IT-Fachleute nutzbar)

### Kernel-Erweiterungen von Drittanbietern zulassen

Wenn der Dialog **System Extension Blocked** erscheint, öffnen Sie in den Systemeinstellungen **Datenschutz & Sicherheit** und erlauben Sie die Systemerweiterung von „Benjamin Fleischer“.

![](images/bc-3.png)

Klicken Sie im Bereich Sicherheit unter Datenschutz & Sicherheit, um die Systemerweiterung zu aktivieren.

![](images/bc-1.png)

Anschließend werden Sie aufgefordert, den Mac auszuschalten und in den Wiederherstellungsmodus zu wechseln. Klicken Sie auf **Ausschalten** und fahren Sie mit dem Abschnitt **SIP deaktivieren** fort.

![](images/bc-2.png)

### SIP deaktivieren

SIP steht für System Integrity Protection (Systemintegritätsschutz). Damit soll selbst das Root-Konto das System nicht vollständig kontrollieren können; das Verfahren heißt auch Rootless. SIP ist standardmäßig eingeschaltet. Wie im Screenshot zu sehen, ist das hier eindeutig der Fall.

![](images/6.png)

Halten Sie nach dem Herunterfahren die Ein/Aus-Taste gedrückt, bis **Startoptionen werden geladen** erscheint.

![](images/7.gif)

Halten Sie die Ein/Aus-Taste weiter gedrückt.

![](images/8.png)

Jetzt können Sie die Taste loslassen.

![](images/9.png)

Wählen Sie das Konto, klicken Sie auf **Weiter** und geben Sie das Mac-Passwort ein.

![](images/10.png)

Klicken Sie auf **Optionen** und fahren Sie fort.

![](images/11.png)

Wählen Sie in der Menüleiste **Dienstprogramme → Startsicherheitsdienstprogramm**.

![](images/12.png)

Alternativ können Sie im Terminal `csrutil disable` eingeben, den Vorgang beenden und den Mac neu starten (Methode 2).

Wir bleiben bei Methode 1 und klicken auf **Sicherheitsrichtlinie**.

![](images/13.png)

Setzen Sie die Richtlinie auf **Reduzierte Sicherheit**, aktivieren Sie **Benutzerverwaltung von Kernel-Erweiterungen identifizierter Entwickler zulassen** und bestätigen Sie.

![](images/14.png)

Mit `csrutil status` im Terminal sehen Sie, ob SIP disable oder enable ist.

![](images/15.png)

### Dateisystemerweiterungen aktivieren

Öffnen Sie in den **Allgemein**-Einstellungen nacheinander **Anmeldeobjekte & Erweiterungen** > **Erweiterungen** > **Nach Kategorie** > **Dateisystemerweiterungen**. Klicken Sie anschließend auf das Informationssymbol des Eintrags, oder springen Sie mit dem folgenden Befehl zu **Dateisystemerweiterungen**, und aktivieren Sie ntfs-3g (falls vorhanden), macFUSE und verwandte Optionen.

```shell
open "x-apple.systempreferences:com.apple.ExtensionsPreferences?extensionPointIdentifier=com.apple.fskit.fsmodule"
```

![](images/5.png)

## Datenträger verstehen: Geräte, Partitionen, Volumes und Kennungen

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

**Der Bestätigungsdialog zeigt nur die erkannten NTFS-Volumes, nicht den gesamten Inhalt des Laufwerks.** Auch wenn dort nur ein Volume steht, werden beim Auswerfen auch Volumes anderer Formate auf demselben Laufwerk ausgehängt. Beim Formatieren werden auch nicht aufgeführte Partitionen gelöscht. Prüfen Sie vor dem Bestätigen die Kennung des gesamten Laufwerks im Titel und die Volume-Namen darunter. Möchten Sie nur ein Volume aushängen, brechen Sie ab und wählen Sie „Aushängen“. Möchten Sie nur eine Partition formatieren, brechen Sie ab und verwenden Sie die Datenträgerverwaltung in Windows. Prüfen Sie dort genau, welche Partition Sie auswählen.

## Geräte und Aktionen

Nach dem Anschließen eines NTFS-Laufwerks scannt Nigate die erkannten Volumes und zeigt sie unter **NTFS-Geräte** an. Jede Karte zeigt Volume-Name, Kennung, Einhängepunkt sowie verfügbaren und gesamten Speicherplatz des Volumes. Mit **Aktualisieren** können Sie erneut suchen. Über die Sammelaktionen lassen sich geeignete Volumes einhängen, wieder auf schreibgeschützten Zugriff umstellen oder aushängen. Ausgeworfen werden immer ganze Laufwerke.

### Symbolübersicht

- **Navigation**: Das Puzzleteil öffnet **Abhängigkeiten**, das Laufwerk **NTFS-Geräte**, das Fragezeichen die **Hilfe** und das Zahnrad die **Einstellungen**.
- **Titelleiste**: Die Kaffeetasse wechselt den Ruhezustandsschutz. Halten Sie das Schild 3 Sekunden gedrückt, um den Statusschutz umzuschalten. Das Energiesymbol beendet die App, das Herz öffnet **Autor unterstützen**, das Informationssymbol öffnet **Über die App**, und Sonne/Mond wechseln das Erscheinungsbild.
- **Statuspunkt**: Titelleiste und Menüleistensymbol verwenden dieselben Farben. Grün bedeutet, dass alle eingehängten Geräte Lese-/Schreibzugriff haben; Orange bedeutet, dass alle eingehängten Geräte schreibgeschützt sind; Grau bedeutet, dass nichts eingehängt ist, auch wenn kein NTFS-Gerät erkannt wurde oder nur ausgehängte Volumes übrig sind. Sind mehrere Zustände gleichzeitig vorhanden, wird der Punkt von links nach rechts gleich breit geteilt, in fester Reihenfolge Grün (Lesen/Schreiben), Orange (schreibgeschützt), Grau (ausgehängt). Die Teilung richtet sich nicht nach der Anzahl. Fehlt eine Kernabhängigkeit, ist der Punkt in der Titelleiste rot.
- **Geräteaktionen**: Der runde Pfeil aktualisiert; der Bleistift hängt mit Lese-/Schreibzugriff ein; das Auge stellt den Schreibschutz wieder her; das Auswurfsymbol hängt aus; das Laufwerk mit X wirft das Gerät aus; Schraubenschlüssel und Schraubendreher reparieren; der Textcursor benennt um; das interne Laufwerk formatiert; der gebogene Pfeil setzt zurück. Laufwerkssymbol und Status auf einer Karte sind bei Lese-/Schreibzugriff grün, bei Schreibschutz orange und bei ausgehängt grau. Neben den Aktionssymbolen stehen außerdem Textbezeichnungen.

- **Schreibgeschützt**: Dateien können gelesen, aber nicht geändert werden. Windows-Schnellstart oder Ruhezustand kann NTFS in einem unsicheren Zustand hinterlassen. Fahren Sie Windows vollständig herunter, bevor Sie das Laufwerk erneut am Mac anschließen.
- **Lese-/Schreibzugriff**: Wählen Sie **Lese-/Schreibzugriff** und bestätigen Sie den Administratoreingriff. Das vorhandene Mount wird entfernt und das Volume anschließend mit `ntfs-3g` eingehängt. Schließen Sie zuerst Apps, die auf das Volume zugreifen.
- **Schreibschutz wiederherstellen**: Entfernt das Lese-/Schreib-Mount und lässt macOS das Volume schreibgeschützt einhängen. Die manuelle Auswahl verhindert vorübergehend, dass Auto-Einhängen den Modus wieder ändert.
- **Aushängen**: Entfernt nur das Dateisystem-Mount; das Gerät bleibt angeschlossen. Aktualisieren Sie die Liste, um es erneut einzuhängen.
- **Auswerfen**: Bittet macOS, das Gerät auszuwerfen. Warten Sie auf den erfolgreichen Abschluss, bevor Sie es trennen. Schließen Sie vorher Apps, die das Laufwerk verwenden.
- **Zurücksetzen**: Für Fehler durch belegte Geräte. Nigate hängt die Partition aus, führt `ntfsfix` aus und versucht danach, sie schreibgeschützt einzuhängen. Administratorbestätigung ist erforderlich; eine Reparatur birgt Datenrisiken.
- **Reparieren**: Führt mit `ntfsfix` begrenzte Reparaturen aus und versucht, den vorherigen Mount-Modus wiederherzustellen. Notieren Sie bei einem Fehler die Meldung und wiederholen Sie Reparaturen nicht unnötig bei wichtigen Daten.
- **Umbenennen**: Geben Sie eine neue Volume-Bezeichnung ein. Nigate hängt das Gerät aus, aktualisiert NTFS-Bezeichnung und Partitionsnamen und stellt den vorherigen Schreibschutz- oder Lese-/Schreibmodus wieder her. Der Name muss 1 bis 32 Zeichen lang sein und darf `\\ / : * ? " < > |` nicht enthalten. Währenddessen keine Dateien übertragen.

### Aushängen oder auswerfen

| Aktion | Dateisystem-Mount | Geräteverbindung | Erneute Verwendung |
| --- | --- | --- | --- |
| Aushängen | Entfernt | Bleibt verbunden | Aktualisieren und erneut einhängen |
| Auswerfen | Zusammen mit dem Gerät entfernt | System wird um Trennung gebeten | Gerät erneut anschließen |

Aushängen ist nicht dasselbe wie sicheres Trennen. Verwenden Sie vor dem Abziehen **Auswerfen** und warten Sie auf die Bestätigung.

## Formatieren

Beim Formatieren werden alle Partitionen und Daten des gesamten Datenträgers unwiderruflich gelöscht. Nigate erstellt eine GPT-Partitionstabelle und ein NTFS-Dateisystem für den ganzen Datenträger; es wird nicht nur das ausgewählte Volume geleert. Sichern Sie vorher Ihre Daten und prüfen Sie Ziellaufwerk und Kapazität.

Aus Sicherheitsgründen ist das Formatieren nur erlaubt, wenn macOS das Ziel als externe physische Festplatte bestätigt, die weder Startvolume noch intern, virtuell, Abbild oder synthetisch ist. Geräte-, Partitions- und Protokollangaben müssen vorhanden und konsistent sein. Fehlende, unbekannte oder widersprüchliche Angaben führen zur Ablehnung. Trennen Sie das Laufwerk nicht und beenden Sie die App während des Vorgangs nicht.

## Automatischer Lese-/Schreibzugriff

Beim Scan verarbeitet Nigate NTFS-Volumes, die **bereits eingehängt und aktuell schreibgeschützt** sind, und hängt sie mit Schreibzugriff neu ein. Das Fenster muss nicht geöffnet sein. Nicht eingehängte, bereits beschreibbare oder nicht erkannte Geräte sind keine Kandidaten. Für automatische Einhängeaktionen kann eine Administratorbestätigung erforderlich sein.

Nach manuellem Wiederherstellen des Schreibschutzes oder **Zurücksetzen** wird das Gerät für die aktuelle Verbindung als manuell schreibgeschützt vorgemerkt und nicht sofort wieder auf Schreibzugriff umgestellt. Ein späteres manuelles Einhängen mit Schreibzugriff hebt diese Auswahl auf.

## Ruhezustandsschutz und Statusschutz

Klicken Sie auf das Kaffeetassen-Symbol in der Titelleiste, um zwischen **Ruhezustand erlaubt → Nie Ruhezustand → Intelligenter Ruhezustandsschutz → Ruhezustand erlaubt** zu wechseln. Der intelligente Schutz ist die Voreinstellung. Bei aktivem Statusschutz ist diese Steuerung gesperrt.

- **Ruhezustand erlaubt**: Nigate verhindert den Ruhezustand nicht.
- **Nie Ruhezustand**: Verhindert den Ruhezustand dauerhaft, auch wenn das Laufwerk gerade nicht verwendet wird. Geeignet für lange Aufgaben.
- **Intelligenter Ruhezustandsschutz**: Überwacht nur eingehängte Datenträger. Bei Festplattenaktivität wird der Ruhezustand verhindert; etwa 20 Sekunden nach Ende der Aktivität wieder erlaubt. Ohne eingehängte Datenträger wird er nicht dauerhaft verhindert.

Beim Beenden der App wird der Ruhezustandsschutz beendet. Halten Sie das Schildsymbol in der Titelleiste 3 Sekunden gedrückt, um den Statusschutz ein- oder auszuschalten. Er verhindert versehentliche Änderungen, schützt aber nicht vor Defekten oder Datenverlust.

## Einstellungen

Unter **Einstellungen** können Sie festlegen, ob das Administratorkennwort bis zum Beenden gemerkt wird, ob die App bei der Anmeldung startet, welche Seite beim Start geöffnet wird sowie Sprache, Darstellung und Schaltflächenhinweise. Hinweise sind standardmäßig aus. Das Kennwort bleibt nur im Speicher und wird nicht im Schlüsselbund abgelegt. Sie können die Option jederzeit deaktivieren oder das Kennwort vergessen.

Beim Schließen des Fensters bleibt Nigate in der Menüleiste und wird nicht beendet. Über das Menüleisten-Symbol können Sie das Fenster wieder öffnen oder NTFS-Geräte verwalten. Sprache und Darstellung werden automatisch gespeichert. Der Ruhezustandsschutz lässt sich auch in der Titelleiste steuern.

## Fehlerbehebung

### Warum ist das Volume schreibgeschützt?

macOS hängt NTFS standardmäßig schreibgeschützt ein. Prüfen Sie auf der Seite **Abhängigkeiten**, ob MacFUSE und `ntfs-3g` bereit sind, und wählen Sie dann **Lese-/Schreibzugriff**. Falls Windows-Schnellstart oder Ruhezustand verwendet wurde, schließen Sie das Laufwerk an Windows an und fahren Sie Windows vollständig herunter.

### Einhängen schlägt fehl oder läuft in ein Timeout

Prüfen Sie die Abhängigkeiten erneut, schließen Sie andere Apps mit Zugriff auf das Laufwerk und kontrollieren Sie die Administratorbestätigung. Ein nicht ordnungsgemäß beendetes Windows kann ebenfalls Inkonsistenzen verursachen. Aktualisieren Sie nach einem Timeout die Geräteliste, bevor Sie es erneut versuchen, und wiederholen Sie den Vorgang nicht während einer Übertragung.

### Fehler `Resource busy`

Schließen Sie Finder-Fenster und Apps, die das Volume verwenden, und wählen Sie **Zurücksetzen** auf der Gerätekarte. Nigate hängt die Partition aus, führt `ntfsfix` aus und versucht ein schreibgeschütztes erneutes Einhängen. Administratorbestätigung ist erforderlich. Sichern Sie wichtige Daten vorher. Falls der Fehler bestehen bleibt, notieren Sie ihn und wenden Sie sich an den Support, statt destruktive Terminalbefehle auf eine unsichere Gerätekennung anzuwenden.

### `umount: Operation not permitted` trotz richtigem Passwort

Das Passwort ist nicht falsch. Vor dem Lese-/Schreibzugriff muss das vorhandene Volume ausgehängt werden. Auf neueren macOS-Versionen lehnt Disk Arbitration `sudo umount` oft ab; Nigate verwendet dann `diskutil unmount`. Falls es weiterhin fehlschlägt:

1. Finder-Fenster und Apps mit Zugriff auf den Datenträger schließen.
2. Unter **Systemeinstellungen → Datenschutz & Sicherheit** Nigate den Zugriff auf Wechseldatenträger erlauben.
3. Bei Bedarf vollen Festplattenzugriff erteilen, Nigate vollständig beenden und neu starten.
4. Das macOS-Anmeldepasswort verwenden, nicht das iCloud-Passwort oder eine separate Sperrbildschirm-PIN.

### Nach der Reparatur ist kein Schreibzugriff möglich

`ntfsfix` hat nur begrenzte Fähigkeiten und kann möglicherweise nur einige Metadaten reparieren. Prüfen Sie das Laufwerk unter Windows mit Administratorrechten mit `chkdsk`. Sind wichtige Daten nicht erreichbar, schreiben Sie nichts mehr auf das Laufwerk und priorisieren Sie die Datenrettung.

### MacFUSE ist nach einem macOS-Upgrade veraltet oder die Erweiterung wird blockiert

Klappen Sie MacFUSE auf der Seite **Abhängigkeiten** auf und folgen Sie dort den Schritten zum Aktualisieren der offiziellen Version. Bestätigen Sie die verifizierte Erweiterung unter **Systemeinstellungen → Datenschutz & Sicherheit**. Die Bezeichnungen unterscheiden sich je nach macOS-Version. Lassen Sie Gatekeeper nicht dauerhaft deaktiviert. Falls die Anleitung eine vorübergehende Sicherheitsänderung verlangt, beachten Sie den Warnhinweis und stellen Sie die Einstellung sofort danach wieder her. Kann ein Mac mit Apple-Chip die Kernel-Erweiterung weiterhin nicht laden, siehe **SIP deaktivieren** oben.

### Wo finde ich das Gerät nach dem Aushängen?

Aushängen entfernt nur das Dateisystem-Mount; das Gerät bleibt angeschlossen. Aktualisieren Sie die Liste, um es wieder einzuhängen. Verwenden Sie **Auswerfen**, bevor Sie es trennen.

Weitere Hilfe finden Sie im [Fehlerbehebungszentrum](https://github.com/hoochanlon/Free-NTFS-for-Mac/issues/9). Geben Sie bei einer Meldung macOS-Version, Gerätedetails, ausgeführte Aktion und die vollständige Fehlermeldung an. Veröffentlichen Sie keine Kennwörter oder privaten Dateiinhalte.
