/// <summary>--baseline-report und --prune-baseline: die Baseline statt der Treffer.</summary>
/// <remarks>
/// Host-Rolle Core: --baseline-report und --prune-baseline (#2606), die Baseline statt der Treffer. Der Lauf prüft
/// nur die Dateien mit Einträgen und ordnet deren Treffer der Baseline zu (IRuleBaseline.Classify): Unchanged ist ein
/// Eintrag mit Treffer, Absent ein Eintrag ohne Treffer (Code geändert, Regel abgeschaltet, Datei weg). Daraus macht
/// --baseline-report den Bericht (TBaselineReport: je Regel, Datei und Routine, davon automatisch behebbar wie bei
/// --fix, ohne etwas zu ändern); --prune-baseline entfernt genau die Einträge ohne Treffer und lässt alles andere
/// unverändert (TRuleBaseline.Prune). Ohne Baseline scheitern beide mit einer Meldung.</remarks>
unit Core.Linter.BaselineRun;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Findings.Contract.Baseline,
  Atlas.Common.Findings.BaselineReport,
  Atlas.Common.Findings.BulkFix,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Filter,
  Atlas.Common.Findings.Contract.Scopes,
  Core.CommandLine;

type
  TLinterBaselineRun = class
  private
    FOptions: TCommandLineOptions;
    FBaseline: IRuleBaseline;
    FBaselinePath: string;
    FFilter: TFindingFilter;
    FReport: TBaselineReport;
    /// <summary>Einträge ohne Treffer, jeder mit Zahl 1.</summary>
    FRemove: TList<TBaselineEntry>;
    /// <summary>Dateien, die der Lauf geprüft hat (TPathKeys.KeyOf).</summary>
    FChecked: TDictionary<string, Boolean>;
    /// <summary>Lauf mit den Optionen AOptions über die Baseline ABaseline aus ABaselinePath, gefiltert mit
    /// AFilter.</summary>
    constructor Create(const AOptions: TCommandLineOptions; const ABaseline: IRuleBaseline;
      const ABaselinePath: string; const AFilter: TFindingFilter; const AFixOptions: TBulkFixOptions);
    /// <summary>Übernimmt die Zuordnung AMarks der Datei APath in Bericht und Liste der zu entfernenden
    /// Einträge.</summary>
    procedure Take(const APath: string; const AMarks: TArray<TBaselineMark>);
    /// <summary>Übernimmt die Einträge von Dateien unter ARoot, die es nicht mehr gibt, als zu entfernen.</summary>
    procedure AddMissingFiles(const ARoot: string);
    /// <summary>Entfernt die überholten Einträge aus der Baseline-Datei; Exit-Code.</summary>
    function Prune: Integer;
    /// <summary>Schreibt den Bericht über die Baseline; Exit-Code.</summary>
    function Report: Integer;
  public
    destructor Destroy; override;
    /// <summary>Beginnt den Lauf; False mit Meldung auf stderr, wenn es keine Baseline gibt. AFixOptions sagt, was
    /// --fix automatisch behebt.</summary>
    class function Start(const AOptions: TCommandLineOptions; const ABaseline: IRuleBaseline;
      const ABaselinePath: string; const AFilter: TFindingFilter; const AFixOptions: TBulkFixOptions;
      out ARun: TLinterBaselineRun): Boolean; static;
    /// <summary>Fehler der Optionen von --baseline-report und --prune-baseline; '' ohne Fehler.</summary>
    class function OptionError(const AOptions: TCommandLineOptions): string; static;
    /// <summary>Hat die Baseline Einträge für diese Datei (Pfad relativ zur Wurzel)? Nur dann braucht sie einen Lauf
    /// der Regeln.</summary>
    function Wants(const ARelativePath: string): Boolean;
    /// <summary>Ordnet die Treffer einer Datei der Baseline zu.</summary>
    procedure Add(const ARelativePath, AText: string; const AScopes: TFindingScopes;
      const AFindings: TArray<TRuleFinding>);
    /// <summary>Nimmt die Einträge fehlender Dateien (unter ARoot) dazu, gibt den Bericht aus bzw. kürzt die
    /// Baseline; Exit-Code.</summary>
    function Finish(const ARoot: string): Integer;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Findings.Output,
  Atlas.Text.PathKeys,
  Atlas.Common.Localization.Texts,
  Core.Linter.Baseline,
  Core.Linter.Output,
  Atlas.Common.Findings.Baseline;

{$SCOPEDENUMS ON}

type
  TLinterBaselineRunText = (NoBaseline, Exclusive, Format);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TLinterBaselineRunText] of TAtlasText = (
    (De: 'Keine Baseline gefunden (atlas-baseline.json neben atlas.json oder --baseline)';
     En: 'No baseline found (atlas-baseline.json next to atlas.json or --baseline)'),
    (De: '--baseline-report und --prune-baseline schließen sich mit den anderen Berichten und --update-baseline aus';
     En: '--baseline-report and --prune-baseline exclude each other, the other reports and --update-baseline'),
    (De: '--baseline-report und --prune-baseline gibt es nur mit --format text oder json';
     En: '--baseline-report and --prune-baseline only exist with --format text or json'));

{ TLinterBaselineRun }

constructor TLinterBaselineRun.Create(const AOptions: TCommandLineOptions; const ABaseline: IRuleBaseline;
  const ABaselinePath: string; const AFilter: TFindingFilter; const AFixOptions: TBulkFixOptions);
var
  mEntry: TBaselineEntry;
  mCompiler: Integer;
begin
  inherited Create;
  FOptions := AOptions;
  FBaseline := ABaseline;
  FBaselinePath := ABaselinePath;
  FFilter := AFilter;
  FReport := TBaselineReport.Create(AFixOptions);
  FRemove := TList<TBaselineEntry>.Create;
  FChecked := TDictionary<string, Boolean>.Create;
  // Compilermeldungen (#530) stehen in derselben Datei, die Regeln sehen sie nicht: Sie zählen getrennt.
  mCompiler := 0;
  for mEntry in ABaseline.Entries do
  begin
    if TRuleBaseline.IsCompilerCode(mEntry.RuleId) then
    begin
      Inc(mCompiler, mEntry.Count);
    end;
  end;
  FReport.SetCompiler(mCompiler);
end;

destructor TLinterBaselineRun.Destroy;
begin
  FChecked.Free;
  FRemove.Free;
  FReport.Free;
  inherited Destroy;
end;

class function TLinterBaselineRun.Start(const AOptions: TCommandLineOptions; const ABaseline: IRuleBaseline;
  const ABaselinePath: string; const AFilter: TFindingFilter; const AFixOptions: TBulkFixOptions;
  out ARun: TLinterBaselineRun): Boolean;
begin
  ARun := nil;
  Result := ABaseline <> nil;
  if Result then
  begin
    ARun := TLinterBaselineRun.Create(AOptions, ABaseline, ABaselinePath, AFilter, AFixOptions);
  end
  else
  begin
    TLinterOutput.Error(cTexts[TLinterBaselineRunText.NoBaseline].Text);
  end;
end;

class function TLinterBaselineRun.OptionError(const AOptions: TCommandLineOptions): string;
begin
  Result := '';
  if not (AOptions.BaselineReport or AOptions.PruneBaseline) then
  begin
    Exit;
  end;
  if (AOptions.BaselineReport and AOptions.PruneBaseline) or AOptions.SuppressionStats or
    AOptions.SuppressionPatterns or AOptions.Metrics or AOptions.Todos or AOptions.UpdateBaseline then
  begin
    Result := cTexts[TLinterBaselineRunText.Exclusive].Text;
  end
  else if TFindingsOutput.FindingsOnly(AOptions.CheckFormat) then
  begin
    Result := cTexts[TLinterBaselineRunText.Format].Text;
  end;
end;

function TLinterBaselineRun.Wants(const ARelativePath: string): Boolean;
begin
  Result := FBaseline.CountOf(ARelativePath) > 0;
end;

procedure TLinterBaselineRun.Take(const APath: string; const AMarks: TArray<TBaselineMark>);
var
  mMark: TBaselineMark;
  mEntry: TBaselineEntry;
begin
  FChecked.AddOrSetValue(TPathKeys.KeyOf(APath), True);
  FReport.Add(APath, AMarks);
  for mMark in AMarks do
  begin
    if mMark.State = TBaselineState.Absent then
    begin
      mEntry := Default(TBaselineEntry);
      mEntry.Path := APath;
      mEntry.RuleId := mMark.Finding.RuleId;
      mEntry.Routine := mMark.Routine;
      mEntry.Fingerprint := mMark.Fingerprint;
      mEntry.Context := mMark.Context;
      mEntry.Count := 1;
      FRemove.Add(mEntry);
    end;
  end;
end;

procedure TLinterBaselineRun.Add(const ARelativePath, AText: string; const AScopes: TFindingScopes;
  const AFindings: TArray<TRuleFinding>);
begin
  Take(ARelativePath, FBaseline.Classify(ARelativePath, AText, AScopes, AFindings));
end;

procedure TLinterBaselineRun.AddMissingFiles(const ARoot: string);
var
  mPath: string;
begin
  for mPath in FBaseline.Paths do
  begin
    if not FChecked.ContainsKey(TPathKeys.KeyOf(mPath)) and FFilter.AcceptsFile(mPath) and
      not FileExists(TLinterBaseline.EntryFile(ARoot, mPath)) then
    begin
      Take(mPath, FBaseline.AbsentOf(mPath));
    end;
  end;
end;

function TLinterBaselineRun.Prune: Integer;
var
  mUpdate: TBaselineUpdate;
begin
  mUpdate := TRuleBaseline.Prune(FBaseline, FRemove.ToArray);
  // Ohne Einträge zum Entfernen bleibt die Datei, wie sie ist.
  if mUpdate.Removed > 0 then
  begin
    TLinterOutput.SaveUtf8(FBaselinePath, mUpdate.Json);
  end;
  if FOptions.CheckFormat = TFindingsFormat.Json then
  begin
    TLinterOutput.Write(FOptions, mUpdate.CountersJson);
  end
  else
  begin
    TLinterBaseline.ReportPrune(mUpdate, FBaselinePath);
  end;
  Result := TFindingsOutput.cExitClean;
end;

function TLinterBaselineRun.Report: Integer;
begin
  TLinterOutput.Write(FOptions, FReport.Render(FOptions.CheckFormat));
  Result := TFindingsOutput.cExitClean;
end;

function TLinterBaselineRun.Finish(const ARoot: string): Integer;
begin
  AddMissingFiles(ARoot);
  if FOptions.PruneBaseline then
  begin
    Result := Prune;
  end
  else
  begin
    Result := Report;
  end;
end;

initialization
  TAtlasTextTables.Add('Core.Linter.BaselineRun', cTexts);

end.
