/// <summary>Adapter für „Unit aufteilen“: Dateien neben der Ausgangsunit, die sie namentlich führen können.</summary>
/// <remarks>
/// Host-Adapter für „Unit aufteilen“ (#3851): Dateien neben der Ausgangsunit, die sie namentlich führen können
/// (andere Projektdateien, Listen, Doku). Gesucht wird unter der Wurzel des Repositories (nächster Ordner nach
/// oben mit .git, sonst der Ordner der Datei), ohne Build-Ausgaben, Werkzeugordner und Changelogs. Erzeugt nur in
/// Shell.Composition.*; kennt nur die RTL.</remarks>
unit Adapters.Lsp.CompanionFiles;

interface

uses
  System.SysUtils;

type
  TLspCompanionFiles = class
  public const
    /// <summary>Obergrenze der besuchten Einträge, damit ein riesiger Baum die Anfrage nicht aufhält.</summary>
    cMaxEntries = 20000;
    /// <summary>Größere Dateien lesen die Aufrufer nicht.</summary>
    cMaxBytes = 4 * 1024 * 1024;
  public
    /// <summary>Begleitdateien (.dpr, .dpk, .dproj, .txt, .tsv, .md) zu AFileName, sortiert; leer bei Fehlern.</summary>
    class function Find(const AFileName: string): TArray<string>; static;
    /// <summary>Find als Methodenreferenz für die Dienste der Shell (in eigener Routine gebaut).</summary>
    class function Provider: TFunc<string, TArray<string>>; static;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Text.PathKeys;

const
  cExtensions: array[0..5] of string = ('.dpr', '.dpk', '.dproj', '.txt', '.tsv', '.md');
  cSkippedFolders: array[0..13] of string = ('.git', '.vs', 'output', 'node_modules', '__history', '__recovery',
    'win32', 'win64', 'linux64', 'osx64', 'debug', 'release', 'changelog.d', 'changelog');
  cMaxLevels = 12;

/// <summary>AFolder ohne abschließenden Trenner, ein Laufwerk aber mit (C:\): „C:“ allein meint unter Windows das
/// aktuelle Verzeichnis des Laufwerks, C: + .git wäre C:.git im Arbeitsordner des Prozesses.</summary>
function FolderPath(const AFolder: string): string;
begin
  Result := AFolder;
  if (Result <> '') and (Result[Length(Result)] = ':') then
  begin
    Result := Result + PathDelim;
  end;
end;

/// <summary>Nächster Ordner von ADirectory aufwärts mit .git; sonst ADirectory.</summary>
function RootOf(const ADirectory: string): string;
var
  mFolder, mParent: string;
  mLevel: Integer;
begin
  mFolder := ExcludeTrailingPathDelimiter(ADirectory);
  for mLevel := 1 to cMaxLevels do
  begin
    if TDirectory.Exists(TPath.Combine(FolderPath(mFolder), '.git')) or
      TFile.Exists(TPath.Combine(FolderPath(mFolder), '.git')) then
    begin
      Exit(FolderPath(mFolder));
    end;
    mParent := ExcludeTrailingPathDelimiter(ExtractFilePath(mFolder));
    if (mParent = '') or TPathKeys.Same(mParent, mFolder) then
    begin
      Break;
    end;
    mFolder := mParent;
  end;
  Result := ExcludeTrailingPathDelimiter(ADirectory);
end;

function IsCompanion(const AFileName: string): Boolean;
begin
  Result := MatchText(ExtractFileExt(AFileName), cExtensions) and
    not StartsText('changelog', ExtractFileName(AFileName));
end;

procedure Walk(const AFolder: string; AFiles: TList<string>; var AVisited: Integer);
var
  mEntry: string;
begin
  for mEntry in TDirectory.GetDirectories(AFolder) do
  begin
    Inc(AVisited);
    if (AVisited > TLspCompanionFiles.cMaxEntries) or MatchText(ExtractFileName(mEntry), cSkippedFolders) then
    begin
      Continue;
    end;
    Walk(mEntry, AFiles, AVisited);
  end;
  for mEntry in TDirectory.GetFiles(AFolder) do
  begin
    Inc(AVisited);
    if (AVisited <= TLspCompanionFiles.cMaxEntries) and IsCompanion(mEntry) then
    begin
      AFiles.Add(mEntry);
    end;
  end;
end;

class function TLspCompanionFiles.Provider: TFunc<string, TArray<string>>;
begin
  Result :=
    function(AFileName: string): TArray<string>
    begin
      Result := Find(AFileName);
    end;
end;

class function TLspCompanionFiles.Find(const AFileName: string): TArray<string>;
var
  mFiles: TList<string>;
  mVisited: Integer;
  mRoot, mFile: string;
begin
  Result := nil;
  mFiles := TList<string>.Create;
  try
    try
      mRoot := RootOf(ExtractFilePath(AFileName));
      if not TDirectory.Exists(mRoot) then
      begin
        Exit;
      end;
      mVisited := 0;
      Walk(mRoot, mFiles, mVisited);
    except
      on EInOutError do
      begin
        Exit;
      end;
    end;
    mFiles.Sort;
    for mFile in mFiles do
    begin
      if TFile.GetSize(mFile) <= cMaxBytes then
      begin
        Result := Result + [mFile];
      end;
    end;
  finally
    mFiles.Free;
  end;
end;

end.
