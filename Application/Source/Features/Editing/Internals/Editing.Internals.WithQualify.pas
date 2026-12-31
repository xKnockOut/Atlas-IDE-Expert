/// <summary>Ausdruck für das Fenster „Auswerten“ um die with-Variable ergänzen, wenn sein erster Name zu einem
/// with-Ausdruck gehört.</summary>
/// <remarks>
/// Ausdruck für das Fenster „Auswerten“ (Strg+F7) um die with-Variable
/// ergänzen: Steht der Ausdruck im Rumpf einer with-Anweisung und gehört sein
/// erster Name zu einem Element dieser Anweisung, kommt das Element davor
/// (`Caption` in `with Form1 do` → `Form1.Caption`). Ob der Name dazugehört,
/// sagt die Namensauflösung des Servers (TWithMemberFunc, innerstes with
/// zuerst). Bei verschachtelten with-Anweisungen kann das Element selbst
/// Mitglied eines äußeren with sein und wird ebenso ergänzt. Ist die
/// Zugehörigkeit nicht eindeutig oder das Element keine einfache Kette (ein
/// Aufruf liefe beim Auswerten noch einmal), bleibt der Ausdruck unverändert.</remarks>
unit Editing.Internals.WithQualify;

interface

uses
  Atlas.Common.Pascal.SyntaxTree,
  Editing.Internals.WithResolution;

type
  /// <summary>Gehört der Name AName an AOffset zu einem Element einer with-Anweisung? Bei Element sind AStatement
  /// die with-Anweisung und AElement der Platz des Elements (0 = erstes nach with).</summary>
  TWithMemberFunc = reference to function(const AName: string; AOffset: Integer; out AStatement: TSyntaxNode;
    out AElement: Integer): TWithOwner;

  TWithQualify = class
  public const
    /// <summary>Höchstens so viele with-Anweisungen ineinander.</summary>
    cMaxDepth = 8;
  public
    /// <summary>Erster Name von AExpression (ohne &amp;); '' ohne, etwa bei "(" oder "@".</summary>
    class function LeadingName(const AExpression: string): string; static;
    /// <summary>AExpression, die an AOffset in AText steht, mit vorangestellten with-Elementen; unverändert
    /// (ohne Leerzeichen am Rand), wenn ihr erster Name zu keinem with gehört oder es nicht eindeutig ist.
    /// </summary>
    class function Qualify(ATree: TSyntaxTree; const AText, AExpression: string; AOffset: Integer;
      const AMember: TWithMemberFunc): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Chars,
  Atlas.Common.Pascal.RoutineBody;

{ TWithQualify }

class function TWithQualify.LeadingName(const AExpression: string): string;
var
  mStart, mIndex: Integer;
begin
  Result := '';
  mStart := 1;
  if TTextChars.CharAt(AExpression, mStart) = '&' then
  begin
    Inc(mStart);
  end;
  if not TTextChars.IsIdentStart(TTextChars.CharAt(AExpression, mStart)) then
  begin
    Exit;
  end;
  mIndex := mStart;
  while TTextChars.IsIdentChar(TTextChars.CharAt(AExpression, mIndex)) do
  begin
    Inc(mIndex);
  end;
  Result := Copy(AExpression, mStart, mIndex - mStart);
end;

/// <summary>Gelten an AOffset die Mitglieder von AElement aus AStatement? Ein Element gilt hinter sich: in den späteren
/// Elementen und im Rumpf (#4591).</summary>
function AppliesAt(AStatement, AElement: TSyntaxNode; AOffset: Integer): Boolean;
begin
  Result := (AOffset >= AElement.EndOffset) and (AOffset < AStatement.EndOffset);
end;

/// <summary>AElements[AIndex]; nil, wenn es das nicht gibt.</summary>
function ElementAt(const AElements: TArray<TSyntaxNode>; AIndex: Integer): TSyntaxNode;
begin
  Result := nil;
  if (AIndex >= 0) and (AIndex <= High(AElements)) then
  begin
    Result := AElements[AIndex];
  end;
end;

class function TWithQualify.Qualify(ATree: TSyntaxTree; const AText, AExpression: string; AOffset: Integer;
  const AMember: TWithMemberFunc): string;
var
  mName, mPrefix, mElementText: string;
  mOffset, mDepth, mElement: Integer;
  mStatement, mItem: TSyntaxNode;
begin
  Result := Trim(AExpression);
  mName := LeadingName(Result);
  if (ATree = nil) or not Assigned(AMember) or (mName = '') or SameText(mName, 'Self') then
  begin
    Exit;
  end;
  mPrefix := '';
  mOffset := AOffset;
  for mDepth := 1 to cMaxDepth do
  begin
    case AMember(mName, mOffset, mStatement, mElement) of
      TWithOwner.Unknown:
        Exit;
      TWithOwner.Other:
        Break;
    else
      // Element: weiter unten.
    end;
    if mStatement = nil then
    begin
      Break;
    end;
    mItem := ElementAt(TWithResolution.Elements(ATree, mStatement), mElement);
    if (mItem <> nil) and not AppliesAt(mStatement, mItem, mOffset) then
    begin
      Break;
    end;
    if (mItem = nil) or not TWithResolution.IsChain(mItem) then
    begin
      Exit;
    end;
    mElementText := Trim(TRoutineBody.TextOf(AText, mItem));
    mPrefix := mElementText + '.' + mPrefix;
    mName := LeadingName(mElementText);
    mOffset := mItem.StartOffset;
    if (mName = '') or SameText(mName, 'Self') then
    begin
      Break;
    end;
  end;
  Result := mPrefix + Result;
end;

end.
