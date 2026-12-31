/// <summary>Vertrag der Pfadlisten: Suchpfad und Bibliothekspfad als Listen je Ebene, wie der Pfad-Editor sie
/// braucht.</summary>
/// <remarks>
/// Vertrag der Pfadlisten (#781): Suchpfad (DCC_UnitSearchPath) und Bibliothekspfad als Listen je Ebene, wie der
/// Pfad-Editor sie braucht. Atlas.IDE.Build.Framework.Paths.List rechnet mit einzelnen Listen (Zerlegen, Prüfen,
/// Relativ machen), Atlas.IDE.Build.PathEditor.Hosting.Editor hält die Listen aller Ebenen und rechnet daraus, was das
/// Fenster zeigt; das Fenster selbst (Atlas.IDE.Build.PathEditor.Hosting) kennt nur diese Typen.
/// - Eintrag (TAtlasPathEntry): Text wie gespeichert, aufgelöster Pfad, Zustand des Ordners, Doppelte.
/// - Quelle (TAtlasPathSource): die Ebenen mit ihren Einträgen; eine Ebene trägt ihre eigene Liste, wie sie
///   gespeichert ist (mit dem Verweis auf die Ebene darüber, wenn sie ihn hat).
/// - Zeile (TAtlasPathRow) und Zusammenfassung (TAtlasPathSummary): was das Fenster je Eintrag und in der Fußzeile
///   zeigt.
/// </remarks>
unit Atlas.IDE.Build.Framework.Paths.Contract;

interface

uses
  System.SysUtils;

type
  {$SCOPEDENUMS ON}
  /// <summary>Zustand des Ordners eines Eintrags.</summary>
  TAtlasPathState = (Present, Missing, OnlyBinary, Empty, Unresolved, FromParent);
  {$SCOPEDENUMS OFF}

  /// <summary>Was ein Ordner enthält: .pas-Dateien und .dcu/.dcp-Dateien (unmittelbar darin).</summary>
  TAtlasPathFolderFacts = record
    Exists: Boolean;
    Sources: Integer;
    Binaries: Integer;
  end;

  /// <summary>Setzt $(…) ein und macht den Pfad absolut; False, wenn ein Makro unbekannt ist.</summary>
  TAtlasPathExpand = reference to function(const AText: string; out AResolved: string): Boolean;

  /// <summary>Ordner prüfen: gibt es ihn, und wie viele Units liegen darin?</summary>
  TAtlasPathProbe = reference to function(const AFolder: string): TAtlasPathFolderFacts;

  TAtlasPathEntry = record
    /// <summary>Stelle in der Liste ab 1.</summary>
    Number: Integer;
    /// <summary>Text, wie er gespeichert ist.</summary>
    Text: string;
    /// <summary>Absoluter Pfad ohne Makros; '' bei geerbt oder unbekanntem Makro.</summary>
    Resolved: string;
    Facts: TAtlasPathFolderFacts;
    State: TAtlasPathState;
    /// <summary>Nummer des ersten Eintrags mit demselben Pfad; 0, wenn der Eintrag der erste ist.</summary>
    DuplicateOf: Integer;
    /// <summary>Gibt es einen früheren Eintrag mit demselben Pfad?</summary>
    function IsDuplicate: Boolean;
  end;

  TAtlasPathEntries = TArray<TAtlasPathEntry>;

  /// <summary>Unterschied zweier Listen, wie ihn die Fußzeile des Editors nennt.</summary>
  TAtlasPathChange = record
    Added: Integer;
    Removed: Integer;
    /// <summary>Gleiche Einträge in anderer Reihenfolge (nur wenn nichts hinzukam oder wegfiel).</summary>
    Reordered: Boolean;
    /// <summary>Keine Einträge hinzugekommen oder weggefallen und Reihenfolge gleich?</summary>
    function IsEmpty: Boolean;
  end;

  {$SCOPEDENUMS ON}
  /// <summary>Welche Pfadliste: der Suchpfad des Projekts oder der Bibliothekspfad der IDE.</summary>
  TAtlasPathKind = (Search, Libraries);
  {$SCOPEDENUMS OFF}

  /// <summary>Eine Ebene mit eigener Liste: Basis, Konfiguration, Plattform darunter, oder beim Bibliothekspfad eine
  /// Plattform der IDE.</summary>
  TAtlasPathLevel = record
    /// <summary>Beschriftung des Reiters ("Debug · Win32", "Basis").</summary>
    Caption: string;
    /// <summary>Ebene Basis der Projektoptionen (mit oder ohne Plattform).</summary>
    IsBase: Boolean;
    Config: string;
    /// <summary>Plattform ('' = ohne Plattformebene); beim Bibliothekspfad die Plattform der IDE.</summary>
    Platform: string;
    /// <summary>Ebenen mit gleicher, nicht leerer Gruppe sind Gegenstücke: „In alle übernehmen“ und „Aus allen
    /// entfernen“ wirken auf sie. '' = ohne Gegenstücke.</summary>
    Group: string;
    /// <summary>Die Einträge, wie die Ebene sie selbst trägt (mit dem Verweis auf die Ebene darüber, wenn sie ihn
    /// hat).</summary>
    Entries: TArray<string>;
  end;

  TAtlasPathLevels = TArray<TAtlasPathLevel>;

  TAtlasPathSource = record
    Kind: TAtlasPathKind;
    /// <summary>Projektdatei (.dproj) beim Suchpfad; '' beim Bibliothekspfad.</summary>
    Project: string;
    /// <summary>Ordner, zu dem „Relativ machen“ rechnet (Ordner der .dproj); '' ohne.</summary>
    Folder: string;
    /// <summary>Name der Option, deren Verweis $(Option) auf die Ebene darüber zeigt ("DCC_UnitSearchPath"); ''
    /// ohne.</summary>
    Option: string;
    Levels: TAtlasPathLevels;
    /// <summary>Ebene, die zuerst offen ist (die aktive Konfiguration und Plattform).</summary>
    Active: Integer;
  end;

  /// <summary>Setzt $(…) für die Ebene ein (Plattform und Konfiguration der Ebene) und macht den Pfad absolut zum
  /// Projektordner; False, wenn ein Makro unbekannt ist.</summary>
  TAtlasPathExpandFor = reference to function(const ALevel: TAtlasPathLevel; const AText: string;
    out AResolved: string): Boolean;

  TAtlasPathRow = record
    Entry: TAtlasPathEntry;
    /// <summary>Gegenstücke der Ebene (ohne diese).</summary>
    Peers: Integer;
    /// <summary>Davon Gegenstücke, in denen der Eintrag auch steht.</summary>
    Having: Integer;
    /// <summary>Der Eintrag steht nur in dieser von mehreren Ebenen.</summary>
    function OnlyHere: Boolean;
    /// <summary>Der Eintrag steht in allen Gegenstücken (oder es gibt keine).</summary>
    function InAllPeers: Boolean;
  end;

  TAtlasPathRows = TArray<TAtlasPathRow>;

  /// <summary>Was Übernehmen schreibt, über alle Ebenen.</summary>
  TAtlasPathSummary = record
    Added: Integer;
    Removed: Integer;
    /// <summary>Ebenen, deren Liste sich ändert.</summary>
    Levels: Integer;
    /// <summary>Mindestens eine Ebene hat nur die Reihenfolge geändert.</summary>
    Reordered: Boolean;
    /// <summary>Ändert sich keine Ebene?</summary>
    function IsEmpty: Boolean;
  end;

implementation

{ TAtlasPathEntry }

function TAtlasPathEntry.IsDuplicate: Boolean;
begin
  Result := DuplicateOf > 0;
end;

{ TAtlasPathChange }

function TAtlasPathChange.IsEmpty: Boolean;
begin
  Result := (Added = 0) and (Removed = 0) and not Reordered;
end;

{ TAtlasPathRow }

function TAtlasPathRow.OnlyHere: Boolean;
begin
  Result := (Peers > 0) and (Having = 0);
end;

function TAtlasPathRow.InAllPeers: Boolean;
begin
  Result := Having = Peers;
end;

{ TAtlasPathSummary }

function TAtlasPathSummary.IsEmpty: Boolean;
begin
  Result := Levels = 0;
end;

end.
