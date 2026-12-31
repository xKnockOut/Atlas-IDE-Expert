### Geändert
- Regel `architecture-role-import`: Der Ordner `Framework` (früher `Platform`) ist der Sammelordner der Framework-Features eines Hosts und keine Host-Rolle mehr; die Vorgabe für `hostRoles` lautet jetzt Foundation, Core, Shell, Adapters. Konfigurationen, die `Platform` noch nennen, bleiben gültig.
- Regel `architecture-role-import`: Die Shell darf den Root eines Hosted-Features nicht mehr einbinden, Host-Adapters dürfen es. Host-spezifische Bibliotheken aus `frameworks` kapselt nur noch ein eigenes Package, nicht der Host.
