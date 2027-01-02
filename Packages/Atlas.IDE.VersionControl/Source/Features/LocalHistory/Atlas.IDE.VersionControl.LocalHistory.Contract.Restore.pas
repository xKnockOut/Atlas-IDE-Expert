/// <summary>Vertrag des Ablaufs einer Rücknahme auf einen Stand des lokalen Verlaufs (#4005): Zugänge, Rückfragen und
/// Ergebnis.</summary>
unit Atlas.IDE.VersionControl.LocalHistory.Contract.Restore;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits,
  Atlas.IDE.VersionControl.LocalHistory.Contract,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Plan;

type
{$SCOPEDENUMS ON}
  /// <summary>Wie eine Rücknahme endet.</summary>
  TAtlasLocalHistoryRestoreEnd = (
    /// <summary>Es gibt keinen Verlauf mehr, der Auftrag begann nicht.</summary>
    NotStarted,
    /// <summary>Das Planen ist gescheitert; der Grund steht in Error.</summary>
    PlanFailed,
    /// <summary>Den Stand gibt es nicht mehr.</summary>
    EntryGone,
    /// <summary>Alle Dateien entsprechen schon dem Stand, bis auf die in Restore.Skipped.</summary>
    NothingToDo,
    /// <summary>Die Formulare in Files sind im Designer offen.</summary>
    FormsOpen,
    /// <summary>Der Benutzer hat die Vorschau abgelehnt.</summary>
    Cancelled,
    /// <summary>Die Marke „vor Rücknahme“ ist gescheitert (Error), und der Benutzer wollte nicht ohne sie.</summary>
    MarkFailed,
    /// <summary>Die Marke konnte den jetzigen Inhalt der Dateien in Files nicht festhalten.</summary>
    NotKept,
    /// <summary>Die Dateien in Files haben sich seit dem Planen geändert.</summary>
    ChangedMeanwhile,
    /// <summary>Das Anwenden ist gescheitert (Error); Count Dateien sind trotzdem geändert.</summary>
    ApplyFailed,
    /// <summary>Die Dateien in Files sind auf dem Stand.</summary>
    Restored);

  /// <summary>Wie sich eine Rücknahme zurücknehmen lässt.</summary>
  TAtlasLocalHistoryUndoWay = (
    /// <summary>Gar nicht.</summary>
    None,
    /// <summary>Über das Änderungsprotokoll von Atlas.</summary>
    Journal,
    /// <summary>Mit Rückgängig im Editor.</summary>
    Editor,
    /// <summary>Über die Marke „vor Rücknahme“.</summary>
    History);
{$SCOPEDENUMS OFF}

  /// <summary>Ergebnis einer Rücknahme.</summary>
  TAtlasLocalHistoryRestoreOutcome = record
    /// <summary>Wie sie endet.</summary>
    Ending: TAtlasLocalHistoryRestoreEnd;
    /// <summary>Der Stand, wie ihn Meldungen nennen (aus Start).</summary>
    Stand: string;
    /// <summary>Der Plan; leer bei NotStarted und PlanFailed.</summary>
    Restore: TAtlasLocalHistoryRestore;
    /// <summary>Betroffene Dateien, Pfade ab dem Ordner des Verlaufs.</summary>
    Files: TArray<string>;
    /// <summary>Zahl der geänderten Dateien; nur bei ApplyFailed und Restored.</summary>
    Count: Integer;
    /// <summary>Grund; '' ohne.</summary>
    Error: string;
    /// <summary>Weg zurück, wenn Dateien geändert sind.</summary>
    Undo: TAtlasLocalHistoryUndoWay;
  end;

  /// <summary>Wendet AEdit unter dem Namen AAction an. Mit Error sagt Files, wie viele Dateien trotzdem geändert sind.
  /// </summary>
  TAtlasLocalHistoryApply = reference to function(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
    const AAction: string): TAtlasWorkspaceEditResult;

  /// <summary>Was der Ablauf von außen braucht. Alle Aufrufe kommen aus dem Hauptthread.</summary>
  TAtlasLocalHistoryRestoreServices = record
    /// <summary>Zugang zum Verlauf des geöffneten Ordners.</summary>
    Access: IAtlasLocalHistoryAccess;
    /// <summary>Rechnung dahinter.</summary>
    Plan: IAtlasLocalHistoryPlan;
    /// <summary>Jetziger Text einer Datei: Puffer, Designer, sonst Platte; '' ohne Datei.</summary>
    CurrentText: TFunc<string, string>;
    /// <summary>Ist die Datei als Formular im Designer offen?</summary>
    InDesigner: TFunc<string, Boolean>;
    /// <summary>Hat der Editor die Datei offen?</summary>
    InEditor: TFunc<string, Boolean>;
    /// <summary>Eingestellter Umgang mit nicht offenen Dateien.</summary>
    Unopened: TFunc<TAtlasUnopenedPolicy>;
    /// <summary>Führt Atlas ein Änderungsprotokoll?</summary>
    Journal: TFunc<Boolean>;
    /// <summary>Anwenden der Änderungen.</summary>
    Apply: TAtlasLocalHistoryApply;
  end;

  /// <summary>Rückfragen und Worte, die das Fenster beisteuert; es bekommt auch das Ergebnis.</summary>
  IAtlasLocalHistoryRestoreDisplay = interface
    ['{8E51B7D2-4A3F-4C69-9D07-B2F6C1E8A354}']
    /// <summary>Gibt es das Fenster noch? Sonst endet die Rücknahme still.</summary>
    function IsOpen: Boolean;
    /// <summary>Vorschau von ARestore auf den Stand AStand; True, wenn der Benutzer übernimmt.</summary>
    function Confirm(const ARestore: TAtlasLocalHistoryRestore; const AStand: string): Boolean;
    /// <summary>Die Marke „vor Rücknahme“ ist mit AError gescheitert: trotzdem zurücknehmen?</summary>
    function GoOnWithoutMark(const AError: string): Boolean;
    /// <summary>Name der Marke „vor Rücknahme“ zum Stand der Zeit ATimeUtc.</summary>
    function MarkText(const ATimeUtc: TDateTime): string;
    /// <summary>Name der Änderung auf den Stand AStand, für Rückgängig und Änderungsprotokoll.</summary>
    function ActionText(const AStand: string): string;
    /// <summary>Die Rücknahme ist zu Ende.</summary>
    procedure Ended(const AOutcome: TAtlasLocalHistoryRestoreOutcome);
  end;

  /// <summary>Ablauf einer Rücknahme. Ohne eigenen Zustand; nur im Hauptthread.</summary>
  IAtlasLocalHistoryRestoreFlow = interface
    ['{27C0E4F9-B51D-4E86-8A32-6F9D7B04C5E1}']
    /// <summary>Beginnt im Ordner ARoot die Rücknahme ARequest auf den Stand, den Meldungen AStand nennen; ADisplay
    /// beantwortet die Rückfragen und bekommt das Ergebnis.</summary>
    procedure Start(const ARequest: TAtlasLocalHistoryRestoreRequest; const ARoot, AStand: string;
      const ADisplay: IAtlasLocalHistoryRestoreDisplay);
  end;

implementation

end.
