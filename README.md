# Modern Home Dashboard (Redmine 7 Plugin)

Modernes Startseiten-Dashboard, persönliche Profil-Farbeinstellungen, Status-Automatik und integrierte Datei-Vorschau für **Redmine 7.0+**.

> Passendes Theme: [dshevchS/redmine-corporate-modern-theme](https://github.com/dshevchS/redmine-corporate-modern-theme)

## Features

- **Startseiten-Dashboard** (`welcome/index`) mit Begrüßung, Willkommenstext und 3 Schnellzugriff-Kacheln (*Meine Seite*, *Alle Projekte*, *Meine offenen Tickets*).
- **Persönliche Hauptfarbe pro Benutzer** (*Mein Konto → Einstellungen*): Jeder Benutzer kann seine eigene Hauptfarbe aus den **Corporate-Design-Farben** wählen (inkl. Live-Vorschau) – wirkt auf Redmine und die Startseite nur im eigenen Profil.
- **Ungelesene Ticket-Zuweisungen** auf *Meine Seite*: Neu zugewiesene Tickets werden hervorgehoben, bis sie geöffnet wurden.
- **Standard-Zuweisung**: Beim Anlegen eines neuen Tickets wird der aktuell angemeldete Benutzer automatisch als Bearbeiter vorausgewählt (sofern zuweisbar).
- **100-%-Status-Automatik**: Wird `% erledigt` bei einem offenen Ticket auf `100 %` gesetzt, wechselt der Status automatisch auf *Erledigt* (bzw. *Gelöst* / `is_closed = false`), ohne das Ticket bereits zu schließen.
- **Integrierte Datei-Vorschau (Plug & Play, ohne Zusatz-Gems)**:
  - **PDF (`.pdf`)**: Mehrseitiger Viewer mit Zoom (`−` / `100 %` / `+`), unabhängig von Browser-PDF-Richtlinien (nutzt Ghostscript `gs`).
  - **Outlook- & Standard-E-Mails (`.msg`, `.eml`)**: Kopfzeilen (*Betreff, Von, An, Cc, Datum*), enthaltene Anhänge und bereinigter HTML-/Text-Body inkl. Inline-Bildern.
  - **Office-Dokumente (`.xlsx`, `.ods`, `.docx`, `.odt`, `.pptx`)**: Excel-Tabellen mit Blatt-Reitern, Word-Dokumente inkl. Tabellen/Bildern und PowerPoint-Folien.
  - **Große Text-, Log- & CSV-Dateien (`> 512 KB`)**.

## Installation (Plug & Play)

1. **Plugin in das Redmine-Verzeichnis `plugins/modern_home` klonen** *(der Ordnername muss `modern_home` lauten)*:

   ```bash
   cd /pfad/zu/redmine/plugins
   git clone https://github.com/dshevchS/redmine-modern-home.git modern_home
   ```

2. **Plugin-Datenbankmigration ausführen**:

   ```bash
   cd /pfad/zu/redmine
   bundle exec rake redmine:plugins:migrate RAILS_ENV=production
   ```

3. **Optional – passendes Theme `corporate_modern` mitinstallieren**:

   ```bash
   cd /pfad/zu/redmine/themes
   git clone https://github.com/dshevchS/redmine-corporate-modern-theme.git corporate_modern
   ```

4. **Redmine neu starten** (z. B. Puma / Passenger / Systemd-Service) und – falls das Theme installiert wurde – unter **Administration → Einstellungen → Anzeige → Thema** **`Corporate modern`** auswählen und speichern.

## Update

```bash
cd /pfad/zu/redmine/plugins/modern_home
git pull
cd /pfad/zu/redmine
bundle exec rake redmine:plugins:migrate RAILS_ENV=production
```

Anschließend Redmine neu starten.
