/// <summary>Wandelt PasDoc-Reste wie "// @param" in XMLDoc-Tags um.</summary>
/// <remarks>
/// Reste aus der Zeit von PasDoc ("// @param", "@returns", "@raises", "@seealso", "@author" …) als XMLDoc-Tags,
/// Teil von Atlas.Common.Pascal.XmlDoc (TXmlDoc.CommentAbove).</remarks>
unit Atlas.Common.Pascal.Internals.XmlDoc.PasDoc;

interface

/// <summary>Zeile "// @tag(...)" aus der Zeit von PasDoc als XMLDoc-Tag: param, returns, raises, seealso und
/// author, version, created, lastmod, since als Anmerkung. Klammern sind optional. Andere Zeilen: False.</summary>
function PasDocXml(const ALine: string; out AXml: string): Boolean;

implementation

uses
  System.SysUtils,
  System.StrUtils;

/// <summary>Zeile "// @tag(...)" aus der Zeit von PasDoc: Tagname klein, Rest ohne Klammern und XML-maskiert, geteilt
/// in erstes Wort und Text. Andere Zeilen: False.</summary>
function PasDocSplit(const ALine: string; out ATag, AName, AText: string): Boolean;
var
  mText, mRest: string;
  mEnd, mSpace: Integer;
begin
  Result := False;
  mText := Trim(ALine);
  if not StartsStr('//', mText) or StartsStr('///', mText) then
  begin
    Exit;
  end;
  mText := Trim(Copy(mText, 3, MaxInt));
  if not StartsStr('@', mText) then
  begin
    Exit;
  end;
  mEnd := 2;
  while (mEnd <= Length(mText)) and CharInSet(mText[mEnd], ['A'..'Z', 'a'..'z']) do
  begin
    Inc(mEnd);
  end;
  ATag := LowerCase(Copy(mText, 2, mEnd - 2));
  mRest := Trim(Copy(mText, mEnd, MaxInt));
  if StartsStr('(', mRest) then
  begin
    mRest := Copy(mRest, 2, MaxInt);
    if EndsStr(')', mRest) then
    begin
      SetLength(mRest, Length(mRest) - 1);
    end;
    mRest := Trim(mRest);
  end;
  mRest := StringReplace(StringReplace(StringReplace(mRest, '&', '&amp;', [rfReplaceAll]), '<', '&lt;',
    [rfReplaceAll]), '>', '&gt;', [rfReplaceAll]);
  mSpace := Pos(' ', mRest);
  AName := mRest;
  AText := '';
  if mSpace > 0 then
  begin
    AName := Copy(mRest, 1, mSpace - 1);
    AText := Trim(Copy(mRest, mSpace + 1, MaxInt));
  end;
  Result := True;
end;

/// <summary>Beschriftung der PasDoc-Tags, die als Anmerkung erscheinen; '' für alle anderen.</summary>
function PasDocNoteLabel(const ATag: string): string;
const
  cTags: array[0..5] of string = ('author', 'authors', 'version', 'created', 'lastmod', 'since');
  cLabels: array[0..5] of string = ('Author', 'Author', 'Version', 'Created', 'Modified', 'Since');
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := Low(cTags) to High(cTags) do
  begin
    if cTags[mIndex] = ATag then
    begin
      Result := cLabels[mIndex];
    end;
  end;
end;

function PasDocXml(const ALine: string; out AXml: string): Boolean;
var
  mTag, mName, mText, mLabel: string;
begin
  AXml := '';
  Result := PasDocSplit(ALine, mTag, mName, mText);
  if not Result then
  begin
    Exit;
  end;
  mLabel := PasDocNoteLabel(mTag);
  if mTag = 'param' then
  begin
    AXml := '<param name="' + mName + '">' + mText + '</param>';
  end
  else if (mTag = 'returns') or (mTag = 'return') then
  begin
    AXml := '<returns>' + Trim(mName + ' ' + mText) + '</returns>';
  end
  else if (mTag = 'raises') or (mTag = 'raise') or (mTag = 'exception') then
  begin
    AXml := '<exception cref="' + mName + '">' + mText + '</exception>';
  end
  else if (mTag = 'seealso') or (mTag = 'see') then
  begin
    AXml := '<seealso cref="' + mName + '"/>';
  end
  else if mLabel <> '' then
  begin
    AXml := '<remarks>' + mLabel + ': ' + Trim(mName + ' ' + mText) + '</remarks>';
  end
  else
  begin
    Result := False;
  end;
end;

end.
