/// <summary>IAtlasScenarioService über Reader, Modulaufteilung, Pfade und Ablauf, von der Shell erzeugt.</summary>
/// <remarks>
/// IAtlasScenarioService (#3638): So liest die Shell Sätze, findet die Datei eines Szenarios und beginnt Läufe,
/// ohne TAtlasScenarioReader, TAtlasScenarioModules, TAtlasScenarioPaths und TAtlasScenarioRunner zu kennen. Ohne VCL.
/// </remarks>
unit Atlas.IDE.SelfTest.Scenarios.Providers.Service;

interface

uses
  Atlas.IDE.SelfTest.Scenarios.Contract;

type
  TAtlasScenarioService = class(TInterfacedObject, IAtlasScenarioService)
  public
    /// <inheritdoc/>
    function ReadSets(const AFolder: string; const AModules: TArray<string>): TArray<TAtlasScenarioSet>;
    /// <inheritdoc/>
    function FilePath(const AScenario: TAtlasScenario): string;
    /// <inheritdoc/>
    function NewRun(const AHost: IAtlasScenarioHost; const AScenarios: TArray<TAtlasScenario>): IAtlasScenarioRun;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.SelfTest.Scenarios.Internals.Modules,
  Atlas.IDE.SelfTest.Scenarios.Internals.Paths,
  Atlas.IDE.SelfTest.Scenarios.Internals.Reader,
  Atlas.IDE.SelfTest.Scenarios.Internals.Runner;

type
  /// <summary>IAtlasScenarioRun über einen eigenen TAtlasScenarioRunner.</summary>
  TScenarioRun = class(TInterfacedObject, IAtlasScenarioRun)
  private
    FRunner: TAtlasScenarioRunner;
  public
    /// <summary>Lauf über AScenarios mit dem Zugang AHost zur IDE.</summary>
    constructor Create(const AHost: IAtlasScenarioHost; const AScenarios: TArray<TAtlasScenario>);
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Observe(const AOnScenarioStarted, AOnScenarioFinished: TProc<Integer>; const AOnFinished: TProc);
    /// <inheritdoc/>
    procedure Start;
    /// <inheritdoc/>
    function Advance: Boolean;
    /// <inheritdoc/>
    procedure Stop;
    /// <inheritdoc/>
    function Results: TArray<TAtlasScenarioResult>;
    /// <inheritdoc/>
    function Index: Integer;
    /// <inheritdoc/>
    function Waiting: Boolean;
    /// <inheritdoc/>
    function WaitReason: string;
  end;

{ TScenarioRun }

constructor TScenarioRun.Create(const AHost: IAtlasScenarioHost; const AScenarios: TArray<TAtlasScenario>);
begin
  inherited Create;
  FRunner := TAtlasScenarioRunner.Create(AHost, AScenarios);
end;

destructor TScenarioRun.Destroy;
begin
  FreeAndNil(FRunner);
  inherited Destroy;
end;

procedure TScenarioRun.Observe(const AOnScenarioStarted, AOnScenarioFinished: TProc<Integer>;
  const AOnFinished: TProc);
begin
  FRunner.OnScenarioStarted := AOnScenarioStarted;
  FRunner.OnScenarioFinished := AOnScenarioFinished;
  FRunner.OnFinished := AOnFinished;
end;

procedure TScenarioRun.Start;
begin
  FRunner.Start;
end;

function TScenarioRun.Advance: Boolean;
begin
  Result := FRunner.Advance;
end;

procedure TScenarioRun.Stop;
begin
  FRunner.Stop;
end;

function TScenarioRun.Results: TArray<TAtlasScenarioResult>;
begin
  Result := FRunner.Results;
end;

function TScenarioRun.Index: Integer;
begin
  Result := FRunner.Index;
end;

function TScenarioRun.Waiting: Boolean;
begin
  Result := FRunner.Waiting;
end;

function TScenarioRun.WaitReason: string;
begin
  Result := FRunner.WaitReason;
end;

{ TAtlasScenarioService }

function TAtlasScenarioService.ReadSets(const AFolder: string;
  const AModules: TArray<string>): TArray<TAtlasScenarioSet>;
var
  mIndex: Integer;
begin
  Result := TAtlasScenarioReader.ReadFolder(AFolder);
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex].Scenarios := TAtlasScenarioModules.Expand(Result[mIndex].Scenarios, AModules);
  end;
end;

function TAtlasScenarioService.FilePath(const AScenario: TAtlasScenario): string;
begin
  Result := TAtlasScenarioPaths.FilePath(AScenario);
end;

function TAtlasScenarioService.NewRun(const AHost: IAtlasScenarioHost;
  const AScenarios: TArray<TAtlasScenario>): IAtlasScenarioRun;
begin
  Result := TScenarioRun.Create(AHost, AScenarios);
end;

end.
