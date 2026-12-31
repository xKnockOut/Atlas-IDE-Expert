# Bibliotheken

Einstufung der Bibliotheken, die Atlas verwendet, nach [Architektur.md](Architektur.md), „Importregeln“.

- **host-spezifisch**: nur in einer bestimmten Art von Host verwendbar. In einem Hosted-Feature bindet nur die Rolle `Hosting` sie ein, dazu die Host-Rollen; gekapselt wird sie nur in einem eigenen Framework-Package.
- **host-agnostisch**: in jedem Host verwendbar; jede Rolle außer Contract und `Foundation` darf sie einbinden. Kapseln gehören in Framework-Features.

Contract und `Foundation` binden keine der Bibliotheken unten ein.

| Bibliothek | Unit-Präfixe | Einstufung | Kapsel |
|---|---|---|---|
| VCL | `Vcl.*` | host-spezifisch | `Atlas.Vcl` |
| FireMonkey | `FMX.*` | host-spezifisch | – (nicht verwendet) |
| Open Tools API | `ToolsAPI`, `ToolsAPI.*`, `PaletteAPI`, `StructureViewAPI`, `PlatformAPI`, `CodeTemplateAPI` | host-spezifisch | `Atlas.ToolsApi` |
| Designer der IDE | `DesignIntf`, `DesignEditors`, `DesignMenus`, `DesignWindows`, `PropInspAPI`, `DockForm` | host-spezifisch | `Atlas.ToolsApi` |
| Windows-API | `Winapi.*`, `System.Win.*` | host-agnostisch | `Atlas.WinBase`, `Atlas.Windows` |
| Linux-Units von Free Pascal | `BaseUnix`, `Linux`, `SysCall`, `Process`, `Pipes`, `Sockets` | host-agnostisch, nur im Linux-Bau | `Atlas.Linux` |
| DUnitX | `DUnitX.*` | host-agnostisch, nur in `Tests` | – |

Die übrigen `System.*`-Units und `Masks` von Free Pascal gehören zur Laufzeitbibliothek und zählen nicht als Bibliothek.

Die host-spezifischen Präfixe stehen auch in `atlas.json` unter `frameworks` der Regeln `architecture-role-import` und `architecture-contract-content`. Eine neue Bibliothek bekommt hier eine Zeile, bevor eine Unit sie einbindet.
