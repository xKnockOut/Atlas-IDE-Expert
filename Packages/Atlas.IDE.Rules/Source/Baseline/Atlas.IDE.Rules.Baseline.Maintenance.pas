/// <summary>Baseline und Unterdrückungen des aktiven Projekts: zählen, neu erzeugen, löschen und je Regel
/// auswerten.</summary>
/// <remarks>
/// Baseline und Unterdrückungen des aktiven Projekts im Modul Prüfregeln (#97,
/// #147, #1755; vorher Atlas.IDE.Base.Settings.Hosting.ServerActions in Base): Stand der
/// Baseline zählen, neu erzeugen (--check … --update-baseline) und löschen,
/// Unterdrückungen je Regel auswerten (--suppression-stats). AtlasServer.exe
/// läuft über TAtlasIdeServerActions.RunTool von Base; Werkzeug und Datei der
/// Projekteinstellungen reicht die Shell des Moduls über Use herein. Die Seite
/// Prüfregeln (Abschnitt des Moduls, Atlas.IDE.Rules.Shell.SettingsProvider)
/// ruft diese Funktionen. Das Format der Baseline-Datei steht in
/// TAtlasBaselineInfo (Atlas.Plugin.Settings.Baseline).</remarks>
unit Atlas.IDE.Rules.Baseline.Maintenance;

interface

uses
  System.SysUtils;

type
  /// <summary>AtlasServer.exe mit AArguments im Projektordner ausführen; Fehlermeldung oder '', AOutput ist die
  /// Ausgabe.</summary>
  TAtlasBaselineRunTool = reference to function(const AArguments: string; out AOutput: string): string;

  /// <summary>Was die Wartung von Base braucht; die Shell des Moduls setzt es und nimmt es beim Abmelden zurück.
  /// </summary>
  TAtlasBaselineMaintenanceServices = record
    /// <summary>Datei der Projekteinstellungen (.atlas); '' ohne Projekt.</summary>
    SettingsFile: TFunc<string>;
    /// <summary>Projektdatei des aktiven Projekts; '' ohne.</summary>
    CurrentProject: TFunc<string>;
    RunTool: TAtlasBaselineRunTool;
  end;

  TAtlasIdeRulesMaintenance = class
  private class var
    FServices: TAtlasBaselineMaintenanceServices;
  public
    /// <summary>Dienste setzen; Default(TAtlasBaselineMaintenanceServices) nimmt sie zurück.</summary>
    class procedure Use(const AServices: TAtlasBaselineMaintenanceServices); static;
    /// <summary>atlas-baseline.json des aktiven Projekts (oder der alte Name, wenn nur er existiert); '' ohne
    /// Projekt.</summary>
    class function BaselineFile: string; static;
    /// <summary>Stand der Baseline als Text für die Seite.</summary>
    class function BaselineText: string; static;
    /// <summary>Baseline über --check … --update-baseline neu erzeugen; danach der Stand oder die Fehlermeldung.
    /// </summary>
    class function UpdateBaseline: string; static;
    /// <summary>Baseline löschen; danach der Stand.</summary>
    class function DeleteBaseline: string; static;
    /// <summary>Unterdrückungen je Regel (--suppression-stats) als Zeilen; sonst eine Zeile mit der Meldung.
    /// </summary>
    class function Suppressions: TArray<string>; static;
    /// <summary>Muster in Unterdrückungen und Baseline (--suppression-patterns, #2614) als JSON-Text in AAnswer; die
    /// Fehlermeldung oder ''.</summary>
    class function Patterns(out AAnswer: string): string; static;
    /// <summary>Baseline-Datei von AProject (Ansicht „Baseline“, #2606): beim aktiven Projekt neben der Datei der
    /// Projekteinstellungen, sonst im Ordner des Projekts (oder der alte Name, wenn nur er existiert); '' ohne
    /// AProject.</summary>
    class function BaselineFileOf(const AProject: string): string; static;
    /// <summary>Bewertung der Baseline von AProject (--baseline-report) als JSON-Text in AAnswer; die Fehlermeldung
    /// oder ''.</summary>
    class function BaselineReport(const AProject: string; out AAnswer: string): string; static;
    /// <summary>Einträge ohne Treffer aus der Baseline von AProject entfernen (--prune-baseline); Fehlermeldung oder
    /// ''.</summary>
    class function PruneBaseline(const AProject: string): string; static;
    /// <summary>Baseline von AProject anlegen bzw. neu erzeugen (--update-baseline); Fehlermeldung oder ''.</summary>
    class function CreateBaseline(const AProject: string): string; static;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Rules.Baseline.Texts,
  Atlas.Plugin.Settings.Baseline;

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
    Result := Result + [TAtlasRulesBaselineStrings.Fmt(TAtlasRulesBaselineTextId.ServerPageSuppressionRow,
      [mRow.Rule, mRow.Total, mRow.Unused, mRow.Files])];
  end;
  if Length(Result) = 0 then
  begin
    Result := [TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId.ServerPageSuppressionsNone)];
  end;
end;

/// <summary>Projektdatei des aktiven Projekts über die Dienste; '' ohne.</summary>
function CurrentProject: string;
begin
  Result := '';
  if Assigned(TAtlasIdeRulesMaintenance.FServices.CurrentProject) then
  begin
    Result := TAtlasIdeRulesMaintenance.FServices.CurrentProject();
  end;
end;

{ TAtlasIdeRulesMaintenance }

class procedure TAtlasIdeRulesMaintenance.Use(const AServices: TAtlasBaselineMaintenanceServices);
begin
  FServices := AServices;
end;

class function TAtlasIdeRulesMaintenance.BaselineFile: string;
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
  Result := mFolder + TAtlasBaselineInfo.cFileName;
  if not FileExists(Result) and FileExists(mFolder + TAtlasBaselineInfo.cLegacyFileName) then
  begin
    Result := mFolder + TAtlasBaselineInfo.cLegacyFileName;
  end;
end;

class function TAtlasIdeRulesMaintenance.BaselineText: string;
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
    Exit(TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId.ServerPageBaselineNone));
  end;
  Result := TAtlasRulesBaselineStrings.Fmt(TAtlasRulesBaselineTextId.ServerPageBaselineCount, [mCount, mEntries]);
end;

class function TAtlasIdeRulesMaintenance.UpdateBaseline: string;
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

class function TAtlasIdeRulesMaintenance.DeleteBaseline: string;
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

/// <summary>Auswertung des Servers mit den Optionen AOptionsFormat (Platzhalter: Ausgabedatei) für AProject; AText ist
/// der Inhalt der Ausgabedatei, das Ergebnis die Fehlermeldung oder ''.</summary>
function RunToFile(const AProject, AOptionsFormat: string; out AText: string): string;
var
  mOutputFile, mOutput: string;
begin
  AText := '';
  if (AProject = '') or not Assigned(TAtlasIdeRulesMaintenance.FServices.RunTool) then
  begin
    Exit(TAtlasStrings.Text(TAtlasTextId.ProjectSettingsNoProject));
  end;
  mOutputFile := TPath.GetTempFileName;
  try
    Result := TAtlasIdeRulesMaintenance.FServices.RunTool(Format(cCheckArgs, [AProject,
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

class function TAtlasIdeRulesMaintenance.Suppressions: TArray<string>;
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

class function TAtlasIdeRulesMaintenance.Patterns(out AAnswer: string): string;
begin
  Result := RunToFile(CurrentProject, cPatternArgs, AAnswer);
end;

class function TAtlasIdeRulesMaintenance.BaselineFileOf(const AProject: string): string;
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
  Result := mFolder + TAtlasBaselineInfo.cFileName;
  if not FileExists(Result) and FileExists(mFolder + TAtlasBaselineInfo.cLegacyFileName) then
  begin
    Result := mFolder + TAtlasBaselineInfo.cLegacyFileName;
  end;
end;

class function TAtlasIdeRulesMaintenance.BaselineReport(const AProject: string; out AAnswer: string): string;
begin
  Result := RunToFile(AProject, cReportArgs, AAnswer);
end;

/// <summary>Eine Änderung der Baseline von AProject über den Server; Fehlermeldung oder ''.</summary>
function ChangeBaseline(const AProject, AOptions: string): string;
var
  mOutput: string;
begin
  if (AProject = '') or not Assigned(TAtlasIdeRulesMaintenance.FServices.RunTool) then
  begin
    Exit(TAtlasStrings.Text(TAtlasTextId.ProjectSettingsNoProject));
  end;
  Result := TAtlasIdeRulesMaintenance.FServices.RunTool(Format(cCheckArgs, [AProject, AOptions]), mOutput);
end;

class function TAtlasIdeRulesMaintenance.PruneBaseline(const AProject: string): string;
begin
  Result := ChangeBaseline(AProject, cPruneArgs);
end;

class function TAtlasIdeRulesMaintenance.CreateBaseline(const AProject: string): string;
begin
  Result := ChangeBaseline(AProject, cUpdateBaselineArgs);
end;

end.
