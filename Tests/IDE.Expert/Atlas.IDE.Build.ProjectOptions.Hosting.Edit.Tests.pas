unit Atlas.IDE.Build.ProjectOptions.Hosting.Edit.Tests;

// Projektoptionen bearbeiten (#3875), Kern: Ebene einer Spalte, Schreiben genau auf dieser Ebene, Zurücksetzen,
// Überlagerung der Serverantwort mit den Werten aus der IDE, fehlende Ebene, Verwerfen über das Journal, Speichern.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.ProjectOptions.Contract,
  Atlas.IDE.Build.ProjectOptions.Hosting.Edit,
  Atlas.Tests.ProjectOptionsStoreDouble;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasProjectOptionsEditTests = class
  strict private
    FDouble: TAtlasProjectOptionsStoreDouble;
    FSession: TAtlasProjectOptionsSession;
    function Release32: TAtlasProjectOptionSite;
    function Column(const AConfig, APlatform: string; AIsBase: Boolean): TAtlasProjectOptionColumn;
    function ServerView(const AValue: string): TAtlasProjectOptionsView;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SiteOfColumnTakesConfigAndPlatform;
    [Test]
    procedure SiteOfBaseColumnIsBase;
    [Test]
    procedure SetValueWritesOnExactSite;
    [Test]
    procedure SetInheritedValueCreatesOwnValue;
    [Test]
    procedure ResetRemovesOnlyThisSite;
    [Test]
    procedure OverlayMarksPendingAndShowsEffective;
    [Test]
    procedure OverlayReplacesServerValueAfterReload;
    [Test]
    procedure MissingSiteWritesNothing;
    [Test]
    procedure DiscardRestoresFirstOriginalAndRemovesNewOwnValues;
    [Test]
    procedure DiscardLeavesStoreAsBefore;
    [Test]
    procedure SaveCallsStoreOncePerProjectAndClearsPending;
    [Test]
    procedure FailedWriteLeavesNoJournalEntry;
    [Test]
    procedure FailedDiscardKeepsEntry;
    [Test]
    procedure OverlayWithoutStoreReturnsUnchangedCopy;
    [Test]
    procedure OverlayAppendsMissingRowAsOther;
    [Test]
    procedure OverlayKeepsEmptyOwnValuePresent;
  end;

implementation

uses
  System.SysUtils;

const
  cProject = 'C:\P\App.dproj';
  cOther = 'C:\P\Lib.dproj';
  cOption = 'DCC_DcuOutput';

procedure TAtlasProjectOptionsEditTests.Setup;
begin
  FDouble := TAtlasProjectOptionsStoreDouble.Create;
  FDouble.AddSite(TAtlasProjectOptionsStoreDouble.BaseSite(cProject));
  FDouble.AddSite(TAtlasProjectOptionsStoreDouble.Site(cProject, 'Debug', ''));
  FDouble.AddSite(TAtlasProjectOptionsStoreDouble.Site(cProject, 'Release', ''));
  FDouble.AddSite(TAtlasProjectOptionsStoreDouble.Site(cProject, 'Release', 'Win32'));
  FDouble.AddSite(TAtlasProjectOptionsStoreDouble.BaseSite(cOther));
  FDouble.AddSite(TAtlasProjectOptionsStoreDouble.Site(cOther, 'Release', 'Win32'));
  FDouble.Put(TAtlasProjectOptionsStoreDouble.BaseSite(cProject), cOption, 'out');
  FDouble.Put(TAtlasProjectOptionsStoreDouble.Site(cProject, 'Debug', ''), cOption, 'out\D');
  FSession := TAtlasProjectOptionsSession.Create(FDouble.Store);
end;

procedure TAtlasProjectOptionsEditTests.TearDown;
begin
  FreeAndNil(FSession);
  FreeAndNil(FDouble);
end;

function TAtlasProjectOptionsEditTests.Release32: TAtlasProjectOptionSite;
begin
  Result := TAtlasProjectOptionsStoreDouble.Site(cProject, 'Release', 'Win32');
end;

function TAtlasProjectOptionsEditTests.Column(const AConfig, APlatform: string;
  AIsBase: Boolean): TAtlasProjectOptionColumn;
begin
  Result := Default(TAtlasProjectOptionColumn);
  Result.Project := cProject;
  Result.Config := AConfig;
  Result.Platform := APlatform;
  Result.IsBase := AIsBase;
  Result.Caption := AConfig + ' · ' + APlatform;
end;

/// <summary>Antwort des Servers: Basis und Release/Win32, beide mit AValue in der Zeile cOption.</summary>
function TAtlasProjectOptionsEditTests.ServerView(const AValue: string): TAtlasProjectOptionsView;
var
  mRow: TAtlasProjectOptionRow;
begin
  Result := Default(TAtlasProjectOptionsView);
  Result.Columns := [Column('', '', True), Column('Release', 'Win32', False)];
  mRow := Default(TAtlasProjectOptionRow);
  mRow.Name := cOption;
  mRow.Group := TAtlasProjectOptionGroup.Output;
  SetLength(mRow.Cells, 2);
  mRow.Cells[0].Present := True;
  mRow.Cells[0].Value := AValue;
  mRow.Cells[0].Origin := 'Projekt';
  mRow.Cells[1].Present := True;
  mRow.Cells[1].Value := AValue;
  mRow.Cells[1].Origin := 'Projekt';
  Result.Rows := [mRow];
end;

procedure TAtlasProjectOptionsEditTests.SiteOfColumnTakesConfigAndPlatform;
var
  mSite: TAtlasProjectOptionSite;
begin
  mSite := TAtlasProjectOptionsSession.SiteOf(Column('Release', 'Win32', False));
  Assert.IsFalse(mSite.IsBase);
  Assert.AreEqual('Release', mSite.Config);
  Assert.AreEqual('Win32', mSite.Platform);
  Assert.AreEqual(cProject, mSite.Project);
end;

procedure TAtlasProjectOptionsEditTests.SiteOfBaseColumnIsBase;
var
  mSite: TAtlasProjectOptionSite;
begin
  mSite := TAtlasProjectOptionsSession.SiteOf(Column('Basis', '', True));
  Assert.IsTrue(mSite.IsBase);
  Assert.AreEqual('', mSite.Config);
  Assert.AreEqual('', mSite.Platform);
end;

procedure TAtlasProjectOptionsEditTests.SetValueWritesOnExactSite;
begin
  Assert.IsTrue(FSession.SetValue(Release32, cOption, 'out\R32'));
  Assert.AreEqual('write|Release|Win32|DCC_DcuOutput|out\R32', FDouble.CallsText);
end;

procedure TAtlasProjectOptionsEditTests.SetInheritedValueCreatesOwnValue;
var
  mValue: string;
begin
  Assert.IsFalse(FDouble.OwnValue(Release32, cOption, mValue));
  FSession.SetValue(Release32, cOption, 'out\R32');
  Assert.IsTrue(FDouble.OwnValue(Release32, cOption, mValue));
  Assert.AreEqual('out\R32', mValue);
  Assert.IsTrue(FDouble.OwnValue(TAtlasProjectOptionsStoreDouble.BaseSite(cProject), cOption, mValue));
  Assert.AreEqual('out', mValue);
end;

procedure TAtlasProjectOptionsEditTests.ResetRemovesOnlyThisSite;
var
  mValue: string;
begin
  FDouble.Put(Release32, cOption, 'out\R32');
  Assert.IsTrue(FSession.ResetValue(Release32, cOption));
  Assert.AreEqual('remove|Release|Win32|DCC_DcuOutput', FDouble.CallsText);
  Assert.IsFalse(FDouble.OwnValue(Release32, cOption, mValue));
  Assert.IsTrue(FDouble.OwnValue(TAtlasProjectOptionsStoreDouble.BaseSite(cProject), cOption, mValue));
  Assert.AreEqual('out', mValue);
  Assert.IsTrue(FDouble.OwnValue(TAtlasProjectOptionsStoreDouble.Site(cProject, 'Debug', ''), cOption, mValue));
  Assert.AreEqual('out\D', mValue);
  Assert.IsTrue(FDouble.Effective(Release32, cOption, mValue));
  Assert.AreEqual('out', mValue);
end;

procedure TAtlasProjectOptionsEditTests.OverlayMarksPendingAndShowsEffective;
var
  mView: TAtlasProjectOptionsView;
begin
  FSession.SetValue(Release32, cOption, 'out\R32');
  mView := FSession.Overlay(ServerView('out'));
  Assert.IsFalse(mView.Rows[0].Cells[0].Pending);
  Assert.AreEqual('out', mView.Rows[0].Cells[0].Value);
  Assert.IsTrue(mView.Rows[0].Cells[1].Pending);
  Assert.AreEqual('out\R32', mView.Rows[0].Cells[1].Value);
  Assert.IsTrue(mView.Rows[0].Differs);
end;

procedure TAtlasProjectOptionsEditTests.OverlayReplacesServerValueAfterReload;
var
  mServer, mView: TAtlasProjectOptionsView;
begin
  FSession.SetValue(TAtlasProjectOptionsStoreDouble.BaseSite(cProject), cOption, 'bin');
  // Neu geladen vor dem Speichern: Der Server liest die Platte und liefert noch den alten Wert.
  mServer := ServerView('out');
  mView := FSession.Overlay(mServer);
  Assert.AreEqual('bin', mView.Rows[0].Cells[0].Value);
  Assert.IsTrue(mView.Rows[0].Cells[0].Pending);
  // Release/Win32 erbt in der IDE den neuen Basiswert, ist aber selbst nicht geändert.
  Assert.AreEqual('bin', mView.Rows[0].Cells[1].Value);
  Assert.IsFalse(mView.Rows[0].Cells[1].Pending);
  // Die Antwort des Aufrufers bleibt unverändert.
  Assert.AreEqual('out', mServer.Rows[0].Cells[0].Value);
  Assert.IsFalse(mServer.Rows[0].Cells[0].Pending);
end;

procedure TAtlasProjectOptionsEditTests.MissingSiteWritesNothing;
var
  mMissing: TAtlasProjectOptionSite;
begin
  mMissing := TAtlasProjectOptionsStoreDouble.Site(cProject, 'Release', 'Win64');
  Assert.IsFalse(FSession.SetValue(mMissing, cOption, 'x'));
  Assert.IsFalse(FSession.ResetValue(mMissing, cOption));
  Assert.IsFalse(FSession.SetValue(TAtlasProjectOptionsStoreDouble.Site(cProject, '', ''), cOption, 'x'));
  Assert.AreEqual('', FDouble.CallsText);
  Assert.IsFalse(FSession.HasPending);
end;

procedure TAtlasProjectOptionsEditTests.DiscardRestoresFirstOriginalAndRemovesNewOwnValues;
var
  mBase: TAtlasProjectOptionSite;
  mValue: string;
begin
  mBase := TAtlasProjectOptionsStoreDouble.BaseSite(cProject);
  FSession.SetValue(mBase, cOption, 'a');
  FSession.SetValue(mBase, cOption, 'b');
  FSession.SetValue(Release32, cOption, 'c');
  Assert.IsTrue(FSession.Discard);
  Assert.IsTrue(FDouble.OwnValue(mBase, cOption, mValue));
  Assert.AreEqual('out', mValue);
  Assert.IsFalse(FDouble.OwnValue(Release32, cOption, mValue));
  Assert.IsTrue(FDouble.CallsText.EndsWith('remove|Release|Win32|DCC_DcuOutput,write|Base||DCC_DcuOutput|out'));
  Assert.IsFalse(FSession.HasPending);
end;

procedure TAtlasProjectOptionsEditTests.DiscardLeavesStoreAsBefore;
var
  mBefore: string;
begin
  mBefore := FDouble.Snapshot;
  FSession.SetValue(Release32, cOption, 'x');
  FSession.ResetValue(TAtlasProjectOptionsStoreDouble.Site(cProject, 'Debug', ''), cOption);
  FSession.SetValue(TAtlasProjectOptionsStoreDouble.BaseSite(cOther), 'DCC_Define', 'TEST');
  Assert.AreNotEqual(mBefore, FDouble.Snapshot);
  FSession.Discard;
  Assert.AreEqual(mBefore, FDouble.Snapshot);
end;

procedure TAtlasProjectOptionsEditTests.SaveCallsStoreOncePerProjectAndClearsPending;
var
  mProjects: TArray<string>;
begin
  FSession.SetValue(Release32, cOption, 'x');
  FSession.SetValue(TAtlasProjectOptionsStoreDouble.BaseSite(cProject), cOption, 'y');
  FSession.SetValue(TAtlasProjectOptionsStoreDouble.Site(cOther, 'Release', 'Win32'), cOption, 'z');
  mProjects := FSession.PendingProjects;
  Assert.AreEqual(2, Integer(Length(mProjects)));
  Assert.IsTrue(FSession.HasPending);
  Assert.IsTrue(FSession.Save);
  Assert.AreEqual(2, FDouble.SaveCount);
  Assert.AreEqual(cProject, FDouble.Saved[0]);
  Assert.AreEqual(cOther, FDouble.Saved[1]);
  Assert.IsFalse(FSession.HasPending);
  mProjects := nil;
end;

procedure TAtlasProjectOptionsEditTests.FailedWriteLeavesNoJournalEntry;
begin
  FDouble.Fail := True;
  Assert.IsFalse(FSession.SetValue(Release32, cOption, 'x'));
  Assert.IsFalse(FSession.ResetValue(Release32, cOption));
  Assert.IsFalse(FSession.HasPending);
end;

procedure TAtlasProjectOptionsEditTests.FailedDiscardKeepsEntry;
begin
  FSession.SetValue(Release32, cOption, 'x');
  FDouble.Fail := True;
  Assert.IsFalse(FSession.Discard);
  Assert.IsTrue(FSession.HasPending);
  FDouble.Fail := False;
  Assert.IsTrue(FSession.Discard);
  Assert.IsFalse(FSession.HasPending);
end;

procedure TAtlasProjectOptionsEditTests.OverlayWithoutStoreReturnsUnchangedCopy;
var
  mSession: TAtlasProjectOptionsSession;
  mView: TAtlasProjectOptionsView;
begin
  mSession := TAtlasProjectOptionsSession.Create(Default(TAtlasProjectOptionsStore));
  try
    mView := mSession.Overlay(ServerView('out'));
    Assert.AreEqual(1, Integer(Length(mView.Rows)));
    Assert.AreEqual('out', mView.Rows[0].Cells[1].Value);
    Assert.IsFalse(mView.Rows[0].Cells[1].Pending);
  finally
    mSession.Free;
  end;
end;

procedure TAtlasProjectOptionsEditTests.OverlayAppendsMissingRowAsOther;
var
  mView: TAtlasProjectOptionsView;
begin
  FSession.SetValue(Release32, 'DCC_Define', 'TEST');
  mView := FSession.Overlay(ServerView('out'));
  Assert.AreEqual(2, Integer(Length(mView.Rows)));
  Assert.AreEqual('DCC_Define', mView.Rows[1].Name);
  Assert.IsTrue(mView.Rows[1].Group = TAtlasProjectOptionGroup.Other);
  Assert.AreEqual(2, Integer(Length(mView.Rows[1].Cells)));
  // Basis hat DCC_Define nirgends gesetzt: Zelle nicht vorhanden, Zeile weicht nicht ab.
  Assert.IsFalse(mView.Rows[1].Cells[0].Present);
  Assert.AreEqual('', mView.Rows[1].Cells[0].Value);
  Assert.IsFalse(mView.Rows[1].Differs);
  Assert.IsTrue(mView.Rows[1].Cells[1].Pending);
  Assert.AreEqual('TEST', mView.Rows[1].Cells[1].Value);
end;

procedure TAtlasProjectOptionsEditTests.OverlayKeepsEmptyOwnValuePresent;
var
  mView: TAtlasProjectOptionsView;
begin
  FSession.SetValue(Release32, cOption, '');
  mView := FSession.Overlay(ServerView('out'));
  Assert.IsTrue(mView.Rows[0].Cells[1].Present);
  Assert.AreEqual('', mView.Rows[0].Cells[1].Value);
  Assert.IsTrue(mView.Rows[0].Cells[1].Pending);
  Assert.IsTrue(mView.Rows[0].Differs);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasProjectOptionsEditTests);

end.
