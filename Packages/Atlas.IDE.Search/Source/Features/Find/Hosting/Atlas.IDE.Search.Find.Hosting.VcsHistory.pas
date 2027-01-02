/// <summary>Suche im Verlauf der Versionsverwaltung aus der Suchleiste: Lauf in Zeitscheiben, wachsende Liste,
/// Unterschied eines Commits.</summary>
/// <remarks>
/// Suche im Verlauf der Versionsverwaltung (#2289), Bereiche „Verlauf: Unit“ und „Verlauf: Projekt“. Enter bzw. „In
/// Meldungen“ beginnt sie; beim Tippen läuft nichts, denn über ein ganzes Repository braucht git Sekunden bis
/// Minuten. Der Server sucht in Scheiben von cSliceMs; nach jeder wachsen die Liste im Reiter „Atlas-Suche“ und der
/// Zähler, dann folgt die nächste. „Abbrechen“ heißt: keine weitere Scheibe. Nach cLegMs oder cLegCommits Treffern
/// hält der Lauf an, Enter setzt ihn fort. Der Hauptthread wartet nie.
///
/// Doppelklick auf einen Commit bzw. eine Datei darunter öffnet den Unterschied an der Stelle des Suchtexts, „Zuletzt
/// entfernt“ den des jüngsten Commits, der ihn herausgenommen hat.
///
/// Ein Lauf (THistoryRun) hält Suche, Stand und Ziel zusammen; der Lauf der Leiste ist der aktuelle, „Neu suchen“
/// einer festgehaltenen Liste (#2292) hat seinen eigenen und schreibt in deren Reiter. Dort setzt ihn kein Enter fort:
/// Er läuft ohne Pause bis zum Ende, bis der Reiter geschlossen oder erneut „Neu suchen“ gewählt wird. Die Antworten
/// des Servers erreichen einen Lauf nur, solange das Modul angemeldet ist (RunFindCommand) und die Suche läuft: Läufe
/// und Antworten können TAtlasIdeSearchVcsHistory überleben und prüfen zuerst seine Marke. Nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.Search.Find.Hosting.VcsHistory;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Search.Find.Contract,
  Atlas.IDE.Search.Find.Contract.VcsHistory,
  Atlas.IDE.Search.Find.Hosting.Counter,
  Atlas.IDE.Search.Find.Hosting.MessageList,
  Atlas.IDE.Search.Find.Hosting.Session;

type
  /// <summary>Ein Lauf der Suche im Verlauf.</summary>
  IAtlasHistoryRun = interface
    ['{0B6A5D3E-7F42-4C8A-9E15-D83B6F20A9C7}']
    /// <summary>Beginnen bzw. fortsetzen; False, wenn er läuft oder nichts mehr zu tun hat.</summary>
    function Go: Boolean;
    /// <summary>Anhalten, sobald die laufende Scheibe fertig ist.</summary>
    procedure Cancel;
    /// <summary>Nichts mehr schreiben, auch nicht die ausstehende Antwort. Lief er noch, steht vorher in der Liste,
    /// dass er angehalten hat.</summary>
    procedure Abandon;
    /// <summary>Reiter der festgehaltenen Liste; '' für den Lauf der Leiste.</summary>
    function Group: string;
    /// <summary>Antwort AJson des Servers auf eine Scheibe.</summary>
    procedure Take(const AJson: string);
    /// <summary>Läuft gerade eine Scheibe?</summary>
    function Running: Boolean;
    /// <summary>Gefundene Commits und wie weit die Suche ist.</summary>
    function State: TAtlasVcsHistoryState;
    /// <summary>Gehört der Lauf zur Suche AQuery?</summary>
    function Matches(const AQuery: TAtlasSearchQuery): Boolean;
    /// <summary>Unterschied des Commits ACommit in seiner Datei AFile öffnen.</summary>
    procedure OpenChange(ACommit, AFile: Integer);
  end;

  /// <summary>Suche im Verlauf der Versionsverwaltung: Läufe der Leiste und von „Neu suchen“.</summary>
  TAtlasIdeSearchVcsHistory = class
  private
    FSession: TAtlasIdeSearchSession;
    FMessages: TAtlasIdeSearchMessages;
    FCounter: TAtlasIdeSearchCounter;
    // Gilt bis zur Freigabe; Antworten des Servers und Meldungen im Reiter prüfen sie zuerst.
    FAlive: IAtlasRequestAlive;
    // Lauf der Leiste; nil ohne begonnene Suche.
    FCurrent: IAtlasHistoryRun;
    // Läufe von „Neu suchen“, höchstens einer je festgehaltener Liste.
    FRenewed: TArray<IAtlasHistoryRun>;
    // Nummer der letzten Anfrage nach einem Unterschied: Nur ihre Antwort öffnet das Fenster.
    FChangeRequest: Integer;
    FClock: TFunc<UInt64>;
    /// <summary>Knopf „Zuletzt entfernt“ der Leiste zum Lauf ARun (nil = keiner).</summary>
    procedure ShowLastRemovedButton(const ARun: IAtlasHistoryRun);
    /// <summary>Knöpfe „Zuletzt entfernt“ und „Abbrechen“ der Leiste zum Lauf ARun (nil = keiner).</summary>
    procedure ShowButtons(const ARun: IAtlasHistoryRun);
    /// <summary>Unterschied AChange im Fenster zeigen, an der Stelle des Suchtexts.</summary>
    procedure ShowChange(const ATitle: string; const AChange: TAtlasVcsHistoryChange);
  public
    /// <summary>Suche im Verlauf für ASession; AMessages listet, ACounter zählt.</summary>
    constructor Create(ASession: TAtlasIdeSearchSession; AMessages: TAtlasIdeSearchMessages;
      ACounter: TAtlasIdeSearchCounter);
    /// <summary>Wie Release; danach öffnet auch keine Meldung mehr einen Unterschied.</summary>
    destructor Destroy; override;
    /// <summary>Suche der Leiste im Verlauf beginnen oder eine angehaltene fortsetzen. False, wenn sie schon läuft
    /// oder fertig in der Liste steht. ARenew: Eine fertige beginnt neu, etwa nach einem eigenen Commit
    /// (#4306).</summary>
    function List(ARenew: Boolean): Boolean;
    /// <summary>Festgehaltene Liste AList neu füllen („Neu suchen“, #2292).</summary>
    procedure Renew(const AList: TAtlasSearchList);
    /// <summary>Laufende Suche anhalten; die Liste behält, was da ist.</summary>
    procedure Cancel;
    /// <summary>Lauf der Leiste vergessen, wenn er nicht zur letzten Suche gehört. Eine laufende Suche im ganzen
    /// Repository läuft weiter, wenn nur der Reiter im Editor gewechselt hat.</summary>
    procedure Follow;
    /// <summary>Lauf der Leiste beenden und vergessen (Leiste geschlossen).</summary>
    procedure Drop;
    /// <summary>Knöpfe der Leiste zum aktuellen Lauf zeigen. Sucht die Leiste gerade über Dateien (AFiles), gehört
    /// „Abbrechen“ dieser Suche und bleibt, wie es ist.</summary>
    procedure ShowState(AFiles: Boolean);
    /// <summary>Alle Läufe beenden und vergessen, auch die von „Neu suchen“ (Entladen, Einstellung aus). Eine
    /// ausstehende Antwort öffnet auch keinen Unterschied mehr.</summary>
    procedure Release;
    /// <summary>Unterschied des jüngsten Commits zeigen, der den Suchtext entfernt hat.</summary>
    procedure ShowLastRemoved;
    /// <summary>Uhr in Millisekunden für die Zeitgrenze einer Etappe; Vorgabe GetTickCount64, Tests stellen sie.
    /// </summary>
    property Clock: TFunc<UInt64> read FClock write FClock;
  end;

implementation

uses
  System.Classes,
  System.Math,
  ToolsAPI,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Lsp.Session,
  Atlas.Vcl.Forms.DiffView,
  Atlas.IDE.Search.Find.Hosting.CustomMessage,
  Atlas.IDE.Search.Find.Hosting.Services,
  Atlas.IDE.Search.Find.Hosting.Texts;

const
  cSearchCommand = 'atlas.server.searchHistory';
  cChangeCommand = 'atlas.server.historyChange';
  /// <summary>Zeitscheibe des Servers; danach kommt sein bisheriges Ergebnis.</summary>
  cSliceMs = 1500;
  /// <summary>So lange wartet das Plugin auf eine Antwort: Ein begonnenes Stück darf länger als die Zeitscheibe
  /// dauern, höchstens bis kurz vor dem Zeitlimit des Servers für eine Anfrage (requestTimeoutMs).</summary>
  cTimeoutMs = 60000;
  /// <summary>Danach hält der Lauf an und wartet auf Enter.</summary>
  cLegMs = 60000;
  cLegCommits = 200;
  /// <summary>Dateien, die unter einem Commit stehen; weitere nur als Anzahl.</summary>
  cMaxFiles = 10;
  /// <summary>Einzug der Dateien unter ihrem Commit.</summary>
  cIndent = '        ';

type
  /// <summary>Lauf der Suche für AOwner; kann ihn überleben (ausstehende Antwort, Meldung im Reiter).</summary>
  THistoryRun = class(TInterfacedObject, IAtlasHistoryRun)
  private
    FOwner: TAtlasIdeSearchVcsHistory;
    FAlive: IAtlasRequestAlive;
    FQuery: TAtlasSearchQuery;
    FUri: string;
    // Reiter der festgehaltenen Liste; '' = „Atlas-Suche“, der Lauf der Leiste.
    FGroup: string;
    FState: TAtlasVcsHistoryState;
    FRunning: Boolean;
    FCancelled: Boolean;
    FAbandoned: Boolean;
    // Beginn der Etappe: Zeit und bis dahin gefundene Commits.
    FBegin: UInt64;
    FFirst: Integer;
    /// <summary>AProc schreibt in den Reiter des Laufs. Eine inzwischen geschlossene festgehaltene Liste beendet
    /// ihn.</summary>
    procedure IntoList(const AProc: TProc);
    procedure WriteTitle;
    /// <summary>Commits ab AFrom an die Liste hängen.</summary>
    procedure WriteCommits(AFrom: Integer);
    procedure WriteCommit(AIndex: Integer);
    /// <summary>Zeile der Liste, die bei Doppelklick den Unterschied öffnet.</summary>
    procedure WriteLine(const AText: string; ACommit, AFile: Integer);
    /// <summary>Schlusszeilen: fertig, angehalten oder gescheitert.</summary>
    procedure WriteEnd;
    /// <summary>„Angehalten nach …“.</summary>
    procedure WritePaused;
    /// <summary>Gibt es die festgehaltene Liste des Laufs noch?</summary>
    function ListExists: Boolean;
    procedure NextSlice;
    /// <summary>Noch eine Scheibe in dieser Etappe?</summary>
    function MoreWanted: Boolean;
    procedure Finish;
    /// <summary>Knöpfe und Zähler der Leiste nach dem Stand; nur der Lauf der Leiste.</summary>
    procedure ShowInBar;
    function ElapsedMs: UInt64;
  public
    /// <summary>Lauf für AQuery; AGroup ist der Reiter der festgehaltenen Liste ('' = Lauf der Leiste).</summary>
    constructor Create(AOwner: TAtlasIdeSearchVcsHistory; const AQuery: TAtlasSearchQuery; const AGroup: string);
    /// <inheritdoc/>
    function Go: Boolean;
    /// <inheritdoc/>
    procedure Cancel;
    /// <inheritdoc/>
    procedure Abandon;
    /// <inheritdoc/>
    function Group: string;
    /// <inheritdoc/>
    procedure Take(const AJson: string);
    /// <inheritdoc/>
    function Running: Boolean;
    /// <inheritdoc/>
    function State: TAtlasVcsHistoryState;
    /// <inheritdoc/>
    function Matches(const AQuery: TAtlasSearchQuery): Boolean;
    /// <inheritdoc/>
    procedure OpenChange(ACommit, AFile: Integer);
  end;

/// <summary>„3 Commits mit Änderungen“.</summary>
function CommitsText(ACount: Integer): string;
begin
  case ACount of
    0:
      Result := TAtlasFindStrings.Text(TAtlasFindTextId.HistoryCommitNone);
    1:
      Result := TAtlasFindStrings.Text(TAtlasFindTextId.HistoryCommitOne);
  else
    Result := TAtlasFindStrings.Fmt(TAtlasFindTextId.HistoryCommitMany, [ACount]);
  end;
end;

/// <summary>Doppelklick auf eine Zeile von ARun; eigene Routine, damit jede Zeile ihre eigenen Werte hält.</summary>
function Opener(const ARun: IAtlasHistoryRun; ACommit, AFile: Integer): TProc;
begin
  Result :=
    procedure
    begin
      ARun.OpenChange(ACommit, AFile);
    end;
end;

{ THistoryRun }

constructor THistoryRun.Create(AOwner: TAtlasIdeSearchVcsHistory; const AQuery: TAtlasSearchQuery;
  const AGroup: string);
begin
  inherited Create;
  FOwner := AOwner;
  FAlive := AOwner.FAlive;
  FQuery := AQuery;
  FUri := TLspSession.PathToUri(AQuery.FileName);
  FGroup := AGroup;
end;

function THistoryRun.Running: Boolean;
begin
  Result := FRunning;
end;

function THistoryRun.State: TAtlasVcsHistoryState;
begin
  Result := FState;
end;

function THistoryRun.Matches(const AQuery: TAtlasSearchQuery): Boolean;
begin
  Result := (FQuery.FilesKey = AQuery.FilesKey) and (TPathKeys.Same(FQuery.FileName, AQuery.FileName) or
    (FRunning and (FQuery.Scope = TAtlasSearchScope.HistoryProject)));
end;

function THistoryRun.Group: string;
begin
  Result := FGroup;
end;

function THistoryRun.ElapsedMs: UInt64;
begin
  Result := FOwner.FClock() - FBegin;
end;

function THistoryRun.Go: Boolean;
begin
  Result := not FRunning and (FState.Status in [TAtlasVcsHistoryStatus.Open, TAtlasVcsHistoryStatus.Failed]);
  if not Result then
  begin
    Exit;
  end;
  if FBegin = 0 then
  begin
    IntoList(WriteTitle);
    // Im Reiter steht jetzt der Verlauf: Dieselbe Suche in der Unit baut ihre Liste wieder auf.
    FOwner.FSession.ListedKey := '';
  end;
  FRunning := True;
  FCancelled := False;
  FBegin := FOwner.FClock();
  FFirst := Length(FState.Commits);
  NextSlice;
  ShowInBar;
end;

procedure THistoryRun.Cancel;
begin
  FCancelled := True;
end;

procedure THistoryRun.Abandon;
begin
  if FRunning then
  begin
    FRunning := False;
    IntoList(WritePaused);
  end;
  FAbandoned := True;
end;

procedure THistoryRun.NextSlice;
var
  mSelf: IAtlasHistoryRun;
begin
  // Die ausstehende Antwort hält den Lauf am Leben, auch wenn die Leiste ihn schon vergessen hat.
  mSelf := Self;
  if not RunFindCommand(cSearchCommand, FindVcsHistory.Arguments(FQuery, FUri, FState, cSliceMs), cTimeoutMs,
    procedure(AJson: string)
    begin
      mSelf.Take(AJson);
    end) then
  begin
    FState := FindVcsHistory.Take(FState, '');
    Finish;
  end;
end;

procedure THistoryRun.Take(const AJson: string);
var
  mFrom: Integer;
begin
  if not FAlive.Alive or FAbandoned then
  begin
    Exit;
  end;
  mFrom := Length(FState.Commits);
  FState := FindVcsHistory.Take(FState, AJson);
  WriteCommits(mFrom);
  if MoreWanted then
  begin
    NextSlice;
  end
  else
  begin
    Finish;
  end;
  ShowInBar;
end;

function THistoryRun.MoreWanted: Boolean;
begin
  Result := not FAbandoned and not FCancelled and (FState.Status = TAtlasVcsHistoryStatus.Open);
  if FGroup = '' then
  begin
    Result := Result and (Length(FState.Commits) - FFirst < cLegCommits) and (ElapsedMs < cLegMs);
  end
  else
  begin
    // Auch ohne neue Treffer merken, dass der Reiter geschlossen ist.
    Result := Result and ListExists;
  end;
end;

procedure THistoryRun.Finish;
begin
  FRunning := False;
  IntoList(WriteEnd);
end;

procedure THistoryRun.ShowInBar;
begin
  if (FGroup <> '') or FAbandoned then
  begin
    Exit;
  end;
  FOwner.FSession.HistoryCounter := CommitsText(Length(FState.Commits));
  if FRunning then
  begin
    FOwner.FSession.HistoryCounter := TAtlasFindStrings.Fmt(TAtlasFindTextId.HistoryRunning,
      [FOwner.FSession.HistoryCounter, FState.Checked, FState.Total]);
  end;
  FOwner.ShowButtons(Self);
  FOwner.FCounter.Update;
end;

procedure THistoryRun.IntoList(const AProc: TProc);
begin
  if FAbandoned then
  begin
    Exit;
  end;
  if FGroup = '' then
  begin
    AProc();
  end
  else if ListExists then
  begin
    FOwner.FMessages.Into(FGroup, AProc);
  end
  else
  begin
    FRunning := False;
    FAbandoned := True;
  end;
end;

function THistoryRun.ListExists: Boolean;
var
  mList: TAtlasSearchList;
begin
  Result := (FindKeptLists <> nil) and FindKeptLists.Find(FGroup, mList);
end;

procedure THistoryRun.WriteTitle;
var
  mPlace: string;
begin
  mPlace := ExtractFileName(FQuery.FileName);
  if FQuery.Scope = TAtlasSearchScope.HistoryProject then
  begin
    mPlace := TAtlasFindStrings.Text(TAtlasFindTextId.HistoryRepository);
  end;
  FOwner.FMessages.Start(TAtlasFindStrings.Fmt(TAtlasFindTextId.HistoryTitle, [FQuery.Text,
    TAtlasIdeSearchSession.IdentifierModeOf(FQuery), mPlace,
    Length(FindLogic.SearchText(FQuery.FileName, FindCurrentText(FQuery.FileName), FQuery).Hits)]));
end;

procedure THistoryRun.WriteCommits(AFrom: Integer);
var
  mFrom: Integer;
begin
  mFrom := AFrom;
  if mFrom > High(FState.Commits) then
  begin
    Exit;
  end;
  IntoList(
    procedure
    var
      mIndex: Integer;
    begin
      for mIndex := mFrom to High(FState.Commits) do
      begin
        WriteCommit(mIndex);
      end;
    end);
end;

procedure THistoryRun.WriteCommit(AIndex: Integer);
var
  mCommit: TAtlasVcsHistoryCommit;
  mEverywhere: Boolean;
  mFile: Integer;
begin
  mCommit := FState.Commits[AIndex];
  mEverywhere := FQuery.Scope = TAtlasSearchScope.HistoryProject;
  WriteLine(FindVcsHistory.CommitLine(mCommit, TAtlasFindStrings.Text(TAtlasFindTextId.HistoryMoved), mEverywhere),
    AIndex, mCommit.MainFile);
  // Eine Datei steht schon in der Zeile des Commits.
  if not mEverywhere or (Length(mCommit.Files) < 2) then
  begin
    Exit;
  end;
  for mFile := 0 to Min(High(mCommit.Files), cMaxFiles - 1) do
  begin
    WriteLine(cIndent + FindVcsHistory.FileLine(mCommit.Files[mFile]), AIndex, mFile);
  end;
  if Length(mCommit.Files) > cMaxFiles then
  begin
    FOwner.FMessages.AddTitle(cIndent + TAtlasFindStrings.Fmt(TAtlasFindTextId.HistoryMoreFiles,
      [Length(mCommit.Files) - cMaxFiles]));
  end;
end;

procedure THistoryRun.WriteLine(const AText: string; ACommit, AFile: Integer);
begin
  // Eine festgehaltene Liste zeigt die Zeile als Text.
  FOwner.FMessages.AddCustom(TAtlasSearchCustomMessage.Create(AText, Opener(Self, ACommit, AFile)) as
    IOTACustomMessage, TAtlasSearchListLine.Title(AText));
end;

procedure THistoryRun.WritePaused;
begin
  FOwner.FMessages.AddTitle(TAtlasFindStrings.Fmt(TAtlasFindTextId.HistoryPaused,
    [CommitsText(Length(FState.Commits)), FState.Checked, FState.Total, Integer(ElapsedMs div MSecsPerSec)]));
end;

procedure THistoryRun.WriteEnd;
var
  mCommits: string;
begin
  mCommits := CommitsText(Length(FState.Commits));
  case FState.Status of
    TAtlasVcsHistoryStatus.NoVcs:
      FOwner.FMessages.AddTitle(FState.Message);
    TAtlasVcsHistoryStatus.Failed:
      if FState.Message <> '' then
      begin
        FOwner.FMessages.AddTitle(FState.Message);
      end
      else
      begin
        FOwner.FMessages.AddTitle(TAtlasFindStrings.Text(TAtlasFindTextId.HistoryFailed));
      end;
    TAtlasVcsHistoryStatus.Finished:
      FOwner.FMessages.AddTitle(TAtlasFindStrings.Fmt(TAtlasFindTextId.HistoryDone, [mCommits, FState.Checked]));
  else
    WritePaused;
    if FGroup = '' then
    begin
      FOwner.FMessages.AddTitle(TAtlasFindStrings.Text(TAtlasFindTextId.HistoryContinue));
    end;
  end;
  if FState.Shallow and (FState.Status = TAtlasVcsHistoryStatus.Finished) then
  begin
    FOwner.FMessages.AddTitle(TAtlasFindStrings.Text(TAtlasFindTextId.HistoryShallow));
  end;
  if (FState.Hint <> '') and (FState.Status = TAtlasVcsHistoryStatus.Finished) then
  begin
    FOwner.FMessages.AddTitle(FState.Hint);
  end;
end;

procedure THistoryRun.OpenChange(ACommit, AFile: Integer);
var
  mCommit: TAtlasVcsHistoryCommit;
  mTitle: string;
  mRequest: Integer;
  mOwner: TAtlasIdeSearchVcsHistory;
  mAlive: IAtlasRequestAlive;
begin
  // Die Meldung im Reiter kann die Suche überleben.
  if not FAlive.Alive then
  begin
    Exit;
  end;
  mCommit := FState.Commits[ACommit];
  if (AFile < 0) or (AFile > High(mCommit.Files)) then
  begin
    Exit;
  end;
  mTitle := FindVcsHistory.CommitLine(mCommit, TAtlasFindStrings.Text(TAtlasFindTextId.HistoryMoved), False);
  // Die Antwort kann diesen Lauf und die Suche überleben: nur lokale Werte fangen.
  mOwner := FOwner;
  mAlive := FAlive;
  Inc(mOwner.FChangeRequest);
  mRequest := mOwner.FChangeRequest;
  if not RunFindCommand(cChangeCommand, FindVcsHistory.ChangeArguments(FQuery, FUri, mCommit.Revision,
    mCommit.Files[AFile].Path), cTimeoutMs,
    procedure(AJson: string)
    begin
      // Überholt oder Suche ausgeschaltet: Sonst lägen zwei modale Fenster übereinander, und den Dienst gibt es
      // nicht mehr.
      if mAlive.Alive and (mRequest = mOwner.FChangeRequest) then
      begin
        mOwner.ShowChange(mTitle, FindVcsHistory.ReadChange(AJson));
      end;
    end) then
  begin
    FOwner.FSession.Tell(TAtlasFindStrings.Text(TAtlasFindTextId.HistoryFailed));
  end;
end;

{ TAtlasIdeSearchVcsHistory }

constructor TAtlasIdeSearchVcsHistory.Create(ASession: TAtlasIdeSearchSession; AMessages: TAtlasIdeSearchMessages;
  ACounter: TAtlasIdeSearchCounter);
begin
  inherited Create;
  FSession := ASession;
  FMessages := AMessages;
  FCounter := ACounter;
  FAlive := TAtlasRequestAlive.Create;
  FClock :=
    function: UInt64
    begin
      Result := TThread.GetTickCount64;
    end;
end;

destructor TAtlasIdeSearchVcsHistory.Destroy;
begin
  Release;
  if FAlive <> nil then
  begin
    FAlive.Kill;
  end;
  inherited Destroy;
end;

procedure TAtlasIdeSearchVcsHistory.ShowLastRemovedButton(const ARun: IAtlasHistoryRun);
begin
  if FSession.Bar <> nil then
  begin
    FSession.Bar.Parts.LastRemovedButton.Visible := (ARun <> nil) and (ARun.State.LastRemoved >= 0);
  end;
end;

procedure TAtlasIdeSearchVcsHistory.ShowButtons(const ARun: IAtlasHistoryRun);
begin
  if FSession.Bar = nil then
  begin
    Exit;
  end;
  ShowLastRemovedButton(ARun);
  FSession.Bar.SetSearching((ARun <> nil) and ARun.Running);
end;

procedure TAtlasIdeSearchVcsHistory.ShowChange(const ATitle: string; const AChange: TAtlasVcsHistoryChange);
begin
  if AChange.Found and (Length(AChange.Lines) > 0) then
  begin
    TAtlasUndoDiffView.ExecuteAt(ATitle, AChange.Lines, AChange.Line);
  end
  else
  begin
    FSession.Tell(TAtlasFindStrings.Text(TAtlasFindTextId.HistoryChangeMissing));
  end;
end;

function TAtlasIdeSearchVcsHistory.List(ARenew: Boolean): Boolean;
begin
  Follow;
  if ARenew and (FCurrent <> nil) and FindVcsHistory.IsOver(FCurrent.State) then
  begin
    Drop;
  end;
  if FCurrent = nil then
  begin
    FCurrent := THistoryRun.Create(Self, FSession.Last, '');
  end;
  Result := FCurrent.Go;
end;

procedure TAtlasIdeSearchVcsHistory.Renew(const AList: TAtlasSearchList);
var
  mRun: IAtlasHistoryRun;
  mRunning: TArray<IAtlasHistoryRun>;
begin
  // Ein zweiter Lauf schriebe in denselben Reiter.
  mRunning := nil;
  for mRun in FRenewed do
  begin
    if mRun.Group = AList.Name then
    begin
      mRun.Abandon;
    end
    else if mRun.Running then
    begin
      mRunning := mRunning + [mRun];
    end;
  end;
  mRun := THistoryRun.Create(Self, AList.Query, AList.Name);
  FRenewed := mRunning + [mRun];
  mRun.Go;
end;

procedure TAtlasIdeSearchVcsHistory.Cancel;
begin
  if FCurrent <> nil then
  begin
    FCurrent.Cancel;
  end;
end;

procedure TAtlasIdeSearchVcsHistory.Follow;
begin
  if (FCurrent <> nil) and not FCurrent.Matches(FSession.Last) then
  begin
    Drop;
  end;
end;

procedure TAtlasIdeSearchVcsHistory.Drop;
begin
  if FCurrent <> nil then
  begin
    FCurrent.Abandon;
    FCurrent := nil;
    FSession.HistoryCounter := '';
    ShowButtons(nil);
  end;
end;

procedure TAtlasIdeSearchVcsHistory.ShowState(AFiles: Boolean);
begin
  if AFiles then
  begin
    ShowLastRemovedButton(FCurrent);
  end
  else
  begin
    ShowButtons(FCurrent);
  end;
end;

procedure TAtlasIdeSearchVcsHistory.Release;
var
  mRun: IAtlasHistoryRun;
begin
  Inc(FChangeRequest);
  Drop;
  for mRun in FRenewed do
  begin
    mRun.Abandon;
  end;
  FRenewed := nil;
end;

procedure TAtlasIdeSearchVcsHistory.ShowLastRemoved;
var
  mState: TAtlasVcsHistoryState;
  mIndex: Integer;
begin
  if FCurrent = nil then
  begin
    Exit;
  end;
  mState := FCurrent.State;
  mIndex := mState.LastRemoved;
  if mIndex >= 0 then
  begin
    FCurrent.OpenChange(mIndex, mState.Commits[mIndex].MainFile);
  end;
end;

end.
