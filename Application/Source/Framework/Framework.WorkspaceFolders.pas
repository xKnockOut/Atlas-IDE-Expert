/// <summary>Projektordner eines Editorfensters: ein Eintrag und die Wahl des Ordners zu einer Datei.</summary>
/// <remarks>
/// Sammelordner Framework: Projektordner (Multi-Root-Workspaces), wie sie der Client meldet
/// (Lsp.Adapters.WorkspaceFolders) und die Arbeitsbereiche des Servers sie brauchen.
///
/// Manche Clients melden keinen brauchbaren Ordner: RAD Studio schickt rootUri "file:///" und keine
/// workspaceFolders. Laufwerkswurzeln und "/" gelten deshalb nicht als Ordner; der Server leitet ihn dann aus der
/// geöffneten Datei ab (ProjectFolderFor, #175).</remarks>
unit Framework.WorkspaceFolders;

interface

type
  /// <summary>Projektordner, wie der Client ihn meldet.</summary>
  TWorkspaceFolder = record
    Path: string;
    Name: string;
    /// <summary>Projekt- oder Gruppendatei, wenn der Eintrag eine Datei nennt (#648); sonst ''.</summary>
    ProjectFile: string;
    /// <summary>Ordner APath mit Anzeigename AName und Projektdatei AProjectFile ('' ohne).</summary>
    constructor Create(const APath, AName, AProjectFile: string); overload;
    /// <summary>Wie oben ohne Projektdatei (AProjectFile = '').</summary>
    constructor Create(const APath, AName: string); overload;
    /// <summary>Schlüssel zum Wiederfinden beim Entfernen: die Datei, sonst der Ordner.</summary>
    function Key: string;
  end;

  /// <summary>True, wenn im Ordner AFolder eine Projektdatei liegt.</summary>
  THasProjectFileFunc = reference to function(const AFolder: string): Boolean;

  /// <summary>Wahl und Prüfung von Projektordnern nach ihren Pfaden.</summary>
  TWorkspaceFolderPaths = class
  public
    /// <summary>Index des innersten Ordners, der AFileName enthält; -1 wenn keiner.</summary>
    class function FolderOf(const AFolders: TArray<TWorkspaceFolder>; const AFileName: string): Integer; static;
    /// <summary>True für Dateinamen mit .dproj oder .groupproj (Einträge des Plugins, #648).</summary>
    class function IsProjectFile(const APath: string): Boolean; static;
    /// <summary>False für '', "/" und Laufwerkswurzeln: Dort zu indizieren hieße, die ganze Platte zu lesen.</summary>
    class function IsUsableRoot(const APath: string): Boolean; static;
    /// <summary>Nächster Ordner ab dem Ordner von AFileName aufwärts, für den AHasProjectFile
    /// True liefert; Laufwerkswurzeln ausgenommen. '' wenn keiner.</summary>
    class function ProjectFolderFor(const AFileName: string;
      const AHasProjectFile: THasProjectFileFunc): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.PathKeys;

/// <summary>APath mit \ als Trenner und am Ende.</summary>
function WithSeparator(const APath: string): string;
begin
  Result := StringReplace(APath, '/', '\', [rfReplaceAll]);
  if (Result <> '') and (Result[Length(Result)] <> '\') then
  begin
    Result := Result + '\';
  end;
end;

{ TWorkspaceFolder }

constructor TWorkspaceFolder.Create(const APath, AName, AProjectFile: string);
begin
  Path := APath;
  Name := AName;
  ProjectFile := AProjectFile;
end;

constructor TWorkspaceFolder.Create(const APath, AName: string);
begin
  Self := TWorkspaceFolder.Create(APath, AName, '');
end;

function TWorkspaceFolder.Key: string;
begin
  if ProjectFile <> '' then
  begin
    Result := TPathKeys.KeyOf(ProjectFile);
  end
  else
  begin
    Result := TPathKeys.KeyOf(Path);
  end;
end;

{ TWorkspaceFolderPaths }

class function TWorkspaceFolderPaths.FolderOf(const AFolders: TArray<TWorkspaceFolder>;
  const AFileName: string): Integer;
var
  mIndex, mBestLength: Integer;
  mFileName, mFolder: string;
begin
  Result := -1;
  mBestLength := -1;
  mFileName := StringReplace(AFileName, '/', '\', [rfReplaceAll]);
  for mIndex := 0 to High(AFolders) do
  begin
    mFolder := WithSeparator(AFolders[mIndex].Path);
    if (Length(mFolder) > mBestLength) and TPathKeys.IsInside(mFileName, mFolder) then
    begin
      Result := mIndex;
      mBestLength := Length(mFolder);
    end;
  end;
end;

class function TWorkspaceFolderPaths.IsProjectFile(const APath: string): Boolean;
begin
  Result := SameText(ExtractFileExt(APath), '.dproj') or SameText(ExtractFileExt(APath), '.groupproj');
end;

class function TWorkspaceFolderPaths.IsUsableRoot(const APath: string): Boolean;
var
  mPath: string;
begin
  mPath := StringReplace(Trim(APath), '/', '\', [rfReplaceAll]);
  while (mPath <> '') and (mPath[Length(mPath)] = '\') do
  begin
    SetLength(mPath, Length(mPath) - 1);
  end;
  // Übrig bleibt bei "/" nichts, bei "C:\" nur "C:".
  Result := (mPath <> '') and not ((Length(mPath) = 2) and (mPath[2] = ':'));
end;

class function TWorkspaceFolderPaths.ProjectFolderFor(const AFileName: string;
  const AHasProjectFile: THasProjectFileFunc): string;
var
  mFolder, mParent: string;
begin
  Result := '';
  mFolder := ExcludeTrailingPathDelimiter(ExtractFileDir(StringReplace(AFileName, '/', '\', [rfReplaceAll])));
  while IsUsableRoot(mFolder) do
  begin
    if AHasProjectFile(mFolder) then
    begin
      Exit(mFolder);
    end;
    mParent := ExcludeTrailingPathDelimiter(ExtractFileDir(mFolder));
    if TPathKeys.Same(mParent, mFolder) then
    begin
      Break;
    end;
    mFolder := mParent;
  end;
end;

end.
