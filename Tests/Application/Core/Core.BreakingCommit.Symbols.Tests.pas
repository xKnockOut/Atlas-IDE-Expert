/// <summary>Tests für die geänderten Symbole des Verursachers im Aufrufpfad der Tests (#3932).</summary>
unit Core.BreakingCommit.Symbols.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Core.BreakingCommit,
  Core.BreakingCommit.Symbols;

type
  /// <summary>Tests der Suche nach den geänderten Symbolen; der Index kennt den jetzigen Stand, Git den Commit.
  /// </summary>
  [TestFixture]
  TBreakingCommitSymbolsTests = class
  private
    /// <summary>Symbolindex der Units.</summary>
    FIndex: ISymbolIndex;
    /// <summary>Namensauflösung über FIndex.</summary>
    FResolver: TNameResolver;
    /// <summary>Ausgabe von git diff für den Commit; '' = Git scheitert.</summary>
    FDiff: string;
    /// <summary>Aufrufe von Git, je einer mit Leerzeichen verbunden.</summary>
    FCalls: TArray<string>;
    /// <summary>Quellen mit dem nachgestellten Git und dem Index.</summary>
    function Sources: TBreakingCommitSymbolSources;
    /// <summary>Gefundene Symbole als "Name|Datei|Zeile" mit Semikolon.</summary>
    function Found(const ATests: TArray<string>): string;
  public
    /// <summary>Index aus der Unit im jetzigen Stand und ihrer Testunit.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt Index, Namensauflösung und Listen frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Das Symbol steht mit der Zeile des jetzigen Stands da, nicht mit der des Commits.</summary>
    [Test]
    procedure FindsMovedSymbolAtCurrentLine;
    /// <summary>Ein geändertes Symbol, das den Test nicht erreicht, fehlt.</summary>
    [Test]
    procedure LeavesOutSymbolsWithoutPathToTest;
    /// <summary>Statt der Methode genügt die Fixture; auch der Name eines Testfalls passt.</summary>
    [Test]
    procedure FixtureAndTestCaseMatch;
    /// <summary>Ein Symbol, das es nicht mehr gibt, entfällt.</summary>
    [Test]
    procedure RemovedSymbolIsLeftOut;
    /// <summary>Scheitert Git (erster Commit), gibt es keine Symbole und keinen Fehler.</summary>
    [Test]
    procedure GitFailureGivesNothing;
    /// <summary>Das Symbol näher am Test steht vorn.</summary>
    [Test]
    procedure NearestSymbolComesFirst;
    /// <summary>Seit dem Commit verschobene Unit: Der Pfad gehört zum jetzigen Stand, wie die Zeile.</summary>
    [Test]
    procedure MovedUnitIsNamedAtCurrentPath;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.History.ChangedFiles,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Semantics.Impact,
  Atlas.Common.Semantics.References,
  Atlas.Tests.FakeGit,
  Core.AffectedTests,
  Core.GitCall;

const
  /// <summary>Wurzel des Repositorys.</summary>
  cRoot = 'C:\P';
  /// <summary>Geänderte Unit.</summary>
  cUnitPath = 'Source/Kasse.pas';
  /// <summary>Unit des Tests.</summary>
  cTestPath = 'Tests/Kasse.Tests.pas';
  /// <summary>Der gesuchte Test.</summary>
  cTestName = 'Kasse.Tests.TKasseTests.Bucht';
  /// <summary>Unit im Commit: ohne die Konstante, die später dazukam; Alt gibt es nur hier.</summary>
  cCommitUnit =
    'unit Kasse;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TKasse = class'#10 +
    '    procedure Buchen;'#10 +
    '    procedure Runden;'#10 +
    '    procedure Drucken;'#10 +
    '    procedure Alt;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure TKasse.Buchen;'#10 +
    'begin'#10 +
    '  Runden;'#10 +
    'end;'#10 +
    'procedure TKasse.Runden;'#10 +
    'begin'#10 +
    '  Exit;'#10 +
    'end;'#10 +
    'procedure TKasse.Drucken;'#10 +
    'begin'#10 +
    '  Exit;'#10 +
    'end;'#10 +
    'procedure TKasse.Alt;'#10 +
    'begin'#10 +
    '  Exit;'#10 +
    'end;'#10 +
    'end.';
  /// <summary>Unit im jetzigen Stand: zwei Zeilen mehr vor der Klasse, Alt fehlt.</summary>
  cCurrentUnit =
    'unit Kasse;'#10 +
    'interface'#10 +
    'const'#10 +
    '  cSatz = 19;'#10 +
    'type'#10 +
    '  TKasse = class'#10 +
    '    procedure Buchen;'#10 +
    '    procedure Runden;'#10 +
    '    procedure Drucken;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure TKasse.Buchen;'#10 +
    'begin'#10 +
    '  Runden;'#10 +
    'end;'#10 +
    'procedure TKasse.Runden;'#10 +
    'begin'#10 +
    '  Exit;'#10 +
    'end;'#10 +
    'procedure TKasse.Drucken;'#10 +
    'begin'#10 +
    '  Exit;'#10 +
    'end;'#10 +
    'end.';
  /// <summary>Text von cTestPath.</summary>
  cTestUnit =
    'unit Kasse.Tests;'#10 +
    'interface'#10 +
    'uses DUnitX.TestFramework;'#10 +
    'type'#10 +
    '  [TestFixture]'#10 +
    '  TKasseTests = class'#10 +
    '  public'#10 +
    '    [Test]'#10 +
    '    procedure Bucht;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'uses Kasse;'#10 +
    'procedure TKasseTests.Bucht;'#10 +
    'var'#10 +
    '  mKasse: TKasse;'#10 +
    'begin'#10 +
    '  mKasse.Buchen;'#10 +
    'end;'#10 +
    'end.';
  /// <summary>Kopf des Diffs von cUnitPath.</summary>
  cHeader =
    'diff --git a/Source/Kasse.pas b/Source/Kasse.pas'#10 +
    '--- a/Source/Kasse.pas'#10 +
    '+++ b/Source/Kasse.pas'#10;
  /// <summary>Zeile im Rumpf von Buchen, Runden, Drucken und Alt in der Fassung des Commits.</summary>
  cBuchenHunk = '@@ -13 +13 @@'#10'-  Alt;'#10'+  Runden;'#10;
  /// <summary>Änderung in Runden.</summary>
  cRundenHunk = '@@ -17 +17 @@'#10'-  Halt;'#10'+  Exit;'#10;
  /// <summary>Änderung in Drucken.</summary>
  cDruckenHunk = '@@ -21 +21 @@'#10'-  Halt;'#10'+  Exit;'#10;
  /// <summary>Änderung in Alt.</summary>
  cAltHunk = '@@ -25 +25 @@'#10'-  Halt;'#10'+  Exit;'#10;
  /// <summary>Kopf von Buchen und Runden in der Klasse im jetzigen Stand.</summary>
  cBuchenFound = 'TKasse.Buchen|Source/Kasse.pas|7';
  /// <summary>Erwarteter Fund für Runden.</summary>
  cRundenFound = 'TKasse.Runden|Source/Kasse.pas|8';

/// <summary>Liest die beiden Units im jetzigen Stand.</summary>
function ReadCurrent(const AFileName: string; out AText: string): Boolean;
begin
  AText := '';
  if SameText(AFileName, TChangedFiles.FullPath(cRoot, cUnitPath)) then
  begin
    AText := cCurrentUnit;
  end
  else if SameText(AFileName, TChangedFiles.FullPath(cRoot, cTestPath)) then
  begin
    AText := cTestUnit;
  end;
  Result := AText <> '';
end;

{ TBreakingCommitSymbolsTests }

procedure TBreakingCommitSymbolsTests.Setup;
begin
  FDiff := '';
  FCalls := nil;
  FIndex := TSymbolIndex.Create;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cCurrentUnit, TChangedFiles.FullPath(cRoot, cUnitPath), nil, nil, True));
  FIndex.AddUnit(TIndexExtractor.ExtractText(cTestUnit, TChangedFiles.FullPath(cRoot, cTestPath), nil, nil, True));
  FResolver := TNameResolver.Create(FIndex);
end;

procedure TBreakingCommitSymbolsTests.TearDown;
begin
  FreeAndNil(FResolver);
  FIndex := nil;
  FCalls := nil;
  FDiff := '';
end;

function TBreakingCommitSymbolsTests.Sources: TBreakingCommitSymbolSources;
var
  mRead: TReferenceReadText;
begin
  mRead := ReadCurrent;
  Result := Default(TBreakingCommitSymbolSources);
  Result.Git := TFakeGit.Call(
    function(const ARoot: string; const AArgs: TArray<string>; out AOutput: string): Boolean
    begin
      FCalls := FCalls + [string.Join(' ', AArgs)];
      AOutput := FDiff;
      if AArgs[0] = 'show' then
      begin
        AOutput := cCommitUnit;
      end;
      Result := AOutput <> '';
    end);
  Result.Current := TCoreAffectedSources.New(FResolver, FIndex, mRead, nil);
  Result.Files := [TChangedFiles.FullPath(cRoot, cUnitPath), TChangedFiles.FullPath(cRoot, cTestPath)];
  Result.Options := TImpactOptions.Default;
  Result.Options.Depth := TImpactAnalysis.cMaxDepth;
end;

function TBreakingCommitSymbolsTests.Found(const ATests: TArray<string>): string;
var
  mSymbol: TBreakingCommitSymbol;
  mTexts: TArray<string>;
begin
  mTexts := nil;
  for mSymbol in TBreakingCommitSymbolSearch.Find(Sources, cRoot, 'c4', ATests) do
  begin
    mTexts := mTexts + [Format('%s|%s|%d', [mSymbol.Name, mSymbol.FileName, mSymbol.Line])];
  end;
  Result := string.Join(';', mTexts);
end;

procedure TBreakingCommitSymbolsTests.FindsMovedSymbolAtCurrentLine;
begin
  FDiff := cHeader + cBuchenHunk;
  Assert.AreEqual(cBuchenFound, Found([cTestName]));
  Assert.AreEqual('diff --no-ext-diff --no-color --src-prefix=a/ --dst-prefix=b/ -U0 -M c4^ c4', FCalls[0]);
  Assert.AreEqual('show c4:Source/Kasse.pas', FCalls[1]);
end;

procedure TBreakingCommitSymbolsTests.LeavesOutSymbolsWithoutPathToTest;
begin
  FDiff := cHeader + cBuchenHunk + cDruckenHunk;
  Assert.AreEqual(cBuchenFound, Found([cTestName]));
  Assert.AreEqual('', Found(['Kasse.Tests.TKasseTests.Druckt']));
end;

procedure TBreakingCommitSymbolsTests.FixtureAndTestCaseMatch;
begin
  FDiff := cHeader + cBuchenHunk;
  Assert.AreEqual(cBuchenFound, Found(['kasse.tests.tkassetests']));
  Assert.AreEqual(cBuchenFound, Found([cTestName + '.Fall1']));
end;

procedure TBreakingCommitSymbolsTests.RemovedSymbolIsLeftOut;
begin
  FDiff := cHeader + cAltHunk;
  Assert.AreEqual('', Found([cTestName]));
end;

procedure TBreakingCommitSymbolsTests.GitFailureGivesNothing;
begin
  Assert.AreEqual('', Found([cTestName]));
  Assert.AreEqual(1, Integer(Length(FCalls)));
end;

procedure TBreakingCommitSymbolsTests.NearestSymbolComesFirst;
begin
  FDiff := cHeader + cRundenHunk;
  Assert.AreEqual(cRundenFound, Found([cTestName]));
  FDiff := cHeader + '@@ -6 +6 @@'#10'-    procedure Rund;'#10'+    procedure Runden;'#10 + cBuchenHunk;
  Assert.AreEqual(cBuchenFound + ';' + cRundenFound, Found([cTestName]));
end;

procedure TBreakingCommitSymbolsTests.MovedUnitIsNamedAtCurrentPath;
begin
  FDiff := (cHeader + cBuchenHunk).Replace('Source/', 'Alt/Kern/');
  Assert.AreEqual(cBuchenFound, Found([cTestName]));
  Assert.AreEqual('show c4:Alt/Kern/Kasse.pas', FCalls[1]);
end;

initialization
  TDUnitX.RegisterTestFixture(TBreakingCommitSymbolsTests);

end.
