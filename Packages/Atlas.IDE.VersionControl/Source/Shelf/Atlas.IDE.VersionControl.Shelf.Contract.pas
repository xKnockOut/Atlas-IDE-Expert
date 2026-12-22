/// <summary>Vertrag der Ablage „Beiseitegelegt“: ein beiseitegelegter Block mit seiner Herkunft und die Ablage der
/// geöffneten Projektgruppe.</summary>
/// <remarks>
/// Block beiseitelegen (#898), für Git und SVN gleich und unabhängig von git stash und svn shelve: Ein Block der
/// Änderungsmarken verlässt den Puffer und liegt als Patch in der Ablage der Projektgruppe, bis er wieder angewendet
/// oder verworfen wird.</remarks>
unit Atlas.IDE.VersionControl.Shelf.Contract;

interface

uses
  Atlas.Plugin.Editor.Contract;

type
  /// <summary>Ein beiseitegelegter Block.</summary>
  TAtlasShelfEntry = record
    /// <summary>Kennung in der Ablage; '' vor dem Ablegen.</summary>
    Id: string;
    /// <summary>Projektgruppe, in deren Ablage der Eintrag liegt; die Ablage setzt sie.</summary>
    Group: string;
    /// <summary>Datei mit vollständigem Pfad.</summary>
    FileName: string;
    /// <summary>Vergleichsbasis, zu der der alte Stand gehört, wie in editor.gitGutter.base.</summary>
    Base: string;
    /// <summary>Kurze Kennung des Stands zu Base beim Beiseitelegen; '' solange unbekannt.</summary>
    Revision: string;
    /// <summary>Methode um den Block; '' außerhalb.</summary>
    Method: string;
    /// <summary>Name vom Benutzer; '' ohne.</summary>
    Name: string;
    /// <summary>Zeitpunkt in UTC; 0 solange nicht abgelegt.</summary>
    TakenAt: TDateTime;
    /// <summary>Zeilen des Blocks mit ihrer Umgebung.</summary>
    Hunk: TAtlasShelvedHunk;
  end;

  /// <summary>Einträge der Ablage, der neueste zuerst.</summary>
  TAtlasShelfEntries = TArray<TAtlasShelfEntry>;

  /// <summary>Ablage der geöffneten Projektgruppe, ohne Gruppe des aktiven Projekts. Ein Eintrag bleibt in der Ablage
  /// seiner Group, auch wenn inzwischen ein anderes Projekt offen ist. Schreibfehler stehen im Protokoll. Nur im
  /// Hauptthread.</summary>
  IAtlasShelfStore = interface
    ['{7E1C7B52-0E0B-4C0D-8B0A-6A3B1B8F5D21}']
    /// <summary>Alle Einträge, der neueste zuerst; unlesbare Dateien fehlen.</summary>
    function Entries: TAtlasShelfEntries;
    /// <summary>Legt AEntry ab und setzt Id, Group und TakenAt; False, wenn sich die Datei nicht schreiben lässt.
    /// </summary>
    function Add(var AEntry: TAtlasShelfEntry): Boolean;
    /// <summary>Liest AEntry neu; False, wenn es ihn nicht mehr gibt.</summary>
    function Reload(var AEntry: TAtlasShelfEntry): Boolean;
    /// <summary>Schreibt Name und Revision von AEntry neu; False, wenn es den Eintrag nicht mehr gibt oder die Datei
    /// sich nicht schreiben lässt.</summary>
    function Update(const AEntry: TAtlasShelfEntry): Boolean;
    /// <summary>Nimmt AEntry aus der Ablage; Undo holt ihn bis zum Ende der IDE zurück. False, wenn die Datei sich
    /// nicht löschen lässt.</summary>
    function Remove(const AEntry: TAtlasShelfEntry): Boolean;
    /// <summary>Löscht AEntry, ohne ihn für Undo zu merken (das Beiseitelegen kam nicht zustande).</summary>
    procedure Drop(const AEntry: TAtlasShelfEntry);
    /// <summary>Gibt es einen entfernten Eintrag der geöffneten Projektgruppe?</summary>
    function CanUndo: Boolean;
    /// <summary>Legt den zuletzt entfernten Eintrag wieder ab; False ohne oder bei einem Schreibfehler.</summary>
    function Undo: Boolean;
  end;

implementation

end.
