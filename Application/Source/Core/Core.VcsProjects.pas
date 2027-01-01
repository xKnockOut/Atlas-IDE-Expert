/// <summary>Hauptbranch eines Ordners aus der Teamdatei .atlas und den Zuordnungen in vcs.projects.</summary>
/// <remarks>
/// Host-Rolle Core: Hauptbranch eines Ordners aus vcs.projects (#1286) für get_merge_risks und --merge-risks (#3637).
/// Es gilt dieselbe Zeile wie im Plugin für diesen Ordner (Atlas.Text.ProjectMatching: der längste passende Ordner, eine
/// .dproj bzw. .groupproj zählt für ihren Ordner). Gilt keine, weil der Ordner über den Projekten liegt (Wurzel des
/// Repositorys), zählen die Zeilen darunter, wenn sie denselben Hauptbranch nennen. Wie im Plugin geht die
/// Teamdatei .atlas vor (vcs.mainBranch), gesucht vom Ordner aufwärts bis zur Wurzel der Arbeitskopie.</remarks>
unit Core.VcsProjects;

interface

type
  /// <summary>Hauptbranch aus vcs.projects.</summary>
  TCoreVcsProjects = class
  public
    /// <summary>Hauptbranch von AFolder aus AProjects (TServerSettings.VcsProjects, JSON-Liste); '' ohne Zeile, ohne
    /// Hauptbranch in der Zeile und bei ungültigem Text.</summary>
    class function MainBranchOf(const AProjects, AFolder: string): string; static;
    /// <summary>Hauptbranch von AFolder: vcs.mainBranch aus der nächsten Teamdatei .atlas ab AFolder aufwärts bis zur
    /// Wurzel der Arbeitskopie (ohne Arbeitskopie nur AFolder), sonst MainBranchOf.</summary>
    class function MainBranchFor(const AProjects, AFolder: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Atlas.Text.Files,
  Atlas.Text.Json,
  Atlas.Text.Jsonc,
  Atlas.Text.PathKeys,
  Atlas.Text.ProjectMatching,
  Atlas.Common.Documents.FileEncoding,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Detection,
  Core.Bootstrap;

const
  /// <summary>Teamdatei des Plugins.</summary>
  cTeamFileName = '.atlas';

type
  /// <summary>Zeilen aus vcs.projects: „Gilt für“ und Hauptbranch, je Index zusammen.</summary>
  TVcsProjectRows = record
    /// <summary>„Gilt für“ je Zeile.</summary>
    Matches: TArray<string>;
    /// <summary>Hauptbranch je Zeile; '' ohne.</summary>
    Branches: TArray<string>;
  end;

/// <summary>Zeilen aus der JSON-Liste AProjects; leer bei ungültigem Text.</summary>
function RowsOf(const AProjects: string): TVcsProjectRows;
var
  mList: TJSONArray;
  mValue: TJSONValue;
  mRow: TJSONObject;
begin
  Result := Default(TVcsProjectRows);
  mList := TJsonRead.ParseArray(AProjects);
  if mList = nil then
  begin
    Exit;
  end;
  try
    for mValue in mList do
    begin
      mRow := TJsonRead.AsObject(mValue);
      if mRow <> nil then
      begin
        Result.Matches := Result.Matches + [TJsonRead.StrictText(mRow, 'match')];
        Result.Branches := Result.Branches + [Trim(TJsonRead.StrictText(mRow, 'mainBranch'))];
      end;
    end;
  finally
    mList.Free;
  end;
end;

/// <summary>Gemeinsamer Hauptbranch der Zeilen für Ordner unterhalb von AFolder; '' ohne solche Zeilen und bei
/// verschiedenen Angaben. Zeilen ohne Hauptbranch zählen nicht.</summary>
function BranchBelow(const ARows: TVcsProjectRows; const AFolder: string): string;
var
  mIndex: Integer;
  mFolder: string;
begin
  Result := '';
  mFolder := TAtlasProjectMatching.NormalizedPath(AFolder);
  if mFolder = '' then
  begin
    Exit;
  end;
  for mIndex := 0 to High(ARows.Matches) do
  begin
    if (ARows.Branches[mIndex] <> '') and
      TAtlasProjectMatching.FolderOf(ARows.Matches[mIndex]).StartsWith(mFolder + '\') then
    begin
      if (Result <> '') and not SameText(Result, ARows.Branches[mIndex]) then
      begin
        Exit('');
      end;
      if Result = '' then
      begin
        Result := ARows.Branches[mIndex];
      end;
    end;
  end;
end;

/// <summary>Nächste Teamdatei ab AFolder aufwärts bis zur Wurzel der Arbeitskopie; '' ohne. Ein Ordner dieses Namens
/// (Haltepunkte des Debuggers) zählt nicht.</summary>
function TeamFileOf(const AFolder: string): string;
var
  mFolder, mRoot, mParent: string;
begin
  mFolder := ExcludeTrailingPathDelimiter(AFolder);
  mRoot := ExcludeTrailingPathDelimiter(TAtlasVcsDetection.Find(mFolder, TAtlasVcsProvider.Auto).Root);
  while mFolder <> '' do
  begin
    Result := TPath.Combine(mFolder, cTeamFileName);
    if TFile.Exists(Result) then
    begin
      Exit;
    end;
    mParent := ExtractFileDir(mFolder);
    if (mRoot = '') or TPathKeys.Same(mFolder, mRoot) or (mParent = mFolder) then
    begin
      Break;
    end;
    mFolder := mParent;
  end;
  Result := '';
end;

/// <summary>vcs.mainBranch aus der Teamdatei AFileName; '' ohne sie, ohne die Angabe, mit Leerraum darin (wie im
/// Plugin ungültig) und bei einer unlesbaren Datei.</summary>
function TeamBranch(const AFileName: string): string;
var
  mText: string;
  mRoot: TJSONObject;
begin
  Result := '';
  try
    // .atlas ist JSON wie atlas.json, also UTF-8: keine Vorgabe-Kodierung.
    if (AFileName = '') or not TCoreBootstrap.ReadSourceText(AFileName, nil, mText) then
    begin
      Exit;
    end;
  except
    on E: Exception do
    begin
      if not (TTextFiles.IsFileError(E) or (E is EFileEncodingError)) then
      begin
        raise;
      end;
      Exit;
    end;
  end;
  mRoot := TJsonRead.ParseObject(TJsoncScanner.StripComments(mText));
  try
    Result := Trim(TJsonRead.StrictText(TJsonRead.Obj(mRoot, 'vcs'), 'mainBranch'));
  finally
    mRoot.Free;
  end;
  if Result.IndexOfAny([' ', #9]) >= 0 then
  begin
    Result := '';
  end;
end;

{ TCoreVcsProjects }

class function TCoreVcsProjects.MainBranchOf(const AProjects, AFolder: string): string;
var
  mRows: TVcsProjectRows;
  mFound: TAtlasProjectMatchResult;
begin
  mRows := RowsOf(AProjects);
  mFound := TAtlasProjectMatching.FindForFolder(mRows.Matches, nil, AFolder);
  if mFound.Found then
  begin
    Result := mRows.Branches[mFound.Index];
  end
  else
  begin
    Result := BranchBelow(mRows, AFolder);
  end;
end;

class function TCoreVcsProjects.MainBranchFor(const AProjects, AFolder: string): string;
begin
  Result := TeamBranch(TeamFileOf(AFolder));
  if Result = '' then
  begin
    Result := MainBranchOf(AProjects, AFolder);
  end;
end;

end.
