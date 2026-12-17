/// <summary>Suchpfad-Doktor, Kern ohne VCL und Open Tools API: Antwort des Servers lesen und Suchpfad
/// umbauen.</summary>
/// <remarks>
/// Suchpfad-Doktor (#2624), Kern ohne VCL und Open Tools API:
/// - TAtlasUnitSourcesReader liest die Antwort von atlas.server.unitSources in den Bericht und baut die Argumente.
/// - TAtlasUnitSourcesPaths baut die Liste des Suchpfads um (Ordner nehmen oder nach vorn oder hinten schieben), ohne
///   etwas zu schreiben; die Shell schreibt über die Projektoptionen der IDE.</remarks>
unit Atlas.IDE.Build.UnitSources.View;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Build.UnitSources.Contract;

type
  TAtlasUnitSourcesReader = record
  public
    /// <summary>Antwort von atlas.server.unitSources; False bei null oder unlesbarer Antwort.</summary>
    class function FromJson(const AValue: TJSONValue; out AReport: TAtlasUnitSourcesReport): Boolean; static;
    /// <summary>Wie FromJson, aus dem Text der Antwort.</summary>
    class function FromText(const AText: string; out AReport: TAtlasUnitSourcesReport): Boolean; static;
    /// <summary>Argumente des Befehls als JSON-Array: das Projekt und all.</summary>
    class function Arguments(const AProject: string; AAll: Boolean): string; static;
    /// <summary>Kern für die IDE-Seite: FromText und Arguments.</summary>
    class function Logic: TAtlasUnitSourcesLogic; static;
  end;

  TAtlasUnitSourcesPaths = record
  public
    /// <summary>Sind beide Ordner derselbe (Groß- und Kleinschreibung, Trenner und Schlusstrenner unerheblich)?
    /// </summary>
    class function SameFolder(const AFirst, ASecond: string): Boolean; static;
    /// <summary>Baut die Einträge einer Ebene um: AResolved[i] ist AEntries[i] mit eingesetzten Makros. False, wenn
    /// AFolder in keinem Eintrag steht oder die Liste schon so aussieht (Abgleich vorn bzw. hinten); ANew bleibt dann
    /// gleich AEntries.</summary>
    class function Apply(const AEntries, AResolved: TArray<string>; const AFolder: string;
      AAction: TAtlasSearchPathAction; out ANew: TArray<string>): Boolean; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Text.Json;

const
  cOriginNames: array[TAtlasUnitHitOrigin] of string = ('projectFile', 'projectFolder', 'searchPath', 'dcuOutput',
    'library');
  cIssueNames: array[TAtlasUnitIssue] of string = ('multiple', 'compiledWithoutSource', 'compiledOlder');

function OriginOf(const AName: string): TAtlasUnitHitOrigin;
var
  mOrigin: TAtlasUnitHitOrigin;
begin
  Result := TAtlasUnitHitOrigin.Library_;
  for mOrigin := Low(TAtlasUnitHitOrigin) to High(TAtlasUnitHitOrigin) do
  begin
    if SameText(cOriginNames[mOrigin], AName) then
    begin
      Result := mOrigin;
    end;
  end;
end;

function IssuesOf(const AEntry: TJSONObject): TAtlasUnitIssues;
var
  mName: string;
  mIssue: TAtlasUnitIssue;
begin
  Result := [];
  for mName in TJsonRead.Strings(AEntry, 'issues') do
  begin
    for mIssue := Low(TAtlasUnitIssue) to High(TAtlasUnitIssue) do
    begin
      if SameText(cIssueNames[mIssue], mName) then
      begin
        Include(Result, mIssue);
      end;
    end;
  end;
end;

/// <summary>Datei des Fundorts; ohne Eintrag (JSON null) gibt es sie dort nicht.</summary>
function FileOf(const AHit: TJSONObject; const AName: string): TAtlasUnitFile;
var
  mFile: TJSONObject;
begin
  Result := Default(TAtlasUnitFile);
  Result.Size := cNoFileSize;
  mFile := TJsonRead.Obj(AHit, AName);
  if mFile = nil then
  begin
    Exit;
  end;
  Result.Exists := True;
  Result.FileName := TJsonRead.Text(mFile, 'file');
  Result.Stamp := TJsonRead.Text(mFile, 'stamp');
  Result.Size := TJsonRead.Int64Or(mFile, 'size', cNoFileSize);
end;

function HitFrom(const AHit: TJSONObject): TAtlasUnitHit;
begin
  Result := Default(TAtlasUnitHit);
  Result.Origin := OriginOf(TJsonRead.Text(AHit, 'origin'));
  Result.Folder := TJsonRead.Text(AHit, 'folder');
  Result.UnitName := TJsonRead.Text(AHit, 'unit');
  Result.Source := FileOf(AHit, 'source');
  Result.Compiled := FileOf(AHit, 'compiled');
end;

function EntryFrom(const AEntry: TJSONObject): TAtlasUnitEntry;
var
  mHits: TArray<TJSONObject>;
  mIndex: Integer;
begin
  Result := Default(TAtlasUnitEntry);
  Result.UnitName := TJsonRead.Text(AEntry, 'unit');
  Result.Issues := IssuesOf(AEntry);
  mHits := TJsonRead.Objects(AEntry, 'hits');
  SetLength(Result.Hits, Length(mHits));
  for mIndex := 0 to High(mHits) do
  begin
    Result.Hits[mIndex] := HitFrom(mHits[mIndex]);
  end;
end;

{ TAtlasUnitSourcesReader }

class function TAtlasUnitSourcesReader.FromJson(const AValue: TJSONValue; out AReport: TAtlasUnitSourcesReport):
  Boolean;
var
  mObject: TJSONObject;
  mEntries: TArray<TJSONObject>;
  mIndex: Integer;
begin
  AReport := Default(TAtlasUnitSourcesReport);
  mObject := TJsonRead.AsObject(AValue);
  Result := (mObject <> nil) and (TJsonRead.Value(mObject, 'units') <> nil);
  if not Result then
  begin
    Exit;
  end;
  AReport.Project := TJsonRead.Text(mObject, 'project');
  AReport.Config := TJsonRead.Text(mObject, 'config');
  AReport.Platform := TJsonRead.Text(mObject, 'platform');
  AReport.Examined := TJsonRead.Int(mObject, 'examined');
  AReport.IssueCount := TJsonRead.Int(mObject, 'issueCount');
  AReport.Uncertain := TJsonRead.Flag(mObject, 'uncertain');
  AReport.OpenFolders := TJsonRead.Strings(mObject, 'openFolders');
  mEntries := TJsonRead.Objects(mObject, 'units');
  SetLength(AReport.Entries, Length(mEntries));
  for mIndex := 0 to High(mEntries) do
  begin
    AReport.Entries[mIndex] := EntryFrom(mEntries[mIndex]);
  end;
end;

class function TAtlasUnitSourcesReader.FromText(const AText: string; out AReport: TAtlasUnitSourcesReport): Boolean;
var
  mValue: TJSONValue;
begin
  AReport := Default(TAtlasUnitSourcesReport);
  mValue := TJsonRead.Parse(AText);
  try
    Result := (mValue <> nil) and FromJson(mValue, AReport);
  finally
    mValue.Free;
  end;
end;

class function TAtlasUnitSourcesReader.Arguments(const AProject: string; AAll: Boolean): string;
begin
  Result := '[{"project":' + TJsonText.Quote(AProject) + ',"all":' + TJsonText.Bool(AAll) + '}]';
end;

class function TAtlasUnitSourcesReader.Logic: TAtlasUnitSourcesLogic;
begin
  Result := Default(TAtlasUnitSourcesLogic);
  Result.Read :=
    function(const AText: string; out AReport: TAtlasUnitSourcesReport): Boolean
    begin
      Result := FromText(AText, AReport);
    end;
  Result.Arguments :=
    function(const AProject: string; AAll: Boolean): string
    begin
      Result := Arguments(AProject, AAll);
    end;
end;

{ TAtlasUnitSourcesPaths }

function Normalized(const AFolder: string): string;
begin
  Result := LowerCase(AFolder.Replace('/', '\'));
  while (Length(Result) > 1) and (Result[Length(Result)] = '\') do
  begin
    Delete(Result, Length(Result), 1);
  end;
end;

class function TAtlasUnitSourcesPaths.SameFolder(const AFirst, ASecond: string): Boolean;
begin
  Result := (AFirst <> '') and (Normalized(AFirst) = Normalized(ASecond));
end;

/// <summary>Zählt die Einträge, deren aufgelöster Ordner AFolder ist.</summary>
function CountMatches(const AResolved: TArray<string>; const AFolder: string): Integer;
var
  mText: string;
begin
  Result := 0;
  for mText in AResolved do
  begin
    if TAtlasUnitSourcesPaths.SameFolder(mText, AFolder) then
    begin
      Inc(Result);
    end;
  end;
end;

/// <summary>Stehen die Treffer schon geschlossen am gewünschten Ende der Liste?</summary>
function AlreadyThere(const AResolved: TArray<string>; const AFolder: string; AAction: TAtlasSearchPathAction;
  AMatches: Integer): Boolean;
var
  mIndex, mFirst: Integer;
begin
  Result := False;
  if AAction = TAtlasSearchPathAction.Remove then
  begin
    Exit;
  end;
  mFirst := 0;
  if AAction = TAtlasSearchPathAction.MoveLast then
  begin
    mFirst := Length(AResolved) - AMatches;
  end;
  Result := True;
  for mIndex := mFirst to mFirst + AMatches - 1 do
  begin
    Result := Result and TAtlasUnitSourcesPaths.SameFolder(AResolved[mIndex], AFolder);
  end;
end;

class function TAtlasUnitSourcesPaths.Apply(const AEntries, AResolved: TArray<string>; const AFolder: string;
  AAction: TAtlasSearchPathAction; out ANew: TArray<string>): Boolean;
var
  mMatches, mIndex: Integer;
  mRest, mMoved: TList<string>;
begin
  ANew := Copy(AEntries);
  mMatches := CountMatches(AResolved, AFolder);
  Result := (mMatches > 0) and (Length(AEntries) = Length(AResolved)) and
    not AlreadyThere(AResolved, AFolder, AAction, mMatches);
  if not Result then
  begin
    Exit;
  end;
  mRest := TList<string>.Create;
  mMoved := TList<string>.Create;
  try
    for mIndex := 0 to High(AEntries) do
    begin
      if SameFolder(AResolved[mIndex], AFolder) then
      begin
        mMoved.Add(AEntries[mIndex]);
      end
      else
      begin
        mRest.Add(AEntries[mIndex]);
      end;
    end;
    if AAction = TAtlasSearchPathAction.MoveFirst then
    begin
      mRest.InsertRange(0, mMoved);
    end
    else if AAction = TAtlasSearchPathAction.MoveLast then
    begin
      mRest.AddRange(mMoved);
    end;
    ANew := mRest.ToArray;
  finally
    mMoved.Free;
    mRest.Free;
  end;
end;

end.
