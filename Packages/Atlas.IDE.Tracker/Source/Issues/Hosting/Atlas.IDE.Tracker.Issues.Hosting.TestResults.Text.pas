/// <summary>Texte der Kachel „Testergebnisse“ ohne Fenster: Marke, lokaler Lauf, Build-Server, Fehlschläge und
/// Knöpfe.</summary>
/// <remarks>Aus Hosting.TestResults herausgelöst (#4382), damit die Texte ohne VCL prüfbar sind.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.TestResults.Text;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.Tracker.Issues.Contract.TestResults;

type
{$SCOPEDENUMS ON}
  /// <summary>Knöpfe unter der Liste, von links nach rechts.</summary>
  TAtlasTestResultsButton = (Rerun, Debug, Compare, Browse);
{$SCOPEDENUMS OFF}

  /// <summary>Texte der Kachel; reine Funktionen.</summary>
  TAtlasTrackerTestResultsText = class
  public const
    /// <summary>Zwischen zwei Angaben einer Zeile.</summary>
    cSeparator = ' · ';
  private
    /// <summary>„Jenkins #482 · 2 fehlgeschlagen · vor 40 Min.“ bzw. „Jenkins · nicht erreichbar“.</summary>
    class function CiHead(const ARow: TAtlasTestRow; ANowUtc: TDateTime): TArray<string>; static;
    /// <summary>Ende des Builds (Start plus Dauer), sonst der Abruf.</summary>
    class function FinishedUtc(const ARow: TAtlasTestRow): TDateTime; static;
    /// <summary>„Stand vom …“ bzw. „wird abgefragt …“ hinter der Zeile; '' ohne.</summary>
    class function CiTail(const ARow: TAtlasTestRow): string; static;
    /// <summary>Konfiguration und Plattform des lokalen Laufs der Zeile ARow.</summary>
    class function RunText(const ARow: TAtlasTestRow): string; static;
    /// <summary>Ausgang eines Builds ohne bekannte Testzahlen.</summary>
    class function OutcomeText(AOutcome: TAtlasCiOutcome): string; static;
    /// <summary>Dateiname ohne Pfad aus APath.</summary>
    class function FileNameOnly(const APath: string): string; static;
  public
    /// <summary>Aktuelle Zeit in UTC.</summary>
    class function NowUtc: TDateTime; static;
    /// <summary>Marke des lokalen Laufs: „2 fehlgeschlagen“, „alle 57 ok“, „keine Tests gelaufen“, „noch kein Lauf“.
    /// </summary>
    class function PillText(const ARow: TAtlasTestRow): string; static;
    /// <summary>„412 ok · 3 übersprungen · 18,4 s · 19:41“ bzw. „2,1 s · gestern“.</summary>
    class function LocalText(const ARow: TAtlasTestRow; ANowUtc: TDateTime): string; static;
    /// <summary>„Jenkins #482 · 2 fehlgeschlagen · vor 40 Min. · main“, mit „Stand vom …“ nach einem Fehler.
    /// </summary>
    class function CiText(const ARow: TAtlasTestRow; ANowUtc: TDateTime): string; static;
    /// <summary>„lokal grün, Server rot“ bzw. „lokal rot, Server grün“; '' ohne Abweichung.</summary>
    class function MismatchText(AMismatch: TAtlasTestMismatch): string; static;
    /// <summary>Ergebnis eines Builds: „2 fehlgeschlagen“, „alle 410 ok“, „instabil“ …</summary>
    class function BuildText(const ABuild: TAtlasCiBuild): string; static;
    /// <summary>Grund ohne Build: „nicht erreichbar“, „Anmeldung abgelehnt“ …</summary>
    class function ErrorText(AError: TAtlasCiFetchError): string; static;
    /// <summary>„18,4 s“, „2:05 min“.</summary>
    class function DurationText(AMs: Int64): string; static;
    /// <summary>Uhrzeit heute, „gestern“, sonst Datum.</summary>
    class function WhenText(AUtc, ANowUtc: TDateTime): string; static;
    /// <summary>„vor 40 Min.“, „vor 3 Std.“, „gestern“, „vor 4 Tagen“; „gerade eben“ unter einer Minute.</summary>
    class function AgoText(AUtc, ANowUtc: TDateTime): string; static;
    /// <summary>Zweite Zeile eines Fehlschlags: „Meldung · Datei.pas:214“.</summary>
    class function FailureDetail(const AItem: TAtlasTestFailureItem): string; static;
    /// <summary>Hinweis über einem Fehlschlag.</summary>
    class function FailureHint(const AItem: TAtlasTestFailureItem): string; static;
    /// <summary>Text ohne Projekte.</summary>
    class function EmptyText: string; static;
    /// <summary>Text zu ACount weiteren Fehlschlägen.</summary>
    class function MoreText(ACount: Integer): string; static;
    /// <summary>„Langsamste Tests“ (#1772).</summary>
    class function SlowestTitle: string; static;
    /// <summary>Dauer eines der langsamsten Tests: „180 ms“, „2,4 s“.</summary>
    class function SlowDuration(const ASlow: TAtlasProjectSlowTest): string; static;
    /// <summary>Eintrag für „Test öffnen“ (lokal, mit Fundstelle, sofern bekannt).</summary>
    class function SlowItem(const ASlow: TAtlasProjectSlowTest): TAtlasTestFailureItem; static;
    /// <summary>Kennzeichen für Ergebnisse vom Server.</summary>
    class function ServerTag: string; static;
    /// <summary>Beschriftung des Schalters AButton.</summary>
    class function ButtonText(AButton: TAtlasTestResultsButton): string; static;
    /// <summary>Hinweis zur Zeile ARow.</summary>
    class function RowHint(const ARow: TAtlasTestRow): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.DateUtils,
  Atlas.Text.TestResults,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Hosting.Texts;

const
  cMsPerMinute = 60000;
  cMinutesPerHour = 60;
  cDateTimeFormat = 'ddddd t';
  cMinutesFormat = '%d:%.2d min';

{ TAtlasTrackerTestResultsText }

class function TAtlasTrackerTestResultsText.CiHead(const ARow: TAtlasTestRow; ANowUtc: TDateTime): TArray<string>;
var
  mHead: string;
  mFinished: TDateTime;
begin
  mHead := ARow.ProviderCaption;
  if ARow.Ci.HasBuild then
  begin
    mHead := mHead + ' #' + IntToStr(ARow.Ci.Build.Number);
    // GitHub zählt je Workflow: Ohne den Namen sagt die Nummer nicht, welcher Lauf gemeint ist.
    if ARow.Ci.Build.Workflow <> '' then
    begin
      mHead := mHead + ' (' + ARow.Ci.Build.Workflow + ')';
    end;
    Result := [mHead, BuildText(ARow.Ci.Build)];
    mFinished := FinishedUtc(ARow);
    if mFinished > 0 then
    begin
      Result := Result + [AgoText(mFinished, ANowUtc)];
    end;
  end
  else if ARow.CiQuerying then
  begin
    Result := [mHead, TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsCiQuerying)];
  end
  else
  begin
    Result := [mHead, ErrorText(ARow.Ci.Error)];
  end;
end;

class function TAtlasTrackerTestResultsText.FinishedUtc(const ARow: TAtlasTestRow): TDateTime;
begin
  Result := ARow.Ci.Build.StartedUtc;
  if (Result > 0) and (ARow.Ci.Build.DurationMs > 0) then
  begin
    Result := Result + ARow.Ci.Build.DurationMs / MSecsPerDay;
  end;
  if Result <= 0 then
  begin
    Result := ARow.Ci.At;
  end;
end;

class function TAtlasTrackerTestResultsText.CiTail(const ARow: TAtlasTestRow): string;
begin
  Result := '';
  if ARow.CiStale and (ARow.Ci.At > 0) then
  begin
    Result := TAtlasTestResultsStrings.Fmt(TAtlasTestResultsTextId.WelcomeTestsStale,
      [FormatDateTime(cDateTimeFormat, TTimeZone.Local.ToLocalTime(ARow.Ci.At), FormatSettings)]);
  end
  else if ARow.CiQuerying and ARow.Ci.HasBuild then
  begin
    Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsCiQuerying);
  end;
end;

class function TAtlasTrackerTestResultsText.RunText(const ARow: TAtlasTestRow): string;
var
  mRun: string;
begin
  mRun := string.Join(' ', [ARow.Local.Configuration, ARow.Local.Platform]).Trim;
  if mRun <> '' then
  begin
    mRun := '(' + mRun + ')';
  end;
  Result := Trim(TAtlasTestResultsStrings.Fmt(TAtlasTestResultsTextId.WelcomeTestsHintLocal, [ARow.Local.Passed,
    ARow.Local.Failed + ARow.Local.Errors, ARow.Local.Skipped, mRun]));
end;

class function TAtlasTrackerTestResultsText.FileNameOnly(const APath: string): string;
var
  mIndex: Integer;
begin
  Result := APath;
  for mIndex := Length(Result) downto 1 do
  begin
    if CharInSet(Result[mIndex], ['\', '/']) then
    begin
      Exit(Copy(Result, mIndex + 1, MaxInt));
    end;
  end;
end;

class function TAtlasTrackerTestResultsText.NowUtc: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(Now);
end;

class function TAtlasTrackerTestResultsText.PillText(const ARow: TAtlasTestRow): string;
begin
  case ARow.LocalLevel of
    TAtlasTestLevel.Failed:
      begin
        Result := TAtlasTestResultsStrings.Fmt(TAtlasTestResultsTextId.WelcomeTestsFailed,
          [Max(ARow.Local.Failed + ARow.Local.Errors, Integer(Length(ARow.Local.Failures)))]);
      end;
    TAtlasTestLevel.Passed:
      begin
        Result := TAtlasTestResultsStrings.Fmt(TAtlasTestResultsTextId.WelcomeTestsAllPassed, [ARow.Local.Passed]);
      end;
    TAtlasTestLevel.Warning:
      begin
        Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsNonePassed);
      end;
  else
    Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsNoLocalRun);
  end;
end;

class function TAtlasTrackerTestResultsText.LocalText(const ARow: TAtlasTestRow; ANowUtc: TDateTime): string;
var
  mParts: TArray<string>;
begin
  Result := '';
  if not ARow.Local.Known then
  begin
    Exit;
  end;
  mParts := nil;
  // Die Marke nennt bei „alle ok“ schon die Zahl.
  if ARow.LocalLevel <> TAtlasTestLevel.Passed then
  begin
    mParts := mParts + [TAtlasTestResultsStrings.Fmt(TAtlasTestResultsTextId.WelcomeTestsPassed, [ARow.Local.Passed])];
  end;
  if ARow.Local.Skipped > 0 then
  begin
    mParts := mParts + [TAtlasTestResultsStrings.Fmt(TAtlasTestResultsTextId.WelcomeTestsSkipped,
      [ARow.Local.Skipped])];
  end;
  if ARow.Local.DurationMs > 0 then
  begin
    mParts := mParts + [DurationText(ARow.Local.DurationMs)];
  end;
  if ARow.Local.At > 0 then
  begin
    mParts := mParts + [WhenText(ARow.Local.At, ANowUtc)];
  end;
  Result := string.Join(cSeparator, mParts);
end;

class function TAtlasTrackerTestResultsText.CiText(const ARow: TAtlasTestRow; ANowUtc: TDateTime): string;
var
  mParts: TArray<string>;
  mTail: string;
begin
  Result := '';
  if not ARow.HasCi then
  begin
    Exit;
  end;
  mParts := CiHead(ARow, ANowUtc);
  // Branch des Multibranch-Jobs, sonst der Job.
  if ARow.Job.JobBranch <> '' then
  begin
    mParts := mParts + [ARow.Job.JobBranch];
  end
  else
  begin
    mParts := mParts + [ARow.Job.Job];
  end;
  mTail := CiTail(ARow);
  if mTail <> '' then
  begin
    mParts := mParts + [mTail];
  end;
  Result := string.Join(cSeparator, mParts);
end;

class function TAtlasTrackerTestResultsText.MismatchText(AMismatch: TAtlasTestMismatch): string;
begin
  case AMismatch of
    TAtlasTestMismatch.LocalGreenServerRed:
      begin
        Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsLocalGreenServerRed);
      end;
    TAtlasTestMismatch.LocalRedServerGreen:
      begin
        Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsLocalRedServerGreen);
      end;
  else
    Result := '';
  end;
end;

class function TAtlasTrackerTestResultsText.BuildText(const ABuild: TAtlasCiBuild): string;
begin
  if ABuild.TestsKnown and ((ABuild.Failed > 0) or (Length(ABuild.Failures) > 0)) then
  begin
    Exit(TAtlasTestResultsStrings.Fmt(TAtlasTestResultsTextId.WelcomeTestsFailed,
      [Max(ABuild.Failed, Integer(Length(ABuild.Failures)))]));
  end;
  if (ABuild.Outcome = TAtlasCiOutcome.Success) and ABuild.TestsKnown and (ABuild.Passed > 0) then
  begin
    Exit(TAtlasTestResultsStrings.Fmt(TAtlasTestResultsTextId.WelcomeTestsAllPassed, [ABuild.Passed]));
  end;
  Result := OutcomeText(ABuild.Outcome);
end;

class function TAtlasTrackerTestResultsText.OutcomeText(AOutcome: TAtlasCiOutcome): string;
begin
  case AOutcome of
    TAtlasCiOutcome.Success:
      begin
        Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsBuildSuccess);
      end;
    TAtlasCiOutcome.Failure:
      begin
        Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsBuildFailure);
      end;
    TAtlasCiOutcome.Unstable:
      begin
        Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsBuildUnstable);
      end;
    TAtlasCiOutcome.Aborted:
      begin
        Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsBuildAborted);
      end;
    TAtlasCiOutcome.NotBuilt:
      begin
        Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsBuildNotBuilt);
      end;
  else
    Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsBuildUnknown);
  end;
end;

class function TAtlasTrackerTestResultsText.ErrorText(AError: TAtlasCiFetchError): string;
begin
  case AError of
    TAtlasCiFetchError.Unauthorized, TAtlasCiFetchError.NoCredentials:
      begin
        Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsCiUnauthorized);
      end;
    TAtlasCiFetchError.NotFound:
      begin
        Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsCiNotFound);
      end;
    TAtlasCiFetchError.NoBuild:
      begin
        Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsCiNoBuild);
      end;
    TAtlasCiFetchError.RateLimited:
      begin
        Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsCiRateLimited);
      end;
    TAtlasCiFetchError.Timeout:
      begin
        Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsCiTimeout);
      end;
    TAtlasCiFetchError.Server, TAtlasCiFetchError.Invalid:
      begin
        Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsCiServerError);
      end;
    TAtlasCiFetchError.UnknownProvider:
      begin
        Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsCiUnknownProvider);
      end;
    TAtlasCiFetchError.None:
      begin
        Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsCiNotQueried);
      end;
  else
    Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsCiUnreachable);
  end;
end;

class function TAtlasTrackerTestResultsText.DurationText(AMs: Int64): string;
var
  mSeconds: Int64;
begin
  if AMs < cMsPerMinute then
  begin
    Result := FormatFloat('0.0', AMs / MSecsPerSec, FormatSettings) + ' s';
  end
  else
  begin
    mSeconds := AMs div MSecsPerSec;
    Result := Format(cMinutesFormat, [mSeconds div SecsPerMin, mSeconds mod SecsPerMin]);
  end;
end;

class function TAtlasTrackerTestResultsText.WhenText(AUtc, ANowUtc: TDateTime): string;
var
  mAtLocal, mNowLocal: TDateTime;
begin
  Result := '';
  if AUtc <= 0 then
  begin
    Exit;
  end;
  mAtLocal := TTimeZone.Local.ToLocalTime(AUtc);
  mNowLocal := TTimeZone.Local.ToLocalTime(ANowUtc);
  if Trunc(mAtLocal) = Trunc(mNowLocal) then
  begin
    Result := FormatDateTime('t', mAtLocal);
  end
  else if Trunc(mAtLocal) = Trunc(mNowLocal) - 1 then
  begin
    Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsYesterday);
  end
  else
  begin
    Result := FormatDateTime('ddddd', mAtLocal);
  end;
end;

class function TAtlasTrackerTestResultsText.AgoText(AUtc, ANowUtc: TDateTime): string;
var
  mMinutes, mDays: Int64;
begin
  Result := '';
  if AUtc <= 0 then
  begin
    Exit;
  end;
  mMinutes := Max(Int64(0), Trunc((ANowUtc - AUtc) * MinsPerDay));
  mDays := Trunc(TTimeZone.Local.ToLocalTime(ANowUtc)) - Trunc(TTimeZone.Local.ToLocalTime(AUtc));
  if mMinutes < 1 then
  begin
    Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsJustNow);
  end
  else if mMinutes < cMinutesPerHour then
  begin
    Result := TAtlasTestResultsStrings.Fmt(TAtlasTestResultsTextId.WelcomeTestsMinutesAgo, [mMinutes]);
  end
  else if mDays <= 0 then
  begin
    Result := TAtlasTestResultsStrings.Fmt(TAtlasTestResultsTextId.WelcomeTestsHoursAgo,
      [mMinutes div cMinutesPerHour]);
  end
  else if mDays = 1 then
  begin
    Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsYesterday);
  end
  else
  begin
    Result := TAtlasTestResultsStrings.Fmt(TAtlasTestResultsTextId.WelcomeTestsDaysAgo, [mDays]);
  end;
end;

class function TAtlasTrackerTestResultsText.FailureDetail(const AItem: TAtlasTestFailureItem): string;
var
  mPlace: string;
begin
  mPlace := '';
  if AItem.FileName <> '' then
  begin
    mPlace := FileNameOnly(AItem.FileName);
    if AItem.Line > 0 then
    begin
      mPlace := mPlace + ':' + IntToStr(AItem.Line);
    end;
  end;
  Result := AItem.Message;
  if (Result <> '') and (mPlace <> '') then
  begin
    Result := Result + cSeparator + mPlace;
  end
  else if mPlace <> '' then
  begin
    Result := mPlace;
  end;
end;

class function TAtlasTrackerTestResultsText.FailureHint(const AItem: TAtlasTestFailureItem): string;
begin
  Result := AItem.Test + sLineBreak + AItem.Message + sLineBreak +
    TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsHintFailure);
end;

class function TAtlasTrackerTestResultsText.EmptyText: string;
begin
  Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsEmpty);
end;

class function TAtlasTrackerTestResultsText.MoreText(ACount: Integer): string;
begin
  Result := TAtlasTestResultsStrings.Fmt(TAtlasTestResultsTextId.WelcomeTestsMore, [ACount]);
end;

class function TAtlasTrackerTestResultsText.SlowestTitle: string;
begin
  Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsSlowest);
end;

class function TAtlasTrackerTestResultsText.SlowDuration(const ASlow: TAtlasProjectSlowTest): string;
begin
  Result := TTestResults.DurationText(ASlow.DurationMs, FormatSettings.DecimalSeparator);
end;

class function TAtlasTrackerTestResultsText.SlowItem(const ASlow: TAtlasProjectSlowTest): TAtlasTestFailureItem;
begin
  Result := Default(TAtlasTestFailureItem);
  Result.Test := ASlow.Test;
  Result.FileName := ASlow.FileName;
  Result.Line := ASlow.Line;
  Result.Local := True;
end;

class function TAtlasTrackerTestResultsText.ServerTag: string;
begin
  Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsServerTag);
end;

class function TAtlasTrackerTestResultsText.ButtonText(AButton: TAtlasTestResultsButton): string;
begin
  case AButton of
    TAtlasTestResultsButton.Rerun:
      begin
        Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsRerun);
      end;
    TAtlasTestResultsButton.Debug:
      begin
        Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsDebug);
      end;
    TAtlasTestResultsButton.Compare:
      begin
        Result := TAtlasStrings.Text(TAtlasTextId.TestsCompareValues);
      end;
  else
    Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsBrowse);
  end;
end;

class function TAtlasTrackerTestResultsText.RowHint(const ARow: TAtlasTestRow): string;
var
  mLines: TArray<string>;
begin
  mLines := [ARow.TestProject];
  if ARow.TestProject = '' then
  begin
    mLines := [ARow.Project];
  end;
  if ARow.Local.Known then
  begin
    mLines := mLines + [RunText(ARow)];
  end;
  if ARow.HasCi then
  begin
    mLines := mLines + [TAtlasTestResultsStrings.Fmt(TAtlasTestResultsTextId.WelcomeTestsHintJob,
      [ARow.ProviderCaption, ARow.Job.Job])];
    if ARow.Ci.Error <> TAtlasCiFetchError.None then
    begin
      mLines := mLines + [ErrorText(ARow.Ci.Error)];
    end;
    if ARow.Ci.Attempt > 0 then
    begin
      mLines := mLines + [TAtlasTestResultsStrings.Fmt(TAtlasTestResultsTextId.WelcomeTestsHintAttempt,
        [FormatDateTime(cDateTimeFormat, TTimeZone.Local.ToLocalTime(ARow.Ci.Attempt), FormatSettings)])];
    end;
  end;
  mLines := mLines + [TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsHintClick)];
  Result := string.Join(sLineBreak, mLines);
end;

end.
