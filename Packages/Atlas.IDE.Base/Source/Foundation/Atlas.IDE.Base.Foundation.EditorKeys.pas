/// <summary>Vertrag zwischen den Tastenkürzeln von Base und den Editorbefehlen: Tasten in die Bindung der IDE
/// legen.</summary>
/// <remarks>
/// Vertrag zwischen den Tastenkürzeln der Editorbefehle in Base (TAtlasIdeEditorKeys, #399) und den Editorbefehlen
/// (#2935): Base hält die Tastaturbindung der IDE, prüft Konflikte (#494) und legt die Reihenfolge der Gruppen fest;
/// die Tasten jeder Gruppe nennt IAtlasEditorKeyGroups über die Registry. Fehlt der Anbieter, belegt Base nur die
/// Tasten der Palette und der Module. Nur Typen und Interfaces, kein Code.</remarks>
unit Atlas.IDE.Base.Foundation.EditorKeys;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Gruppen der Tasten in der Reihenfolge, in der Base sie belegt; die Tasten der Module kommen zwischen
  /// TextEdits und Search.</summary>
  TAtlasEditorKeyGroup = (Basics, Checks, TextEdits, Search, Jumps, Windows, LineEdits, CursorAndUndo);
{$SCOPEDENUMS OFF}

  /// <summary>Nimmt die Tasten einer Gruppe auf, jede nach Konfliktprüfung (#494). AFeature: Sicherung (#493), unter
  /// der die Taste läuft; AWhat: was sie tut.</summary>
  IAtlasEditorKeySink = interface
    ['{5B9A2A4B-9045-4011-B504-C58BA246AAAE}']
    /// <summary>Taste mit dem gemeinsamen Vorrang (keys.editorPriority); AProc läuft nach der Tastenverarbeitung.
    /// </summary>
    procedure AddKey(AFeature: TAtlasFeature; AKey: Integer; const AWhat: string; const AProc: TProc);
    /// <summary>Wie AddKey mit eigenem Vorrang.</summary>
    procedure AddPriorityKey(AFeature: TAtlasFeature; AKey: Integer; const AWhat: string; const AProc: TProc;
      APriority: Boolean);
    /// <summary>AAttempt läuft sofort; False gibt die Taste an die IDE. ACheck False: ohne Konfliktprüfung.
    /// </summary>
    procedure AddAttemptKey(AFeature: TAtlasFeature; AKey: Integer; const AWhat: string;
      const AAttempt: TFunc<Boolean>; ACheck: Boolean); overload;
    /// <summary>Wie oben mit Konfliktprüfung.</summary>
    procedure AddAttemptKey(AFeature: TAtlasFeature; AKey: Integer; const AWhat: string;
      const AAttempt: TFunc<Boolean>); overload;
    /// <summary>Wie AddAttemptKey mit Konfliktprüfung und eigenem Vorrang.</summary>
    procedure AddPriorityAttemptKey(AFeature: TAtlasFeature; AKey: Integer; const AWhat: string;
      const AAttempt: TFunc<Boolean>; APriority: Boolean);
  end;

  /// <summary>Tasten der Editorbefehle je Gruppe. Base fragt sie bei jedem Neubelegen (nach Einstellungen und nach
  /// jeder Änderung der Registry). Nur im Hauptthread der IDE.</summary>
  IAtlasEditorKeyGroups = interface
    ['{54FED893-F789-487F-8604-465D705C55BA}']
    /// <summary>Tasten der Gruppe AGroup nach den wirksamen Einstellungen (TAtlasSettings) in AKeys aufnehmen.
    /// </summary>
    procedure AddKeys(AGroup: TAtlasEditorKeyGroup; const AKeys: IAtlasEditorKeySink);
  end;

implementation

end.
