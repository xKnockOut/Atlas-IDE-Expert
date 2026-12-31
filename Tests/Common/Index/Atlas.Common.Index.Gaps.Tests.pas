unit Atlas.Common.Index.Gaps.Tests;

// Tests der Index-Lücken (#2993): Speicher der Gründe, uses in inaktiven Zweigen, Zeile des ersten Parserfehlers
// samt Cache und der Eintrag der Gründe beim Aufbau.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Gaps,
  Atlas.Common.Index.Tests;

type
  [TestFixture]
  TIndexGapsStoreTests = class
  public
    /// <summary>Eintrag mit Grund, Groß-/Kleinschreibung egal; ein neuer Eintrag ersetzt den alten.</summary>
    [Test]
    procedure NoteReplacesAndIgnoresCase;
    [Test]
    procedure ForgetAndClearRemoveEntries;
    /// <summary>Nach Unit-Namen sortiert, unabhängig von der Reihenfolge des Eintrags.</summary>
    [Test]
    procedure AllIsSortedByName;
    /// <summary>Mehrere Aufbauten zugleich: Building gilt, bis der letzte endet; ein zu viel gerufenes EndBuild
    /// macht nichts kaputt.</summary>
    [Test]
    procedure BuildCounterNests;
    [Test]
    procedure SymbolIndexOffersTheStore;
  end;

  [TestFixture]
  TIndexInactiveUsesTests = class
  public
    [Test]
    procedure CollectsOnlyUnitsOutsideActiveList;
    /// <summary>Kommentare, Zeichenketten und in-Pfade zählen nicht.</summary>
    [Test]
    procedure IgnoresCommentsStringsAndPaths;
    [Test]
    procedure ReadsEveryUsesClauseAndDropsDuplicates;
    [Test]
    procedure NothingWithoutUses;
    /// <summary>Ein einzelnes & (Operator) darf den Lauf nicht anhalten; maskierte Namen behalten das &.</summary>
    [Test]
    procedure AmpersandMakesProgress;
  end;

  [TestFixture]
  TIndexGapExtractorTests = class
  public
    /// <summary>Ein {$IFDEF}-Zweig, der unter den Symbolen nicht gilt, liefert seine Units als InactiveUses.</summary>
    [Test]
    procedure InactiveBranchUnitsAreListed;
    /// <summary>Gilt der Zweig, steht die Unit in der uses-Liste und nicht in InactiveUses.</summary>
    [Test]
    procedure ActiveBranchUnitsAreNotInactive;
    [Test]
    procedure NoConditionalsMeansNoInactiveUses;
    /// <summary>Syntaktisch kaputter Quelltext meldet die Zeile (ab 1) des ersten Fehlers, fehlerfreier 0.</summary>
    [Test]
    procedure ParseErrorLineIsReported;
    /// <summary>Beides bleibt im Cache erhalten.</summary>
    [Test]
    procedure CacheKeepsInactiveUsesAndErrorLine;
  end;

  [TestFixture]
  TIndexGapBuilderTests = class
  private
    FFiles: TMemoryIndexFileSystem;
    FFileSystem: IIndexFileSystem;
    FIndex: ISymbolIndex;
    FGaps: IIndexGaps;
    procedure Build(const AProbe: TUnitGapProbe);
    function GapOf(const AUnitName: string): TIndexGap;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Probe gilt für jede nicht gefundene Unit NotOnPaths.</summary>
    [Test]
    procedure MissingUnitIsNotOnPathsWithoutProbe;
    /// <summary>Die Probe des Hosts ordnet fehlende Units ihrem Grund zu (nur .dcu, ausgeschlossen).</summary>
    [Test]
    procedure ProbeDecidesTheReason;
    /// <summary>Gefundene, aber nicht lesbare Datei: ParseError ohne Zeile.</summary>
    [Test]
    procedure UnreadableFileIsParseError;
    /// <summary>Gefundene Units tragen keinen Grund ein; Units im inaktiven Zweig sucht der Builder nie.</summary>
    [Test]
    procedure FoundAndInactiveUnitsHaveNoEntry;
    [Test]
    procedure InactiveUsesAreKeptOnTheUnit;
    /// <summary>EnsureUnit (Anfrage nach einer fehlenden Unit) trägt den Grund ebenfalls ein.</summary>
    [Test]
    procedure EnsureUnitNotesTheGap;
    /// <summary>Der Dienst meldet den Aufbau an und ab.</summary>
    [Test]
    procedure ServiceMarksTheBuild;
  end;

implementation

uses
  Atlas.Common.Index.Cache,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Index.Internals.Extractor.InactiveUses,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Builder,
  Atlas.Common.Index.Service;

const
  cMainSource = 'unit Main;'#10'interface'#10'uses Present, Missing.Unit, Compiled, Skipped, Broken;'#10 +
    'implementation'#10'uses'#10'{$IFDEF NOSUCH}'#10'  Hidden,'#10'{$ENDIF}'#10'  Present;'#10'end.';

/// <summary>Auflöser der Builder-Tests: Present und Broken liegen unter C:\Lib, alles andere fehlt.</summary>
function ResolveGapUnit(const AUnitName: string): string;
begin
  Result := '';
  if SameText(AUnitName, 'Present') or SameText(AUnitName, 'Broken') then
  begin
    Result := 'C:\Lib\' + AUnitName + '.pas';
  end;
end;

/// <summary>Probe wie die des Hosts: Compiled gibt es nur als .dcu, Skipped steht unter index.exclude.</summary>
function HostProbe(const AUnitName: string): TIndexGap;
begin
  if SameText(AUnitName, 'Compiled') then
  begin
    Exit(TIndexGap.Make(AUnitName, TIndexGapReason.CompiledOnly, '.dcu'));
  end;
  if SameText(AUnitName, 'Skipped') then
  begin
    Exit(TIndexGap.Make(AUnitName, TIndexGapReason.Excluded, 'C:\Skip\**'));
  end;
  Result := TIndexGap.Make(AUnitName, TIndexGapReason.NotOnPaths);
end;

{ TIndexGapsStoreTests }

procedure TIndexGapsStoreTests.NoteReplacesAndIgnoresCase;
var
  mGaps: IIndexGaps;
  mGap: TIndexGap;
begin
  mGaps := TIndexGaps.Create;
  mGaps.Note(TIndexGap.Make('Vcl.Forms', TIndexGapReason.NotOnPaths));
  Assert.IsTrue(mGaps.TryGet('vcl.forms', mGap));
  Assert.AreEqual<TIndexGapReason>(TIndexGapReason.NotOnPaths, mGap.Reason);
  mGaps.Note(TIndexGap.Make('VCL.FORMS', TIndexGapReason.CompiledOnly, '.dcu'));
  Assert.IsTrue(mGaps.TryGet('Vcl.Forms', mGap));
  Assert.AreEqual<TIndexGapReason>(TIndexGapReason.CompiledOnly, mGap.Reason);
  Assert.AreEqual('.dcu', mGap.Detail);
  Assert.AreEqual(1, Integer(Length(mGaps.All)));
  Assert.IsFalse(mGaps.TryGet('Vcl.Graphics', mGap));
end;

procedure TIndexGapsStoreTests.ForgetAndClearRemoveEntries;
var
  mGaps: IIndexGaps;
  mGap: TIndexGap;
begin
  mGaps := TIndexGaps.Create;
  mGaps.Note(TIndexGap.Make('A', TIndexGapReason.NotOnPaths));
  mGaps.Note(TIndexGap.Make('B', TIndexGapReason.ParseError, '', 12));
  mGaps.Forget('a');
  Assert.IsFalse(mGaps.TryGet('A', mGap));
  Assert.IsTrue(mGaps.TryGet('B', mGap));
  Assert.AreEqual(12, mGap.Line);
  mGaps.Clear;
  Assert.AreEqual(0, Integer(Length(mGaps.All)));
end;

procedure TIndexGapsStoreTests.AllIsSortedByName;
var
  mGaps: IIndexGaps;
  mAll: TArray<TIndexGap>;
begin
  mGaps := TIndexGaps.Create;
  mGaps.Note(TIndexGap.Make('Zeta', TIndexGapReason.NotOnPaths));
  mGaps.Note(TIndexGap.Make('alpha', TIndexGapReason.NotOnPaths));
  mGaps.Note(TIndexGap.Make('Mid', TIndexGapReason.NotOnPaths));
  mAll := mGaps.All;
  Assert.AreEqual(3, Integer(Length(mAll)));
  Assert.AreEqual('alpha', mAll[0].UnitName);
  Assert.AreEqual('Mid', mAll[1].UnitName);
  Assert.AreEqual('Zeta', mAll[2].UnitName);
end;

procedure TIndexGapsStoreTests.BuildCounterNests;
var
  mGaps: IIndexGaps;
begin
  mGaps := TIndexGaps.Create;
  Assert.IsFalse(mGaps.Building);
  mGaps.BeginBuild;
  mGaps.BeginBuild;
  mGaps.EndBuild;
  Assert.IsTrue(mGaps.Building, 'ein zweiter Aufbau läuft noch');
  mGaps.EndBuild;
  Assert.IsFalse(mGaps.Building);
  mGaps.EndBuild;
  Assert.IsFalse(mGaps.Building);
  mGaps.BeginBuild;
  Assert.IsTrue(mGaps.Building, 'der Zähler geht nie unter null');
end;

procedure TIndexGapsStoreTests.SymbolIndexOffersTheStore;
var
  mIndex: ISymbolIndex;
  mGaps: IIndexGaps;
begin
  mIndex := TSymbolIndex.Create;
  Assert.IsTrue(Supports(mIndex, IIndexGaps, mGaps));
  mGaps.Note(TIndexGap.Make('X', TIndexGapReason.NotOnPaths));
  Assert.AreEqual(1, Integer(Length(mGaps.All)));
end;

{ TIndexInactiveUsesTests }

procedure TIndexInactiveUsesTests.CollectsOnlyUnitsOutsideActiveList;
var
  mText: string;
  mNames: TArray<string>;
begin
  mText := 'unit U;'#10'interface'#10'uses A, B;'#10'implementation'#10'uses C, D;'#10'end.';
  mNames := TIndexInactiveUses.Collect(mText, ['A', 'c']);
  Assert.AreEqual(2, Integer(Length(mNames)));
  Assert.AreEqual('B', mNames[0]);
  Assert.AreEqual('D', mNames[1]);
end;

procedure TIndexInactiveUsesTests.IgnoresCommentsStringsAndPaths;
var
  mText: string;
  mNames: TArray<string>;
begin
  mText := 'program P;'#10'// uses Fake1;'#10'{ uses Fake2; }'#10'(* uses Fake3; *)'#10 +
    'uses Real in ''C:\Pfad\uses Fake4;.pas'', Other;'#10'const S = ''uses Fake5;'';'#10'begin end.';
  mNames := TIndexInactiveUses.Collect(mText, []);
  Assert.AreEqual(2, Integer(Length(mNames)));
  Assert.AreEqual('Real', mNames[0]);
  Assert.AreEqual('Other', mNames[1]);
end;

procedure TIndexInactiveUsesTests.ReadsEveryUsesClauseAndDropsDuplicates;
var
  mNames: TArray<string>;
begin
  mNames := TIndexInactiveUses.Collect('unit U;'#10'interface'#10'uses X, x;'#10'implementation'#10'uses X, Y;'#10 +
    'end.', []);
  Assert.AreEqual(2, Integer(Length(mNames)));
  Assert.AreEqual('X', mNames[0]);
  Assert.AreEqual('Y', mNames[1]);
end;

procedure TIndexInactiveUsesTests.NothingWithoutUses;
begin
  Assert.AreEqual(0, Integer(Length(TIndexInactiveUses.Collect('unit U;'#10'interface'#10'implementation'#10'end.',
    []))));
  Assert.AreEqual(0, Integer(Length(TIndexInactiveUses.Collect('', []))));
end;

procedure TIndexInactiveUsesTests.AmpersandMakesProgress;
var
  mNames: TArray<string>;
begin
  mNames := TIndexInactiveUses.Collect('unit U;'#10'interface'#10'uses &Begin, B;'#10'const C = 1 & 2;'#10'end.', []);
  Assert.AreEqual(2, Integer(Length(mNames)));
  Assert.AreEqual('&Begin', mNames[0]);
  Assert.AreEqual('B', mNames[1]);
end;

{ TIndexGapExtractorTests }

procedure TIndexGapExtractorTests.InactiveBranchUnitsAreListed;
var
  mUnit: TUnitIndex;
begin
  mUnit := TIndexExtractor.ExtractText(cMainSource, 'C:\G\Main.pas', []);
  Assert.AreEqual(1, Integer(Length(mUnit.InactiveUses)));
  Assert.AreEqual('Hidden', mUnit.InactiveUses[0]);
  Assert.AreEqual(5, Integer(Length(mUnit.InterfaceUses)));
  Assert.AreEqual(1, Integer(Length(mUnit.ImplementationUses)));
  Assert.AreEqual('Present', mUnit.ImplementationUses[0]);
end;

procedure TIndexGapExtractorTests.ActiveBranchUnitsAreNotInactive;
var
  mUnit: TUnitIndex;
begin
  mUnit := TIndexExtractor.ExtractText(cMainSource, 'C:\G\Main.pas', ['NOSUCH']);
  Assert.AreEqual(0, Integer(Length(mUnit.InactiveUses)));
  Assert.AreEqual(2, Integer(Length(mUnit.ImplementationUses)));
  Assert.AreEqual('Hidden', mUnit.ImplementationUses[0]);
end;

procedure TIndexGapExtractorTests.NoConditionalsMeansNoInactiveUses;
var
  mUnit: TUnitIndex;
begin
  mUnit := TIndexExtractor.ExtractText('unit U;'#10'interface'#10'uses A;'#10'implementation'#10'end.', 'C:\G\U.pas',
    []);
  Assert.AreEqual(0, Integer(Length(mUnit.InactiveUses)));
  Assert.AreEqual(0, mUnit.ParseErrorLine);
end;

procedure TIndexGapExtractorTests.ParseErrorLineIsReported;
var
  mBroken, mClean: TUnitIndex;
begin
  mClean := TIndexExtractor.ExtractText('unit U;'#10'interface'#10'type TX = class end;'#10'implementation'#10'end.',
    'C:\G\U.pas', []);
  Assert.AreEqual(0, mClean.ParseErrorLine);
  mBroken := TIndexExtractor.ExtractText('unit U;'#10'interface'#10'type'#10'  TX = class'#10'    procedure ;;;'#10 +
    '    function (: ;'#10'  end;'#10'implementation'#10'end.', 'C:\G\U.pas', []);
  Assert.IsTrue(mBroken.ParseErrorLine >= 1, 'Zeile ab 1');
  Assert.IsTrue(mBroken.ParseErrorLine <= 9, 'innerhalb der Datei');
end;

procedure TIndexGapExtractorTests.CacheKeepsInactiveUsesAndErrorLine;
var
  mUnit: TUnitIndex;
  mRead: TArray<TUnitIndex>;
begin
  mUnit := TIndexExtractor.ExtractText('unit U;'#10'interface'#10'implementation'#10'end.', 'C:\G\U.pas', []);
  mUnit.InactiveUses := ['Hidden', 'Other'];
  mUnit.ParseErrorLine := 7;
  mRead := TIndexCache.Deserialize(TIndexCache.Serialize([mUnit]));
  Assert.AreEqual(1, Integer(Length(mRead)));
  Assert.AreEqual(2, Integer(Length(mRead[0].InactiveUses)));
  Assert.AreEqual('Hidden', mRead[0].InactiveUses[0]);
  Assert.AreEqual('Other', mRead[0].InactiveUses[1]);
  Assert.AreEqual(7, mRead[0].ParseErrorLine);
end;

{ TIndexGapBuilderTests }

procedure TIndexGapBuilderTests.Setup;
begin
  FFiles := TMemoryIndexFileSystem.Create;
  FFileSystem := FFiles;
  FFiles.Put('C:\G\P.dpr', 'program P;'#10'uses Main in ''Main.pas'';'#10'begin end.', 1);
  FFiles.Put('C:\G\Main.pas', cMainSource, 1);
  FFiles.Put('C:\Lib\Present.pas', 'unit Present;'#10'interface'#10'implementation'#10'end.', 1);
  FIndex := TSymbolIndex.Create;
  Supports(FIndex, IIndexGaps, FGaps);
end;

procedure TIndexGapBuilderTests.TearDown;
begin
  FGaps := nil;
  FIndex := nil;
  FFileSystem := nil;
end;

procedure TIndexGapBuilderTests.Build(const AProbe: TUnitGapProbe);
var
  mBuilder: TIndexBuilder;
begin
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, nil, ResolveGapUnit);
  try
    mBuilder.GapProbe := AProbe;
    mBuilder.Build(['C:\G\P.dpr', 'C:\G\Main.pas'], nil, nil);
  finally
    mBuilder.Free;
  end;
end;

function TIndexGapBuilderTests.GapOf(const AUnitName: string): TIndexGap;
begin
  Assert.IsTrue(FGaps.TryGet(AUnitName, Result), 'Grund für ' + AUnitName);
end;

procedure TIndexGapBuilderTests.MissingUnitIsNotOnPathsWithoutProbe;
begin
  Build(nil);
  Assert.AreEqual<TIndexGapReason>(TIndexGapReason.NotOnPaths, GapOf('Missing.Unit').Reason);
  Assert.AreEqual<TIndexGapReason>(TIndexGapReason.NotOnPaths, GapOf('Compiled').Reason);
  Assert.AreEqual<TIndexGapReason>(TIndexGapReason.NotOnPaths, GapOf('Skipped').Reason);
end;

procedure TIndexGapBuilderTests.ProbeDecidesTheReason;
var
  mGap: TIndexGap;
begin
  Build(HostProbe);
  Assert.AreEqual<TIndexGapReason>(TIndexGapReason.NotOnPaths, GapOf('Missing.Unit').Reason);
  mGap := GapOf('Compiled');
  Assert.AreEqual<TIndexGapReason>(TIndexGapReason.CompiledOnly, mGap.Reason);
  Assert.AreEqual('.dcu', mGap.Detail);
  mGap := GapOf('Skipped');
  Assert.AreEqual<TIndexGapReason>(TIndexGapReason.Excluded, mGap.Reason);
  Assert.AreEqual('C:\Skip\**', mGap.Detail);
end;

procedure TIndexGapBuilderTests.UnreadableFileIsParseError;
var
  mGap: TIndexGap;
begin
  Build(HostProbe);
  mGap := GapOf('Broken');
  Assert.AreEqual<TIndexGapReason>(TIndexGapReason.ParseError, mGap.Reason);
  Assert.AreEqual(0, mGap.Line);
end;

procedure TIndexGapBuilderTests.FoundAndInactiveUnitsHaveNoEntry;
var
  mGap: TIndexGap;
  mUnit: TUnitIndex;
begin
  Build(HostProbe);
  Assert.IsTrue(FIndex.FindUnit('Present', mUnit));
  Assert.IsFalse(FGaps.TryGet('Present', mGap), 'gefundene Unit');
  Assert.IsFalse(FGaps.TryGet('Hidden', mGap), 'inaktiver Zweig wird nie gesucht');
  Assert.IsFalse(FGaps.TryGet('Main', mGap));
end;

procedure TIndexGapBuilderTests.InactiveUsesAreKeptOnTheUnit;
var
  mUnit: TUnitIndex;
begin
  Build(HostProbe);
  Assert.IsTrue(FIndex.FindUnit('Main', mUnit));
  Assert.AreEqual(1, Integer(Length(mUnit.InactiveUses)));
  Assert.AreEqual('Hidden', mUnit.InactiveUses[0]);
  Assert.AreEqual(0, mUnit.ParseErrorLine);
end;

procedure TIndexGapBuilderTests.EnsureUnitNotesTheGap;
var
  mBuilder: TIndexBuilder;
  mGap: TIndexGap;
begin
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, nil, ResolveGapUnit);
  try
    mBuilder.GapProbe := HostProbe;
    Assert.IsFalse(mBuilder.EnsureUnit('Compiled'));
    Assert.IsTrue(mBuilder.EnsureUnit('Present'));
  finally
    mBuilder.Free;
  end;
  Assert.AreEqual<TIndexGapReason>(TIndexGapReason.CompiledOnly, GapOf('Compiled').Reason);
  Assert.IsFalse(FGaps.TryGet('Present', mGap));
end;

procedure TIndexGapBuilderTests.ServiceMarksTheBuild;
var
  mService: TIndexService;
  mRequest: TIndexRequest;
  mBuildingSeen: Boolean;
  mGaps: IIndexGaps;
begin
  mBuildingSeen := False;
  mService := TIndexService.Create(FIndex, FFileSystem);
  try
    Assert.IsTrue(Supports(mService.Index, IIndexGaps, mGaps));
    mRequest := Default(TIndexRequest);
    mRequest.Files := ['C:\G\P.dpr', 'C:\G\Main.pas'];
    mRequest.GapProbe := HostProbe;
    mRequest.ResolveUnit :=
      function(const AUnitName: string): string
      begin
        mBuildingSeen := mBuildingSeen or mGaps.Building;
        Result := ResolveGapUnit(AUnitName);
      end;
    mService.Start(mRequest);
    mService.WaitFor;
  finally
    mService.Free;
  end;
  Assert.IsTrue(mBuildingSeen, 'während des Aufbaus');
  Assert.IsFalse(mGaps.Building, 'nach dem Aufbau');
  Assert.AreEqual<TIndexGapReason>(TIndexGapReason.CompiledOnly, GapOf('Compiled').Reason);
end;

end.
