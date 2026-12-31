/// <summary>Setzt das Feature der Tipphilfen zusammen und meldet das Hosting an und ab.</summary>
/// <remarks>
/// Setzt das Feature der Tipphilfen zusammen: Blockkommentar (#703), neue Zeile (#700), Anweisung vervollständigen
/// (#697), Kommentar und Muster fortsetzen (#696, #671), Einrückung beim Tippen (#1827), gelernte Vorschläge und
/// Schattentext (#1890, Teil Composition.Ghost), Einfügen mit uses-Ergänzung (#515) und als Delphi-Typen (#2558).
/// Install meldet das Hosting mit den Regeln und den Diensten aus der Shell (TAtlasTypingHost) an, Uninstall meldet
/// rückwärts ab. Die Befehle
/// (TAtlasTypingActions) setzt die Shell.</remarks>
unit Atlas.IDE.Editor.Typing.Composition;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Editor.Typing.Contract.Actions,
  Atlas.IDE.Editor.Typing.Hosting.Ghost,
  Atlas.IDE.Editor.Typing.Hosting.GhostProviders,
  Atlas.IDE.Base.Foundation.EditorPreview,
  Atlas.IDE.Base.Foundation.CodeEdits;

type
  /// <summary>Was die Composition des Moduls hineinreicht.</summary>
  TAtlasTypingHost = record
    /// <summary>Laufende Sitzung des Servers.</summary>
    Session: TFunc<TLspSession>;
    /// <summary>Sitzung, bei Bedarf gestartet (Anweisung vervollständigen).</summary>
    ActiveSession: TFunc<TLspSession>;
    /// <summary>Ergebnis in die Meldungsansicht (gelernte Vorschläge, Einfügen mit uses).</summary>
    Message: TProc<string>;
    /// <summary>Zugang zu den Anbietern des Schattentexts aus der Liste von Base.</summary>
    GhostProviders: TAtlasGhostProviderAccess;
    /// <summary>Meldung beim Ablehnen (Blockkommentar, Anweisung).</summary>
    Warning: TProc<string>;
    /// <summary>Tippen gesperrt (Vervollständigung, Platzhalter, mehrere Einfügemarken, Mitziehen).</summary>
    Busy: TFunc<Boolean>;
    /// <summary>Vervollständigung offen? Dann kein Muster.</summary>
    CompletionVisible: TFunc<Boolean>;
    /// <summary>Statusfeld des Schattentexts.</summary>
    GhostStatus: TAtlasGhostStatus;
    /// <summary>Vorschau für Muster und Schattentext (nil: keine Vorschläge).</summary>
    Preview: IAtlasEditorPreview;
    /// <summary>Änderungen am Code anwenden (Einfügen mit uses-Ergänzung).</summary>
    CodeEdits: IAtlasCodeEdits;
  end;

  TAtlasTypingComposition = record
  public
    /// <summary>Befehle des Hostings.</summary>
    class function Actions: TAtlasTypingActions; static;
    /// <summary>Tipphilfen in Startreihenfolge anmelden.</summary>
    class procedure Install(const AHost: TAtlasTypingHost); static;
    /// <summary>Tipphilfen in umgekehrter Reihenfolge abmelden.</summary>
    class procedure Uninstall; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Typing.Contract.NewLine,
  Atlas.IDE.Editor.Typing.Hosting.EnterWatch,
  Atlas.IDE.Editor.Typing.Hosting.BlockComment,
  Atlas.IDE.Editor.Typing.Providers.BlockComment,
  Atlas.IDE.Editor.Typing.Hosting.NewLine,
  Atlas.IDE.Editor.Typing.Providers.NewLine,
  Atlas.IDE.Editor.Typing.Hosting.StatementCompletion,
  Atlas.IDE.Editor.Typing.Providers.StatementCompletion,
  Atlas.IDE.Editor.Typing.Hosting.CommentContinuation,
  Atlas.IDE.Editor.Typing.Providers.CommentContinuation,
  Atlas.IDE.Editor.Typing.Hosting.SmartIndent,
  Atlas.IDE.Editor.Typing.Providers.SmartIndent,
  Atlas.IDE.Editor.Typing.Providers.IndentUndo,
  Atlas.IDE.Editor.Typing.Hosting.PatternContinuation,
  Atlas.IDE.Editor.Typing.Providers.PatternContinuation,
  Atlas.IDE.Editor.Typing.Hosting.LearnedSuggestions,
  Atlas.IDE.Editor.Typing.Hosting.SmartPaste,
  Atlas.IDE.Editor.Typing.Providers.SmartPaste,
  Atlas.IDE.Editor.Typing.Hosting.PasteAs,
  Atlas.IDE.Editor.Typing.Providers.PasteAs,
  Atlas.IDE.Editor.Typing.Composition.Ghost;

/// <summary>Vorschläge verwerfen, wenn die Ansicht wechselt.</summary>
procedure AddDismissActions(var AActions: TAtlasTypingActions);
begin
  AActions.PatternDismiss :=
    procedure
    begin
      TAtlasIdePatternContinuation.Dismiss;
    end;
  AActions.GhostDismiss :=
    procedure
    begin
      TAtlasIdeGhostSuggestions.Dismiss;
    end;
  AActions.SmartPasteDismiss :=
    procedure
    begin
      TAtlasIdeSmartPaste.Dismiss;
    end;
end;

/// <summary>Reaktionen auf jede Änderung im Editor.</summary>
procedure AddModifiedActions(var AActions: TAtlasTypingActions);
begin
  AActions.PatternModified :=
    procedure
    begin
      TAtlasIdePatternContinuation.EditorModified;
    end;
  AActions.EnterModified :=
    procedure(AView: IInterface)
    begin
      TAtlasEnterWatch.ViewModified(AView);
    end;
  AActions.SmartIndentModified :=
    procedure(AView: IInterface)
    begin
      TAtlasIdeSmartIndent.ViewModified(AView);
    end;
  AActions.GhostModified :=
    procedure
    begin
      TAtlasIdeGhostSuggestions.EditorModified;
    end;
  AActions.SmartPasteModified :=
    procedure
    begin
      TAtlasIdeSmartPaste.EditorModified;
    end;
end;

/// <summary>Befehle für Tasten und Menü.</summary>
procedure AddCommandActions(var AActions: TAtlasTypingActions);
begin
  AActions.ToggleBlockComment :=
    procedure
    begin
      TAtlasIdeBlockComment.Run;
    end;
  AActions.CompleteStatement :=
    procedure
    begin
      TAtlasIdeStatementCompletion.Run;
    end;
  AActions.NewLine :=
    procedure(ADirection: TAtlasNewLineDirection)
    begin
      TAtlasIdeNewLine.Run(ADirection);
    end;
  AActions.LearnedEnabled :=
    function: Boolean
    begin
      Result := TAtlasIdeLearnedSuggestions.Enabled;
    end;
  AActions.ShowLearned :=
    procedure
    begin
      TAtlasIdeLearnedSuggestions.ShowPatterns;
    end;
  AActions.TryUndoIndent :=
    function: Boolean
    begin
      Result := TAtlasIdeSmartIndent.TryUndo;
    end;
  AActions.PasteAs :=
    procedure
    begin
      TAtlasIdePasteAs.Run;
    end;
end;

{ TAtlasTypingComposition }

class function TAtlasTypingComposition.Actions: TAtlasTypingActions;
begin
  Result := Default(TAtlasTypingActions);
  AddDismissActions(Result);
  AddModifiedActions(Result);
  AddCommandActions(Result);
end;

class procedure TAtlasTypingComposition.Install(const AHost: TAtlasTypingHost);
begin
  TAtlasIdeBlockComment.Install(AHost.Warning, TAtlasBlockCommentRules.New);
  TAtlasIdeNewLine.Install(TAtlasNewLineRules.New);
  // Anweisung vervollständigen (#697): Rumpf und case-Zweige vom Server.
  TAtlasIdeStatementCompletion.Install(AHost.ActiveSession, AHost.Warning,
    TAtlasStatementCompletionRules.New);
  // Kommentar beim Enter fortsetzen (#696): beobachtet Enter, ohne die Taste zu binden.
  TAtlasIdeCommentContinuation.Install(TAtlasCommentContinuationRules.New);
  // Einrückung beim Tippen (#1827): nach dem Kommentar, übernimmt die Zeile nie.
  // Strg+Z direkt danach nimmt nur die Einrückung zurück (#3325).
  TAtlasIdeSmartIndent.Install(AHost.Session, AHost.Busy, TAtlasSmartIndentRules.New, TAtlasIndentUndo.New);
  // Muster fortsetzen (#671): nach dem Kommentar, nie bei offener Vervollständigung.
  TAtlasIdePatternContinuation.Install(AHost.Session, AHost.CompletionVisible,
    TAtlasPatternContinuationRules.New, AHost.Preview);
  // Gelernte Vorschläge und Schattentext (#1890): nach dem Muster, nur wenn es nichts vorschlägt.
  TAtlasTypingGhostComposition.Install(AHost.Session, AHost.Message, AHost.GhostProviders, AHost.Busy,
    AHost.GhostStatus, AHost.Preview);
  // Einfügen mit uses-Ergänzung (#515, experimentell): Ergebnis nur in der Meldungsansicht.
  TAtlasIdeSmartPaste.Install(AHost.Busy, AHost.Session, AHost.Message, TAtlasSmartPasteRules.New, AHost.CodeEdits);
  // Einfügen als Delphi-Typen (#2558): Befehl auf Abruf, startet den Server bei Bedarf.
  TAtlasIdePasteAs.Install(AHost.ActiveSession, AHost.Warning, TAtlasPasteAsRules.New);
end;

class procedure TAtlasTypingComposition.Uninstall;
begin
  TAtlasIdePasteAs.Uninstall;
  TAtlasIdeSmartPaste.Uninstall;
  TAtlasTypingGhostComposition.Uninstall;
  TAtlasIdePatternContinuation.Uninstall;
  TAtlasIdeSmartIndent.Uninstall;
  TAtlasIdeCommentContinuation.Uninstall;
  TAtlasIdeStatementCompletion.Uninstall;
  TAtlasIdeNewLine.Uninstall;
  TAtlasIdeBlockComment.Uninstall;
end;

end.
