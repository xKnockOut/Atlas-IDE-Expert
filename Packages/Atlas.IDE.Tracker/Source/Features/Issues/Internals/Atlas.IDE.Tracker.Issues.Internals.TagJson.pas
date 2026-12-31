/// <summary>Tags eines Issues (#3803): im Zwischenspeicher als JSON schreiben und lesen, aus den Antworten der Tracker
/// seitenweise lesen.</summary>
/// <remarks>
/// Der Zwischenspeicher ist gemeinsam für „Meine Issues“, die Vorschau und das Board. Alte Dateien ohne Tags liefern
/// keine; ihre Fassung bleibt, die Tags kommen mit dem nächsten Laden. Die Antworten lesen darüber GitHub (GitHubTags)
/// und YouTrack (YouTrackTags).
/// </remarks>
unit Atlas.IDE.Tracker.Issues.Internals.TagJson;

interface

uses
  System.JSON,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Tags;

type
  /// <summary>Liest ein Tag aus einem Eintrag des Trackers; ohne Kennung oder Namen zählt es nicht.</summary>
  TAtlasTagReader = reference to function(AItem: TJSONObject): TAtlasIssueTag;

  /// <summary>Holt die Seite ab dem Eintrag ASkip (0, 100, …) als AText.</summary>
  TAtlasTagPageReader = reference to function(ASkip: Integer; out AText: string;
    out AError: TAtlasCiFetchError): Boolean;

  /// <summary>Liest und schreibt das Feld „tags“ eines JSON-Objekts und die Antworten der Tracker.</summary>
  TAtlasTagJson = class
  public const
    /// <summary>Einträge je Seite der Auswahl; mehr gibt GitHub nicht her.</summary>
    cPageSize = 100;
  public
    /// <summary>Schreibt ATags nach AObject; ohne Tags entsteht kein Feld.</summary>
    class procedure Save(AObject: TJSONObject; const ATags: TArray<TAtlasIssueTag>); static;
    /// <summary>Liest die Tags aus AObject, höchstens cMaxTags; Einträge ohne Kennung oder Namen entfallen.</summary>
    class function Load(AObject: TJSONObject): TArray<TAtlasIssueTag>; static;
    /// <summary>Tags aus AItems über AReader, höchstens AMax.</summary>
    class function Read(const AItems: TArray<TJSONObject>; const AReader: TAtlasTagReader;
      AMax: Integer): TArray<TAtlasIssueTag>; static;
    /// <summary>Auswahl aus allen Seiten von APage über AReader, höchstens TAtlasIssueTag.cMaxChoices. False mit dem
    /// Grund, wenn eine Seite fehlt oder keine Liste ist.</summary>
    class function LoadPages(const APage: TAtlasTagPageReader; const AReader: TAtlasTagReader;
      out ATags: TArray<TAtlasIssueTag>; out AError: TAtlasCiFetchError): Boolean; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Text.Json;

const
  /// <summary>Name des Feldes.</summary>
  cTags = 'tags';
  /// <summary>Namen der Felder eines Tags.</summary>
  cId = 'id';
  cName = 'name';
  cBack = 'back';
  cFore = 'fore';

{ TAtlasTagJson }

class procedure TAtlasTagJson.Save(AObject: TJSONObject; const ATags: TArray<TAtlasIssueTag>);
var
  mTags: TJSONArray;
  mItem: TJSONObject;
  mTag: TAtlasIssueTag;
begin
  if Length(ATags) = 0 then
  begin
    Exit;
  end;
  mTags := TJSONArray.Create;
  AObject.AddPair(cTags, mTags);
  for mTag in ATags do
  begin
    mItem := TJSONObject.Create;
    mTags.AddElement(mItem);
    mItem.AddPair(cId, mTag.Id);
    mItem.AddPair(cName, mTag.Name);
    mItem.AddPair(cBack, mTag.Back);
    mItem.AddPair(cFore, mTag.Fore);
  end;
end;

class function TAtlasTagJson.Load(AObject: TJSONObject): TArray<TAtlasIssueTag>;
begin
  Result := Read(TJsonRead.Objects(AObject, cTags),
    function(AItem: TJSONObject): TAtlasIssueTag
    begin
      Result := TAtlasIssueTag.Create(TJsonRead.TrimmedText(AItem, cId), TJsonRead.TrimmedText(AItem, cName),
        TJsonRead.Text(AItem, cBack), TJsonRead.Text(AItem, cFore));
    end, TAtlasIssueTag.cMaxTags);
end;

class function TAtlasTagJson.Read(const AItems: TArray<TJSONObject>; const AReader: TAtlasTagReader;
  AMax: Integer): TArray<TAtlasIssueTag>;
var
  mItem: TJSONObject;
  mTag: TAtlasIssueTag;
begin
  Result := nil;
  for mItem in AItems do
  begin
    mTag := AReader(mItem);
    if (mTag.Id <> '') and (mTag.Name <> '') and (Length(Result) < AMax) then
    begin
      Result := Result + [mTag];
    end;
  end;
end;

/// <summary>Hängt die Tags aus der Liste AText über AReader an ATags an; ACount ist die Zahl der Einträge. False,
/// wenn AText keine Liste ist.</summary>
function AppendPage(const AText: string; const AReader: TAtlasTagReader; var ATags: TArray<TAtlasIssueTag>;
  out ACount: Integer): Boolean;
var
  mList: TJSONArray;
  mItem: TJSONValue;
  mItems: TArray<TJSONObject>;
begin
  ACount := 0;
  mItems := nil;
  mList := TJsonRead.ParseArray(AText);
  try
    Result := mList <> nil;
    if Result then
    begin
      for mItem in mList do
      begin
        if mItem is TJSONObject then
        begin
          mItems := mItems + [TJSONObject(mItem)];
        end;
      end;
      ACount := mList.Count;
      ATags := ATags + TAtlasTagJson.Read(mItems, AReader, TAtlasIssueTag.cMaxChoices - Length(ATags));
    end;
  finally
    mList.Free;
  end;
end;

class function TAtlasTagJson.LoadPages(const APage: TAtlasTagPageReader; const AReader: TAtlasTagReader;
  out ATags: TArray<TAtlasIssueTag>; out AError: TAtlasCiFetchError): Boolean;
var
  mSkip, mCount: Integer;
  mText: string;
begin
  ATags := nil;
  mSkip := 0;
  repeat
    mCount := 0;
    Result := APage(mSkip, mText, AError);
    if Result and not AppendPage(mText, AReader, ATags, mCount) then
    begin
      AError := TAtlasCiFetchError.Invalid;
      Result := False;
    end;
    Inc(mSkip, cPageSize);
    // Eine angefangene Seite ist die letzte.
  until (mCount < cPageSize) or (mSkip >= TAtlasIssueTag.cMaxChoices);
  if not Result then
  begin
    ATags := nil;
  end;
end;

end.
