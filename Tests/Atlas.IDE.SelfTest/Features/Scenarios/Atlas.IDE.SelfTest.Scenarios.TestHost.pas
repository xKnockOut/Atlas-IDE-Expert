unit Atlas.IDE.SelfTest.Scenarios.TestHost;

// Attrappe der IDE für die Tests des Selbsttests (#3638): erfüllt IAtlasScenarioHost mit einer Uhr, die der Test
// selbst weiterstellt, Prüfpunkten, die erst ab einer Zeit bereit sind, Befehlen und Tasten, die sich aufzeichnen,
// scheitern oder eine Ausnahme auslösen, und einem Protokoll. Module und Störungen (#3926, #4013) zeichnet
// TAtlasTestDisruption auf. Dazu Pump, das den Ablauf mit der Uhr antreibt.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Diagnostics.Contract.Faults,
  Atlas.IDE.Base.Foundation.SelfTest,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.Internals.Runner;

type
  /// <summary>Ein Prüfpunkt der Attrappe: Value gilt ab ReadyAtMs, davor ist er nicht bereit.</summary>
  TAtlasTestProbe = record
    Value: TAtlasSelfTestValue;
    ReadyAtMs: Int64;
  end;

  /// <summary>Module und Störungen der Attrappe: zeichnet jeden Aufruf in Calls auf.</summary>
  TAtlasTestDisruption = class(TInterfacedObject, IAtlasScenarioDisruption)
  public
    /// <summary>Module der IDE, wie Modules sie nennt.</summary>
    ModuleIds: TArray<string>;
    /// <summary>Aufrufe in ihrer Reihenfolge: „unload x“, „unload package x“, „load x“, „fault name“, „restore“.
    /// </summary>
    Calls: TList<string>;
    /// <summary>Text, mit dem Abmelden, Anmelden und Störung scheitern; '' = sie gelingen.</summary>
    StepError: string;
    /// <summary>Text, mit dem Restore scheitert; '' = es gelingt.</summary>
    RestoreError: string;
    constructor Create;
    destructor Destroy; override;
    function Modules: TArray<string>;
    function UnloadModule(const AModuleId: string; AWholePackage: Boolean; out AError: string): Boolean;
    function LoadModule(const AModuleId: string; out AError: string): Boolean;
    function InjectFault(const AFault: TAtlasFault; out AError: string): Boolean;
    function Restore(out AError: string): Boolean;
    /// <summary>Alle Aufrufe mit Komma.</summary>
    function CallText: string;
  end;

  TAtlasScenarioTestHost = class(TInterfacedObject, IAtlasScenarioHost)
  private
    FProbes: TDictionary<string, TAtlasTestProbe>;
    FDisruption: TAtlasTestDisruption;
    FDisruptionRef: IAtlasScenarioDisruption;
  public
    /// <summary>Die Uhr in Millisekunden; der Test stellt sie weiter.</summary>
    Clock: Int64;
    /// <summary>Atlas ist ab dieser Zeit bereit; vorher meldet IsReady den Grund ReadyReason.</summary>
    ReadyAtMs: Int64;
    ReadyReason: string;
    OpenError: string;
    GoToError: string;
    FileText: string;
    /// <summary>Befehl oder Taste, die scheitern (Rückgabe False) bzw. eine Ausnahme auslösen.</summary>
    FailCommand: string;
    ThrowCommand: string;
    /// <summary>Zeile, die ein Befehl ins Protokoll schreibt (bevor er scheitert oder gelingt).</summary>
    LogOnCommand: string;
    Opened: TList<string>;
    Commands: TList<string>;
    Keys: TList<string>;
    Log: TList<string>;
    CaretLine: Integer;
    CaretCharacter: Integer;
    Moves: Integer;
    constructor Create;
    destructor Destroy; override;
    /// <summary>Prüfpunkt AId mit AValue (Ready wird gesetzt) ab ARadyAtMs.</summary>
    procedure SetProbe(const AId: string; const AValue: TAtlasSelfTestValue; AReadyAtMs: Int64 = 0);
    function NowMs: Int64;
    function IsReady(out AReason: string): Boolean;
    function OpenFile(const AProjectPath, AFilePath: string; out AText, AError: string): Boolean;
    function MoveCaret(ALine, ACharacter: Integer; out AError: string): Boolean;
    function RunCommand(const AId: string; out AError: string): Boolean;
    function PressKey(const AKey: TAtlasScenarioKey; out AError: string): Boolean;
    function HasProbe(const AId: string): Boolean;
    function ReadProbe(const AId, AArgument: string): TAtlasSelfTestValue;
    function LogMark: Int64;
    function LogLinesSince(AMark: Int64): TArray<string>;
    function Disruption: IAtlasScenarioDisruption;
    /// <summary>Die Attrappe hinter Disruption.</summary>
    property Fake: TAtlasTestDisruption read FDisruption;
  end;

  TAtlasScenarioPump = class
  public
    /// <summary>Ruft Advance auf und stellt AHost.Clock je Aufruf um AStepMs weiter, bis der Lauf zu Ende ist oder
    /// AMaxTicks erreicht sind. Gibt die Zahl der Aufrufe zurück.</summary>
    class function Run(ARunner: TAtlasScenarioRunner; AHost: TAtlasScenarioTestHost; AStepMs, AMaxTicks: Integer):
      Integer; static;
  end;

/// <summary>Text als bereiter Wert.</summary>
function TestText(const AText: string): TAtlasSelfTestValue;
/// <summary>Liste als bereiter Wert.</summary>
function TestList(const AItems: array of string): TAtlasSelfTestValue;
/// <summary>Bedingung: Sonde AProbe enthält AText.</summary>
function TestContains(const AProbe, AText: string): TAtlasScenarioCondition;
/// <summary>Die Szenarien, wie die Shell sie erzeugt.</summary>
function TestScenarioService: IAtlasScenarioService;

implementation

uses
  Atlas.IDE.SelfTest.Scenarios.Providers.Service;

function TestText(const AText: string): TAtlasSelfTestValue;
begin
  Result := Default(TAtlasSelfTestValue);
  Result.Ready := True;
  Result.Text := AText;
end;

function TestScenarioService: IAtlasScenarioService;
begin
  Result := TAtlasScenarioService.Create;
end;

function TestList(const AItems: array of string): TAtlasSelfTestValue;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasSelfTestValue);
  Result.Ready := True;
  Result.IsList := True;
  SetLength(Result.Items, Length(AItems));
  for mIndex := 0 to High(AItems) do
  begin
    Result.Items[mIndex] := AItems[mIndex];
  end;
end;

function TestContains(const AProbe, AText: string): TAtlasScenarioCondition;
begin
  Result := Default(TAtlasScenarioCondition);
  Result.Probe := AProbe;
  Result.Compare := TAtlasScenarioCompare.Contains;
  Result.Text := AText;
end;

{ TAtlasTestDisruption }

constructor TAtlasTestDisruption.Create;
begin
  inherited Create;
  Calls := TList<string>.Create;
end;

destructor TAtlasTestDisruption.Destroy;
begin
  Calls.Free;
  inherited Destroy;
end;

function TAtlasTestDisruption.Modules: TArray<string>;
begin
  Result := ModuleIds;
end;

function TAtlasTestDisruption.UnloadModule(const AModuleId: string; AWholePackage: Boolean; out AError: string):
  Boolean;
begin
  if AWholePackage then
  begin
    Calls.Add('unload package ' + AModuleId);
  end
  else
  begin
    Calls.Add('unload ' + AModuleId);
  end;
  AError := StepError;
  Result := StepError = '';
end;

function TAtlasTestDisruption.LoadModule(const AModuleId: string; out AError: string): Boolean;
begin
  Calls.Add('load ' + AModuleId);
  AError := StepError;
  Result := StepError = '';
end;

function TAtlasTestDisruption.InjectFault(const AFault: TAtlasFault; out AError: string): Boolean;
begin
  Calls.Add(Format('fault %d %s %d %d', [Ord(AFault.Kind), AFault.Name, AFault.Ms, AFault.Count]));
  AError := StepError;
  Result := StepError = '';
end;

function TAtlasTestDisruption.Restore(out AError: string): Boolean;
begin
  Calls.Add('restore');
  AError := RestoreError;
  Result := RestoreError = '';
end;

function TAtlasTestDisruption.CallText: string;
begin
  Result := string.Join(', ', Calls.ToArray);
end;

{ TAtlasScenarioTestHost }

constructor TAtlasScenarioTestHost.Create;
begin
  inherited Create;
  FDisruption := TAtlasTestDisruption.Create;
  FDisruptionRef := FDisruption;
  FProbes := TDictionary<string, TAtlasTestProbe>.Create;
  Opened := TList<string>.Create;
  Commands := TList<string>.Create;
  Keys := TList<string>.Create;
  Log := TList<string>.Create;
  ReadyReason := 'server is indexing';
end;

destructor TAtlasScenarioTestHost.Destroy;
begin
  Log.Free;
  Keys.Free;
  Commands.Free;
  Opened.Free;
  FProbes.Free;
  inherited Destroy;
end;

procedure TAtlasScenarioTestHost.SetProbe(const AId: string; const AValue: TAtlasSelfTestValue;
  AReadyAtMs: Int64);
var
  mProbe: TAtlasTestProbe;
begin
  mProbe.Value := AValue;
  mProbe.Value.Ready := True;
  mProbe.ReadyAtMs := AReadyAtMs;
  FProbes.AddOrSetValue(AId, mProbe);
end;

function TAtlasScenarioTestHost.NowMs: Int64;
begin
  Result := Clock;
end;

function TAtlasScenarioTestHost.IsReady(out AReason: string): Boolean;
begin
  Result := Clock >= ReadyAtMs;
  AReason := '';
  if not Result then
  begin
    AReason := ReadyReason;
  end;
end;

function TAtlasScenarioTestHost.OpenFile(const AProjectPath, AFilePath: string; out AText, AError: string): Boolean;
begin
  Opened.Add(AProjectPath + '|' + AFilePath);
  AText := FileText;
  AError := OpenError;
  Result := OpenError = '';
end;

function TAtlasScenarioTestHost.MoveCaret(ALine, ACharacter: Integer; out AError: string): Boolean;
begin
  Inc(Moves);
  CaretLine := ALine;
  CaretCharacter := ACharacter;
  AError := GoToError;
  Result := GoToError = '';
end;

function TAtlasScenarioTestHost.RunCommand(const AId: string; out AError: string): Boolean;
begin
  Commands.Add(AId);
  if LogOnCommand <> '' then
  begin
    Log.Add(LogOnCommand);
  end;
  if AId = ThrowCommand then
  begin
    raise EArgumentException.Create('command exploded');
  end;
  Result := AId <> FailCommand;
  AError := '';
  if not Result then
  begin
    AError := 'no such command';
  end;
end;

function TAtlasScenarioTestHost.PressKey(const AKey: TAtlasScenarioKey; out AError: string): Boolean;
var
  mText: string;
begin
  // Als Text „Ctrl+Shift+Alt+<Code in Hex>“, damit Tests lesen, was gedrückt wurde.
  mText := IntToHex(AKey.Code, 2);
  if AKey.Alt then
  begin
    mText := 'Alt+' + mText;
  end;
  if AKey.Shift then
  begin
    mText := 'Shift+' + mText;
  end;
  if AKey.Ctrl then
  begin
    mText := 'Ctrl+' + mText;
  end;
  Keys.Add(mText);
  Result := mText <> FailCommand;
  AError := '';
  if not Result then
  begin
    AError := 'no such key';
  end;
end;

function TAtlasScenarioTestHost.HasProbe(const AId: string): Boolean;
begin
  Result := FProbes.ContainsKey(AId);
end;

function TAtlasScenarioTestHost.ReadProbe(const AId, AArgument: string): TAtlasSelfTestValue;
var
  mProbe: TAtlasTestProbe;
begin
  Result := Default(TAtlasSelfTestValue);
  if FProbes.TryGetValue(AId, mProbe) and (Clock >= mProbe.ReadyAtMs) then
  begin
    Result := mProbe.Value;
  end;
end;

function TAtlasScenarioTestHost.LogMark: Int64;
begin
  Result := Log.Count;
end;

function TAtlasScenarioTestHost.LogLinesSince(AMark: Int64): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Log.Count - Integer(AMark));
  for mIndex := Integer(AMark) to Log.Count - 1 do
  begin
    Result[mIndex - Integer(AMark)] := Log[mIndex];
  end;
end;

function TAtlasScenarioTestHost.Disruption: IAtlasScenarioDisruption;
begin
  Result := FDisruptionRef;
end;

{ TAtlasScenarioPump }

class function TAtlasScenarioPump.Run(ARunner: TAtlasScenarioRunner; AHost: TAtlasScenarioTestHost; AStepMs,
  AMaxTicks: Integer): Integer;
begin
  Result := 0;
  ARunner.Start;
  while (ARunner.State = TAtlasScenarioRunState.Running) and (Result < AMaxTicks) do
  begin
    ARunner.Advance;
    AHost.Clock := AHost.Clock + AStepMs;
    Inc(Result);
  end;
end;

end.
