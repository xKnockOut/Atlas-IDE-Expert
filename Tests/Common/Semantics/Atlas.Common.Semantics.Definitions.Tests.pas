unit Atlas.Common.Semantics.Definitions.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.Definitions;

type
  [TestFixture]
  TDefinitionsTests = class
  private
    FIndex: ISymbolIndex;
    FResolver: TNameResolver;
    function TargetsAt(const AMarker: string; AOccurrence: Integer; ADeclaration: Boolean): TArray<TDefinitionTarget>;
    function TargetsIn(const AText, AMarker: string; AOccurrence: Integer;
      ADeclaration: Boolean): TArray<TDefinitionTarget>;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure DefinitionOfMethodCallIsImplementation;
    [Test]
    procedure DeclarationOfMethodCallIsClassMember;
    [Test]
    procedure DefinitionOnImplementationJumpsBack;
    [Test]
    procedure DefinitionCrossesUnits;
    [Test]
    procedure UnitNameJumpsToFileStart;
    /// <summary>Jedes Ziel nennt seine Unit und seinen umgebenden Typ; nur Unit-Namen meinen die ganze Unit, lokale
    /// Namen keine.</summary>
    [Test]
    procedure TargetsNameTheirUnit;
    [Test]
    procedure LocalVariableAndUnknownName;
    [Test]
    procedure TypeDefinitionFollowsDeclaredTypes;
    /// <summary>Überladungen: Deklaration und Implementierung derselben Variante (gleiche Parametertypen); vorher
    /// galt immer die erste Überladung (Hover auf der zweiten zeigte die erste).</summary>
    [Test]
    procedure OverloadsPairByParameters;
    /// <summary>Genau zwei Überladungen ohne Rumpf (Interface, abstrakt) oder nur mit Rumpf (implementation-Abschnitt)
    /// sind zwei Routinen: Jeder Aufruf und jede Deklaration führt zur eigenen.</summary>
    [Test]
    procedure TwoOverloadsAreNoPair;
    /// <summary>Freie Routine, die overload auch am Rumpf nennt und den Parametertyp dort anders schreibt: Deklaration
    /// (interface-Abschnitt bzw. forward) und Rumpf bleiben ein Paar.</summary>
    [Test]
    procedure RepeatedOverloadKeepsPair;
    /// <summary>Gepinnter Baum und einzelner Aufruf finden dieselben Ziele.</summary>
    [Test]
    procedure PinnedTreeFindsTheSame;
    /// <summary>Ziele aller Namen einer Unit: viermal so viele Routinen dauern höchstens achtmal so lange (#4336). Mit
    /// einer Suche durch alle Symbole je Name war es das Sechzehnfache.</summary>
    [Test]
    [Category('Benchmark')]
    procedure TargetsGrowLinearlyWithTheUnit;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  System.Generics.Collections,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Tests.SourceText;

const
  cHauptFile = 'C:\P\Haupt.pas';

  cUnitWerkzeug =
    'unit Werkzeug;'#10 +
    'interface'#10 +
    'procedure Rechne;'#10 +
    'implementation'#10 +
    'procedure Rechne;'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.';

  cUnitHaupt =
    'unit Haupt;'#10 +
    'interface'#10 +
    'uses Werkzeug;'#10 +
    'type'#10 +
    '  TFoo = class'#10 +
    '    procedure Bar;'#10 +
    '    procedure Baz;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure TFoo.Bar;'#10 +
    'var'#10 +
    '  Wert: Integer;'#10 +
    'begin'#10 +
    '  Wert := 1;'#10 +
    '  Baz;'#10 +
    '  Rechne;'#10 +
    '  Unbekannt;'#10 +
    'end;'#10 +
    'procedure TFoo.Baz;'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.';

  cKonsoleFile = 'C:\P\Konsole.pas';

  cUnitKonsole =
    'unit Konsole;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TKonsole = class'#10 +
    '    procedure Progress(const S: string); overload;'#10 +
    '    procedure Progress(const S: string; Force: Boolean); overload;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure TKonsole.Progress(const S: string);'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure TKonsole.Progress(const S: string; Force: Boolean);'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.';

{ TDefinitionsTests }

function TDefinitionsTests.TargetsAt(const AMarker: string; AOccurrence: Integer;
  ADeclaration: Boolean): TArray<TDefinitionTarget>;
var
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.Parse(cUnitHaupt);
  try
    Result := TDefinitions.Targets(FResolver, FIndex, mTree, cHauptFile,
      TTestSource.PositionOf(cUnitHaupt, AMarker, AOccurrence), ADeclaration);
  finally
    mTree.Free;
  end;
end;

function TDefinitionsTests.TargetsIn(const AText, AMarker: string; AOccurrence: Integer;
  ADeclaration: Boolean): TArray<TDefinitionTarget>;
var
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.Parse(AText);
  try
    Result := TDefinitions.Targets(FResolver, FIndex, mTree, cKonsoleFile, TTestSource.PositionOf(AText, AMarker, AOccurrence),
      ADeclaration);
  finally
    mTree.Free;
  end;
end;

procedure TDefinitionsTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitWerkzeug, 'C:\P\Werkzeug.pas', nil));
  FResolver := TNameResolver.Create(FIndex);
end;

procedure TDefinitionsTests.TearDown;
begin
  FResolver.Free;
  FIndex := nil;
end;

procedure TDefinitionsTests.DefinitionOfMethodCallIsImplementation;
var
  mTargets: TArray<TDefinitionTarget>;
begin
  mTargets := TargetsAt('Baz;', 2, False);
  Assert.AreEqual(1, Integer(Length(mTargets)));
  Assert.AreEqual(cHauptFile, mTargets[0].FileName);
  Assert.AreEqual(18, mTargets[0].SelectionRange.StartPos.Line);
end;

procedure TDefinitionsTests.DeclarationOfMethodCallIsClassMember;
var
  mTargets: TArray<TDefinitionTarget>;
begin
  mTargets := TargetsAt('Baz;', 2, True);
  Assert.AreEqual(1, Integer(Length(mTargets)));
  Assert.AreEqual(6, mTargets[0].SelectionRange.StartPos.Line);
end;

procedure TDefinitionsTests.DefinitionOnImplementationJumpsBack;
var
  mTargets: TArray<TDefinitionTarget>;
begin
  // Auf der Deklaration in der Klasse: zur Implementierung.
  mTargets := TargetsAt('Bar;', 1, False);
  Assert.AreEqual(9, mTargets[0].SelectionRange.StartPos.Line);
  // Auf dem Namen der Implementierung: zurück zur Deklaration.
  mTargets := TargetsAt('Bar;', 2, False);
  Assert.AreEqual(5, mTargets[0].SelectionRange.StartPos.Line);
end;

procedure TDefinitionsTests.DefinitionCrossesUnits;
var
  mTargets: TArray<TDefinitionTarget>;
begin
  mTargets := TargetsAt('Rechne;', 1, False);
  Assert.AreEqual(1, Integer(Length(mTargets)));
  Assert.AreEqual('C:\P\Werkzeug.pas', mTargets[0].FileName);
  Assert.AreEqual(4, mTargets[0].SelectionRange.StartPos.Line);
  mTargets := TargetsAt('Rechne;', 1, True);
  Assert.AreEqual(2, mTargets[0].SelectionRange.StartPos.Line);
end;

procedure TDefinitionsTests.UnitNameJumpsToFileStart;
var
  mTargets: TArray<TDefinitionTarget>;
begin
  mTargets := TargetsAt('Werkzeug;', 1, False);
  Assert.AreEqual(1, Integer(Length(mTargets)));
  Assert.AreEqual('C:\P\Werkzeug.pas', mTargets[0].FileName);
  Assert.AreEqual(0, mTargets[0].SelectionRange.StartPos.Line);
  Assert.AreEqual(0, mTargets[0].SelectionRange.StartPos.Character);
end;

procedure TDefinitionsTests.TargetsNameTheirUnit;
var
  mTarget: TDefinitionTarget;
begin
  mTarget := TargetsAt('Werkzeug;', 1, True)[0];
  Assert.AreEqual('Werkzeug', mTarget.UnitName);
  Assert.IsTrue(mTarget.IsWholeUnit);
  mTarget := TargetsAt('Rechne;', 1, True)[0];
  Assert.AreEqual('Werkzeug', mTarget.UnitName);
  Assert.IsFalse(mTarget.IsWholeUnit);
  Assert.AreEqual('', mTarget.Container, 'Routine der Unit');
  Assert.AreEqual('Haupt', TargetsAt('Baz;', 2, True)[0].UnitName);
  Assert.AreEqual('TFoo', TargetsAt('Baz;', 2, True)[0].Container);
  mTarget := TargetsAt('Wert :=', 1, True)[0];
  Assert.AreEqual('', mTarget.UnitName);
  Assert.IsFalse(mTarget.IsWholeUnit);
end;

procedure TDefinitionsTests.LocalVariableAndUnknownName;
var
  mTargets: TArray<TDefinitionTarget>;
begin
  mTargets := TargetsAt('Wert :=', 1, False);
  Assert.AreEqual(1, Integer(Length(mTargets)));
  Assert.AreEqual(cHauptFile, mTargets[0].FileName);
  Assert.AreEqual(11, mTargets[0].SelectionRange.StartPos.Line);
  mTargets := TargetsAt('Unbekannt', 1, False);
  Assert.AreEqual(0, Integer(Length(mTargets)));
end;

procedure TDefinitionsTests.TypeDefinitionFollowsDeclaredTypes;
const
  cSource =
    'unit Typen;'#10 +                       // 0
    'interface'#10 +                         // 1
    'type'#10 +                              // 2
    '  TBasis = class end;'#10 +             // 3
    '  TAlias = TBasis;'#10 +                // 4
    'var Global: TAlias;'#10 +               // 5
    'implementation'#10 +                    // 6
    'function Liefere(Zahl: Integer): TBasis;'#10 + // 7
    'begin'#10 +                             // 8
    '  Global := Liefere(Zahl);'#10 +        // 9
    'end;'#10 +                              // 10
    'end.';
var
  mTree: TSyntaxTree;
  mTargets: TArray<TDefinitionTarget>;
begin
  mTree := TPascalParser.Parse(cSource);
  try
    // Variable mit Alias-Typ: zum Zieltyp des Alias.
    mTargets := TDefinitions.TypeTargets(FResolver, mTree, 'C:\P\Typen.pas', TTestSource.PositionOf(cSource, 'Global :=', 1));
    Assert.AreEqual(1, Integer(Length(mTargets)));
    Assert.AreEqual(3, mTargets[0].SelectionRange.StartPos.Line);
    // Funktion: zum Ergebnistyp.
    mTargets := TDefinitions.TypeTargets(FResolver, mTree, 'C:\P\Typen.pas', TTestSource.PositionOf(cSource, 'Liefere(Zahl)', 1));
    Assert.AreEqual(1, Integer(Length(mTargets)));
    Assert.AreEqual(3, mTargets[0].SelectionRange.StartPos.Line);
    // Integer steht nicht im Index: kein Ziel.
    mTargets := TDefinitions.TypeTargets(FResolver, mTree, 'C:\P\Typen.pas', TTestSource.PositionOf(cSource, 'Zahl);', 1));
    Assert.AreEqual(0, Integer(Length(mTargets)));
  finally
    mTree.Free;
  end;
end;

procedure TDefinitionsTests.OverloadsPairByParameters;
const
  cZweite = 'Progress(const S: string; Force';
  cErste = 'Progress(const S: string)';
var
  mTargets: TArray<TDefinitionTarget>;
begin
  // Hover und Strg+Umschalt+↑ auf der zweiten Überladung: ihre eigene Deklaration.
  mTargets := TargetsIn(cUnitKonsole, cZweite, 1, True);
  Assert.AreEqual(1, Integer(Length(mTargets)));
  Assert.AreEqual(5, mTargets[0].SelectionRange.StartPos.Line, 'Deklaration der zweiten');
  Assert.AreEqual(5, mTargets[0].Range.StartPos.Line, 'Bereich der zweiten');
  // F12 auf der Deklaration der zweiten: ihre Implementierung, und zurück.
  mTargets := TargetsIn(cUnitKonsole, cZweite, 1, False);
  Assert.AreEqual(11, mTargets[0].SelectionRange.StartPos.Line, 'Implementierung der zweiten');
  mTargets := TargetsIn(cUnitKonsole, cZweite, 2, False);
  Assert.AreEqual(5, mTargets[0].SelectionRange.StartPos.Line, 'zurück zur zweiten');
  // Die erste bleibt bei sich.
  mTargets := TargetsIn(cUnitKonsole, cErste, 1, False);
  Assert.AreEqual(8, mTargets[0].SelectionRange.StartPos.Line, 'Implementierung der ersten');
  mTargets := TargetsIn(cUnitKonsole, cErste, 2, False);
  Assert.AreEqual(4, mTargets[0].SelectionRange.StartPos.Line, 'zurück zur ersten');
end;

procedure TDefinitionsTests.TwoOverloadsAreNoPair;
const
  cText =
    'unit Konsole;'#10 +                                // 0
    'interface'#10 +                                    // 1
    'type'#10 +                                         // 2
    '  IStore = interface'#10 +                         // 3
    '    procedure Save(const AName: string); overload;'#10 + // 4
    '    procedure Save(AId: Integer); overload;'#10 +  // 5
    '  end;'#10 +                                       // 6
    '  TLeser = class'#10 +                             // 7
    '    procedure Lies(const AName: string); overload; virtual; abstract;'#10 + // 8
    '    procedure Lies(AId: Integer); overload; virtual; abstract;'#10 + // 9
    '  end;'#10 +                                       // 10
    'implementation'#10 +                               // 11
    'procedure Innen(const AName: string); overload;'#10 + // 12
    'begin'#10 +                                        // 13
    'end;'#10 +                                         // 14
    'procedure Innen(AId: Integer); overload;'#10 +     // 15
    'begin'#10 +                                        // 16
    'end;'#10 +                                         // 17
    'procedure Lauf(AStore: IStore; ALeser: TLeser);'#10 + // 18
    'begin'#10 +                                        // 19
    '  AStore.Save(1);'#10 +                            // 20
    '  AStore.Save(''a'');'#10 +                        // 21
    '  ALeser.Lies(1);'#10 +                            // 22
    '  ALeser.Lies(''a'');'#10 +                        // 23
    '  Innen(1);'#10 +                                  // 24
    '  Innen(''a'');'#10 +                              // 25
    'end;'#10 +                                         // 26
    'end.';

  /// <summary>Zeilen von Deklaration und Definition zur Stelle AMarker.</summary>
  function LinesAt(const AMarker: string): string;
  begin
    Result := Format('%d %d', [TargetsIn(cText, AMarker, 1, True)[0].SelectionRange.StartPos.Line,
      TargetsIn(cText, AMarker, 1, False)[0].SelectionRange.StartPos.Line]);
  end;

begin
  FIndex.AddUnit(TIndexExtractor.ExtractText(cText, cKonsoleFile, nil));
  Assert.AreEqual('4 4', LinesAt('Save(const'), 'Interface, erste');
  Assert.AreEqual('5 5', LinesAt('Save(AId'), 'Interface, zweite');
  Assert.AreEqual('5 5', LinesAt('Save(1'), 'Aufruf der zweiten');
  Assert.AreEqual('4 4', LinesAt('Save(''a'), 'Aufruf der ersten');
  Assert.AreEqual('9 9', LinesAt('Lies(1'), 'abstrakt');
  Assert.AreEqual('8 8', LinesAt('Lies(''a'), 'abstrakt');
  Assert.AreEqual('12 12', LinesAt('Innen(const'), 'nur in der implementation');
  Assert.AreEqual('15 15', LinesAt('Innen(AId'), 'nur in der implementation');
  Assert.AreEqual('15 15', LinesAt('Innen(1'), 'nur in der implementation');
  Assert.AreEqual('12 12', LinesAt('Innen(''a'), 'nur in der implementation');
end;

procedure TDefinitionsTests.RepeatedOverloadKeepsPair;
const
  cText =
    'unit Konsole;'#10 +                                // 0
    'interface'#10 +                                    // 1
    'procedure Oben(AWert: TKonsole); overload;'#10 +   // 2
    'implementation'#10 +                               // 3
    'procedure Vorne(AWert: TKonsole); overload; forward;'#10 + // 4
    'procedure Oben(AWert: Konsole.TKonsole); overload;'#10 + // 5
    'begin'#10 +                                        // 6
    'end;'#10 +                                         // 7
    'procedure Vorne(AWert: Konsole.TKonsole); overload;'#10 + // 8
    'begin'#10 +                                        // 9
    'end;'#10 +                                         // 10
    'end.';
begin
  Assert.AreEqual(5, TargetsIn(cText, 'Oben(', 1, False)[0].SelectionRange.StartPos.Line);
  Assert.AreEqual(2, TargetsIn(cText, 'Oben(', 2, False)[0].SelectionRange.StartPos.Line);
  Assert.AreEqual(8, TargetsIn(cText, 'Vorne(', 1, False)[0].SelectionRange.StartPos.Line);
  Assert.AreEqual(4, TargetsIn(cText, 'Vorne(', 2, False)[0].SelectionRange.StartPos.Line);
end;

/// <summary>Ziele aller Bezeichner von ATree als Zeile:Spalte, getrennt mit |; -, wo keins ist.</summary>
function AllTargets(AResolver: TNameResolver; const AIndex: ISymbolIndex; ATree: TSyntaxTree;
  const AFileName: string): string;
var
  mIndex: Integer;
  mTargets: TArray<TDefinitionTarget>;
begin
  Result := '';
  for mIndex := 0 to High(ATree.Tokens) do
  begin
    if ATree.Tokens[mIndex].Kind = TPascalTokenKind.Identifier then
    begin
      mTargets := TDefinitions.Targets(AResolver, AIndex, ATree, AFileName, ATree.Tokens[mIndex].StartPos, False);
      if mTargets = nil then
      begin
        Result := Result + '-|';
      end
      else
      begin
        Result := Result + Format('%d:%d|', [mTargets[0].SelectionRange.StartPos.Line,
          mTargets[0].SelectionRange.StartPos.Character]);
      end;
    end;
  end;
end;

procedure TDefinitionsTests.PinnedTreeFindsTheSame;
var
  mTree: TSyntaxTree;
  mSingle, mPinned: string;
begin
  mTree := TPascalParser.Parse(cUnitKonsole);
  try
    mSingle := AllTargets(FResolver, FIndex, mTree, cKonsoleFile);
    FResolver.PinTree(mTree, cKonsoleFile);
    try
      mPinned := AllTargets(FResolver, FIndex, mTree, cKonsoleFile);
    finally
      FResolver.UnpinTree;
    end;
  finally
    mTree.Free;
  end;
  Assert.IsTrue(mSingle.Contains('11:19|'), mSingle);
  Assert.AreEqual(mSingle, mPinned);
end;

/// <summary>Millisekunden für die Ziele aller Namen einer Unit mit ACount Konstanten bei gepinntem Baum; der beste
/// von drei Läufen.</summary>
function TargetsMs(AResolver: TNameResolver; const AIndex: ISymbolIndex; ACount: Integer): Double;
const
  cFile = 'C:\P\Gross.pas';
var
  mText: TStringBuilder;
  mTree: TSyntaxTree;
  mWatch: TStopwatch;
  mIndex, mRun: Integer;
begin
  mText := TStringBuilder.Create;
  try
    mText.Append('unit Gross;'#10'interface'#10'const'#10);
    for mIndex := 1 to ACount do
    begin
      mText.Append(Format('  cWert%d = %d;'#10, [mIndex, mIndex]));
    end;
    mText.Append('implementation'#10'end.');
    mTree := TPascalParser.Parse(mText.ToString);
  finally
    mText.Free;
  end;
  try
    Result := MaxInt;
    for mRun := 1 to 3 do
    begin
      AResolver.PinTree(mTree, cFile);
      try
        mWatch := TStopwatch.StartNew;
        for mIndex := 0 to High(mTree.Tokens) do
        begin
          if mTree.Tokens[mIndex].Kind = TPascalTokenKind.Identifier then
          begin
            TDefinitions.Targets(AResolver, AIndex, mTree, cFile, mTree.Tokens[mIndex].StartPos, True);
          end;
        end;
        if mWatch.Elapsed.TotalMilliseconds < Result then
        begin
          Result := mWatch.Elapsed.TotalMilliseconds;
        end;
      finally
        AResolver.UnpinTree;
      end;
    end;
  finally
    mTree.Free;
  end;
end;

procedure TDefinitionsTests.TargetsGrowLinearlyWithTheUnit;
const
  cSmall = 4000;
var
  mSmall, mLarge: Double;
begin
  mSmall := TargetsMs(FResolver, FIndex, cSmall);
  mLarge := TargetsMs(FResolver, FIndex, 4 * cSmall);
  Assert.IsTrue(mLarge < 8 * mSmall, Format('%d Namen: %.1f ms, %d Namen: %.1f ms', [cSmall, mSmall, 4 * cSmall,
    mLarge]));
end;

initialization
  TDUnitX.RegisterTestFixture(TDefinitionsTests);

end.
