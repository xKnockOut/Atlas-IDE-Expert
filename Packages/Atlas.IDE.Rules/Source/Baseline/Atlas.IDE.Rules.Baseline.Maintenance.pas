unit Atlas.IDE.Rules.Baseline.Maintenance;

// Baseline und Unterdrückungen des aktiven Projekts im Modul Prüfregeln (#97,
// #147, #1755; vorher Atlas.IDE.Base.Settings.Hosting.ServerActions in Base): Stand der
// Baseline zählen, neu erzeugen (--check … --update-baseline) und löschen,
// Unterdrückungen je Regel auswerten (--suppression-stats). AtlasServer.exe
// läuft über TAtlasIdeServerActions.RunTool von Base; Werkzeug und Datei der
// Projekteinstellungen reicht die Shell des Moduls über Use herein. Die Seite
// Prüfregeln (Abschnitt des Moduls, Atlas.IDE.Rules.Shell.SettingsProvider)
// ruft diese Funktionen. Das Format der Baseline-Datei steht in
// TAtlasBaselineInfo (Atlas.Plugin.Settings.Baseline).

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
  end;

implementation

uses
  System.IOUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Rules.Baseline.Texts,
  Atlas.Plugin.Settings.Baseline;

const
  /// <summary>Kommandozeile von AtlasServer: Projekt, dann die Optionen.</summary>
  cCheckArgs = '--check "%s" %s';
  cUpdateBaselineArgs = '--update-baseline';
  /// <summary>Optionen der Auswertung der Unterdrückungen; Platzhalter ist die Ausgabedatei.</summary>
  cSuppressionArgs = '--suppression-stats --format json --output "%s"';

/// <summary>Zeilen der Auswertung in AFileName; ohne Unterdrückung eine Zeile, die das sagt.</summary>
function SuppressionRows(const AFileName: string): TArray<string>;
var
  mRow: TAtlasSuppressionRow;
begin
  Result := nil;
  for mRow in TAtlasBaselineInfo.Suppressions(TFile.ReadAllText(AFileName, TEncoding.UTF8)) do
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

class function TAtlasIdeRulesMaintenance.Suppressions: TArray<string>;
var
  mOutputFile, mOutput, mError: string;
begin
  if (CurrentProject = '') or not Assigned(FServices.RunTool) then
  begin
    Result := [TAtlasStrings.Text(TAtlasTextId.ProjectSettingsNoProject)];
    Exit;
  end;
  mOutputFile := TPath.GetTempFileName;
  try
    mError := FServices.RunTool(Format(cCheckArgs, [CurrentProject,
      Format(cSuppressionArgs, [mOutputFile])]), mOutput);
    if mError <> '' then
    begin
      Result := [mError];
    end
    else
    begin
      Result := SuppressionRows(mOutputFile);
    end;
  finally
    if FileExists(mOutputFile) then
    begin
      TFile.Delete(mOutputFile);
    end;
  end;
end;

end.
