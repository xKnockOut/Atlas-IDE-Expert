unit Atlas.IDE.Build.ProjectOptions.Hosting.Actions.Tests;

// Projektoptionen bearbeiten (#3875), Kern: Aktionen einer Zelle und ihre Schreibschritte. Tabelle mit den Spalten
// Basis, Debug · Win32, Debug · Win64, Release · Win32, Release · Win64; Schreibvertrag als Wörterbuch-Double.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.ProjectOptions.Contract,
  Atlas.IDE.Build.ProjectOptions.Hosting.Edit,
  Atlas.IDE.Build.ProjectOptions.Hosting.Actions,
  Atlas.Tests.ProjectOptionsStoreDouble;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasProjectOptionActionsTests = class
  strict private
    FDouble: TAtlasProjectOptionsStoreDouble;
    FSession: TAtlasProjectOptionsSession;
    class function Column(const AProject, AConfig, APlatform: string; AIsBase: Boolean): TAtlasProjectOptionColumn;
      static;
    class function Cell(const AValue: string): TAtlasProjectOptionCell; static;
    class function Has(const AActions: TArray<TAtlasProjectOptionAction>;
      AAction: TAtlasProjectOptionAction): Boolean; static;
    function OneProjectView: TAtlasProjectOptionsView;
    function TwoProjectView(const AOtherConfig: string): TAtlasProjectOptionsView;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure EditSetsValueOnColumnSite;
    [Test]
    procedure EmptyInputSetsEmptyOwnValue;
    [Test]
    procedure ResetToInheritedRemovesOnlyThisLevel;
    [Test]
    procedure CopyToAllWritesEveryConfigPlatformPair;
    [Test]
    procedure MoveToBaseWritesBaseAndRemovesHere;
    [Test]
    procedure MoveToBaseNotOfferedInBaseColumn;
    [Test]
    procedure MoveToBaseNotOfferedForInheritedValue;
    [Test]
    procedure CopyToAllFromInheritedWritesSourceToo;
    [Test]
    procedure ResetNotOfferedWithoutOwnValue;
    [Test]
    procedure TakeFromOtherWritesOwnProjectFromCounterpart;
    [Test]
    procedure TakeFromOtherWithoutCounterpartIsDisabled;
    [Test]
    procedure TakeFromOtherOnlyWithTwoProjects;
    [Test]
    procedure MissingSiteOffersAndWritesNothing;
  end;

implementation

uses
  System.SysUtils;

const
  cProject = 'C:\P\App.dproj';
  cOther = 'C:\P\Lib.dproj';
  cOption = 'DCC_DcuOutput';
  cBase = 0;
  cDebug32 = 1;
  cRelease32 = 3;

procedure TAtlasProjectOptionActionsTests.Setup;
var
  mProject, mConfig, mPlatform: string;
begin
  FDouble := TAtlasProjectOptionsStoreDouble.Create;
  for mProject in TArray<string>.Create(cProject, cOther) do
  begin
    FDouble.AddSite(TAtlasProjectOptionsStoreDouble.BaseSite(mProject));
    for mConfig in TArray<string>.Create('Debug', 'Release') do
    begin
      FDouble.AddSite(TAtlasProjectOptionsStoreDouble.Site(mProject, mConfig, ''));
      for mPlatform in TArray<string>.Create('Win32', 'Win64') do
      begin
        FDouble.AddSite(TAtlasProjectOptionsStoreDouble.Site(mProject, mConfig, mPlatform));
      end;
    end;
  end;
  FDouble.Put(TAtlasProjectOptionsStoreDouble.BaseSite(cProject), cOption, 'out');
  FDouble.Put(TAtlasProjectOptionsStoreDouble.Site(cProject, 'Debug', 'Win32'), cOption, 'out\D');
  FDouble.Put(TAtlasProjectOptionsStoreDouble.Site(cOther, 'Release', 'Win32'), cOption, 'lib\out');
  FSession := TAtlasProjectOptionsSession.Create(FDouble.Store);
end;

procedure TAtlasProjectOptionActionsTests.TearDown;
begin
  FreeAndNil(FSession);
  FreeAndNil(FDouble);
end;

class function TAtlasProjectOptionActionsTests.Column(const AProject, AConfig, APlatform: string;
  AIsBase: Boolean): TAtlasProjectOptionColumn;
begin
  Result := Default(TAtlasProjectOptionColumn);
  Result.Project := AProject;
  Result.IsBase := AIsBase;
  if not AIsBase then
  begin
    Result.Config := AConfig;
    Result.Platform := APlatform;
  end;
  Result.Caption := AConfig + ' · ' + APlatform;
end;

class function TAtlasProjectOptionActionsTests.Cell(const AValue: string): TAtlasProjectOptionCell;
begin
  Result := Default(TAtlasProjectOptionCell);
  Result.Present := True;
  Result.Value := AValue;
  Result.Origin := 'Projekt';
end;

class function TAtlasProjectOptionActionsTests.Has(const AActions: TArray<TAtlasProjectOptionAction>;
  AAction: TAtlasProjectOptionAction): Boolean;
var
  mAction: TAtlasProjectOptionAction;
begin
  Result := False;
  for mAction in AActions do
  begin
    if mAction = AAction then
    begin
      Result := True;
    end;
  end;
end;

function TAtlasProjectOptionActionsTests.OneProjectView: TAtlasProjectOptionsView;
var
  mRow: TAtlasProjectOptionRow;
begin
  Result := Default(TAtlasProjectOptionsView);
  Result.Columns := [Column(cProject, '', '', True), Column(cProject, 'Debug', 'Win32', False),
    Column(cProject, 'Debug', 'Win64', False), Column(cProject, 'Release', 'Win32', False),
    Column(cProject, 'Release', 'Win64', False)];
  mRow := Default(TAtlasProjectOptionRow);
  mRow.Name := cOption;
  mRow.Group := TAtlasProjectOptionGroup.Output;
  mRow.Cells := [Cell('out'), Cell('out\D'), Cell('out'), Cell('out'), Cell('out')];
  Result.Rows := [mRow];
end;

/// <summary>Zwei Projekte: App Release · Win32 und Lib AOtherConfig · Win32.</summary>
function TAtlasProjectOptionActionsTests.TwoProjectView(const AOtherConfig: string): TAtlasProjectOptionsView;
var
  mRow: TAtlasProjectOptionRow;
begin
  Result := Default(TAtlasProjectOptionsView);
  Result.Columns := [Column(cProject, 'Release', 'Win32', False), Column(cOther, AOtherConfig, 'Win32', False)];
  mRow := Default(TAtlasProjectOptionRow);
  mRow.Name := cOption;
  mRow.Group := TAtlasProjectOptionGroup.Output;
  mRow.Cells := [Cell('out'), Cell('lib\out')];
  Result.Rows := [mRow];
end;

procedure TAtlasProjectOptionActionsTests.EditSetsValueOnColumnSite;
var
  mValue: string;
begin
  Assert.IsTrue(TAtlasProjectOptionActions.Apply(FSession, OneProjectView, 0, cRelease32,
    TAtlasProjectOptionAction.Edit, 'bin\R32'));
  Assert.AreEqual('write|Release|Win32|' + cOption + '|bin\R32', FDouble.CallsText);
  Assert.IsTrue(FDouble.OwnValue(TAtlasProjectOptionsStoreDouble.Site(cProject, 'Release', 'Win32'), cOption,
    mValue));
  Assert.AreEqual('bin\R32', mValue);
end;

procedure TAtlasProjectOptionActionsTests.EmptyInputSetsEmptyOwnValue;
var
  mValue: string;
begin
  Assert.IsTrue(TAtlasProjectOptionActions.Apply(FSession, OneProjectView, 0, cRelease32,
    TAtlasProjectOptionAction.Edit, ''));
  Assert.AreEqual('write|Release|Win32|' + cOption + '|', FDouble.CallsText);
  Assert.IsTrue(FDouble.OwnValue(TAtlasProjectOptionsStoreDouble.Site(cProject, 'Release', 'Win32'), cOption,
    mValue));
  Assert.AreEqual('', mValue);
end;

procedure TAtlasProjectOptionActionsTests.ResetToInheritedRemovesOnlyThisLevel;
var
  mValue: string;
begin
  Assert.IsTrue(TAtlasProjectOptionActions.Apply(FSession, OneProjectView, 0, cDebug32,
    TAtlasProjectOptionAction.ResetToInherited, ''));
  Assert.AreEqual('remove|Debug|Win32|' + cOption, FDouble.CallsText);
  Assert.IsFalse(FDouble.OwnValue(TAtlasProjectOptionsStoreDouble.Site(cProject, 'Debug', 'Win32'), cOption,
    mValue));
  Assert.IsTrue(FDouble.OwnValue(TAtlasProjectOptionsStoreDouble.BaseSite(cProject), cOption, mValue));
  Assert.AreEqual('out', mValue);
end;

procedure TAtlasProjectOptionActionsTests.CopyToAllWritesEveryConfigPlatformPair;
var
  mSnapshotBase: string;
begin
  Assert.IsTrue(TAtlasProjectOptionActions.Apply(FSession, OneProjectView, 0, cDebug32,
    TAtlasProjectOptionAction.CopyToAll, ''));
  // Debug · Win32 hat den Wert schon eigen gesetzt und wird nicht noch einmal geschrieben.
  Assert.AreEqual('write|Debug|Win64|' + cOption + '|out\D,'
    + 'write|Release|Win32|' + cOption + '|out\D,write|Release|Win64|' + cOption + '|out\D', FDouble.CallsText);
  Assert.IsTrue(FDouble.OwnValue(TAtlasProjectOptionsStoreDouble.BaseSite(cProject), cOption, mSnapshotBase));
  Assert.AreEqual('out', mSnapshotBase, 'Basis unberührt');
end;

procedure TAtlasProjectOptionActionsTests.MoveToBaseWritesBaseAndRemovesHere;
begin
  Assert.IsTrue(TAtlasProjectOptionActions.Apply(FSession, OneProjectView, 0, cDebug32,
    TAtlasProjectOptionAction.MoveToBase, ''));
  Assert.AreEqual('write|Base||' + cOption + '|out\D,remove|Debug|Win32|' + cOption, FDouble.CallsText);
end;

procedure TAtlasProjectOptionActionsTests.MoveToBaseNotOfferedInBaseColumn;
begin
  Assert.IsFalse(Has(TAtlasProjectOptionActions.Available(OneProjectView, 0, cBase, FSession),
    TAtlasProjectOptionAction.MoveToBase));
  Assert.IsTrue(Has(TAtlasProjectOptionActions.Available(OneProjectView, 0, cDebug32, FSession),
    TAtlasProjectOptionAction.MoveToBase));
  Assert.IsFalse(TAtlasProjectOptionActions.Apply(FSession, OneProjectView, 0, cBase,
    TAtlasProjectOptionAction.MoveToBase, ''));
  Assert.AreEqual('', FDouble.CallsText);
end;

procedure TAtlasProjectOptionActionsTests.MoveToBaseNotOfferedForInheritedValue;
begin
  Assert.IsFalse(Has(TAtlasProjectOptionActions.Available(OneProjectView, 0, cRelease32, FSession),
    TAtlasProjectOptionAction.MoveToBase));
  Assert.IsFalse(TAtlasProjectOptionActions.Apply(FSession, OneProjectView, 0, cRelease32,
    TAtlasProjectOptionAction.MoveToBase, ''));
  Assert.AreEqual('', FDouble.CallsText);
end;

procedure TAtlasProjectOptionActionsTests.CopyToAllFromInheritedWritesSourceToo;
begin
  Assert.IsTrue(TAtlasProjectOptionActions.Apply(FSession, OneProjectView, 0, cRelease32,
    TAtlasProjectOptionAction.CopyToAll, ''));
  Assert.AreEqual('write|Debug|Win32|' + cOption + '|out,write|Debug|Win64|' + cOption + '|out,'
    + 'write|Release|Win32|' + cOption + '|out,write|Release|Win64|' + cOption + '|out', FDouble.CallsText);
end;

procedure TAtlasProjectOptionActionsTests.ResetNotOfferedWithoutOwnValue;
begin
  Assert.IsFalse(Has(TAtlasProjectOptionActions.Available(OneProjectView, 0, cRelease32, FSession),
    TAtlasProjectOptionAction.ResetToInherited));
  Assert.IsTrue(Has(TAtlasProjectOptionActions.Available(OneProjectView, 0, cDebug32, FSession),
    TAtlasProjectOptionAction.ResetToInherited));
  Assert.IsFalse(TAtlasProjectOptionActions.Apply(FSession, OneProjectView, 0, cRelease32,
    TAtlasProjectOptionAction.ResetToInherited, ''));
  Assert.AreEqual('', FDouble.CallsText);
end;

procedure TAtlasProjectOptionActionsTests.TakeFromOtherWritesOwnProjectFromCounterpart;
var
  mValue: string;
begin
  Assert.IsTrue(Has(TAtlasProjectOptionActions.Available(TwoProjectView('Release'), 0, 0, FSession),
    TAtlasProjectOptionAction.TakeFromOther));
  Assert.IsTrue(TAtlasProjectOptionActions.Apply(FSession, TwoProjectView('Release'), 0, 0,
    TAtlasProjectOptionAction.TakeFromOther, ''));
  Assert.AreEqual('write|Release|Win32|' + cOption + '|lib\out', FDouble.CallsText);
  Assert.IsTrue(FDouble.OwnValue(TAtlasProjectOptionsStoreDouble.Site(cProject, 'Release', 'Win32'), cOption,
    mValue));
  Assert.AreEqual('lib\out', mValue);
  Assert.IsTrue(FDouble.OwnValue(TAtlasProjectOptionsStoreDouble.Site(cOther, 'Release', 'Win32'), cOption,
    mValue));
  Assert.AreEqual('lib\out', mValue, 'Quelle unberührt');
end;

procedure TAtlasProjectOptionActionsTests.TakeFromOtherWithoutCounterpartIsDisabled;
begin
  Assert.IsFalse(Has(TAtlasProjectOptionActions.Available(TwoProjectView('Debug'), 0, 0, FSession),
    TAtlasProjectOptionAction.TakeFromOther));
  Assert.IsFalse(TAtlasProjectOptionActions.Apply(FSession, TwoProjectView('Debug'), 0, 0,
    TAtlasProjectOptionAction.TakeFromOther, ''));
  Assert.AreEqual('', FDouble.CallsText);
  Assert.IsFalse(FSession.HasPending, 'Journal bleibt leer');
end;

procedure TAtlasProjectOptionActionsTests.TakeFromOtherOnlyWithTwoProjects;
var
  mColumn: Integer;
begin
  for mColumn := 0 to 4 do
  begin
    Assert.IsFalse(Has(TAtlasProjectOptionActions.Available(OneProjectView, 0, mColumn, FSession),
      TAtlasProjectOptionAction.TakeFromOther));
  end;
end;

procedure TAtlasProjectOptionActionsTests.MissingSiteOffersAndWritesNothing;
var
  mView: TAtlasProjectOptionsView;
begin
  mView := OneProjectView;
  mView.Columns[cRelease32].Platform := 'Linux64';
  Assert.AreEqual(0, Integer(Length(TAtlasProjectOptionActions.Available(mView, 0, cRelease32, FSession))));
  Assert.IsFalse(TAtlasProjectOptionActions.Apply(FSession, mView, 0, cRelease32,
    TAtlasProjectOptionAction.Edit, 'x'));
  Assert.AreEqual('', FDouble.CallsText);
  Assert.IsFalse(FSession.HasPending);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasProjectOptionActionsTests);

end.
