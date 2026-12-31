/// <summary>Kleine Ausdruckssprache der Skripte mit language="atlas".</summary>
/// <remarks>
/// Kleine Ausdruckssprache der Skripte mit language="atlas" (#2656), ohne Fenster und Open Tools API.
/// Ein Skript besteht aus Zuweisungen, getrennt durch ";" oder Zeilenumbruch:
///   issue := atlas.issue; title := atlas.issueTitle
///   name := atlas.prefix(field, Count)
///   test := 'Test' + atlas.methodName
/// Rechts stehen Werte, mit "+" verkettet:
/// - atlas.issue, atlas.issueTitle, atlas.unitName, atlas.className, atlas.methodName, atlas.testedClass, atlas.date,
///   atlas.user (Groß-/Kleinschreibung egal),
/// - atlas.point(&lt;name&gt;): Wert des Platzhalters name der Vorlage, etwa was der Nutzer dort getippt hat,
/// - atlas.prefix(&lt;art&gt;, &lt;name&gt;) mit art = local, field, parameter oder constant; name ist ein Bezeichner,
///   ein Text in Hochkommas oder ein Wert wie atlas.testedClass. Ergebnis wie die Korrektur der Regel naming-prefix:
///   Count → FCount, count → FCount, FCount bleibt; ohne Präfix bleibt der Name,
/// - Texte in Hochkommas ('' für ein Hochkomma).
/// Ein unbekannter Ausdruck gibt '' und steht in Unknown; die übrigen Zuweisungen gelten weiter.</remarks>
unit Atlas.IDE.Editor.Templates.Internals.Expressions;

interface

uses
  Atlas.IDE.Editor.Templates.Contract;

type
  TAtlasTemplateExpressions = record
  public
    /// <summary>Skript AScript mit den Werten AValues auswerten.</summary>
    class function Run(const AScript: string; const AValues: TAtlasTemplateValues): TAtlasTemplateRun; static;
    /// <summary>Braucht AScript Werte, die nur der Server kennt (Ort, Präfixe, Benutzer)?</summary>
    class function NeedsServer(const AScript: string): Boolean; static;
    /// <summary>Name mit Präfix nach der Regel naming-prefix: APrefix vor AName, erster Buchstabe groß, wenn das
    /// Präfix auf einen Buchstaben endet; trägt AName das Präfix schon oder ist es leer, bleibt AName.</summary>
    class function Prefixed(const AName, APrefix: string): string; static;
    /// <summary>Art zum Namen local, field, parameter, constant; False bei unbekanntem Namen.</summary>
    class function TryKind(const AName: string; out AKind: TAtlasTemplateNameKind): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.Character,
  Atlas.IDE.Base.Foundation.CodeTemplates;

type
{$SCOPEDENUMS ON}
  /// <summary>Einfache Werte hinter "atlas." (ohne Klammern).</summary>
  TAtlasValueName = (Issue, IssueTitle, UnitName, ClassName, MethodName, TestedClass, Date, User);
{$SCOPEDENUMS OFF}

const
  cKindNames: array[TAtlasTemplateNameKind] of string = ('local', 'field', 'parameter', 'constant');
  cAtlasPrefix = 'atlas.';
  /// <summary>Werte hinter "atlas.".</summary>
  cValueNames: array[TAtlasValueName] of string = ('issue', 'issueTitle', 'unitName', 'className', 'methodName',
    'testedClass', 'date', 'user');
  /// <summary>Werte, die nur der Server liefert.</summary>
  cServerValues: array[0..4] of string = ('unitname', 'classname', 'methodname', 'testedclass', 'user');

type
  /// <summary>Auswertung eines Ausdrucks über einen Zeiger in den Text.</summary>
  TExpressionReader = record
    Text: string;
    Position: Integer;
    Values: TAtlasTemplateValues;
    Unknown: TArray<string>;
    procedure SkipBlanks;
    function AtEnd: Boolean;
    function Peek: Char;
    function ReadIdentifier: string;
    function ReadQuoted(out AValue: string): Boolean;
    /// <summary>Wert eines atlas.-Ausdrucks ab Position (hinter "atlas.").</summary>
    function AtlasValue(out AValue: string): Boolean;
    /// <summary>atlas.prefix(art, name) ab "(": Name mit Präfix der Art; False bei falscher Form.</summary>
    function PrefixValue(out AValue: string): Boolean;
    /// <summary>atlas.point(name) ab "(": Wert des Platzhalters; False ohne Klammern oder unbekannter Name.</summary>
    function PointValue(out AValue: string): Boolean;
    /// <summary>Ein Term: Text, atlas.-Ausdruck oder (nur als Argument) ein Bezeichner.</summary>
    function Term(AAllowName: Boolean; out AValue: string): Boolean;
    /// <summary>Terme mit "+" bis zum Ende; Unbekanntes gibt '' und steht in Unknown.</summary>
    function Expression: string;
  end;

function IsNameChar(ACh: Char): Boolean;
begin
  Result := ACh.IsLetterOrDigit or (ACh = '_') or (ACh = '.');
end;

function EndsWithLetter(const AText: string): Boolean;
begin
  Result := (AText <> '') and AText[Length(AText)].IsLetter;
end;

{ TExpressionReader }

procedure TExpressionReader.SkipBlanks;
begin
  while (Position <= Length(Text)) and Text[Position].IsWhiteSpace do
  begin
    Inc(Position);
  end;
end;

function TExpressionReader.AtEnd: Boolean;
begin
  SkipBlanks;
  Result := Position > Length(Text);
end;

function TExpressionReader.Peek: Char;
begin
  SkipBlanks;
  Result := #0;
  if Position <= Length(Text) then
  begin
    Result := Text[Position];
  end;
end;

function TExpressionReader.ReadIdentifier: string;
var
  mStart: Integer;
begin
  SkipBlanks;
  mStart := Position;
  while (Position <= Length(Text)) and IsNameChar(Text[Position]) do
  begin
    Inc(Position);
  end;
  Result := Copy(Text, mStart, Position - mStart);
end;

function TExpressionReader.ReadQuoted(out AValue: string): Boolean;
var
  mBuilder: TStringBuilder;
begin
  AValue := '';
  Result := False;
  SkipBlanks;
  if (Position > Length(Text)) or (Text[Position] <> '''') then
  begin
    Exit;
  end;
  Inc(Position);
  mBuilder := TStringBuilder.Create;
  try
    while not Result and (Position <= Length(Text)) do
    begin
      if Text[Position] <> '''' then
      begin
        mBuilder.Append(Text[Position]);
      end
      else if (Position < Length(Text)) and (Text[Position + 1] = '''') then
      begin
        mBuilder.Append('''');
        Inc(Position);
      end
      else
      begin
        Result := True;
      end;
      Inc(Position);
    end;
    AValue := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

function PlainValue(const AValues: TAtlasTemplateValues; AName: TAtlasValueName): string;
begin
  case AName of
    TAtlasValueName.Issue:
      Result := AValues.Issue;
    TAtlasValueName.IssueTitle:
      Result := AValues.IssueTitle;
    TAtlasValueName.UnitName:
      Result := AValues.UnitName;
    TAtlasValueName.ClassName:
      Result := AValues.ClassName;
    TAtlasValueName.MethodName:
      Result := AValues.MethodName;
    TAtlasValueName.TestedClass:
      Result := AValues.TestedClass;
    TAtlasValueName.Date:
      Result := AValues.Date;
  else
    Result := AValues.User;
  end;
end;

function TryValueName(const AText: string; out AName: TAtlasValueName): Boolean;
var
  mName: TAtlasValueName;
begin
  Result := False;
  AName := TAtlasValueName.Issue;
  for mName := Low(TAtlasValueName) to High(TAtlasValueName) do
  begin
    if not Result and SameText(AText, cValueNames[mName]) then
    begin
      AName := mName;
      Result := True;
    end;
  end;
end;

function TExpressionReader.AtlasValue(out AValue: string): Boolean;
var
  mName: string;
  mValue: TAtlasValueName;
begin
  AValue := '';
  mName := ReadIdentifier;
  if TryValueName(mName, mValue) then
  begin
    AValue := PlainValue(Values, mValue);
    Result := True;
  end
  else if SameText(mName, 'point') then
  begin
    Result := PointValue(AValue);
  end
  else if SameText(mName, 'prefix') then
  begin
    Result := PrefixValue(AValue);
  end
  else
  begin
    Result := False;
  end;
end;

function TExpressionReader.PrefixValue(out AValue: string): Boolean;
var
  mKindName, mArgument: string;
  mKind: TAtlasTemplateNameKind;
begin
  AValue := '';
  Result := False;
  if Peek <> '(' then
  begin
    Exit;
  end;
  Inc(Position);
  mKindName := ReadIdentifier;
  if (Peek <> ',') or not TAtlasTemplateExpressions.TryKind(mKindName, mKind) then
  begin
    Exit;
  end;
  Inc(Position);
  if not Term(True, mArgument) or (Peek <> ')') then
  begin
    Exit;
  end;
  Inc(Position);
  AValue := TAtlasTemplateExpressions.Prefixed(mArgument, Values.Prefixes[mKind]);
  Result := True;
end;

function TExpressionReader.PointValue(out AValue: string): Boolean;
var
  mName: string;
  mPoint: TAtlasCodeTemplatePoint;
begin
  AValue := '';
  Result := False;
  if Peek <> '(' then
  begin
    Exit;
  end;
  Inc(Position);
  mName := ReadIdentifier;
  if Peek <> ')' then
  begin
    Exit;
  end;
  Inc(Position);
  for mPoint in Values.Points do
  begin
    if SameText(mPoint.Name, mName) then
    begin
      AValue := mPoint.Value;
      Exit(True);
    end;
  end;
end;

function TExpressionReader.Term(AAllowName: Boolean; out AValue: string): Boolean;
var
  mName: string;
begin
  AValue := '';
  if Peek = '''' then
  begin
    Exit(ReadQuoted(AValue));
  end;
  if SameText(Copy(Text, Position, Length(cAtlasPrefix)), cAtlasPrefix) then
  begin
    Inc(Position, Length(cAtlasPrefix));
    Exit(AtlasValue(AValue));
  end;
  mName := ReadIdentifier;
  Result := AAllowName and (mName <> '') and (Pos('.', mName) = 0);
  if Result then
  begin
    AValue := mName;
  end;
end;

function TExpressionReader.Expression: string;
var
  mStart: Integer;
  mValue: string;
begin
  Result := '';
  repeat
    SkipBlanks;
    mStart := Position;
    if Term(False, mValue) then
    begin
      Result := Result + mValue;
    end
    else
    begin
      // Bis zum nächsten "+" auf derselben Ebene überspringen und als unbekannt merken.
      while (Position <= Length(Text)) and (Text[Position] <> '+') do
      begin
        Inc(Position);
      end;
      Unknown := Unknown + [Trim(Copy(Text, mStart, Position - mStart))];
    end;
    if Peek <> '+' then
    begin
      Break;
    end;
    Inc(Position);
  until AtEnd;
  if not AtEnd then
  begin
    Unknown := Unknown + [Trim(Copy(Text, Position, MaxInt))];
  end;
end;

/// <summary>Zuweisungen des Skripts: ";" und Zeilenumbrüche trennen, außer in Hochkommas.</summary>
function Statements(const AScript: string): TArray<string>;
var
  mIndex, mStart: Integer;
  mQuoted: Boolean;
begin
  Result := nil;
  mQuoted := False;
  mStart := 1;
  for mIndex := 1 to Length(AScript) + 1 do
  begin
    if mIndex <= Length(AScript) then
    begin
      if AScript[mIndex] = '''' then
      begin
        mQuoted := not mQuoted;
        Continue;
      end;
      if mQuoted or not CharInSet(AScript[mIndex], [';', #13, #10]) then
      begin
        Continue;
      end;
    end;
    if Trim(Copy(AScript, mStart, mIndex - mStart)) <> '' then
    begin
      Result := Result + [Trim(Copy(AScript, mStart, mIndex - mStart))];
    end;
    mStart := mIndex + 1;
  end;
end;

{ TAtlasTemplateExpressions }

class function TAtlasTemplateExpressions.TryKind(const AName: string; out AKind: TAtlasTemplateNameKind): Boolean;
var
  mKind: TAtlasTemplateNameKind;
begin
  for mKind := Low(TAtlasTemplateNameKind) to High(TAtlasTemplateNameKind) do
  begin
    if SameText(AName, cKindNames[mKind]) then
    begin
      AKind := mKind;
      Exit(True);
    end;
  end;
  AKind := TAtlasTemplateNameKind.Local;
  Result := False;
end;

class function TAtlasTemplateExpressions.Prefixed(const AName, APrefix: string): string;
var
  mRest: string;
begin
  Result := AName;
  if (APrefix = '') or (AName = '') then
  begin
    Exit;
  end;
  if (Length(AName) > Length(APrefix)) and AName.StartsWith(APrefix) then
  begin
    mRest := Copy(AName, Length(APrefix) + 1, MaxInt);
    // Hinter einem Präfix aus Buchstaben folgt ein Großbuchstabe oder eine Ziffer (mIndex, nicht menu).
    if not EndsWithLetter(APrefix) or mRest[1].IsUpper or mRest[1].IsDigit then
    begin
      Exit;
    end;
  end;
  if EndsWithLetter(APrefix) then
  begin
    Result := APrefix + AName[1].ToUpper + Copy(AName, 2, MaxInt);
  end
  else
  begin
    Result := APrefix + AName;
  end;
end;

class function TAtlasTemplateExpressions.NeedsServer(const AScript: string): Boolean;
var
  mLower, mName: string;
begin
  mLower := LowerCase(AScript);
  Result := Pos(cAtlasPrefix + 'prefix', mLower) > 0;
  for mName in cServerValues do
  begin
    Result := Result or (Pos(cAtlasPrefix + mName, mLower) > 0);
  end;
end;

class function TAtlasTemplateExpressions.Run(const AScript: string;
  const AValues: TAtlasTemplateValues): TAtlasTemplateRun;
var
  mStatement: string;
  mAssign: Integer;
  mReader: TExpressionReader;
  mPoint: TAtlasCodeTemplatePoint;
begin
  Result := Default(TAtlasTemplateRun);
  for mStatement in Statements(AScript) do
  begin
    mAssign := Pos(':=', mStatement);
    if mAssign = 0 then
    begin
      Result.Unknown := Result.Unknown + [mStatement];
      Continue;
    end;
    mReader := Default(TExpressionReader);
    mReader.Text := Copy(mStatement, mAssign + 2, MaxInt);
    mReader.Position := 1;
    mReader.Values := AValues;
    mPoint.Name := Trim(Copy(mStatement, 1, mAssign - 1));
    mPoint.Value := mReader.Expression;
    Result.Points := Result.Points + [mPoint];
    Result.Unknown := Result.Unknown + mReader.Unknown;
  end;
end;

end.
