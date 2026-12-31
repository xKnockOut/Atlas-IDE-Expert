/// <summary>Baseline und Unterdrückungen des aktiven Projekts: zählen, neu erzeugen, löschen und je Regel
/// auswerten.</summary>
/// <remarks>
/// Baseline und Unterdrückungen des aktiven Projekts im Modul Prüfregeln (#97,
/// #147, #1755): Stand der
/// Baseline zählen, neu erzeugen (--check … --update-baseline) und löschen,
/// Unterdrückungen je Regel auswerten (--suppression-stats). AtlasServer.exe
/// läuft über TAtlasIdeServerActions.RunTool von Base; Werkzeug und Datei der
/// Projekteinstellungen reicht die Shell des Moduls im Konstruktor herein. Die Seite
/// Prüfregeln (Abschnitt des Moduls, Atlas.IDE.Rules.Shell.SettingsProvider)
/// ruft diese Funktionen. Das Format der Baseline-Datei steht in
/// TAtlasBaselineInfo (Atlas.IDE.Rules.Baseline.Internals.Info).</remarks>
unit Atlas.IDE.Rules.Baseline.Providers.Maintenance;

interface

uses
  Atlas.IDE.Rules.Baseline.Contract;

type
  TAtlasBaselineMaintenance = class(TInterfacedObject, IAtlasBaselineMaintenance)
  private
    FServices: TAtlasBaselineMaintenanceServices;
    /// <summary>Projektdatei des aktiven Projekts über die Dienste; '' ohne.</summary>
    function CurrentProject: string;
    /// <summary>Auswertung des Servers mit den Optionen AOptionsFormat (Platzhalter: Ausgabedatei) für AProject; AText
    /// ist der Inhalt der Ausgabedatei, das Ergebnis die Fehlermeldung oder ''.</summary>
    function RunToFile(const AProject, AOptionsFormat: string; out AText: string): string;
    /// <summary>Eine Änderung der Baseline von AProject über den Server; Fehlermeldung oder ''.</summary>
    function ChangeBaseline(const AProject, AOptions: string): string;
  public
    /// <summary>Wartung mit den Diensten AServices; mit Default(TAtlasBaselineMaintenanceServices) gibt es kein
    /// Projekt.</summary>
    constructor Create(const AServices: TAtlasBaselineMaintenanceServices);
    /// <inheritdoc/>
    function BaselineFile: string;
    /// <inheritdoc/>
    function BaselineText: string;
    /// <inheritdoc/>
    function UpdateBaseline: string;
    /// <inheritdoc/>
    function DeleteBaseline: string;
    /// <inheritdoc/>
    function Suppressions: TArray<string>;
    /// <inheritdoc/>
    function Patterns(out AAnswer: string): string;
    /// <inheritdoc/>
    function BaselineFileOf(const AProject: string): string;
    /// <inheritdoc/>
    function BaselineReport(const AProject: string; out AAnswer: string): string;
    /// <inheritdoc/>
    function PruneBaseline(const AProject: string): string;
    /// <inheritdoc/>
    function CreateBaseline(const AProject: string): string;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Projects.Baseline,
  Atlas.IDE.Rules.Baseline.Internals.Texts,
  Atlas.IDE.Rules.Baseline.Internals.Info;

const
  /// <summary>Kommandozeile von AtlasServer: Projekt, dann die Optionen.</summary>
  cCheckArgs = '--check "%s" %s';
  cUpdateBaselineArgs = '--update-baseline';
  /// <summary>Optionen der Auswertung der Unterdrückungen; Platzhalter ist die Ausgabedatei.</summary>
  cSuppressionArgs = '--suppression-stats --format json --output "%s"';
  /// <summary>Optionen der Auswertung der Muster (#2614); Platzhalter ist die Ausgabedatei.</summary>
  cPatternArgs = '--suppression-patterns --format json --output "%s"';
  /// <summary>Optionen der Ansicht „Baseline“ (#2606): Bewertung als JSON und Bereinigen.</summary>
  cReportArgs = '--baseline-report --format json --output "%s"';
  cPruneArgs = '--prune-baseline';

/// <summary>Zeilen der Auswertung AJson; ohne Unterdrückung eine Zeile, die das sagt.</summary>
function SuppressionRows(const AJson: string): TArray<string>;
var
  mRow: TAtlasSuppressionRow;
begin
  Result := nil;
  for mRow in TAtlasBaselineInfo.Suppressions(AJson) do
  begin
    Result := Result + [TAtlasRulesMaintenanceStrings.Fmt(TAtlasRulesMaintenanceTextId.SuppressionRow,
      [mRow.Rule, mRow.Total, mRow.Unused, mRow.Files])];
  end;
  if Length(Result) = 0 then
  begin
    Result := [TAtlasRulesMaintenanceStrings.Text(TAtlasRulesMaintenanceTextId.SuppressionsNone)];
  end;
end;

{ TAtlasBaselineMaintenance }

constructor TAtlasBaselineMaintenance.Create(const AServices: TAtlasBaselineMaintenanceServices);
begin
  inherited Create;
  FServices := AServices;
end;

function TAtlasBaselineMaintenance.CurrentProject: string;
begin
  Result := '';
  if Assigned(FServices.CurrentProject) then
  begin
    Result := FServices.CurrentProject();
  end;
end;

function TAtlasBaselineMaintenance.BaselineFile: string;
var
  mSettingsFile, mFolder: string;
begin
  Result := '';
  mSettingsFile := '';
  if Assigned(FServices.SettingsFile) then
  begin
    mSettingsFile := FServices.SettingsFile();
  end;
  if mSettingsFile = '' then
  begin
    Exit;
  end;
  mFolder := IncludeTrailingPathDelimiter(ExtractFileDir(mSettingsFile));
  Result := mFolder + TAtlasProjectBaselines.cFileName;
  if not FileExists(Result) and FileExists(mFolder + TAtlasProjectBaselines.cLegacyFileName) then
  begin
    Result := mFolder + TAtlasProjectBaselines.cLegacyFileName;
  end;
end;

function TAtlasBaselineMaintenance.BaselineText: string;
var
  mFileName: string;
  mCount, mEntries: Integer;
begin
  mFileName := BaselineFile;
  if mFileName = '' then
  begin
    Exit(TAtlasStrings.Text(TAtlasTextId.ProjectSettingsNoProject));
  end;
  mCount := -1;
  mEntries := 0;
  if FileExists(mFileName) then
  begin
    mCount := TAtlasBaselineInfo.Count(TFile.ReadAllText(mFileName, TEncoding.UTF8), mEntries);
  end;
  if mCount < 0 then
  begin
    Exit(TAtlasRulesMaintenanceStrings.Text(TAtlasRulesMaintenanceTextId.BaselineNone));
  end;
  Result := TAtlasRulesMaintenanceStrings.Fmt(TAtlasRulesMaintenanceTextId.BaselineCount, [mCount, mEntries]);
end;

function TAtlasBaselineMaintenance.UpdateBaseline: string;
var
  mOutput: string;
begin
  if (CurrentProject = '') or not Assigned(FServices.RunTool) then
  begin
    Exit(TAtlasStrings.Text(TAtlasTextId.ProjectSettingsNoProject));
  end;
  Result := FServices.RunTool(Format(cCheckArgs, [CurrentProject, cUpdateBaselineArgs]), mOutput);
  if Result = '' then
  begin
    Result := BaselineText;
  end;
end;

function TAtlasBaselineMaintenance.DeleteBaseline: string;
var
  mFileName: string;
begin
  mFileName := BaselineFile;
  if (mFileName <> '') and FileExists(mFileName) then
  begin
    TFile.Delete(mFileName);
  end;
  Result := BaselineText;
end;

function TAtlasBaselineMaintenance.RunToFile(const AProject, AOptionsFormat: string; out AText: string): string;
var
  mOutputFile, mOutput: string;
begin
  AText := '';
  if (AProject = '') or not Assigned(FServices.RunTool) then
  begin
    Exit(TAtlasStrings.Text(TAtlasTextId.ProjectSettingsNoProject));
  end;
  mOutputFile := TPath.GetTempFileName;
  try
    Result := FServices.RunTool(Format(cCheckArgs, [AProject,
      Format(AOptionsFormat, [mOutputFile])]), mOutput);
    if (Result = '') and FileExists(mOutputFile) then
    begin
      AText := TFile.ReadAllText(mOutputFile, TEncoding.UTF8);
    end;
  finally
    if FileExists(mOutputFile) then
    begin
      TFile.Delete(mOutputFile);
    end;
  end;
end;

function TAtlasBaselineMaintenance.Suppressions: TArray<string>;
var
  mText, mError: string;
begin
  mError := RunToFile(CurrentProject, cSuppressionArgs, mText);
  if mError <> '' then
  begin
    Result := [mError];
  end
  else
  begin
    Result := SuppressionRows(mText);
  end;
end;

function TAtlasBaselineMaintenance.Patterns(out AAnswer: string): string;
begin
  Result := RunToFile(CurrentProject, cPatternArgs, AAnswer);
end;

function TAtlasBaselineMaintenance.BaselineFileOf(const AProject: string): string;
var
  mFolder: string;
begin
  Result := '';
  if AProject = '' then
  begin
    Exit;
  end;
  if TPathKeys.Same(AProject, CurrentProject) and (BaselineFile <> '') then
  begin
    Exit(BaselineFile);
  end;
  mFolder := IncludeTrailingPathDelimiter(ExtractFileDir(AProject));
  Result := mFolder + TAtlasProjectBaselines.cFileName;
  if not FileExists(Result) and FileExists(mFolder + TAtlasProjectBaselines.cLegacyFileName) then
  begin
    Result := mFolder + TAtlasProjectBaselines.cLegacyFileName;
  end;
end;

function TAtlasBaselineMaintenance.BaselineReport(const AProject: string; out AAnswer: string): string;
begin
  Result := RunToFile(AProject, cReportArgs, AAnswer);
end;

function TAtlasBaselineMaintenance.ChangeBaseline(const AProject, AOptions: string): string;
var
  mOutput: string;
begin
  if (AProject = '') or not Assigned(FServices.RunTool) then
  begin
    Exit(TAtlasStrings.Text(TAtlasTextId.ProjectSettingsNoProject));
  end;
  Result := FServices.RunTool(Format(cCheckArgs, [AProject, AOptions]), mOutput);
end;

function TAtlasBaselineMaintenance.PruneBaseline(const AProject: string): string;
begin
  Result := ChangeBaseline(AProject, cPruneArgs);
end;

function TAtlasBaselineMaintenance.CreateBaseline(const AProject: string): string;
begin
  Result := ChangeBaseline(AProject, cUpdateBaselineArgs);
end;

end.
