/// <summary>JSON-Objekte ändern, ohne zu verlieren, was der Schreibende nicht kennt.</summary>
/// <remarks>
/// Gespeicherte Daten können mehr enthalten, als diese Version von Atlas liest: Felder einer neueren Version oder von
/// Hand eingetragene (#3807). Wer liest, ändert und alles neu schreibt, löscht sie. TJsonMerge überträgt darum nur den
/// Unterschied zweier Stände auf das gespeicherte Objekt. Gelesen und gebaut wird mit TJsonRead und TJsonBuild
/// (Atlas.Text.Json).
/// TryLists führt so auch zwei Stände einer Liste zusammen, die unabhängig voneinander aus demselben entstanden sind,
/// etwa auf zwei Seiten des Optionsdialogs.</remarks>
unit Atlas.Text.Json.Merge;

interface

uses
  System.JSON;

type
  /// <summary>Unterschiede zwischen JSON-Werten übertragen.</summary>
  TJsonMerge = record
  public
    /// <summary>Überträgt auf ATarget jedes Feld, in dem sich AAfter von ABefore unterscheidet: Geändertes an der
    /// Stelle des bisherigen Werts, Neues hinten, was in AAfter fehlt, fällt weg. Alle übrigen Felder von ATarget
    /// bleiben. ABefore und AAfter bleiben unverändert.</summary>
    class procedure ApplyChanges(ATarget, ABefore, AAfter: TJSONObject); static;
    /// <summary>Führt zwei Änderungen AFirst und ASecond derselben Liste ABefore je Eintrag zusammen; ASecond ist die
    /// spätere. Neue Einträge beider bleiben, gelöschte fallen weg, sonst gelten je Feld die Änderungen beider, bei
    /// demselben Feld die spätere. Die Reihenfolge gibt vor, wer Einträge angelegt, gelöscht oder verschoben hat, bei
    /// beiden der spätere. Nur für JSON-Arrays, deren Einträge alle Objekte mit "id" sind; sonst False und AMerged ''.
    /// </summary>
    class function TryLists(const ABefore, AFirst, ASecond: string; out AMerged: string): Boolean; static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONObject (H2443)
  Atlas.Text.Json;

/// <summary>AValue unter AName in AObject, an der Stelle des bisherigen Werts; AObject übernimmt AValue.</summary>
procedure Put(AObject: TJSONObject; const AName: string; AValue: TJSONValue);
var
  mPair: TJSONPair;
begin
  mPair := AObject.Get(AName);
  if mPair <> nil then
  begin
    mPair.JsonValue := AValue;
  end
  else
  begin
    AObject.AddPair(AName, AValue);
  end;
end;

type
  /// <summary>JSON-Array, dessen Einträge sich an "id" wiedererkennen lassen.</summary>
  TKeyedList = class
  private
    /// <summary>Gelesenes Array; nil, wenn der Text keins ist.</summary>
    FRoot: TJSONArray;
    /// <summary>Schlüssel der Einträge in ihrer Reihenfolge: "id", bei der zweiten gleichen mit einem Zusatz.</summary>
    FKeys: TArray<string>;
    /// <summary>Haben alle Einträge einen Schlüssel?</summary>
    FKeyed: Boolean;
    /// <summary>AKey, bei einem schon gelesenen Schlüssel mit einem Zusatz.</summary>
    function UniqueKey(const AKey: string): string;
    /// <summary>Stelle des Eintrags AKey; -1 ohne.</summary>
    function IndexOf(const AKey: string): Integer;
  public
    /// <summary>Liest den Text AJson.</summary>
    constructor Create(const AJson: string);
    destructor Destroy; override;
    /// <summary>Eintrag AKey; nil ohne. Gehört weiter der Liste.</summary>
    function Item(const AKey: string): TJSONObject;
    /// <summary>Dieselben Einträge in derselben Reihenfolge wie AOther, gleich mit welchen Werten?</summary>
    function SameKeysAs(AOther: TKeyedList): Boolean;
    /// <summary>Ist es ein Array, dessen Einträge alle Objekte mit "id" sind?</summary>
    property Keyed: Boolean read FKeyed;
    /// <summary>Schlüssel der Einträge in ihrer Reihenfolge.</summary>
    property Keys: TArray<string> read FKeys;
  end;

{ TKeyedList }

constructor TKeyedList.Create(const AJson: string);
var
  mItem: TJSONValue;
  mKey: string;
begin
  inherited Create;
  FRoot := TJsonRead.ParseArray(AJson);
  FKeyed := FRoot <> nil;
  if not FKeyed then
  begin
    Exit;
  end;
  for mItem in FRoot do
  begin
    mKey := TJsonRead.Text(TJsonRead.AsObject(mItem), 'id');
    FKeyed := FKeyed and (mKey <> '');
    FKeys := FKeys + [UniqueKey(mKey)];
  end;
end;

destructor TKeyedList.Destroy;
begin
  FRoot.Free;
  inherited Destroy;
end;

function TKeyedList.UniqueKey(const AKey: string): string;
var
  mCopies: Integer;
begin
  Result := AKey;
  mCopies := 0;
  while IndexOf(Result) >= 0 do
  begin
    Inc(mCopies);
    Result := AKey + StringOfChar(Char(#1), mCopies);
  end;
end;

function TKeyedList.IndexOf(const AKey: string): Integer;
begin
  Result := High(FKeys);
  while (Result >= 0) and (FKeys[Result] <> AKey) do
  begin
    Dec(Result);
  end;
end;

function TKeyedList.Item(const AKey: string): TJSONObject;
var
  mIndex: Integer;
begin
  Result := nil;
  mIndex := IndexOf(AKey);
  if mIndex >= 0 then
  begin
    Result := TJsonRead.AsObject(FRoot.Items[mIndex]);
  end;
end;

function TKeyedList.SameKeysAs(AOther: TKeyedList): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(FKeys) = Length(AOther.FKeys);
  mIndex := 0;
  while Result and (mIndex < Length(FKeys)) do
  begin
    Result := FKeys[mIndex] = AOther.FKeys[mIndex];
    Inc(mIndex);
  end;
end;

/// <summary>Neuer Eintrag aus den Ständen AFirst und ASecond, die beide aus ABefore entstanden. Ein Stand ist nil, wenn
/// er den Eintrag nicht hat; ohne ABefore gilt von beiden der spätere. Der Aufrufer gibt ihn frei.</summary>
function MergedItem(ABefore, AFirst, ASecond: TJSONObject): TJSONObject;
var
  mSource: TJSONObject;
begin
  mSource := AFirst;
  if (AFirst = nil) or ((ABefore = nil) and (ASecond <> nil)) then
  begin
    mSource := ASecond;
  end;
  Result := mSource.Clone as TJSONObject;
  if (ABefore <> nil) and (mSource <> ASecond) then
  begin
    TJsonMerge.ApplyChanges(Result, ABefore, ASecond);
  end;
end;

/// <summary>Beide Stände AFirst und ASecond zusammen (Regeln an TryLists), als JSON-Text.</summary>
function MergedText(ABefore, AFirst, ASecond: TKeyedList): string;
var
  mResult: TJSONArray;
  mLead, mOther: TKeyedList;
  mKey: string;
begin
  mLead := ASecond;
  mOther := AFirst;
  // Der spätere hat nur Werte geändert: Reihenfolge und neue Einträge kommen vom früheren.
  if ASecond.SameKeysAs(ABefore) then
  begin
    mLead := AFirst;
    mOther := ASecond;
  end;
  mResult := TJSONArray.Create;
  for mKey in mLead.Keys do
  begin
    // Vorher da und im anderen Stand nicht mehr: dort gelöscht.
    if (ABefore.Item(mKey) = nil) or (mOther.Item(mKey) <> nil) then
    begin
      mResult.AddElement(MergedItem(ABefore.Item(mKey), AFirst.Item(mKey), ASecond.Item(mKey)));
    end;
  end;
  for mKey in mOther.Keys do
  begin
    if (ABefore.Item(mKey) = nil) and (mLead.Item(mKey) = nil) then
    begin
      mResult.AddElement(MergedItem(nil, AFirst.Item(mKey), ASecond.Item(mKey)));
    end;
  end;
  Result := TJsonBuild.TextAndFree(mResult);
end;

{ TJsonMerge }

class procedure TJsonMerge.ApplyChanges(ATarget, ABefore, AAfter: TJSONObject);
var
  mPair: TJSONPair;
  mName: string;
begin
  for mPair in ABefore do
  begin
    mName := mPair.JsonString.Value;
    if TJsonRead.Value(AAfter, mName) = nil then
    begin
      ATarget.RemovePair(mName).Free;
    end;
  end;
  for mPair in AAfter do
  begin
    mName := mPair.JsonString.Value;
    if TJsonRead.Json(ABefore, mName) <> mPair.JsonValue.ToJSON then
    begin
      Put(ATarget, mName, mPair.JsonValue.Clone as TJSONValue);
    end;
  end;
end;

class function TJsonMerge.TryLists(const ABefore, AFirst, ASecond: string; out AMerged: string): Boolean;
var
  mBefore, mFirst, mSecond: TKeyedList;
begin
  AMerged := '';
  mFirst := nil;
  mSecond := nil;
  mBefore := TKeyedList.Create(ABefore);
  try
    mFirst := TKeyedList.Create(AFirst);
    mSecond := TKeyedList.Create(ASecond);
    Result := mBefore.Keyed and mFirst.Keyed and mSecond.Keyed;
    if Result then
    begin
      AMerged := MergedText(mBefore, mFirst, mSecond);
    end;
  finally
    mSecond.Free;
    mFirst.Free;
    mBefore.Free;
  end;
end;

end.
