# ha-addons

Zwei kleine Home-Assistant-Add-ons für einen ausfallsicheren DNS. Das Repo ist
öffentlich, aber nur der Besitzer gibt Änderungen frei.

| Add-on | Aufgabe |
|---|---|
| `dnsdist_failover` | Leitet DNS an Pi-hole weiter (mit Client-IP per EDNS Client Subnet) und weicht bei Ausfall auf öffentliche Server aus |
| `keepalived_vip` | Hält als Reserve eine virtuelle IP und übernimmt sie, wenn der Hauptrechner schweigt |

## Installieren

1. Home Assistant → Einstellungen → Apps → App-Store → ⋮ → Repositories
2. `https://github.com/reh2ur/ha-addons` eintragen
3. App installieren, Optionen ausfüllen, **automatische Updates aus lassen**

## Optionen

**dnsdist_failover**

- `primary`: IP des Pi-hole
- `fallback`: öffentliche Server, mindestens einer
- `local_dns` (optional): IP des Routers. Bei Ausfall gehen lokale Namen dorthin,
  sonst werden sie abgelehnt. Nie an öffentliche Server.

**keepalived_vip**

- `interface`: Netzwerkkarte des HA-Rechners
- `virtual_ip`: mit Präfix, z. B. `192.0.2.10/24`
- `router_id`: auf beiden Rechnern gleich
- `priority`: 1 bis 149. Der Hauptrechner bekommt 150 oder mehr.

Die virtuelle IP wird nur übernommen, wenn auf dem HA-Rechner DNS antwortet.
Für diese App den **Watchdog einschalten**.

## Sicherheit

- Port 53 nie im Router freigeben.
- Hat der HA-Rechner eine öffentliche IPv6-Adresse, von außen prüfen, dass er
  auf Port 53 nicht antwortet.

## Neu aufsetzen

Am sichersten ist das Home-Assistant-Backup: Es enthält Optionen und gebaute
Images. Eine Neuinstallation ohne Backup baut neu. Die Paketversionen sind fest
gepinnt, und Alpine löscht alte Stände. Dann schlägt der Bau fehl, bis die
Version hier angehoben wurde.

Keine Passwörter, Schlüssel oder echten Netzwerkdaten in dieses Repo.
