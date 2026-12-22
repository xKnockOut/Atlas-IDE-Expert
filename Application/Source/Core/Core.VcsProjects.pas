/// <summary>Hauptbranch eines Ordners aus den Zuordnungen in vcs.projects.</summary>
/// <remarks>
/// Host-Rolle Core: Hauptbranch eines Ordners aus vcs.projects (#1286) für get_merge_risks und --merge-risks (#3637).
/// Es gilt dieselbe Zeile wie im Plugin für diesen Ordner (Atlas.Text.ProjectMatching: der längste passende Ordner, eine
/// .dproj bzw. .groupproj zählt für ihren Ordner). Gilt keine, weil der Ordner über den Projekten liegt (Wurzel des
/// Repositorys), zählen die Zeilen darunter, wenn sie denselben Hauptbranch nennen.</remarks>
unit Core.VcsProjects;

interface

type
  /// <summary>Hauptbranch aus vcs.projects.</summary>
  TCoreVcsProjects = class
  public
    /// <summary>Hauptbranch von AFolder aus AProjects (TServerSettings.VcsProjects, JSON-Liste); '' ohne Zeile, ohne
    /// Hauptbranch in der Zeile und bei ungültigem Text.</summary>
    class function MainBranchOf(const AProjects, AFolder: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Text.ProjectMatching;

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

end.
