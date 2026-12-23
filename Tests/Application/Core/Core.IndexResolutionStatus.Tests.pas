unit Core.IndexResolutionStatus.Tests;

// Tests der Auflösungsgüte für den Status des Servers (#3958): Zählung im Hintergrund, älterer Stand während einer
// neuen Zählung, keine Zählung während eines Indexaufbaus und Pause zwischen zwei Zählungen. Neu gezählt werden nur
// Units mit geänderten Eingaben, auch nach einem Neustart; der Bericht kommt aus derselben Zählung.

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.JsonRpc.ServerStatus,
  Core.IndexResolutionStatus;

type
  [TestFixture]
  TCoreIndexResolutionStatusTests = class
  private
    FIndex: ISymbolIndex;
    FStatus: TCoreIndexResolutionStatus;
    FTexts: TDictionary<string, string>;
    /// <summary>Ordner des Index-Caches der Tests mit Datei; '' ohne.</summary>
    FFolder: string;
    /// <summary>Unit AName mit der Routine ARoutine (Kopf und Rumpf) in Index und Texte.</summary>
    procedure AddUnit(const AName, ARoutine: string);
    /// <summary>Unit AName mit dem uses-Eintrag AUses, der Deklaration ADeclaration und der Routine ARoutine.
    /// </summary>
    procedure AddUsingUnit(const AName, AUses, ADeclaration, ARoutine: string);
    /// <summary>Gibt der Unit AName im Index den Defines-Schlüssel AKey.</summary>
    procedure SetDefinesKey(const AName, AKey: string);
    /// <summary>Zählt den jetzigen Index zu Ende; liefert die Zahl der neu gezählten Units.</summary>
    function CountNow: Integer;
    /// <summary>Umfang mit einem Index-Cache im Testordner, den dieser Prozess schreiben darf.</summary>
    function CachedScope: TIndexResolutionScope;
    function ReadText(const AFileName: string; out AText: string): Boolean;
    function Filled: TServerStatus;
    function NewStatus(APauseMs: Integer): TCoreIndexResolutionStatus;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Der erste Abruf startet die Zählung und weiß noch nichts; danach stehen die Zahlen im Status.
    /// </summary>
    [Test]
    procedure FirstFillCountsInTheBackground;
    /// <summary>Nach einer Änderung am Index kommt der alte Stand als älter, bis die neue Zählung fertig ist.
    /// </summary>
    [Test]
    procedure NewGenerationShowsOlderStateUntilCounted;
    [Test]
    procedure NoCountWhileTheIndexBuilds;
    /// <summary>Innerhalb der Pause nach einer Zählung startet keine neue; der alte Stand bleibt sichtbar.</summary>
    [Test]
    procedure PauseDelaysTheNextCount;
    [Test]
    procedure WithoutIndexNothingIsKnown;
    /// <summary>Scheitert die Zählung, bleibt der Status ohne Auflösung, ohne Ausnahme; danach wird neu gezählt.
    /// </summary>
    [Test]
    procedure FailedCountLeavesStatusIntact;
    /// <summary>Ein leerer Index ist nicht zu 100 % aufgelöst: keine Zahlen, keine Zählung, keine Pause.</summary>
    [Test]
    procedure EmptyIndexIsNotCounted;
    /// <summary>Eine Änderung im implementation-Teil zählt nur diese Unit neu.</summary>
    [Test]
    procedure ImplementationChangeCountsOneUnit;
    /// <summary>Getippter Text steht ohne Defines-Schlüssel im Index (TIndexBuilder.ApplyText): Er zählt nur seine
    /// Unit neu, auch wenn sie als einzige ihren Schlüssel trug; nach dem Schließen gelten die alten Zahlen.</summary>
    [Test]
    procedure TypedTextCountsOneUnit;
    /// <summary>Ein weiteres Projekt mit anderen Defines zählt nur seine Units; andere Defines einer Unit zählen auch
    /// die Units neu, die sie sehen.</summary>
    [Test]
    procedure OtherDefinesCountOnlyTheirUnits;
    /// <summary>Beim Beenden kommt die Unit, die gerade gezählt wird, nicht in die Datei: Dem Parser können seine
    /// Anbieter schon fehlen. Danach startet keine Zählung mehr.</summary>
    [Test]
    procedure StoppedCountIsNotKept;
    /// <summary>Eine Änderung im interface-Teil zählt auch die Units neu, die ihn sehen.</summary>
    [Test]
    procedure InterfaceChangeCountsUsersToo;
    /// <summary>Nach einem Neustart kommen die Zahlen aus der Datei neben dem Index-Cache.</summary>
    [Test]
    procedure RestartTakesCountsFromTheFile;
    /// <summary>Wer die Sperre des Index-Caches nicht hält, schreibt keine Datei.</summary>
    [Test]
    procedure ReaderWritesNoFile;
    /// <summary>Der Bericht wartet auf die erste Zählung, nennt dann die Units und kennzeichnet einen älteren Stand.
    /// </summary>
    [Test]
    procedure ReportFollowsTheCount;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.IOUtils,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Index.Gaps,
  Atlas.Common.Semantics.ResolutionCoverage.Memory,
  Core.DocBrowser.TreeJob;

const
  cFolder = 'C:\R\';
  /// <summary>Nur eindeutige Verwendungen (Lauf).</summary>
  cSure = 'procedure Lauf;'#10'begin'#10'  Lauf;'#10'end;';
  /// <summary>Variant, V und Machwas; Machwas am Variant ist nicht aufgelöst.</summary>
  cVariant = 'procedure Lauf(V: Variant);'#10'begin'#10'  V.Machwas;'#10'end;';

procedure TCoreIndexResolutionStatusTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
  FTexts := TDictionary<string, string>.Create;
  FStatus := NewStatus(0);
end;

procedure TCoreIndexResolutionStatusTests.TearDown;
begin
  FreeAndNil(FStatus);
  FreeAndNil(FTexts);
  FIndex := nil;
  if (FFolder <> '') and TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
end;

function TCoreIndexResolutionStatusTests.NewStatus(APauseMs: Integer): TCoreIndexResolutionStatus;
begin
  Result := TCoreIndexResolutionStatus.Create(ReadText, APauseMs);
end;

procedure TCoreIndexResolutionStatusTests.AddUnit(const AName, ARoutine: string);
begin
  AddUsingUnit(AName, '', '', ARoutine);
end;

procedure TCoreIndexResolutionStatusTests.AddUsingUnit(const AName, AUses, ADeclaration, ARoutine: string);
var
  mText: string;
begin
  mText := 'unit ' + AName + ';'#10'interface'#10;
  if AUses <> '' then
  begin
    mText := mText + 'uses ' + AUses + ';'#10;
  end;
  mText := mText + ADeclaration + #10'implementation'#10 + ARoutine + #10'end.';
  FTexts.AddOrSetValue(cFolder + AName + '.pas', mText);
  FIndex.AddUnit(TIndexExtractor.ExtractText(mText, cFolder + AName + '.pas', nil));
end;

procedure TCoreIndexResolutionStatusTests.SetDefinesKey(const AName, AKey: string);
var
  mUnit: TUnitIndex;
begin
  Assert.IsTrue(FIndex.FindFile(cFolder + AName + '.pas', mUnit), AName);
  mUnit.DefinesKey := AKey;
  FIndex.AddUnit(mUnit);
end;

function TCoreIndexResolutionStatusTests.ReadText(const AFileName: string; out AText: string): Boolean;
begin
  Result := FTexts.TryGetValue(AFileName, AText);
end;

function TCoreIndexResolutionStatusTests.Filled: TServerStatus;
begin
  Result := Default(TServerStatus);
  FStatus.Fill(FIndex, TIndexResolutionScope.Create(nil), Result);
end;

function TCoreIndexResolutionStatusTests.CountNow: Integer;
begin
  Filled;
  FStatus.WaitIdle;
  Result := FStatus.LastCounted;
end;

function TCoreIndexResolutionStatusTests.CachedScope: TIndexResolutionScope;
begin
  if FFolder = '' then
  begin
    FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-resolution-' + TGUID.NewGuid.ToString);
  end;
  Result := TIndexResolutionScope.Create(nil, TPath.Combine(FFolder, 'index-1.atlasidx'), True);
end;

procedure TCoreIndexResolutionStatusTests.FirstFillCountsInTheBackground;
var
  mStatus: TServerStatus;
begin
  AddUnit('A1', cSure);
  AddUnit('B1', cVariant);
  Assert.IsFalse(Filled.IndexResolutionKnown, 'erste Zählung läuft noch');
  FStatus.WaitIdle;
  mStatus := Filled;
  Assert.IsTrue(mStatus.IndexResolutionKnown);
  Assert.IsFalse(mStatus.IndexResolution.Stale);
  Assert.IsTrue(mStatus.IndexResolution.Usages >= 3, 'Lauf, V, Machwas');
  Assert.IsTrue(mStatus.IndexResolution.Unresolved >= 1, 'Machwas am Variant');
  Assert.AreEqual(mStatus.IndexResolution.Usages, mStatus.IndexResolution.Sure + mStatus.IndexResolution.Uncertain +
    mStatus.IndexResolution.Unresolved);
  Assert.AreEqual(1, FStatus.Counts);
end;

procedure TCoreIndexResolutionStatusTests.NewGenerationShowsOlderStateUntilCounted;
var
  mStatus: TServerStatus;
  mFirst: Integer;
begin
  AddUnit('A1', cSure);
  Filled;
  FStatus.WaitIdle;
  mFirst := Filled.IndexResolution.Usages;
  Assert.IsTrue(mFirst > 0);
  AddUnit('B1', cVariant);
  mStatus := Filled;
  Assert.IsTrue(mStatus.IndexResolutionKnown);
  Assert.IsTrue(mStatus.IndexResolution.Stale);
  Assert.AreEqual(mFirst, mStatus.IndexResolution.Usages, 'alter Stand');
  FStatus.WaitIdle;
  mStatus := Filled;
  Assert.IsFalse(mStatus.IndexResolution.Stale);
  Assert.IsTrue(mStatus.IndexResolution.Usages > mFirst, 'neuer Stand mit B1');
end;

procedure TCoreIndexResolutionStatusTests.NoCountWhileTheIndexBuilds;
var
  mGaps: IIndexGaps;
begin
  AddUnit('A1', cSure);
  Assert.IsTrue(Supports(FIndex, IIndexGaps, mGaps));
  mGaps.BeginBuild;
  try
    Assert.IsFalse(Filled.IndexResolutionKnown);
    FStatus.WaitIdle;
    Assert.AreEqual(0, FStatus.Counts, 'kein Lauf während des Aufbaus');
  finally
    mGaps.EndBuild;
  end;
  Filled;
  FStatus.WaitIdle;
  Assert.IsTrue(Filled.IndexResolutionKnown);
end;

procedure TCoreIndexResolutionStatusTests.PauseDelaysTheNextCount;
const
  cLongPauseMs = 3600000;
var
  mStatus: TServerStatus;
  mFirst: Integer;
begin
  FreeAndNil(FStatus);
  FStatus := NewStatus(cLongPauseMs);
  AddUnit('A1', cSure);
  Filled;
  FStatus.WaitIdle;
  mFirst := Filled.IndexResolution.Usages;
  AddUnit('B1', cVariant);
  mStatus := Filled;
  FStatus.WaitIdle;
  Assert.AreEqual(1, FStatus.Counts, 'keine zweite Zählung in der Pause');
  Assert.IsTrue(mStatus.IndexResolution.Stale);
  Assert.AreEqual(mFirst, Filled.IndexResolution.Usages);
end;

procedure TCoreIndexResolutionStatusTests.WithoutIndexNothingIsKnown;
var
  mStatus: TServerStatus;
begin
  mStatus := Default(TServerStatus);
  FStatus.Fill(nil, TIndexResolutionScope.Create(nil), mStatus);
  Assert.IsFalse(mStatus.IndexResolutionKnown);
  Assert.AreEqual(0, FStatus.Counts);
end;

procedure TCoreIndexResolutionStatusTests.FailedCountLeavesStatusIntact;
var
  mFail: Boolean;
begin
  FreeAndNil(FStatus);
  mFail := True;
  FStatus := TCoreIndexResolutionStatus.Create(
    function(const AFileName: string; out AText: string): Boolean
    begin
      if mFail then
      begin
        raise EInOutError.Create('nicht lesbar');
      end;
      Result := ReadText(AFileName, AText);
    end, 0);
  AddUnit('A1', cSure);
  Filled;
  FStatus.WaitIdle;
  Assert.IsFalse(Filled.IndexResolutionKnown, 'Fehler kommt nicht als Ausnahme');
  mFail := False;
  Filled;
  FStatus.WaitIdle;
  Assert.IsTrue(Filled.IndexResolutionKnown);
end;

procedure TCoreIndexResolutionStatusTests.EmptyIndexIsNotCounted;
begin
  Assert.IsFalse(Filled.IndexResolutionKnown);
  FStatus.WaitIdle;
  Assert.AreEqual(0, FStatus.Counts);
  Assert.IsFalse(Filled.IndexResolutionKnown);
end;

procedure TCoreIndexResolutionStatusTests.ImplementationChangeCountsOneUnit;
begin
  AddUsingUnit('Basis', '', 'procedure Lauf;', cSure);
  AddUsingUnit('Nutzer', 'Basis', '', 'procedure Start;'#10'begin'#10'  Lauf;'#10'end;');
  Assert.AreEqual(2, CountNow);
  AddUsingUnit('Basis', '', 'procedure Lauf;', 'procedure Lauf;'#10'begin'#10'  Lauf; Lauf;'#10'end;');
  Assert.AreEqual(1, CountNow, 'nur Basis');
end;

procedure TCoreIndexResolutionStatusTests.TypedTextCountsOneUnit;
begin
  AddUnit('A1', cSure);
  AddUnit('B1', cSure);
  AddUnit('C1', cVariant);
  SetDefinesKey('A1', 'WIN32');
  SetDefinesKey('B1', 'WIN32');
  SetDefinesKey('C1', 'WIN64');
  Assert.AreEqual(3, CountNow);
  AddUnit('A1', 'procedure Lauf;'#10'begin'#10'  Lauf; Lauf;'#10'end;');
  Assert.AreEqual(1, CountNow, 'nur A1');
  AddUnit('C1', cSure);
  Assert.AreEqual(1, CountNow, 'nur C1, die einzige mit WIN64');
  AddUnit('C1', cVariant);
  SetDefinesKey('C1', 'WIN64');
  Assert.AreEqual(1, CountNow, 'C1 geschlossen');
end;

procedure TCoreIndexResolutionStatusTests.OtherDefinesCountOnlyTheirUnits;
begin
  AddUsingUnit('Basis', '', 'procedure Lauf;', cSure);
  AddUsingUnit('Nutzer', 'Basis', '', 'procedure Start;'#10'begin'#10'  Lauf;'#10'end;');
  AddUnit('Fremd', cVariant);
  Assert.AreEqual(3, CountNow);
  AddUnit('Neu', cSure);
  SetDefinesKey('Neu', 'WIN64');
  Assert.AreEqual(1, CountNow, 'nur Neu');
  SetDefinesKey('Basis', 'WIN64');
  Assert.AreEqual(2, CountNow, 'Basis und Nutzer');
end;

procedure TCoreIndexResolutionStatusTests.StoppedCountIsNotKept;
var
  mStarted: TEvent;
  mStatus: TServerStatus;
  mStore: TResolutionStore;
begin
  AddUnit('A1', cSure);
  mStarted := TEvent.Create(nil, True, False, '');
  mStore := TResolutionStore.Create;
  try
    // Die Zählung fragt die Defines jeder Unit; dort hält der Test sie an, bis das Beenden begonnen hat.
    TSyntaxTreeCache.SetDefinesProvider(
      function(const AUri: string; out ADefines: TArray<string>): Boolean
      begin
        ADefines := nil;
        mStarted.SetEvent;
        TThread.Sleep(300);
        Result := False;
      end);
    mStatus := Default(TServerStatus);
    FStatus.Fill(FIndex, CachedScope, mStatus);
    Assert.AreEqual(Ord(wrSignaled), Ord(mStarted.WaitFor(10000)), 'Zählung läuft');
    FreeAndNil(FStatus);
    mStore.Load(TResolutionStore.FileBeside(CachedScope.CacheFile));
    Assert.AreEqual(0, mStore.Count);
  finally
    FreeAndNil(FStatus);
    TSyntaxTreeCache.SetDefinesProvider(nil);
    mStore.Free;
    mStarted.Free;
  end;
end;

procedure TCoreIndexResolutionStatusTests.InterfaceChangeCountsUsersToo;
var
  mBefore: Integer;
begin
  AddUsingUnit('Basis', '', 'procedure Lauf;', cSure);
  AddUsingUnit('Nutzer', 'Basis', '', 'procedure Start;'#10'begin'#10'  Lauf;'#10'end;');
  AddUnit('Fremd', cVariant);
  Assert.AreEqual(3, CountNow);
  mBefore := Filled.IndexResolution.Unresolved;
  AddUsingUnit('Basis', '', 'procedure Gang;', 'procedure Gang;'#10'begin'#10'end;');
  Assert.AreEqual(2, CountNow, 'Basis und Nutzer, nicht Fremd');
  Assert.AreEqual(mBefore + 1, Filled.IndexResolution.Unresolved, 'Lauf gibt es nicht mehr');
end;

procedure TCoreIndexResolutionStatusTests.RestartTakesCountsFromTheFile;
var
  mStatus: TServerStatus;
  mUsages: Integer;
begin
  AddUnit('A1', cSure);
  AddUnit('B1', cVariant);
  mStatus := Default(TServerStatus);
  FStatus.Fill(FIndex, CachedScope, mStatus);
  FStatus.WaitIdle;
  Assert.AreEqual(2, FStatus.LastCounted);
  FStatus.Fill(FIndex, CachedScope, mStatus);
  mUsages := mStatus.IndexResolution.Usages;
  FreeAndNil(FStatus);
  FStatus := NewStatus(0);
  mStatus := Default(TServerStatus);
  FStatus.Fill(FIndex, CachedScope, mStatus);
  FStatus.WaitIdle;
  Assert.AreEqual(0, FStatus.LastCounted, 'alles aus der Datei');
  FStatus.Fill(FIndex, CachedScope, mStatus);
  Assert.AreEqual(mUsages, mStatus.IndexResolution.Usages);
end;

procedure TCoreIndexResolutionStatusTests.ReaderWritesNoFile;
var
  mScope: TIndexResolutionScope;
  mStatus: TServerStatus;
begin
  AddUnit('A1', cSure);
  mScope := CachedScope;
  mScope.Writes := False;
  mStatus := Default(TServerStatus);
  FStatus.Fill(FIndex, mScope, mStatus);
  FStatus.WaitIdle;
  Assert.AreEqual(1, FStatus.LastCounted);
  Assert.IsFalse(TFile.Exists(TResolutionStore.FileBeside(mScope.CacheFile)));
end;

procedure TCoreIndexResolutionStatusTests.ReportFollowsTheCount;
var
  mReport: TIndexResolutionReport;
  mScope: TIndexResolutionScope;
begin
  mScope := TIndexResolutionScope.Create(nil);
  AddUnit('A1', cSure);
  AddUnit('B1', cVariant);
  mReport := FStatus.Report(FIndex, mScope);
  Assert.IsTrue(mReport.State = TDocTreeState.Pending);
  Assert.IsTrue(mReport.Markdown <> '', 'sagt, dass die Zählung läuft');
  Assert.IsFalse(Pos('`B1`', mReport.Markdown) > 0, mReport.Markdown);
  FStatus.WaitIdle;
  mReport := FStatus.Report(FIndex, mScope);
  Assert.IsTrue(mReport.State = TDocTreeState.Fresh);
  Assert.IsTrue(Pos('`B1`', mReport.Markdown) > 0, mReport.Markdown);
  Assert.IsFalse(Pos('`A1`', mReport.Markdown) > 0, 'A1 löst ganz auf: ' + mReport.Markdown);
  AddUnit('C1', cVariant);
  mReport := FStatus.Report(FIndex, mScope);
  Assert.IsTrue(mReport.State = TDocTreeState.Stale);
  Assert.IsTrue(Pos('`B1`', mReport.Markdown) > 0, mReport.Markdown);
  FStatus.WaitIdle;
  Assert.IsTrue(Pos('`C1`', FStatus.Report(FIndex, mScope).Markdown) > 0);
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreIndexResolutionStatusTests);

end.
