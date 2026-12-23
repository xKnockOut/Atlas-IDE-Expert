/// <summary>„Nur neuer Code“ ohne VCL und Open Tools API: Arbeitskopie erkennen, Sperre bestimmen, geänderte Zeilen
/// holen.</summary>
/// <remarks>
/// „Nur neuer Code“ im Fenster „Atlas-Prüfung“ und in der Atlas-Statusleiste (#2374), ohne VCL und Open Tools API:
/// je Takt (Update) die Arbeitskopie erkennen (Detect, gemerkt je Ordner), die Sperre bestimmen (ohne
/// Versionsverwaltung ganz, unter SVN die Basis branch; TAtlasNewCodeStatus), bei Bedarf atlas/changedLines im
/// Hintergrund fragen (TAtlasNewCodeCache sagt wann) und die geänderten Zeilen als IAtlasNewCodeLines bereitstellen.
/// - Arbeitskopie (Choose): die der Datei im oberen Editor. Liegt dort eine Bibliotheksquelle ohne
///   Versionsverwaltung oder ist kein Editor offen, gilt im selben Projekt die letzte weiter, sonst die des aktiven
///   Projekts; erst ohne beide ist der Schalter gesperrt.
/// - Stand (ReadStamp): Commit und Branchwechsel aus den Zeiten der Ablage, Speichern aus der Zeit der Datei im oberen
///   Editor. Gezählt werden Änderungen derselben Datei: Ein Wechsel des Reiters fragt nicht neu.
/// - Ungespeicherter Text: Der Server rechnet offene Dateien nach dem Text, den er vom Editor kennt (Synced), auch die
///   hinter anderen Reitern. Ändert der sich, wird nach einer Pause nur danach gefragt; bis zur Antwort wandern die
///   Bereiche mit dem Text der Befunde mit (Shown, TAtlasNewCodeTexts).
/// - Lines ist nil, solange der Schalter aus oder gesperrt ist; bis die erste Antwort da ist, gilt keine Zeile als
///   geändert, und die Statuszeile sagt, dass ermittelt wird. Wer ohne Fenster zählt (Statusleiste), nimmt
///   AnsweredLines und nennt sonst Notice.
/// - Eine Antwort mit demselben Inhalt und ein Fehler lassen Lines unverändert, damit die Liste nicht neu baut.
/// - Eine überholte Anfrage gilt als abgebrochen. Nennt die Antwort eine andere Arbeitskopie als die gefragte, zählt
///   sie als Fehler.
/// Den Zugang zu Server, Dateisystem und Texten liefert die IDE-Seite (TAtlasNewCodeEnvironment), damit die
/// Tests ihn ersetzen. Eine späte Antwort nach Free fasst nichts mehr an.</remarks>
unit Atlas.IDE.Base.Platform.Problems.NewCodeSource;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Problems.NewCode,
  Atlas.IDE.Base.Platform.Problems.NewCodeCache,
  Atlas.IDE.Base.Platform.Problems.NewCodeStatus;

type
  /// <summary>Anfrage AMethod mit Parametern AParamsJson im Hintergrund; ACancelled sagt aus jedem Thread, ob niemand
  /// mehr die Antwort braucht; ADone im Hauptthread mit der Antwort ('' bei Fehler) und dem Grund, mit dem der Server
  /// ablehnt ('' ohne). False = nicht gestellt (kein Server).</summary>
  TAtlasNewCodeRequestFunc = reference to function(const AMethod, AParamsJson: string;
    const ACancelled: TFunc<Boolean>; const ADone: TProc<string, string>): Boolean;
  /// <summary>Offene Dateien mit dem Text, den der Server von ihnen kennt; leer ohne laufenden Server.</summary>
  TAtlasNewCodeSyncedFunc = reference to function: TArray<TAtlasNewCodeText>;
  /// <summary>Arbeitskopie zum Ordner AFolder nach vcs.provider.</summary>
  TAtlasNewCodeDetectFunc = reference to function(const AFolder: string;
    AProvider: TAtlasVcsProvider): TAtlasVcsWorkingCopy;

  /// <summary>Zugang der IDE-Seite; Request, Synced und Shown dürfen fehlen.</summary>
  TAtlasNewCodeEnvironment = record
    Request: TAtlasNewCodeRequestFunc;
    Synced: TAtlasNewCodeSyncedFunc;
    /// <summary>Text der Datei, in dem ihre Befunde jetzt stehen; '' = unbekannt.</summary>
    Shown: TFunc<string, string>;
    Detect: TAtlasNewCodeDetectFunc;
    /// <summary>git-Ordner zur Wurzel einer Arbeitskopie (Worktree, Submodul); darf fehlen.</summary>
    GitDir: TFunc<string, string>;
    /// <summary>Zeit einer Datei als Zahl, -1 ohne (TAtlasNewCodeCache.Stamp).</summary>
    Age: TFunc<string, Int64>;
    PathToUri: TFunc<string, string>;
    UriToPath: TFunc<string, string>;
  end;

  /// <summary>Die Einstellungen eines Takts.</summary>
  TAtlasNewCodeSettings = record
    /// <summary>problems.newCode.</summary>
    Enabled: Boolean;
    /// <summary>problems.newCode.base.</summary>
    Base: string;
    /// <summary>problems.newCode.days.</summary>
    Days: Integer;
    /// <summary>vcs.provider.</summary>
    Provider: string;
  end;

  /// <summary>Datei und die Arbeitskopie, in der ihr Ordner liegt.</summary>
  TAtlasNewCodePlace = record
    FileName: string;
    /// <summary>Ordner und vcs.provider der letzten Suche.</summary>
    Key: string;
    /// <summary>Zeit der letzten Suche (ms).</summary>
    SearchedAt: UInt64;
    Copy: TAtlasVcsWorkingCopy;
    /// <summary>git-Ordner der Arbeitskopie; '' = .git unter der Wurzel.</summary>
    GitDir: string;
  end;

  TAtlasNewCodeSource = class
  public const
    /// <summary>So oft wird ein Ordner ohne Versionsverwaltung erneut durchsucht (ms): git init, Checkout.</summary>
    cSearchMs = 5000;
    /// <summary>Höchstens so oft die Zeiten derselben Datei und ihrer Ablage lesen (ms); auf Netzlaufwerken hält jeder
    /// Zugriff den Hauptthread auf.</summary>
    cAgeMs = 1000;
  private
    FEnvironment: TAtlasNewCodeEnvironment;
    FCache: TAtlasNewCodeCache;
    FTexts: TAtlasNewCodeTexts;
    FQuery: TAtlasNewCodeQuery;
    /// <summary>Ort der Datei im oberen Editor, des aktiven Projekts und der, der gilt.</summary>
    FEditorPlace: TAtlasNewCodePlace;
    FProjectPlace: TAtlasNewCodePlace;
    FPlace: TAtlasNewCodePlace;
    /// <summary>Projekt und vcs.provider, zu denen FPlace gewählt wurde.</summary>
    FPlaceFor: string;
    FEnabled: Boolean;
    FBlock: TAtlasNewCodeBlock;
    /// <summary>Letzte gelesene Zeit je Datei, kleingeschrieben.</summary>
    FAges: TDictionary<string, Int64>;
    /// <summary>So oft wurde eine der Dateien gespeichert.</summary>
    FSaves: Integer;
    /// <summary>Wurzel und Datei der zuletzt gelesenen Zeiten und wann (ms).</summary>
    FAgesFor: string;
    FAgesAt: UInt64;
    FLines: IAtlasNewCodeLines;
    /// <summary>Fassung der Bereiche (TAtlasNewCodeTexts.Version), aus der FLines stammen.</summary>
    FLinesVersion: Integer;
    /// <summary>Stammen FLines aus einer Antwort?</summary>
    FLinesAnswered: Boolean;
    /// <summary>Grund der letzten gescheiterten Anfrage; '' = keiner genannt.</summary>
    FReason: string;
    FVersion: Integer;
    /// <summary>Lebt die Quelle noch? Späte Antworten fragen das, bevor sie etwas anfassen.</summary>
    FAlive: IInterface;
    /// <summary>Setzt die geänderten Zeilen ALines.</summary>
    procedure SetLines(const ALines: IAtlasNewCodeLines);
    /// <summary>Sucht die Arbeitskopie der Datei AFileName mit dem Anbieter AProvider; '' = kein Ort. Derselbe Ordner
    /// wird nur ohne Fund und erst nach cSearchMs erneut durchsucht.</summary>
    procedure Detect(var APlace: TAtlasNewCodePlace; const AFileName, AProvider: string; ANowMs: UInt64);
    /// <summary>Wählt den Ort, der gilt: Datei im oberen Editor, der letzte im selben Projekt, aktives Projekt.
    /// </summary>
    procedure Choose(const AFileName, AProject, AProvider: string; ANowMs: UInt64);
    /// <summary>Zählt mit, wenn sich die Zeit von AFileName seit dem letzten Lesen geändert hat.</summary>
    procedure CountSave(const AFileName: string);
    /// <summary>Stand der Anfrage aus den Zeiten der Ablage und den gezählten Speicherungen.</summary>
    procedure ReadStamp(ANowMs: UInt64);
    /// <summary>Fragt den Server nach den geänderten Zeilen, wenn eine Anfrage fällig ist, sonst nur nach geänderten
    /// Texten.</summary>
    procedure Ask(ANowMs: UInt64);
    /// <summary>Stellt die Anfrage ASerial; AOnlyTexts: Seit der letzten hat sich nur Text geändert.</summary>
    procedure Send(ASerial: Integer; AOnlyTexts: Boolean);
    /// <summary>Übernimmt die Antwort AJson bzw. den Fehler AError zur Anfrage ASerial für die Arbeitskopie ARoot, wenn
    /// sie die jüngste ist.</summary>
    procedure Answered(ASerial: Integer; const ARoot, AJson, AError: string);
    /// <summary>Baut die geänderten Zeilen für den Filter, wenn sich die Bereiche geändert haben.</summary>
    procedure BuildLines;
  public
    /// <summary>Quelle mit dem Zugang AEnvironment zu Dateisystem und Arbeitskopie.</summary>
    constructor Create(const AEnvironment: TAtlasNewCodeEnvironment);
    destructor Destroy; override;
    /// <summary>Ein Takt: ASettings, Datei im oberen Editor (AFileName, '' ohne), Datei des aktiven Projekts (AProject,
    /// '' ohne), Zeit in ms.</summary>
    procedure Update(const ASettings: TAtlasNewCodeSettings; const AFileName, AProject: string; ANowMs: UInt64);
    /// <summary>Geänderte Zeilen für den Filter; nil, solange der Schalter aus oder gesperrt ist.</summary>
    function Lines: IAtlasNewCodeLines;
    /// <summary>Lines, sobald eine Antwort eingerechnet ist; nil ohne (dann sagt Notice, warum).</summary>
    function AnsweredLines: IAtlasNewCodeLines;
    /// <summary>„wird ermittelt“ bzw. der Fehler der letzten Anfrage; '' mit gültiger Antwort, aus oder gesperrt.
    /// </summary>
    function Notice: string;
    /// <summary>Statuszeile „n neu · m gesamt · Basis: …“, der Grund einer Sperre bzw. Notice; '' aus.</summary>
    function Status(ANew, AAll: Integer): string;
    /// <summary>Sperre des letzten Takts.</summary>
    property Block: TAtlasNewCodeBlock read FBlock;
    /// <summary>"Git", "SVN" oder '' (letzter Takt).</summary>
    property Vcs: string read FQuery.Vcs;
    /// <summary>Zähler, der bei jeder Änderung des Stands steigt.</summary>
    property Version: Integer read FVersion;
  end;

implementation

uses
  Atlas.IDE.Base.Platform.Problems.Texts;

type
  /// <summary>Marke für späte Antworten: lebt, bis die Quelle geht. Nur Lesen aus anderen Threads.</summary>
  IAlive = interface
    ['{3F1D6B52-8C47-4E0A-B9D2-5A7E1C4F8B63}']
    function Alive: Boolean;
    procedure Kill;
    /// <summary>Ab jetzt zählt nur die Antwort der Anfrage ASerial.</summary>
    procedure Want(ASerial: Integer);
    /// <summary>Braucht die Quelle die Antwort der Anfrage ASerial noch?</summary>
    function Wanted(ASerial: Integer): Boolean;
  end;

  TAlive = class(TInterfacedObject, IAlive)
  private
    FDead: Boolean;
    FSerial: Integer;
  public
    function Alive: Boolean;
    procedure Kill;
    procedure Want(ASerial: Integer);
    function Wanted(ASerial: Integer): Boolean;
  end;

function TAlive.Alive: Boolean;
begin
  Result := not FDead;
end;

procedure TAlive.Kill;
begin
  FDead := True;
end;

procedure TAlive.Want(ASerial: Integer);
begin
  FSerial := ASerial;
end;

function TAlive.Wanted(ASerial: Integer): Boolean;
begin
  Result := Alive and (FSerial = ASerial);
end;

/// <summary>Meldung des Servers in einer Zeile für Statuszeile und Hinweis.</summary>
function OneLine(const AText: string): string;
begin
  Result := StringReplace(AText, #13#10, ' ', [rfReplaceAll]);
  Result := Trim(StringReplace(Result, #10, ' ', [rfReplaceAll]));
end;

/// <summary>Wurzel ohne Rücksicht auf Schreibung, Trenner und Trenner am Ende.</summary>
function RootKey(const ARoot: string): string;
begin
  Result := AnsiLowerCase(ExcludeTrailingPathDelimiter(StringReplace(ARoot, '/', PathDelim, [rfReplaceAll])));
end;

/// <summary>Hat der Server die gefragte Arbeitskopie ARoot verglichen? AAnswered '' = nicht genannt.</summary>
function SameRoot(const ARoot, AAnswered: string): Boolean;
begin
  Result := (AAnswered = '') or (RootKey(ARoot) = RootKey(AAnswered));
end;

{ TAtlasNewCodeSource }

constructor TAtlasNewCodeSource.Create(const AEnvironment: TAtlasNewCodeEnvironment);
begin
  inherited Create;
  FEnvironment := AEnvironment;
  FCache := TAtlasNewCodeCache.Create;
  FTexts := TAtlasNewCodeTexts.Create;
  FAges := TDictionary<string, Int64>.Create;
  FAlive := TAlive.Create;
end;

destructor TAtlasNewCodeSource.Destroy;
begin
  (FAlive as IAlive).Kill;
  FAlive := nil;
  FAges.Free;
  FTexts.Free;
  FCache.Free;
  inherited Destroy;
end;

procedure TAtlasNewCodeSource.SetLines(const ALines: IAtlasNewCodeLines);
begin
  if (ALines = nil) and (FLines = nil) then
  begin
    Exit;
  end;
  FLines := ALines;
  Inc(FVersion);
end;

procedure TAtlasNewCodeSource.Detect(var APlace: TAtlasNewCodePlace; const AFileName, AProvider: string;
  ANowMs: UInt64);
var
  mKey: string;
begin
  if (AFileName = '') or not Assigned(FEnvironment.Detect) then
  begin
    APlace := Default(TAtlasNewCodePlace);
    Exit;
  end;
  APlace.FileName := AFileName;
  mKey := ExtractFileDir(AFileName) + '|' + AProvider;
  if (mKey = APlace.Key) and ((APlace.Copy.Kind <> TAtlasVcsKind.None) or
    (ANowMs < APlace.SearchedAt + cSearchMs)) then
  begin
    Exit;
  end;
  APlace.Key := mKey;
  APlace.SearchedAt := ANowMs;
  APlace.Copy := FEnvironment.Detect(ExtractFileDir(AFileName), TAtlasNewCodeCache.ProviderOf(AProvider));
  APlace.GitDir := '';
  if (APlace.Copy.Kind = TAtlasVcsKind.Git) and Assigned(FEnvironment.GitDir) then
  begin
    APlace.GitDir := FEnvironment.GitDir(APlace.Copy.Root);
  end;
end;

procedure TAtlasNewCodeSource.Choose(const AFileName, AProject, AProvider: string; ANowMs: UInt64);
var
  mFor: string;
begin
  mFor := AProject + '|' + AProvider;
  Detect(FEditorPlace, AFileName, AProvider, ANowMs);
  if FEditorPlace.Copy.Kind <> TAtlasVcsKind.None then
  begin
    FPlace := FEditorPlace;
  end
  else if (FPlace.Copy.Kind = TAtlasVcsKind.None) or (mFor <> FPlaceFor) then
  begin
    Detect(FProjectPlace, AProject, AProvider, ANowMs);
    FPlace := FProjectPlace;
  end;
  FPlaceFor := mFor;
end;

procedure TAtlasNewCodeSource.CountSave(const AFileName: string);
var
  mFile: string;
  mAge, mKnown: Int64;
begin
  mFile := AnsiLowerCase(AFileName);
  mAge := FEnvironment.Age(AFileName);
  if not FAges.TryGetValue(mFile, mKnown) then
  begin
    FAges.Add(mFile, mAge);
  end
  // -1: Die Datei wird gerade ersetzt.
  else if (mAge >= 0) and (mAge <> mKnown) then
  begin
    FAges.AddOrSetValue(mFile, mAge);
    Inc(FSaves);
  end;
end;

procedure TAtlasNewCodeSource.ReadStamp(ANowMs: UInt64);
var
  mFor: string;
begin
  mFor := FQuery.Root + '|' + FQuery.FileName;
  if not Assigned(FEnvironment.Age) or ((mFor = FAgesFor) and (ANowMs < FAgesAt + cAgeMs)) then
  begin
    Exit;
  end;
  FAgesFor := mFor;
  FAgesAt := ANowMs;
  CountSave(FQuery.FileName);
  FQuery.Stamp := TAtlasNewCodeCache.Stamp(FPlace.Copy, FPlace.GitDir, FEnvironment.Age) + '|' + IntToStr(FSaves);
end;

procedure TAtlasNewCodeSource.Answered(ASerial: Integer; const ARoot, AJson, AError: string);
var
  mAnswer: TAtlasChangedAnswer;
  mReason: string;
  mOk: Boolean;
begin
  mReason := OneLine(AError);
  mOk := (AJson <> '') and TAtlasChangedLines.FromJson(AJson, FEnvironment.UriToPath, mAnswer);
  if mOk and not SameRoot(ARoot, mAnswer.Root) then
  begin
    mOk := False;
    mReason := TAtlasProblemsStrings.Fmt(TAtlasProblemsTextId.NewCodeOtherCopy, [mAnswer.Root]);
  end;
  if not FCache.Arrive(ASerial, mOk, mAnswer) then
  begin
    Exit;
  end;
  FReason := mReason;
  if mOk then
  begin
    FTexts.Arrive(mAnswer);
  end;
  // Die Statuszeile ändert sich auch ohne neue Zeilen (Fehler).
  Inc(FVersion);
end;

procedure TAtlasNewCodeSource.Ask(ANowMs: UInt64);
var
  mHad: Boolean;
  mSerial: Integer;
begin
  if FCache.Due(FQuery, ANowMs) then
  begin
    mHad := FCache.Have;
    mSerial := FCache.Start(FQuery, ANowMs);
    if mHad and not FCache.Have then
    begin
      // Andere Basis oder Arbeitskopie: Die alten Zeilen gelten nicht mehr.
      FTexts.Clear;
    end;
    Send(mSerial, False);
  end
  else if FCache.Settled and FTexts.Due(ANowMs) then
  begin
    Send(FCache.StartTexts, True);
  end;
end;

procedure TAtlasNewCodeSource.Send(ASerial: Integer; AOnlyTexts: Boolean);
var
  mSerial: Integer;
  mSelf: TAtlasNewCodeSource;
  mAlive: IAlive;
  mUri, mRoot: string;
begin
  FTexts.Ask;
  mSerial := ASerial;
  mSelf := Self;
  mAlive := FAlive as IAlive;
  mAlive.Want(mSerial);
  mRoot := FQuery.Root;
  mUri := FQuery.FileName;
  if Assigned(FEnvironment.PathToUri) then
  begin
    mUri := FEnvironment.PathToUri(mUri);
  end;
  if not Assigned(FEnvironment.Request) or not FEnvironment.Request(TAtlasChangedLines.cMethod,
    TAtlasChangedLines.EditorParams(mUri, FQuery.Base, FQuery.Days, AOnlyTexts),
    function: Boolean
    begin
      Result := not mAlive.Wanted(mSerial);
    end,
    procedure(AJson, AError: string)
    begin
      if mAlive.Alive then
      begin
        mSelf.Answered(mSerial, mRoot, AJson, AError);
      end;
    end) then
  begin
    Answered(mSerial, mRoot, '', '');
  end;
end;

procedure TAtlasNewCodeSource.BuildLines;
var
  mAnswer: TAtlasChangedAnswer;
begin
  if (FLines = nil) or (FTexts.Version <> FLinesVersion) then
  begin
    mAnswer := FCache.Answer;
    mAnswer.Files := FTexts.Files;
    SetLines(TAtlasNewCodeLines.Create(mAnswer));
    FLinesVersion := FTexts.Version;
  end;
  FLinesAnswered := FCache.Have;
end;

procedure TAtlasNewCodeSource.Update(const ASettings: TAtlasNewCodeSettings; const AFileName, AProject: string;
  ANowMs: UInt64);
begin
  FEnabled := ASettings.Enabled;
  // Auch ausgeschaltet: Der Schalter zeigt, ob er ohne Versionsverwaltung gesperrt ist.
  Choose(AFileName, AProject, ASettings.Provider, ANowMs);
  FQuery.FileName := FPlace.FileName;
  FQuery.Vcs := TAtlasNewCodeCache.VcsName(FPlace.Copy.Kind);
  FQuery.Root := FPlace.Copy.Root;
  FQuery.Base := ASettings.Base;
  FQuery.Days := ASettings.Days;
  FBlock := TAtlasNewCodeStatus.Block(FQuery.Vcs, FQuery.Base);
  if not FEnabled or (FBlock <> TAtlasNewCodeBlock.None) then
  begin
    SetLines(nil);
    Exit;
  end;
  ReadStamp(ANowMs);
  if Assigned(FEnvironment.Synced) then
  begin
    FTexts.Track(FEnvironment.Synced(), ANowMs);
  end;
  Ask(ANowMs);
  FTexts.Follow(FEnvironment.Shown);
  BuildLines;
end;

function TAtlasNewCodeSource.Lines: IAtlasNewCodeLines;
begin
  Result := FLines;
end;

function TAtlasNewCodeSource.AnsweredLines: IAtlasNewCodeLines;
begin
  Result := nil;
  if FLinesAnswered then
  begin
    Result := FLines;
  end;
end;

function TAtlasNewCodeSource.Notice: string;
begin
  Result := '';
  if not FEnabled or (FBlock <> TAtlasNewCodeBlock.None) then
  begin
    Exit;
  end;
  if FCache.Failed then
  begin
    Result := TAtlasNewCodeStatus.Failure(FReason);
  end
  else if not FCache.Have then
  begin
    Result := TAtlasProblemsStrings.Text(TAtlasProblemsTextId.NewCodeLoading);
  end;
end;

function TAtlasNewCodeSource.Status(ANew, AAll: Integer): string;
begin
  if not FEnabled then
  begin
    Exit('');
  end;
  if FBlock <> TAtlasNewCodeBlock.None then
  begin
    Exit(TAtlasNewCodeStatus.Reason(FBlock));
  end;
  Result := TAtlasNewCodeStatus.Counter(ANew, AAll);
  if FCache.Have then
  begin
    Result := TAtlasNewCodeStatus.Status(ANew, AAll, FCache.Answer);
  end;
  if Notice <> '' then
  begin
    Result := Result + ' · ' + Notice;
  end;
end;

end.
