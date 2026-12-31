/// <summary>Suche nach Bedeutung: Argumente, Antwort des Servers und Liste für das Ergebnisfenster.</summary>
/// <remarks>
/// Suche nach Bedeutung im Modul Suche (#2294, search.meaning), ohne VCL und Open Tools API: Argumente für
/// atlas.server.searchMeaning, Lesen der Antwort und die Liste für das Ergebnisfenster von Base. Die Suche selbst
/// macht der Server (Stufe 1 ohne KI); jede Stelle zeigt Name, Art und den Grund („Name: nachlass ≈ rabatt“),
/// gruppiert nach Datei in der Reihenfolge der besten Treffer. Enter springt an die Deklaration.</remarks>
unit Atlas.IDE.Search.Meaning.Providers.Answer;

interface

uses
  Atlas.Plugin.Results.Contract,
  Atlas.IDE.Search.Meaning.Contract;

type
  /// <summary>IAtlasMeaningAnswers ohne Zustand; erzeugt die Shell.</summary>
  TAtlasMeaningAnswers = class(TInterfacedObject, IAtlasMeaningAnswers)
  public const
    /// <summary>So viele Stellen fordert die Suche höchstens an.</summary>
    cLimit = 20;
  public
    /// <inheritdoc/>
    function ArgumentsJson(const AQuestion, AUri: string): string;
    /// <inheritdoc/>
    function Parse(const AJson: string): TAtlasMeaningAnswer;
    /// <inheritdoc/>
    function ItemsOf(const AAnswer: TAtlasMeaningAnswer; const ATitle: string): TAtlasResultsItemList;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections, // Inline-Funktionen von TJSONObject (H2443)
  Atlas.Text.Json,
  Atlas.Text.PathKeys;

{ TAtlasMeaningAnswers }

function TAtlasMeaningAnswers.Parse(const AJson: string): TAtlasMeaningAnswer;
var
  mRoot: TJSONValue;
  mHits: TJSONArray;
  mItem: TJSONValue;
  mHit: TAtlasMeaningHit;
begin
  Result := Default(TAtlasMeaningAnswer);
  mRoot := TJSONObject.ParseJSONValue(AJson);
  try
    if not (mRoot is TJSONObject) then
    begin
      Exit;
    end;
    Result.Answered := True;
    Result.Words := TJSONObject(mRoot).GetValue<Integer>('words', 0);
    Result.Units := TJSONObject(mRoot).GetValue<Integer>('units', 0);
    if not TJSONObject(mRoot).TryGetValue<TJSONArray>('hits', mHits) then
    begin
      Exit;
    end;
    for mItem in mHits do
    begin
      if mItem is TJSONObject then
      begin
        mHit := Default(TAtlasMeaningHit);
        mHit.Name := TJSONObject(mItem).GetValue<string>('name', '');
        mHit.Kind := TJSONObject(mItem).GetValue<string>('kind', '');
        mHit.UnitName := TJSONObject(mItem).GetValue<string>('unit', '');
        mHit.FileName := TJSONObject(mItem).GetValue<string>('file', '');
        mHit.Line := TJSONObject(mItem).GetValue<Integer>('line', 0);
        mHit.Reason := TJSONObject(mItem).GetValue<string>('reason', '');
        Result.Hits := Result.Hits + [mHit];
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

function TAtlasMeaningAnswers.ArgumentsJson(const AQuestion, AUri: string): string;
begin
  Result := '[{"query":' + TJsonText.Quote(AQuestion) + ',"limit":' + IntToStr(cLimit) + ',"uri":' +
    TJsonText.Quote(AUri) + '}]';
end;

function TAtlasMeaningAnswers.ItemsOf(const AAnswer: TAtlasMeaningAnswer;
  const ATitle: string): TAtlasResultsItemList;
var
  mHit: TAtlasMeaningHit;
  mIndex, mGroup: Integer;
  mItem: TAtlasResultsItem;
begin
  Result := Default(TAtlasResultsItemList);
  Result.Owner := cAtlasMeaningOwner;
  Result.Title := ATitle;
  for mIndex := 0 to High(AAnswer.Hits) do
  begin
    mHit := AAnswer.Hits[mIndex];
    mGroup := High(Result.Groups);
    while (mGroup >= 0) and not TPathKeys.Same(Result.Groups[mGroup].FileName, mHit.FileName) do
    begin
      Dec(mGroup);
    end;
    if mGroup < 0 then
    begin
      SetLength(Result.Groups, Length(Result.Groups) + 1);
      mGroup := High(Result.Groups);
      Result.Groups[mGroup].Caption := ExtractFileName(mHit.FileName.Replace('/', PathDelim));
      Result.Groups[mGroup].FileName := mHit.FileName;
    end;
    mItem := Default(TAtlasResultsItem);
    mItem.Id := IntToStr(mIndex);
    mItem.Caption := mHit.Name;
    if mHit.Reason <> '' then
    begin
      mItem.Caption := mItem.Caption + '   ' + mHit.Reason;
    end;
    mItem.FileName := mHit.FileName;
    mItem.Line := mHit.Line;
    Result.Groups[mGroup].Items := Result.Groups[mGroup].Items + [mItem];
  end;
end;

end.
