/// <summary>Projektdateien eines Ordners und die DUnitX-Testprojekte darunter (#69).</summary>
/// <remarks>
/// Gemeinsame Grundlage der MCP-Werkzeuge und der Auswirkungsanalyse: Projekte lesen, ohne an einer kaputten Datei zu
/// scheitern, und das Testprojekt am Programmtext erkennen.</remarks>
unit Atlas.Common.Testing.TestProjects;

interface

uses
  Atlas.Common.Projects.Contract,
  Atlas.Common.Documents.Contract;

type
  /// <summary>Projekte unter einem Ordner und welche davon Testprojekte sind.</summary>
  TTestProjects = record
  public
    /// <summary>Projektdatei ohne Ausnahme auswerten; False, wenn sie nicht lesbar ist.</summary>
    class function Load(const AFileName, AConfiguration, APlatform: string; const AEncodings: IFileEncodings;
      out AInfo: TProjectInfo): Boolean; static;
    /// <summary>DUnitX-Testprojekt: Die Hauptdatei verwendet DUnitX.TestFramework (#69).</summary>
    class function IsTestProject(const AFileName: string; const AEncodings: IFileEncodings): Boolean; static;
    /// <summary>Projektdateien unter ARoot ohne Sicherungsordner der IDE.</summary>
    class function FilesUnder(const ARoot: string): TArray<string>; static;
    /// <summary>Text der Hauptdatei des Testprojekts AProject (.dproj oder .dpr, relativ zu ARoot; '' = das erste
    /// DUnitX-Projekt unter ARoot); '' ohne.</summary>
    class function ProgramText(const AProject, ARoot: string; const AEncodings: IFileEncodings): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Projects.DprojReader,
  Atlas.Text.DUnitX,
  Atlas.Text.Files,
  Atlas.Text.Lines;

{ TTestProjects }

class function TTestProjects.Load(const AFileName, AConfiguration, APlatform: string;
  const AEncodings: IFileEncodings; out AInfo: TProjectInfo): Boolean;
var
  mOptions: TDprojOptions;
begin
  mOptions := Default(TDprojOptions);
  mOptions.Config := AConfiguration;
  mOptions.Platform := APlatform;
  mOptions.FileExists :=
    function(APath: string): Boolean
    begin
      Result := FileExists(APath);
    end;
  try
    AInfo := TDprojReader.Load(AFileName, mOptions, AEncodings);
    Result := True;
  except
    on E: Exception do
    begin
      if not (TTextFiles.IsFileError(E) or (E is EFileEncodingError) or (E is EProjectError)) then
      begin
        raise;
      end;
      AInfo := Default(TProjectInfo);
      Result := False;
    end;
  end;
end;

class function TTestProjects.IsTestProject(const AFileName: string; const AEncodings: IFileEncodings): Boolean;
var
  mInfo: TProjectInfo;
  mText: string;
begin
  Result := Load(AFileName, '', '', AEncodings, mInfo) and (mInfo.MainSource <> '') and
    TFileEncoding.TryLoadText(mInfo.MainSource, AEncodings, mText) and
    TDUnitXSource.UsesDUnitX(TTextLines.SplitLines(mText));
end;

class function TTestProjects.FilesUnder(const ARoot: string): TArray<string>;
var
  mFileName: string;
begin
  Result := nil;
  if (ARoot = '') or not TDirectory.Exists(ARoot) then
  begin
    Exit;
  end;
  for mFileName in TDirectory.GetFiles(ARoot, '*.dproj', TSearchOption.soAllDirectories) do
  begin
    if not ContainsText(mFileName, '\__history\') and not ContainsText(mFileName, '\__recovery\') then
    begin
      Result := Result + [mFileName];
    end;
  end;
end;

/// <summary>Das erste DUnitX-Projekt unter ARoot; '' ohne.</summary>
function FirstTestProject(const ARoot: string; const AEncodings: IFileEncodings): string;
var
  mCandidate: string;
begin
  for mCandidate in TTestProjects.FilesUnder(ARoot) do
  begin
    if TTestProjects.IsTestProject(mCandidate, AEncodings) then
    begin
      Exit(mCandidate);
    end;
  end;
  Result := '';
end;

class function TTestProjects.ProgramText(const AProject, ARoot: string;
  const AEncodings: IFileEncodings): string;
var
  mProject: string;
  mInfo: TProjectInfo;
begin
  Result := '';
  mProject := AProject;
  if (mProject <> '') and not TPath.IsPathRooted(mProject) then
  begin
    mProject := TPath.Combine(ARoot, mProject);
  end;
  if mProject = '' then
  begin
    mProject := FirstTestProject(ARoot, AEncodings);
  end;
  if mProject = '' then
  begin
    Exit;
  end;
  if FileExists(ChangeFileExt(mProject, '.dproj')) and Load(ChangeFileExt(mProject, '.dproj'), '', '',
    AEncodings, mInfo) and (mInfo.MainSource <> '') then
  begin
    mProject := mInfo.MainSource;
  end
  else
  begin
    mProject := ChangeFileExt(mProject, '.dpr');
  end;
  if not TFileEncoding.TryLoadText(mProject, AEncodings, Result) then
  begin
    Result := '';
  end;
end;

end.
