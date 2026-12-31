/// <summary>Parameter und Antworten der Doku-Anfragen des Fensters „Atlas-Doku“ (Baum, Seite, Suche,
/// Webadresse).</summary>
/// <remarks>
/// Parameter und Antworten der Anfragen des Fensters „Atlas-Doku“ (#2430): atlas/docTree, atlas/docPage,
/// atlas/docSearch und atlas/docServe (#2429). Liest das JSON in die Records des Vertrags und baut die Adresse einer
/// Seite in den Webseiten des Doku-Browsers (/doc/Unit/Typ/Mitglied).</remarks>
unit Atlas.IDE.Help.DocBrowser.Internals.Answers;

interface

uses
  Atlas.IDE.Help.DocBrowser.Contract;

type
  TAtlasDocAnswers = class
  public
    /// <summary>{"visibility", "expectedProject"?}; AVisibility "all" zeigt private Mitglieder, AExpectedProject
    /// ist das .dproj, zu dem die IDE einen Baum erwartet ('' = keins).</summary>
    class function TreeParams(const AVisibility, AExpectedProject: string): string; static;
    /// <summary>{"unit", "path"?, "visibility"}.</summary>
    class function PageParams(const AAddress: TAtlasDocAddress; const AVisibility: string): string; static;
    /// <summary>{"query", "limit", "visibility"}.</summary>
    class function SearchParams(const AQuery: string; ALimit: Integer; const AVisibility: string): string; static;
    /// <summary>Liest die Antwort von atlas/docTree in ATree; False, wenn AAnswer kein gültiges JSON mit Baum
    /// ist.</summary>
    class function ParseTree(const AAnswer: string; out ATree: TAtlasDocTreeInfo): Boolean; static;
    /// <summary>Passt der Baum ATree zum Projekt AProjectFile der IDE ('' = keins gespeichert)? Nach einem
    /// Projektwechsel kann der Server noch den Baum der vorigen Projekte liefern. Ohne "projects" (Ordner ohne
    /// Projekt) passt ein Baum mit Units.</summary>
    class function Covers(const ATree: TAtlasDocTreeInfo; const AProjectFile: string): Boolean; static;
    /// <summary>Liest die Antwort von atlas/docPage in APage; False, wenn AAnswer keine Seite enthält.</summary>
    class function ParsePage(const AAnswer: string; out APage: TAtlasDocPage): Boolean; static;
    /// <summary>Liest die Antwort von atlas/docSearch in AResult; False, wenn AAnswer keine Trefferliste
    /// enthält.</summary>
    class function ParseSearch(const AAnswer: string; out AResult: TAtlasDocSearchResult): Boolean; static;
    /// <summary>Liest die Adresse des Doku-Webservers aus der Antwort von atlas/docServe; False ohne Adresse.</summary>
    class function ParseServeUrl(const AAnswer: string; out AUrl: string): Boolean; static;
    /// <summary>Adresse der Seite AAddress auf dem Doku-Webserver ABase (/doc/Unit/Typ/Mitglied); ohne Unit nur ABase
    /// mit Schrägstrich.</summary>
    class function PageUrl(const ABase: string; const AAddress: TAtlasDocAddress): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Documentation.Contract;

/// <summary>Sichtbarkeit für den Server: nur "all" ändert etwas, den Rest filtert das Fenster.</summary>
function VisibilityPair(const AVisibility: string): string;
begin
  Result := '"visibility":' + TJsonText.Quote(AVisibility);
end;

function Parse(const AAnswer: string; out AObject: TJSONObject): TJSONValue;
begin
  AObject := nil;
  Result := nil;
  if AAnswer = '' then
  begin
    Exit;
  end;
  Result := TJSONValue.ParseJSONValue(AAnswer);
  if Result is TJSONObject then
  begin
    AObject := TJSONObject(Result);
  end;
end;

function ItemOf(AObject: TJSONObject): TAtlasDocItem;
begin
  Result := Default(TAtlasDocItem);
  Result.Name := TJsonRead.Text(AObject, 'name');
  Result.Kind := TJsonRead.Text(AObject, 'kind');
  Result.Signature := TJsonRead.Text(AObject, 'signature');
  Result.Summary := TJsonRead.Text(AObject, 'summary');
  Result.Visibility := TJsonRead.Text(AObject, 'visibility');
  Result.Line := TJsonRead.Int(AObject, 'line');
end;

function ItemList(AObject: TJSONObject; const AName: string): TArray<TAtlasDocItem>;
var
  mItems: TJSONArray;
  mIndex, mCount: Integer;
begin
  Result := nil;
  mItems := TJsonRead.Items(AObject, AName);
  if mItems = nil then
  begin
    Exit;
  end;
  SetLength(Result, mItems.Count);
  mCount := 0;
  for mIndex := 0 to mItems.Count - 1 do
  begin
    if mItems.Items[mIndex] is TJSONObject then
    begin
      Result[mCount] := ItemOf(TJSONObject(mItems.Items[mIndex]));
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

function LocationList(AObject: TJSONObject; const AName: string): TArray<TAtlasDocLocation>;
var
  mItems: TJSONArray;
  mItem: TJSONObject;
  mIndex, mCount: Integer;
begin
  Result := nil;
  mItems := TJsonRead.Items(AObject, AName);
  if mItems = nil then
  begin
    Exit;
  end;
  SetLength(Result, mItems.Count);
  mCount := 0;
  for mIndex := 0 to mItems.Count - 1 do
  begin
    if mItems.Items[mIndex] is TJSONObject then
    begin
      mItem := TJSONObject(mItems.Items[mIndex]);
      Result[mCount] := Default(TAtlasDocLocation);
      Result[mCount].Name := TJsonRead.Text(mItem, 'name');
      Result[mCount].UnitName := TJsonRead.Text(mItem, 'unit');
      Result[mCount].FileName := TJsonRead.Text(mItem, 'file');
      Result[mCount].Line := TJsonRead.Int(mItem, 'line');
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

function SkeletonOf(AObject: TJSONObject): TAtlasDocSkeleton;
var
  mValue: TJSONValue;
  mLines: TJSONArray;
  mIndex: Integer;
begin
  Result := Default(TAtlasDocSkeleton);
  mValue := AObject.GetValue('skeleton');
  if not (mValue is TJSONObject) then
  begin
    Exit;
  end;
  Result.Line := TJsonRead.Int(TJSONObject(mValue), 'line');
  mLines := TJsonRead.Items(TJSONObject(mValue), 'lines');
  if mLines = nil then
  begin
    Exit;
  end;
  SetLength(Result.Lines, mLines.Count);
  for mIndex := 0 to mLines.Count - 1 do
  begin
    Result.Lines[mIndex] := mLines.Items[mIndex].Value;
  end;
end;

{ TAtlasDocAnswers }

class function TAtlasDocAnswers.TreeParams(const AVisibility, AExpectedProject: string): string;
begin
  Result := '{' + VisibilityPair(AVisibility);
  if AExpectedProject <> '' then
  begin
    Result := Result + ',"expectedProject":' + TJsonText.Quote(AExpectedProject);
  end;
  Result := Result + '}';
end;

class function TAtlasDocAnswers.PageParams(const AAddress: TAtlasDocAddress; const AVisibility: string): string;
begin
  Result := '{"unit":' + TJsonText.Quote(AAddress.UnitName);
  if AAddress.Path <> '' then
  begin
    Result := Result + ',"path":' + TJsonText.Quote(AAddress.Path);
  end;
  Result := Result + ',' + VisibilityPair(AVisibility) + '}';
end;

class function TAtlasDocAnswers.SearchParams(const AQuery: string; ALimit: Integer; const AVisibility: string): string;
begin
  Result := '{"query":' + TJsonText.Quote(AQuery) + ',"limit":' + IntToStr(ALimit) + ',' +
    VisibilityPair(AVisibility) + '}';
end;

/// <summary>Projekte aus "projects" von atlas/docTree.</summary>
function ProjectsOf(AObject: TJSONObject): TArray<TAtlasDocProjectEntry>;
var
  mItems: TJSONArray;
  mItem: TJSONObject;
  mIndex, mCount: Integer;
begin
  Result := nil;
  mItems := TJsonRead.Items(AObject, 'projects');
  if mItems = nil then
  begin
    Exit;
  end;
  SetLength(Result, mItems.Count);
  mCount := 0;
  for mIndex := 0 to mItems.Count - 1 do
  begin
    if mItems.Items[mIndex] is TJSONObject then
    begin
      mItem := TJSONObject(mItems.Items[mIndex]);
      Result[mCount] := Default(TAtlasDocProjectEntry);
      Result[mCount].FileName := TJsonRead.Text(mItem, 'file');
      Result[mCount].Name := TJsonRead.Text(mItem, 'name');
      Result[mCount].Total := TJsonRead.Int(mItem, 'total');
      Result[mCount].Documented := TJsonRead.Int(mItem, 'documented');
      Result[mCount].Percent := TJsonRead.Float(mItem, 'percent');
      Result[mCount].Units := TJsonRead.Strings(mItem, 'units');
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

class function TAtlasDocAnswers.ParseTree(const AAnswer: string; out ATree: TAtlasDocTreeInfo): Boolean;
var
  mRoot: TJSONValue;
  mObject, mItem: TJSONObject;
  mUnits: TJSONArray;
  mIndex, mCount: Integer;
begin
  ATree := Default(TAtlasDocTreeInfo);
  mRoot := Parse(AAnswer, mObject);
  try
    Result := mObject <> nil;
    if not Result then
    begin
      Exit;
    end;
    ATree.Pending := TJsonRead.Flag(mObject, 'pending');
    ATree.Stale := TJsonRead.Flag(mObject, 'stale');
    ATree.Total := TJsonRead.Int(mObject, 'total');
    ATree.Documented := TJsonRead.Int(mObject, 'documented');
    ATree.Percent := TJsonRead.Float(mObject, 'percent');
    ATree.Projects := ProjectsOf(mObject);
    mUnits := TJsonRead.Items(mObject, 'units');
    if mUnits = nil then
    begin
      Exit;
    end;
    SetLength(ATree.Units, mUnits.Count);
    mCount := 0;
    for mIndex := 0 to mUnits.Count - 1 do
    begin
      if mUnits.Items[mIndex] is TJSONObject then
      begin
        mItem := TJSONObject(mUnits.Items[mIndex]);
        ATree.Units[mCount] := Default(TAtlasDocUnitEntry);
        ATree.Units[mCount].Name := TJsonRead.Text(mItem, 'name');
        ATree.Units[mCount].FileName := TJsonRead.Text(mItem, 'file');
        ATree.Units[mCount].Total := TJsonRead.Int(mItem, 'total');
        ATree.Units[mCount].Documented := TJsonRead.Int(mItem, 'documented');
        ATree.Units[mCount].Percent := TJsonRead.Float(mItem, 'percent');
        Inc(mCount);
      end;
    end;
    SetLength(ATree.Units, mCount);
  finally
    mRoot.Free;
  end;
end;

class function TAtlasDocAnswers.Covers(const ATree: TAtlasDocTreeInfo; const AProjectFile: string): Boolean;
var
  mProject: TAtlasDocProjectEntry;
begin
  if AProjectFile = '' then
  begin
    Exit(True);
  end;
  if Length(ATree.Projects) = 0 then
  begin
    Exit(Length(ATree.Units) > 0);
  end;
  for mProject in ATree.Projects do
  begin
    if TPathKeys.Same(mProject.FileName, AProjectFile) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TAtlasDocAnswers.ParsePage(const AAnswer: string; out APage: TAtlasDocPage): Boolean;
var
  mRoot: TJSONValue;
  mObject: TJSONObject;
begin
  APage := Default(TAtlasDocPage);
  mRoot := Parse(AAnswer, mObject);
  try
    Result := (mObject <> nil) and (TJsonRead.Text(mObject, 'kind') <> '');
    if not Result then
    begin
      Exit;
    end;
    APage.Kind := TJsonRead.Text(mObject, 'kind');
    APage.Name := TJsonRead.Text(mObject, 'name');
    APage.Container := TJsonRead.Text(mObject, 'container');
    APage.UnitName := TJsonRead.Text(mObject, 'unit');
    if APage.IsUnit then
    begin
      APage.UnitName := APage.Name;
    end;
    APage.FileName := TJsonRead.Text(mObject, 'file');
    APage.Line := TJsonRead.Int(mObject, 'line');
    APage.Signature := TJsonRead.Text(mObject, 'signature');
    APage.Visibility := TJsonRead.Text(mObject, 'visibility');
    APage.Doc := TAtlasDoc.FromJson(mObject.GetValue('doc'));
    APage.InheritedFrom := TJsonRead.Text(mObject, 'inheritedFrom');
    APage.Ancestors := LocationList(mObject, 'ancestors');
    APage.Interfaces := LocationList(mObject, 'interfaces');
    APage.Descendants := LocationList(mObject, 'descendants');
    APage.Types := ItemList(mObject, 'types');
    APage.Routines := ItemList(mObject, 'routines');
    APage.Members := ItemList(mObject, 'members');
    APage.Overloads := ItemList(mObject, 'overloads');
    APage.Skeleton := SkeletonOf(mObject);
  finally
    mRoot.Free;
  end;
end;

class function TAtlasDocAnswers.ParseSearch(const AAnswer: string; out AResult: TAtlasDocSearchResult): Boolean;
var
  mRoot: TJSONValue;
  mObject, mItem: TJSONObject;
  mHits: TJSONArray;
  mIndex, mCount: Integer;
begin
  AResult := Default(TAtlasDocSearchResult);
  mRoot := Parse(AAnswer, mObject);
  try
    Result := mObject <> nil;
    if not Result then
    begin
      Exit;
    end;
    if not mObject.TryGetValue<Boolean>('more', AResult.More) then
    begin
      AResult.More := False;
    end;
    mHits := TJsonRead.Items(mObject, 'results');
    if mHits = nil then
    begin
      Exit;
    end;
    SetLength(AResult.Hits, mHits.Count);
    mCount := 0;
    for mIndex := 0 to mHits.Count - 1 do
    begin
      if mHits.Items[mIndex] is TJSONObject then
      begin
        mItem := TJSONObject(mHits.Items[mIndex]);
        AResult.Hits[mCount] := Default(TAtlasDocSearchHit);
        AResult.Hits[mCount].Name := TJsonRead.Text(mItem, 'name');
        AResult.Hits[mCount].Container := TJsonRead.Text(mItem, 'container');
        AResult.Hits[mCount].UnitName := TJsonRead.Text(mItem, 'unit');
        AResult.Hits[mCount].Kind := TJsonRead.Text(mItem, 'kind');
        AResult.Hits[mCount].Match := TJsonRead.Text(mItem, 'match');
        AResult.Hits[mCount].Summary := TJsonRead.Text(mItem, 'summary');
        AResult.Hits[mCount].Line := TJsonRead.Int(mItem, 'line');
        Inc(mCount);
      end;
    end;
    SetLength(AResult.Hits, mCount);
  finally
    mRoot.Free;
  end;
end;

class function TAtlasDocAnswers.ParseServeUrl(const AAnswer: string; out AUrl: string): Boolean;
var
  mRoot: TJSONValue;
  mObject: TJSONObject;
begin
  AUrl := '';
  mRoot := Parse(AAnswer, mObject);
  try
    if mObject <> nil then
    begin
      AUrl := TJsonRead.Text(mObject, 'url');
    end;
  finally
    mRoot.Free;
  end;
  Result := AUrl <> '';
end;

class function TAtlasDocAnswers.PageUrl(const ABase: string; const AAddress: TAtlasDocAddress): string;
var
  mPart: string;
begin
  Result := ABase;
  if (Result <> '') and not Result.EndsWith('/') then
  begin
    Result := Result + '/';
  end;
  if AAddress.IsEmpty then
  begin
    Exit;
  end;
  Result := Result + 'doc/' + AAddress.UnitName;
  if AAddress.Path = '' then
  begin
    Exit;
  end;
  for mPart in AAddress.Path.Split(['.']) do
  begin
    Result := Result + '/' + mPart;
  end;
end;

end.
