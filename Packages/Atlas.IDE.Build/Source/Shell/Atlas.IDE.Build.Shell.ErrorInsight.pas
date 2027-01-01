/// <summary>Falsche Error-Insight-Meldungen erkennen in der IDE: setzt die Dienste des Vergleichs aus Base und Open
/// Tools API zusammen.</summary>
/// <remarks>
/// Falsche Error-Insight-Meldungen erkennen (#567) in der IDE: setzt die Dienste des Vergleichs
/// (Atlas.IDE.Build.ErrorInsight.Hosting.Service) mit allem zusammen, was nur die IDE kann:
/// - Lesen: die Fehler der Error Insight in den offenen Dateien des Projekts über Base (TAtlasIdeErrorSource, die
///   Quelle von problems.ideErrors: Open Tools API IOTAModuleErrors des Moduls Prüfregeln, mit der Pause bei zu langem
///   Abruf). Vorab geprüft: Error Insight lässt sich über IOTAModuleErrors.GetErrors lesen (Zeile, Spalte, Text,
///   Severity je Fehler); das Fenster „Atlas-Prüfung“ zeigt diese Fehler seit #1819 als Quelle „IDE“.
/// - Springen, Statusfeld, Meldungsansicht, aktives Projekt.
/// - Error Insight schalten: der Wert der IDE in der Registry (TAtlasIdeStructureSwitch, #625), wirksam ab dem nächsten
///   Start der IDE; Zurückschalten stellt den Wert wieder her.
/// - Einstellungen: build.errorInsightCheck und der Merker, dass das Angebot gemacht ist.
/// Dazu meldet der Teil den Hörer auf beendete Compilerläufe über den Scope des Moduls an; mit dem Teil wird er wieder
/// gelöst (Regel 4). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.ErrorInsight;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasBuildShellErrorInsight = class
  public
    /// <summary>Dienste und Hörer anmelden; AScope bindet den Hörer an das Modul.</summary>
    class procedure Start(const AScope: IAtlasModuleScope); static;
    /// <summary>Hörer lösen, das Statusfeld entfernen und die Dienste zurücknehmen.</summary>
    class procedure Stop; static;
    /// <summary>Sind die Dienste übernommen?</summary>
    class function Started: Boolean; static;
    /// <summary>Befehl „Error Insight: unbestätigte Fehler …“.</summary>
    class procedure Show; static;
    /// <summary>Einstellung build.errorInsightCheck geändert: Statusfeld neu setzen bzw. entfernen.</summary>
    class procedure ApplySettings; static;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  System.Math,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.ErrorInsight.Contract.Verdict,
  Atlas.Plugin.Build.FinishedDeferral,
  Atlas.Plugin.Build.FinishedListener,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Problems.IdeErrors,
  Atlas.ToolsApi.Editor.StructureSwitch,
  Atlas.ToolsApi.Files.DirtyExport,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Build.ErrorInsight.Contract,
  Atlas.IDE.Build.ErrorInsight.Hosting.Service,
  Atlas.IDE.Build.Shell.Settings;

const
  cStatusId = 'atlas.errorInsight';

var
  GRegistration: IAtlasRegistration;
  /// <summary>Dienst des Fensters; nil, solange der Teil nicht läuft.</summary>
  GService: IAtlasErrorInsightService;

procedure HostMessage(AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

/// <summary>Zur Stelle des Fehlers (1-basiert in der Meldung, 0-basiert für den Editor).</summary>
procedure JumpTo(const AFileName: string; ALine, AColumn: Integer);
begin
  TAtlasIdeNavigation.GoToLocation(AFileName, Max(0, ALine - 1), Max(0, AColumn - 1));
end;

/// <summary>Gehört die offene Datei zum Projekt und ist sie ein Quelltext (Unit, Programm, Package)?</summary>
function BelongsTo(const AFileName, AProject: string): Boolean;
var
  mExtension: string;
begin
  mExtension := ExtractFileExt(AFileName);
  Result := (SameText(mExtension, '.pas') or SameText(mExtension, '.dpr') or SameText(mExtension, '.dpk')) and
    SameText(TAtlasIdeFiles.ProjectOfFile(AFileName), AProject);
end;

/// <summary>Fehler der Error Insight einer Datei als Fehler im Sinn des Vergleichs; nur Fehler, nicht Warnungen.
/// </summary>
function ErrorsOf(const AFileName: string; const AProblems: TArray<TAtlasProblem>): TArray<TAtlasInsightError>;
var
  mProblem: TAtlasProblem;
  mError: TAtlasInsightError;
begin
  Result := nil;
  for mProblem in AProblems do
  begin
    if mProblem.Severity = TAtlasProblemSeverity.Error then
    begin
      mError := Default(TAtlasInsightError);
      mError.FileName := AFileName;
      mError.Line := mProblem.StartLine + 1;
      mError.Column := mProblem.StartCharacter + 1;
      mError.Text := mProblem.Message;
      Result := Result + [mError];
    end;
  end;
end;

/// <summary>Fehler der Error Insight in den offenen Dateien des Projekts. False, wenn die Quelle aus ist oder keine
/// der offenen Dateien des Projekts Auskunft gab; ohne offene Datei des Projekts gibt es nichts zu vergleichen.
/// </summary>
function ReadInsight(const AProject: string; out AErrors: TArray<TAtlasInsightError>): Boolean;
var
  mFile: string;
  mProblems: TArray<TAtlasProblem>;
  mCandidates: Integer;
  mAnswered: Integer;
begin
  AErrors := nil;
  Result := False;
  if not TAtlasIdeErrorSource.Enabled then
  begin
    Exit;
  end;
  mCandidates := 0;
  mAnswered := 0;
  for mFile in TAtlasDirtyExport.OpenFiles do
  begin
    if not BelongsTo(mFile, AProject) then
    begin
      Continue;
    end;
    Inc(mCandidates);
    if TAtlasIdeErrorSource.Query(mFile, HostMessage, mProblems) then
    begin
      Inc(mAnswered);
      AErrors := AErrors + ErrorsOf(mFile, mProblems);
    end;
  end;
  Result := (mCandidates = 0) or (mAnswered > 0);
end;

procedure ShowField(const AText, AHint: string);
begin
  if AText = '' then
  begin
    TAtlasIdeHost.SetStatusExtra(cStatusId, '');
    Exit;
  end;
  TAtlasIdeHost.SetStatusField(cStatusId, AText, AHint,
    procedure(APoint: TPoint)
    begin
      if GService <> nil then
      begin
        GService.Execute;
      end;
    end);
end;

/// <summary>Der Merker „Angebot gemacht“ in die Einstellungen (Zustand, nicht in den Optionen sichtbar).</summary>
procedure RememberOffered;
var
  mSettings: TAtlasBuildShellValues;
begin
  mSettings := TAtlasBuildShellSettings.Stored;
  mSettings.BuildErrorInsightOffered := True;
  TAtlasBuildShellSettings.Update(mSettings);
end;

/// <summary>Reicht das Ende eines Compilerlaufs an den Dienst; nach dem Abmelden ohne Wirkung.</summary>
procedure Evaluate(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
  ASucceeded: Boolean);
begin
  if GService <> nil then
  begin
    GService.Evaluate(AMessages, AProject, ASucceeded);
  end;
end;

{ TAtlasBuildShellErrorInsight }

class procedure TAtlasBuildShellErrorInsight.Start(const AScope: IAtlasModuleScope);
var
  mServices: TAtlasErrorInsightServices;
  mSink: TAtlasCompileFinishedSink;
  mTarget: TAtlasCompileFinishedSink;
  mListener: IAtlasCompileFinishedListener;
begin
  mServices := Default(TAtlasErrorInsightServices);
  mServices.Read := ReadInsight;
  mServices.Jump := JumpTo;
  mServices.ShowStatus := ShowField;
  mServices.InsightOn :=
    function: Boolean
    begin
      Result := TAtlasIdeStructureSwitch.ErrorInsight;
    end;
  mServices.SetInsight :=
    function(AEnabled: Boolean): Boolean
    begin
      Result := TAtlasIdeStructureSwitch.SetErrorInsight(AEnabled);
    end;
  mServices.Enabled :=
    function: Boolean
    begin
      Result := TAtlasBuildShellSettings.Current.BuildErrorInsightCheck;
    end;
  mServices.Offered :=
    function: Boolean
    begin
      Result := TAtlasBuildShellSettings.Current.BuildErrorInsightOffered;
    end;
  mServices.MarkOffered := RememberOffered;
  mServices.ActiveProject :=
    function: string
    begin
      Result := TAtlasIdeFiles.ActiveProjectFile;
    end;
  mServices.Message := HostMessage;
  GService := TAtlasErrorInsightService.Create(mServices);
  // Erst in Variablen: direkt als Argument übergeben würde das Objekt nie freigegeben.
  mTarget := Evaluate;
  mSink := TAtlasCompileFinishedDeferral.Wrap(TAtlasFeature.Build, mTarget);
  mListener := TAtlasCompileFinishedForwarder.Create(mSink);
  GRegistration := AScope.Provide(IAtlasCompileFinishedListener, mListener);
end;

class procedure TAtlasBuildShellErrorInsight.Stop;
begin
  if GRegistration <> nil then
  begin
    GRegistration.Revoke;
  end;
  GRegistration := nil;
  if GService <> nil then
  begin
    GService.Close;
    GService := nil;
  end;
end;

class function TAtlasBuildShellErrorInsight.Started: Boolean;
begin
  Result := GService <> nil;
end;

class procedure TAtlasBuildShellErrorInsight.Show;
begin
  if GService <> nil then
  begin
    GService.Execute;
  end;
end;

class procedure TAtlasBuildShellErrorInsight.ApplySettings;
begin
  if GService <> nil then
  begin
    GService.SettingsChanged;
  end;
end;

end.
