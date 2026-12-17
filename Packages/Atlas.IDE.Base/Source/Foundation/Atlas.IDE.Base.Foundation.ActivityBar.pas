/// <summary>Vertrag zwischen Modulen: Einträge der Aktivitätsleisten links und rechts am IDE-Hauptfenster.</summary>
/// <remarks>
/// Vertrag zwischen Modulen (#3055, Modulregeln 2, 3, 4 und 6): Einträge der Aktivitätsleisten links und rechts am
/// IDE-Hauptfenster. Ein Modul stellt je Fenster ein IAtlasActivityItem über seinen Scope bereit (Search,
/// Versionsverwaltung, Tests …); Base stellt so die Fenster der IDE und die eigenen bereit. Die Leisten hören auf
/// die Registry: Ein neuer Beitrag erscheint, ein zurückgezogener verschwindet sofort, danach ruft die Leiste nichts
/// mehr am Modul. Seite und Reihenfolge legt der Nutzer fest (ui.activityBar.items), je Kontext (Designer, Editor,
/// Debugger) für sich; Info nennt nur die Vorgabe, HiddenIn die Kontexte, in denen der Eintrag ohne Wahl des Nutzers
/// ausgeblendet ist (so zeigt ein Modul ein Fenster nur im Designer bzw. nur beim Debuggen, ohne dass Base es kennt).
/// Die Leiste fragt IsShown und Badge in ihrem Takt (300 ms): beide müssen billig sein und dürfen nichts anlegen.
/// Seite und Klickverhalten stehen im Contract des Plugin-Features ActivityBar, mit dem Belegung und Klickentscheidung
/// rechnen (Atlas.Plugin.ActivityBar.Layout sieht keine Foundation); hier stehen sie als Alias, damit ein Modul nur
/// gegen diese Unit baut. Nur Interfaces, Records und Enums, kein Code und kein Framework. Alle Aufrufe im
/// Hauptthread.</remarks>
unit Atlas.IDE.Base.Foundation.ActivityBar;

interface

uses
  Atlas.Plugin.ActivityBar.Contract;

type
  TAtlasActivitySide = Atlas.Plugin.ActivityBar.Contract.TAtlasActivitySide;
  TAtlasActivityMode = Atlas.Plugin.ActivityBar.Contract.TAtlasActivityMode;
  TAtlasActivityContext = Atlas.Plugin.ActivityBar.Contract.TAtlasActivityContext;
  TAtlasActivityContexts = Atlas.Plugin.ActivityBar.Contract.TAtlasActivityContexts;

  TAtlasActivityItemInfo = record
    /// <summary>Kennung, eindeutig über alle Module, z. B. "atlas.search", "ide.projects"; steht in
    /// ui.activityBar.items.</summary>
    Id: string;
    /// <summary>Name des Fensters in der Sprache der IDE (Tooltip, Menüs).</summary>
    Caption: string;
    /// <summary>Codepunkt des Symbols in Segoe Fluent Icons bzw. Segoe MDL2 Assets (z. B. $E721 Suche).</summary>
    Glyph: Integer;
    /// <summary>Leiste ohne Wahl des Nutzers.</summary>
    DefaultSide: TAtlasActivitySide;
    /// <summary>Reihenfolge ohne Wahl des Nutzers, kleiner weiter oben.</summary>
    Order: Integer;
    /// <summary>Tastenkürzel als Text für den Tooltip (z. B. "Ctrl+Alt+F11"); '' = keins.</summary>
    Shortcut: string;
    /// <summary>Kontexte, in denen der Eintrag ohne Wahl des Nutzers ausgeblendet ist (im Menü „Anpassen“ wählbar);
    /// [] = überall zu sehen.</summary>
    HiddenIn: TAtlasActivityContexts;
  end;

  /// <summary>Ein Fenster als Eintrag einer Aktivitätsleiste.</summary>
  IAtlasActivityItem = interface
    /// <summary>Beschreibung des Eintrags: Kennung, Bild, Beschriftung und Vorgabe für Seite und Reihenfolge.</summary>
    ['{0B9E7C41-6A2D-4F58-93C1-E47D2A85B6F3}']
    function Info: TAtlasActivityItemInfo;
    /// <summary>Wirklich zu sehen: Fenster und alle Gastgeber sichtbar, Reiterseite aktiv, nicht eingeklappt.
    /// </summary>
    function IsShown: Boolean;
    /// <summary>Fenster zeigen (bei Bedarf anlegen, eingeklappt ausklappen) und nach vorn holen.</summary>
    procedure Show;
    /// <summary>Fenster ausblenden, dort wo es liegt.</summary>
    procedure Hide;
    /// <summary>Fenster im Dockbereich der Seite ASide andocken, wenn es noch nicht dort liegt (Stufe 3 des Issues;
    /// darf nichts tun).</summary>
    procedure DockTo(ASide: TAtlasActivitySide);
    /// <summary>Zahl auf der Plakette (Treffer, Befunde, Änderungen); 0 = keine.</summary>
    function Badge: Integer;
  end;

implementation

end.
