unit Atlas.IDE.Build.ProjectChanges.Hosting.Dialog.Tests;

// Dialog „Projektänderungen“ (#561): entsteht mit kleinster Eingabe und bekommt Fenster für sich und alle
// Steuerelemente (TAtlasDialogSmoke), zeigt je Änderung eine Zeile, nimmt die gewählte Zeile über „Rückgängig“ zurück
// und zeigt den Ausgang (zurückgenommen, teilweise, nicht gefunden).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasProjectChangesDialogTests = class
  public
    [Test]
    procedure BuildsWithWindowAndShowsAllRows;
    [Test]
    procedure EmptySetBuildsToo;
    [Test]
    procedure UndoIsOnlyOfferedForUndoableRows;
    [Test]
    procedure UndoneRowStaysDoneAndIsNotUndoneTwice;
    [Test]
    procedure PartialAndUnavailableKeepTheRowOpen;
    [Test]
    procedure RowWithoutKnownSiteIsNotUndoable;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.ProjectChanges.Contract,
  Atlas.IDE.Build.ProjectChanges.Providers.View,
  Atlas.IDE.Build.ProjectChanges.Hosting.Dialog,
  Atlas.Tests.DialogSmoke;

/// <summary>Die geprüfte Rechnung über ihren Vertrag, wie die Shell sie nutzt.</summary>
function Logic: IAtlasProjectChangesLogic;
begin
  Result := TAtlasProjectChangesReader.Create;
end;

const
  cAnswer =
    '{"changes":[' +
    '{"kind":"entryRemoved","option":"DCC_Define","item":"TRACE","oldValue":"","newValue":"","scope":"Release",' +
    '"text":"Bedingtes Symbol `TRACE` entfernt (Release)","list":true,"undo":true,' +
    '"columns":[{"config":"Release","platform":"Win32","site":{"base":false,"config":"Release","platform":""}}]},' +
    '{"kind":"unitAdded","option":"","item":"Foo.pas","oldValue":"","newValue":"","scope":"",' +
    '"text":"Unit `Foo.pas` ins Projekt aufgenommen","list":false,"undo":false,"columns":[]},' +
    '{"kind":"valueSet","option":"DCC_Optimize","item":"","oldValue":"","newValue":"true","scope":"Debug",' +
    '"text":"DCC_Optimize gesetzt auf `true` (Debug)","list":false,"undo":true,' +
    '"columns":[{"config":"Debug","platform":"Win32"}]}],' +
    '"hidden":2,"hiddenText":"2 Änderungen ohne Wirkung ausgeblendet"}';

function Sample: TAtlasProjectChangeSet;
begin
  Assert.IsTrue(Logic.Read(cAnswer, Result), 'Antwort lesbar');
end;

{ TAtlasProjectChangesDialogTests }

procedure TAtlasProjectChangesDialogTests.BuildsWithWindowAndShowsAllRows;
var
  mDialog: TAtlasProjectChangesDialog;
begin
  mDialog := TAtlasProjectChangesDialog.CreateDialog(nil, 'App.dproj', TAtlasProjectBaselineSource.Commit, Sample,
    False);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual(3, Integer(Length(mDialog.ChangeSet.Changes)));
    Assert.AreEqual('', mDialog.StateOf(0));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasProjectChangesDialogTests.EmptySetBuildsToo;
var
  mDialog: TAtlasProjectChangesDialog;
begin
  mDialog := TAtlasProjectChangesDialog.CreateDialog(nil, 'App.dproj', TAtlasProjectBaselineSource.Opened,
    Default(TAtlasProjectChangeSet), True);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.IsFalse(mDialog.CanUndoSelected);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasProjectChangesDialogTests.UndoIsOnlyOfferedForUndoableRows;
var
  mDialog: TAtlasProjectChangesDialog;
begin
  mDialog := TAtlasProjectChangesDialog.CreateDialog(nil, 'App.dproj', TAtlasProjectBaselineSource.Commit, Sample,
    False);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.OnUndo :=
      function(const AChange: TAtlasProjectChange): TAtlasProjectUndoOutcome
      begin
        Result := TAtlasProjectUndoOutcome.Done;
      end;
    mDialog.SelectRow(0);
    Assert.IsTrue(mDialog.CanUndoSelected);
    // Eine Unit lässt sich nicht über die Projektoptionen zurücknehmen.
    mDialog.SelectRow(1);
    Assert.IsFalse(mDialog.CanUndoSelected);
    Assert.AreEqual('nicht zurücknehmbar', mDialog.StateOf(1));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasProjectChangesDialogTests.UndoneRowStaysDoneAndIsNotUndoneTwice;
var
  mDialog: TAtlasProjectChangesDialog;
  mCalls: Integer;
begin
  mCalls := 0;
  mDialog := TAtlasProjectChangesDialog.CreateDialog(nil, 'App.dproj', TAtlasProjectBaselineSource.Commit, Sample,
    False);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.OnUndo :=
      function(const AChange: TAtlasProjectChange): TAtlasProjectUndoOutcome
      begin
        Inc(mCalls);
        Result := TAtlasProjectUndoOutcome.Done;
      end;
    mDialog.SelectRow(0);
    mDialog.UndoSelected;
    mDialog.UndoSelected;
    Assert.AreEqual(1, mCalls);
    Assert.AreEqual('zurückgenommen', mDialog.StateOf(0));
    Assert.IsFalse(mDialog.CanUndoSelected);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasProjectChangesDialogTests.PartialAndUnavailableKeepTheRowOpen;
var
  mDialog: TAtlasProjectChangesDialog;
  mOutcome: TAtlasProjectUndoOutcome;
begin
  mOutcome := TAtlasProjectUndoOutcome.Partial;
  mDialog := TAtlasProjectChangesDialog.CreateDialog(nil, 'App.dproj', TAtlasProjectBaselineSource.Commit, Sample,
    False);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.OnUndo :=
      function(const AChange: TAtlasProjectChange): TAtlasProjectUndoOutcome
      begin
        Result := mOutcome;
      end;
    mDialog.SelectRow(0);
    mDialog.UndoSelected;
    Assert.AreEqual('', mDialog.StateOf(0));
    mOutcome := TAtlasProjectUndoOutcome.Unavailable;
    mDialog.UndoSelected;
    Assert.AreEqual('', mDialog.StateOf(0));
    Assert.IsTrue(mDialog.CanUndoSelected);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasProjectChangesDialogTests.RowWithoutKnownSiteIsNotUndoable;
var
  mDialog: TAtlasProjectChangesDialog;
begin
  mDialog := TAtlasProjectChangesDialog.CreateDialog(nil, 'App.dproj', TAtlasProjectBaselineSource.Commit, Sample,
    False);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.OnUndo :=
      function(const AChange: TAtlasProjectChange): TAtlasProjectUndoOutcome
      begin
        Result := TAtlasProjectUndoOutcome.Done;
      end;
    // Zeile 2 sagt „zurücknehmbar“, kennt aber die Ebene ihrer Spalte nicht.
    mDialog.SelectRow(2);
    Assert.IsFalse(mDialog.CanUndoSelected);
    Assert.AreEqual('nicht zurücknehmbar', mDialog.StateOf(2));
  finally
    mDialog.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasProjectChangesDialogTests);

end.
