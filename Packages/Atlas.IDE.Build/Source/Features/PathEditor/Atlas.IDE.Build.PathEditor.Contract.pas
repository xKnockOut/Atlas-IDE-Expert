/// <summary>Vertrag des Pfad-Editors für Such- und Bibliothekspfade: was das Fenster von der IDE-Seite
/// braucht.</summary>
/// <remarks>
/// Pfad-Editor für Such- und Bibliothekspfade (#781): was das Fenster (Hosting) von der IDE-Seite braucht. Die Listen
/// selbst (TAtlasPathSource mit den Ebenen, Zeilen, Zusammenfassung) beschreibt
/// Atlas.IDE.Build.Framework.Paths.Contract, gerechnet werden sie in Atlas.IDE.Build.PathEditor.Hosting.Editor. Die
/// Listen liest und schreibt samt Makros der Host-Adapter Atlas.IDE.Build.Adapters.PathEditor (IAtlasPathLists), Ordner
/// prüft Providers.Folders, die Ebenen rechnet Providers.Levels.</remarks>
unit Atlas.IDE.Build.PathEditor.Contract;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Framework.Paths.Contract;

type
  /// <summary>Die Pfadlisten der IDE. Nur im Hauptthread.</summary>
  IAtlasPathLists = interface
    ['{6E0C4B52-1F7A-4D93-8B2E-A5C9073D61F4}']
    /// <summary>Listen der IDE lesen; False, wenn es sie nicht gibt (kein Projekt, keine IDE). Expand gilt danach für
    /// diese Listen.</summary>
    function Load(AKind: TAtlasPathKind; out ASource: TAtlasPathSource): Boolean;
    /// <summary>Die Ebenen AChanged (Stellen in ASource.Levels) in einem Schritt schreiben; False, wenn das scheitert.
    /// </summary>
    function Store(const ASource: TAtlasPathSource; const AChanged: TArray<Integer>): Boolean;
    /// <summary>Setzt $(…) für die Ebene ein und macht den Pfad absolut zum Projektordner; False, wenn ein Makro
    /// unbekannt ist.</summary>
    function Expand(const ALevel: TAtlasPathLevel; const AText: string; out AResolved: string): Boolean;
  end;

  /// <summary>Prüft die Ordner der Einträge.</summary>
  IAtlasPathFolders = interface
    ['{D1873F9A-2C65-4E0B-97D4-3B8A5EF1620C}']
    /// <summary>Gibt es AFolder, und wie viele .pas und .dcu/.dcp liegen unmittelbar darin?</summary>
    function Probe(const AFolder: string): TAtlasPathFolderFacts;
  end;

  /// <summary>Eine Pfadliste, wie die IDE sie speichert.</summary>
  TAtlasPathLevelValue = record
    /// <summary>Ebene Basis der Projektoptionen (mit oder ohne Plattform).</summary>
    IsBase: Boolean;
    Config: string;
    Platform: string;
    /// <summary>Die Einträge durch „;“ getrennt.</summary>
    Value: string;
  end;

  /// <summary>Plattform und Konfiguration, deren Werte für $(…) gelten.</summary>
  TAtlasPathMacroScope = record
    Platform: string;
    Config: string;
  end;

  /// <summary>Rechnet die Listen der IDE in Ebenen des Editors um.</summary>
  IAtlasPathLevelLogic = interface
    ['{F7259AC8-60DB-4138-A1E3-8C4D92B5073E}']
    /// <summary>Ebenen des Suchpfads: beschriftet mit Konfiguration und Plattform; Konfigurationen derselben Plattform
    /// sind Gegenstücke, die Basis hat keine.</summary>
    function SearchLevels(const AValues: TArray<TAtlasPathLevelValue>): TAtlasPathLevels;
    /// <summary>Ebenen des Bibliothekspfads, je Plattform eine, alle Gegenstücke; AActive ist die Stelle von
    /// AActivePlatform (0, wenn sie fehlt).</summary>
    function LibraryLevels(const AValues: TArray<TAtlasPathLevelValue>; const AActivePlatform: string;
      out AActive: Integer): TAtlasPathLevels;
    /// <summary>Welche Werte für $(…) auf ALevel gelten: ihre Plattform und Konfiguration, sonst die des Projekts
    /// (AProject).</summary>
    function MacroScope(const ALevel: TAtlasPathLevel; const AProject: TAtlasPathMacroScope): TAtlasPathMacroScope;
  end;

  /// <summary>Ordner wählen, AStart zuerst (darf leer sein); False beim Abbrechen.</summary>
  TAtlasPathPick = reference to function(const AStart: string; out AFolder: string): Boolean;

  /// <summary>Was das Fenster braucht. Lists, Folders und Message setzt die Shell, Ordnerwahl und Zwischenablage
  /// Hosting.Service (Tests setzen Fälschungen).</summary>
  TAtlasPathEditorServices = record
    Lists: IAtlasPathLists;
    Folders: IAtlasPathFolders;
    Pick: TAtlasPathPick;
    /// <summary>Text aus der Zwischenablage; '' ohne.</summary>
    ClipboardText: TFunc<string>;
    /// <summary>Text in die Zwischenablage legen.</summary>
    Copy: TProc<string>;
    /// <summary>Meldung in der Meldungsansicht.</summary>
    Message: TProc<string>;
  end;

implementation

end.
