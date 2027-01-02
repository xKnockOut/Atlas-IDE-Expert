/// <summary>Freigabe absichern als Schattentext: Vorprüfung im Editor und Lesen der Antwort des Servers.</summary>
/// <remarks>
/// Freigabe absichern als Schattentext (#3254): Nach Enter hinter "X := TKlasse.Create;" schlägt der Anbieter
/// Atlas.IDE.Editor.Typing.Adapters.GuardGhost den Block "try … finally X.Free; end;" vor (bei Result
/// "try … except Result.Free; raise; end;"). Ob und wie, entscheidet der Server mit derselben Absicherung wie in der
/// Vervollständigung (Auslöser Zeilenende, Eintrag mit data.guard = "newLine"); hier stehen die Vorprüfung im
/// Hauptthread und das Umsetzen der Antwort in einen Vorschlag.</remarks>
unit Atlas.IDE.Editor.Typing.Internals.GuardGhost;

interface

uses
  System.JSON,
  System.Generics.Collections,
  Atlas.IDE.Base.Foundation.GhostSuggestions;

type
  TAtlasGuardGhost = class
  public
    /// <summary>Ist ALine leer und steht davor eine Anweisung "… := ….Create…;"? Nur dann lohnt die Anfrage.
    /// </summary>
    class function Candidate(const AText: string; ALine: Integer): Boolean; static;
    /// <summary>Vorschlag für die leere Zeile ALine aus der Antwort der Vervollständigung (CompletionList oder
    /// CompletionItem[]); False ohne Absicherung.</summary>
    class function ProposalOf(AResponse: TJSONValue; ALine: Integer; out AProposal: TAtlasGhostProposal): Boolean;
      static;
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions;

const
  cGuardNewLine = 'newLine';
  cCursorMark = '$0';

/// <summary>Zeilen ALine - 1 und ALine aus AText; False, wenn es sie nicht gibt.</summary>
function TwoLines(const AText: string; ALine: Integer; out APrevious, ACurrent: string): Boolean;
var
  mStart, mEnd, mLine: Integer;
begin
  APrevious := '';
  ACurrent := '';
  Result := False;
  if ALine < 1 then
  begin
    Exit;
  end;
  mStart := 1;
  for mLine := 1 to ALine - 1 do
  begin
    mStart := Pos(#10, AText, mStart) + 1;
    if mStart = 1 then
    begin
      Exit;
    end;
  end;
  mEnd := Pos(#10, AText, mStart);
  if mEnd = 0 then
  begin
    Exit;
  end;
  APrevious := Copy(AText, mStart, mEnd - mStart).TrimRight([#13]);
  mStart := mEnd + 1;
  mEnd := Pos(#10, AText, mStart);
  if mEnd = 0 then
  begin
    mEnd := Length(AText) + 1;
  end;
  ACurrent := Copy(AText, mStart, mEnd - mStart).TrimRight([#13]);
  Result := True;
end;

class function TAtlasGuardGhost.Candidate(const AText: string; ALine: Integer): Boolean;
var
  mPrevious, mCurrent: string;
begin
  Result := TwoLines(AText, ALine, mPrevious, mCurrent) and (Trim(mCurrent) = '') and
    TRegEx.IsMatch(mPrevious, ':=.*\.Create\b.*;\s*(//.*|\{[^}]*\})?$', [roIgnoreCase]);
end;

/// <summary>Einträge der Antwort: CompletionList.items oder das Array selbst; nil bei allem anderen.</summary>
function ItemsOf(AResponse: TJSONValue): TJSONArray;
var
  mItems: TJSONValue;
begin
  mItems := AResponse;
  if AResponse is TJSONObject then
  begin
    mItems := TJSONObject(AResponse).GetValue('items');
  end;
  Result := nil;
  if mItems is TJSONArray then
  begin
    Result := TJSONArray(mItems);
  end;
end;

/// <summary>Text der Absicherung für eine neue Zeile aus AItem; False bei anderen Einträgen.</summary>
function GuardText(AItem: TJSONValue; out AText, ALabel, ADetail: string): Boolean;
var
  mItem, mData, mEdit: TJSONObject;
begin
  Result := False;
  if not (AItem is TJSONObject) then
  begin
    Exit;
  end;
  mItem := TJSONObject(AItem);
  if not (mItem.TryGetValue<TJSONObject>('data', mData) and (mData.GetValue<string>('guard', '') = cGuardNewLine) and
    mItem.TryGetValue<TJSONObject>('textEdit', mEdit)) then
  begin
    Exit;
  end;
  AText := mEdit.GetValue<string>('newText', '');
  ALabel := mItem.GetValue<string>('label', '');
  ADetail := mItem.GetValue<string>('detail', '');
  Result := AText <> '';
end;

class function TAtlasGuardGhost.ProposalOf(AResponse: TJSONValue; ALine: Integer;
  out AProposal: TAtlasGhostProposal): Boolean;
var
  mItems: TJSONArray;
  mText, mLabel, mDetail: string;
  mLines: TArray<string>;
  mIndex, mMark: Integer;
begin
  AProposal := Default(TAtlasGhostProposal);
  mItems := ItemsOf(AResponse);
  Result := False;
  if mItems = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mItems.Count - 1 do
  begin
    Result := GuardText(mItems.Items[mIndex], mText, mLabel, mDetail);
    if Result then
    begin
      Break;
    end;
  end;
  if not Result then
  begin
    Exit;
  end;
  // Die Änderung beginnt hinter dem ";" der Zeile davor: Die erste Zeile ist leer, der Rest ersetzt die leere Zeile.
  mLines := mText.Replace(#13#10, #10).Replace(#13, #10).Split([#10]);
  Result := (Length(mLines) > 1) and (mLines[0] = '');
  if not Result then
  begin
    Exit;
  end;
  AProposal.Lines := Copy(mLines, 1, MaxInt);
  AProposal.CursorLine := ALine + High(AProposal.Lines);
  AProposal.CursorCharacter := Length(AProposal.Lines[High(AProposal.Lines)]);
  for mIndex := 0 to High(AProposal.Lines) do
  begin
    mMark := Pos(cCursorMark, AProposal.Lines[mIndex]);
    if mMark > 0 then
    begin
      AProposal.Lines[mIndex] := AProposal.Lines[mIndex].Remove(mMark - 1, Length(cCursorMark));
      AProposal.CursorLine := ALine + mIndex;
      AProposal.CursorCharacter := mMark - 1;
      Break;
    end;
  end;
  AProposal.Id := cGuardNewLine;
  AProposal.StatusText := mLabel;
  AProposal.Hint := mDetail;
end;

end.
