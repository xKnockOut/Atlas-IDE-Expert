/// <summary>Neu starten mit einem Griff ohne IDE: Schritte planen, Buch führen und Haltepunkte wieder
/// einschalten.</summary>
/// <remarks>
/// Neu starten mit einem Griff (#872), ohne IDE: Ablaufsteuerung.
/// - TAtlasRestartRun plant die Schritte (Beenden nur bei laufendem Programm,
///   Bauen nur bei Änderungen, Starten, Zurück an die Stelle im Editor), führt
///   Buch über Beginn, Ende und Erfolg jedes Schritts und bricht nach einem
///   Fehler ab. Text liefert die Zeile für die Leiste:
///   "Beenden 0,3 s ✓ · Bauen 2,1 s ✓ · Starten …".
/// - TAtlasRestartBreakpoints: Haltepunkte, die beim Start der Sitzung an
///   waren und jetzt aus sind (debug.restart.reenableBreakpoints), solange sie
///   läuft. Was der Benutzer nach ihrem Ende ausschaltet, bleibt aus.
/// Zeiten in Millisekunden von außen, damit sich der Ablauf ohne Uhr testen
/// lässt.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.Restart;

interface

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract.Restart;

type
  /// <summary>Ein Neustart: geplante Schritte, ihr Stand und die Zeile für die Leiste.</summary>
  TAtlasRestartRun = class(TInterfacedObject, IAtlasRestartRun)
  private
    /// <summary>Geplante Schritte in ihrer Reihenfolge.</summary>
    FSteps: TArray<TAtlasRestartStepInfo>;
    /// <summary>Index des laufenden bzw. letzten Schritts; -1 vor dem ersten.</summary>
    FCurrent: Integer;
    /// <summary>Ein Schritt ist gescheitert.</summary>
    FFailed: Boolean;
    /// <summary>Zahlenformat für Text.</summary>
    FFormat: TFormatSettings;
  public
    /// <summary>Schritte für ARunning (Programm läuft) und AChanged (seit dem letzten Build geändert);
    /// AFormat gilt für die Dauern in Text.</summary>
    constructor Create(ARunning, AChanged: Boolean; const AFormat: TFormatSettings);
    /// <inheritdoc/>
    function Advance(ANowMs: UInt64; out AStep: TAtlasRestartStep): Boolean;
    /// <inheritdoc/>
    procedure Finish(AOk: Boolean; ANowMs: UInt64);
    /// <inheritdoc/>
    function Current: TAtlasRestartStep;
    /// <inheritdoc/>
    function Running: Boolean;
    /// <inheritdoc/>
    function Done: Boolean;
    /// <inheritdoc/>
    function Failed: Boolean;
    /// <inheritdoc/>
    function Steps: TArray<TAtlasRestartStepInfo>;
    /// <inheritdoc/>
    function Text(const ACaptions: TAtlasRestartCaptions; const ADone, AFailed: string): string;
    /// <summary>Dauer als "0,3 s" (Dezimaltrenner aus AFormat).</summary>
    class function SecondsText(AMs: UInt64; const AFormat: TFormatSettings): string; static;
  end;

  /// <summary>Haltepunkte, die nach dem Neustart wieder einzuschalten sind.</summary>
  TAtlasRestartBreakpoints = record
    /// <summary>Schlüssel eines Haltepunkts: Datei (groß) und Zeile.</summary>
    class function KeyOf(const AFileName: string; ALine: Integer): string; static;
    /// <summary>Haltepunkte aus AEnabledAtStart, die in ANowDisabled stehen.</summary>
    class function ToReenable(ARunning: Boolean; const AEnabledAtStart, ANowDisabled: TArray<string>):
      TArray<string>; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Text.PathKeys;

const
  cMsPerSecond = 1000;
  cTenthMs = 100;
  cStepSeparator = ' · ';
  cRunningMark = ' …';

{ TAtlasRestartRun }

constructor TAtlasRestartRun.Create(ARunning, AChanged: Boolean; const AFormat: TFormatSettings);
var
  mStep: TAtlasRestartStep;
  mInfo: TAtlasRestartStepInfo;
begin
  inherited Create;
  FCurrent := -1;
  FFormat := AFormat;
  for mStep := Low(TAtlasRestartStep) to High(TAtlasRestartStep) do
  begin
    if ((mStep = TAtlasRestartStep.Stop) and not ARunning) or ((mStep = TAtlasRestartStep.Build) and not AChanged) then
    begin
      Continue;
    end;
    mInfo := Default(TAtlasRestartStepInfo);
    mInfo.Step := mStep;
    FSteps := FSteps + [mInfo];
  end;
end;

function TAtlasRestartRun.Advance(ANowMs: UInt64; out AStep: TAtlasRestartStep): Boolean;
begin
  AStep := TAtlasRestartStep.Return;
  if FFailed or (FCurrent >= High(FSteps)) then
  begin
    Exit(False);
  end;
  if (FCurrent >= 0) and (FSteps[FCurrent].State = TAtlasRestartState.Running) then
  begin
    Finish(True, ANowMs);
  end;
  Inc(FCurrent);
  FSteps[FCurrent].State := TAtlasRestartState.Running;
  FSteps[FCurrent].StartedMs := ANowMs;
  AStep := FSteps[FCurrent].Step;
  Result := True;
end;

procedure TAtlasRestartRun.Finish(AOk: Boolean; ANowMs: UInt64);
var
  mIndex: Integer;
begin
  if (FCurrent < 0) or (FCurrent > High(FSteps)) or (FSteps[FCurrent].State <> TAtlasRestartState.Running) then
  begin
    Exit;
  end;
  FSteps[FCurrent].FinishedMs := ANowMs;
  if AOk then
  begin
    FSteps[FCurrent].State := TAtlasRestartState.Done;
    Exit;
  end;
  FSteps[FCurrent].State := TAtlasRestartState.Failed;
  FFailed := True;
  for mIndex := FCurrent + 1 to High(FSteps) do
  begin
    FSteps[mIndex].State := TAtlasRestartState.Skipped;
  end;
end;

function TAtlasRestartRun.Current: TAtlasRestartStep;
begin
  Result := TAtlasRestartStep.Return;
  if (FCurrent >= 0) and (FCurrent <= High(FSteps)) then
  begin
    Result := FSteps[FCurrent].Step;
  end;
end;

function TAtlasRestartRun.Running: Boolean;
begin
  Result := not FFailed and not Done;
end;

function TAtlasRestartRun.Done: Boolean;
begin
  Result := (Length(FSteps) > 0) and (FSteps[High(FSteps)].State = TAtlasRestartState.Done);
end;

function TAtlasRestartRun.Failed: Boolean;
begin
  Result := FFailed;
end;

function TAtlasRestartRun.Steps: TArray<TAtlasRestartStepInfo>;
begin
  Result := Copy(FSteps);
end;

function TAtlasRestartRun.Text(const ACaptions: TAtlasRestartCaptions; const ADone, AFailed: string): string;
var
  mInfo: TAtlasRestartStepInfo;
  mParts: TArray<string>;
  mPart: string;
begin
  mParts := nil;
  for mInfo in FSteps do
  begin
    mPart := ACaptions[mInfo.Step];
    case mInfo.State of
      TAtlasRestartState.Running:
        mPart := mPart + cRunningMark;
      TAtlasRestartState.Done:
        mPart := mPart + ' ' + SecondsText(mInfo.DurationMs, FFormat) + ' ' + ADone;
      TAtlasRestartState.Failed:
        mPart := mPart + ' ' + AFailed;
      TAtlasRestartState.Waiting, TAtlasRestartState.Skipped:
        Continue;
    end;
    mParts := mParts + [mPart];
  end;
  Result := string.Join(cStepSeparator, mParts);
end;

class function TAtlasRestartRun.SecondsText(AMs: UInt64; const AFormat: TFormatSettings): string;
begin
  Result := IntToStr(AMs div cMsPerSecond) + AFormat.DecimalSeparator + IntToStr((AMs mod cMsPerSecond) div cTenthMs) +
    ' s';
end;

{ TAtlasRestartBreakpoints }

class function TAtlasRestartBreakpoints.KeyOf(const AFileName: string; ALine: Integer): string;
begin
  Result := TPathKeys.KeyOf(AFileName) + ':' + IntToStr(ALine);
end;

class function TAtlasRestartBreakpoints.ToReenable(ARunning: Boolean; const AEnabledAtStart,
  ANowDisabled: TArray<string>): TArray<string>;
var
  mKey: string;
begin
  Result := nil;
  if not ARunning then
  begin
    Exit;
  end;
  for mKey in ANowDisabled do
  begin
    if IndexText(mKey, AEnabledAtStart) >= 0 then
    begin
      Result := Result + [mKey];
    end;
  end;
end;

end.
