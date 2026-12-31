unit Atlas.IDE.Debugger.Debug.Internals.CodeBlocks.Tests;

// Rümpfe und Codezeilen aus dem Text (#851, #871, #844): ausführbare Zeilen, Wörter je Zeile und die Routinen einer
// Implementierung samt lokalen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasCodeBlocksTests = class
  public
    [Test]
    procedure CodeLinesInsideBody;
    [Test]
    procedure NoCodeOutsideBody;
    [Test]
    procedure CommentsAndKeywordsHaveNoCode;
    [Test]
    procedure NestedRoutineHasOwnBegin;
    /// <summary>Der variante Teil eines Records (case … of) öffnet keinen eigenen Block (#871).</summary>
    [Test]
    procedure VariantRecordInVarSection;
    [Test]
    procedure WordsWithoutCommentsAndStrings;
    [Test]
    procedure RoutinesLocalFirstOuterLast;
    [Test]
    procedure RoutinesNameWithoutClassAndTypes;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.PascalScan.MethodToggle,
  Atlas.IDE.Debugger.Debug.Internals.CodeBlocks;

const
  cSource =
    'unit Kunden;' + #10 +                       // 0
    'interface' + #10 +                          // 1
    'procedure Laden(A: Integer);' + #10 +       // 2
    'implementation' + #10 +                     // 3
    'procedure Laden(A: Integer);' + #10 +       // 4
    'var' + #10 +                                // 5
    '  B: Integer;' + #10 +                      // 6
    '' + #10 +                                   // 7
    '  procedure Innen;' + #10 +                 // 8
    '  begin' + #10 +                            // 9
    '    B := 2;' + #10 +                        // 10
    '  end;' + #10 +                             // 11
    '' + #10 +                                   // 12
    'begin' + #10 +                              // 13
    '  // Kommentar' + #10 +                     // 14
    '  { Block' + #10 +                          // 15
    '    B := 3; }' + #10 +                      // 16
    '  try' + #10 +                              // 17
    '    B := A; // rechnen' + #10 +             // 18
    '    Innen;' + #10 +                         // 19
    '  finally' + #10 +                          // 20
    '    Writeln(''{ kein Kommentar'');' + #10 + // 21
    '  end;' + #10 +                             // 22
    '' + #10 +                                   // 23
    'end;' + #10 +                               // 24
    '' + #10 +                                   // 25
    'end.';                                      // 26

{ TAtlasCodeBlocksTests }

procedure TAtlasCodeBlocksTests.CodeLinesInsideBody;
begin
  Assert.IsTrue(TAtlasCodeBlocks.CodeLine(cSource, 13), 'begin der Routine');
  Assert.IsTrue(TAtlasCodeBlocks.CodeLine(cSource, 18), 'Zuweisung mit Kommentar dahinter');
  Assert.IsTrue(TAtlasCodeBlocks.CodeLine(cSource, 19), 'Aufruf');
  Assert.IsTrue(TAtlasCodeBlocks.CodeLine(cSource, 21), 'Klammer im String ist kein Kommentar');
  Assert.IsTrue(TAtlasCodeBlocks.CodeLine(cSource, 24), 'end der Routine');
end;

procedure TAtlasCodeBlocksTests.NoCodeOutsideBody;
begin
  Assert.IsFalse(TAtlasCodeBlocks.CodeLine(cSource, 0));
  Assert.IsFalse(TAtlasCodeBlocks.CodeLine(cSource, 2), 'Deklaration');
  Assert.IsFalse(TAtlasCodeBlocks.CodeLine(cSource, 4), 'Kopf');
  Assert.IsFalse(TAtlasCodeBlocks.CodeLine(cSource, 6), 'var-Abschnitt');
  Assert.IsFalse(TAtlasCodeBlocks.CodeLine(cSource, 26));
  Assert.IsFalse(TAtlasCodeBlocks.CodeLine(cSource, -1));
  Assert.IsFalse(TAtlasCodeBlocks.CodeLine(cSource, 99));
end;

procedure TAtlasCodeBlocksTests.CommentsAndKeywordsHaveNoCode;
begin
  Assert.IsFalse(TAtlasCodeBlocks.CodeLine(cSource, 14), 'Zeilenkommentar');
  Assert.IsFalse(TAtlasCodeBlocks.CodeLine(cSource, 15), 'Anfang Blockkommentar');
  Assert.IsFalse(TAtlasCodeBlocks.CodeLine(cSource, 16), 'im Blockkommentar');
  Assert.IsFalse(TAtlasCodeBlocks.CodeLine(cSource, 17), 'try');
  Assert.IsFalse(TAtlasCodeBlocks.CodeLine(cSource, 20), 'finally');
  Assert.IsFalse(TAtlasCodeBlocks.CodeLine(cSource, 22), 'end; eines Blocks');
  Assert.IsFalse(TAtlasCodeBlocks.CodeLine(cSource, 23), 'Leerzeile');
end;

procedure TAtlasCodeBlocksTests.NestedRoutineHasOwnBegin;
begin
  Assert.IsFalse(TAtlasCodeBlocks.CodeLine(cSource, 8), 'Kopf der lokalen Routine');
  Assert.IsTrue(TAtlasCodeBlocks.CodeLine(cSource, 9), 'begin der lokalen Routine');
  Assert.IsTrue(TAtlasCodeBlocks.CodeLine(cSource, 10));
  Assert.IsTrue(TAtlasCodeBlocks.CodeLine(cSource, 11), 'end der lokalen Routine');
  Assert.IsFalse(TAtlasCodeBlocks.CodeLine(cSource, 12), 'zwischen lokaler Routine und begin');
end;

procedure TAtlasCodeBlocksTests.VariantRecordInVarSection;
const
  cVariant =
    'unit Kunden;' + #10 +                                           // 0
    'implementation' + #10 +                                         // 1
    'procedure Laden;' + #10 +                                       // 2
    'var' + #10 +                                                    // 3
    '  R: record case Integer of 0: (X: Integer); end;' + #10 +      // 4
    'begin' + #10 +                                                  // 5
    '  R.X := 1;' + #10 +                                            // 6
    'end;' + #10 +                                                   // 7
    'end.';                                                          // 8
begin
  Assert.IsFalse(TAtlasCodeBlocks.CodeLine(cVariant, 4), 'var-Abschnitt');
  Assert.IsTrue(TAtlasCodeBlocks.CodeLine(cVariant, 5), 'begin');
  Assert.IsTrue(TAtlasCodeBlocks.CodeLine(cVariant, 6));
  Assert.IsTrue(TAtlasCodeBlocks.CodeLine(cVariant, 7), 'end');
end;

procedure TAtlasCodeBlocksTests.WordsWithoutCommentsAndStrings;
var
  mWords: TArray<TArray<string>>;
begin
  mWords := TAtlasCodeBlocks.Words(TArray<string>.Create('Nicht;', 'IF A.X = ''begin'' then // end', '{ try',
    '  case } &X := B;'), 1, 3);
  Assert.AreEqual(3, Integer(Length(mWords)));
  Assert.AreEqual('if a then', string.Join(' ', mWords[0]));
  Assert.AreEqual('', string.Join(' ', mWords[1]), 'im Kommentar');
  Assert.AreEqual('b', string.Join(' ', mWords[2]), 'nach dem Kommentar, ohne &X');
  Assert.AreEqual(0, Integer(Length(TAtlasCodeBlocks.Words(TArray<string>.Create('A'), 1, 0))), 'kein Bereich');
end;

procedure TAtlasCodeBlocksTests.RoutinesLocalFirstOuterLast;
var
  mPlace: TAtlasMethodPlace;
  mRoutines: TArray<TAtlasCodeRoutine>;
begin
  Assert.IsTrue(TAtlasMethodToggle.BodyAt(TAtlasMethodToggle.Places(cSource), 13, mPlace));
  mRoutines := TAtlasCodeBlocks.Routines(cSource.Split([#10]), mPlace);
  Assert.AreEqual(2, Integer(Length(mRoutines)));
  Assert.AreEqual('Innen', mRoutines[0].Name);
  Assert.AreEqual(9, mRoutines[0].BeginLine);
  Assert.AreEqual(11, mRoutines[0].EndLine);
  Assert.AreEqual('Laden', mRoutines[1].Name);
  Assert.AreEqual(13, mRoutines[1].BeginLine);
  Assert.AreEqual(24, mRoutines[1].EndLine);
  Assert.IsFalse(mRoutines[1].IsFunction, 'Prozedur');
end;

procedure TAtlasCodeBlocksTests.RoutinesNameWithoutClassAndTypes;
const
  cGeneric =
    'unit Kunden;' + #10 +                                           // 0
    'implementation' + #10 +                                         // 1
    'class function TKunden.TListe.Suche<T>(A: T): Integer;' + #10 + // 2
    'type' + #10 +                                                   // 3
    '  TRuf = function: Integer;' + #10 +                            // 4
    'begin' + #10 +                                                  // 5
    '  Result := 1;' + #10 +                                         // 6
    'end;' + #10 +                                                   // 7
    'end.';                                                          // 8
var
  mRoutines: TArray<TAtlasCodeRoutine>;
begin
  mRoutines := TAtlasCodeBlocks.Routines(cGeneric.Split([#10]), TAtlasMethodToggle.Places(cGeneric)[0]);
  Assert.AreEqual(1, Integer(Length(mRoutines)), 'der Typ ist kein Kopf');
  Assert.IsTrue(mRoutines[0].Name.StartsWith('Suche'), mRoutines[0].Name);
  Assert.IsTrue(mRoutines[0].IsFunction);
  Assert.AreEqual(5, mRoutines[0].BeginLine);
  Assert.AreEqual(7, mRoutines[0].EndLine);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCodeBlocksTests);

end.
