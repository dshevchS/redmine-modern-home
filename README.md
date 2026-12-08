# Modern Home Dashboard (Redmine 7 Plugin)

Modernes Startseiten-Dashboard und ungelesene Ticket-Hervorhebung auf „Meine Seite“ für **Redmine 7.0+**.

> Passendes Theme: [dshevchS/redmine-corporate-modern-theme](https://github.com/dshevchS/redmine-corporate-modern-theme)

## Features

- **Startseiten-Dashboard** (`welcome/index`) mit Begrüßung, Willkommenstext und 3 Schnellzugriff-Kacheln (*Meine Seite*, *Alle Projekte*, *Meine offenen Tickets*).
- **Ungelesene Ticket-Zuweisungen** auf *Meine Seite*: Neu zugewiesene Tickets werden hervorgehoben, bis sie geöffnet wurden.
- **Standard-Zuweisung**: Beim Anlegen eines neuen Tickets wird der aktuell angemeldete Benutzer automatisch als Bearbeiter vorausgewählt (sofern zuweisbar).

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
