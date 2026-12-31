/// <summary>Commit-Nachricht vorschlagen, verfeinern und auf Wunsch in den Commit-Dialog der IDE eintragen (#2587).
/// </summary>
/// <remarks>
/// - Suggest fragt den Server nach der Nachricht zu den geänderten Symbolen des aktiven Projekts. Steht der
///   Commit-Dialog der IDE offen und sein Feld ist leer oder enthält nur das Präfix des Issues, kommt sie dort hinein,
///   sonst in die Zwischenablage.
/// - Mit vcs.commitMessage.fillDialog schaut ein Takt nach dem Commit-Dialog und füllt sein Feld einmal. Vor dem
///   Eintragen wird noch einmal geprüft: Was der Benutzer inzwischen getippt hat, bleibt; ist der Dialog zu, verfällt
///   die Antwort still.
/// - Refine zeigt den Text des Commit-Dialogs bzw. den Vorschlag im Dialog „Commit-Nachricht verfeinern“ und ersetzt
///   ihn erst nach der Bestätigung. Den Server fragt es auch bei eigenem Text: Er nennt die geänderten Dateien, für
///   die assistants.exclude gilt.
/// Die Open Tools API nennt das Projekt eines Commit-Dialogs nicht; es gilt das aktive. Jeder Befehl zählt
/// FCommandRun weiter, jede Füllung durch den Takt FFillRun; Antworten älterer verfallen. So verdrängt der Takt keinen
/// laufenden Befehl. Suggest füllt denselben Dialog selbst und zählt darum beide weiter. Dienste und Umgebung kommen
/// aus der Shell (Install). Nur im Hauptthread; Protokoll ohne Inhalt.</remarks>
unit Atlas.IDE.VersionControl.CommitMessage.Hosting.Flow;

interface

uses
  System.SysUtils,
  Vcl.Forms,
  Vcl.StdCtrls,
  Atlas.IDE.Base.Foundation.AiText,
  Atlas.IDE.Base.Foundation.IssueWork,
  Atlas.IDE.VersionControl.CommitMessage.Contract;

type
  /// <summary>Schickt AArguments mit atlas.server.commitMessage an den Server; ADone bekommt die Antwort im
  /// Hauptthread. Rechnet der Server länger, bricht er ab, sobald AWanted False liefert. False ohne laufenden Server,
  /// dann kommt ADone nicht.</summary>
  TAtlasCommitMessageAsk = reference to function(const AArguments: string; const AWanted: TFunc<Boolean>;
    const ADone: TProc<string>): Boolean;

  /// <summary>Zeigt den Dialog zur Anfrage ARequest an den Anbieter AAi; ihre Aufgabe ist die Vorlage. True nach der
  /// Bestätigung, AText ist dann die neue Nachricht.</summary>
  TAtlasCommitMessageRefine = reference to function(const AAi: IAtlasAiText; const ARequest: TAtlasAiTextRequest;
    out AText: string): Boolean;

  /// <summary>Was der Vorschlag der Commit-Nachricht von außen bekommt (aus der Shell).</summary>
  TAtlasCommitMessageServices = record
    Plan: IAtlasCommitMessagePlan;
    /// <summary>vcs.commitMessage.fillDialog.</summary>
    FillDialog: TFunc<Boolean>;
    /// <summary>Projektdatei des aktiven Projekts in einer Arbeitskopie; '' ohne.</summary>
    ActiveProject: TFunc<string>;
    /// <summary>Aktives Issue zum Projekt; leer ohne Tracker oder ohne Issue.</summary>
    Issue: TFunc<string, TAtlasCommitIssue>;
    /// <summary>Vorderstes Fenster der IDE; der Takt erkennt daran einen neuen Commit-Dialog.</summary>
    Front: TFunc<TCustomForm>;
    /// <summary>Nachrichtenfeld des offenen Commit-Dialogs, auch hinter anderen Fenstern; nil ohne.</summary>
    Field: TFunc<TCustomMemo>;
    /// <summary>Anfrage an den Server.</summary>
    Ask: TAtlasCommitMessageAsk;
    /// <summary>Eingerichteter KI-Anbieter; nil ohne. Wird jedes Mal neu gefragt, weil Module kommen und gehen.
    /// </summary>
    Ai: TFunc<IAtlasAiText>;
    /// <summary>Dialog „Commit-Nachricht verfeinern“.</summary>
    Refine: TAtlasCommitMessageRefine;
    /// <summary>Text in die Zwischenablage.</summary>
    Copy: TProc<string>;
    /// <summary>Zeile in die Meldungsansicht.</summary>
    Report: TProc<string>;
  end;

  /// <summary>Vorschlag der Commit-Nachricht von außen: anhalten, Befehle und Einstellungen.</summary>
  TAtlasIdeCommitMessage = class
  private class var
    FState: IInterface;
  public
    /// <summary>Startet den Ablauf mit den Diensten aus der Shell.</summary>
    class procedure Install(const AServices: TAtlasCommitMessageServices); static;
    /// <summary>Hält den Ablauf an; Antworten, die noch unterwegs sind, verfallen.</summary>
    class procedure Uninstall; static;
    /// <summary>Befehl „Commit-Nachricht vorschlagen“.</summary>
    class procedure Suggest; static;
    /// <summary>Befehl „Commit-Nachricht mit KI-Assistent verfeinern …“.</summary>
    class procedure Refine; static;
    /// <summary>True, wenn ein KI-Anbieter eingerichtet ist.</summary>
    class function CanRefine: Boolean; static;
    /// <summary>Übernimmt vcs.commitMessage.fillDialog: Der Takt läuft nur, solange die Einstellung an ist.</summary>
    class procedure ApplySettings; static;
    /// <summary>Ein Takt: füllt einen neu geöffneten Commit-Dialog (Zeitgeber, Tests).</summary>
    class procedure Tick; static;
  end;

implementation

uses
  Winapi.Windows,
  Vcl.ExtCtrls,
  Atlas.Plugin.Lsp.Uris,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Windows.CommitDialog,
  Atlas.IDE.VersionControl.CommitMessage.Hosting.Texts;

const
  /// <summary>Abstand, in dem nach einem neuen Commit-Dialog geschaut wird, in ms.</summary>
  cTickMs = 700;

type
  /// <summary>Zugang zum laufenden Ablauf hinter FState.</summary>
  ICommitMessageState = interface
    ['{2C9A5E70-D1B4-4863-9F2E-7A60C3B8D415}']
    /// <summary>Hört auf; spätere Antworten verfallen.</summary>
    procedure Close;
    /// <summary>Vorschlag holen und eintragen oder kopieren.</summary>
    procedure Suggest;
    /// <summary>Vorhandenen Text bzw. Vorschlag verfeinern.</summary>
    procedure Refine;
    /// <summary>Ist ein KI-Anbieter eingerichtet?</summary>
    function CanRefine: Boolean;
    /// <summary>Takt nach der Einstellung ein- oder ausschalten.</summary>
    procedure ApplySettings;
    /// <summary>Neu geöffneten Commit-Dialog füllen.</summary>
    procedure Tick;
  end;

  /// <summary>Verwendet einen Vorschlag zum Issue, mit dem er gebildet wurde.</summary>
  TSuggestionUse = reference to procedure(const ASuggestion: TAtlasCommitSuggestion; const AIssue: TAtlasCommitIssue);

  /// <summary>Ablauf der Commit-Nachricht; lebt, bis die letzte Antwort da ist.</summary>
  TCommitMessageState = class(TInterfacedObject, ICommitMessageState)
  private
    FServices: TAtlasCommitMessageServices;
    FClosed: Boolean;
    /// <summary>Zählt jeden Befehl; Antworten eines älteren verfallen.</summary>
    FCommandRun: Integer;
    /// <summary>Zählt jede Füllung durch den Takt; Antworten einer älteren verfallen.</summary>
    FFillRun: Integer;
    FTimer: TTimer;
    FWatch: TAtlasCommitDialogWatch;
    /// <summary>Takt des Zeitgebers, geschützt.</summary>
    procedure TimerTick(Sender: TObject);
    /// <summary>Meldet AId ohne Platzhalter.</summary>
    procedure Report(AId: TAtlasCommitMessageTextId);
    /// <summary>Projekt des Auftrags; ohne eines wird das gemeldet.</summary>
    function Project: string;
    /// <summary>Fragt den Server nach dem Vorschlag zu AProject; AUse bekommt ihn, wenn AValid dann noch gilt. False
    /// ohne Server.</summary>
    function Ask(const AProject: string; const AValid: TFunc<Boolean>; const AUse: TSuggestionUse): Boolean;
    /// <summary>Beginnt einen Befehl; das Ergebnis sagt, ob er noch der letzte ist.</summary>
    function NewCommand: TFunc<Boolean>;
    /// <summary>Beginnt eine Füllung durch den Takt; das Ergebnis sagt, ob sie noch die letzte ist.</summary>
    function NewFill: TFunc<Boolean>;
    /// <summary>Gibt es etwas zu verwenden? Sonst wird der Grund gemeldet.</summary>
    function Usable(const ASuggestion: TAtlasCommitSuggestion): Boolean;
    /// <summary>Vorschlag in den offenen Commit-Dialog eintragen oder in die Zwischenablage kopieren.</summary>
    procedure Deliver(const ASuggestion: TAtlasCommitSuggestion; const AIssue: TAtlasCommitIssue);
    /// <summary>Eigenen Text im Commit-Dialog bzw. ohne ihn den Vorschlag verfeinern; ohne Antwort zu den geänderten
    /// Dateien geht nichts hinaus.</summary>
    procedure RefineSuggestion(const ASuggestion: TAtlasCommitSuggestion; const AIssue: TAtlasCommitIssue;
      const AProject: string);
    /// <summary>Dialog zu ARequest zeigen und die bestätigte Nachricht anstelle von AField eintragen bzw. kopieren.
    /// </summary>
    procedure RefineText(const ARequest: TAtlasAiTextRequest; const AField: string);
    { ICommitMessageState }
    procedure Close;
    procedure Suggest;
    procedure Refine;
    function CanRefine: Boolean;
    procedure ApplySettings;
    procedure Tick;
  public
    /// <summary>Ablauf mit den Diensten AServices; der Takt läuft erst nach ApplySettings.</summary>
    constructor Create(const AServices: TAtlasCommitMessageServices);
    destructor Destroy; override;
  end;

/// <summary>Trägt AText in AMemo ein; die Schreibmarke steht danach am Ende der ersten Zeile.</summary>
procedure EnterText(AMemo: TCustomMemo; const AText: string);
var
  mBreak: Integer;
begin
  TAtlasCommitDialog.SetText(AMemo, AText);
  mBreak := Pos(#13, AText);
  if mBreak > 0 then
  begin
    AMemo.SelStart := mBreak - 1;
  end;
end;

{ TCommitMessageState }

constructor TCommitMessageState.Create(const AServices: TAtlasCommitMessageServices);
begin
  inherited Create;
  FServices := AServices;
end;

destructor TCommitMessageState.Destroy;
begin
  Close;
  inherited Destroy;
end;

procedure TCommitMessageState.Close;
begin
  FClosed := True;
  Inc(FCommandRun);
  Inc(FFillRun);
  FreeAndNil(FTimer);
  FreeAndNil(FWatch);
  FServices := Default(TAtlasCommitMessageServices);
end;

procedure TCommitMessageState.ApplySettings;
begin
  if FClosed or not FServices.FillDialog() then
  begin
    FreeAndNil(FTimer);
    FreeAndNil(FWatch);
  end
  else if FTimer = nil then
  begin
    FWatch := TAtlasCommitDialogWatch.Create;
    FTimer := TTimer.Create(nil);
    FTimer.Interval := cTickMs;
    FTimer.OnTimer := TimerTick;
  end;
end;

procedure TCommitMessageState.TimerTick(Sender: TObject);
begin
  if Application.Active then
  begin
    TAtlasGuard.Run(TAtlasFeature.CommitMessage, Tick);
  end;
end;

procedure TCommitMessageState.Report(AId: TAtlasCommitMessageTextId);
begin
  FServices.Report(TAtlasCommitMessageTexts.Text(AId));
end;

function TCommitMessageState.Project: string;
begin
  Result := FServices.ActiveProject();
  if Result = '' then
  begin
    Report(TAtlasCommitMessageTextId.NoProject);
  end;
end;

function TCommitMessageState.NewCommand: TFunc<Boolean>;
var
  mRun: Integer;
begin
  Inc(FCommandRun);
  mRun := FCommandRun;
  Result :=
    function: Boolean
    begin
      Result := mRun = FCommandRun;
    end;
end;

function TCommitMessageState.NewFill: TFunc<Boolean>;
var
  mRun: Integer;
begin
  Inc(FFillRun);
  mRun := FFillRun;
  Result :=
    function: Boolean
    begin
      Result := mRun = FFillRun;
    end;
end;

function TCommitMessageState.Ask(const AProject: string; const AValid: TFunc<Boolean>;
  const AUse: TSuggestionUse): Boolean;
var
  mKeep: ICommitMessageState;
  mIssue: TAtlasCommitIssue;
  mUse: TSuggestionUse;
  mValid: TFunc<Boolean>;
begin
  mKeep := Self;
  mUse := AUse;
  mValid := AValid;
  mIssue := FServices.Issue(AProject);
  Result := FServices.Ask(
    FServices.Plan.Arguments(TLspUris.FromPath(AProject), FServices.Plan.FirstLine(mIssue)),
    function: Boolean
    begin
      Result := (mKeep <> nil) and not FClosed and mValid();
    end,
    procedure(AAnswer: string)
    begin
      if (mKeep <> nil) and not FClosed and mValid() then
      begin
        mUse(FServices.Plan.Read(AAnswer), mIssue);
      end;
    end);
end;

function TCommitMessageState.Usable(const ASuggestion: TAtlasCommitSuggestion): Boolean;
begin
  Result := False;
  case ASuggestion.Status of
    TAtlasCommitSuggestionStatus.NoVcs:
      FServices.Report(TAtlasCommitMessageTexts.Fmt(TAtlasCommitMessageTextId.NoVcs, [ASuggestion.Reason]));
    TAtlasCommitSuggestionStatus.Failed:
      Report(TAtlasCommitMessageTextId.Failed);
  else
    Result := Trim(ASuggestion.Text) <> '';
    if not Result then
    begin
      Report(TAtlasCommitMessageTextId.NoChanges);
    end;
  end;
end;

procedure TCommitMessageState.Deliver(const ASuggestion: TAtlasCommitSuggestion; const AIssue: TAtlasCommitIssue);
var
  mMemo: TCustomMemo;
begin
  if not Usable(ASuggestion) then
  begin
    Exit;
  end;
  mMemo := FServices.Field();
  if (mMemo <> nil) and FServices.Plan.MayFill(TAtlasCommitDialog.TextOf(mMemo), AIssue) then
  begin
    EnterText(mMemo, ASuggestion.Text);
    Report(TAtlasCommitMessageTextId.Filled);
    Exit;
  end;
  FServices.Copy(ASuggestion.Text);
  if mMemo <> nil then
  begin
    Report(TAtlasCommitMessageTextId.FieldUsed);
  end
  else
  begin
    Report(TAtlasCommitMessageTextId.Copied);
  end;
end;

procedure TCommitMessageState.Suggest;
var
  mProject: string;
begin
  mProject := Project;
  if mProject = '' then
  begin
    Exit;
  end;
  // Eine Füllung, die noch unterwegs ist, käme sonst zuerst, und der Befehl fände das Feld belegt.
  Inc(FFillRun);
  if not Ask(mProject, NewCommand(), Deliver) then
  begin
    Report(TAtlasCommitMessageTextId.NoServer);
  end;
end;

procedure TCommitMessageState.Tick;
var
  mMemo: TCustomMemo;
  mWindow: HWND;
  mProject: string;
begin
  if FWatch = nil then
  begin
    Exit;
  end;
  mMemo := FWatch.Take(FServices.Front());
  if mMemo = nil then
  begin
    Exit;
  end;
  mProject := FServices.ActiveProject();
  if (mProject = '') or
    not FServices.Plan.MayFill(TAtlasCommitDialog.TextOf(mMemo), FServices.Issue(mProject)) then
  begin
    Exit;
  end;
  mWindow := mMemo.Handle;
  if not Ask(mProject, NewFill(),
    procedure(const ASuggestion: TAtlasCommitSuggestion; const AIssue: TAtlasCommitIssue)
    var
      mOpen: TCustomMemo;
    begin
      // Der Dialog kann inzwischen zu sein, und der Benutzer kann getippt haben.
      mOpen := FServices.Field();
      if (ASuggestion.Text <> '') and (mOpen <> nil) and (mOpen.Handle = mWindow) and
        FServices.Plan.MayFill(TAtlasCommitDialog.TextOf(mOpen), AIssue) then
      begin
        EnterText(mOpen, ASuggestion.Text);
      end;
    end) then
  begin
    // Der Server startet vielleicht noch: beim nächsten Takt wieder.
    FWatch.Forget(mMemo);
  end;
end;

function TCommitMessageState.CanRefine: Boolean;
begin
  Result := not FClosed and (FServices.Ai() <> nil);
end;

procedure TCommitMessageState.Refine;
var
  mProject: string;
begin
  if not CanRefine then
  begin
    Report(TAtlasCommitMessageTextId.NoAi);
    Exit;
  end;
  mProject := Project;
  if (mProject <> '') and not Ask(mProject, NewCommand(),
    procedure(const ASuggestion: TAtlasCommitSuggestion; const AIssue: TAtlasCommitIssue)
    begin
      RefineSuggestion(ASuggestion, AIssue, mProject);
    end) then
  begin
    Report(TAtlasCommitMessageTextId.NoServer);
  end;
end;

procedure TCommitMessageState.RefineSuggestion(const ASuggestion: TAtlasCommitSuggestion;
  const AIssue: TAtlasCommitIssue; const AProject: string);
var
  mMemo: TCustomMemo;
  mField, mDraft: string;
  mOwn: Boolean;
begin
  mField := '';
  mMemo := FServices.Field();
  if mMemo <> nil then
  begin
    mField := TAtlasCommitDialog.TextOf(mMemo);
  end;
  mOwn := not FServices.Plan.MayFill(mField, AIssue);
  mDraft := ASuggestion.Text;
  if mOwn then
  begin
    mDraft := mField;
  end;
  // Eigener Text braucht vom Vorschlag nur die Dateien; ohne geänderte Symbole gibt es keine.
  if (mOwn and (ASuggestion.Status in [TAtlasCommitSuggestionStatus.Ready, TAtlasCommitSuggestionStatus.Empty])) or
    Usable(ASuggestion) then
  begin
    RefineText(FServices.Plan.RefineRequest(mDraft, AProject, ASuggestion.Files), mField);
  end;
end;

procedure TCommitMessageState.RefineText(const ARequest: TAtlasAiTextRequest; const AField: string);
var
  mAi: IAtlasAiText;
  mMemo: TCustomMemo;
  mText: string;
begin
  mAi := FServices.Ai();
  // Der Dialog ist modal: Danach kann das Modul angehalten sein.
  if (mAi = nil) or not FServices.Refine(mAi, ARequest, mText) or FClosed then
  begin
    Exit;
  end;
  mMemo := FServices.Field();
  if (mMemo <> nil) and (TAtlasCommitDialog.TextOf(mMemo) = AField) then
  begin
    EnterText(mMemo, mText);
    Report(TAtlasCommitMessageTextId.Filled);
  end
  else
  begin
    FServices.Copy(mText);
    Report(TAtlasCommitMessageTextId.Copied);
  end;
end;

{ TAtlasIdeCommitMessage }

/// <summary>Führt AProc mit dem laufenden Ablauf AState aus; nichts, solange keiner läuft.</summary>
procedure WithState(const AState: IInterface; const AProc: TProc<ICommitMessageState>);
var
  mState: ICommitMessageState;
begin
  if Supports(AState, ICommitMessageState, mState) then
  begin
    AProc(mState);
  end;
end;

class procedure TAtlasIdeCommitMessage.Install(const AServices: TAtlasCommitMessageServices);
begin
  Uninstall;
  FState := TCommitMessageState.Create(AServices);
  ApplySettings;
end;

class procedure TAtlasIdeCommitMessage.Uninstall;
begin
  WithState(FState,
    procedure(AState: ICommitMessageState)
    begin
      AState.Close;
    end);
  FState := nil;
end;

class procedure TAtlasIdeCommitMessage.Suggest;
begin
  WithState(FState,
    procedure(AState: ICommitMessageState)
    begin
      AState.Suggest;
    end);
end;

class procedure TAtlasIdeCommitMessage.Refine;
begin
  WithState(FState,
    procedure(AState: ICommitMessageState)
    begin
      AState.Refine;
    end);
end;

class function TAtlasIdeCommitMessage.CanRefine: Boolean;
var
  mState: ICommitMessageState;
begin
  Result := Supports(FState, ICommitMessageState, mState) and mState.CanRefine;
end;

class procedure TAtlasIdeCommitMessage.ApplySettings;
begin
  WithState(FState,
    procedure(AState: ICommitMessageState)
    begin
      AState.ApplySettings;
    end);
end;

class procedure TAtlasIdeCommitMessage.Tick;
begin
  WithState(FState,
    procedure(AState: ICommitMessageState)
    begin
      AState.Tick;
    end);
end;

end.
