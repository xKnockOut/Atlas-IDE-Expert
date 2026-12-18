/// <summary>„Nur neuer Code“ ohne VCL und Open Tools API: Arbeitskopie erkennen, Sperre bestimmen, geänderte Zeilen
/// holen.</summary>
/// <remarks>
/// „Nur neuer Code“ im Fenster „Atlas-Prüfung“ und in der Atlas-Statusleiste (#2374), ohne VCL und Open Tools API:
/// je Takt (Update) die Arbeitskopie der Datei im oberen Editor erkennen (Detect, gemerkt je Ordner), die Sperre
/// bestimmen (ohne Versionsverwaltung ganz, unter SVN die Basis branch; TAtlasNewCodeStatus), bei Bedarf
/// atlas/changedLines im Hintergrund fragen (TAtlasNewCodeCache sagt wann; Speichern der Datei im oberen Editor,
/// Commit und Branchwechsel erkennt der Stand aus Age) und die geänderten Zeilen samt den
/// Änderungsmarken offener Puffer (Snapshot) als IAtlasNewCodeLines bereitstellen. Lines ist nil, solange der
/// Schalter aus oder gesperrt ist; bis die erste Antwort da ist, gelten nur die Zeilen der Puffer, und die
/// Statuszeile sagt, dass ermittelt wird. Version zählt jede neue Lines hoch: Fenster und Statusleiste bauen dann neu.
/// Den Zugang zu Server, Dateisystem und Änderungsmarken liefert die IDE-Seite (TAtlasNewCodeEnvironment), damit die
/// Tests ihn ersetzen. Eine späte Antwort nach Free fasst nichts mehr an.</remarks>
unit Atlas.IDE.Base.Platform.Problems.NewCodeSource;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Problems.NewCode,
  Atlas.IDE.Base.Platform.Problems.NewCodeCache,
  Atlas.IDE.Base.Platform.Problems.NewCodeStatus;

type
  /// <summary>Anfrage AMethod mit Parametern AParamsJson im Hintergrund; ADone im Hauptthread mit der Antwort ('' bei
  /// Fehler). False = nicht gestellt (kein Server).</summary>
  TAtlasNewCodeRequestFunc = reference to function(const AMethod, AParamsJson: string;
    const ADone: TProc<string>): Boolean;
  /// <summary>Änderungsmarken des Puffers AFileName gegen den letzten übertragenen Stand; False ohne.</summary>
  TAtlasNewCodeSnapshotFunc = reference to function(const AFileName: string;
    out AChanges: TAtlasLineChangeList): Boolean;
  /// <summary>Arbeitskopie zum Ordner AFolder nach vcs.provider.</summary>
  TAtlasNewCodeDetectFunc = reference to function(const AFolder: string;
    AProvider: TAtlasVcsProvider): TAtlasVcsWorkingCopy;

  /// <summary>Zugang der IDE-Seite; Request und Snapshot dürfen fehlen.</summary>
  TAtlasNewCodeEnvironment = record
    Request: TAtlasNewCodeRequestFunc;
    Snapshot: TAtlasNewCodeSnapshotFunc;
    Detect: TAtlasNewCodeDetectFunc;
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

  TAtlasNewCodeSource = class
  private
    FEnvironment: TAtlasNewCodeEnvironment;
    FCache: TAtlasNewCodeCache;
    FQuery: TAtlasNewCodeQuery;
    FFolderKey: string;
    FCopy: TAtlasVcsWorkingCopy;
    FEnabled: Boolean;
    FBlock: TAtlasNewCodeBlock;
    FLines: IAtlasNewCodeLines;
    FLinesKey: string;
    FAnswers: Integer;
    FVersion: Integer;
    /// <summary>Lebt die Quelle noch? Späte Antworten fragen das, bevor sie etwas anfassen.</summary>
    FAlive: IInterface;
    /// <summary>Setzt die geänderten Zeilen ALines unter dem Schlüssel AKey.</summary>
    procedure SetLines(const ALines: IAtlasNewCodeLines; const AKey: string);
    /// <summary>Erkennt die Arbeitskopie der Datei AFileName mit dem Anbieter AProvider.</summary>
    procedure Detect(const AFileName, AProvider: string);
    /// <summary>Fragt den Server nach den geänderten Zeilen, wenn eine Anfrage fällig ist.</summary>
    procedure Ask(ANowMs: UInt64);
    /// <summary>Übernimmt die Antwort AJson zur Anfrage ASerial, wenn sie die jüngste ist.</summary>
    procedure Answered(ASerial: Integer; const AJson: string);
    /// <summary>Ungespeicherte Zeilen des Puffers AFileName (Änderungsmarken); False ohne Marken.</summary>
    function Buffered(const AFileName: string; out AChanges: TAtlasLineChangeList): Boolean;
    /// <summary>Datei und Bereiche an den Schlüssel der Zeilen hängen.</summary>
    class procedure AppendChanges(AKey: TStringBuilder; const AFileName: string;
      const AChanges: TAtlasLineChangeList); static;
    /// <summary>Baut die geänderten Zeilen der offenen Dateien AOpen aus der Antwort.</summary>
    procedure BuildLines(const AOpen: TArray<string>);
  public
    /// <summary>Quelle mit dem Zugang AEnvironment zu Dateisystem und Arbeitskopie.</summary>
    constructor Create(const AEnvironment: TAtlasNewCodeEnvironment);
    destructor Destroy; override;
    /// <summary>Ein Takt: ASettings, Datei im oberen Editor (AFileName, '' = die letzte gilt weiter), offene Dateien
    /// (AOpen) für die Änderungsmarken, Zeit in ms.</summary>
    procedure Update(const ASettings: TAtlasNewCodeSettings; const AFileName: string; const AOpen: TArray<string>;
      ANowMs: UInt64);
    /// <summary>Geänderte Zeilen für den Filter; nil, solange der Schalter aus oder gesperrt ist.</summary>
    function Lines: IAtlasNewCodeLines;
    /// <summary>Statuszeile „n neu · m gesamt · Basis: …“, der Grund einer Sperre bzw. „wird ermittelt“; '' aus.
    /// </summary>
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
  /// <summary>Marke für späte Antworten: lebt, bis die Quelle geht.</summary>
  IAlive = interface
    ['{3F1D6B52-8C47-4E0A-B9D2-5A7E1C4F8B63}']
    function Alive: Boolean;
    procedure Kill;
  end;

  TAlive = class(TInterfacedObject, IAlive)
  private
    FDead: Boolean;
  public
    function Alive: Boolean;
    procedure Kill;
  end;

function TAlive.Alive: Boolean;
begin
  Result := not FDead;
end;

procedure TAlive.Kill;
begin
  FDead := True;
end;

{ TAtlasNewCodeSource }

constructor TAtlasNewCodeSource.Create(const AEnvironment: TAtlasNewCodeEnvironment);
begin
  inherited Create;
  FEnvironment := AEnvironment;
  FCache := TAtlasNewCodeCache.Create;
  FAlive := TAlive.Create;
end;

destructor TAtlasNewCodeSource.Destroy;
begin
  (FAlive as IAlive).Kill;
  FAlive := nil;
  FCache.Free;
  inherited Destroy;
end;

procedure TAtlasNewCodeSource.SetLines(const ALines: IAtlasNewCodeLines; const AKey: string);
begin
  if (ALines = nil) and (FLines = nil) then
  begin
    Exit;
  end;
  FLines := ALines;
  FLinesKey := AKey;
  Inc(FVersion);
end;

procedure TAtlasNewCodeSource.Detect(const AFileName, AProvider: string);
var
  mKey: string;
begin
  if AFileName = '' then
  begin
    Exit;
  end;
  FQuery.FileName := AFileName;
  mKey := ExtractFileDir(AFileName) + '|' + AProvider;
  if (mKey = FFolderKey) or not Assigned(FEnvironment.Detect) then
  begin
    Exit;
  end;
  FFolderKey := mKey;
  FCopy := FEnvironment.Detect(ExtractFileDir(AFileName), TAtlasNewCodeCache.ProviderOf(AProvider));
end;

procedure TAtlasNewCodeSource.Answered(ASerial: Integer; const AJson: string);
var
  mAnswer: TAtlasChangedAnswer;
  mOk: Boolean;
begin
  mOk := (AJson <> '') and TAtlasChangedLines.FromJson(AJson, FEnvironment.UriToPath, mAnswer);
  if FCache.Arrive(ASerial, mOk, mAnswer) then
  begin
    Inc(FAnswers);
    // Status ändert sich auch ohne neue Zeilen (Fehler): Fenster und Statusleiste neu.
    Inc(FVersion);
  end;
end;

procedure TAtlasNewCodeSource.Ask(ANowMs: UInt64);
var
  mSerial: Integer;
  mSelf: TAtlasNewCodeSource;
  mAlive: IInterface;
  mUri: string;
begin
  if not FCache.Due(FQuery, ANowMs) then
  begin
    Exit;
  end;
  mSerial := FCache.Start(FQuery, ANowMs);
  mSelf := Self;
  mAlive := FAlive;
  mUri := FQuery.FileName;
  if Assigned(FEnvironment.PathToUri) then
  begin
    mUri := FEnvironment.PathToUri(mUri);
  end;
  if not Assigned(FEnvironment.Request) or not FEnvironment.Request(TAtlasChangedLines.cMethod,
    TAtlasChangedLines.Params(mUri, FQuery.Base, FQuery.Days, True),
    procedure(AJson: string)
    begin
      if (mAlive as IAlive).Alive then
      begin
        mSelf.Answered(mSerial, AJson);
      end;
    end) then
  begin
    Answered(mSerial, '');
  end;
end;

function TAtlasNewCodeSource.Buffered(const AFileName: string; out AChanges: TAtlasLineChangeList): Boolean;
begin
  AChanges := nil;
  Result := Assigned(FEnvironment.Snapshot) and FEnvironment.Snapshot(AFileName, AChanges) and (AChanges <> nil);
end;

class procedure TAtlasNewCodeSource.AppendChanges(AKey: TStringBuilder; const AFileName: string;
  const AChanges: TAtlasLineChangeList);
var
  mChange: TAtlasLineChange;
begin
  AKey.Append('|').Append(AFileName);
  for mChange in AChanges do
  begin
    AKey.Append(':').Append(mChange.Line).Append('+').Append(mChange.Count);
  end;
end;

procedure TAtlasNewCodeSource.BuildLines(const AOpen: TArray<string>);
var
  mAnswer: TAtlasChangedAnswer;
  mKey: TStringBuilder;
  mFileName: string;
  mChanges: TAtlasLineChangeList;
begin
  mAnswer := Default(TAtlasChangedAnswer);
  if FCache.Have then
  begin
    mAnswer := FCache.Answer;
  end;
  mKey := TStringBuilder.Create(IntToStr(FAnswers));
  try
    for mFileName in AOpen do
    begin
      if Buffered(mFileName, mChanges) then
      begin
        mAnswer := TAtlasNewCodeCache.WithBuffer(mAnswer, mFileName, mChanges);
        AppendChanges(mKey, mFileName, mChanges);
      end;
    end;
    if (FLines = nil) or (mKey.ToString <> FLinesKey) then
    begin
      SetLines(TAtlasNewCodeLines.Create(mAnswer), mKey.ToString);
    end;
  finally
    mKey.Free;
  end;
end;

procedure TAtlasNewCodeSource.Update(const ASettings: TAtlasNewCodeSettings; const AFileName: string;
  const AOpen: TArray<string>; ANowMs: UInt64);
begin
  FEnabled := ASettings.Enabled;
  // Auch ausgeschaltet: Der Schalter zeigt, ob er ohne Versionsverwaltung gesperrt ist.
  Detect(AFileName, ASettings.Provider);
  FQuery.Vcs := TAtlasNewCodeCache.VcsName(FCopy.Kind);
  FQuery.Root := FCopy.Root;
  FQuery.Base := ASettings.Base;
  FQuery.Days := ASettings.Days;
  FBlock := TAtlasNewCodeStatus.Block(FQuery.Vcs, FQuery.Base);
  if not FEnabled or (FBlock <> TAtlasNewCodeBlock.None) then
  begin
    SetLines(nil, '');
    Exit;
  end;
  FQuery.Stamp := '';
  if Assigned(FEnvironment.Age) then
  begin
    // Speichern der Datei im oberen Editor fragt ebenfalls neu.
    FQuery.Stamp := TAtlasNewCodeCache.Stamp(FCopy, FEnvironment.Age) + '|' +
      IntToStr(FEnvironment.Age(FQuery.FileName));
  end;
  Ask(ANowMs);
  BuildLines(AOpen);
end;

function TAtlasNewCodeSource.Lines: IAtlasNewCodeLines;
begin
  Result := FLines;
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
  if FCache.Have then
  begin
    Exit(TAtlasNewCodeStatus.Status(ANew, AAll, FCache.Answer));
  end;
  Result := TAtlasNewCodeStatus.Counter(ANew, AAll) + ' · ';
  if FCache.Failed then
  begin
    Result := Result + TAtlasProblemsStrings.Text(TAtlasProblemsTextId.NewCodeFailed);
  end
  else
  begin
    Result := Result + TAtlasProblemsStrings.Text(TAtlasProblemsTextId.NewCodeLoading);
  end;
end;

end.
