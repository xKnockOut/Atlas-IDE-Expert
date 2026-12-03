unit Atlas.IDE.Search.Find.RegexSnippets;

// Regex-Bausteine der Suchleiste (#2293), ohne VCL und Open Tools API: die eingebauten Bausteine für das Suchfeld
// (Allgemein, Delphi) und das Ersetzen-Feld, eigene aus search.regexSnippets (JSON-Liste aus name und pattern;
// ungültige fallen mit Fehler heraus, höchstens cMaxOwn) und das Einfügen an der Markierung eines Felds. Die
// Namen der eingebauten Bausteine kennt die Leiste (Texte in beiden Sprachen), die Ausdrücke bleiben gleich.

interface

uses
  Atlas.IDE.Search.Find.Contract;

type
  TAtlasRegexSnippets = class(TInterfacedObject, IAtlasRegexSnippets)
  public const
    /// <summary>Höchstzahl eigener Bausteine.</summary>
    cMaxOwn = 50;
  public
    function Search: TArray<TAtlasRegexSnippet>;
    function Replace: TArray<TAtlasRegexSnippet>;
    function Own(const AJson: string; out AErrors: TArray<TAtlasRegexSnippetError>): TArray<TAtlasRegexSnippet>;
    function Insert(const AText: string; ASelStart, ASelLength: Integer; const ASnippet: TAtlasRegexSnippet):
      TAtlasRegexSnippetInsert;
    /// <summary>Eingebauter Baustein AId.</summary>
    class function Builtin(AId: TAtlasRegexSnippetId): TAtlasRegexSnippet; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.IDE.Search.Find.Matching;

type
  TBuiltinRow = record
    Group: TAtlasRegexSnippetGroup;
    Pattern: string;
    Example: string;
    NeedsComments: Boolean;
  end;

function Row(AGroup: TAtlasRegexSnippetGroup; const APattern, AExample: string; ANeedsComments: Boolean): TBuiltinRow;
begin
  Result.Group := AGroup;
  Result.Pattern := APattern;
  Result.Example := AExample;
  Result.NeedsComments := ANeedsComments;
end;

function BuiltinRow(AId: TAtlasRegexSnippetId): TBuiltinRow;
begin
  case AId of
    TAtlasRegexSnippetId.WordBoundary:
      Result := Row(TAtlasRegexSnippetGroup.General, '\b', '\bFoo\b', False);
    TAtlasRegexSnippetId.AnyLazy:
      Result := Row(TAtlasRegexSnippetGroup.General, '.*?', 'Begin.*?End', False);
    TAtlasRegexSnippetId.Group:
      Result := Row(TAtlasRegexSnippetGroup.General, '()', '(Foo|Bar)', False);
    TAtlasRegexSnippetId.LineStart:
      Result := Row(TAtlasRegexSnippetGroup.General, '^', '^\s*end;', False);
    TAtlasRegexSnippetId.LineEnd:
      Result := Row(TAtlasRegexSnippetGroup.General, '$', ';\s*$', False);
    TAtlasRegexSnippetId.Digits:
      Result := Row(TAtlasRegexSnippetGroup.General, '\d+', '42', False);
    TAtlasRegexSnippetId.StringLiteral:
      Result := Row(TAtlasRegexSnippetGroup.Delphi, '''(?:[^'']|'''')*''', '''it''''s''', True);
    TAtlasRegexSnippetId.Identifier:
      Result := Row(TAtlasRegexSnippetGroup.Delphi, '&?[A-Za-z_]\w*', '&Type', False);
    TAtlasRegexSnippetId.TypeCast:
      Result := Row(TAtlasRegexSnippetGroup.Delphi, '\bT\w+\(', 'TButton(Sender)', False);
    TAtlasRegexSnippetId.Directive:
      Result := Row(TAtlasRegexSnippetGroup.Delphi, '\{\$IF(?:N?DEF)?\b[^}]*\}', '{$IFDEF DEBUG}', True);
    TAtlasRegexSnippetId.MethodHead:
      Result := Row(TAtlasRegexSnippetGroup.Delphi, '^\s*(procedure|function)\s+\w+\.\w+',
        'procedure TFoo.Bar;', False);
    TAtlasRegexSnippetId.HexNumber:
      Result := Row(TAtlasRegexSnippetGroup.Delphi, '\$[0-9A-Fa-f]+\b', '$FF00', False);
    TAtlasRegexSnippetId.LineComment:
      Result := Row(TAtlasRegexSnippetGroup.Delphi, '//.*$', '// TODO', True);
    TAtlasRegexSnippetId.BraceComment:
      Result := Row(TAtlasRegexSnippetGroup.Delphi, '\{(?!\$)[^}]*\}', '{ note }', True);
    TAtlasRegexSnippetId.ParenComment:
      Result := Row(TAtlasRegexSnippetGroup.Delphi, '\(\*.*?\*\)', '(* old *)', True);
    TAtlasRegexSnippetId.ReplaceWhole:
      Result := Row(TAtlasRegexSnippetGroup.Replace, '$0', '', False);
    TAtlasRegexSnippetId.ReplaceGroup:
      Result := Row(TAtlasRegexSnippetGroup.Replace, '$1', '', False);
    TAtlasRegexSnippetId.ReplaceNamed:
      Result := Row(TAtlasRegexSnippetGroup.Replace, '${name}', '', False);
    TAtlasRegexSnippetId.ReplaceDollar:
      Result := Row(TAtlasRegexSnippetGroup.Replace, '$$', '', False);
  else
    Result := Row(TAtlasRegexSnippetGroup.Own, '', '', False);
  end;
end;

/// <summary>Eingebaute Bausteine der Gruppen AGroups in der Reihenfolge der Ids.</summary>
function BuiltinsOf(const AGroups: array of TAtlasRegexSnippetGroup): TArray<TAtlasRegexSnippet>;
var
  mGroup: TAtlasRegexSnippetGroup;
  mId: TAtlasRegexSnippetId;
  mList: TList<TAtlasRegexSnippet>;
begin
  mList := TList<TAtlasRegexSnippet>.Create;
  try
    for mGroup in AGroups do
    begin
      for mId := Succ(TAtlasRegexSnippetId.Own) to High(TAtlasRegexSnippetId) do
      begin
        if BuiltinRow(mId).Group = mGroup then
        begin
          mList.Add(TAtlasRegexSnippets.Builtin(mId));
        end;
      end;
    end;
    Result := mList.ToArray;
  finally
    mList.Free;
  end;
end;

function Error(const AName, ADetail: string): TAtlasRegexSnippetError;
begin
  Result.Name := AName;
  Result.Detail := ADetail;
end;

/// <summary>Eigener Baustein aus AValue; False mit AError, wenn Angaben fehlen oder der Ausdruck ungültig ist.
/// </summary>
function ReadOwn(AValue: TJSONValue; AIndex: Integer; out ASnippet: TAtlasRegexSnippet;
  out AError: TAtlasRegexSnippetError): Boolean;
var
  mName, mPattern, mDetail: string;
begin
  ASnippet := Default(TAtlasRegexSnippet);
  AError := Error('#' + IntToStr(AIndex + 1), '');
  Result := False;
  if not (AValue is TJSONObject) then
  begin
    Exit;
  end;
  mName := Trim(TJSONObject(AValue).GetValue<string>('name', ''));
  mPattern := TJSONObject(AValue).GetValue<string>('pattern', '');
  if mName <> '' then
  begin
    AError.Name := mName;
  end;
  if (mName = '') or (mPattern = '') then
  begin
    Exit;
  end;
  if not TAtlasSearchRegex.Check(mPattern, mDetail) then
  begin
    AError.Detail := mDetail;
    Exit;
  end;
  ASnippet.Id := TAtlasRegexSnippetId.Own;
  ASnippet.Group := TAtlasRegexSnippetGroup.Own;
  ASnippet.Name := mName;
  ASnippet.Pattern := mPattern;
  Result := True;
end;

{ TAtlasRegexSnippets }

class function TAtlasRegexSnippets.Builtin(AId: TAtlasRegexSnippetId): TAtlasRegexSnippet;
var
  mRow: TBuiltinRow;
begin
  mRow := BuiltinRow(AId);
  Result := Default(TAtlasRegexSnippet);
  Result.Id := AId;
  Result.Group := mRow.Group;
  Result.Pattern := mRow.Pattern;
  Result.Example := mRow.Example;
  Result.NeedsComments := mRow.NeedsComments;
  Result.Wraps := AId = TAtlasRegexSnippetId.Group;
end;

function TAtlasRegexSnippets.Search: TArray<TAtlasRegexSnippet>;
begin
  Result := BuiltinsOf([TAtlasRegexSnippetGroup.General, TAtlasRegexSnippetGroup.Delphi]);
end;

function TAtlasRegexSnippets.Replace: TArray<TAtlasRegexSnippet>;
begin
  Result := BuiltinsOf([TAtlasRegexSnippetGroup.Replace]);
end;

function TAtlasRegexSnippets.Own(const AJson: string; out AErrors: TArray<TAtlasRegexSnippetError>):
  TArray<TAtlasRegexSnippet>;
var
  mRoot: TJSONValue;
  mItems: TJSONArray;
  mIndex: Integer;
  mSnippet: TAtlasRegexSnippet;
  mError: TAtlasRegexSnippetError;
begin
  Result := nil;
  AErrors := nil;
  if Trim(AJson) = '' then
  begin
    Exit;
  end;
  mRoot := TJSONObject.ParseJSONValue(AJson);
  try
    if not (mRoot is TJSONArray) then
    begin
      AErrors := [Error('search.regexSnippets', '')];
      Exit;
    end;
    mItems := TJSONArray(mRoot);
    for mIndex := 0 to mItems.Count - 1 do
    begin
      if Length(Result) >= cMaxOwn then
      begin
        Break;
      end;
      if ReadOwn(mItems.Items[mIndex], mIndex, mSnippet, mError) then
      begin
        Result := Result + [mSnippet];
      end
      else
      begin
        AErrors := AErrors + [mError];
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

function TAtlasRegexSnippets.Insert(const AText: string; ASelStart, ASelLength: Integer;
  const ASnippet: TAtlasRegexSnippet): TAtlasRegexSnippetInsert;
var
  mStart, mLength: Integer;
  mSelected, mPiece: string;
begin
  mStart := ASelStart;
  if mStart < 0 then
  begin
    mStart := 0;
  end;
  if mStart > Length(AText) then
  begin
    mStart := Length(AText);
  end;
  mLength := ASelLength;
  if (mLength < 0) or (mStart + mLength > Length(AText)) then
  begin
    mLength := Length(AText) - mStart;
  end;
  mSelected := Copy(AText, mStart + 1, mLength);
  if ASnippet.Wraps and (Length(ASnippet.Pattern) >= 2) then
  begin
    // Gruppe: Markierung in die Klammern, Schreibmarke vor die schließende.
    mPiece := Copy(ASnippet.Pattern, 1, 1) + mSelected + Copy(ASnippet.Pattern, 2, MaxInt);
    Result.Caret := mStart + 1 + Length(mSelected);
  end
  else
  begin
    mPiece := ASnippet.Pattern;
    Result.Caret := mStart + Length(mPiece);
  end;
  Result.Text := Copy(AText, 1, mStart) + mPiece + Copy(AText, mStart + mLength + 1, MaxInt);
end;

end.
