/// <summary>Setzt das Feature der Tipphilfen zusammen und meldet das Hosting an und ab.</summary>
/// <remarks>
/// Setzt das Feature der Tipphilfen zusammen: Blockkommentar (#703), neue Zeile (#700), Anweisung vervollständigen
/// (#697), Kommentar und Muster fortsetzen (#696, #671), Einrückung beim Tippen (#1827), gelernte Vorschläge und
/// Schattentext (#1890, Teil Composition.Ghost), Einfügen mit uses-Ergänzung (#515) und als Delphi-Typen (#2558).
/// Install legt die Objekte des Hostings mit den Regeln und den Diensten aus der Shell (TAtlasTypingHost) an, Uninstall
/// gibt sie rückwärts frei. Die Befehle (TAtlasTypingActions) setzt die Shell; ohne Install tun sie nichts.</remarks>
unit Atlas.IDE.Editor.Typing.Composition;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Editor.Typing.Contract.Actions,
  Atlas.IDE.Editor.Typing.Hosting.Ghost,
  Atlas.IDE.Editor.Typing.Hosting.BlockComment,
  Atlas.IDE.Editor.Typing.Hosting.NewLine,
  Atlas.IDE.Editor.Typing.Hosting.StatementCompletion,
  Atlas.IDE.Editor.Typing.Hosting.EnterWatch,
  Atlas.IDE.Editor.Typing.Hosting.CommentContinuation,
  Atlas.IDE.Editor.Typing.Hosting.SmartIndent,
  Atlas.IDE.Editor.Typing.Hosting.PatternContinuation,
  Atlas.IDE.Editor.Typing.Hosting.SmartPaste,
  Atlas.IDE.Editor.Typing.Hosting.PasteAs,
  Atlas.IDE.Editor.Typing.Contract.GhostProviders,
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

  /// <summary>Besitzer der Tipphilfen.</summary>
  TAtlasTypingComposition = record
  private class var
    FBlockComment: TAtlasIdeBlockComment;
    FNewLine: TAtlasIdeNewLine;
    FStatement: TAtlasIdeStatementCompletion;
    /// <summary>Erkennt Enter für Kommentar, Einrückung, Muster und Schattentext; lebt länger als sie.</summary>
    FEnterWatch: TAtlasEnterWatch;
    FComment: TAtlasIdeCommentContinuation;
    FSmartIndent: TAtlasIdeSmartIndent;
    FPattern: TAtlasIdePatternContinuation;
    FSmartPaste: TAtlasIdeSmartPaste;
    FPasteAs: TAtlasIdePasteAs;
  public
    /// <summary>Befehle des Hostings; ohne Install tun sie nichts.</summary>
    class function Actions: TAtlasTypingActions; static;
    /// <summary>Tipphilfen in Startreihenfolge anlegen; schon laufende gibt es vorher frei.</summary>
    class procedure Install(const AHost: TAtlasTypingHost); static;
    /// <summary>Tipphilfen in umgekehrter Reihenfolge freigeben.</summary>
    class procedure Uninstall; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Typing.Contract.NewLine,
  Atlas.IDE.Editor.Typing.Providers.BlockComment,
  Atlas.IDE.Editor.Typing.Providers.NewLine,
  Atlas.IDE.Editor.Typing.Providers.StatementCompletion,
  Atlas.IDE.Editor.Typing.Providers.CommentContinuation,
  Atlas.IDE.Editor.Typing.Providers.SmartIndent,
  Atlas.IDE.Editor.Typing.Providers.IndentUndo,
  Atlas.IDE.Editor.Typing.Providers.PatternContinuation,
  Atlas.IDE.Editor.Typing.Providers.SmartPaste,
  Atlas.IDE.Editor.Typing.Providers.PasteAs,
  Atlas.IDE.Editor.Typing.Hosting.LearnedSuggestions,
  Atlas.IDE.Editor.Typing.Composition.Ghost;

/// <summary>Vorschläge verwerfen, wenn die Ansicht wechselt.</summary>
procedure AddDismissActions(var AActions: TAtlasTypingActions);
begin
  AActions.PatternDismiss :=
    procedure
    begin
      if TAtlasTypingComposition.FPattern <> nil then
      begin
        TAtlasTypingComposition.FPattern.Dismiss;
      end;
    end;
  AActions.GhostDismiss :=
    procedure
    begin
      if TAtlasTypingGhostComposition.Ghost <> nil then
      begin
        TAtlasTypingGhostComposition.Ghost.Dismiss;
      end;
    end;
  AActions.SmartPasteDismiss :=
    procedure
    begin
      if TAtlasTypingComposition.FSmartPaste <> nil then
      begin
        TAtlasTypingComposition.FSmartPaste.Dismiss;
      end;
    end;
end;

/// <summary>Reaktionen auf jede Änderung im Editor.</summary>
procedure AddModifiedActions(var AActions: TAtlasTypingActions);
begin
  AActions.PatternModified :=
    procedure
    begin
      if TAtlasTypingComposition.FPattern <> nil then
      begin
        TAtlasTypingComposition.FPattern.EditorModified;
      end;
    end;
  AActions.EnterModified :=
    procedure(AView: IInterface)
    begin
      if TAtlasTypingComposition.FEnterWatch <> nil then
      begin
        TAtlasTypingComposition.FEnterWatch.ViewModified(AView);
      end;
    end;
  AActions.SmartIndentModified :=
    procedure(AView: IInterface)
    begin
      if TAtlasTypingComposition.FSmartIndent <> nil then
      begin
        TAtlasTypingComposition.FSmartIndent.ViewModified(AView);
      end;
    end;
  AActions.GhostModified :=
    procedure
    begin
      if TAtlasTypingGhostComposition.Ghost <> nil then
      begin
        TAtlasTypingGhostComposition.Ghost.EditorModified;
      end;
    end;
  AActions.SmartPasteModified :=
    procedure
    begin
      if TAtlasTypingComposition.FSmartPaste <> nil then
      begin
        TAtlasTypingComposition.FSmartPaste.EditorModified;
      end;
    end;
end;

/// <summary>Befehle für Tasten und Menü.</summary>
procedure AddCommandActions(var AActions: TAtlasTypingActions);
begin
  AActions.ToggleBlockComment :=
    procedure
    begin
      if TAtlasTypingComposition.FBlockComment <> nil then
      begin
        TAtlasTypingComposition.FBlockComment.Run;
      end;
    end;
  AActions.CompleteStatement :=
    procedure
    begin
      if TAtlasTypingComposition.FStatement <> nil then
      begin
        TAtlasTypingComposition.FStatement.Run;
      end;
    end;
  AActions.NewLine :=
    procedure(ADirection: TAtlasNewLineDirection)
    begin
      if TAtlasTypingComposition.FNewLine <> nil then
      begin
        TAtlasTypingComposition.FNewLine.Run(ADirection);
      end;
    end;
  AActions.LearnedEnabled :=
    function: Boolean
    begin
      Result := TAtlasIdeLearnedSuggestions.Enabled;
    end;
  AActions.ShowLearned :=
    procedure
    begin
      if TAtlasTypingGhostComposition.Learned <> nil then
      begin
        TAtlasTypingGhostComposition.Learned.ShowPatterns;
      end;
    end;
  AActions.TryUndoIndent :=
    function: Boolean
    begin
      Result := (TAtlasTypingComposition.FSmartIndent <> nil) and TAtlasTypingComposition.FSmartIndent.TryUndo;
    end;
  AActions.PasteAs :=
    procedure
    begin
      if TAtlasTypingComposition.FPasteAs <> nil then
      begin
        TAtlasTypingComposition.FPasteAs.Run;
      end;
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

/// <summary>Was gelernte Vorschläge und Schattentext aus AHost brauchen.</summary>
function GhostHost(const AHost: TAtlasTypingHost): TAtlasTypingGhostHost;
begin
  Result.Session := AHost.Session;
  Result.Message := AHost.Message;
  Result.Providers := AHost.GhostProviders;
  Result.Busy := AHost.Busy;
  Result.Status := AHost.GhostStatus;
  Result.Preview := AHost.Preview;
end;

class procedure TAtlasTypingComposition.Install(const AHost: TAtlasTypingHost);
begin
  Uninstall;
  FBlockComment := TAtlasIdeBlockComment.Create(AHost.Warning, TAtlasBlockCommentRules.New);
  FNewLine := TAtlasIdeNewLine.Create(TAtlasNewLineRules.New);
  // Anweisung vervollständigen (#697): Rumpf und case-Zweige vom Server.
  FStatement := TAtlasIdeStatementCompletion.Create(AHost.Warning,
    TAtlasStatementCompletionRules.New(AHost.ActiveSession));
  // Beobachtet Enter, ohne die Taste zu binden; die Reihenfolge der Handler ist die ihrer Anmeldung.
  FEnterWatch := TAtlasEnterWatch.Create;
  // Kommentar beim Enter fortsetzen (#696).
  FComment := TAtlasIdeCommentContinuation.Create(FEnterWatch, TAtlasCommentContinuationRules.New);
  // Einrückung beim Tippen (#1827): nach dem Kommentar, übernimmt die Zeile nie.
  // Strg+Z direkt danach nimmt nur die Einrückung zurück (#3325).
  FSmartIndent := TAtlasIdeSmartIndent.Create(FEnterWatch, AHost.Session, AHost.Busy, TAtlasSmartIndentRules.New,
    TAtlasIndentUndo.New);
  // Muster fortsetzen (#671): nach dem Kommentar, nie bei offener Vervollständigung.
  FPattern := TAtlasIdePatternContinuation.Create(FEnterWatch, AHost.Session, AHost.CompletionVisible,
    TAtlasPatternContinuationRules.New, AHost.Preview);
  // Gelernte Vorschläge und Schattentext (#1890): nach dem Muster, nur wenn es nichts vorschlägt.
  TAtlasTypingGhostComposition.Install(FEnterWatch, GhostHost(AHost));
  // Einfügen mit uses-Ergänzung (#515, experimentell): Ergebnis nur in der Meldungsansicht.
  FSmartPaste := TAtlasIdeSmartPaste.Create(FSmartIndent, AHost.Busy, AHost.Session, AHost.Message,
    TAtlasSmartPasteRules.New, AHost.CodeEdits);
  // Einfügen als Delphi-Typen (#2558): Befehl auf Abruf, startet den Server bei Bedarf.
  FPasteAs := TAtlasIdePasteAs.Create(AHost.ActiveSession, AHost.Warning, TAtlasPasteAsRules.New);
end;

class procedure TAtlasTypingComposition.Uninstall;
begin
  FreeAndNil(FPasteAs);
  FreeAndNil(FSmartPaste);
  TAtlasTypingGhostComposition.Uninstall;
  FreeAndNil(FPattern);
  FreeAndNil(FSmartIndent);
  FreeAndNil(FComment);
  FreeAndNil(FEnterWatch);
  FreeAndNil(FStatement);
  FreeAndNil(FNewLine);
  FreeAndNil(FBlockComment);
end;

end.
