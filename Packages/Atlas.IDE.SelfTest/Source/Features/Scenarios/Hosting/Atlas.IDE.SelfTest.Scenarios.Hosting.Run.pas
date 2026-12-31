/// <summary>Ein Lauf des Selbsttests: gewählte Szenarien eines Satzes und die Zuordnung ihrer Ergebnisse zum
/// Satz.</summary>
/// <remarks>
/// Ein Lauf des Selbsttests (#3638): die gewählten Szenarien eines Satzes über einen IAtlasScenarioRun und die
/// Zuordnung seiner Ergebnisse zu den Plätzen im Satz. Das Fenster zeigt immer den ganzen Satz; der Lauf meldet, wo er
/// steht und was sich geändert hat. Ohne VCL.</remarks>
unit Atlas.IDE.SelfTest.Scenarios.Hosting.Run;

interface

uses
  System.SysUtils,
  Atlas.IDE.SelfTest.Scenarios.Contract;

type
  TAtlasSelfTestRun = class
  private
    FRunner: IAtlasScenarioRun;
    FScenarios: TArray<TAtlasScenario>;
    /// <summary>Index im Satz zu jedem Szenario des Laufs.</summary>
    FMap: TArray<Integer>;
    FOnChanged: TProc;
    FOnFinished: TProc;
    /// <summary>Ein Szenario hat begonnen oder sein Ergebnis bekommen: OnChanged melden.</summary>
    procedure ScenarioChanged(AIndex: Integer);
    /// <summary>Der Ablauf ist zu Ende: OnFinished melden.</summary>
    procedure RunnerFinished;
    /// <summary>Lesefunktion von Waiting.</summary>
    function GetWaiting: Boolean;
    /// <summary>Lesefunktion von WaitReason.</summary>
    function GetWaitReason: string;
  public
    /// <summary>AService führt die Szenarien aus. AScenarios sind die Szenarien des ganzen Satzes, AIndices die
    /// Plätze der auszuführenden darin; Plätze außerhalb des Satzes fallen weg.</summary>
    constructor Create(const AService: IAtlasScenarioService; const AHost: IAtlasScenarioHost;
      const AScenarios: TArray<TAtlasScenario>; const AIndices: TArray<Integer>);
    destructor Destroy; override;
    /// <summary>Alle Plätze des Laufs in AResults zurücksetzen (nicht gelaufen, mit der Kennung).</summary>
    procedure Reset(var AResults: TArray<TAtlasScenarioResult>);
    /// <summary>Lauf beginnen.</summary>
    procedure Start;
    /// <summary>Den Lauf ein Stück weiterbringen.</summary>
    procedure Advance;
    /// <summary>Lauf anhalten.</summary>
    procedure Stop;
    /// <summary>Die Ergebnisse des Laufs an ihre Plätze in AResults schreiben.</summary>
    procedure CopyResults(var AResults: TArray<TAtlasScenarioResult>);
    /// <summary>Zahl der Szenarien des Laufs.</summary>
    function Count: Integer;
    /// <summary>Stelle des laufenden Szenarios im Lauf (ab 0, begrenzt auf den Lauf).</summary>
    function Position: Integer;
    /// <summary>Das laufende Szenario.</summary>
    function Current: TAtlasScenario;
    /// <summary>Wartet der Lauf darauf, dass Atlas bereit wird? Der Grund steht in WaitReason.</summary>
    property Waiting: Boolean read GetWaiting;
    /// <summary>Warum Atlas noch nicht bereit ist, in der Sprache der Oberfläche; '' ohne Warten.</summary>
    property WaitReason: string read GetWaitReason;
    /// <summary>Ein Szenario hat begonnen oder sein Ergebnis bekommen.</summary>
    property OnChanged: TProc read FOnChanged write FOnChanged;
    /// <summary>Der Lauf ist zu Ende (auch nach „Anhalten“).</summary>
    property OnFinished: TProc read FOnFinished write FOnFinished;
  end;

implementation

uses
  Atlas.Plugin.Calls.Optional;

{ TAtlasSelfTestRun }

constructor TAtlasSelfTestRun.Create(const AService: IAtlasScenarioService; const AHost: IAtlasScenarioHost;
  const AScenarios: TArray<TAtlasScenario>; const AIndices: TArray<Integer>);
var
  mList: TArray<TAtlasScenario>;
  mIndex: Integer;
begin
  inherited Create;
  FScenarios := AScenarios;
  mList := nil;
  for mIndex in AIndices do
  begin
    if (mIndex >= 0) and (mIndex <= High(AScenarios)) then
    begin
      mList := mList + [AScenarios[mIndex]];
      FMap := FMap + [mIndex];
    end;
  end;
  FRunner := AService.NewRun(AHost, mList);
  FRunner.Observe(ScenarioChanged, ScenarioChanged, RunnerFinished);
end;

destructor TAtlasSelfTestRun.Destroy;
begin
  if FRunner <> nil then
  begin
    FRunner.Observe(nil, nil, nil);
  end;
  FRunner := nil;
  inherited Destroy;
end;

procedure TAtlasSelfTestRun.ScenarioChanged(AIndex: Integer);
begin
  TAtlasCalls.Call(FOnChanged);
end;

procedure TAtlasSelfTestRun.RunnerFinished;
begin
  TAtlasCalls.Call(FOnFinished);
end;

function TAtlasSelfTestRun.GetWaiting: Boolean;
begin
  Result := FRunner.Waiting;
end;

function TAtlasSelfTestRun.GetWaitReason: string;
begin
  Result := FRunner.WaitReason;
end;

procedure TAtlasSelfTestRun.Reset(var AResults: TArray<TAtlasScenarioResult>);
var
  mIndex: Integer;
begin
  for mIndex in FMap do
  begin
    AResults[mIndex] := Default(TAtlasScenarioResult);
    AResults[mIndex].Id := FScenarios[mIndex].Id;
  end;
end;

procedure TAtlasSelfTestRun.Start;
begin
  FRunner.Start;
end;

procedure TAtlasSelfTestRun.Advance;
begin
  FRunner.Advance;
end;

procedure TAtlasSelfTestRun.Stop;
begin
  FRunner.Stop;
end;

procedure TAtlasSelfTestRun.CopyResults(var AResults: TArray<TAtlasScenarioResult>);
var
  mIndex: Integer;
  mResults: TArray<TAtlasScenarioResult>;
begin
  mResults := FRunner.Results;
  for mIndex := 0 to High(FMap) do
  begin
    if mIndex <= High(mResults) then
    begin
      AResults[FMap[mIndex]] := mResults[mIndex];
    end;
  end;
end;

function TAtlasSelfTestRun.Count: Integer;
begin
  Result := Length(FMap);
end;

function TAtlasSelfTestRun.Position: Integer;
begin
  Result := FRunner.Index;
  if (Result < 0) or (Result > High(FMap)) then
  begin
    Result := 0;
  end;
end;

function TAtlasSelfTestRun.Current: TAtlasScenario;
begin
  Result := Default(TAtlasScenario);
  if Count > 0 then
  begin
    Result := FScenarios[FMap[Position]];
  end;
end;

end.
