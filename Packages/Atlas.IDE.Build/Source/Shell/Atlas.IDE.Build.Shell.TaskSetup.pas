/// <summary>Projektaufgaben einrichten in der IDE: verbindet den Kern mit Platte, Projektgruppe und Dialog.</summary>
/// <remarks>
/// Projektaufgaben einrichten (#2298) in der IDE: verbindet den Kern (Atlas.IDE.Build.Tasks.Providers.Setup, ohne VCL)
/// mit der Platte, der Projektgruppe der IDE und dem Dialog (Atlas.IDE.Build.Tasks.Hosting.SetupDialog).
/// - Offered: Gibt es für das Projekt noch keine Aufgabe, die Suche aber Vorschläge? Die Willkommensseite fragt bei
///   jedem Neuaufbau; die Antwort bleibt je Projekt 30 Sekunden stehen, damit nicht jedes Mal Ordner und
///   CI-Dateien gelesen werden, und gilt nur bei taskRunner.suggestSetup.
/// - Run: Dialog zeigen, die gewählten Aufgaben in die atlas.json schreiben und das Ergebnis in der Meldungsansicht
///   (Gruppe Atlas) melden.
/// Geschrieben wird in der Kodierung der vorhandenen Datei (BOM, UTF-16, ANSI wie sie ist); eine neue atlas.json ist
/// UTF-8 ohne BOM. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.TaskSetup;

interface

type
  TAtlasBuildShellTaskSetup = class
  public
    /// <summary>Hat AProject keine Projektaufgabe und fände die Suche Vorschläge (und ist die Einrichtung
    /// angeboten)?</summary>
    class function Offered(const AProject: string): Boolean; static;
    /// <summary>Dialog für AProject zeigen; False mit Grund, wenn er nicht geöffnet werden konnte (kein Projekt,
    /// Aufgaben aus, nichts gefunden). Abbrechen im Dialog ist kein Fehler.</summary>
    class function Run(const AProject: string; out AReason: string): Boolean; static;
    /// <summary>Gemerkte Antworten von Offered verwerfen (nach dem Schreiben, bei geänderten Einstellungen).</summary>
    class procedure Forget; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Generics.Collections,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Files.TextFile,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Build.Tasks.Contract.Setup,
  Atlas.IDE.Build.Tasks.Providers.Setup,
  Atlas.IDE.Build.Tasks.Hosting.SetupTexts,
  Atlas.IDE.Build.Tasks.Hosting.SetupDialog,
  Atlas.IDE.Build.Shell.Tasks;

const
  /// <summary>So lange gilt eine gemerkte Antwort von Offered.</summary>
  cOfferedMs = 30000;

type
  /// <summary>Gemerkte Antwort von Offered für ein Projekt.</summary>
  TOffered = record
    Project: string;
    Stamp: UInt64;
    Value: Boolean;
  end;

  /// <summary>Dateizugriff der Einrichtung auf der Platte. Eine gelesene Datei behält beim Schreiben ihre
  /// Kodierung.</summary>
  TDisk = class
  private
    FRead: TDictionary<string, TAtlasTextFileContent>;
  public
    constructor Create;
    destructor Destroy; override;
    function ListFiles(const AFolder, AMask: string): TArray<string>;
    function ReadText(const AFileName: string; out AText: string): Boolean;
    function WriteText(const AFileName, AText: string; out AError: string): Boolean;
    function Files: TAtlasTaskSetupFiles;
  end;

var
  GOffered: TArray<TOffered>;

{ TDisk }

constructor TDisk.Create;
begin
  inherited Create;
  FRead := TDictionary<string, TAtlasTextFileContent>.Create;
end;

destructor TDisk.Destroy;
begin
  FRead.Free;
  inherited Destroy;
end;

function TDisk.ListFiles(const AFolder, AMask: string): TArray<string>;
var
  mPath: string;
begin
  Result := nil;
  if (AFolder = '') or not TDirectory.Exists(AFolder) then
  begin
    Exit;
  end;
  try
    for mPath in TDirectory.GetFiles(AFolder, AMask) do
    begin
      Result := Result + [ExtractFileName(mPath)];
    end;
  except
    on EInOutError do
    begin
      Result := nil;
    end;
    on EArgumentException do
    begin
      Result := nil;
    end;
  end;
end;

function TDisk.ReadText(const AFileName: string; out AText: string): Boolean;
var
  mContent: TAtlasTextFileContent;
begin
  AText := '';
  Result := False;
  try
    mContent := TAtlasTextFile.Load(AFileName);
  except
    on E: Exception do
    begin
      if not TAtlasTextFile.IsReadError(E) then
      begin
        raise;
      end;
      Exit;
    end;
  end;
  FRead.AddOrSetValue(AFileName, mContent);
  AText := mContent.Text;
  Result := True;
end;

function TDisk.WriteText(const AFileName, AText: string; out AError: string): Boolean;
var
  mContent: TAtlasTextFileContent;
begin
  AError := '';
  // Eine gelesene Datei behält ihre Kodierung; eine neue ist UTF-8 ohne BOM.
  if not FRead.TryGetValue(AFileName, mContent) then
  begin
    mContent := Default(TAtlasTextFileContent);
    mContent.Encoding := TAtlasTextEncoding.Utf8;
  end;
  mContent.Text := AText;
  try
    TAtlasTextFile.Save(AFileName, mContent);
    Result := True;
  except
    on E: Exception do
    begin
      if not TAtlasTextFile.IsReadError(E) then
      begin
        raise;
      end;
      AError := E.Message;
      Result := False;
    end;
  end;
end;

function TDisk.Files: TAtlasTaskSetupFiles;
begin
  Result := Default(TAtlasTaskSetupFiles);
  Result.ListFiles := ListFiles;
  Result.ReadText := ReadText;
  Result.WriteText := WriteText;
  Result.FileExists :=
    function(const AFileName: string): Boolean
    begin
      Result := TFile.Exists(AFileName);
    end;
end;

{ Hilfen }

/// <summary>Läuft der Läufer der Projektaufgaben (Teil Tasks an, tasks.enabled)?</summary>
function TasksAvailable: Boolean;
begin
  Result := TAtlasSettings.Current.TasksEnabled and (TAtlasBuildShellTasks.Current <> nil);
end;

function ScanOf(const ASetup: IAtlasTaskSetup; const AProject: string;
  const AFiles: TAtlasTaskSetupFiles): TAtlasTaskSetupPlan;
begin
  Result := ASetup.Scan(AProject, TAtlasIdeFiles.GroupOfProject(AProject),
    TAtlasBuildShellTasks.Current.TaskNamesOf(AProject), AFiles);
end;

function IndexOfOffered(const AProject: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(GOffered) do
  begin
    if SameText(GOffered[mIndex].Project, AProject) then
    begin
      Result := mIndex;
      Exit;
    end;
  end;
end;

procedure RememberOffered(const AProject: string; AValue: Boolean);
var
  mIndex: Integer;
begin
  mIndex := IndexOfOffered(AProject);
  if mIndex < 0 then
  begin
    SetLength(GOffered, Length(GOffered) + 1);
    mIndex := High(GOffered);
  end;
  GOffered[mIndex].Project := AProject;
  GOffered[mIndex].Stamp := TThread.GetTickCount64;
  GOffered[mIndex].Value := AValue;
end;

function ComputeOffered(const AProject: string): Boolean;
var
  mDisk: TDisk;
  mSetup: IAtlasTaskSetup;
begin
  mSetup := TAtlasTaskSetup.Create;
  mDisk := TDisk.Create;
  try
    Result := mSetup.Offered(ScanOf(mSetup, AProject, mDisk.Files));
  finally
    mDisk.Free;
  end;
end;

{ TAtlasBuildShellTaskSetup }

class function TAtlasBuildShellTaskSetup.Offered(const AProject: string): Boolean;
var
  mIndex: Integer;
  mValue: Boolean;
begin
  Result := False;
  if (AProject = '') or not TasksAvailable or not TAtlasSettings.Current.TasksSuggestSetup then
  begin
    Exit;
  end;
  mIndex := IndexOfOffered(AProject);
  if (mIndex >= 0) and (TThread.GetTickCount64 - GOffered[mIndex].Stamp < cOfferedMs) then
  begin
    Result := GOffered[mIndex].Value;
    Exit;
  end;
  mValue := False;
  TAtlasGuard.Run(TAtlasFeature.Tasks,
    procedure
    begin
      mValue := ComputeOffered(AProject);
    end);
  RememberOffered(AProject, mValue);
  Result := mValue;
end;

class function TAtlasBuildShellTaskSetup.Run(const AProject: string; out AReason: string): Boolean;
var
  mDisk: TDisk;
  mFiles: TAtlasTaskSetupFiles;
  mPlan: TAtlasTaskSetupPlan;
  mSetup: IAtlasTaskSetup;
  mModel: IAtlasTaskSetupModel;
  mResult: TAtlasTaskSetupResult;
  mWritten: Boolean;
begin
  AReason := '';
  if AProject = '' then
  begin
    AReason := TAtlasTaskSetupTexts.Text(TAtlasTaskSetupTextId.NoProject);
    Exit(False);
  end;
  if not TasksAvailable then
  begin
    AReason := TAtlasTaskSetupTexts.Text(TAtlasTaskSetupTextId.TasksOff);
    Exit(False);
  end;
  mWritten := False;
  mResult := Default(TAtlasTaskSetupResult);
  mSetup := TAtlasTaskSetup.Create;
  mDisk := TDisk.Create;
  try
    mFiles := mDisk.Files;
    mPlan := ScanOf(mSetup, AProject, mFiles);
    if Length(mPlan.Candidates) = 0 then
    begin
      AReason := TAtlasTaskSetupTexts.Fmt(TAtlasTaskSetupTextId.NoCandidates, [mPlan.Root]);
      Exit(False);
    end;
    if mPlan.NewCount = 0 then
    begin
      AReason := TAtlasTaskSetupTexts.Text(TAtlasTaskSetupTextId.NothingNew);
      Exit(False);
    end;
    mModel := mSetup.NewModel(mPlan);
    if TAtlasTaskSetupDialog.Execute(mModel, TAtlasTaskSetupTexts.ForDialog(mPlan.Targets, mSetup),
      TAtlasTaskSetupTexts.Fmt(TAtlasTaskSetupTextId.Title, [ExtractFileName(mPlan.Targets[0].Beside)]),
      TAtlasTaskSetupTexts.FoundIn(mSetup.Locations(mPlan.Candidates))) then
    begin
      mResult := mSetup.Apply(mPlan, mModel.Target, mModel.Selected, mModel.BeforeBuildWarn, mFiles);
      mWritten := True;
    end;
  finally
    mDisk.Free;
  end;
  Result := True;
  if mWritten then
  begin
    Forget;
    TAtlasBuildShellTasks.Announce(TAtlasTaskSetupTexts.ResultLine(mResult), not mResult.Succeeded);
  end;
end;

class procedure TAtlasBuildShellTaskSetup.Forget;
begin
  GOffered := nil;
end;

end.
