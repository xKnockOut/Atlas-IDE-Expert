/// <summary>Was das Fenster „Atlas-Lokaler Verlauf“ (#4005) von außen bekommt: Verlauf, Rechnung, Editor und
/// Rückfragen.</summary>
/// <remarks>Die Shell füllt den Record; Reader und Actions kennen dadurch weder die IDE noch die VCL. Alle Aufrufe
/// kommen aus dem Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Hosting.Services;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.LocalHistory.Contract,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits,
  Atlas.IDE.VersionControl.LocalHistory.Contract,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Plan;

type
  /// <summary>Texte offener Puffer unter dem Ordner ARoot; AOnlyUnsaved: nur ungespeicherte.</summary>
  TAtlasLocalHistoryBuffersOf = reference to function(const ARoot: string;
    AOnlyUnsaved: Boolean): TArray<TAtlasLocalHistoryBuffer>;

  /// <summary>Vorschau von AEdit mit Titel und Hinweis; True, wenn der Benutzer übernimmt.</summary>
  TAtlasLocalHistoryConfirm = reference to function(const ATitle, AHint, AApply: string;
    const AEdit: TLspWorkspaceEdit): Boolean;

  /// <summary>Wendet AEdit unter dem Namen AAction an. Mit Error sagt Files, wie viele Dateien trotzdem geändert sind.
  /// </summary>
  TAtlasLocalHistoryApply = reference to function(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
    const AAction: string): TAtlasWorkspaceEditResult;

  /// <summary>Zeigt den Vergleich von AOld und ANew unter dem Titel ATitle.</summary>
  TAtlasLocalHistoryCompare = reference to procedure(const ATitle, AOld, ANew: string);

  /// <summary>Dienste des Fensters.</summary>
  TAtlasLocalHistoryWindowServices = record
    /// <summary>Zugang zum Verlauf des geöffneten Ordners.</summary>
    Access: IAtlasLocalHistoryAccess;
    /// <summary>Rechnung dahinter.</summary>
    Plan: IAtlasLocalHistoryPlan;
    /// <summary>Jetzt in Weltzeit.</summary>
    UtcNow: TFunc<TDateTime>;
    /// <summary>Texte offener Puffer.</summary>
    Buffers: TAtlasLocalHistoryBuffersOf;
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
    /// <summary>Vorschau einer Rücknahme.</summary>
    Confirm: TAtlasLocalHistoryConfirm;
    /// <summary>Anwenden einer Rücknahme.</summary>
    Apply: TAtlasLocalHistoryApply;
    /// <summary>Vergleich Stand gegen jetzt.</summary>
    Compare: TAtlasLocalHistoryCompare;
    /// <summary>„Marke setzen …“: fragt nach dem Namen und setzt die Marke; der Rückruf bekommt Namen und Ergebnis.
    /// False und kein Rückruf, wenn der Benutzer abbricht oder es keinen Verlauf mehr gibt.</summary>
    SetOwnMark: TFunc<TProc<string, TAtlasLocalHistoryOutcome>, Boolean>;
    /// <summary>Stellt eine Ja-Nein-Frage; Vorgabe ist Nein.</summary>
    Ask: TFunc<string, Boolean>;
  end;

implementation

end.
