/// <summary>Arbeitssitzung je Branch ohne VCL, Open Tools API und Plattenzugriff: was Atlas je Projektgruppe und Branch
/// merkt.</summary>
/// <remarks>
/// Arbeitssitzung je Branch (#513), ohne VCL, Open Tools API und Plattenzugriff: was Atlas sich je Paar aus
/// Projektgruppe und Branch merkt (offene Dateien in Reihenfolge, aktive Datei, Cursor, oberste sichtbare Zeile und
/// gefaltete Bereiche je Datei), wo es liegt und wie es als JSON aussieht.
/// - Ablage außerhalb des Repositorys unter &lt;Datenordner&gt;/Sessions (Datenordner: %LOCALAPPDATA%\Atlas), eine
///   Datei je Paar: &lt;Name der Projektgruppe&gt;-&lt;Prüfsumme ihres Pfads&gt;@&lt;Branch&gt;.json. Name und Branch
///   wie TTextUris.PercentEncode kodiert, "/" als %2F, damit "a/b", "a_b" und "a%b" verschiedene Dateien ergeben; die
///   Prüfsumme trennt gleichnamige Projektgruppen verschiedener Ordner.
/// - Die Datei nennt Projektgruppe (vollständiger Pfad) und Branch; Parse nimmt sie nur für genau dieses Paar
///   (ohne Groß-/Kleinschreibung).
/// - Ohne Branch im Namen (…@.json) steht daneben, auf welchem Branch die Projektgruppe zuletzt zu sehen war: So fällt
///   auch ein Wechsel auf, den es gab, während sie nicht geöffnet war.
/// - Zeilen und Spalten ab 1 wie in der Open Tools API; Faltungen als erste Zeile des gefalteten Bereichs.</remarks>
unit Atlas.IDE.VersionControl.Sessions.Internals.Model;

interface

uses
  Atlas.IDE.VersionControl.Sessions.Contract;

type
  /// <summary>Eine offene Datei der Sitzung (Contract).</summary>
  TAtlasBranchSessionFile = Atlas.IDE.VersionControl.Sessions.Contract.TAtlasBranchSessionFile;
  /// <summary>Dateien der Sitzung (Contract).</summary>
  TAtlasBranchSessionFiles = Atlas.IDE.VersionControl.Sessions.Contract.TAtlasBranchSessionFiles;
  /// <summary>Sitzung eines Paars aus Projektgruppe und Branch (Contract).</summary>
  TAtlasBranchSession = Atlas.IDE.VersionControl.Sessions.Contract.TAtlasBranchSession;

  TAtlasBranchSessions = class
  public const
    cFormat = 1;
    cFolderName = 'Sessions';
  public
    /// <summary>Datei der Sitzung von AProjectGroup und ABranch unter ADataRoot/Sessions (nur Text).</summary>
    class function FileFor(const ADataRoot, AProjectGroup, ABranch: string): string; static;
    /// <summary>Datei mit dem zuletzt gesehenen Branch von AProjectGroup unter ADataRoot/Sessions (nur
    /// Text).</summary>
    class function LastBranchFileFor(const ADataRoot, AProjectGroup: string): string; static;
    /// <summary>Inhalt der Datei mit dem zuletzt gesehenen Branch ABranch von AProjectGroup.</summary>
    class function LastBranchJson(const AProjectGroup, ABranch: string): string; static;
    /// <summary>Branch aus AJson; '' bei kaputtem JSON, anderem Format oder anderer Projektgruppe.</summary>
    class function ParseLastBranch(const AJson, AProjectGroup: string): string; static;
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
  System.SysUtils,
  System.Hash,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Text.PathKeys,
  Atlas.Text.Uris;

/// <summary>AText als Teil eines Dateinamens: wie TTextUris.PercentEncode, dazu "/" als %2F.</summary>
function Encoded(const AText: string): string;
begin
  Result := StringReplace(TTextUris.PercentEncode(AText), '/', '%2F', [rfReplaceAll]);
end;

/// <summary>Neuer JSON-Kopf mit Format, Projektgruppe und Branch; gehört dem Aufrufer.</summary>
function NewRoot(const AProjectGroup, ABranch: string): TJSONObject;
begin
  Result := TJSONObject.Create;
  TJsonBuild.AddNumber(Result, 'format', TAtlasBranchSessions.cFormat);
  TJsonBuild.AddText(Result, 'projectGroup', AProjectGroup);
  TJsonBuild.AddText(Result, 'branch', ABranch);
end;

/// <summary>Hat ARoot das Format cFormat, und gehört es zu AProjectGroup?</summary>
function BelongsTo(ARoot: TJSONObject; const AProjectGroup: string): Boolean;
begin
  Result := (ARoot <> nil) and (TJsonRead.IntOr(ARoot, 'format', 0) = TAtlasBranchSessions.cFormat) and
    TPathKeys.Same(TJsonRead.TrimmedText(ARoot, 'projectGroup'), AProjectGroup);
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
    Encoded(TTextUris.BaseName(AProjectGroup)) + '-' + THashFNV1a32.GetHashString(AnsiLowerCase(AProjectGroup)) + '@' +
    Encoded(ABranch) + '.json';
end;

class function TAtlasBranchSessions.LastBranchFileFor(const ADataRoot, AProjectGroup: string): string;
begin
  Result := FileFor(ADataRoot, AProjectGroup, '');
end;

class function TAtlasBranchSessions.LastBranchJson(const AProjectGroup, ABranch: string): string;
var
  mRoot: TJSONObject;
begin
  mRoot := NewRoot(AProjectGroup, ABranch);
  try
    Result := mRoot.ToJSON([]);
  finally
    mRoot.Free;
  end;
end;

class function TAtlasBranchSessions.ParseLastBranch(const AJson, AProjectGroup: string): string;
var
  mRoot: TJSONObject;
begin
  Result := '';
  mRoot := TJsonRead.ParseObject(AJson);
  try
    if BelongsTo(mRoot, AProjectGroup) then
    begin
      Result := TJsonRead.TrimmedText(mRoot, 'branch');
    end;
  finally
    mRoot.Free;
  end;
end;

class function TAtlasBranchSessions.ToJson(const ASession: TAtlasBranchSession): string;
var
  mRoot: TJSONObject;
  mList: TJSONArray;
  mFile: TAtlasBranchSessionFile;
begin
  mRoot := NewRoot(ASession.ProjectGroup, ASession.Branch);
  try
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
    Result := BelongsTo(mRoot, AProjectGroup) and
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
