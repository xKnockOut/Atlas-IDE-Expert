/// <summary>Texte des Fensters „Atlas-Selbsttest“ aus den Daten der Szenarien: Einzelheiten, Zusammenfassung und
/// Laufzeile.</summary>
/// <remarks>
/// Texte des Fensters „Atlas-Selbsttest“ (#3638) aus den Daten der Szenarien, ohne VCL: die Einzelheiten zum gewählten
/// Szenario (Datei und Zeile, Stand, Schritt, Erwartetes und Erhaltenes, Auszug aus atlas.log), die Zusammenfassung der
/// Statuszeile und die Zeile während des Laufs. Sprache der Oberfläche über Atlas.IDE.SelfTest.Scenarios.Hosting.Texts;
/// Erwartetes und Erhaltenes kommen als fertige Texte aus dem Ablauf.</remarks>
unit Atlas.IDE.SelfTest.Scenarios.Hosting.Details;

interface

uses
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Tree;

type
  TAtlasSelfTestDetails = class
  public
    /// <summary>Einzelheiten zu AScenario mit AResult: eine Zeile je Eintrag. Ohne Lauf (Outcome NotRun) nur Kopf
    /// und „noch nicht gelaufen“.</summary>
    class function Lines(const AScenario: TAtlasScenario; const AResult: TAtlasScenarioResult): TArray<string>;
      static;
    /// <summary>Dauer als „312 ms“, „38 s“ oder „2 min 5 s“.</summary>
    class function Duration(AMs: Int64): string; static;
    /// <summary>Ergebnisse als „6 passed · 1 failed · 1 manual · 38 s · today 15:42 · Atlas 2.4.0“. Ohne Ergebnisse
    /// (alles NotRun): „Nothing run yet“. ALastRun ist der Beginn des Laufs (0 = unbekannt), ANow die Uhrzeit jetzt
    /// (für „heute“), AVersion die Atlas-Version ('' = weglassen).</summary>
    class function Status(const ASummary: TAtlasSelfTestSummary; ALastRun, ANow: TDateTime;
      const AVersion: string): string; static;
    /// <summary>Zeile während des Laufs: „Running 4 of 8 · RT4.1 Hover over TWarenkorb“.</summary>
    class function RunningStatus(ADone, ATotal: Integer; const AScenario: TAtlasScenario): string; static;
    /// <summary>Text eines Fehlschlags (Art, bei zu langsam mit den Zeiten).</summary>
    class function FailureText(const AFailure: TAtlasScenarioFailure): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Texts;

const
  cSeparator = ' · ';
  cTimeFormat = 'hh":"nn';
  cDateFormat = 'yyyy"-"mm"-"dd';
  cMsPerSecond = 1000;
  cHalfSecondMs = 500;
  cSecondsPerMinute = 60;

type
  TTexts = TAtlasSelfTestHostingTexts;
  TId = TAtlasSelfTestHostingTextId;

procedure AddLine(var ALines: TArray<string>; const AText: string);
begin
  SetLength(ALines, Length(ALines) + 1);
  ALines[High(ALines)] := AText;
end;

/// <summary>Kopf: Datei mit Zeile der Szenariodatei.</summary>
procedure AddHead(var ALines: TArray<string>; const AScenario: TAtlasScenario);
begin
  AddLine(ALines, TTexts.Fmt(TId.ScenarioEntry, [AScenario.Id, AScenario.Title]));
  if AScenario.SourceFile = '' then
  begin
    Exit;
  end;
  if AScenario.SourceLine > 0 then
  begin
    AddLine(ALines, TTexts.Fmt(TId.DetailFile, [AScenario.SourceFile, AScenario.SourceLine]));
  end
  else
  begin
    AddLine(ALines, TTexts.Fmt(TId.DetailFileOnly, [AScenario.SourceFile]));
  end;
end;

/// <summary>Stand eines Szenarios, das ohne Fehlschlag steht (nicht gelaufen, läuft, bestanden, Handschritt,
/// ungültig).</summary>
procedure AddState(var ALines: TArray<string>; const AScenario: TAtlasScenario; const AResult: TAtlasScenarioResult);
begin
  case AResult.Outcome of
    TAtlasScenarioOutcome.Running:
      begin
        if AResult.StepNumber > 0 then
        begin
          AddLine(ALines, TTexts.Fmt(TId.DetailRunningStep, [AResult.StepNumber, AResult.StepCount,
            AResult.StepText]));
        end
        else
        begin
          AddLine(ALines, TTexts.Text(TId.DetailRunning));
        end;
      end;
    TAtlasScenarioOutcome.Passed:
      AddLine(ALines, TTexts.Fmt(TId.DetailPassed, [AResult.DurationMs]));
    TAtlasScenarioOutcome.Manual:
      begin
        if AScenario.ManualText <> '' then
        begin
          AddLine(ALines, TTexts.Fmt(TId.DetailManual, [AScenario.ManualText]));
        end
        else
        begin
          AddLine(ALines, TTexts.Text(TId.DetailManualEmpty));
        end;
      end;
    TAtlasScenarioOutcome.Invalid:
      AddLine(ALines, TTexts.Fmt(TId.DetailInvalid, [AResult.Failure.Message]));
  else
    AddLine(ALines, TTexts.Text(TId.DetailNotRun));
  end;
end;

/// <summary>Einzelheiten eines Fehlschlags: Art, Meldung, Schritt, Prüfpunkt, Erwartetes, Erhaltenes, Auszug.</summary>
procedure AddFailure(var ALines: TArray<string>; const AResult: TAtlasScenarioResult);
var
  mLine: string;
begin
  AddLine(ALines, TAtlasSelfTestDetails.FailureText(AResult.Failure));
  if AResult.Failure.Message <> '' then
  begin
    AddLine(ALines, AResult.Failure.Message);
  end;
  if AResult.StepNumber > 0 then
  begin
    AddLine(ALines, TTexts.Fmt(TId.DetailStep, [AResult.StepNumber, AResult.StepCount, AResult.StepText]));
  end;
  if AResult.Failure.Probe <> '' then
  begin
    AddLine(ALines, TTexts.Fmt(TId.DetailProbe, [AResult.Failure.Probe]));
    AddLine(ALines, TTexts.Fmt(TId.DetailExpected, [AResult.Failure.ExpectedText]));
    AddLine(ALines, TTexts.Fmt(TId.DetailActual, [AResult.Failure.ActualText]));
  end;
  if Length(AResult.LogExcerpt) > 0 then
  begin
    AddLine(ALines, TTexts.Text(TId.DetailLog));
    for mLine in AResult.LogExcerpt do
    begin
      AddLine(ALines, mLine);
    end;
  end;
end;

{ TAtlasSelfTestDetails }

class function TAtlasSelfTestDetails.Lines(const AScenario: TAtlasScenario; const AResult: TAtlasScenarioResult):
  TArray<string>;
begin
  Result := nil;
  AddHead(Result, AScenario);
  if AResult.Outcome = TAtlasScenarioOutcome.Failed then
  begin
    AddFailure(Result, AResult);
  end
  else
  begin
    AddState(Result, AScenario, AResult);
  end;
end;

class function TAtlasSelfTestDetails.FailureText(const AFailure: TAtlasScenarioFailure): string;
begin
  case AFailure.Kind of
    TAtlasScenarioFailureKind.Mismatch: Result := TTexts.Text(TId.FailMismatch);
    TAtlasScenarioFailureKind.NotReady: Result := TTexts.Text(TId.FailNotReady);
    TAtlasScenarioFailureKind.TooSlow: Result := TTexts.Fmt(TId.FailTooSlow, [AFailure.ElapsedMs, AFailure.MaxMs]);
    TAtlasScenarioFailureKind.LogException: Result := TTexts.Text(TId.FailLogException);
    TAtlasScenarioFailureKind.StepFailed: Result := TTexts.Text(TId.FailStepFailed);
    TAtlasScenarioFailureKind.Aborted: Result := TTexts.Text(TId.FailAborted);
  else
    Result := TTexts.Text(TId.FailFallback);
  end;
end;

class function TAtlasSelfTestDetails.Duration(AMs: Int64): string;
var
  mSeconds: Int64;
begin
  if AMs < cMsPerSecond then
  begin
    Result := TTexts.Fmt(TId.DurationMs, [Integer(AMs)]);
    Exit;
  end;
  mSeconds := (AMs + cHalfSecondMs) div cMsPerSecond;
  if mSeconds < cSecondsPerMinute then
  begin
    Result := TTexts.Fmt(TId.DurationSeconds, [Integer(mSeconds)]);
  end
  else
  begin
    Result := TTexts.Fmt(TId.DurationMinutes,
      [Integer(mSeconds div cSecondsPerMinute), Integer(mSeconds mod cSecondsPerMinute)]);
  end;
end;

/// <summary>Zählungen der Zusammenfassung als Teile; nur, was nicht 0 ist, außer „bestanden“ und „fehlgeschlagen“
/// bei einem Lauf.</summary>
function CountParts(const ASummary: TAtlasSelfTestSummary): TArray<string>;
begin
  Result := nil;
  AddLine(Result, TTexts.Fmt(TId.SummaryPassed, [ASummary.Passed]));
  AddLine(Result, TTexts.Fmt(TId.SummaryFailed, [ASummary.Failed]));
  if ASummary.Invalid > 0 then
  begin
    AddLine(Result, TTexts.Fmt(TId.SummaryInvalid, [ASummary.Invalid]));
  end;
  AddLine(Result, TTexts.Fmt(TId.SummaryManual, [ASummary.Manual]));
  if ASummary.NotRun > 0 then
  begin
    AddLine(Result, TTexts.Fmt(TId.SummaryNotRun, [ASummary.NotRun]));
  end;
end;

/// <summary>„heute 15:42“ oder „2026-12-08 15:42“.</summary>
function WhenText(ALastRun, ANow: TDateTime): string;
begin
  if Trunc(ALastRun) = Trunc(ANow) then
  begin
    Result := TTexts.Text(TId.Today);
  end
  else
  begin
    Result := FormatDateTime(cDateFormat, ALastRun, TFormatSettings.Invariant);
  end;
  Result := Result + ' ' + FormatDateTime(cTimeFormat, ALastRun, TFormatSettings.Invariant);
end;

class function TAtlasSelfTestDetails.Status(const ASummary: TAtlasSelfTestSummary; ALastRun, ANow: TDateTime;
  const AVersion: string): string;
var
  mParts: TArray<string>;
begin
  if ASummary.NotRun + ASummary.Running >= ASummary.Total then
  begin
    Result := TTexts.Text(TId.SummaryNothing);
    Exit;
  end;
  mParts := CountParts(ASummary);
  AddLine(mParts, Duration(ASummary.TotalMs));
  if ALastRun > 0 then
  begin
    AddLine(mParts, WhenText(ALastRun, ANow));
  end;
  if AVersion <> '' then
  begin
    AddLine(mParts, TTexts.Fmt(TId.AtlasVersion, [AVersion]));
  end;
  Result := string.Join(cSeparator, mParts);
end;

class function TAtlasSelfTestDetails.RunningStatus(ADone, ATotal: Integer; const AScenario: TAtlasScenario): string;
begin
  Result := TTexts.Fmt(TId.StatusRunning, [ADone, ATotal, TTexts.Fmt(TId.ScenarioEntry, [AScenario.Id,
    AScenario.Title])]);
end;

end.
