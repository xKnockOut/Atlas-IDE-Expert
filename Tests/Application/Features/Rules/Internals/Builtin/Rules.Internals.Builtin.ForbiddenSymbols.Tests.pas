unit Rules.Internals.Builtin.ForbiddenSymbols.Tests;

// Tests der Regel forbidden-symbol (#1133): Beispiel aus dem Issue, je Art ein
// Treffer, gleichnamige eigene Methode bleibt stumm, Muster mit *, units,
// replacement als Schnellkorrektur, leere Liste, Argumentfilter (Queue(nil),
// Writeln(ErrOutput)), nicht auflösbarer linker Teil, Schweregrad je Eintrag,
// Markierungen ERWARTET-OPTION im Referenzprojekt, Vorschlag eines Eintrags zu einer Stelle im Code (#2609).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TForbiddenSymbolTests = class
  public
    [Test]
    procedure IssueExample;
    [Test]
    procedure EachKindReports;
    [Test]
    procedure OwnSymbolOfSameNameIsSilent;
    [Test]
    procedure StarPattern;
    [Test]
    procedure UnitsRestrict;
    [Test]
    procedure ReplacementFix;
    [Test]
    procedure EmptyListIsSilent;
    [Test]
    procedure FirstArgumentFilters;
    [Test]
    procedure UnresolvedQualifierMatchesTail;
    [Test]
    procedure BareNameFromUnindexedUnit;
    [Test]
    procedure SeverityPerEntry;
    [Test]
    procedure ParseSymbols;
    [Test]
    procedure ReferenceProjectMatchesMarkers;
    [Test]
    procedure SuggestsEachKindOfSymbol;
    [Test]
    procedure SuggestsMethodOfVariable;
    [Test]
    procedure SuggestsFirstArgumentOfLiteralsAndNil;
    [Test]
    procedure SuggestionFromArgumentOrBracketNamesTheCall;
    [Test]
    procedure SuggestionCountsOverloads;
    [Test]
    procedure SuggestsWrittenNameWhenQualifierIsUnknown;
    [Test]
    procedure SuggestsNothingOnLocalsAndBlanks;
    [Test]
    procedure SuggestedEntryHitsTheMarkedPlace;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.FileEncoding,
  Rules.Internals.Builtin.ForbiddenSymbols,
  Rules.Contract,
  Rules.Internals.Trees,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Tests.RuleAssert,
  Atlas.Tests.TextEdits,
  Atlas.Tests.Files,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Severity.Contract;

const
  cWerkzeug = 'unit Werkzeug;'#10'interface'#10'type'#10'  TFarbe = (fbRot, fbGruen);'#10 +
    '  TDaten = class'#10'  public'#10'    FWert: Integer;'#10'    procedure Laden;'#10 +
    '    property Wert: Integer read FWert;'#10'  end;'#10'const'#10'  cGrenze = 10;'#10 +
    'function DateiDa(const AName: string): Boolean;'#10'implementation'#10'end.';

/// <summary>Unit Formular mit uses Werkzeug, den Typen ATypes und der Routine Pruefen mit Deklarationen ADecls und
/// Anweisungen ABody.</summary>
function Source(const ATypes, ADecls, ABody: string): string;
begin
  Result := 'unit Formular;'#10'interface'#10'uses Werkzeug;'#10'implementation'#10 + ATypes +
    'procedure Pruefen(ADaten: TDaten);'#10'var'#10 + ADecls + 'begin'#10 + ABody + 'end;'#10'end.';
end;

function Config(const ASymbols: string): string;
begin
  Result := '{"rules": {"forbidden-symbol": {"severity": "warning", "symbols": ' + ASymbols + '}}}';
end;

function Found(const ASource, ASymbols, APath: string): TArray<TRuleFinding>; overload;
var
  mIndex: ISymbolIndex;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cWerkzeug, 'C:\Projekt\Werkzeug.pas', nil));
  Result := TRuleAssert.IndexFindings(TForbiddenSymbolRule.Create, ASource, mIndex, Config(ASymbols), APath);
end;

function Found(const ASource, ASymbols: string): TArray<TRuleFinding>; overload;
begin
  Result := Found(ASource, ASymbols, 'Formular.pas');
end;

/// <summary>Text im (einzeiligen) Bereich ARange von AText.</summary>
function Covered(const AText: string; const ARange: TTextRange): string;
var
  mLines: TArray<string>;
begin
  mLines := AText.Split([#10]);
  Result := Copy(mLines[ARange.StartPos.Line], ARange.StartPos.Character + 1,
    ARange.EndPos.Character - ARange.StartPos.Character);
end;

/// <summary>Index mit Werkzeug, System.Classes.TThread und den Überladungen von Zeigen.</summary>
function SuggestIndex: ISymbolIndex;
begin
  Result := TSymbolIndex.Create;
  Result.AddUnit(TIndexExtractor.ExtractText(cWerkzeug, 'C:\Projekt\Werkzeug.pas', nil));
  Result.AddUnit(TIndexExtractor.ExtractText('unit System.Classes;'#10'interface'#10'type'#10 +
    '  TThread = class'#10'  public'#10'    class procedure Queue(AThread: TThread; AProc: Pointer);'#10 +
    '  end;'#10'implementation'#10'end.', 'C:\BDS\source\System.Classes.pas', nil));
  Result.AddUnit(TIndexExtractor.ExtractText('unit Anzeige;'#10'interface'#10 +
    'procedure Zeigen(AWert: Integer); overload;'#10'procedure Zeigen(const AText: string); overload;'#10 +
    'implementation'#10'procedure Zeigen(AWert: Integer);'#10'begin'#10'end;'#10 +
    'procedure Zeigen(const AText: string);'#10'begin'#10'end;'#10'end.', 'C:\Projekt\Anzeige.pas', nil));
end;

/// <summary>Vorschlag für die Stelle '|' in ABody (Anweisungen der Routine Pruefen); False ohne Vorschlag.
/// </summary>
function Suggested(const ABody: string; out ASuggestion: TForbiddenSuggestion): Boolean;
var
  mTemplate, mSource, mBefore: string;
  mTree: TSyntaxTree;
  mContext: TRuleContext;
  mPosition: TTextPosition;
  mAt: Integer;
begin
  mTemplate := StringReplace(Source('', '  mName: string;'#10'  mFarbe: TFarbe;'#10, ABody), 'uses Werkzeug;',
    'uses Werkzeug, System.Classes, Anzeige;', []);
  mAt := Pos('|', mTemplate);
  mSource := StringReplace(mTemplate, '|', '', []);
  mBefore := Copy(mTemplate, 1, mAt - 1);
  mPosition := TTextPosition.Create(Length(mBefore.Split([#10])) - 1,
    Length(mBefore) - LastDelimiter(#10, mBefore));
  mTree := TSyntaxTreeCache.Parse(mSource);
  try
    mContext := TRuleAssert.EmptyContext;
    mContext.Text := mSource;
    mContext.Tree := mTree;
    mContext.Index := SuggestIndex;
    Result := TForbiddenSymbolRule.Suggest(mContext, mPosition, ASuggestion);
  finally
    mTree.Free;
  end;
end;

{ TForbiddenSymbolTests }

procedure TForbiddenSymbolTests.IssueExample;
var
  mSource: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := 'unit Import;'#10'interface'#10'type'#10'  TImport = class'#10 +
    '    procedure Melden(const AText: string);'#10'  end;'#10'implementation'#10 +
    'procedure TImport.Melden(const AText: string);'#10'begin'#10'  Writeln(AText);'#10'end;'#10'end.';
  mFound := TRuleAssert.Findings(TForbiddenSymbolRule.Create, mSource,
    Config('[{"name": "System.Write*", "kind": "routine", "message": "Nur über ILogger"}]'), 'Import.pas');
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(cForbiddenSymbolRuleId, mFound[0].RuleId);
  Assert.AreEqual('Writeln ist in diesem Projekt verboten: Nur über ILogger (atlas.json › forbidden-symbol).',
    mFound[0].Message);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFound[0].Severity));
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFound[0].Confidence));
  Assert.AreEqual(9, mFound[0].Range.StartPos.Line);
  Assert.AreEqual('Writeln', Covered(mSource, mFound[0].Range));
  Assert.AreEqual(0, Integer(Length(mFound[0].Fixes)));
end;

procedure TForbiddenSymbolTests.EachKindReports;
var
  mSource: string;

  procedure Expect(const AEntry, ACovered: string);
  var
    mFound: TArray<TRuleFinding>;
  begin
    mFound := Found(mSource, '[' + AEntry + ']');
    Assert.AreEqual(1, Integer(Length(mFound)), AEntry);
    Assert.AreEqual(ACovered, Covered(mSource, mFound[0].Range), AEntry);
  end;

begin
  mSource := Source('', '  mFarbe: TFarbe;'#10, '  if DateiDa(''x'') then'#10'    ADaten.FWert := cGrenze;'#10 +
    '  mFarbe := fbGruen;'#10'  Pruefen(nil);'#10'  mFarbe := TFarbe(ADaten.Wert);'#10);
  Expect('{"name": "Werkzeug.DateiDa", "kind": "routine"}', 'DateiDa');
  // TFarbe als Typ der Variablen (TypeReference) und als Umwandlung.
  Assert.AreEqual(2, Integer(Length(Found(mSource, '[{"name": "Werkzeug.TFarbe", "kind": "type"}]'))));
  Expect('{"name": "Werkzeug.cGrenze", "kind": "constant"}', 'cGrenze');
  Expect('{"name": "Werkzeug.TDaten.FWert", "kind": "field"}', 'ADaten.FWert');
  Expect('{"name": "Werkzeug.TDaten.Wert", "kind": "property"}', 'ADaten.Wert');
  Expect('{"name": "Werkzeug.fbGruen", "kind": "enumValue"}', 'fbGruen');
  Expect('{"name": "Werkzeug.TFarbe.fbGruen", "kind": "enumValue"}', 'fbGruen');
  // Bezeichner ohne Auflösung: auch die eigene Routine Pruefen.
  Expect('{"name": "Pruefen", "kind": "identifier"}', 'Pruefen');
  // Falsche Art: DateiDa ist keine Konstante.
  Assert.AreEqual(0, Integer(Length(Found(mSource, '[{"name": "Werkzeug.DateiDa", "kind": "constant"}]'))));
  // Ohne kind jede Art.
  Expect('{"name": "Werkzeug.cGrenze"}', 'cGrenze');
end;

procedure TForbiddenSymbolTests.OwnSymbolOfSameNameIsSilent;
var
  mSource: string;
begin
  // Eigene Methode Writeln und eigene Routine DateiDa verdecken System.Writeln bzw. Werkzeug.DateiDa.
  mSource := 'unit Formular;'#10'interface'#10'uses Werkzeug;'#10'type'#10'  TImport = class'#10 +
    '    procedure Writeln(const AText: string);'#10'    procedure Melden;'#10'  end;'#10 +
    'function DateiDa(const AName: string): Boolean;'#10'implementation'#10 +
    'function DateiDa(const AName: string): Boolean;'#10'begin'#10'  Result := False;'#10'end;'#10 +
    'procedure TImport.Writeln(const AText: string);'#10'begin'#10'end;'#10 +
    'procedure TImport.Melden;'#10'begin'#10'  Writeln(''x'');'#10'  DateiDa(''y'');'#10'end;'#10'end.';
  Assert.AreEqual(0, Integer(Length(Found(mSource,
    '[{"name": "System.Writeln"}, {"name": "Werkzeug.DateiDa"}]'))));
  // Wert einer eigenen Aufzählung namens Write: Deklaration und Verwendung sind nicht System.Write.
  Assert.AreEqual(0, Integer(Length(Found('unit Formular;'#10'interface'#10'type'#10 +
    '  TZugriff = (Read, Write);'#10'implementation'#10'procedure Pruefen(var AZugriff: TZugriff);'#10'begin'#10 +
    '  AZugriff := Write;'#10'end;'#10'end.', '[{"name": "System.Write"}]'))));
  // Gegenprobe: Formular.DateiDa ist gemeint.
  Assert.AreEqual(1, Integer(Length(Found(mSource, '[{"name": "Formular.DateiDa"}]'))));
end;

procedure TForbiddenSymbolTests.StarPattern;
var
  mSource: string;
begin
  mSource := Source('', '', '  ADaten.Laden;'#10'  ADaten.FWert := ADaten.Wert;'#10'  DateiDa(''x'');'#10);
  Assert.AreEqual(3, Integer(Length(Found(mSource, '[{"name": "Werkzeug.TDaten.*"}]'))));
  Assert.AreEqual(1, Integer(Length(Found(mSource, '[{"name": "Werkzeug.Datei*", "kind": "routine"}]'))));
  // Kürzer ab einer Punktgrenze.
  Assert.AreEqual(1, Integer(Length(Found(mSource, '[{"name": "TDaten.Laden"}]'))));
  Assert.AreEqual(0, Integer(Length(Found(mSource, '[{"name": "Daten.Laden"}]'))));
end;

procedure TForbiddenSymbolTests.UnitsRestrict;
var
  mSource: string;
begin
  mSource := Source('', '', '  DateiDa(''x'');'#10);
  Assert.AreEqual(1, Integer(Length(Found(mSource, '[{"name": "Werkzeug.DateiDa", "units": ["Form*"]}]'))));
  Assert.AreEqual(0, Integer(Length(Found(mSource, '[{"name": "Werkzeug.DateiDa", "units": ["Server.*"]}]'))));
  Assert.AreEqual(0, Integer(Length(Found(mSource, '[{"name": "Werkzeug.DateiDa", "units": ["!Formular"]}]'))));
  Assert.AreEqual(1, Integer(Length(Found(mSource, '[{"name": "Werkzeug.DateiDa", "units": ["!Server.*"]}]'))));
end;

procedure TForbiddenSymbolTests.ReplacementFix;
var
  mSource, mFixed: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := Source('', '', '  DateiDa(''x'');'#10'  Werkzeug.DateiDa(''y'');'#10'  ADaten.Laden;'#10);
  mFound := Found(mSource, '[{"name": "Werkzeug.DateiDa", "replacement": "FileExists"}]');
  Assert.AreEqual(2, Integer(Length(mFound)));
  Assert.AreEqual('Durch FileExists ersetzen', mFound[0].Fixes[0].Title);
  mFixed := TTestEdits.ApplyFix(TTestEdits.ApplyFix(mSource, mFound[1].Fixes[0]), mFound[0].Fixes[0]);
  Assert.IsTrue(Pos('  FileExists(''x'');'#10'  FileExists(''y'');', mFixed) > 0, mFixed);
  // Mitglied eines Objekts: nur der Name hinter dem Punkt.
  mFound := Found(mSource, '[{"name": "Werkzeug.TDaten.Laden", "replacement": "Neu"}]');
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.IsTrue(Pos('  ADaten.Neu;', TTestEdits.ApplyFix(mSource, mFound[0].Fixes[0])) > 0);
  // Ohne replacement keine Korrektur.
  Assert.AreEqual(0, Integer(Length(Found(mSource, '[{"name": "Werkzeug.TDaten.Laden"}]')[0].Fixes)));
end;

procedure TForbiddenSymbolTests.EmptyListIsSilent;
var
  mSource: string;
begin
  mSource := Source('', '', '  Writeln(''x'');'#10'  DateiDa(''x'');'#10);
  Assert.AreEqual(0, Integer(Length(Found(mSource, '[]'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TForbiddenSymbolRule.Create, mSource,
    '{"rules": {"forbidden-symbol": "warning"}}', 'Formular.pas'))));
  // Eintrag mit unbekannter Art gilt nicht.
  Assert.AreEqual(0, Integer(Length(Found(mSource, '[{"name": "Werkzeug.DateiDa", "kind": "methode"}]'))));
  // Standard aus.
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TForbiddenSymbolRule.Create, mSource, '', 'Formular.pas'))));
end;

procedure TForbiddenSymbolTests.FirstArgumentFilters;
var
  mSource: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := Source('', '  mLog: TextFile;'#10, '  Writeln(''a'');'#10'  Writeln(ErrOutput, ''b'');'#10 +
    '  Writeln(mLog, ''c'');'#10'  Write;'#10'  TThread.Queue(nil, nil);'#10'  TThread.Queue(ADaten, nil);'#10 +
    '  TThread.ForceQueue(nil, nil);'#10);
  // Wie Tools/Check-ConsoleOutput.ps1: ErrOutput erlaubt; eine Datei (Typ TextFile) schreibt nicht auf stdout.
  mFound := Found(mSource, '[{"name": "System.Write*", "kind": "routine", "allowFirstArgument": ["ErrOutput", ' +
    '"TextFile", "Text"]}]');
  Assert.AreEqual(2, Integer(Length(mFound)));
  Assert.AreEqual('Writeln', Covered(mSource, mFound[0].Range));
  Assert.AreEqual('Write', Covered(mSource, mFound[1].Range));
  // Wie Tools/Check-MainThreadQueue.ps1: nur mit nil als erstem Argument.
  mFound := Found(mSource, '[{"name": "System.Classes.TThread.*Queue", "firstArgument": ["nil"]}]');
  Assert.AreEqual(2, Integer(Length(mFound)));
  Assert.AreEqual('TThread.Queue', Covered(mSource, mFound[0].Range));
  Assert.AreEqual('TThread.ForceQueue', Covered(mSource, mFound[1].Range));
end;

procedure TForbiddenSymbolTests.UnresolvedQualifierMatchesTail;
var
  mIndex: ISymbolIndex;
  mSource: string;
begin
  // Mit indexierter Unit: aufgelöst, auch über einen Nachfahren.
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText('unit System.Classes;'#10'interface'#10'type'#10 +
    '  TThread = class'#10'  public'#10'    class procedure Queue(AThread: TThread; AProc: Pointer);'#10 +
    '  end;'#10'implementation'#10'end.', 'C:\BDS\source\System.Classes.pas', nil));
  mSource := 'unit Formular;'#10'interface'#10'uses System.Classes;'#10'type'#10 +
    '  TArbeit = class(TThread)'#10'  end;'#10'implementation'#10'procedure Pruefen;'#10'begin'#10 +
    '  TThread.Queue(nil, nil);'#10'  TArbeit.Queue(nil, nil);'#10'end;'#10'end.';
  Assert.AreEqual(2, Integer(Length(TRuleAssert.IndexFindings(TForbiddenSymbolRule.Create, mSource, mIndex,
    Config('[{"name": "System.Classes.TThread.Queue"}]'), 'Formular.pas'))));
  // Eigene Klasse TThread: aufgelöst als Formular.TThread, also kein Treffer.
  mSource := 'unit Formular;'#10'interface'#10'type'#10'  TThread = class'#10'  public'#10 +
    '    class procedure Queue(AThread: TThread; AProc: Pointer);'#10'  end;'#10'implementation'#10 +
    'class procedure TThread.Queue(AThread: TThread; AProc: Pointer);'#10'begin'#10'end;'#10 +
    'procedure Pruefen;'#10'begin'#10'  TThread.Queue(nil, nil);'#10'end;'#10'end.';
  Assert.AreEqual(0, Integer(Length(Found(mSource, '[{"name": "System.Classes.TThread.Queue"}]'))));
  // Unbekanntes TThread (Unit nicht indexiert): geschriebener Name gegen das Ende des Eintrags.
  mSource := Source('', '', '  TThread.Queue(nil, nil);'#10'  Unbekannt.Queue(nil, nil);'#10'  Queue(nil, nil);'#10);
  Assert.AreEqual(1, Integer(Length(Found(mSource, '[{"name": "System.Classes.TThread.Queue"}]'))));
end;

procedure TForbiddenSymbolTests.BareNameFromUnindexedUnit;
const
  cEntry = '[{"name": "Winapi.Windows.CreateProcess"}]';
var
  mIndex: ISymbolIndex;
  mSource: string;
begin
  // Unit eingebunden, aber nicht indexiert (RTL ohne Quelltext): der einfache Name zählt.
  mSource := 'unit Formular;'#10'interface'#10'implementation'#10'uses Winapi.Windows;'#10'procedure Pruefen;'#10 +
    'begin'#10'  CreateProcess(nil, nil);'#10'end;'#10'end.';
  Assert.AreEqual(1, Integer(Length(Found(mSource, cEntry))));
  // Ohne die Unit in uses: unbekannter Name, kein Treffer.
  mSource := Source('', '', '  CreateProcess(nil, nil);'#10);
  Assert.AreEqual(0, Integer(Length(Found(mSource, cEntry))));
  // Eigene Routine gleichen Namens: aufgelöst als Formular.CreateProcess.
  mSource := 'unit Formular;'#10'interface'#10'implementation'#10'uses Winapi.Windows;'#10 +
    'procedure CreateProcess(A, B: Pointer);'#10'begin'#10'end;'#10'procedure Pruefen;'#10'begin'#10 +
    '  CreateProcess(nil, nil);'#10'end;'#10'end.';
  Assert.AreEqual(0, Integer(Length(Found(mSource, cEntry))));
  // Indexierte Unit ohne diesen Namen: Der Name kommt nicht von dort.
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText('unit Winapi.Windows;'#10'interface'#10 +
    'function CloseHandle(AHandle: NativeUInt): Boolean;'#10'implementation'#10'end.',
    'C:\BDS\source\Winapi.Windows.pas', nil));
  mSource := 'unit Formular;'#10'interface'#10'implementation'#10'uses Winapi.Windows;'#10'procedure Pruefen;'#10 +
    'begin'#10'  CreateProcess(nil, nil);'#10'end;'#10'end.';
  Assert.AreEqual(0, Integer(Length(TRuleAssert.IndexFindings(TForbiddenSymbolRule.Create, mSource, mIndex,
    Config(cEntry), 'Formular.pas'))));
end;

procedure TForbiddenSymbolTests.SeverityPerEntry;
var
  mSource: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := Source('', '', '  DateiDa(''x'');'#10'  ADaten.Laden;'#10);
  mFound := Found(mSource, '[{"name": "Werkzeug.DateiDa", "severity": "error"}, {"name": "Werkzeug.TDaten.Laden"}, ' +
    '{"name": "Werkzeug.TDaten", "severity": "off"}]');
  Assert.AreEqual(2, Integer(Length(mFound)));
  Assert.AreEqual(Ord(TRuleSeverity.Error), Ord(mFound[0].Severity));
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFound[1].Severity));
  Assert.AreEqual('ADaten.Laden ist in diesem Projekt verboten (atlas.json › forbidden-symbol).', mFound[1].Message);
end;

procedure TForbiddenSymbolTests.ParseSymbols;
var
  mSymbols: TArray<TForbiddenSymbol>;
  mKind: TForbiddenKind;
begin
  mSymbols := TForbiddenSymbolRule.ParseSymbols('{"symbols": [{"name": " A.B ", "kind": "enumValue", ' +
    '"message": "M", "replacement": "R", "severity": "hint", "units": ["U*"], "firstArgument": ["nil"], ' +
    '"allowFirstArgument": ["X"]}, {"kind": "type"}, 3]}');
  Assert.AreEqual(1, Integer(Length(mSymbols)));
  Assert.AreEqual('A.B', mSymbols[0].Name);
  Assert.AreEqual(Ord(TForbiddenKind.EnumValue), Ord(mSymbols[0].Kind));
  Assert.AreEqual('M', mSymbols[0].Message);
  Assert.AreEqual('R', mSymbols[0].Replacement);
  Assert.AreEqual(Ord(TRuleSeverity.Hint), Ord(mSymbols[0].Severity));
  Assert.AreEqual('U*', mSymbols[0].Units[0]);
  Assert.AreEqual('nil', mSymbols[0].FirstArgument[0]);
  Assert.AreEqual('X', mSymbols[0].AllowFirstArgument[0]);
  Assert.AreEqual(0, Integer(Length(TForbiddenSymbolRule.ParseSymbols(''))));
  Assert.IsTrue(TForbiddenSymbolRule.TryParseKind('Property', mKind));
  Assert.AreEqual(Ord(TForbiddenKind.Property_), Ord(mKind));
  Assert.IsFalse(TForbiddenSymbolRule.TryParseKind('methode', mKind));
  Assert.IsTrue(mSymbols[0].MatchesTail('A.B'));
  Assert.IsFalse(mSymbols[0].MatchesTail('B'));
end;

procedure TForbiddenSymbolTests.ReferenceProjectMatchesMarkers;
const
  cMarker = '// ERWARTET-OPTION: forbidden-symbol';
  // Wie im README des Referenzprojekts.
  cSymbols = '[{"name": "System.Write*", "kind": "routine", "message": "Nur über das Protokoll", ' +
    '"allowFirstArgument": ["ErrOutput", "TextFile", "Text"]}, {"name": "Ref.Pruefung.Verstoesse.AltMelden", ' +
    '"replacement": "Melden", "units": ["Ref.*"]}, {"name": "System.Classes.TThread.*Queue", ' +
    '"firstArgument": ["nil"], "units": ["Ref.Pruefung.*"]}]';
var
  mFolder, mFileName, mExpected, mActual: string;
  mFiles, mTexts, mLines: TArray<string>;
  mFormat: TFileFormat;
  mIndex: ISymbolIndex;
  mFinding: TRuleFinding;
  mFile, mLine: Integer;
begin
  // Golden-Korpus mit Optionen (#152): alle Units des Referenzprojekts und TThread als Stub im Index; genau die
  // markierten Zeilen, jede weitere Meldung ist ein Fehlalarm.
  mFolder := TTestData.ReferenceFolder;
  if mFolder = '' then
  begin
    // Referenzprojekt nicht gefunden; Prüfung übersprungen
    Exit;
  end;
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText('unit System.Classes;'#10'interface'#10'type'#10 +
    '  TThreadProcedure = reference to procedure;'#10'  TThread = class'#10'  public'#10 +
    '    class procedure Queue(const AThread: TThread; const AThreadProc: TThreadProcedure);'#10 +
    '    class function CurrentThread: TThread;'#10'  end;'#10'implementation'#10'end.',
    'C:\BDS\source\System.Classes.pas', nil));
  mFiles := nil;
  mTexts := nil;
  for mFileName in TDirectory.GetFiles(TPath.Combine(mFolder, 'Source'), '*.pas') do
  begin
    mFiles := mFiles + [mFileName];
    mTexts := mTexts + [TFileEncoding.Decode(TFile.ReadAllBytes(mFileName), mFormat)];
    mIndex.AddUnit(TIndexExtractor.ExtractText(mTexts[High(mTexts)], mFileName, nil));
  end;
  mExpected := '';
  mActual := '';
  for mFile := 0 to High(mFiles) do
  begin
    mLines := mTexts[mFile].Replace(#13#10, #10).Split([#10]);
    for mLine := 0 to High(mLines) do
    begin
      if mLines[mLine].Contains(cMarker) then
      begin
        mExpected := mExpected + ExtractFileName(mFiles[mFile]) + ':' + IntToStr(mLine + 1) + #10;
      end;
    end;
    for mFinding in TRuleAssert.IndexFindings(TForbiddenSymbolRule.Create, mTexts[mFile], mIndex, Config(cSymbols),
      ExtractFileName(mFiles[mFile])) do
    begin
      mActual := mActual + ExtractFileName(mFiles[mFile]) + ':' + IntToStr(mFinding.Range.StartPos.Line + 1) + #10;
    end;
  end;
  Assert.AreNotEqual('', mExpected, 'Keine Markierungen im Referenzprojekt');
  Assert.AreEqual(mExpected, mActual);
  mFiles := nil;
  mTexts := nil;
  mLines := nil;
end;

procedure TForbiddenSymbolTests.SuggestsEachKindOfSymbol;
var
  mSuggestion: TForbiddenSuggestion;

  procedure Expect(const ABody, AName: string; AKind: TForbiddenKind);
  begin
    Assert.IsTrue(Suggested(ABody, mSuggestion), ABody);
    Assert.AreEqual(AName, mSuggestion.Name, ABody);
    Assert.AreEqual(Ord(AKind), Ord(mSuggestion.Kind), ABody);
    Assert.AreEqual(1, mSuggestion.Overloads, ABody);
  end;

begin
  Expect('  if DateiD|a(''x'') then Exit;'#10, 'Werkzeug.DateiDa', TForbiddenKind.Routine);
  Expect('  mFarbe: TFarbe;'#10'  mFarbe := TFa|rbe(0);'#10, 'Werkzeug.TFarbe', TForbiddenKind.Type_);
  Expect('  if cGren|ze = 10 then Exit;'#10, 'Werkzeug.cGrenze', TForbiddenKind.Constant);
  Expect('  ADaten.FWe|rt := 1;'#10, 'Werkzeug.TDaten.FWert', TForbiddenKind.Field);
  Expect('  mFarbe := ADaten.We|rt;'#10, 'Werkzeug.TDaten.Wert', TForbiddenKind.Property_);
  Expect('  mFarbe := fbGr|uen;'#10, 'Werkzeug.TFarbe.fbGruen', TForbiddenKind.EnumValue);
  Assert.AreEqual('Werkzeug', mSuggestion.DeclaringUnit);
  Assert.AreEqual('fbGruen', mSuggestion.Written);
  Assert.AreEqual('enumValue', mSuggestion.KindName);
end;

procedure TForbiddenSymbolTests.SuggestsMethodOfVariable;
var
  mSuggestion: TForbiddenSuggestion;
begin
  // Die Regel vergleicht den Namen der Deklaration, nicht den der Variablen.
  Assert.IsTrue(Suggested('  ADaten.Lad|en;'#10, mSuggestion));
  Assert.AreEqual('Werkzeug.TDaten.Laden', mSuggestion.Name);
  Assert.AreEqual('ADaten.Laden', mSuggestion.Written);
  Assert.AreEqual('routine', mSuggestion.KindName);
  Assert.AreEqual('Werkzeug', mSuggestion.DeclaringUnit);
  // Das Ende des Namens zählt auch, wenn der Cursor direkt dahinter steht.
  Assert.IsTrue(Suggested('  ADaten.Laden|;'#10, mSuggestion));
  Assert.AreEqual('Werkzeug.TDaten.Laden', mSuggestion.Name);
end;

procedure TForbiddenSymbolTests.SuggestsFirstArgumentOfLiteralsAndNil;
var
  mSuggestion: TForbiddenSuggestion;
begin
  Assert.IsTrue(Suggested('  TThread.Que|ue(nil, nil);'#10, mSuggestion));
  Assert.AreEqual('System.Classes.TThread.Queue', mSuggestion.Name);
  Assert.AreEqual('nil', mSuggestion.FirstArgument);
  Assert.IsTrue(Suggested('  DateiD|a(''x.txt'');'#10, mSuggestion));
  Assert.AreEqual('''x.txt''', mSuggestion.FirstArgument);
  Assert.IsTrue(Suggested('  DateiD|a(mName);'#10, mSuggestion));
  Assert.AreEqual('', mSuggestion.FirstArgument);
  Assert.IsTrue(Suggested('  DateiD|a;'#10, mSuggestion));
  Assert.AreEqual('', mSuggestion.FirstArgument);
end;

procedure TForbiddenSymbolTests.SuggestionFromArgumentOrBracketNamesTheCall;
var
  mSuggestion: TForbiddenSuggestion;
begin
  // Auf dem Argument (lokale Variable) und auf einem Literal: der aufgerufene Name.
  Assert.IsTrue(Suggested('  DateiDa(m|Name);'#10, mSuggestion));
  Assert.AreEqual('Werkzeug.DateiDa', mSuggestion.Name);
  Assert.IsTrue(Suggested('  DateiDa(''ab|c'');'#10, mSuggestion));
  Assert.AreEqual('Werkzeug.DateiDa', mSuggestion.Name);
  Assert.IsTrue(Suggested('  DateiDa|(mName);'#10, mSuggestion));
  Assert.AreEqual('Werkzeug.DateiDa', mSuggestion.Name);
end;

procedure TForbiddenSymbolTests.SuggestionCountsOverloads;
var
  mSuggestion: TForbiddenSuggestion;
begin
  Assert.IsTrue(Suggested('  Zei|gen(5);'#10, mSuggestion));
  Assert.AreEqual('Anzeige.Zeigen', mSuggestion.Name);
  Assert.AreEqual(2, mSuggestion.Overloads);
  Assert.AreEqual('5', mSuggestion.FirstArgument);
end;

procedure TForbiddenSymbolTests.SuggestsWrittenNameWhenQualifierIsUnknown;
var
  mSuggestion: TForbiddenSuggestion;
begin
  Assert.IsTrue(Suggested('  Unbekannt.Que|ue(nil);'#10, mSuggestion));
  Assert.AreEqual('Unbekannt.Queue', mSuggestion.Name);
  Assert.AreEqual('Unbekannt.Queue', mSuggestion.Written);
  Assert.AreEqual('', mSuggestion.DeclaringUnit);
  Assert.AreEqual(Ord(TForbiddenKind.Any), Ord(mSuggestion.Kind));
  Assert.AreEqual('nil', mSuggestion.FirstArgument);
end;

procedure TForbiddenSymbolTests.SuggestsNothingOnLocalsAndBlanks;
var
  mSuggestion: TForbiddenSuggestion;
begin
  Assert.IsFalse(Suggested('  m|Name := '''';'#10, mSuggestion), 'lokale Variable');
  Assert.IsFalse(Suggested('  mName := ''''; |'#10, mSuggestion), 'Leerraum');
  Assert.IsFalse(Suggested('  if mName = '''' then'#10'  |  mName := ''x'';'#10, mSuggestion), 'Einrückung');
  // Aufruf in einer anonymen Methode: nicht der Aufruf darum.
  Assert.IsFalse(Suggested('  TThread.Queue(nil, procedure'#10'    begin'#10'      | '#10'    end);'#10, mSuggestion));
end;

procedure TForbiddenSymbolTests.SuggestedEntryHitsTheMarkedPlace;
const
  cBodies: array[0..5] of string = ('  DateiD|a(''x'');'#10, '  ADaten.FWe|rt := 1;'#10, '  ADaten.Lad|en;'#10,
    '  Zei|gen(5);'#10, '  TThread.Que|ue(nil, nil);'#10, '  mFarbe := fbGr|uen;'#10);
var
  mSuggestion: TForbiddenSuggestion;
  mBody, mEntry, mSource: string;
  mFound: TArray<TRuleFinding>;
begin
  // Abnahme: Der Eintrag aus dem Vorschlag trifft genau die Stelle, auf der der Cursor stand.
  for mBody in cBodies do
  begin
    Assert.IsTrue(Suggested(mBody, mSuggestion), mBody);
    mEntry := '{"name": "' + mSuggestion.Name + '", "kind": "' + mSuggestion.KindName + '"}';
    mSource := StringReplace(StringReplace(Source('', '  mName: string;'#10'  mFarbe: TFarbe;'#10, mBody), '|', '',
      []), 'uses Werkzeug;', 'uses Werkzeug, System.Classes, Anzeige;', []);
    mFound := TRuleAssert.IndexFindings(TForbiddenSymbolRule.Create, mSource, SuggestIndex,
      Config('[' + mEntry + ']'), 'Formular.pas');
    Assert.AreEqual(1, Integer(Length(mFound)), mEntry);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TForbiddenSymbolTests);

end.
