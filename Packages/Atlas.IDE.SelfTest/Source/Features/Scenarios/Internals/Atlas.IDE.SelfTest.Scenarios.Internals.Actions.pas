/// <summary>Was der Ablauf eines Szenarios mit der IDE tut: Schritte ausführen, Prüfpunkte lesen, die IDE
/// zurückstellen.</summary>
/// <remarks>
/// Trennt den Umgang mit der IDE von der Zustandsmaschine (Atlas.IDE.SelfTest.Scenarios.Internals.Stepper): Sie
/// entscheidet, wann ein Schritt dran ist, hier steht, was er heißt. Merkt sich dabei, ob ein Schritt die IDE gestört
/// hat (#3926, #4013), und misst am Takt des Ablaufs den längsten Hänger (Prüfpunkt hang.max). Ohne VCL.</remarks>
unit Atlas.IDE.SelfTest.Scenarios.Internals.Actions;

interface

uses
  Atlas.IDE.Base.Foundation.SelfTest,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.Internals.HangMeter;

type
  TAtlasScenarioActions = record
  private
    FHost: IAtlasScenarioHost;
    FHang: TAtlasScenarioHangMeter;
    /// <summary>Hat ein Schritt die IDE gestört, und sie ist noch nicht zurückgestellt?</summary>
    FDisrupted: Boolean;
  public
    /// <summary>AHost: die IDE, mit der gearbeitet wird; noch ist nichts gestört.</summary>
    constructor Create(const AHost: IAtlasScenarioHost);
    /// <summary>Beginnt die Messung von hang.max neu.</summary>
    procedure StartClock;
    /// <summary>Ein Takt des Ablaufs, für hang.max.</summary>
    procedure Beat;
    /// <summary>Gibt AStep an die IDE; False und der Grund in AError, wenn er nicht gelingt. Auf WaitFor und Hold
    /// wartet der Ablauf selbst, sie kommen hier nicht an.</summary>
    function Execute(const AStep: TAtlasScenarioStep; out AError: string): Boolean;
    /// <summary>Wert des Prüfpunkts von ACondition; hang.max aus dem eigenen Takt, alle anderen aus der IDE.</summary>
    function Read(const ACondition: TAtlasScenarioCondition): TAtlasSelfTestValue;
    /// <summary>Stellt die IDE zurück, wenn ein Schritt sie gestört hat (einmal, auch wenn es misslingt). Misslingt
    /// das, ist das Ergebnis False und der Grund steht in AError.</summary>
    function Restore(out AError: string): Boolean;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.SelfTest.Scenarios.Internals.Keys;

const
  cUnknownKey = 'Unknown key combination';
  cNotRestored = 'The IDE is not back in its initial state: %s';
  /// <summary>Schritte, nach denen die IDE zurückzustellen ist.</summary>
  cDisrupting = [TAtlasScenarioStepKind.Unload, TAtlasScenarioStepKind.Load, TAtlasScenarioStepKind.Fault];

{ TAtlasScenarioActions }

constructor TAtlasScenarioActions.Create(const AHost: IAtlasScenarioHost);
begin
  FHost := AHost;
  FHang := Default(TAtlasScenarioHangMeter);
  FDisrupted := False;
end;

procedure TAtlasScenarioActions.StartClock;
begin
  FHang.Start(FHost.NowMs);
end;

procedure TAtlasScenarioActions.Beat;
begin
  FHang.Beat(FHost.NowMs);
end;

function TAtlasScenarioActions.Execute(const AStep: TAtlasScenarioStep; out AError: string): Boolean;
var
  mKey: TAtlasScenarioKey;
begin
  AError := '';
  // Vor dem Aufruf: Auch ein gescheiterter Schritt kann die Hälfte getan haben.
  FDisrupted := FDisrupted or (AStep.Kind in cDisrupting);
  case AStep.Kind of
    TAtlasScenarioStepKind.Command:
      Result := FHost.RunCommand(AStep.Command, AError);
    TAtlasScenarioStepKind.Unload:
      Result := FHost.Disruption.UnloadModule(AStep.Command, AStep.WholePackage, AError);
    TAtlasScenarioStepKind.Load:
      Result := FHost.Disruption.LoadModule(AStep.Command, AError);
    TAtlasScenarioStepKind.Fault:
      Result := FHost.Disruption.InjectFault(AStep.Fault, AError);
    TAtlasScenarioStepKind.Restart:
      begin
        StartClock;
        Result := True;
      end;
  else
    Result := TAtlasScenarioKeys.Parse(AStep.Command, mKey);
    if Result then
    begin
      Result := FHost.PressKey(mKey, AError);
    end
    else
    begin
      AError := cUnknownKey;
    end;
  end;
end;

function TAtlasScenarioActions.Read(const ACondition: TAtlasScenarioCondition): TAtlasSelfTestValue;
begin
  if ACondition.Probe = TAtlasScenarioHangMeter.cProbe then
  begin
    Result := FHang.Value(FHost.NowMs);
  end
  else
  begin
    Result := FHost.ReadProbe(ACondition.Probe, ACondition.Argument);
  end;
end;

function TAtlasScenarioActions.Restore(out AError: string): Boolean;
begin
  Result := True;
  AError := '';
  if FDisrupted then
  begin
    FDisrupted := False;
    Result := FHost.Disruption.Restore(AError);
    if not Result then
    begin
      AError := Format(cNotRestored, [AError]);
    end;
  end;
end;

end.
