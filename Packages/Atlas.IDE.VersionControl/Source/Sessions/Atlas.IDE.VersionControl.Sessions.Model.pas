/// <summary>Arbeitssitzung je Branch ohne VCL, Open Tools API und Plattenzugriff: was Atlas je Projektgruppe und Branch
/// merkt.</summary>
/// <remarks>
/// Arbeitssitzung je Branch (#513), ohne VCL, Open Tools API und Plattenzugriff: was Atlas sich je Paar aus
/// Projektgruppe und Branch merkt (offene Dateien in Reihenfolge, aktive Datei, Cursor, oberste sichtbare Zeile und
/// gefaltete Bereiche je Datei), wo es liegt und wie es als JSON aussieht.
/// - Ablage außerhalb des Repositorys unter &lt;Datenordner&gt;/Sessions (Datenordner: %LOCALAPPDATA%\Atlas), eine
/// Datei
///   je Paar: &lt;Name der Projektgruppe&gt;@&lt;Branch&gt;.json. Beide Teile wie TTextUris.PercentEncode kodiert, "/"
///   als %2F,
///   damit "a/b", "a_b" und "a%b" verschiedene Dateien ergeben.
/// - Die Datei nennt Projektgruppe (vollständiger Pfad) und Branch; Parse nimmt sie nur für genau dieses Paar
///   (ohne Groß-/Kleinschreibung). Zwei gleichnamige Projektgruppen in verschiedenen Ordnern teilen sich so die
///   Datei, stellen aber nie die Sitzung der anderen wieder her.
/// - Zeilen und Spalten ab 1 wie in der Open Tools API; Faltungen als erste Zeile des gefalteten Bereichs.</remarks>
unit Atlas.IDE.VersionControl.Sessions.Model;

interface

uses
  System.SysUtils;

type
  /// <summary>Eine offene Datei der Sitzung.</summary>
  TAtlasBranchSessionFile = record
    FileName: string;
    /// <summary>Cursorzeile ab 1.</summary>
    Line: Integer;
    /// <summary>Cursorspalte ab 1.</summary>
    Column: Integer;
    /// <summary>Oberste sichtbare Zeile ab 1.</summary>
    TopLine: Integer;
    /// <summary>Erste Zeilen (ab 1) der gefalteten Bereiche.</summary>
    Folds: TArray<Integer>;
  end;

  TAtlasBranchSessionFiles = TArray<TAtlasBranchSessionFile>;

  /// <summary>Sitzung eines Paars aus Projektgruppe und Branch.</summary>
  TAtlasBranchSession = record
    ProjectGroup: string;
    Branch: string;
    /// <summary>Offene Dateien in der Reihenfolge der Tabs.</summary>
    Files: TAtlasBranchSessionFiles;
    /// <summary>Datei im Vordergrund; '' ohne.</summary>
    ActiveFile: string;
  end;

  TAtlasBranchSessions = class
  public const
    cFormat = 1;
    cFolderName = 'Sessions';
  public
    /// <summary>Datei der Sitzung von AProjectGroup und ABranch unter ADataRoot/Sessions (nur Text).</summary>
    class function FileFor(const ADataRoot, AProjectGroup, ABranch: string): string; static;
    /// <summary>Inhalt der Datei im Format cFormat: Projektgruppe, Branch, aktive Datei und die offenen Dateien mit
    /// ihrem Stand.</summary>
    class function ToJson(const ASession: TAtlasBranchSession): string; static;
    /// <summary>Liest Format 1. False bei kaputtem JSON, anderem Format oder wenn die Datei zu einer anderen
    /// Projektgruppe oder einem anderen Branch gehört.</summary>
    class function Parse(const AJson, AProjectGroup, ABranch: string; out ASession: TAtlasBranchSession): Boolean;
      static;
  end;

implementation

uses
  System.JSON,
  Atlas.Text.Json,
  Atlas.Text.Uris;

/// <summary>AText als Teil eines Dateinamens: wie TTextUris.PercentEncode, dazu "/" als %2F.</summary>
function Encoded(const AText: string): string;
begin
  Result := StringReplace(TTextUris.PercentEncode(AText), '/', '%2F', [rfReplaceAll]);
end;

function FileJson(const AFile: TAtlasBranchSessionFile): TJSONObject;
var
  mFolds: TJSONArray;
  mFold: Integer;
begin
  Result := TJSONObject.Create;
  TJsonBuild.AddText(Result, 'file', AFile.FileName);
  TJsonBuild.AddNumber(Result, 'line', AFile.Line);
  TJsonBuild.AddNumber(Result, 'column', AFile.Column);
  TJsonBuild.AddNumber(Result, 'topLine', AFile.TopLine);
  if AFile.Folds <> nil then
  begin
    mFolds := TJSONArray.Create;
    Result.AddPair('folds', mFolds);
    for mFold in AFile.Folds do
    begin
      mFolds.Add(mFold);
    end;
  end;
end;

function FileOf(AObject: TJSONObject; out AFile: TAtlasBranchSessionFile): Boolean;
begin
  AFile := Default(TAtlasBranchSessionFile);
  AFile.FileName := TJsonRead.TrimmedText(AObject, 'file');
  Result := AFile.FileName <> '';
  if Result then
  begin
    AFile.Line := TJsonRead.IntOr(AObject, 'line', 1);
    AFile.Column := TJsonRead.IntOr(AObject, 'column', 1);
    AFile.TopLine := TJsonRead.IntOr(AObject, 'topLine', 1);
    AFile.Folds := TJsonRead.Ints(AObject, 'folds');
  end;
end;

{ TAtlasBranchSessions }

class function TAtlasBranchSessions.FileFor(const ADataRoot, AProjectGroup, ABranch: string): string;
begin
  Result := IncludeTrailingPathDelimiter(IncludeTrailingPathDelimiter(ADataRoot) + cFolderName) +
    Encoded(TTextUris.BaseName(AProjectGroup)) + '@' + Encoded(ABranch) + '.json';
end;

class function TAtlasBranchSessions.ToJson(const ASession: TAtlasBranchSession): string;
var
  mRoot: TJSONObject;
  mList: TJSONArray;
  mFile: TAtlasBranchSessionFile;
begin
  mRoot := TJSONObject.Create;
  try
    TJsonBuild.AddNumber(mRoot, 'format', cFormat);
    TJsonBuild.AddText(mRoot, 'projectGroup', ASession.ProjectGroup);
    TJsonBuild.AddText(mRoot, 'branch', ASession.Branch);
    TJsonBuild.AddText(mRoot, 'activeFile', ASession.ActiveFile);
    mList := TJSONArray.Create;
    mRoot.AddPair('files', mList);
    for mFile in ASession.Files do
    begin
      mList.AddElement(FileJson(mFile));
    end;
    Result := mRoot.ToJSON([]);
  finally
    mRoot.Free;
  end;
end;

class function TAtlasBranchSessions.Parse(const AJson, AProjectGroup, ABranch: string;
  out ASession: TAtlasBranchSession): Boolean;
var
  mRoot: TJSONObject;
  mItem: TJSONObject;
  mFile: TAtlasBranchSessionFile;
begin
  ASession := Default(TAtlasBranchSession);
  mRoot := TJsonRead.ParseObject(AJson);
  try
    Result := (mRoot <> nil) and (TJsonRead.IntOr(mRoot, 'format', 0) = cFormat) and
      SameText(TJsonRead.TrimmedText(mRoot, 'projectGroup'), AProjectGroup) and
      SameText(TJsonRead.TrimmedText(mRoot, 'branch'), ABranch);
    if not Result then
    begin
      Exit;
    end;
    ASession.ProjectGroup := AProjectGroup;
    ASession.Branch := ABranch;
    ASession.ActiveFile := TJsonRead.TrimmedText(mRoot, 'activeFile');
    for mItem in TJsonRead.Objects(mRoot, 'files') do
    begin
      if FileOf(mItem, mFile) then
      begin
        ASession.Files := ASession.Files + [mFile];
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

end.
