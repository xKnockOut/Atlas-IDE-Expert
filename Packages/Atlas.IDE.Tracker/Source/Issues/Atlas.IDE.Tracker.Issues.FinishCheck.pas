/// <summary>Abschlussprüfung beim Beenden eines Issues ohne VCL: Checkliste, betroffene Tests und neue
/// Befunde.</summary>
/// <remarks>
/// Abschlussprüfung beim Beenden eines Issues (#2053, Teil 1), ohne VCL und Open Tools API.
/// - OpenItems: offene Checklistenpunkte der Beschreibung im Wortlaut (#1273), Fortsetzungszeilen als Leerzeichen.
/// - Evaluate bewertet drei Abschnitte: Checkliste, betroffene Tests (Ergebnis des letzten Testlaufs, gesammelt
///   vom Aufrufer, z. B. mit der Logik von get_affected_tests) und Atlas-Befunde in geänderten Zeilen (gegen den
///   Abzweigpunkt, gesammelt vom Aufrufer). Ein Abschnitt ist grün, eine Warnung, „nicht geprüft“ (Zeitlimit
///   überschritten) oder abgeschaltet (Einstellung). Gesamturteil: grün nur ohne Warnung und ohne „nicht geprüft“;
///   mit abgeschalteter Prüfung Disabled (Beenden wie bisher).
/// - TAtlasFinishResult.Text: Titel und Zeilen des Dialogs, bei „alles grün“ eine einzige Zeile.
/// Sammeln im Hintergrund, Dialog und Einstellungen liegen beim Aufrufer.</remarks>
unit Atlas.IDE.Tracker.Issues.FinishCheck;

interface

uses
  Atlas.Plugin.Localization.Language;

type
{$SCOPEDENUMS ON}
  /// <summary>Bewertung eines Abschnitts.</summary>
  TAtlasFinishState = (Ok, Warning, NotChecked, Off);
  /// <summary>Gesamturteil: Prüfung aus, alles grün („Beenden“) oder Warnungen („Trotzdem beenden“).</summary>
  TAtlasFinishVerdict = (Disabled, Passed, Warnings);
  TAtlasFinishText = (Caption, ChecklistTitle, ChecklistNone, ChecklistDone, ChecklistOpen, TestsTitle, TestsNone,
    TestsCount, FindingsTitle, FindingsNone, FindingsCount, NotChecked, SwitchedOff, AllGreen);
{$SCOPEDENUMS OFF}

  /// <summary>Einstellungen der Prüfung (issues.finishCheck*).</summary>
  TAtlasFinishOptions = record
  public const
    cMinTimeout = 5;
    cMaxTimeout = 120;
    cDefaultTimeout = 20;
  public
    Enabled: Boolean;
    Tests: Boolean;
    Findings: Boolean;
    TimeoutSeconds: Integer;
    /// <summary>Alles an, Zeitlimit 20 Sekunden.</summary>
    class function Defaults: TAtlasFinishOptions; static;
    /// <summary>TimeoutSeconds, begrenzt auf cMinTimeout..cMaxTimeout.</summary>
    function Timeout: Integer;
  end;

  /// <summary>Letztes Ergebnis der betroffenen Tests; Checked = False, wenn es nicht rechtzeitig vorlag.</summary>
  TAtlasFinishTests = record
    Checked: Boolean;
    Passed: Integer;
    Failed: Integer;
    NotRun: Integer;
    /// <summary>Namen der betroffenen Testunits.</summary>
    Units: TArray<string>;
    /// <summary>Geprüfte Tests: bestanden, fehlgeschlagen, nicht gelaufen und die betroffenen Units.</summary>
    class function Create(APassed, AFailed, ANotRun: Integer; const AUnits: TArray<string>): TAtlasFinishTests;
      static;
    /// <summary>Tests nicht geprüft.</summary>
    class function Unchecked: TAtlasFinishTests; static;
  end;

  /// <summary>Ein neuer Atlas-Befund in einer geänderten Zeile.</summary>
  TAtlasFinishFinding = record
    RuleId: string;
    /// <summary>Methode oder Typ; '' ohne.</summary>
    Member: string;
    FileName: string;
    Line: Integer;
    /// <summary>Befund der Regel ARuleId in AMember, Datei AFileName, Zeile ALine.</summary>
    class function Create(const ARuleId, AMember, AFileName: string; ALine: Integer): TAtlasFinishFinding; static;
  end;

  /// <summary>Befunde in geänderten Zeilen; Checked = False, wenn sie nicht rechtzeitig vorlagen.</summary>
  TAtlasFinishFindings = record
    Checked: Boolean;
    Items: TArray<TAtlasFinishFinding>;
    /// <summary>Geprüfte Befunde AItems.</summary>
    class function Create(const AItems: TArray<TAtlasFinishFinding>): TAtlasFinishFindings; static;
    /// <summary>Befunde nicht geprüft.</summary>
    class function Unchecked: TAtlasFinishFindings; static;
  end;

  /// <summary>Was die Prüfung bewertet: Kennung, Beschreibung, Tests und Befunde.</summary>
  TAtlasFinishInput = record
    Key: string;
    Description: string;
    Tests: TAtlasFinishTests;
    Findings: TAtlasFinishFindings;
    /// <summary>Eingabe der Prüfung für das Issue AKey mit Beschreibung, Tests und Befunden.</summary>
    class function Create(const AKey, ADescription: string; const ATests: TAtlasFinishTests;
      const AFindings: TAtlasFinishFindings): TAtlasFinishInput; static;
  end;

  /// <summary>Ein Abschnitt des Dialogs.</summary>
  TAtlasFinishSection = record
    State: TAtlasFinishState;
    /// <summary>Überschrift, z. B. „Checkliste 3/5“.</summary>
    Title: string;
    /// <summary>Inhalt, z. B. „2 offen: Handtest · Delphi-Build 0/0/0“.</summary>
    Detail: string;
    /// <summary>Weder Warnung noch „nicht geprüft“.</summary>
    function Green: Boolean;
  end;

  /// <summary>Ergebnis der Prüfung.</summary>
  TAtlasFinishResult = record
    Verdict: TAtlasFinishVerdict;
    /// <summary>Titel des Dialogs, z. B. „#1926 beenden“.</summary>
    Caption: string;
    Checklist: TAtlasFinishSection;
    Tests: TAtlasFinishSection;
    Findings: TAtlasFinishSection;
    /// <summary>Titel und Abschnitte zeilenweise (CRLF); bei Passed eine Zeile; '' bei Disabled.</summary>
    function Text: string;
  end;

  TAtlasFinishCheck = class
  private
    /// <summary>Abschnitt Checkliste aus den offenen Punkten der Beschreibung.</summary>
    class function ChecklistSection(const ADescription: string): TAtlasFinishSection; static;
    /// <summary>Abschnitt betroffene Tests; übersprungen, wenn aus oder nicht geprüft.</summary>
    class function TestsSection(const ATests: TAtlasFinishTests; AEnabled: Boolean): TAtlasFinishSection; static;
    /// <summary>Abschnitt neue Befunde; übersprungen, wenn aus oder nicht geprüft.</summary>
    class function FindingsSection(const AFindings: TAtlasFinishFindings; AEnabled: Boolean): TAtlasFinishSection;
      static;
  public
    /// <summary>Wortlaut der offenen Punkte der Checkliste in AText, in ihrer Reihenfolge.</summary>
    class function OpenItems(const ADescription: string): TArray<string>; static;
    /// <summary>Abschnitte und Gesamturteil für AInput.</summary>
    class function Evaluate(const AInput: TAtlasFinishInput; const AOptions: TAtlasFinishOptions): TAtlasFinishResult;
      static;
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasFinishText): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Atlas.Text.Lines,
  Atlas.IDE.Tracker.Issues.Checklist,
  Atlas.IDE.Tracker.Issues.Contract.Checklist;

const
  cTexts: array[TAtlasLanguage, TAtlasFinishText] of string = (
    ('%s beenden', 'Checkliste', 'keine Punkte', 'alle erledigt', '%d offen: %s', 'Betroffene Tests',
     'keine betroffenen Tests', '%d von %d grün', 'Atlas-Befunde in geänderten Zeilen', 'keine neuen', '%d neu',
     'nicht geprüft', 'abgeschaltet', 'Alles grün: Checkliste erledigt, Tests grün, keine neuen Befunde.'),
    ('Finish %s', 'Checklist', 'no items', 'all done', '%d open: %s', 'Affected tests', 'no affected tests',
     '%d of %d passed', 'Atlas findings in changed lines', 'none new', '%d new', 'not checked', 'switched off',
     'All green: checklist done, tests passed, no new findings.'));
  cSeparator = ' · ';
  cBreak = #13#10;

function Section(AState: TAtlasFinishState; const ATitle, ADetail: string): TAtlasFinishSection;
begin
  Result.State := AState;
  Result.Title := ATitle;
  Result.Detail := ADetail;
end;

/// <summary>Abschnitt „abgeschaltet“ bzw. „nicht geprüft“; False (ASection mit ATitle), wenn der Abschnitt bewertet
/// werden kann.</summary>
function Skipped(AEnabled, AChecked: Boolean; const ATitle: string; out ASection: TAtlasFinishSection): Boolean;
begin
  Result := True;
  ASection := Section(TAtlasFinishState.Ok, ATitle, '');
  if not AEnabled then
  begin
    ASection := Section(TAtlasFinishState.Off, ATitle, TAtlasFinishCheck.Text(TAtlasFinishText.SwitchedOff));
  end
  else if not AChecked then
  begin
    ASection := Section(TAtlasFinishState.NotChecked, ATitle, TAtlasFinishCheck.Text(TAtlasFinishText.NotChecked));
  end
  else
  begin
    Result := False;
  end;
end;

/// <summary>„#1926“ für Nummern (GitHub), sonst die Kennung wie sie ist („ATL-5“).</summary>
function DisplayKey(const AKey: string): string;
begin
  Result := AKey;
  if (AKey <> '') and CharInSet(AKey[1], ['0'..'9']) then
  begin
    Result := '#' + AKey;
  end;
end;

/// <summary>„metric-method-length TAtlasIdeIssueStart.Branch (IssueStart.pas:212)“.</summary>
function FindingText(const AFinding: TAtlasFinishFinding): string;
var
  mFile: string;
begin
  mFile := Copy(AFinding.FileName, LastDelimiter('\/', AFinding.FileName) + 1, MaxInt);
  Result := AFinding.RuleId;
  if AFinding.Member <> '' then
  begin
    Result := Result + ' ' + AFinding.Member;
  end;
  Result := Result + ' (' + mFile + ':' + IntToStr(AFinding.Line) + ')';
end;

{ TAtlasFinishOptions }

class function TAtlasFinishOptions.Defaults: TAtlasFinishOptions;
begin
  Result.Enabled := True;
  Result.Tests := True;
  Result.Findings := True;
  Result.TimeoutSeconds := cDefaultTimeout;
end;

function TAtlasFinishOptions.Timeout: Integer;
begin
  Result := EnsureRange(TimeoutSeconds, cMinTimeout, cMaxTimeout);
end;

{ TAtlasFinishTests }

class function TAtlasFinishTests.Create(APassed, AFailed, ANotRun: Integer; const AUnits: TArray<string>):
  TAtlasFinishTests;
begin
  Result.Checked := True;
  Result.Passed := APassed;
  Result.Failed := AFailed;
  Result.NotRun := ANotRun;
  Result.Units := AUnits;
end;

class function TAtlasFinishTests.Unchecked: TAtlasFinishTests;
begin
  Result := Default(TAtlasFinishTests);
end;

{ TAtlasFinishFinding }

class function TAtlasFinishFinding.Create(const ARuleId, AMember, AFileName: string; ALine: Integer):
  TAtlasFinishFinding;
begin
  Result.RuleId := ARuleId;
  Result.Member := AMember;
  Result.FileName := AFileName;
  Result.Line := ALine;
end;

{ TAtlasFinishFindings }

class function TAtlasFinishFindings.Create(const AItems: TArray<TAtlasFinishFinding>): TAtlasFinishFindings;
begin
  Result.Checked := True;
  Result.Items := AItems;
end;

class function TAtlasFinishFindings.Unchecked: TAtlasFinishFindings;
begin
  Result := Default(TAtlasFinishFindings);
end;

{ TAtlasFinishInput }

class function TAtlasFinishInput.Create(const AKey, ADescription: string; const ATests: TAtlasFinishTests;
  const AFindings: TAtlasFinishFindings): TAtlasFinishInput;
begin
  Result.Key := AKey;
  Result.Description := ADescription;
  Result.Tests := ATests;
  Result.Findings := AFindings;
end;

{ TAtlasFinishSection }

function TAtlasFinishSection.Green: Boolean;
begin
  Result := State in [TAtlasFinishState.Ok, TAtlasFinishState.Off];
end;

{ TAtlasFinishResult }

function TAtlasFinishResult.Text: string;
begin
  Result := '';
  case Verdict of
    TAtlasFinishVerdict.Disabled:
      Exit;
    TAtlasFinishVerdict.Passed:
      Result := Caption + cBreak + TAtlasFinishCheck.Text(TAtlasFinishText.AllGreen);
    TAtlasFinishVerdict.Warnings:
      Result := string.Join(cBreak, [Caption, Checklist.Title + ': ' + Checklist.Detail,
        Tests.Title + ': ' + Tests.Detail, Findings.Title + ': ' + Findings.Detail]);
  end;
end;

{ TAtlasFinishCheck }

class function TAtlasFinishCheck.Text(AId: TAtlasFinishText): string;
begin
  Result := cTexts[TAtlasTextLanguage.Current, AId];
end;

class function TAtlasFinishCheck.OpenItems(const ADescription: string): TArray<string>;
var
  mItem: TAtlasChecklistItem;
  mCount: Integer;
begin
  mCount := 0;
  Result := nil;
  for mItem in TAtlasTrackerChecklist.Items(ADescription) do
  begin
    if not mItem.Checked then
    begin
      SetLength(Result, mCount + 1);
      Result[mCount] := Trim(string.Join(' ', TTextLines.SplitLines(mItem.Text)));
      Inc(mCount);
    end;
  end;
end;

class function TAtlasFinishCheck.ChecklistSection(const ADescription: string): TAtlasFinishSection;
var
  mProgress: TAtlasChecklistProgress;
  mOpen: TArray<string>;
  mTitle: string;
begin
  mProgress := TAtlasTrackerChecklist.Progress(ADescription);
  mTitle := Text(TAtlasFinishText.ChecklistTitle);
  if not mProgress.Any then
  begin
    Exit(Section(TAtlasFinishState.Ok, mTitle, Text(TAtlasFinishText.ChecklistNone)));
  end;
  mTitle := mTitle + ' ' + mProgress.Text;
  mOpen := OpenItems(ADescription);
  if mOpen = nil then
  begin
    Exit(Section(TAtlasFinishState.Ok, mTitle, Text(TAtlasFinishText.ChecklistDone)));
  end;
  Result := Section(TAtlasFinishState.Warning, mTitle, Format(Text(TAtlasFinishText.ChecklistOpen),
    [Length(mOpen), string.Join(cSeparator, mOpen)]));
end;

class function TAtlasFinishCheck.TestsSection(const ATests: TAtlasFinishTests; AEnabled: Boolean):
  TAtlasFinishSection;
var
  mTotal: Integer;
begin
  if Skipped(AEnabled, ATests.Checked, Text(TAtlasFinishText.TestsTitle), Result) then
  begin
    Exit;
  end;
  mTotal := ATests.Passed + ATests.Failed + ATests.NotRun;
  if mTotal = 0 then
  begin
    Exit(Section(TAtlasFinishState.Ok, Result.Title, Text(TAtlasFinishText.TestsNone)));
  end;
  Result.State := TAtlasFinishState.Ok;
  if mTotal > ATests.Passed then
  begin
    Result.State := TAtlasFinishState.Warning;
  end;
  Result.Detail := Format(Text(TAtlasFinishText.TestsCount), [ATests.Passed, mTotal]);
  if ATests.Units <> nil then
  begin
    Result.Detail := Result.Detail + cSeparator + string.Join(', ', ATests.Units);
  end;
end;

class function TAtlasFinishCheck.FindingsSection(const AFindings: TAtlasFinishFindings; AEnabled: Boolean):
  TAtlasFinishSection;
var
  mParts: TArray<string>;
  mIndex: Integer;
begin
  if Skipped(AEnabled, AFindings.Checked, Text(TAtlasFinishText.FindingsTitle), Result) then
  begin
    Exit;
  end;
  if AFindings.Items = nil then
  begin
    Exit(Section(TAtlasFinishState.Ok, Result.Title, Text(TAtlasFinishText.FindingsNone)));
  end;
  SetLength(mParts, Length(AFindings.Items) + 1);
  mParts[0] := Format(Text(TAtlasFinishText.FindingsCount), [Length(AFindings.Items)]);
  for mIndex := 0 to High(AFindings.Items) do
  begin
    mParts[mIndex + 1] := FindingText(AFindings.Items[mIndex]);
  end;
  Result := Section(TAtlasFinishState.Warning, Result.Title, string.Join(cSeparator, mParts));
end;

class function TAtlasFinishCheck.Evaluate(const AInput: TAtlasFinishInput; const AOptions: TAtlasFinishOptions):
  TAtlasFinishResult;
begin
  Result := Default(TAtlasFinishResult);
  Result.Caption := Format(Text(TAtlasFinishText.Caption), [DisplayKey(AInput.Key)]);
  if not AOptions.Enabled then
  begin
    Exit;
  end;
  Result.Checklist := ChecklistSection(AInput.Description);
  Result.Tests := TestsSection(AInput.Tests, AOptions.Tests);
  Result.Findings := FindingsSection(AInput.Findings, AOptions.Findings);
  Result.Verdict := TAtlasFinishVerdict.Warnings;
  if Result.Checklist.Green and Result.Tests.Green and Result.Findings.Green then
  begin
    Result.Verdict := TAtlasFinishVerdict.Passed;
  end;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.IDE.Tracker.Issues.FinishCheck', cTexts[TAtlasLanguage.German],
    cTexts[TAtlasLanguage.English]);

end.
