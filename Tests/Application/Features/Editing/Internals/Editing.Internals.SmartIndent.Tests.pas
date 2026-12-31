unit Editing.Internals.SmartIndent.Tests;

interface

uses
  DUnitX.TestFramework,
  Editing.Internals.SmartIndent;

type
  /// <summary>Einrückung beim Tippen (#1827): neue Zeile (#1828), Schlusswort (#1829), String teilen (#1831),
  /// Spalte fürs Einfügen (#1832).</summary>
  [TestFixture]
  TSmartIndentTests = class
  private
    /// <summary>ALines nach Enter (ALine ist die neue Zeile) mit den Änderungen; Zeilen mit "/" verbunden, die
    /// Schreibmarke als "|"; '-' ohne Antwort.</summary>
    function Entered(const ALines: TArray<string>; ALine: Integer; const AOptions: TSmartIndentOptions): string;
      overload;
    function Entered(const ALines: TArray<string>; ALine: Integer): string; overload;
  public
    [Test]
    procedure IndentsAfterBlockOpeners;
    [Test]
    procedure ReturnsAfterSingleStatement;
    [Test]
    procedure FollowsExistingIndentation;
    [Test]
    procedure AlignsInOpenBracket;
    [Test]
    procedure IndentsContinuation;
    [Test]
    procedure OutdentsClosers;
    [Test]
    procedure OutdentsBeginAfterHeader;
    [Test]
    procedure KeepsIndentedBeginStyle;
    [Test]
    procedure SplitsStringIndented;
    [Test]
    procedure SplitsStringAligned;
    [Test]
    procedure KeepsCommentsAndStringsEnds;
    [Test]
    procedure HonoursSwitches;
    [Test]
    procedure UsesTabsAndIndentSize;
    [Test]
    procedure GivesColumnForPaste;
    [Test]
    procedure WindowStartsAtRoutineHeader;
    [Test]
    procedure WindowMatchesWholeFile;
    [Test]
    procedure BeginStyleFromOtherRoutines;
    /// <summary>smartIndent.afterThenDo (#3320): keep, indent.</summary>
    [Test]
    procedure KeepsColumnAfterThenDo;
    /// <summary>auto (#3317): Stil der Datei hinter then/else/do.</summary>
    [Test]
    procedure FollowsFileStyleAfterThenDo;
    /// <summary>auto ohne Beispiele in der Datei (#3317): Stil des Projekts; mit Beispielen nicht gefragt.</summary>
    [Test]
    procedure FollowsProjectStyleWithoutExamples;
    /// <summary>Zählung für den Stil des Projekts (#3317).</summary>
    [Test]
    procedure CountsThenDoStyle;
    /// <summary>Unfertige Bedingung (#3328): nicht einrücken.</summary>
    [Test]
    procedure NoIndentAfterEmptyCondition;
    /// <summary>begin beim Tippen sofort zurück (#3322): Spalte des Kopfs nach dem Stil der Datei.</summary>
    [Test]
    procedure OutdentsTypedBegin;
    [Test]
    [Category('Benchmark')]
    procedure LargeUnitStaysFast;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Diagnostics,
  Atlas.Common.Documents.Contract;

const
  cLF = #10;

/// <summary>Zeichenindex von APosition in ALines (Zeilen mit LF verbunden).</summary>
function OffsetOf(const ALines: TArray<string>; const APosition: TTextPosition): Integer;
var
  mLine: Integer;
begin
  Result := 0;
  for mLine := 0 to APosition.Line - 1 do
  begin
    Inc(Result, Length(ALines[mLine]) + 1);
  end;
  Inc(Result, APosition.Character);
end;

{ TSmartIndentTests }

function TSmartIndentTests.Entered(const ALines: TArray<string>; ALine: Integer;
  const AOptions: TSmartIndentOptions): string;
var
  mResult: TSmartIndentResult;
  mText: string;
  mIndex, mCursor, mStart, mEnd: Integer;
begin
  if not TSmartIndent.AfterEnter(string.Join(cLF, ALines), ALine, AOptions, mResult) then
  begin
    Exit('-');
  end;
  mText := string.Join(cLF, ALines);
  mCursor := OffsetOf(ALines, mResult.Cursor);
  // Rückwärts anwenden, damit die vorderen Positionen gelten; die Schreibmarke zählt nach den Änderungen.
  for mIndex := High(mResult.Edits) downto 0 do
  begin
    mStart := OffsetOf(ALines, mResult.Edits[mIndex].Range.StartPos);
    mEnd := OffsetOf(ALines, mResult.Edits[mIndex].Range.EndPos);
    mText := Copy(mText, 1, mStart) + mResult.Edits[mIndex].NewText + Copy(mText, mEnd + 1, MaxInt);
    if mResult.Edits[mIndex].Range.StartPos.Line < mResult.Cursor.Line then
    begin
      Inc(mCursor, Length(mResult.Edits[mIndex].NewText) - (mEnd - mStart));
    end;
  end;
  Insert('|', mText, mCursor + 1);
  Result := mText.Replace(cLF, '/');
end;

function TSmartIndentTests.Entered(const ALines: TArray<string>; ALine: Integer): string;
begin
  Result := Entered(ALines, ALine, TSmartIndentOptions.Default);
end;

procedure TSmartIndentTests.IndentsAfterBlockOpeners;
begin
  Assert.AreEqual('procedure P;/begin/  |/end;', Entered(['procedure P;', 'begin', '', 'end;'], 2));
  Assert.AreEqual('begin/  if A then/    |', Entered(['begin', '  if A then', ''], 2));
  Assert.AreEqual('begin/  try/    |', Entered(['begin', '  try', ''], 2));
  Assert.AreEqual('begin/  for I := 0 to 9 do/    |', Entered(['begin', '  for I := 0 to 9 do', ''], 2));
  Assert.AreEqual('begin/  case A of/    1:/      |', Entered(['begin', '  case A of', '    1:', ''], 3));
  Assert.AreEqual('type/  TA = class/  private/    |', Entered(['type', '  TA = class', '  private', ''], 3));
  Assert.AreEqual('begin/  if A then/    B/  else/    |', Entered(['begin', '  if A then', '    B', '    else', ''], 4));
  // Virtuelle Schreibmarke der IDE: die Zeile ist leer, Atlas setzt den Leerraum.
  Assert.AreEqual('begin/  if A then/    |', Entered(['begin', '  if A then', '        '], 2));
end;

procedure TSmartIndentTests.ReturnsAfterSingleStatement;
begin
  Assert.AreEqual('begin/  if A then/    B;/  |', Entered(['begin', '  if A then', '    B;', ''], 3));
  Assert.AreEqual('begin/  X := 1;/  |', Entered(['begin', '  X := 1;', '    '], 2));
end;

procedure TSmartIndentTests.FollowsExistingIndentation;
begin
  // Die Datei rückt mit 4 ein, der Stil sagt 2: Die Zeile darüber gibt den Abstand vor.
  Assert.AreEqual('begin/    if A then/      |', Entered(['begin', '    if A then', ''], 2));
end;

procedure TSmartIndentTests.AlignsInOpenBracket;
begin
  Assert.AreEqual('begin/  Foo(A,/      |', Entered(['begin', '  Foo(A,', ''], 2));
  // Klammer ohne erstes Argument in derselben Zeile: eine Ebene tiefer als ihre Zeile.
  Assert.AreEqual('begin/  Foo(/    |', Entered(['begin', '  Foo(', ''], 2));
end;

procedure TSmartIndentTests.IndentsContinuation;
begin
  Assert.AreEqual('begin/  X := A +/    |', Entered(['begin', '  X := A +', ''], 2));
end;

procedure TSmartIndentTests.OutdentsClosers;
begin
  Assert.AreEqual('begin/  if A then/  begin/    B;/  end/  |',
    Entered(['begin', '  if A then', '  begin', '    B;', '    end', ''], 5));
  Assert.AreEqual('begin/  try/    B;/  finally/    |', Entered(['begin', '  try', '    B;', '    finally', ''], 4));
  // Steht das Schlusswort schon richtig, ändert sich nur die neue Zeile.
  Assert.AreEqual('begin/  repeat/    B;/  until A;/  |',
    Entered(['begin', '  repeat', '    B;', '  until A;', ''], 4));
end;

procedure TSmartIndentTests.OutdentsBeginAfterHeader;
var
  mOptions: TSmartIndentOptions;
begin
  // Nach "if A then", Enter, steht begin eine Ebene tiefer; das nächste Enter zieht es auf die Spalte von if.
  Assert.AreEqual('procedure P;/begin/  if A then/  begin/    |',
    Entered(['procedure P;', 'begin', '  if A then', '    begin', ''], 4));
  // Das end des Blockabschlusses der IDE folgt dem begin.
  Assert.AreEqual('begin/  if A then/  begin/    |/  end;', Entered(['begin', '  if A then', '    begin', '', '    end;'], 3));
  Assert.AreEqual('begin/  if A then/    B/  else/  begin/    |',
    Entered(['begin', '  if A then', '    B', '  else', '    begin', ''], 5));
  Assert.AreEqual('begin/  for I := 0 to 9 do/  begin/    |', Entered(['begin', '  for I := 0 to 9 do', '    begin', ''], 3));
  Assert.AreEqual('begin/  while A do/  begin/    |', Entered(['begin', '  while A do', '    begin', ''], 3));
  Assert.AreEqual('begin/  with A do/  begin/    |', Entered(['begin', '  with A do', '    begin', ''], 3));
  // Mehrzeilige Bedingung: auf die Spalte der Anweisung, nicht der Zeile mit then.
  Assert.AreEqual('begin/  if A and/    B then/  begin/    |', Entered(['begin', '  if A and', '    B then', '    begin', ''], 4));
  // Eine Einzelanweisung bleibt eingerückt, ein begin in derselben Zeile wie then auch.
  Assert.AreEqual('begin/  if A then/    B;/  |', Entered(['begin', '  if A then', '    B;', ''], 3));
  Assert.AreEqual('begin/  if A then begin/    |', Entered(['begin', '  if A then begin', ''], 2));
  // Ein end weiter unten, das nicht zum begin gehört (andere Spalte), bleibt.
  Assert.AreEqual('begin/  if A then/  begin/    |/end;', Entered(['begin', '  if A then', '    begin', '', 'end;'], 3));
  mOptions := TSmartIndentOptions.Default;
  mOptions.OutdentClosers := False;
  Assert.AreEqual('begin/  if A then/    begin/      |', Entered(['begin', '  if A then', '    begin', ''], 3, mOptions));
end;

procedure TSmartIndentTests.KeepsIndentedBeginStyle;
begin
  // Rückt die Datei begin hinter then sonst ein, bleibt es eingerückt.
  Assert.AreEqual('begin/  if B then/    begin/      C;/    end;/  if A then/    begin/      |',
    Entered(['begin', '  if B then', '    begin', '      C;', '    end;', '  if A then', '    begin', ''], 7));
  // Mehrheitlich nicht eingerückt: Atlas zieht begin zurück.
  Assert.AreEqual('begin/  if B then/  begin/    C;/  end;/  if A then/  begin/    |',
    Entered(['begin', '  if B then', '  begin', '    C;', '  end;', '  if A then', '    begin', ''], 7));
end;

procedure TSmartIndentTests.SplitsStringIndented;
begin
  Assert.AreEqual('begin/  S := ''abc'' +/    ''|def'';', Entered(['begin', '  S := ''abc', 'def'';'], 2));
end;

procedure TSmartIndentTests.SplitsStringAligned;
var
  mOptions: TSmartIndentOptions;
begin
  mOptions := TSmartIndentOptions.Default;
  mOptions.StringContinuation := TStringContinuation.Align;
  // Unter dem ersten Wert hinter :=.
  Assert.AreEqual('begin/  S := ''abc'' +/       ''|def'';', Entered(['begin', '  S := ''abc', 'def'';'], 2, mOptions));
  // In offener Klammer unter dem ersten Argument.
  Assert.AreEqual('begin/  Foo(''abc'' +/      ''|def'');', Entered(['begin', '  Foo(''abc', 'def'');'], 2, mOptions));
end;

procedure TSmartIndentTests.KeepsCommentsAndStringsEnds;
begin
  Assert.AreEqual('-', Entered(['begin', '  { Kommentar', '', '  }'], 2));
  Assert.AreEqual('-', Entered(['begin', '  (* Kommentar', ''], 2));
  // Erste Zeile: keine Zeile darüber.
  Assert.AreEqual('-', Entered([''], 0));
end;

procedure TSmartIndentTests.HonoursSwitches;
var
  mOptions: TSmartIndentOptions;
begin
  mOptions := TSmartIndentOptions.Default;
  mOptions.AfterEnter := False;
  // Nur das Schlusswort: die neue Zeile behält ihren Abstand zu ihm.
  Assert.AreEqual('begin/  try/    B;/  finally/  |', Entered(['begin', '  try', '    B;', '    finally', '    '], 4,
    mOptions));
  Assert.AreEqual('-', Entered(['begin', '  if A then', ''], 2, mOptions));
  mOptions := TSmartIndentOptions.Default;
  mOptions.OutdentClosers := False;
  Assert.AreEqual('begin/  try/    B;/    finally/      |', Entered(['begin', '  try', '    B;', '    finally', ''], 4,
    mOptions));
  mOptions := TSmartIndentOptions.Default;
  mOptions.SplitStrings := False;
  Assert.AreNotEqual('begin/  S := ''abc'' +/    ''|def'';', Entered(['begin', '  S := ''abc', 'def'';'], 2, mOptions));
end;

procedure TSmartIndentTests.UsesTabsAndIndentSize;
var
  mOptions: TSmartIndentOptions;
begin
  mOptions := TSmartIndentOptions.Default;
  mOptions.IndentSize := 4;
  Assert.AreEqual('begin/    if A then/        |', Entered(['begin', '    if A then', ''], 2, mOptions));
  mOptions.UseTabs := True;
  Assert.AreEqual('begin/'#9'if A then/'#9#9'|', Entered(['begin', #9'if A then', ''], 2, mOptions));
end;

procedure TSmartIndentTests.GivesColumnForPaste;
var
  mColumn: Integer;
begin
  Assert.IsTrue(TSmartIndent.ColumnAt(string.Join(cLF, ['begin', '  if A then B;', 'X := 1;']), 2, 2, mColumn));
  Assert.AreEqual(2, mColumn);
  Assert.IsTrue(TSmartIndent.ColumnAt(string.Join(cLF, ['begin', '  case A of', '    1:', 'X := 1;']), 3, 2, mColumn));
  Assert.AreEqual(6, mColumn);
  Assert.IsFalse(TSmartIndent.ColumnAt(string.Join(cLF, TArray<string>.Create('{', 'X := 1;', '}')), 1, 2, mColumn));
end;

procedure TSmartIndentTests.LargeUnitStaysFast;
const
  cRoutines = 2500;
var
  mLines: TStringList;
  mIndex, mLine, mColumn: Integer;
  mText: string;
  mResult: TSmartIndentResult;
  mWatch: TStopwatch;
begin
  // Große Units: Enter und die Spalte beim Einfügen (der Hauptthread wartet darauf höchstens 500 ms) dürfen nicht
  // mit der Länge der Datei wachsen.
  mLines := TStringList.Create;
  try
    mLines.Add('unit Gross;');
    mLines.Add('interface');
    mLines.Add('implementation');
    mLine := -1;
    for mIndex := 0 to cRoutines - 1 do
    begin
      mLines.Add(Format('procedure P%d(A: Integer);', [mIndex]));
      mLines.Add('var');
      mLines.Add('  B: Integer;');
      mLines.Add('begin');
      mLines.Add('  if A > 0 then');
      mLines.Add('  begin');
      mLines.Add('    B := Max(A,');
      mLines.Add('      A + 1);');
      if mIndex = cRoutines div 2 then
      begin
        mLine := mLines.Count;
        mLines.Add('');
      end;
      mLines.Add('  end;');
      mLines.Add('end;');
      mLines.Add('');
    end;
    mLines.Add('end.');
    mLines.LineBreak := cLF;
    mText := mLines.Text;
  finally
    mLines.Free;
  end;
  mWatch := TStopwatch.StartNew;
  Assert.IsTrue(TSmartIndent.AfterEnter(mText, mLine, TSmartIndentOptions.Default, mResult));
  Assert.IsTrue(TSmartIndent.ColumnAt(mText, mLine, 2, mColumn));
  mWatch.Stop;
  Assert.AreEqual(mLine, mResult.Cursor.Line);
  Assert.AreEqual(4, mResult.Cursor.Character);
  Assert.AreEqual(4, mColumn);
  Assert.IsTrue(mWatch.ElapsedMilliseconds < 30, Format('%d ms', [mWatch.ElapsedMilliseconds]));
end;

const
  cWindowSample: array[0..40] of string = (
    'unit Probe;',
    'interface',
    'type',
    '  TFoo = class',
    '    procedure Bar(A: Integer);',
    '  end;',
    'implementation',
    '{ procedure Auskommentiert;',
    'procedure AuchAuskommentiert; }',
    'procedure TFoo.Bar(A: Integer);',
    'var',
    '  B: Integer;',
    'begin',
    '  if A > 0 then',
    '  begin',
    '    B := Max(A,',
    '      A + 1);',
    '  end',
    '  else',
    '    B := 0;',
    'end;',
    '',
    'class procedure TFoo.Baz;',
    'const',
    '  cText = ''''''',
    'procedure ImString;',
    '  '''''';',
    'begin',
    '  (* procedure',
    'procedure ImKommentar; *)',
    '  case A of',
    '    1:',
    '      B := 1;',
    '  end;',
    '  S := ''abc',
    'end;',
    '',
    'function F: Integer;',
    'begin',
    '  Result := 1;',
    'end;');

function SampleText: string;
var
  mIndex: Integer;
begin
  Result := cWindowSample[0];
  for mIndex := 1 to High(cWindowSample) do
  begin
    Result := Result + cLF + cWindowSample[mIndex];
  end;
end;

function ResultText(AFound: Boolean; const AResult: TSmartIndentResult): string;
var
  mEdit: TTextEdit;
begin
  if not AFound then
  begin
    Exit('-');
  end;
  Result := Format('%d:%d', [AResult.Cursor.Line, AResult.Cursor.Character]);
  for mEdit in AResult.Edits do
  begin
    Result := Result + Format(' %d:%d-%d:%d=%s', [mEdit.Range.StartPos.Line, mEdit.Range.StartPos.Character,
      mEdit.Range.EndPos.Line, mEdit.Range.EndPos.Character, mEdit.NewText]);
  end;
end;

procedure TSmartIndentTests.WindowStartsAtRoutineHeader;
var
  mText: string;
begin
  mText := SampleText;
  // Kommentierte Köpfe (Zeilen 8, 29) und der Kopf im mehrzeiligen String (25) zählen nicht, var (10) auch nicht;
  // eingerückte Köpfe (4) ebenso.
  Assert.AreEqual(0, TSmartIndent.WindowStart(mText, 1));
  Assert.AreEqual(1, TSmartIndent.WindowStart(mText, 5));
  Assert.AreEqual(6, TSmartIndent.WindowStart(mText, 8));
  Assert.AreEqual(9, TSmartIndent.WindowStart(mText, 15));
  Assert.AreEqual(22, TSmartIndent.WindowStart(mText, 26));
  Assert.AreEqual(22, TSmartIndent.WindowStart(mText, 32));
  Assert.AreEqual(37, TSmartIndent.WindowStart(mText, 39));
  // Nach dem schließenden ''' ist wieder Code: Der Apostroph danach öffnet keinen String.
  Assert.AreEqual(4, TSmartIndent.WindowStart('unit U;' + cLF + 'const C = ''''''' + cLF + '  x' + cLF + ''''''';' +
    cLF + 'procedure P;' + cLF + 'begin', 5));
  Assert.AreEqual(4, TSmartIndent.WindowStart('unit U;' + cLF + 'const C = ''''''' + cLF + '  x' + cLF +
    ''''''' + '''';' + cLF + 'procedure P;' + cLF + 'begin', 5));
end;

procedure TSmartIndentTests.WindowMatchesWholeFile;
var
  mText: string;
  mLines: TArray<string>;
  mLine, mWindowColumn, mWholeColumn: Integer;
  mWindow, mWhole: TSmartIndentResult;
  mWindowFound, mWholeFound: Boolean;
begin
  mText := SampleText;
  for mLine := 1 to High(cWindowSample) do
  begin
    // Enter am Zeilenende davor: die neue, leere Zeile einfügen.
    mLines := mText.Split([cLF]);
    Insert('', mLines, mLine);
    mWindowFound := TSmartIndent.AfterEnter(string.Join(cLF, mLines), mLine, TSmartIndentOptions.Default, mWindow,
      False);
    mWholeFound := TSmartIndent.AfterEnter(string.Join(cLF, mLines), mLine, TSmartIndentOptions.Default, mWhole,
      True);
    Assert.AreEqual(ResultText(mWholeFound, mWhole), ResultText(mWindowFound, mWindow), Format('Enter %d', [mLine]));
    mWindowFound := TSmartIndent.ColumnAt(mText, mLine, 2, mWindowColumn, False);
    mWholeFound := TSmartIndent.ColumnAt(mText, mLine, 2, mWholeColumn, True);
    Assert.AreEqual(mWholeFound, mWindowFound, Format('Spalte %d', [mLine]));
    Assert.AreEqual(mWholeColumn, mWindowColumn, Format('Spalte %d', [mLine]));
  end;
end;

procedure TSmartIndentTests.BeginStyleFromOtherRoutines;
begin
  // Die Routine am Cursor hat kein weiteres begin hinter then; der Stil kommt aus der Routine davor.
  Assert.AreEqual('procedure A;/begin/  if B then/    begin/      C;/    end;/end;/procedure D;/begin/  if A then/' +
    '    begin/      |', Entered(['procedure A;', 'begin', '  if B then', '    begin', '      C;', '    end;', 'end;',
    'procedure D;', 'begin', '  if A then', '    begin', ''], 11));
end;

procedure TSmartIndentTests.KeepsColumnAfterThenDo;
var
  mOptions: TSmartIndentOptions;
begin
  mOptions := TSmartIndentOptions.Default;
  mOptions.AfterThenDo := TThenDoIndent.Keep;
  Assert.AreEqual('begin/  if A then/  |', Entered(['begin', '  if A then', ''], 2, mOptions));
  Assert.AreEqual('begin/  for I := 0 to 9 do/  |', Entered(['begin', '  for I := 0 to 9 do', ''], 2, mOptions));
  Assert.AreEqual('begin/  if A and/    B then/  |', Entered(['begin', '  if A and', '    B then', ''], 3, mOptions));
  Assert.AreEqual('begin/  if A then/  begin/    B;/  end else/  |',
    Entered(['begin', '  if A then', '  begin', '    B;', '  end else', ''], 5, mOptions));
  // Schlusswort davor rückt zurück, die neue Zeile folgt ihm.
  Assert.AreEqual('begin/  if A then/    B/  else/  |', Entered(['begin', '  if A then', '    B', '    else', ''], 4,
    mOptions));
  // begin, das nach Enter in der neuen Zeile steht, kommt mit.
  Assert.AreEqual('begin/  if A then/  |begin', Entered(['begin', '  if A then', 'begin'], 2, mOptions));
  // Übrige Einrückung bleibt: begin in derselben Zeile, Anweisung nach Enter mitten in der Zeile.
  Assert.AreEqual('begin/  if A then begin/    |', Entered(['begin', '  if A then begin', ''], 2, mOptions));
  Assert.AreEqual('begin/  if A then/    |B;', Entered(['begin', '  if A then', 'B;'], 2, mOptions));
  mOptions.AfterThenDo := TThenDoIndent.Indent;
  Assert.AreEqual('begin/  if B then/  begin/    C;/  end;/  if A then/    |',
    Entered(['begin', '  if B then', '  begin', '    C;', '  end;', '  if A then', ''], 6, mOptions));
end;

procedure TSmartIndentTests.FollowsFileStyleAfterThenDo;
begin
  // begin auf der Spalte von if überwiegt: die Schreibmarke bleibt dort.
  Assert.AreEqual('begin/  if B then/  begin/    C;/  end;/  if A then/  |',
    Entered(['begin', '  if B then', '  begin', '    C;', '  end;', '  if A then', ''], 6));
  Assert.AreEqual('begin/  while B do/  begin/    C;/  end;/  for I := 0 to 9 do/  |',
    Entered(['begin', '  while B do', '  begin', '    C;', '  end;', '  for I := 0 to 9 do', ''], 6));
  // Eingerückte Einzelanweisungen überwiegen bzw. Gleichstand: wie bisher eine Ebene tiefer.
  Assert.AreEqual('begin/  if B then/    C;/  if A then/    |', Entered(['begin', '  if B then', '    C;', '  if A then', ''],
    4));
  Assert.AreEqual('begin/  if B then/    C;/  if D then/  begin/    E;/  end;/  if A then/    |',
    Entered(['begin', '  if B then', '    C;', '  if D then', '  begin', '    E;', '  end;', '  if A then', ''], 8));
  // Eingerücktes begin zählt als eingerückt.
  Assert.AreEqual('begin/  if B then/    begin/      C;/    end;/  if A then/    |',
    Entered(['begin', '  if B then', '    begin', '      C;', '    end;', '  if A then', ''], 6));
  // Der Stil kommt auch aus anderen Routinen (über den Ausschnitt hinaus).
  Assert.AreEqual('procedure A;/begin/  if B then/  begin/    C;/  end;/end;/procedure D;/begin/  if A then/  |',
    Entered(['procedure A;', 'begin', '  if B then', '  begin', '    C;', '  end;', 'end;', 'procedure D;', 'begin',
    '  if A then', ''], 10));
end;

/// <summary>Stil des Projekts, der AStyle liefert und seine Aufrufe in ACalls zählt.</summary>
function ProjectStyle(AStyle: TThenDoIndent; var ACalls: Integer): TThenDoStyleFunc;
var
  mCalls: PInteger;
begin
  mCalls := @ACalls;
  Result :=
    function: TThenDoIndent
    begin
      Inc(mCalls^);
      Result := AStyle;
    end;
end;

procedure TSmartIndentTests.FollowsProjectStyleWithoutExamples;
var
  mOptions: TSmartIndentOptions;
  mCalls: Integer;
begin
  mCalls := 0;
  mOptions := TSmartIndentOptions.Default;
  mOptions.ProjectAfterThenDo := ProjectStyle(TThenDoIndent.Keep, mCalls);
  // Keine Zeile hinter then/else/do in der Datei: Das Projekt schreibt begin unter if.
  Assert.AreEqual('begin/  if A then/  |', Entered(['begin', '  if A then', ''], 2, mOptions));
  Assert.IsTrue(mCalls > 0);
  // Auch über den Ausschnitt hinaus (die Rechnung über die ganze Datei fragt das Projekt).
  Assert.AreEqual('procedure A;/begin/end;/procedure D;/begin/  while A do/  |',
    Entered(['procedure A;', 'begin', 'end;', 'procedure D;', 'begin', '  while A do', ''], 6, mOptions));
  // Das Projekt rückt ein: wie bisher.
  mOptions.ProjectAfterThenDo := ProjectStyle(TThenDoIndent.Indent, mCalls);
  Assert.AreEqual('begin/  if A then/    |', Entered(['begin', '  if A then', ''], 2, mOptions));
  // Ohne Stil des Projekts wie bisher.
  mOptions.ProjectAfterThenDo := nil;
  Assert.AreEqual('begin/  if A then/    |', Entered(['begin', '  if A then', ''], 2, mOptions));
  // Beispiele in der Datei gehen vor; das Projekt wird nicht gefragt.
  mCalls := 0;
  mOptions.ProjectAfterThenDo := ProjectStyle(TThenDoIndent.Keep, mCalls);
  Assert.AreEqual('begin/  if B then/    C;/  if A then/    |', Entered(['begin', '  if B then', '    C;', '  if A then', ''],
    4, mOptions));
  Assert.AreEqual(0, mCalls);
  // Gleichstand mit Beispielen: wie bisher, nicht das Projekt.
  Assert.AreEqual('begin/  if B then/    C;/  if D then/  begin/    E;/  end;/  if A then/    |',
    Entered(['begin', '  if B then', '    C;', '  if D then', '  begin', '    E;', '  end;', '  if A then', ''], 8,
    mOptions));
  Assert.AreEqual(0, mCalls);
  // keep und indent fragen das Projekt nie.
  mOptions.AfterThenDo := TThenDoIndent.Indent;
  Assert.AreEqual('begin/  if A then/    |', Entered(['begin', '  if A then', ''], 2, mOptions));
  Assert.AreEqual(0, mCalls);
end;

procedure TSmartIndentTests.CountsThenDoStyle;
var
  mCount: TThenDoCount;
begin
  mCount := TSmartIndent.ThenDoCount(string.Join(cLF, ['begin', '  if A then', '  begin', '    B;', '  end;',
    '  while C do', '    D;', '  for I := 0 to 9 do', '  begin', '  end;', '  if E then F;', 'end.']), 2);
  Assert.AreEqual(2, mCount.Aligned);
  Assert.AreEqual(1, mCount.Indented);
  mCount := TSmartIndent.ThenDoCount('', 2);
  Assert.AreEqual(0, mCount.Aligned + mCount.Indented);
end;

procedure TSmartIndentTests.NoIndentAfterEmptyCondition;
begin
  Assert.AreEqual('begin/  if () then/  |', Entered(['begin', '  if () then', ''], 2));
  Assert.AreEqual('begin/  if ( ) then/  |', Entered(['begin', '  if ( ) then', ''], 2));
  Assert.AreEqual('begin/  if then/  |', Entered(['begin', '  if then', ''], 2));
  Assert.AreEqual('begin/  while  do/  |', Entered(['begin', '  while  do', ''], 2));
  Assert.AreEqual('begin/  if A then/    B/  else if () then/  |',
    Entered(['begin', '  if A then', '    B', '  else if () then', ''], 4));
  // Mit Bedingung wie bisher.
  Assert.AreEqual('begin/  if (A) then/    |', Entered(['begin', '  if (A) then', ''], 2));
  Assert.AreEqual('begin/  while Foo() do/    |', Entered(['begin', '  while Foo() do', ''], 2));
end;

/// <summary>ALines nach TypedBegin für die Zeile ALine wie Entered; '-' ohne Antwort.</summary>
function Typed(const ALines: TArray<string>; ALine: Integer; const AOptions: TSmartIndentOptions): string;
var
  mResult: TSmartIndentResult;
  mText: string;
  mStart, mEnd: Integer;
begin
  if not TSmartIndent.TypedBegin(string.Join(cLF, ALines), ALine, AOptions, mResult) then
  begin
    Exit('-');
  end;
  Assert.AreEqual(1, Integer(Length(mResult.Edits)));
  mText := string.Join(cLF, ALines);
  mStart := OffsetOf(ALines, mResult.Edits[0].Range.StartPos);
  mEnd := OffsetOf(ALines, mResult.Edits[0].Range.EndPos);
  mText := Copy(mText, 1, mStart) + mResult.Edits[0].NewText + Copy(mText, mEnd + 1, MaxInt);
  Insert('|', mText, OffsetOf(ALines, TTextPosition.Create(mResult.Cursor.Line, 0)) + mResult.Cursor.Character + 1);
  Result := mText.Replace(cLF, '/');
end;

procedure TSmartIndentTests.OutdentsTypedBegin;
var
  mOptions: TSmartIndentOptions;
begin
  mOptions := TSmartIndentOptions.Default;
  Assert.AreEqual('begin/  if A then/  begin|', Typed(['begin', '  if A then', '    begin'], 2, mOptions));
  Assert.AreEqual('begin/  for I := 0 to 9 do/  begin|', Typed(['begin', '  for I := 0 to 9 do', '    begin'], 2,
    mOptions));
  Assert.AreEqual('begin/  if A then/    B/  else/  begin|', Typed(['begin', '  if A then', '    B', '  else', '    begin'],
    4, mOptions));
  // Steht schon richtig, Datei rückt begin sonst ein, kein then davor, mehr als begin in der Zeile: nichts.
  Assert.AreEqual('-', Typed(['begin', '  if A then', '  begin'], 2, mOptions));
  Assert.AreEqual('-', Typed(['begin', '  if B then', '    begin', '      C;', '    end;', '  if A then', '    begin'], 6,
    mOptions));
  Assert.AreEqual('-', Typed(['begin', '  X := 1;', '    begin'], 2, mOptions));
  Assert.AreEqual('-', Typed(['begin', '  if A then', '    begin X'], 2, mOptions));
  Assert.AreEqual('-', Typed(['begin', '  { if A then', '    begin'], 2, mOptions));
  mOptions.OutdentClosers := False;
  Assert.AreEqual('-', Typed(['begin', '  if A then', '    begin'], 2, mOptions));
end;

initialization
  TDUnitX.RegisterTestFixture(TSmartIndentTests);

end.
