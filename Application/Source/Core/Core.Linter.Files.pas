/// <summary>Dateien des Linter-Modus: .dproj, Ordner oder einzelne Datei als Ziel.</summary>
/// <remarks>
/// Host-Rolle Core: Dateien des Linter-Modus (#95). Ziel ist eine .dproj (Hauptdatei und Units des Projekts,
/// mit deren Symbolen und Suchpfaden für $I, #860), ein Ordner (alle .pas, .dpr, .dpk darunter) oder eine Datei.
/// </remarks>
unit Core.Linter.Files;

interface

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Projects.Contract.Group,
  Atlas.Common.Projects.DprojReader,
  Atlas.Common.Projects.PackageReader,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Documents.Contract;

type
  TLinterFiles = class
  public
    /// <summary>.pas, .dpr oder .dpk?</summary>
    class function IsSourceFile(const AFileName: string): Boolean; static;
    /// <summary>Endung einer Berichtsdatei erlaubt (.md, .html, .htm, .json)?</summary>
    class function IsReportFile(const AFileName: string): Boolean; static;
    /// <summary>Symbole und Include-Dateien der Prüfung (#860): ADefines und die Suchpfade des Projekts; AReadText
    /// liest die Include-Dateien, etwa aus dem Editor (#2585), nil = von der Platte.</summary>
    class function SourcesOf(const ADefines, AIncludePaths: TArray<string>; const AReadText: TProjectReadText):
      TPascalSourceFunc; static;
    /// <summary>SourcesOf mit Includes von der Platte; AEncodings: Vorgabe-Codepage je Ordner.</summary>
    class function DiskSourcesOf(const ADefines, AIncludePaths: TArray<string>; const AEncodings: IFileEncodings):
      TPascalSourceFunc; static;
    /// <summary>Dateien von ATarget; ARoot ist der Ordner, zu dem die Pfade relativ sind. AVersions nennt die
    /// installierten Delphi-Versionen (TCoreLinterHost.InstalledVersions).</summary>
    class function Collect(const ATarget: string; const ASettings: TServerSettings;
      const AVersions: TFunc<TArray<string>>; const AEncodings: IFileEncodings; out ARoot: string;
      out ASources: TPascalSourceFunc): TArray<string>; static;
    /// <summary>Formulare, Includes und Projektdateien von ATarget mit ungelösten Merge-Konflikten (#1892): bei einem
    /// Ordner alle darunter, bei einer .dproj die neben ihren Quelltexten AFiles; nil bei einer einzelnen Datei.
    /// </summary>
    class function ConflictFiles(const ATarget: string; const AFiles: TArray<string>;
      const AEncodings: IFileEncodings): TArray<string>; static;
    /// <summary>Lesbares Projekt mit Konfiguration und Plattform aus ASettings.</summary>
    class function DprojOptionsOf(const ASettings: TServerSettings): TDprojOptions; static;
    /// <summary>Hauptdatei (.dpr) der .dproj AProject; '' ohne.</summary>
    class function MainSourceOf(const AProject: string; const ASettings: TServerSettings;
      const AEncodings: IFileEncodings): string; static;
    /// <summary>Die .dpk unter AFiles, damit Regeln wissen, welche Unit zu einem Package gehört (#943).</summary>
    class function Packages(const AFiles: TArray<string>; const AEncodings: IFileEncodings): TArray<TPackageSource>;
      static;
    /// <summary>Quelltexte der Programme (.dpr) für die CreateForm-Reihenfolge (form-access-before-create, #956).
    /// </summary>
    class function Programs(const AFiles: TArray<string>; const AEncodings: IFileEncodings): TArray<string>; static;
    /// <summary>Text von AFileName in seiner Kodierung; False, wenn er nicht lesbar ist.</summary>
    class function ReadText(const AFileName: string; const AEncodings: IFileEncodings; out AText: string): Boolean;
      static;
    /// <summary>Pfad von AFileName für die Regeln: relativ zum Konfigurationsordner AConfigRoot, wie es
    /// TRuleContext.RelativePath verlangt (Ausschlüsse, Feature-Wurzeln). Liegt die Datei nicht darunter
    /// oder fehlt AConfigRoot: AFallback.</summary>
    class function RulePathOf(const AConfigRoot, AFileName, AFallback: string): string; static;
    /// <summary>Index nur aus AFiles (keine Bibliothek), mit ihren Symbolen; Fehler je Datei auf stderr.</summary>
    class function IndexOf(const AFiles: TArray<string>; const ASources: TPascalSourceFunc;
      const AEncodings: IFileEncodings): ISymbolIndex; static;
  end;

implementation

uses
  Atlas.Common.Projects.Contract,
  System.IOUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.ConflictFiles,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Projects.DelphiVersions,
  Atlas.Common.Index.ProjectFiles,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.Preprocessor,
  Atlas.Common.Pascal.IncludeFiles,
  Core.Linter.Output,
  Core.Workspace.Listings;

{ TLinterFiles }

class function TLinterFiles.IsSourceFile(const AFileName: string): Boolean;
var
  mExt: string;
begin
  mExt := LowerCase(ExtractFileExt(AFileName));
  Result := (mExt = '.pas') or (mExt = '.dpr') or (mExt = '.dpk');
end;

class function TLinterFiles.IsReportFile(const AFileName: string): Boolean;
var
  mExt: string;
begin
  mExt := LowerCase(ExtractFileExt(AFileName));
  Result := (mExt = '.md') or (mExt = '.html') or (mExt = '.htm') or (mExt = '.json');
end;

/// <summary>AReadText als Leser von TIncludeFiles. Eigene Routine: Im Rahmen von SourcesOf hielten sich
/// Leser und Resolver gegenseitig fest (Referenzzyklus, Leck).</summary>
function IncludeReaderOf(const AReadText: TProjectReadText): TIncludeReadText;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := AReadText(AFileName, AText);
    end;
end;

/// <summary>Quelle je Datei mit ADefines und AResolver.</summary>
function SourceFuncOf(const ADefines: TArray<string>; const AResolver: TIncludeResolver): TPascalSourceFunc;
var
  mResolver: TIncludeResolver;
  mDefines: TArray<string>;
begin
  mResolver := AResolver;
  mDefines := ADefines;
  Result :=
    function(const AFileName: string): TPascalSource
    begin
      Result := TPascalSource.Create(AFileName, mDefines, mResolver);
    end;
end;

class function TLinterFiles.SourcesOf(const ADefines, AIncludePaths: TArray<string>;
  const AReadText: TProjectReadText): TPascalSourceFunc;
begin
  Result := SourceFuncOf(ADefines, TIncludeFiles.Resolver(AIncludePaths, nil, IncludeReaderOf(AReadText)));
end;

class function TLinterFiles.DiskSourcesOf(const ADefines, AIncludePaths: TArray<string>;
  const AEncodings: IFileEncodings): TPascalSourceFunc;
begin
  Result := SourceFuncOf(ADefines, TIncludeFiles.Resolver(AIncludePaths, AEncodings));
end;

class function TLinterFiles.DprojOptionsOf(const ASettings: TServerSettings): TDprojOptions;
begin
  Result := Default(TDprojOptions);
  Result.Config := ASettings.Config;
  Result.Platform := ASettings.Platform;
  Result.FileExists :=
    function(APath: string): Boolean
    begin
      Result := TFile.Exists(APath) or TDirectory.Exists(APath);
    end;
end;

/// <summary>Alle Quelltexte unter AFolder.</summary>
procedure AddFolderFiles(const AFolder: string; AFiles: TList<string>);
var
  mFileName: string;
begin
  for mFileName in TDirectory.GetFiles(AFolder, '*.*', TSearchOption.soAllDirectories) do
  begin
    if TLinterFiles.IsSourceFile(mFileName) then
    begin
      AFiles.Add(mFileName);
    end;
  end;
end;

/// <summary>Hauptdatei und vorhandene Units von AProject.</summary>
procedure AddProjectFiles(const AProject: TProjectInfo; AFiles: TList<string>);
var
  mUnit: TProjectUnit;
begin
  if (AProject.MainSource <> '') and TFile.Exists(AProject.MainSource) then
  begin
    AFiles.Add(AProject.MainSource);
  end;
  for mUnit in AProject.Units do
  begin
    if TLinterFiles.IsSourceFile(mUnit.FileName) and TFile.Exists(mUnit.FileName) and
      not AFiles.Contains(mUnit.FileName) then
    begin
      AFiles.Add(mUnit.FileName);
    end;
  end;
end;

/// <summary>Dateien der .dproj AFileName. Symbole wie im Editor: .dproj, Plattform, Compilerversion und Schalter
/// (#860); ohne installiertes Delphi die Version, die das Projekt erwartet (#1321).</summary>
function ProjectSources(const AFileName: string; const ASettings: TServerSettings;
  const AVersions: TFunc<TArray<string>>; const AEncodings: IFileEncodings; AFiles: TList<string>): TPascalSourceFunc;
var
  mProject: TProjectInfo;
  mVersion: string;
begin
  mProject := TDprojReader.Load(AFileName, TLinterFiles.DprojOptionsOf(ASettings), AEncodings);
  mVersion := TDelphiVersions.Choose(ASettings.DelphiVersion,
    TDelphiVersions.ProjectVersionOf(TFileEncoding.LoadText(AFileName, AEncodings)), AVersions());
  AddProjectFiles(mProject, AFiles);
  Result := TLinterFiles.DiskSourcesOf(TIndexProjectFiles.Defines(mProject, mVersion), mProject.SearchPaths,
    AEncodings);
end;

class function TLinterFiles.Collect(const ATarget: string; const ASettings: TServerSettings;
  const AVersions: TFunc<TArray<string>>; const AEncodings: IFileEncodings; out ARoot: string;
  out ASources: TPascalSourceFunc): TArray<string>;
var
  mFiles: TList<string>;
  mFullPath: string;
begin
  ASources := DiskSourcesOf(nil, nil, AEncodings);
  mFullPath := TPath.GetFullPath(ATarget);
  ARoot := ExtractFileDir(mFullPath);
  mFiles := TList<string>.Create;
  try
    if TDirectory.Exists(ATarget) then
    begin
      ARoot := ExcludeTrailingPathDelimiter(mFullPath);
      AddFolderFiles(ARoot, mFiles);
    end
    else if SameText(ExtractFileExt(ATarget), '.dproj') then
    begin
      ASources := ProjectSources(mFullPath, ASettings, AVersions, AEncodings, mFiles);
    end
    else
    begin
      mFiles.Add(mFullPath);
    end;
    Result := mFiles.ToArray;
  finally
    mFiles.Free;
  end;
end;

class function TLinterFiles.ConflictFiles(const ATarget: string; const AFiles: TArray<string>;
  const AEncodings: IFileEncodings): TArray<string>;
begin
  Result := nil;
  if TDirectory.Exists(ATarget) then
  begin
    Result := TConflictFiles.Under(ExcludeTrailingPathDelimiter(TPath.GetFullPath(ATarget)), AEncodings);
  end
  else if SameText(ExtractFileExt(ATarget), '.dproj') then
  begin
    Result := TConflictFiles.Beside(AFiles, AEncodings);
  end;
end;

class function TLinterFiles.MainSourceOf(const AProject: string; const ASettings: TServerSettings;
  const AEncodings: IFileEncodings): string;
begin
  Result := TDprojReader.Load(TPath.GetFullPath(AProject), DprojOptionsOf(ASettings), AEncodings).MainSource;
  if (Result = '') and TFile.Exists(ChangeFileExt(AProject, '.dpr')) then
  begin
    Result := TPath.GetFullPath(ChangeFileExt(AProject, '.dpr'));
  end;
end;

/// <summary>Texte der Dateien aus AFiles mit der Endung AExt; nicht lesbare mit Meldung auf stderr.</summary>
function TextsWithExt(const AFiles: TArray<string>; const AExt: string;
  const AEncodings: IFileEncodings): TArray<string>;
var
  mFileName: string;
  mFormat: TFileFormat;
begin
  Result := nil;
  for mFileName in AFiles do
  begin
    if SameText(ExtractFileExt(mFileName), AExt) then
      try
        Result := Result + [TFileEncoding.LoadFromFile(mFileName, AEncodings, mFormat)];
      except
        on E: Exception do
          TLinterOutput.Error(Format('%s: %s', [mFileName, E.Message]));
      end;
  end;
end;

class function TLinterFiles.Packages(const AFiles: TArray<string>;
  const AEncodings: IFileEncodings): TArray<TPackageSource>;
var
  mText: string;
begin
  Result := nil;
  for mText in TextsWithExt(AFiles, '.dpk', AEncodings) do
  begin
    Result := Result + [TPackageReader.Read(mText)];
  end;
end;

class function TLinterFiles.Programs(const AFiles: TArray<string>; const AEncodings: IFileEncodings): TArray<string>;
begin
  Result := TextsWithExt(AFiles, '.dpr', AEncodings);
end;

class function TLinterFiles.RulePathOf(const AConfigRoot, AFileName, AFallback: string): string;
var
  mRoot: string;
begin
  Result := AFallback;
  if AConfigRoot = '' then
  begin
    Exit;
  end;
  mRoot := IncludeTrailingPathDelimiter(TPath.GetFullPath(AConfigRoot));
  if StartsText(mRoot, AFileName) then
  begin
    Result := Copy(AFileName, Length(mRoot) + 1, MaxInt);
  end;
end;

class function TLinterFiles.ReadText(const AFileName: string; const AEncodings: IFileEncodings;
  out AText: string): Boolean;
begin
  Result := TCoreFileAccess.ReadText(AFileName, AEncodings, AText);
end;

class function TLinterFiles.IndexOf(const AFiles: TArray<string>; const ASources: TPascalSourceFunc;
  const AEncodings: IFileEncodings): ISymbolIndex;
var
  mFileName, mText: string;
  mFormat: TFileFormat;
  mSource: TPascalSource;
begin
  Result := TSymbolIndex.Create;
  for mFileName in AFiles do
    try
      mText := TFileEncoding.LoadFromFile(mFileName, AEncodings, mFormat);
      mSource := ASources(mFileName);
      Result.AddUnit(TIndexExtractor.ExtractText(mText, mFileName, mSource.Defines, mSource.ResolveInclude));
    except
      on E: Exception do
        TLinterOutput.Error(Format('%s: %s', [mFileName, E.Message]));
    end;
end;

end.
