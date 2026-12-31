/// <summary>Testprojekte der Projektgruppe finden und bei mehreren eines wählen.</summary>
/// <remarks>
/// Testprojekte der Projektgruppe finden und bei mehreren wählen (#69, #585):
/// Ein Projekt ist ein Testprojekt, wenn seine Hauptdatei DUnitX.TestFramework
/// verwendet. Bei mehreren Kandidaten fragt Atlas einmal in einem
/// Palettenfenster und merkt sich die Wahl für genau diese Kandidaten
/// (Atlas.IDE.Tests.Testing.Internals.ProjectChoice). Aus Atlas.IDE.Tests.Testing.Internals.Runner gelöst; der
/// Läufer hält nur den Zustand der Läufe. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.Projects;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tests.Testing.Internals.Run;

type
  /// <summary>Das gefundene bzw. gewählte Testprojekt (.dproj).</summary>
  TAtlasTestsProjectProc = reference to procedure(const AProject: string);
  /// <summary>Zeile in der Meldungsansicht.</summary>
  TAtlasTestsSayProc = reference to procedure(const AText: string);

  TAtlasIdeTestProjects = class
  private
    /// <summary>Datei der gemerkten Wahl unter %LOCALAPPDATA%\Atlas.</summary>
    class function ChoiceFile: string; static;
    /// <summary>Wahl AChosen aus AFiles merken und AThen mit dem Projekt rufen; ohne offenes Projekt eine Meldung.
    /// </summary>
    class procedure Apply(const AFiles: TArray<string>; AChosen: Integer; const ASay: TAtlasTestsSayProc;
      const AThen: TAtlasTestsProjectProc); static;
  public
    /// <summary>Ist AProject (.dproj) ein Testprojekt (Hauptdatei mit DUnitX.TestFramework)?</summary>
    class function IsTestProject(const AProject: string): Boolean; static;
    /// <summary>Offenes Testprojekt, das AFileName ist oder enthält; '' ohne.</summary>
    class function ProjectByFile(const AFileName: string): string; static;
    /// <summary>Testprojekte der Projektgruppe, die AFileName enthalten (AFileName '' = alle).</summary>
    class function TestProjects(const AFileName: string): TArray<string>; static;
    /// <summary>Ein Kandidat bzw. gemerkte Wahl: gleich AThen; sonst fragen und merken. Nach dem Fragen nur,
    /// solange AAlive True liefert.</summary>
    class procedure Choose(const ACandidates: TArray<string>; const AAlive: TFunc<Boolean>;
      const ASay: TAtlasTestsSayProc; const AThen: TAtlasTestsProjectProc); static;
    /// <summary>Testprojekt zu AFileName ohne Frage (Lauf im Hintergrund, #1775): das einzige bzw. die gemerkte
    /// Wahl; '' ohne oder wenn noch nie gewählt wurde.</summary>
    class function Known(const AFileName: string): string; static;
    /// <summary>Datei der Unit AUnitName im Testprojekt AProjectFile; '' ohne.</summary>
    class function UnitFileOf(const AProjectFile, AUnitName: string): string; static;
    /// <summary>UnitFileOf für das Testprojekt AProjectFile als Rückruf (TAtlasTestRun.Failures, Stempel).</summary>
    class function UnitFiles(const AProjectFile: string): TAtlasTestUnitFile; static;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Plugin.Files.DataFile,
  Atlas.IDE.Tests.Testing.Internals.ProjectChoice,
  Atlas.IDE.Tests.Testing.Internals.Texts,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Tests.Testing.Contract.Ide,
  Atlas.IDE.Tests.Testing.Internals.Host,
  Atlas.Text.AppData;

{ TAtlasIdeTestProjects }

class function TAtlasIdeTestProjects.ChoiceFile: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'),
    TAtlasTestProjectChoices.cFileName);
end;

class procedure TAtlasIdeTestProjects.Apply(const AFiles: TArray<string>; AChosen: Integer;
  const ASay: TAtlasTestsSayProc; const AThen: TAtlasTestsProjectProc);
var
  mProject: string;
  mStored: TArray<TAtlasTestProjectChoice>;
begin
  // Das Projekt kann inzwischen geschlossen sein.
  mProject := ProjectByFile(AFiles[AChosen]);
  if mProject = '' then
  begin
    ASay(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsNoProject));
    Exit;
  end;
  // Gesperrt gelesene Datei nicht mit dieser einen Wahl überschreiben.
  if TAtlasDataFile.Writable(TAtlasTestProjectChoices.Load(ChoiceFile, mStored)) then
  begin
    TAtlasTestProjectChoices.Remember(mStored, AFiles, mProject);
    if not TAtlasTestProjectChoices.Save(ChoiceFile, mStored) then
    begin
      ASay(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsChoiceSaveFailed));
    end;
  end
  else
  begin
    ASay(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsChoiceSaveFailed));
  end;
  AThen(mProject);
end;

class function TAtlasIdeTestProjects.IsTestProject(const AProject: string): Boolean;
var
  mLines: TArray<string>;
begin
  Result := (AProject <> '') and TAtlasIdeFiles.ReadLines(ChangeFileExt(AProject, '.dpr'), mLines) and
    TAtlasTestRun.IsTestProgram(mLines);
end;

class function TAtlasIdeTestProjects.ProjectByFile(const AFileName: string): string;
var
  mIde: IAtlasTestsIde;
  mProject: string;
begin
  mIde := TAtlasTestsHost.Ide;
  for mProject in mIde.GroupProjects do
  begin
    if mIde.ProjectContains(mProject, AFileName) and IsTestProject(mProject) then
    begin
      Exit(mProject);
    end;
  end;
  Result := '';
end;

class function TAtlasIdeTestProjects.TestProjects(const AFileName: string): TArray<string>;
var
  mIde: IAtlasTestsIde;
  mProject: string;
begin
  Result := nil;
  mIde := TAtlasTestsHost.Ide;
  for mProject in mIde.GroupProjects do
  begin
    if ((AFileName = '') or mIde.ProjectContains(mProject, AFileName)) and IsTestProject(mProject) then
    begin
      Result := Result + [mProject];
    end;
  end;
end;

class procedure TAtlasIdeTestProjects.Choose(const ACandidates: TArray<string>; const AAlive: TFunc<Boolean>;
  const ASay: TAtlasTestsSayProc; const AThen: TAtlasTestsProjectProc);
var
  mIndex: Integer;
  mFiles: TArray<string>;
  mAlive: TFunc<Boolean>;
  mSay: TAtlasTestsSayProc;
  mThen: TAtlasTestsProjectProc;
begin
  mIndex := TAtlasTestProjectChoices.Pick(TAtlasTestProjectChoices.Load(ChoiceFile), ACandidates);
  if mIndex >= 0 then
  begin
    AThen(ACandidates[mIndex]);
    Exit;
  end;
  // Einmal fragen; die Wahl gilt danach für genau diese Kandidaten.
  mFiles := ACandidates;
  mAlive := AAlive;
  mSay := ASay;
  mThen := AThen;
  TAtlasTestsHost.Ide.ChooseFile(mFiles, TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsChooseProject),
    TAtlasTestsHost.PopupArea,
    procedure(AChosen: Integer)
    begin
      if mAlive() then
      begin
        Apply(mFiles, AChosen, mSay, mThen);
      end;
    end);
end;

class function TAtlasIdeTestProjects.Known(const AFileName: string): string;
var
  mFound: TArray<string>;
  mIndex: Integer;
begin
  Result := '';
  mFound := TestProjects(AFileName);
  mIndex := TAtlasTestProjectChoices.Pick(TAtlasTestProjectChoices.Load(ChoiceFile), mFound);
  if mIndex >= 0 then
  begin
    Result := mFound[mIndex];
  end;
end;

class function TAtlasIdeTestProjects.UnitFiles(const AProjectFile: string): TAtlasTestUnitFile;
var
  mProjectFile: string;
begin
  mProjectFile := AProjectFile;
  Result :=
    function(const AUnitName: string): string
    begin
      Result := UnitFileOf(mProjectFile, AUnitName);
    end;
end;

class function TAtlasIdeTestProjects.UnitFileOf(const AProjectFile, AUnitName: string): string;
var
  mFileName: string;
begin
  for mFileName in TAtlasTestsHost.Ide.ModuleFiles(ProjectByFile(AProjectFile)) do
  begin
    if TAtlasTestRun.IsUnitFile(mFileName, AUnitName) then
    begin
      Exit(mFileName);
    end;
  end;
  // Nicht im Projekt eingetragen: neben der .dproj.
  Result := '';
  mFileName := TPath.Combine(ExtractFileDir(AProjectFile), AUnitName + '.pas');
  if FileExists(mFileName) then
  begin
    Result := mFileName;
  end;
end;

end.
