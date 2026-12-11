unit Atlas.IDE.Build.SlowBuild.Hosting.Service.Tests;

// Hinweis auf langsame Builds (#570): Der Hinweis erscheint, sobald Urteil und Quelltextänderungen desselben Builds da
// sind, in beliebiger Reihenfolge; ohne Schnappschüsse sofort; mit Ursachen aus geänderten, neuen und entfernten Units.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Plugin.Build.Contract.Report,
  Atlas.Plugin.Build.SlowBuild,
  Atlas.IDE.Build.SlowBuild.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasSlowBuildNotesTests = class
  private
    FMessages: TList<string>;
    FCauses: Boolean;
    function Services: TAtlasSlowBuildServices;
    function Build(const ARequestedBy: string = ''): TAtlasBuildRecord;
    function Verdict: TAtlasSlowBuildVerdict;
    function Delta(AKnown: Boolean; const AChanges: TArray<TAtlasSlowBuildChange>): TAtlasSlowBuildDelta;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure HintWaitsForTheChangesWhenTheVerdictComesFirst;
    [Test]
    procedure HintWaitsForTheVerdictWhenTheChangesComeFirst;
    [Test]
    procedure WithoutSnapshotsTheHintComesAtOnce;
    [Test]
    procedure ChangesOfAnotherBuildAreNotPaired;
    [Test]
    procedure NoChangeNamesOptionsAndEnvironment;
    [Test]
    procedure UnknownStateIsSaid;
    [Test]
    procedure RebuildByAtlasIsNamed;
    [Test]
    procedure CauseTextCountsChangedAddedAndRemovedUnits;
    [Test]
    procedure LongListsAreShortened;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Build.SlowBuild.Hosting.Service;

function Change(AKind: TAtlasSlowBuildChangeKind; const AName: string): TAtlasSlowBuildChange;
begin
  Result := Default(TAtlasSlowBuildChange);
  Result.Kind := AKind;
  Result.FileName := 'C:\P\' + AName;
end;

procedure TAtlasSlowBuildNotesTests.SetUp;
begin
  FMessages := TList<string>.Create;
  FCauses := True;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasSlowBuildNotesTests.TearDown;
begin
  FreeAndNil(FMessages);
end;

function TAtlasSlowBuildNotesTests.Services: TAtlasSlowBuildServices;
begin
  Result := Default(TAtlasSlowBuildServices);
  Result.Message :=
    procedure(AText: string)
    begin
      FMessages.Add(AText);
    end;
  Result.Decimal :=
    function: Char
    begin
      Result := ',';
    end;
  Result.CausesAvailable :=
    function: Boolean
    begin
      Result := FCauses;
    end;
end;

function TAtlasSlowBuildNotesTests.Build(const ARequestedBy: string): TAtlasBuildRecord;
begin
  Result := Default(TAtlasBuildRecord);
  Result.Project := 'C:\P\App.dproj';
  Result.Time := Now;
  Result.DurationMs := 25000;
  Result.Succeeded := True;
  Result.RequestedBy := ARequestedBy;
end;

function TAtlasSlowBuildNotesTests.Verdict: TAtlasSlowBuildVerdict;
begin
  Result := Default(TAtlasSlowBuildVerdict);
  Result.Slow := True;
  Result.MedianMs := 10000;
  Result.Samples := 20;
  Result.Percent := 250;
end;

function TAtlasSlowBuildNotesTests.Delta(AKnown: Boolean; const AChanges: TArray<TAtlasSlowBuildChange>):
  TAtlasSlowBuildDelta;
begin
  Result := Default(TAtlasSlowBuildDelta);
  Result.Project := 'C:\P\App.dproj';
  Result.Time := Now;
  Result.Known := AKnown;
  Result.Changes := AChanges;
end;

{ Tests }

procedure TAtlasSlowBuildNotesTests.HintWaitsForTheChangesWhenTheVerdictComesFirst;
var
  mNotes: TAtlasSlowBuildNotes;
begin
  mNotes := TAtlasSlowBuildNotes.Create(Services);
  try
    mNotes.Slow(Build, Verdict);
    Assert.AreEqual(0, Integer(FMessages.Count));
    mNotes.Delta(Delta(True, [Change(TAtlasSlowBuildChangeKind.Changed, 'Core.pas')]));
    Assert.AreEqual(1, Integer(FMessages.Count));
    Assert.AreEqual('Atlas: Der Build von App dauerte 25,0 s, der Median der letzten 20 vergleichbaren Builds ' +
      'liegt bei 10,0 s (250 %). Seit dem letzten Build: 1 Unit(s) geändert (Core.pas).', FMessages[0]);
  finally
    mNotes.Free;
  end;
end;

procedure TAtlasSlowBuildNotesTests.HintWaitsForTheVerdictWhenTheChangesComeFirst;
var
  mNotes: TAtlasSlowBuildNotes;
begin
  mNotes := TAtlasSlowBuildNotes.Create(Services);
  try
    mNotes.Delta(Delta(True, [Change(TAtlasSlowBuildChangeKind.Changed, 'Core.pas')]));
    Assert.AreEqual(0, Integer(FMessages.Count));
    mNotes.Slow(Build, Verdict);
    Assert.AreEqual(1, Integer(FMessages.Count));
    Assert.IsTrue(Pos('Core.pas', FMessages[0]) > 0);
  finally
    mNotes.Free;
  end;
end;

procedure TAtlasSlowBuildNotesTests.WithoutSnapshotsTheHintComesAtOnce;
var
  mNotes: TAtlasSlowBuildNotes;
begin
  FCauses := False;
  mNotes := TAtlasSlowBuildNotes.Create(Services);
  try
    mNotes.Slow(Build, Verdict);
    Assert.AreEqual(1, Integer(FMessages.Count));
    Assert.IsFalse(Pos('Seit dem letzten Build', FMessages[0]) > 0);
  finally
    mNotes.Free;
  end;
end;

procedure TAtlasSlowBuildNotesTests.ChangesOfAnotherBuildAreNotPaired;
var
  mNotes: TAtlasSlowBuildNotes;
  mOld: TAtlasSlowBuildDelta;
begin
  mNotes := TAtlasSlowBuildNotes.Create(Services);
  try
    mOld := Delta(True, [Change(TAtlasSlowBuildChangeKind.Changed, 'Alt.pas')]);
    mOld.Time := Now - 1 / 24;
    mNotes.Delta(mOld);
    mNotes.Slow(Build, Verdict);
    Assert.AreEqual(0, Integer(FMessages.Count), 'wartet auf die Änderungen des eigenen Builds');
    mNotes.Delta(Delta(True, [Change(TAtlasSlowBuildChangeKind.Changed, 'Neu.pas')]));
    Assert.AreEqual(1, Integer(FMessages.Count));
    Assert.IsTrue(Pos('Neu.pas', FMessages[0]) > 0);
    Assert.IsFalse(Pos('Alt.pas', FMessages[0]) > 0);
  finally
    mNotes.Free;
  end;
end;

procedure TAtlasSlowBuildNotesTests.NoChangeNamesOptionsAndEnvironment;
begin
  Assert.IsTrue(Pos('Optionen', TAtlasSlowBuildNotes.CauseText(nil, True, '')) > 0);
end;

procedure TAtlasSlowBuildNotesTests.UnknownStateIsSaid;
begin
  Assert.AreEqual('kein früherer Stand gespeichert', TAtlasSlowBuildNotes.CauseText(nil, False, ''));
end;

procedure TAtlasSlowBuildNotesTests.RebuildByAtlasIsNamed;
var
  mNotes: TAtlasSlowBuildNotes;
begin
  mNotes := TAtlasSlowBuildNotes.Create(Services);
  try
    mNotes.Delta(Delta(True, [Change(TAtlasSlowBuildChangeKind.Changed, 'Core.pas')]));
    mNotes.Slow(Build('internal-fix'), Verdict);
    Assert.IsTrue(Pos('Neubau durch Atlas', FMessages[0]) > 0);
  finally
    mNotes.Free;
  end;
end;

procedure TAtlasSlowBuildNotesTests.CauseTextCountsChangedAddedAndRemovedUnits;
var
  mChanges: TArray<TAtlasSlowBuildChange>;
begin
  mChanges := [Change(TAtlasSlowBuildChangeKind.Changed, 'A.pas'), Change(TAtlasSlowBuildChangeKind.Changed, 'B.pas'),
    Change(TAtlasSlowBuildChangeKind.Added, 'C.pas'), Change(TAtlasSlowBuildChangeKind.Removed, 'D.pas')];
  Assert.AreEqual('2 Unit(s) geändert (A.pas, B.pas), 1 neu, 1 entfernt',
    TAtlasSlowBuildNotes.CauseText(mChanges, True, ''));
  mChanges := nil;
end;

procedure TAtlasSlowBuildNotesTests.LongListsAreShortened;
var
  mChanges: TArray<TAtlasSlowBuildChange>;
  mIndex: Integer;
begin
  SetLength(mChanges, 6);
  for mIndex := 0 to 5 do
  begin
    mChanges[mIndex] := Change(TAtlasSlowBuildChangeKind.Changed, 'U' + IntToStr(mIndex) + '.pas');
  end;
  Assert.AreEqual('6 Unit(s) geändert (U0.pas, U1.pas, U2.pas, U3.pas, … und 2 weitere)',
    TAtlasSlowBuildNotes.CauseText(mChanges, True, ''));
  mChanges := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSlowBuildNotesTests);

end.
