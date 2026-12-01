unit Atlas.Core.Undo.Contract;

// Atlas-Änderungssätze (#721): Eine Atlas-Aktion, die mehr als eine Datei
// ändert (oder Dateien anlegt bzw. löscht), wird als ein Satz protokolliert:
// Aktion, Zeitpunkt und je Datei der Inhalt vorher und nachher samt Kodierung
// und Zeilenenden (#121). Das Ziel (IAtlasUndoTarget) schreibt beim
// Zurücknehmen und Wiederherstellen: in der IDE offene Dateien über ihren
// Puffer, Formulare über den Designer, sonst die Platte. Der Speicher
// (IAtlasUndoStore) sichert die Sätze über einen Neustart hinweg. Die Werte (Satz, Änderung, Bericht) stehen in
// Atlas.Plugin.Undo.Contract.

interface

uses
  System.SysUtils,
  Atlas.Plugin.Files.Contract,
  Atlas.Plugin.Undo.Contract;

type
  // Aliase: Die Werte stehen in Atlas.Plugin.Undo.Contract; Aufrufer binden weiter nur diese Unit ein.
  TAtlasFileChangeKind = Atlas.Plugin.Undo.Contract.TAtlasFileChangeKind;
  TAtlasUndoConflictMode = Atlas.Plugin.Undo.Contract.TAtlasUndoConflictMode;
  TAtlasNewFilesMode = Atlas.Plugin.Undo.Contract.TAtlasNewFilesMode;
  TAtlasChangeSetState = Atlas.Plugin.Undo.Contract.TAtlasChangeSetState;
  TAtlasUndoProblemKind = Atlas.Plugin.Undo.Contract.TAtlasUndoProblemKind;
  TAtlasFileChange = Atlas.Plugin.Undo.Contract.TAtlasFileChange;
  TAtlasChangeSet = Atlas.Plugin.Undo.Contract.TAtlasChangeSet;
  TAtlasUndoProblem = Atlas.Plugin.Undo.Contract.TAtlasUndoProblem;
  TAtlasUndoReport = Atlas.Plugin.Undo.Contract.TAtlasUndoReport;

  /// <summary>Schreibt Dateien beim Zurücknehmen und Wiederherstellen.
  /// Ausnahmen gelten als Fehler der Datei.</summary>
  IAtlasUndoTarget = interface
    ['{6B1E4D27-3A95-4C08-9F72-E5D8A13C40B6}']
    /// <summary>Aktueller Inhalt (offener Puffer, Formular im Designer, sonst Platte); False, wenn die Datei
    /// fehlt.</summary>
    function Read(const AFileName: string; out AContent: TAtlasTextFileContent): Boolean;
    /// <summary>Vorhandene Datei ändern; ein offener Puffer als ein Rückgängig-Schritt.</summary>
    procedure Write(const AFileName: string; const AContent: TAtlasTextFileContent);
    /// <summary>Datei anlegen (wiederherstellen) und, wenn AProject gesetzt ist, ins Projekt eintragen.</summary>
    procedure CreateFile(const AFileName, AProject: string; const AContent: TAtlasTextFileContent);
    /// <summary>Datei aus AProject austragen, schließen und nach AMode löschen, in den Papierkorb verschieben
    /// oder behalten.</summary>
    procedure RemoveFile(const AFileName, AProject: string; AMode: TAtlasNewFilesMode);
  end;

  /// <summary>Sichert Sätze über einen Neustart hinweg.</summary>
  IAtlasUndoStore = interface
    ['{0F3C7A52-8E41-4B6D-A2C9-71D4E06B5F83}']
    /// <summary>Satz (neu) sichern; ältere Sätze fallen weg, bis die Größenbegrenzung passt.</summary>
    procedure Save(const ASet: TAtlasChangeSet);
    procedure Delete(AId: Integer);
    /// <summary>Alle gesicherten Sätze, älteste zuerst; unlesbare werden übergangen.</summary>
    function Load: TArray<TAtlasChangeSet>;
    procedure Clear;
  end;

  TAtlasUndoFileProc = reference to procedure(const AFileName, AProject: string);

  /// <summary>Haken des Plattenziels: Projekt und Papierkorb kennt nur die IDE-Schicht.</summary>
  TAtlasUndoDiskHooks = record
    OnAddToProject: TAtlasUndoFileProc;
    OnRemoveFromProject: TAtlasUndoFileProc;
    /// <summary>Datei in den Papierkorb verschieben; nil = löschen.</summary>
    OnRecycle: TProc<string>;
  end;

  /// <summary>Legt das Plattenziel an; die Kompositionswurzel setzt den Adapter ein.</summary>
  TAtlasUndoDiskFactory = reference to function(const AHooks: TAtlasUndoDiskHooks): IAtlasUndoTarget;
  /// <summary>Legt die Sicherung im Ordner AFolder an (AMaxBytes = 0: ohne Begrenzung, nur zum Leeren).</summary>
  TAtlasUndoStoreFactory = reference to function(const AFolder: string; AMaxBytes: Int64): IAtlasUndoStore;

implementation

end.
