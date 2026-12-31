/// <summary>Vertrag des Pfad-Editors für Such- und Bibliothekspfade: was das Fenster von der IDE-Seite
/// braucht.</summary>
/// <remarks>
/// Pfad-Editor für Such- und Bibliothekspfade (#781): was das Fenster (Hosting) von der IDE-Seite braucht. Die Listen
/// selbst (TAtlasPathSource mit den Ebenen, Zeilen, Zusammenfassung) beschreibt
/// Atlas.Plugin.Projects.PathList.Contract, gerechnet werden sie in Atlas.Plugin.Projects.PathEditor. Wie die IDE die
/// Listen liest und schreibt, Ordner prüft und wählt und Makros einsetzt, setzt die Shell (Open Tools API, Registry,
/// Dateisystem).</remarks>
unit Atlas.IDE.Build.PathEditor.Contract;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Projects.PathList.Contract;

type
  /// <summary>Listen der IDE lesen; False, wenn es sie nicht gibt (kein Projekt, keine IDE).</summary>
  TAtlasPathLoad = reference to function(AKind: TAtlasPathKind; out ASource: TAtlasPathSource): Boolean;

  /// <summary>Die Ebenen AChanged (Stellen in ASource.Levels) in einem Schritt schreiben; False, wenn das scheitert.
  /// </summary>
  TAtlasPathStore = reference to function(const ASource: TAtlasPathSource; const AChanged: TArray<Integer>): Boolean;

  /// <summary>Ordner wählen, AStart zuerst (darf leer sein); False beim Abbrechen.</summary>
  TAtlasPathPick = reference to function(const AStart: string; out AFolder: string): Boolean;

  /// <summary>Was die IDE-Seite von der Shell braucht; setzt die Shell.</summary>
  TAtlasPathEditorServices = record
    Load: TAtlasPathLoad;
    Store: TAtlasPathStore;
    Expand: TAtlasPathExpandFor;
    Probe: TAtlasPathProbe;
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
