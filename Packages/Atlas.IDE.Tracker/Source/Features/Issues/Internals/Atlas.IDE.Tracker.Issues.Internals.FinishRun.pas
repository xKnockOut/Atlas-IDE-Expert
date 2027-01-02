/// <summary>Sammelt im Hintergrund, was die Prüfung beim Beenden bewertet: Beschreibung, betroffene Tests, Befunde in
/// geänderten Zeilen und die Einschätzung des KI-Anbieters.</summary>
/// <remarks>
/// Prüfung beim Beenden eines Issues (#2053), ohne VCL und Open Tools API; alles von außen kommt über
/// TAtlasFinishRunHooks. Zugleich laufen:
/// - Beschreibung mit der Checkliste aus dem Tracker.
/// - Geänderte Zeilen: atlas/changedLines gegen den Abzweig vom ersten Zweig aus Bases, den es gibt. Erst mit ihnen
///   steht fest, womit verglichen wird; danach folgen zugleich
///   - betroffene Tests: atlas/affectedTests gegen denselben Abzweig, dazu die letzten Ergebnisse aus der Testliste
///     (TAtlasFinishAffected). Liest die noch ihre Testunits, fragt die Prüfung im Takt wieder.
///   - Befunde jeder geänderten Datei (TAtlasFinishFiles). Ist eine Antwort nur ein Zwischenstand, fragt die Prüfung
///     nach cRetryMs noch einmal.
///   - Einschätzung des KI-Anbieters (TAtlasFinishGuessRun), wenn es einen gibt und auch die Beschreibung da ist. Sie
///     hat ihr eigenes Zeitlimit derselben Länge.
/// Hat der Zweig keine eigenen Commits (Hauptzweig ausgecheckt, schon gemergt), ist nur nicht Übertragenes verglichen;
/// ohne solches ist nichts geprüft.
/// Jede Antwort meldet Changed; Outcome bewertet den Stand. Nach dem Zeitlimit steht Offenes als „nicht geprüft“ da,
/// offene Anfragen sind abgebrochen und späte Antworten zählen nicht. Nach Stop meldet nichts mehr. Hauptthread; nur
/// den Abbruch fragt auch der Hintergrund ab.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.FinishRun;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Problems.NewCode,
  Atlas.IDE.Tracker.Issues.Internals.FinishCheck,
  Atlas.IDE.Tracker.Issues.Internals.FinishFiles,
  Atlas.IDE.Tracker.Issues.Internals.FinishGuessRun,
  Atlas.IDE.Tracker.Issues.Internals.FinishTests,
  Atlas.IDE.Tracker.Issues.Contract.FinishCheck,
  Atlas.IDE.Tracker.Issues.Contract.Services;

type
  /// <summary>Was geprüft wird.</summary>
  TAtlasFinishSubject = record
    /// <summary>Kennung des Issues.</summary>
    Key: string;
    /// <summary>Projektdatei in der Arbeitskopie; '' = Tests und Befunde sind nicht zu prüfen.</summary>
    ProjectFile: string;
    /// <summary>Zweige, von denen abgezweigt sein kann, in der Reihenfolge der Versuche; mindestens einer.</summary>
    Bases: TArray<string>;
    /// <summary>Namen der weiteren Arbeitskopien des Issues; sie werden genannt, nicht geprüft.</summary>
    OtherCopies: TArray<string>;
    /// <summary>Prüfung von AKey in der Arbeitskopie von AProjectFile gegen den Abzweig vom ersten Zweig aus ABases,
    /// den es gibt.</summary>
    class function Create(const AKey, AProjectFile: string; const ABases: TArray<string>): TAtlasFinishSubject; static;
    /// <summary>Zweige für Bases: AConfigured (issues.branchBase), sonst der Hauptzweig AMainBranch des Projekts, sonst
    /// main und master, je Zweig der lokale und der Stand auf dem Server (origin). Mit ARemoteFirst gilt zuerst der auf
    /// dem Server: Von ihm zweigt Atlas ab, und der lokale Zweig kann beliebig alt sein.</summary>
    class function BasesOf(const AConfigured, AMainBranch: string; ARemoteFirst: Boolean): TArray<string>; static;
    /// <summary>AProjectFile, wenn es unter der Arbeitskopie AFolder liegt, sonst '': Ein fremdes Projekt sagt nichts
    /// über das Issue.</summary>
    class function ProjectIn(const AProjectFile, AFolder: string): string; static;
  end;

  /// <summary>Quellen der Prüfung.</summary>
  TAtlasFinishRunHooks = record
    /// <summary>Anfrage an den Server; nil = kein Server.</summary>
    Request: TAtlasTrackerRequest;
    /// <summary>Testliste und Änderungszeiten der Quellen.</summary>
    Tests: TAtlasFinishTestsHooks;
    /// <summary>KI-Anbieter und Texte der geänderten Dateien; ohne Anbieter keine Einschätzung.</summary>
    Guess: TAtlasFinishGuessSources;
    /// <summary>Beschreibung holen; der Rückruf bekommt, ob es sie gibt, und den Text.</summary>
    Describe: TProc<TProc<Boolean, string>>;
    /// <summary>Dateien mit ungespeicherten Änderungen im Editor; darf fehlen.</summary>
    Unsaved: TFunc<TArray<string>>;
    /// <summary>Takt starten; er läuft, bis das Ergebnis freigegeben ist.</summary>
    StartTicker: TFunc<Integer, TProc, IInterface>;
    /// <summary>Der Stand hat sich geändert (Outcome neu lesen).</summary>
    Changed: TProc;
  end;

  /// <summary>Eine laufende Prüfung.</summary>
  IAtlasFinishRun = interface
    ['{0E573426-D971-485B-AD15-23ED1074B409}']
    /// <summary>Alle Quellen fragen und das Zeitlimit starten.</summary>
    procedure Start;
    /// <summary>Ein Testlauf ist zu Ende: Ergebnisse der betroffenen Tests neu lesen.</summary>
    procedure TestsFinished;
    /// <summary>Die betroffenen Tests ausführen, wie sie gezählt sind. False mit Grund; leer, wenn es keine
    /// gibt.</summary>
    function RunTests(out AReason: string): Boolean;
    /// <summary>Anhalten; danach wirkungslos.</summary>
    procedure Stop;
    /// <summary>Bewertung des jetzigen Stands.</summary>
    function Outcome: TAtlasFinishResult;
  end;

  /// <summary>Sammelt die Quellen einer Prüfung.</summary>
  TAtlasFinishRun = class(TInterfacedObject, IAtlasFinishRun)
  public const
    /// <summary>Millisekunden, bis eine Datei mit unvollständiger Antwort noch einmal gefragt wird.</summary>
    cRetryMs = 1000;
  private
    FSubject: TAtlasFinishSubject;
    FOptions: TAtlasFinishOptions;
    FHooks: TAtlasFinishRunHooks;
    FInput: TAtlasFinishInput;
    /// <summary>Takt des Zeitlimits.</summary>
    FTicker: IInterface;
    /// <summary>Zeitlimit um oder angehalten: Antworten zählen nicht mehr. Der Hintergrund liest mit.</summary>
    FEnded: Boolean;
    FStopped: Boolean;
    /// <summary>Der gerade gefragte Zweig aus FSubject.Bases.</summary>
    FBase: Integer;
    /// <summary>Wurzel der verglichenen Arbeitskopie; '' vor dem Vergleich.</summary>
    FRoot: string;
    /// <summary>Betroffene Tests; nil vor dem Vergleich.</summary>
    FTests: TAtlasFinishAffected;
    /// <summary>Befunde der geänderten Dateien; nil, solange die nicht bekannt sind.</summary>
    FFiles: TAtlasFinishFiles;
    /// <summary>Einschätzung des KI-Anbieters; ohne Anbieter wirkungslos.</summary>
    FGuess: IAtlasFinishGuessRun;
    /// <summary>Takt, der unvollständig beantwortete Dateien wiederholt; nil, solange es keine gab.</summary>
    FRetryTicker: IInterface;
    /// <summary>Takt, der die Testliste wieder fragt; nil, solange sie nie lesen musste.</summary>
    FCountTicker: IInterface;
    /// <summary>Anfrage AMethod stellen; ADone nur, solange die Prüfung läuft. False = nicht gestellt.</summary>
    function Ask(const AMethod, AParamsJson: string; const ADone: TProc<string>): Boolean;
    /// <summary>Beschreibung verlangen.</summary>
    procedure AskDescription;
    /// <summary>Betroffene Tests zum Vergleich AAnswer verlangen.</summary>
    procedure AskTests(const AAnswer: TAtlasChangedAnswer);
    /// <summary>Betroffene Tests aus AJson übernehmen.</summary>
    procedure TestsAnswered(AJson: string);
    /// <summary>Letzte Ergebnisse der betroffenen Tests übernehmen und melden; liest die Testliste noch, ruft der Takt
    /// es wieder, und gemeldet wird erst, was sie gelesen hat.</summary>
    procedure CountTests;
    /// <summary>Geänderte Zeilen gegen den Abzweig von FSubject.Bases[FBase] verlangen; ihre Antwort nennt auch, womit
    /// die Tests zu vergleichen sind.</summary>
    procedure AskLines;
    /// <summary>Geänderte Zeilen aus AJson übernehmen; ohne sie den nächsten Zweig versuchen.</summary>
    procedure LinesAnswered(AJson: string);
    /// <summary>Tests und Befunde zum Vergleich AAnswer verlangen.</summary>
    procedure Compared(const AAnswer: TAtlasChangedAnswer);
    /// <summary>Es gibt nichts zu vergleichen: Tests und Befunde sind nicht geprüft.</summary>
    procedure NothingCompared;
    /// <summary>Zahl der ungespeicherten Quelltexte in der Arbeitskopie, mit Include-Dateien und Formularen; Unit und
    /// Formular zählen zusammen.</summary>
    function CountUnsaved: Integer;
    /// <summary>Befunde der geänderten Dateien aus AAnswer verlangen.</summary>
    procedure AskFindings(const AAnswer: TAtlasChangedAnswer);
    /// <summary>Den Takt zum Wiederholen starten, falls er noch nicht läuft.</summary>
    procedure RetryLater;
    /// <summary>Unvollständig beantwortete Dateien wiederholen, solange die Prüfung läuft.</summary>
    procedure Retry;
    /// <summary>Alle Dateien sind beantwortet: Befunde übernehmen und melden.</summary>
    procedure FindingsAnswered;
    /// <summary>Takt von AIntervalMs, der ATick nur ruft, solange es die Prüfung gibt.</summary>
    function Ticker(AIntervalMs: Integer; const ATick: TProc): IInterface;
    /// <summary>Takt des Zeitlimits, der ATick an dessen Ende ruft.</summary>
    function StartLimit(ATick: TProc): IInterface;
    /// <summary>Gefundenes übernehmen; der Abschnitt läuft nicht mehr.</summary>
    procedure CloseFindings;
    /// <summary>Das Zeitlimit ist um: Offenes ist nicht geprüft.</summary>
    procedure TimeOver;
    /// <summary>Neuen Stand melden.</summary>
    procedure Changed;
  public
    /// <summary>Prüfung von ASubject mit den Einstellungen AOptions über die Quellen AHooks; fragt erst mit Start.
    /// </summary>
    constructor Create(const ASubject: TAtlasFinishSubject; const AOptions: TAtlasFinishOptions;
      const AHooks: TAtlasFinishRunHooks);
    /// <summary>Gibt Tests und Befunde der Dateien frei.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Start;
    /// <inheritdoc/>
    procedure TestsFinished;
    /// <inheritdoc/>
    function RunTests(out AReason: string): Boolean;
    /// <inheritdoc/>
    procedure Stop;
    /// <inheritdoc/>
    function Outcome: TAtlasFinishResult;
  end;

implementation

uses
  System.Math,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Plugin.Editor.SourceFiles,
  Atlas.Plugin.Lsp.Session.Json,
  Atlas.VersionControl.Repository.BranchNames,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Tracker.Issues.Internals.FinishRequests;

const
  /// <summary>Millisekunden je Sekunde.</summary>
  cSecondMs = 1000;

{ TAtlasFinishSubject }

class function TAtlasFinishSubject.Create(const AKey, AProjectFile: string;
  const ABases: TArray<string>): TAtlasFinishSubject;
begin
  Result.Key := AKey;
  Result.ProjectFile := AProjectFile;
  Result.Bases := ABases;
  Result.OtherCopies := nil;
end;

class function TAtlasFinishSubject.BasesOf(const AConfigured, AMainBranch: string;
  ARemoteFirst: Boolean): TArray<string>;
const
  cRemote = TAtlasVcsBranchBase.cDefaultRemote + '/';
var
  mBase: string;
  mBases: TList<string>;
begin
  mBases := TList<string>.Create;
  try
    for mBase in TAtlasVcsBranchNames.Bases(False, AConfigured, AMainBranch) do
    begin
      mBases.Add(mBase);
      if not mBase.StartsWith(cRemote) then
      begin
        // Der andere Stand ist der zweite Versuch: Nicht jeder Zweig liegt auf dem Server bzw. in der Arbeitskopie.
        mBases.Insert(mBases.Count - Ord(ARemoteFirst), cRemote + mBase);
      end;
    end;
    Result := mBases.ToArray;
  finally
    mBases.Free;
  end;
end;

class function TAtlasFinishSubject.ProjectIn(const AProjectFile, AFolder: string): string;
begin
  Result := '';
  if (AFolder <> '') and AProjectFile.StartsWith(IncludeTrailingPathDelimiter(AFolder), True) then
  begin
    Result := AProjectFile;
  end;
end;

{ TAtlasFinishRun }

constructor TAtlasFinishRun.Create(const ASubject: TAtlasFinishSubject; const AOptions: TAtlasFinishOptions;
  const AHooks: TAtlasFinishRunHooks);
var
  mGuess: TAtlasFinishGuessHooks;
begin
  inherited Create;
  FSubject := ASubject;
  FOptions := AOptions;
  FHooks := AHooks;
  FInput := TAtlasFinishInput.Started(ASubject.Key);
  FInput.OtherCopies := ASubject.OtherCopies;
  mGuess.Sources := AHooks.Guess;
  mGuess.StartLimit := StartLimit;
  mGuess.Changed := Changed;
  FGuess := TAtlasFinishGuessRun.Create(mGuess);
end;

destructor TAtlasFinishRun.Destroy;
begin
  // Der Hintergrund kann die Einschätzung noch halten; sie darf diese Prüfung dann nicht mehr rufen.
  if FGuess <> nil then
  begin
    FGuess.Stop;
  end;
  FTests.Free;
  FFiles.Free;
  inherited Destroy;
end;

procedure TAtlasFinishRun.Changed;
begin
  if not FStopped and Assigned(FHooks.Changed) then
  begin
    FHooks.Changed();
  end;
end;

function TAtlasFinishRun.Ask(const AMethod, AParamsJson: string; const ADone: TProc<string>): Boolean;
var
  mKeep: IAtlasFinishRun;
  mOwner: TAtlasFinishRun;
  mDone: TProc<string>;
begin
  // Die Anfrage hält die Prüfung, bis die Antwort da ist.
  mKeep := Self;
  mOwner := Self;
  mDone := ADone;
  Result := Assigned(FHooks.Request) and (FSubject.ProjectFile <> '') and
    FHooks.Request(AMethod, AParamsJson, Cardinal(FOptions.Timeout * cSecondMs),
    function: Boolean
    begin
      Result := (mKeep = nil) or mOwner.FEnded;
    end,
    procedure(AJson: string)
    begin
      if (mKeep <> nil) and not mOwner.FEnded then
      begin
        mDone(AJson);
      end;
    end);
end;

procedure TAtlasFinishRun.AskDescription;
var
  mKeep: IAtlasFinishRun;
  mOwner: TAtlasFinishRun;
begin
  mKeep := Self;
  mOwner := Self;
  FHooks.Describe(
    procedure(AKnown: Boolean; ADescription: string)
    begin
      if (mKeep = nil) or mOwner.FEnded then
      begin
        Exit;
      end;
      mOwner.FInput.Description := ADescription;
      mOwner.FInput.Described := TAtlasFinishProgress.Missed;
      if AKnown then
      begin
        mOwner.FInput.Described := TAtlasFinishProgress.Done;
        mOwner.FGuess.Described(ADescription);
      end;
      mOwner.Changed;
    end);
end;

procedure TAtlasFinishRun.AskTests(const AAnswer: TAtlasChangedAnswer);
var
  mBase: string;
begin
  FreeAndNil(FTests);
  FTests := TAtlasFinishAffected.Create(FHooks.Tests);
  // SVN versteht einen Zweig nicht als Revision.
  mBase := '';
  if not AAnswer.Substituted then
  begin
    mBase := FSubject.Bases[FBase];
  end;
  if not Ask(TAtlasFinishRequests.cAffectedTests, TAtlasFinishRequests.AffectedParams(FSubject.ProjectFile, mBase),
    TestsAnswered) then
  begin
    FInput.Tests := TAtlasFinishTests.Unchecked;
  end;
end;

procedure TAtlasFinishRun.TestsAnswered(AJson: string);
begin
  FTests.Take(AJson);
  CountTests;
end;

procedure TAtlasFinishRun.CountTests;
var
  mShown: Boolean;
begin
  mShown := FTests.Reading and (FInput.Tests.Progress = TAtlasFinishProgress.Running);
  FInput.Tests := FTests.Count;
  if FTests.Reading and (FCountTicker = nil) then
  begin
    FCountTicker := Ticker(TAtlasFinishAffected.cReadMs,
      procedure
      begin
        // Gelesen, oder das Zeitlimit hat den Abschnitt schon geschlossen: nichts mehr zu fragen.
        if FTests.Reading and (FInput.Tests.Progress = TAtlasFinishProgress.Running) then
        begin
          CountTests;
        end;
      end);
  end;
  if not (mShown and FTests.Reading) then
  begin
    Changed;
  end;
end;

procedure TAtlasFinishRun.AskLines;
begin
  if not Ask(TAtlasChangedLines.cMethod, TAtlasChangedLines.BranchParams(TLspSessionJson.PathToUri(
    FSubject.ProjectFile), FSubject.Bases[FBase]), LinesAnswered) then
  begin
    NothingCompared;
  end;
end;

procedure TAtlasFinishRun.NothingCompared;
begin
  FInput.Tests := TAtlasFinishTests.Unchecked;
  FInput.Findings := TAtlasFinishFindings.Unchecked;
  FGuess.GiveUp;
end;

procedure TAtlasFinishRun.LinesAnswered(AJson: string);
var
  mAnswer: TAtlasChangedAnswer;
begin
  if TAtlasChangedLines.FromJson(AJson,
    function(AUri: string): string
    begin
      Result := TLspSessionJson.UriToPath(AUri);
    end, mAnswer) then
  begin
    Compared(mAnswer);
  end
  else if FBase < High(FSubject.Bases) then
  begin
    // Nicht jeder Zweig ist auf dem Server, und main gibt es nicht überall.
    Inc(FBase);
    AskLines;
  end
  else
  begin
    NothingCompared;
  end;
  Changed;
end;

procedure TAtlasFinishRun.Compared(const AAnswer: TAtlasChangedAnswer);
begin
  FRoot := AAnswer.Root;
  FInput.OnlyUncommitted := AAnswer.Substituted or AAnswer.AtHead;
  FInput.Unsaved := CountUnsaved;
  if FInput.OnlyUncommitted and (AAnswer.Files = nil) then
  begin
    // Alles ist übertragen, und der Zweig hat keine eigenen Commits: Was zum Issue gehört, ist unbekannt.
    NothingCompared;
    Exit;
  end;
  if FOptions.Tests then
  begin
    AskTests(AAnswer);
  end;
  if FOptions.Findings then
  begin
    AskFindings(AAnswer);
  end;
  FGuess.Compared(AAnswer);
end;

procedure TAtlasFinishRun.AskFindings(const AAnswer: TAtlasChangedAnswer);
var
  mHooks: TAtlasFinishFilesHooks;
begin
  mHooks.Ask := Ask;
  mHooks.Postponed := RetryLater;
  mHooks.Finished := FindingsAnswered;
  FreeAndNil(FFiles);
  FFiles := TAtlasFinishFiles.Create(AAnswer, mHooks);
  FFiles.Ask;
end;

procedure TAtlasFinishRun.RetryLater;
begin
  if FRetryTicker = nil then
  begin
    FRetryTicker := Ticker(cRetryMs, Retry);
  end;
end;

procedure TAtlasFinishRun.Retry;
begin
  if not FEnded then
  begin
    FFiles.Retry;
  end;
end;

procedure TAtlasFinishRun.FindingsAnswered;
begin
  CloseFindings;
  Changed;
end;

/// <summary>Quelltext, zu dem AFileName zählt: zu einem Formular seine Unit, sonst die Datei selbst; '' für andere
/// Dateien.</summary>
function SourceOf(const AFileName: string): string;
begin
  Result := '';
  if TAtlasSourceFiles.IsPascal(AFileName) then
  begin
    Result := AFileName;
  end
  else if MatchText(ExtractFileExt(AFileName), ['.dfm', '.fmx']) then
  begin
    Result := ChangeFileExt(AFileName, '.pas');
  end;
end;

function TAtlasFinishRun.CountUnsaved: Integer;
var
  mFileName, mSource: string;
  mCounted: TArray<string>;
begin
  mCounted := nil;
  if not Assigned(FHooks.Unsaved) then
  begin
    Exit(0);
  end;
  for mFileName in FHooks.Unsaved() do
  begin
    mSource := SourceOf(mFileName);
    // Die Wurzel nennt Git, bei einem subst-Laufwerk anders als die IDE: Der Ordner des Projekts zählt deshalb mit.
    if (mSource <> '') and not MatchText(mSource, mCounted) and
      ((TAtlasFinishSubject.ProjectIn(mSource, FRoot) <> '') or
      (TAtlasFinishSubject.ProjectIn(mSource, ExtractFileDir(FSubject.ProjectFile)) <> '')) then
    begin
      mCounted := mCounted + [mSource];
    end;
  end;
  Result := Length(mCounted);
end;

procedure TAtlasFinishRun.CloseFindings;
begin
  // Während der Prüfung kann der Benutzer weitergeschrieben haben.
  FInput.Unsaved := Max(FInput.Unsaved, CountUnsaved);
  FInput.Findings := TAtlasFinishFindings.Unchecked;
  if FFiles <> nil then
  begin
    FInput.Findings.Items := FFiles.Items;
    FInput.Findings.Includes := FFiles.Includes;
    if FFiles.Complete then
    begin
      FInput.Findings.Progress := TAtlasFinishProgress.Done;
    end;
  end;
end;

procedure TAtlasFinishRun.TimeOver;
begin
  if FEnded then
  begin
    Exit;
  end;
  // Der Takt läuft bis Stop weiter: In seinem eigenen Aufruf gibt man ihn nicht frei.
  FEnded := True;
  if FInput.Described = TAtlasFinishProgress.Running then
  begin
    FInput.Described := TAtlasFinishProgress.Missed;
  end;
  if FInput.Tests.Progress = TAtlasFinishProgress.Running then
  begin
    FInput.Tests := TAtlasFinishTests.Unchecked;
  end;
  if FInput.Findings.Progress = TAtlasFinishProgress.Running then
  begin
    CloseFindings;
  end;
  FGuess.GiveUp;
  Changed;
end;

function TAtlasFinishRun.Ticker(AIntervalMs: Integer; const ATick: TProc): IInterface;
var
  mKeep: IAtlasFinishRun;
  mTick: TProc;
begin
  mKeep := Self;
  mTick := ATick;
  Result := FHooks.StartTicker(AIntervalMs,
    procedure
    begin
      if mKeep <> nil then
      begin
        mTick();
      end;
    end);
end;

function TAtlasFinishRun.StartLimit(ATick: TProc): IInterface;
begin
  Result := Ticker(FOptions.Timeout * cSecondMs, ATick);
end;

procedure TAtlasFinishRun.Start;
begin
  FTicker := StartLimit(TimeOver);
  AskDescription;
  if FOptions.Tests or FOptions.Findings or Assigned(FHooks.Guess.Ai) then
  begin
    AskLines;
  end;
  // Was sich gar nicht fragen ließ, steht schon fest.
  Changed;
end;

procedure TAtlasFinishRun.TestsFinished;
begin
  if (FTests <> nil) and FTests.Known and not FStopped then
  begin
    CountTests;
  end;
end;

function TAtlasFinishRun.RunTests(out AReason: string): Boolean;
begin
  AReason := '';
  Result := (FTests <> nil) and not FStopped and FTests.Run(AReason);
end;

procedure TAtlasFinishRun.Stop;
begin
  FEnded := True;
  FStopped := True;
  FTicker := nil;
  FRetryTicker := nil;
  FCountTicker := nil;
  FGuess.Stop;
end;

function TAtlasFinishRun.Outcome: TAtlasFinishResult;
begin
  FInput.Guess := FGuess.State;
  Result := TAtlasFinishCheck.Evaluate(FInput, FOptions);
end;

end.
