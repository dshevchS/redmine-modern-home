# Modern Home Dashboard (Redmine 7 Plugin)

Modernes Startseiten-Dashboard und ungelesene Ticket-Hervorhebung auf „Meine Seite“ für **Redmine 7.0+**.

## Features

- **Modernes Startseiten-Dashboard** (`welcome/index`) mit Begrüßung, Willkommenstext und 3 Schnellzugriff-Kacheln (*Meine Seite*, *Alle Projekte*, *Meine offenen Tickets*).
- **Ungelesene Ticket-Zuweisungen** auf *Meine Seite*: Neu zugewiesene Tickets werden hervorgehoben, bis sie geöffnet wurden.
- **Standard-Zuweisung**: Beim Anlegen eines neuen Tickets wird der aktuell angemeldete Benutzer automatisch als Bearbeiter vorausgewählt (sofern zuweisbar).

## Installation

Wichtig: Der Ordnername unter `plugins/` muss **`modern_home`** lauten:

```bash
cd /pfad/zu/redmine/plugins
git clone https://github.com/dshevchS/redmine-modern-home.git modern_home
cd ..
bundle exec rake redmine:plugins:migrate RAILS_ENV=production
```

Anschließend Redmine neu starten.
