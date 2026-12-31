/// <summary>Ablauf der Ursachensuche in der IDE: verursachender Commit und verursachende Änderung zu einem roten
/// Test.</summary>
/// <remarks>
/// Ablauf der Suchen in der IDE:
/// - „Verursachenden Commit suchen“ (#3932, tests.breakingCommit) und „Ursache unter meinen Änderungen suchen“ (#4003,
///   tests.breakingChange) am Test am Cursor (Palette) oder an den gewählten Tests (Kontextmenü des Fensters
///   „Atlas-Tests“). Gesucht wird für den ersten der Tests, der in dieser Sitzung rot war; ein einzelner Test darf auch
///   ohne Lauf dieser Sitzung gewählt sein (der Server prüft zuerst selbst, ob er rot ist).
/// - Die Arbeit macht das Werkzeug find_breaking_commit bzw. find_breaking_change in einem eigenen Serverprozess: Es
///   baut in einer eigenen Arbeitskopie; Dateien und Projekte des Benutzers bleiben unberührt, und das Ergebnis ist
///   dasselbe wie über MCP. Es läuft höchstens eine Suche.
/// - Fortschritt und Abbrechen: Testing.Internals.BreakingProgress. Nach dem Abbrechen räumt der Server auf und
///   antwortet, erst dann ist die Suche zu Ende; ein zweites Abbrechen wartet darauf nicht.
/// - Ergebnis: Aussage und Blöcke in der Meldungsansicht und das Fenster (IAtlasBreakingWindows) mit „Zum Commit“,
///   „Vergleich“ bzw. „Vergleichen“ und „Block zurücknehmen“ (rückgängig machbar) oder „Guten Stand wählen …“, das
///   erneut sucht.
/// Alles außer den Texten kommt über TAtlasBreakingHooks von der Shell. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.BreakingRun;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.IDE.Base.Foundation.ServerTools,
  Atlas.IDE.Tests.Testing.Internals.BreakingProgress,
  Atlas.IDE.Tests.Testing.Internals.BreakingResult,
  Atlas.IDE.Tests.Testing.Contract.BreakingSearch;

type
  /// <summary>Testprojekt (.dproj) zur Testunit AFileName bestimmen, bei mehreren nach Rückfrage; ADone nur mit
  /// Projekt.</summary>
  TAtlasBreakingResolveProc = reference to procedure(const AFileName: string; const ADone: TProc<string>);
  /// <summary>Testunit und Namen des Tests am Cursor; False mit Meldung.</summary>
  TAtlasBreakingCursorFunc = reference to function(out AFileName: string; out ANames: TArray<string>): Boolean;
  /// <summary>Der erste der Tests ANames, der in einem Lauf von AProject in dieser Sitzung rot war; '' ohne.</summary>
  TAtlasBreakingFailedFunc = reference to function(const AProject: string; const ANames: TArray<string>): string;
  /// <summary>Werkzeug des Servers starten; nil mit Grund, wenn es nicht geht.</summary>
  TAtlasBreakingToolFunc = reference to function(const ACall: TAtlasServerToolCall; out AReason: string):
    IAtlasServerToolRun;

  /// <summary>Unterschiede von ACommit im Repository ARoot zeigen; AAfter im Hauptthread, wenn das Fenster wieder zu
  /// ist oder es keines gab.</summary>
  TAtlasBreakingCompareProc = reference to procedure(const ARoot: string; const ACommit: TAtlasBreakingCommit;
    const AAfter: TProc);

  /// <summary>Was die Suchen von der IDE brauchen.</summary>
  TAtlasBreakingHooks = record
    /// <summary>Zeile in der Meldungsansicht.</summary>
    Say: TProc<string>;
    /// <summary>Testprojekt zur Testunit.</summary>
    Resolve: TAtlasBreakingResolveProc;
    /// <summary>Test am Cursor.</summary>
    AtCursor: TAtlasBreakingCursorFunc;
    /// <summary>Roter Test unter den gewählten.</summary>
    FirstFailed: TAtlasBreakingFailedFunc;
    /// <summary>Werkzeuge des Servers.</summary>
    StartTool: TAtlasBreakingToolFunc;
    /// <summary>Dateien des Commits im Repository (erster Wert: sein Ordner) zeigen.</summary>
    ShowCommit: TProc<string, TAtlasBreakingCommit>;
    /// <summary>Unterschiede des Commits im Repository zeigen.</summary>
    CompareCommit: TAtlasBreakingCompareProc;
    /// <summary>Fenster.</summary>
    Windows: IAtlasBreakingWindows;
    /// <summary>Statusfeld und Fenster „Atlas-Tests“.</summary>
    Progress: TAtlasBreakingProgressHooks;
  end;

  /// <summary>Beide Suchen; höchstens eine läuft.</summary>
  TAtlasIdeBreakingSearch = class
  private type
    /// <summary>Lebt, solange die Suche lebt; späte Rückrufe prüfen es.</summary>
    TAlive = class(TInterfacedObject)
    public
      /// <summary>Gibt es das Objekt noch?</summary>
      Alive: Boolean;
    end;
  private
    /// <summary>Merker für späte Rückrufe.</summary>
    FAlive: TAlive;
    /// <summary>Hält FAlive.</summary>
    FAliveRef: IInterface;
    /// <summary>Dienste der IDE.</summary>
    FHooks: TAtlasBreakingHooks;
    /// <summary>Statusfeld und Zeile im Fenster.</summary>
    FProgress: TAtlasBreakingProgress;
    /// <summary>Laufendes Werkzeug; nil, wenn nichts läuft.</summary>
    FRun: IAtlasServerToolRun;
    /// <summary>Laufende bzw. letzte Suche.</summary>
    FKind: TAtlasBreakingKind;
    /// <summary>Testprojekt (.dproj).</summary>
    FProject: string;
    /// <summary>Voller Name des Tests.</summary>
    FTest: string;
    /// <summary>Wurzel des Repositorys.</summary>
    FRoot: string;
    /// <summary>Vom Benutzer gewählter guter Stand; '' = der Server nimmt den letzten Tag davor.</summary>
    FGood: string;
    /// <summary>Beginn der Suche (Ortszeit, wie das Alter der Dateien).</summary>
    FStartedOn: TDateTime;
    /// <summary>Abbruch schon verlangt?</summary>
    FCancelled: Boolean;
    /// <summary>Suche AKind für die Tests ANames aus AFileName, wenn sie eingeschaltet ist und Tests laufen dürfen.
    /// </summary>
    procedure Launch(AKind: TAtlasBreakingKind; const AFileName: string; const ANames: TArray<string>);
    /// <summary>Suche AKind im Testprojekt AProject: roten Test und Repository bestimmen, dann starten.</summary>
    procedure Search(AKind: TAtlasBreakingKind; const AProject: string; const ANames: TArray<string>);
    /// <summary>Werkzeug starten.</summary>
    procedure StartRun;
    /// <summary>Aufruf des Werkzeugs mit seinen Rückrufen.</summary>
    function CallOf: TAtlasServerToolCall;
    /// <summary>Argumente des Werkzeugs als JSON.</summary>
    function ArgumentsJson: string;
    /// <summary>Fortschritt des Werkzeugs.</summary>
    procedure Progressed(ADone, ATotal: Integer);
    /// <summary>Ende des Werkzeugs: melden und bei einem Ergebnis das Fenster zeigen.</summary>
    procedure Ended(const AAnswer: TAtlasServerToolAnswer);
    /// <summary>Antwort des Werkzeugs zeigen; nach einem Abbruch nur melden, was sie noch sagt.</summary>
    procedure Answered(const AText: string);
    /// <summary>Aussage von AInfo und Blöcke von AResult in die Meldungsansicht.</summary>
    procedure SayResult(const AInfo: TAtlasBreakingInfo; const AResult: TAtlasBreakingResult);
    /// <summary>Fenster zu AInfo, bis der Benutzer es schließt oder etwas anderes als eine Ansicht wählt.</summary>
    procedure Present(const AInfo: TAtlasBreakingInfo; const AResult: TAtlasBreakingResult);
    /// <summary>Wie Present, aufgerufen später und nur, wenn es die Suche noch gibt und keine neue läuft.</summary>
    function PresentLater(const AInfo: TAtlasBreakingInfo; const AResult: TAtlasBreakingResult): TProc;
    /// <summary>Wahl AChoice zum Ergebnis AResult ausführen. True: Das Fenster AInfo soll gleich wiederkommen.
    /// </summary>
    function Perform(AChoice: TAtlasBreakingChoice; const AInfo: TAtlasBreakingInfo;
      const AResult: TAtlasBreakingResult): Boolean;
    /// <summary>Anderen guten Stand erfragen und erneut suchen.</summary>
    procedure SearchFromOtherState;
    /// <summary>Blöcke ABlocks nach einer Vorschau über den Bearbeitungseingang zurücknehmen; False, wenn der Benutzer
    /// die Vorschau verlässt.</summary>
    function Revert(const ABlocks: TArray<TAtlasBreakingBlock>): Boolean;
    /// <summary>Bearbeitung AEdit, die ABlocks zurücknimmt; False mit Meldung, wenn eine Datei nicht mehr dem Stand
    /// der Suche entspricht.</summary>
    function TryPlan(const ABlocks: TArray<TAtlasBreakingBlock>; out AEdit: TLspWorkspaceEdit): Boolean;
    /// <summary>Wahl im Statusfeld: Suche abbrechen, beim zweiten Mal nicht auf das Aufräumen warten.</summary>
    procedure CancelFromStatus;
    /// <summary>Ist die Datei AFileName seit dem Beginn der Suche auf der Platte und im Editor unverändert?</summary>
    function Untouched(AFileName: string): Boolean;
  public
    /// <summary>AHooks: alle Felder gesetzt.</summary>
    constructor Create(const AHooks: TAtlasBreakingHooks);
    /// <summary>Bricht eine laufende Suche ab.</summary>
    destructor Destroy; override;
    /// <summary>Ist die Suche AKind eingeschaltet?</summary>
    class function Wanted(AKind: TAtlasBreakingKind): Boolean; static;
    /// <summary>Befehl: Suche AKind für den Test am Cursor.</summary>
    procedure StartAtCursor(AKind: TAtlasBreakingKind);
    /// <summary>Suche AKind für die gewählten Tests ANames der Testunit AFileName.</summary>
    procedure StartNames(AKind: TAtlasBreakingKind; const AFileName: string; const ANames: TArray<string>);
    /// <summary>Laufende Suche abbrechen; nichts ohne und nichts, wenn sie schon aufräumt.</summary>
    procedure Cancel;
    /// <summary>Läuft eine Suche?</summary>
    function Running: Boolean;
  end;

implementation

uses
  System.JSON,
  Atlas.Text.Json,
  Atlas.Text.Lines,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Settings.Access,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Detection,
  Atlas.IDE.Tests.Testing.Internals.BreakingReport,
  Atlas.IDE.Tests.Testing.Internals.BreakingRevert,
  Atlas.IDE.Tests.Testing.Internals.BreakingTexts,
  Atlas.IDE.Tests.Testing.Internals.Debug,
  Atlas.IDE.Tests.Testing.Internals.Host,
  Atlas.IDE.Tests.Testing.Internals.Settings;

const
  /// <summary>Werkzeug des Servers je Suche.</summary>
  cTools: array[TAtlasBreakingKind] of string = ('find_breaking_commit', 'find_breaking_change');
  /// <summary>Meldung zum Beginn je Suche.</summary>
  cStarted: array[TAtlasBreakingKind] of TAtlasBreakingTextId = (TAtlasBreakingTextId.StartedCommit,
    TAtlasBreakingTextId.StartedChange);

/// <summary>ALines als ein Text ohne Leerraum am Ende.</summary>
function Joined(const ALines: TArray<string>): string;
begin
  Result := string.Join(#10, ALines).TrimRight;
end;

{ TAtlasIdeBreakingSearch }

constructor TAtlasIdeBreakingSearch.Create(const AHooks: TAtlasBreakingHooks);
var
  mAlive: TAlive;
  mKeep: IInterface;
begin
  inherited Create;
  FHooks := AHooks;
  FAlive := TAlive.Create;
  FAlive.Alive := True;
  FAliveRef := FAlive;
  mAlive := FAlive;
  mKeep := FAliveRef;
  FProgress := TAtlasBreakingProgress.Create(AHooks.Progress,
    procedure
    begin
      // Das Menü kann seine Wahl erst melden, wenn die Suche schon frei ist.
      if (mKeep <> nil) and mAlive.Alive then
      begin
        CancelFromStatus;
      end;
    end);
end;

destructor TAtlasIdeBreakingSearch.Destroy;
begin
  if FAlive <> nil then
  begin
    FAlive.Alive := False;
  end;
  CancelFromStatus;
  FRun := nil;
  FreeAndNil(FProgress);
  FAliveRef := nil;
  inherited Destroy;
end;

class function TAtlasIdeBreakingSearch.Wanted(AKind: TAtlasBreakingKind): Boolean;
begin
  if AKind = TAtlasBreakingKind.Commit then
  begin
    Result := TAtlasTestingSettings.Current.TestsBreakingCommit;
  end
  else
  begin
    Result := TAtlasTestingSettings.Current.TestsBreakingChange;
  end;
end;

procedure TAtlasIdeBreakingSearch.StartAtCursor(AKind: TAtlasBreakingKind);
var
  mFileName: string;
  mNames: TArray<string>;
begin
  if FHooks.AtCursor(mFileName, mNames) then
  begin
    Launch(AKind, mFileName, mNames);
  end;
end;

procedure TAtlasIdeBreakingSearch.StartNames(AKind: TAtlasBreakingKind; const AFileName: string;
  const ANames: TArray<string>);
begin
  Launch(AKind, AFileName, ANames);
end;

procedure TAtlasIdeBreakingSearch.Launch(AKind: TAtlasBreakingKind; const AFileName: string;
  const ANames: TArray<string>);
var
  mNames: TArray<string>;
  mAlive: TAlive;
  mKeep: IInterface;
begin
  if (Length(ANames) = 0) or not Wanted(AKind) then
  begin
    Exit;
  end;
  if not TAtlasTestDebug.RunWanted(TAtlasSettings.Current) then
  begin
    FHooks.Say(TAtlasStrings.Text(TAtlasTextId.TestsRunOff));
    Exit;
  end;
  if Running then
  begin
    FHooks.Say(TAtlasBreakingStrings.Text(TAtlasBreakingTextId.Busy));
    Exit;
  end;
  mNames := ANames;
  mAlive := FAlive;
  mKeep := FAliveRef;
  FHooks.Resolve(AFileName,
    procedure(AProject: string)
    begin
      // Die Wahl des Testprojekts in der Palette kann kommen, wenn die Suche schon frei ist.
      if (mKeep <> nil) and mAlive.Alive then
      begin
        Search(AKind, AProject, mNames);
      end;
    end);
end;

procedure TAtlasIdeBreakingSearch.Search(AKind: TAtlasBreakingKind; const AProject: string;
  const ANames: TArray<string>);
var
  mFolder: string;
begin
  // Während der Wahl des Testprojekts kann eine andere Suche begonnen haben.
  if Running then
  begin
    FHooks.Say(TAtlasBreakingStrings.Text(TAtlasBreakingTextId.Busy));
    Exit;
  end;
  FKind := AKind;
  FProject := AProject;
  FGood := '';
  FTest := FHooks.FirstFailed(AProject, ANames);
  if (FTest = '') and (Length(ANames) = 1) then
  begin
    FTest := ANames[0];
  end;
  if FTest = '' then
  begin
    FHooks.Say(TAtlasBreakingStrings.Text(TAtlasBreakingTextId.NoRedTest));
    Exit;
  end;
  mFolder := ExtractFileDir(AProject);
  FRoot := TAtlasVcsDetection.Find(mFolder, TAtlasVcsProvider.Git).Root;
  if FRoot = '' then
  begin
    FHooks.Say(TAtlasBreakingStrings.Fmt(TAtlasBreakingTextId.NoRepository, [mFolder]));
    Exit;
  end;
  StartRun;
end;

procedure TAtlasIdeBreakingSearch.StartRun;
var
  mReason: string;
begin
  FStartedOn := Now;
  FCancelled := False;
  FRun := FHooks.StartTool(CallOf, mReason);
  if FRun = nil then
  begin
    if mReason = '' then
    begin
      mReason := TAtlasBreakingStrings.Text(TAtlasBreakingTextId.NoServerTools);
    end;
    FHooks.Say(TAtlasBreakingStrings.Fmt(TAtlasBreakingTextId.NotStarted, [mReason]));
    Exit;
  end;
  FHooks.Say(TAtlasBreakingStrings.Fmt(cStarted[FKind], [FTest]));
  FProgress.Start(TAtlasBreakingStrings.Fmt(TAtlasBreakingTextId.StatusHint, [TAtlasBreakingReport.Title(FKind),
    FTest]));
end;

function TAtlasIdeBreakingSearch.CallOf: TAtlasServerToolCall;
var
  mAlive: TAlive;
  mKeep: IInterface;
begin
  mAlive := FAlive;
  mKeep := FAliveRef;
  Result := Default(TAtlasServerToolCall);
  Result.Folder := FRoot;
  Result.Tool := cTools[FKind];
  Result.ArgumentsJson := ArgumentsJson;
  // Der Benutzer hat genau diese Suche ausgelöst; der Server fragt vor dem ersten Bau.
  Result.Confirmed := True;
  Result.OnProgress :=
    procedure(ADone, ATotal: Integer)
    begin
      if (mKeep <> nil) and mAlive.Alive then
      begin
        Progressed(ADone, ATotal);
      end;
    end;
  Result.OnDone :=
    procedure(AAnswer: TAtlasServerToolAnswer)
    begin
      if (mKeep <> nil) and mAlive.Alive then
      begin
        Ended(AAnswer);
      end;
    end;
end;

function TAtlasIdeBreakingSearch.ArgumentsJson: string;
var
  mRoot: TJSONObject;
begin
  mRoot := TJSONObject.Create;
  if FKind = TAtlasBreakingKind.Commit then
  begin
    mRoot.AddPair('tests', TJsonBuild.Strings([FTest]));
    TJsonBuild.AddText(mRoot, 'good', FGood);
  end
  else
  begin
    mRoot.AddPair('test', FTest);
    TJsonBuild.AddText(mRoot, 'base', FGood);
  end;
  mRoot.AddPair('project', FProject);
  mRoot.AddPair('format', 'json');
  Result := TJsonBuild.TextAndFree(mRoot);
end;

procedure TAtlasIdeBreakingSearch.Progressed(ADone, ATotal: Integer);
begin
  if Running and FProgress.Step(ADone, ATotal) then
  begin
    FHooks.Say(TAtlasBreakingStrings.Fmt(TAtlasBreakingTextId.StepLine, [ADone, ATotal]));
  end;
end;

procedure TAtlasIdeBreakingSearch.Ended(const AAnswer: TAtlasServerToolAnswer);
var
  mInfo: TAtlasBreakingInfo;
begin
  FRun := nil;
  FProgress.Stop;
  case AAnswer.Outcome of
    TAtlasServerToolOutcome.Cancelled:
      FHooks.Say(TAtlasBreakingStrings.Text(TAtlasBreakingTextId.Cancelled));
    TAtlasServerToolOutcome.Disconnected:
      FHooks.Say(TAtlasBreakingStrings.Text(TAtlasBreakingTextId.Disconnected));
    TAtlasServerToolOutcome.Failed:
      begin
        // Ohne eigene Wahl nimmt die Änderungssuche HEAD: Daran liegt der Fehler dann nicht.
        mInfo := TAtlasBreakingReport.Refused(FKind, AAnswer.Text,
          (FKind = TAtlasBreakingKind.Commit) or (FGood <> ''));
        SayResult(mInfo, Default(TAtlasBreakingResult));
        Present(mInfo, Default(TAtlasBreakingResult));
      end;
    TAtlasServerToolOutcome.Answered:
      Answered(AAnswer.Text);
  end;
end;

procedure TAtlasIdeBreakingSearch.Answered(const AText: string);
var
  mResult: TAtlasBreakingResult;
  mInfo: TAtlasBreakingInfo;
begin
  if not TAtlasBreakingResult.TryRead(FKind, AText, mResult) then
  begin
    FHooks.Say(TAtlasBreakingStrings.Text(TAtlasBreakingTextId.NoAnswer));
    Exit;
  end;
  if (mResult.Status = TAtlasBreakingStatus.Cancelled) and (mResult.Steps = nil) then
  begin
    FHooks.Say(TAtlasBreakingStrings.Text(TAtlasBreakingTextId.Cancelled));
    Exit;
  end;
  mInfo := TAtlasBreakingReport.Info(mResult);
  SayResult(mInfo, mResult);
  if mResult.Status <> TAtlasBreakingStatus.Cancelled then
  begin
    Present(mInfo, mResult);
  end;
end;

procedure TAtlasIdeBreakingSearch.SayResult(const AInfo: TAtlasBreakingInfo; const AResult: TAtlasBreakingResult);
var
  mLine: string;
begin
  FHooks.Say(TAtlasBreakingStrings.Fmt(TAtlasBreakingTextId.ResultLine, [AInfo.Title, AInfo.Summary]));
  for mLine in TAtlasBreakingReport.BlockLines(AResult) do
  begin
    FHooks.Say(mLine);
  end;
end;

procedure TAtlasIdeBreakingSearch.Present(const AInfo: TAtlasBreakingInfo; const AResult: TAtlasBreakingResult);
var
  mAlive: TAlive;
  mKeep: IInterface;
  mChoice: TAtlasBreakingChoice;
  mAgain: Boolean;
begin
  mAlive := FAlive;
  mKeep := FAliveRef;
  repeat
    mChoice := FHooks.Windows.Report(AInfo);
    // Solange das Fenster offen war, kann das Modul abgemeldet worden sein.
    if (mKeep = nil) or not mAlive.Alive then
    begin
      Exit;
    end;
    mAgain := Perform(mChoice, AInfo, AResult);
  until not mAgain or not mAlive.Alive;
end;

function TAtlasIdeBreakingSearch.PresentLater(const AInfo: TAtlasBreakingInfo; const AResult: TAtlasBreakingResult):
  TProc;
var
  mAlive: TAlive;
  mKeep: IInterface;
  mInfo: TAtlasBreakingInfo;
  mResult: TAtlasBreakingResult;
  mRoot: string;
begin
  mAlive := FAlive;
  mKeep := FAliveRef;
  mInfo := AInfo;
  mResult := AResult;
  mRoot := FRoot;
  Result :=
    procedure
    begin
      if (mKeep <> nil) and mAlive.Alive and not Running then
      begin
        // Inzwischen kann eine andere Suche in einem anderen Repository zu Ende sein.
        FRoot := mRoot;
        Present(mInfo, mResult);
      end;
    end;
end;

function TAtlasIdeBreakingSearch.Perform(AChoice: TAtlasBreakingChoice; const AInfo: TAtlasBreakingInfo;
  const AResult: TAtlasBreakingResult): Boolean;
begin
  Result := False;
  case AChoice of
    TAtlasBreakingChoice.Open:
      FHooks.ShowCommit(FRoot, AResult.Culprit);
    TAtlasBreakingChoice.Compare:
      begin
        // Nach dem Vergleichen kommt das Fenster wieder: „Zum Commit“ bzw. „Block zurücknehmen“ steht noch aus.
        Result := AResult.Kind = TAtlasBreakingKind.Change;
        if Result then
        begin
          FHooks.Windows.ShowDiff(AInfo.Title, TAtlasBreakingReport.BlockDiff(AResult.Blocks));
        end
        else
        begin
          FHooks.CompareCommit(FRoot, AResult.Culprit, PresentLater(AInfo, AResult));
        end;
      end;
    TAtlasBreakingChoice.ChooseGood:
      SearchFromOtherState;
    TAtlasBreakingChoice.Revert:
      Result := not Revert(AResult.Blocks);
    TAtlasBreakingChoice.Close:
      Result := False;
  end;
end;

procedure TAtlasIdeBreakingSearch.SearchFromOtherState;
var
  mGood: string;
begin
  mGood := FGood;
  if FHooks.Windows.AskGoodState(TAtlasBreakingStrings.Text(TAtlasBreakingTextId.GoodTitle),
    TAtlasBreakingStrings.Text(TAtlasBreakingTextId.GoodPrompt), mGood) and (Trim(mGood) <> '') then
  begin
    FGood := Trim(mGood);
    StartRun;
  end;
end;

function TAtlasIdeBreakingSearch.TryPlan(const ABlocks: TArray<TAtlasBreakingBlock>;
  out AEdit: TLspWorkspaceEdit): Boolean;
var
  mSources: TAtlasBreakingSources;
  mOutdated: string;
begin
  mSources.Text :=
    function(AFileName: string): string
    begin
      Result := TAtlasTestsHost.CurrentText(AFileName);
    end;
  mSources.Untouched := Untouched;
  Result := TAtlasBreakingRevert.TryBuild(FRoot, ABlocks, mSources, AEdit, mOutdated);
  if not Result then
  begin
    FHooks.Say(TAtlasBreakingStrings.Fmt(TAtlasBreakingTextId.RevertOutdated, [mOutdated]));
  end;
end;

function TAtlasIdeBreakingSearch.Revert(const ABlocks: TArray<TAtlasBreakingBlock>): Boolean;
var
  mEdit: TLspWorkspaceEdit;
  mDone: TAtlasWorkspaceEditResult;
begin
  Result := True;
  if not TryPlan(ABlocks, mEdit) then
  begin
    Exit;
  end;
  Result := TAtlasTestsHost.ConfirmEdit(TAtlasBreakingStrings.Text(TAtlasBreakingTextId.RevertTitle),
    TAtlasBreakingStrings.Text(TAtlasBreakingTextId.RevertHint),
    TAtlasBreakingStrings.Text(TAtlasBreakingTextId.RevertApply), mEdit);
  // Während der Vorschau kann ein anderes Programm die Datei geändert haben.
  if not Result or not TryPlan(ABlocks, mEdit) then
  begin
    Exit;
  end;
  mDone := TAtlasTestsHost.ApplyEdit(mEdit, TAtlasUnopenedPolicy.OpenInEditor,
    TAtlasBreakingStrings.Text(TAtlasBreakingTextId.RevertAction));
  if mDone.Error <> '' then
  begin
    FHooks.Say(TAtlasStrings.Fmt(TAtlasTextId.EditFailed, [mDone.Error]));
    Exit;
  end;
  FHooks.Say(TAtlasBreakingStrings.Fmt(TAtlasBreakingTextId.RevertDone, [Integer(Length(ABlocks)),
    TAtlasStrings.Text(TAtlasTextId.UndoMenu)]));
end;

function TAtlasIdeBreakingSearch.Untouched(AFileName: string): Boolean;
var
  mChanged: TDateTime;
begin
  Result := FileAge(AFileName, mChanged) and (mChanged <= FStartedOn) and
    (Joined(TTextLines.SplitLines(TAtlasTestsHost.CurrentText(AFileName))) =
    Joined(TAtlasTestsHost.DiskLines(AFileName)));
end;

procedure TAtlasIdeBreakingSearch.Cancel;
begin
  if not FCancelled then
  begin
    CancelFromStatus;
  end;
end;

procedure TAtlasIdeBreakingSearch.CancelFromStatus;
begin
  if Running then
  begin
    FCancelled := True;
    FProgress.Cancelling;
    FRun.Cancel;
  end;
end;

function TAtlasIdeBreakingSearch.Running: Boolean;
begin
  Result := FRun <> nil;
end;

end.
