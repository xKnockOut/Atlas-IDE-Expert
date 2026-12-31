/// <summary>Was das Fenster „Atlas-Lokaler Verlauf“ (#4005) von außen bekommt: Verlauf, Rechnung, Editor und
/// Rückfragen.</summary>
/// <remarks>Die Shell füllt den Record; Reader und Actions kennen dadurch weder die IDE noch die VCL. Alle Aufrufe
/// kommen aus dem Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Hosting.Services;

interface

uses
  System.SysUtils,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits,
  Atlas.IDE.VersionControl.LocalHistory.Contract,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Plan,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Restore;

type
  /// <summary>Texte offener Puffer unter dem Ordner ARoot; AOnlyUnsaved: nur ungespeicherte.</summary>
  TAtlasLocalHistoryBuffersOf = reference to function(const ARoot: string;
    AOnlyUnsaved: Boolean): TArray<TAtlasLocalHistoryBuffer>;

  /// <summary>Vorschau von AEdit mit Titel und Hinweis; True, wenn der Benutzer übernimmt.</summary>
  TAtlasLocalHistoryConfirm = reference to function(const ATitle, AHint, AApply: string;
    const AEdit: TLspWorkspaceEdit): Boolean;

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
    /// <summary>Ablauf einer Rücknahme.</summary>
    Restore: IAtlasLocalHistoryRestoreFlow;
    /// <summary>Vorschau einer Rücknahme.</summary>
    Confirm: TAtlasLocalHistoryConfirm;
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
