/// <summary>Herkunft einer Ausgabe: Argumente, Antwort des Servers und Liste für das Ergebnisfenster.</summary>
/// <remarks>
/// Herkunft einer Ausgabe im Modul Suche (#2613, search.output), ohne VCL und Open Tools API: Argumente für
/// atlas.server.findOutputSource, Lesen der Antwort und die Liste für das Ergebnisfenster von Base. Den Abgleich
/// macht der Server; je eingefügter Zeile eine Gruppe mit den passenden Mustern, beste zuerst, jedes mit Stelle,
/// eingesetzten Werten und dem Text der anderen Sprache. Enter springt an das Muster.</remarks>
unit Atlas.IDE.Search.OutputSource.Providers.Answer;

interface

uses
  Atlas.Plugin.Results.Contract,
  Atlas.IDE.Search.OutputSource.Contract;

type
  /// <summary>IAtlasOutputAnswers ohne Zustand; erzeugt die Shell.</summary>
  TAtlasOutputAnswers = class(TInterfacedObject, IAtlasOutputAnswers)
  public const
    /// <summary>Muster je Zeile.</summary>
    cLimit = 5;
  public
    /// <inheritdoc/>
    function ArgumentsJson(const AText: string): string;
    /// <inheritdoc/>
    function Parse(const AJson: string): TAtlasOutputAnswer;
    /// <inheritdoc/>
    function ItemsOf(const AAnswer: TAtlasOutputAnswer; const ATitle: string): TAtlasResultsItemList;
    /// <summary>Text eines Musters: „Datei:Zeile  'Muster'  Werte  · 'andere Sprache'“ (Zeile ab 1).</summary>
    class function CaptionOf(const AMatch: TAtlasOutputMatch): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections, // Inline-Funktionen von TJSONObject (H2443)
  Atlas.Text.Json;

function MatchOf(const AItem: TJSONObject): TAtlasOutputMatch;
begin
  Result := Default(TAtlasOutputMatch);
  Result.Pattern := AItem.GetValue<string>('pattern', '');
  Result.FileName := AItem.GetValue<string>('file', '');
  Result.Line := AItem.GetValue<Integer>('line', 0);
  Result.Values := AItem.GetValue<string>('values', '');
  Result.Partner := AItem.GetValue<string>('partner', '');
end;

function LineOf(const AItem: TJSONObject): TAtlasOutputLine;
var
  mMatches: TJSONArray;
  mMatch: TJSONValue;
  mCount: Integer;
begin
  Result := Default(TAtlasOutputLine);
  Result.Text := AItem.GetValue<string>('text', '');
  if not AItem.TryGetValue<TJSONArray>('matches', mMatches) then
  begin
    Exit;
  end;
  SetLength(Result.Matches, mMatches.Count);
  mCount := 0;
  for mMatch in mMatches do
  begin
    if mMatch is TJSONObject then
    begin
      Result.Matches[mCount] := MatchOf(TJSONObject(mMatch));
      Inc(mCount);
    end;
  end;
  SetLength(Result.Matches, mCount);
end;

{ TAtlasOutputAnswers }

function TAtlasOutputAnswers.Parse(const AJson: string): TAtlasOutputAnswer;
var
  mRoot: TJSONValue;
  mLines: TJSONArray;
  mItem: TJSONValue;
  mCount: Integer;
begin
  Result := Default(TAtlasOutputAnswer);
  mRoot := TJSONObject.ParseJSONValue(AJson);
  try
    if not (mRoot is TJSONObject) then
    begin
      Exit;
    end;
    Result.Answered := True;
    Result.Units := TJSONObject(mRoot).GetValue<Integer>('units', 0);
    if not TJSONObject(mRoot).TryGetValue<TJSONArray>('lines', mLines) then
    begin
      Exit;
    end;
    SetLength(Result.Lines, mLines.Count);
    mCount := 0;
    for mItem in mLines do
    begin
      if mItem is TJSONObject then
      begin
        Result.Lines[mCount] := LineOf(TJSONObject(mItem));
        Inc(mCount);
      end;
    end;
    SetLength(Result.Lines, mCount);
  finally
    mRoot.Free;
  end;
end;

function TAtlasOutputAnswers.ArgumentsJson(const AText: string): string;
begin
  Result := '[{"text":' + TJsonText.Quote(AText) + ',"limit":' + IntToStr(cLimit) + '}]';
end;

class function TAtlasOutputAnswers.CaptionOf(const AMatch: TAtlasOutputMatch): string;
begin
  Result := ExtractFileName(AMatch.FileName.Replace('/', PathDelim)) + ':' + IntToStr(AMatch.Line + 1) + '   ' +
    QuotedStr(AMatch.Pattern);
  if AMatch.Values <> '' then
  begin
    Result := Result + '   ' + AMatch.Values;
  end;
  if AMatch.Partner <> '' then
  begin
    Result := Result + '   · ' + QuotedStr(AMatch.Partner);
  end;
end;

function TAtlasOutputAnswers.ItemsOf(const AAnswer: TAtlasOutputAnswer; const ATitle: string): TAtlasResultsItemList;
var
  mLine, mMatch, mGroup: Integer;
  mItem: TAtlasResultsItem;
begin
  Result := Default(TAtlasResultsItemList);
  Result.Owner := cAtlasOutputOwner;
  Result.Title := ATitle;
  SetLength(Result.Groups, AAnswer.TracedLines);
  mGroup := 0;
  for mLine := 0 to High(AAnswer.Lines) do
  begin
    if Length(AAnswer.Lines[mLine].Matches) = 0 then
    begin
      Continue;
    end;
    Result.Groups[mGroup].Caption := AAnswer.Lines[mLine].Text;
    Result.Groups[mGroup].FileName := AAnswer.Lines[mLine].Matches[0].FileName;
    SetLength(Result.Groups[mGroup].Items, Length(AAnswer.Lines[mLine].Matches));
    for mMatch := 0 to High(AAnswer.Lines[mLine].Matches) do
    begin
      mItem := Default(TAtlasResultsItem);
      mItem.Id := IntToStr(mLine) + ':' + IntToStr(mMatch);
      mItem.Caption := CaptionOf(AAnswer.Lines[mLine].Matches[mMatch]);
      mItem.FileName := AAnswer.Lines[mLine].Matches[mMatch].FileName;
      mItem.Line := AAnswer.Lines[mLine].Matches[mMatch].Line;
      Result.Groups[mGroup].Items[mMatch] := mItem;
    end;
    Inc(mGroup);
  end;
end;

end.
