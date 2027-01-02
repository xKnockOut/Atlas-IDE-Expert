/// <summary>Textausgabe eines Korpuslaufs (#3857): Zusammenfassung, Zeit je Projekt, Tabelle je Regel mit Vorlauf und
/// Stichprobe, neue und weggefallene Regeln, nicht verglichene Projekte, Fehlalarm-Spitzen und offene Bewertungen.
/// </summary>
unit Core.Linter.Corpus.Report;

interface

uses
  Core.Linter.Corpus.Run,
  Core.Linter.Corpus.Ratings;

type
  /// <summary>Alles, was der Bericht zeigt.</summary>
  TCorpusReportInput = record
    Run: TCorpusRun;
    Comparison: TCorpusComparison;
    Rates: TArray<TCorpusRuleRate>;
    Peaks: TArray<TCorpusPeak>;
    /// <summary>Offene Zeilen in der Bewertungsdatei.</summary>
    OpenRatings: Integer;
    RatingsFile: string;
    /// <summary>Warum die neue Stichprobe nicht in RatingsFile steht (Datei gesperrt oder nicht lesbar); sonst ''.
    /// </summary>
    RatingsError: string;
    /// <summary>Zeilen der Bewertungsdatei mit unbekannter Bewertung (TCorpusRatings.UnknownVerdicts); sonst ''.
    /// </summary>
    UnknownVerdicts: string;
  end;

  TCorpusReport = class
  public
    /// <summary>Bericht für die Kommandozeile.</summary>
    class function Text(const AInput: TCorpusReportInput): string; static;
    /// <summary>Dauer als "6 min 48 s" bzw. "12 s".</summary>
    class function Duration(AMilliseconds: Int64): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  TCorpusReportText = (Summary, ProjectLine, WithoutIndex, ProjectError, Rule, Current, Before, Change, Sample,
    SampleWrong, SampleRight, Changes, Skipped, IndexChanged, Older, NoPrevious, Peaks, Ratings, RatingsFailed,
    RatingsUnknown);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TCorpusReportText] of TAtlasText = (
    (De: '%d Projekte · %d Units · %s (%d parallel)'; En: '%d projects · %d units · %s (%d parallel)'),
    (De: '  %s: %d Units, %s'; En: '  %s: %d units, %s'),
    (De: ', ohne Symbolindex (kein Projekt im Ordner gefunden): Regeln, die ihn brauchen, melden nichts';
    En: ', without symbol index (no project found in the folder): rules that need it report nothing'),
    (De: '  %s: Fehler: %s'; En: '  %s: error: %s'),
    (De: 'Regel'; En: 'Rule'),
    (De: 'jetzt'; En: 'now'),
    (De: 'vorher'; En: 'before'),
    (De: 'Veränderung'; En: 'change'),
    (De: 'Stichprobe'; En: 'sample'),
    (De: '%d von %d falsch'; En: '%d of %d false'),
    (De: '%d von %d echt'; En: '%d of %d true'),
    (De: 'Neu in diesem Lauf: %d Regeln%s · Wegfall: %d%s'; En: 'New in this run: %d rules%s · dropped: %d%s'),
    (De: 'Nicht verglichen (nicht in beiden Läufen geprüft): %s'; En: 'Not compared (not checked in both runs): %s'),
    (De: 'Nicht verglichen (Symbolindex nur in einem der beiden Läufe): %s';
    En: 'Not compared (symbol index in only one of the two runs): %s'),
    (De: 'Mit einem älteren Lauf verglichen (im letzten gescheitert): %s';
    En: 'Compared with an older run (failed in the last one): %s'),
    (De: 'Kein Vorlauf zum Vergleich'; En: 'No previous run to compare with'),
    (De: 'Fehlalarm-Spitzen: %s'; En: 'False alarm peaks: %s'),
    (De: 'Bewertungen: %d offen → %s'; En: 'Ratings: %d open → %s'),
    (De: 'Die neue Stichprobe fehlt in der Bewertungsdatei, der nächste Lauf ergänzt sie. Grund: %s';
    En: 'The new sample is missing from the ratings file, the next run adds it. Reason: %s'),
    // german-ok: Werte der Bewertungsdatei, in beiden Sprachen gleich
    (De: 'Unbekannte Bewertung, zählt als offen (erlaubt sind richtig, falsch, offen): Zeile %s';
    En: 'Unknown rating, counts as open (allowed: richtig, falsch, offen): line %s'));
  cNumberWidth = 8;
  cChangeWidth = 13;
  cNoSample = '–';

/// <summary>Zeile des gelungenen Projekts: Units, Zeit und ob der Symbolindex fehlte.</summary>
function CheckedText(const AProject: TCorpusProjectRun): string;
begin
  Result := cTexts[TCorpusReportText.ProjectLine].Fmt([AProject.Name, AProject.Units,
    TCorpusReport.Duration(AProject.Milliseconds)]);
  if AProject.WithoutIndex then
  begin
    Result := Result + cTexts[TCorpusReportText.WithoutIndex].Text;
  end;
end;

function ProjectsText(const ARun: TCorpusRun): string;
var
  mProject: TCorpusProjectRun;
begin
  Result := cTexts[TCorpusReportText.Summary].Fmt([Length(ARun.Projects), TCorpusRuns.Units(ARun),
    TCorpusReport.Duration(ARun.Milliseconds), ARun.Parallel]) + sLineBreak;
  for mProject in ARun.Projects do
  begin
    if mProject.Error <> '' then
    begin
      Result := Result + cTexts[TCorpusReportText.ProjectError].Fmt([mProject.Name, mProject.Error]) + sLineBreak;
    end
    else
    begin
      Result := Result + CheckedText(mProject) + sLineBreak;
    end;
  end;
end;

function SampleText(const ARates: TArray<TCorpusRuleRate>; const ARuleId: string): string;
var
  mRate: TCorpusRuleRate;
begin
  Result := cNoSample;
  for mRate in ARates do
  begin
    if SameText(mRate.RuleId, ARuleId) and (mRate.Wrong > 0) then
    begin
      Result := cTexts[TCorpusReportText.SampleWrong].Fmt([mRate.Wrong, mRate.Rated]);
    end
    else if SameText(mRate.RuleId, ARuleId) and (mRate.Rated > 0) then
    begin
      Result := cTexts[TCorpusReportText.SampleRight].Fmt([mRate.Correct, mRate.Rated]);
    end;
  end;
end;

function ChangeText(ADelta: Integer): string;
begin
  Result := IntToStr(ADelta);
  if ADelta > 0 then
  begin
    Result := '+' + Result;
  end;
end;

function RuleWidth(const ARules: TArray<TCorpusRuleCount>): Integer;
var
  mCount: TCorpusRuleCount;
begin
  Result := Length(cTexts[TCorpusReportText.Rule].Text);
  for mCount in ARules do
  begin
    if Length(mCount.RuleId) > Result then
    begin
      Result := Length(mCount.RuleId);
    end;
  end;
  Inc(Result, 2);
end;

function Row(AWidth: Integer; const ARule, ACurrent, ABefore, AChange, ASample: string): string;
begin
  Result := ARule.PadRight(AWidth) + ACurrent.PadLeft(cNumberWidth) + ABefore.PadLeft(cNumberWidth) +
    AChange.PadLeft(cChangeWidth) + '   ' + ASample + sLineBreak;
end;

function TableText(const AInput: TCorpusReportInput): string;
var
  mWidth: Integer;
  mCount: TCorpusRuleCount;
begin
  mWidth := RuleWidth(AInput.Comparison.Rules);
  Result := Row(mWidth, cTexts[TCorpusReportText.Rule].Text, cTexts[TCorpusReportText.Current].Text,
    cTexts[TCorpusReportText.Before].Text, cTexts[TCorpusReportText.Change].Text,
    cTexts[TCorpusReportText.Sample].Text);
  for mCount in AInput.Comparison.Rules do
  begin
    Result := Result + Row(mWidth, mCount.RuleId, IntToStr(mCount.Current), IntToStr(mCount.Before),
      ChangeText(mCount.Delta), SampleText(AInput.Rates, mCount.RuleId));
  end;
end;

function NamesText(const ANames: TArray<string>): string;
begin
  Result := '';
  if ANames <> nil then
  begin
    Result := ' (' + string.Join(', ', ANames) + ')';
  end;
end;

/// <summary>Zeile AText mit ANames; '' ohne Namen.</summary>
function ProjectListText(AText: TCorpusReportText; const ANames: TArray<string>): string;
begin
  Result := '';
  if ANames <> nil then
  begin
    Result := cTexts[AText].Fmt([string.Join(', ', ANames)]) + sLineBreak;
  end;
end;

function ChangesText(const AComparison: TCorpusComparison): string;
begin
  if not AComparison.HasPrevious then
  begin
    Exit(cTexts[TCorpusReportText.NoPrevious].Text + sLineBreak);
  end;
  Result := cTexts[TCorpusReportText.Changes].Fmt([Length(AComparison.NewRules), NamesText(AComparison.NewRules),
    Length(AComparison.DroppedRules), NamesText(AComparison.DroppedRules)]) + sLineBreak +
    ProjectListText(TCorpusReportText.Skipped, AComparison.SkippedProjects) +
    ProjectListText(TCorpusReportText.IndexChanged, AComparison.IndexChangedProjects) +
    ProjectListText(TCorpusReportText.Older, AComparison.OlderProjects);
end;

function PeaksText(const APeaks: TArray<TCorpusPeak>): string;
var
  mParts: TArray<string>;
  mPeak: TCorpusPeak;
begin
  Result := '';
  if APeaks = nil then
  begin
    Exit;
  end;
  mParts := nil;
  for mPeak in APeaks do
  begin
    mParts := mParts + [Format('%s (%d)', [mPeak.Project, mPeak.Wrong])];
  end;
  Result := cTexts[TCorpusReportText.Peaks].Fmt([string.Join(', ', mParts)]) + sLineBreak;
end;

function RatingsText(const AInput: TCorpusReportInput): string;
begin
  Result := cTexts[TCorpusReportText.Ratings].Fmt([AInput.OpenRatings, AInput.RatingsFile]) + sLineBreak;
  if AInput.RatingsError <> '' then
  begin
    Result := Result + cTexts[TCorpusReportText.RatingsFailed].Fmt([AInput.RatingsError]) + sLineBreak;
  end;
  if AInput.UnknownVerdicts <> '' then
  begin
    Result := Result + cTexts[TCorpusReportText.RatingsUnknown].Fmt([AInput.UnknownVerdicts]) + sLineBreak;
  end;
end;

{ TCorpusReport }

class function TCorpusReport.Text(const AInput: TCorpusReportInput): string;
begin
  Result := ProjectsText(AInput.Run) + sLineBreak + TableText(AInput) + ChangesText(AInput.Comparison) +
    sLineBreak + PeaksText(AInput.Peaks) + RatingsText(AInput);
end;

class function TCorpusReport.Duration(AMilliseconds: Int64): string;
var
  mSeconds: Int64;
begin
  mSeconds := AMilliseconds div 1000;
  if mSeconds < 60 then
  begin
    Result := Format('%d s', [mSeconds]);
  end
  else
  begin
    Result := Format('%d min %d s', [mSeconds div 60, mSeconds mod 60]);
  end;
end;

initialization
  TAtlasTextTables.Add('Core.Linter.Corpus.Report', cTexts);

end.
