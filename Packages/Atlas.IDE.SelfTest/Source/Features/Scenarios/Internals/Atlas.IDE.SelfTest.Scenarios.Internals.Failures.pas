/// <summary>Fehlerbilder eines Szenarios als Daten, dazu die Ausnahmen in den Protokollzeilen seit Beginn des
/// Szenarios.</summary>
/// <remarks>
/// Fehlerbilder eines Szenarios (#3638) als Daten: Was ein Schritt, eine Bedingung oder das Protokoll über einen
/// Fehlschlag sagen, als TAtlasScenarioFailure (Art, Prüfpunkt, Vorgabe und Wert, Zeit, Text). Dazu das Lesen der
/// Protokollzeilen seit Beginn eines Szenarios und die Ausnahmen darin, außerdem der Text eines Schritts für Meldungen
/// und Anzeige. Ohne VCL.</remarks>
unit Atlas.IDE.SelfTest.Scenarios.Internals.Failures;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.SelfTest,
  Atlas.IDE.SelfTest.Scenarios.Contract;

type
  TAtlasScenarioFailures = class
  public const
    /// <summary>So viele Protokollzeilen (die letzten) trägt das Ergebnis eines gescheiterten Szenarios.</summary>
    cMaxLogLines = 40;
  public
    /// <summary>Fehlschlag der Art AKind mit Text AMessage; AStepNumber (ab 1, 0 ohne) nennt den Schritt.</summary>
    class function WithMessage(AKind: TAtlasScenarioFailureKind; AStepNumber: Integer;
      const AMessage: string): TAtlasScenarioFailure; static;
    /// <summary>Text zu einer Ausnahme des Hosts („Klasse: Meldung“).</summary>
    class function HostException(const AException: Exception): string; static;
    /// <summary>Text, wenn der Lauf angehalten wurde.</summary>
    class function StoppedMessage: string; static;
    /// <summary>ACondition gilt für AValue nicht: Mismatch bei einem bereiten Wert, sonst NotReady (mit Text, ob das
    /// Modul den Prüfpunkt kennt). AElapsedMs ist die Zeit seit AStepNumber (ab 1, 0 = seit dem letzten Schritt).
    /// </summary>
    class function Condition(const AHost: IAtlasScenarioHost; const ACondition: TAtlasScenarioCondition;
      const AValue: TAtlasSelfTestValue; AStepNumber: Integer; AElapsedMs: Int64): TAtlasScenarioFailure; static;
    /// <summary>Die Erwartung gilt, aber erst nach ihrer Höchstzeit.</summary>
    class function TooSlow(const AExpectation: TAtlasScenarioExpectation; const AValue: TAtlasSelfTestValue;
      AElapsedMs: Int64): TAtlasScenarioFailure; static;
    /// <summary>Ausnahme in der Protokollzeile ALine; AStepNumber nennt den zuletzt gelaufenen Schritt (ab 1).
    /// </summary>
    class function LogException(const ALine: string; AStepNumber: Integer): TAtlasScenarioFailure; static;
    /// <summary>Die letzten Zeilen des Protokolls seit AMark (höchstens cMaxLogLines).</summary>
    class function LogTail(const AHost: IAtlasScenarioHost; AMark: Int64): TArray<string>; static;
    /// <summary>Steht in der Protokollzeile eine Ausnahme (Fehlerzeile von Atlas, ein nicht sauber abgemeldetes Modul
    /// oder eine bekannte Ausnahmeklasse)? Eine Störung, die ein Szenario selbst ausgelöst hat (EAtlasInjectedFault),
    /// zählt nicht.</summary>
    class function IsLogException(const ALine: string): Boolean; static;
    /// <summary>Text des Schritts für Ergebnis und Fenster: Befehl oder Taste, bei „warten“ und „halten“ der Prüfpunkt,
    /// beim Ab- und Anmelden dazu das Modul, bei einer Störung ihr Name und was sie trifft.</summary>
    class function StepText(const AStep: TAtlasScenarioStep): string; static;
  end;

implementation

uses
  Atlas.IDE.SelfTest.Scenarios.Internals.Conditions;

const
  cUnknownProbe = 'No module offers the probe %s';
  cProbeNotReady = 'The probe %s is not ready';
  cHostException = '%s: %s';
  cRunStopped = 'Stopped by the user';
  cUnloadStep = 'unload ';
  cUnloadPackageStep = 'unload package ';
  cLoadStep = 'load ';
  cLogException = 'Exception in atlas.log: %s';
  cAtlasErrorMarker = ' · Fehler in '; // german-ok: so beginnt eine Fehlerzeile im atlas.log (Protokoll ist deutsch)
  cInjectedMarker = 'EAtlasInjectedFault';
  cUnregisterMarker = ' not unregistered cleanly: '; // Fehler beim Stoppen eines Moduls (TAtlasModuleHost)
  cLogMarkers: array[0..6] of string = (cAtlasErrorMarker, cUnregisterMarker, 'Exception:', 'EAccessViolation',
    'EInvalidPointer', 'EOutOfMemory', 'EStackOverflow');

{ TAtlasScenarioFailures }

class function TAtlasScenarioFailures.WithMessage(AKind: TAtlasScenarioFailureKind; AStepNumber: Integer;
  const AMessage: string): TAtlasScenarioFailure;
begin
  Result := Default(TAtlasScenarioFailure);
  Result.Kind := AKind;
  Result.Message := AMessage;
  Result.StepNumber := AStepNumber;
end;

class function TAtlasScenarioFailures.HostException(const AException: Exception): string;
begin
  Result := Format(cHostException, [AException.ClassName, AException.Message]);
end;

class function TAtlasScenarioFailures.StoppedMessage: string;
begin
  Result := cRunStopped;
end;

class function TAtlasScenarioFailures.Condition(const AHost: IAtlasScenarioHost;
  const ACondition: TAtlasScenarioCondition; const AValue: TAtlasSelfTestValue; AStepNumber: Integer;
  AElapsedMs: Int64): TAtlasScenarioFailure;
begin
  Result := Default(TAtlasScenarioFailure);
  Result.Probe := ACondition.Probe;
  Result.Compare := ACondition.Compare;
  Result.ExpectedText := TAtlasScenarioConditions.ExpectedText(ACondition);
  Result.ActualText := TAtlasScenarioConditions.ValueText(AValue);
  Result.ElapsedMs := Integer(AElapsedMs);
  Result.StepNumber := AStepNumber;
  if AValue.Ready then
  begin
    Result.Kind := TAtlasScenarioFailureKind.Mismatch;
    Exit;
  end;
  Result.Kind := TAtlasScenarioFailureKind.NotReady;
  if AHost.HasProbe(ACondition.Probe) then
  begin
    Result.Message := Format(cProbeNotReady, [ACondition.Probe]);
  end
  else
  begin
    Result.Message := Format(cUnknownProbe, [ACondition.Probe]);
  end;
end;

class function TAtlasScenarioFailures.TooSlow(const AExpectation: TAtlasScenarioExpectation;
  const AValue: TAtlasSelfTestValue; AElapsedMs: Int64): TAtlasScenarioFailure;
begin
  Result := Default(TAtlasScenarioFailure);
  Result.Kind := TAtlasScenarioFailureKind.TooSlow;
  Result.Probe := AExpectation.Condition.Probe;
  Result.Compare := AExpectation.Condition.Compare;
  Result.ExpectedText := TAtlasScenarioConditions.ExpectedText(AExpectation.Condition);
  Result.ActualText := TAtlasScenarioConditions.ValueText(AValue);
  Result.ElapsedMs := Integer(AElapsedMs);
  Result.MaxMs := AExpectation.MaxMs;
end;

class function TAtlasScenarioFailures.LogException(const ALine: string; AStepNumber: Integer): TAtlasScenarioFailure;
begin
  Result := WithMessage(TAtlasScenarioFailureKind.LogException, AStepNumber, Format(cLogException, [ALine]));
end;

class function TAtlasScenarioFailures.LogTail(const AHost: IAtlasScenarioHost; AMark: Int64): TArray<string>;
var
  mLines: TArray<string>;
  mFrom: Integer;
begin
  try
    mLines := AHost.LogLinesSince(AMark);
  except
    on E: Exception do
    begin
      mLines := TArray<string>.Create(HostException(E));
    end;
  end;
  mFrom := Length(mLines) - cMaxLogLines;
  if mFrom < 0 then
  begin
    mFrom := 0;
  end;
  Result := Copy(mLines, mFrom, Length(mLines) - mFrom);
end;

class function TAtlasScenarioFailures.IsLogException(const ALine: string): Boolean;
var
  mMarker: string;
begin
  Result := False;
  if Pos(cInjectedMarker, ALine) > 0 then
  begin
    Exit;
  end;
  for mMarker in cLogMarkers do
  begin
    if Pos(mMarker, ALine) > 0 then
    begin
      Result := True;
      Exit;
    end;
  end;
end;

class function TAtlasScenarioFailures.StepText(const AStep: TAtlasScenarioStep): string;
begin
  case AStep.Kind of
    TAtlasScenarioStepKind.WaitFor, TAtlasScenarioStepKind.Hold:
      Result := AStep.Condition.Probe;
    TAtlasScenarioStepKind.Unload:
      begin
        Result := cUnloadStep + AStep.Command;
        if AStep.WholePackage then
        begin
          Result := cUnloadPackageStep + AStep.Command;
        end;
      end;
    TAtlasScenarioStepKind.Load:
      Result := cLoadStep + AStep.Command;
    TAtlasScenarioStepKind.Fault:
      Result := Trim(AStep.Command + ' ' + AStep.Fault.Name);
  else
    Result := AStep.Command;
  end;
end;

end.
