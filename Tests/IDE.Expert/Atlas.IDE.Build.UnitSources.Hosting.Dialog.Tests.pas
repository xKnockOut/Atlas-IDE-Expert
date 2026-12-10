unit Atlas.IDE.Build.UnitSources.Hosting.Dialog.Tests;

// Dialog „Suchpfad-Doktor“ (#2624): entsteht mit kleinster Eingabe und bekommt Fenster für sich und alle
// Steuerelemente (TAtlasDialogSmoke), zeigt je Fundort eine Zeile mit Rolle, bietet die Aktionen nur für passende
// Zeilen an (Suchpfad, vorhandene .dcu), fragt vor dem Entfernen und Löschen und zeigt den Ausgang.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasUnitSourcesDialogTests = class
  public
    [Test]
    procedure BuildsWithWindowAndShowsAllRows;
    [Test]
    procedure EmptyReportBuildsToo;
    [Test]
    procedure RoleTextNamesWinnerAlsoAndMissing;
    [Test]
    procedure PathActionsOnlyForSearchPathRows;
    [Test]
    procedure DeleteOnlyForRowsWithCompiledFile;
    [Test]
    procedure RemoveAsksAndDoesNothingOnNo;
    [Test]
    procedure RemoveAndMoveCallTheHookWithTheFolder;
    [Test]
    procedure DeleteAsksAndCallsTheHook;
    [Test]
    procedure OpenFolderCallsTheHook;
    [Test]
    procedure SetReportReplacesTheRows;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.UnitSources.Contract,
  Atlas.IDE.Build.UnitSources.View,
  Atlas.IDE.Build.UnitSources.Hosting.Dialog,
  Atlas.Tests.DialogSmoke;

const
  cReport =
    '{"format":1,"project":"C:\\P\\App.dproj","config":"Debug","platform":"Win32","examined":5,"issueCount":1,' +
    '"uncertain":false,"openFolders":[],"units":[{"unit":"DUnitX.TestFramework","issues":["multiple"],"hits":[' +
    '{"origin":"searchPath","folder":"C:\\Libs\\DUnitX\\Source","unit":"DUnitX.TestFramework","source":{"file":' +
    '"C:\\Libs\\DUnitX\\Source\\DUnitX.TestFramework.pas","stamp":"2026-10-02T09:12:30Z","size":2048},' +
    '"compiled":null},' +
    '{"origin":"library","folder":"C:\\BDS\\source","unit":"DUnitX.TestFramework","source":null,"compiled":{"file":' +
    '"C:\\BDS\\source\\DUnitX.TestFramework.dcu","stamp":"2024-06-11T08:00:00Z","size":512}}]},' +
    '{"unit":"Fehlt","issues":[],"hits":[]}]}';

type
  /// <summary>Was die Haken des Dialogs gesehen haben.</summary>
  TCalls = class
  public
    Opened: string;
    PathFolder: string;
    PathAction: TAtlasSearchPathAction;
    PathCalls: Integer;
    DeletedFile: string;
    Questions: Integer;
    Answer: Boolean;
  end;

function Sample: TAtlasUnitSourcesReport;
begin
  Assert.IsTrue(TAtlasUnitSourcesReader.FromText(cReport, Result), 'Bericht lesbar');
end;

function HooksOf(ACalls: TCalls): TAtlasUnitSourcesDialogHooks;
begin
  Result := Default(TAtlasUnitSourcesDialogHooks);
  Result.OpenFolder :=
    procedure(const AFolder: string)
    begin
      ACalls.Opened := AFolder;
    end;
  Result.ChangePath :=
    function(const AProject, AFolder: string; AAction: TAtlasSearchPathAction): TAtlasSearchPathOutcome
    begin
      Inc(ACalls.PathCalls);
      ACalls.PathFolder := AFolder;
      ACalls.PathAction := AAction;
      Result := TAtlasSearchPathOutcome.Done;
    end;
  Result.DeleteFile :=
    function(const AFileName: string): Boolean
    begin
      ACalls.DeletedFile := AFileName;
      Result := True;
    end;
  Result.Confirm :=
    function(AQuestion: string): Boolean
    begin
      Inc(ACalls.Questions);
      Result := ACalls.Answer;
    end;
end;

function NewDialog(ACalls: TCalls): TAtlasUnitSourcesDialog;
begin
  Result := TAtlasUnitSourcesDialog.CreateDialog(nil, 'C:\P\App.dproj', Sample, HooksOf(ACalls));
  TAtlasDialogSmoke.Realize(Result);
end;

{ TAtlasUnitSourcesDialogTests }

procedure TAtlasUnitSourcesDialogTests.BuildsWithWindowAndShowsAllRows;
var
  mCalls: TCalls;
  mDialog: TAtlasUnitSourcesDialog;
begin
  mCalls := TCalls.Create;
  try
    mDialog := TAtlasUnitSourcesDialog.CreateDialog(nil, 'C:\P\App.dproj', Sample, HooksOf(mCalls));
    try
      Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
      Assert.AreEqual(3, Integer(Length(mDialog.Rows)), 'zwei Funde und eine Unit ohne Fund');
    finally
      mDialog.Free;
    end;
  finally
    mCalls.Free;
  end;
end;

procedure TAtlasUnitSourcesDialogTests.EmptyReportBuildsToo;
var
  mDialog: TAtlasUnitSourcesDialog;
begin
  mDialog := TAtlasUnitSourcesDialog.CreateDialog(nil, 'C:\P\App.dproj', Default(TAtlasUnitSourcesReport),
    Default(TAtlasUnitSourcesDialogHooks));
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.IsFalse(mDialog.CanChangeSelected);
    Assert.IsFalse(mDialog.CanDeleteSelected);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasUnitSourcesDialogTests.RoleTextNamesWinnerAlsoAndMissing;
var
  mCalls: TCalls;
  mDialog: TAtlasUnitSourcesDialog;
begin
  mCalls := TCalls.Create;
  try
    mDialog := NewDialog(mCalls);
    try
      Assert.AreEqual('gewinnt', mDialog.RoleText(0));
      Assert.AreEqual('außerdem', mDialog.RoleText(1));
      Assert.AreEqual('nicht gefunden', mDialog.RoleText(2));
      Assert.AreEqual('', mDialog.RoleText(3));
    finally
      mDialog.Free;
    end;
  finally
    mCalls.Free;
  end;
end;

procedure TAtlasUnitSourcesDialogTests.PathActionsOnlyForSearchPathRows;
var
  mCalls: TCalls;
  mDialog: TAtlasUnitSourcesDialog;
begin
  mCalls := TCalls.Create;
  try
    mDialog := NewDialog(mCalls);
    try
      mDialog.SelectRow(0);
      Assert.IsTrue(mDialog.CanChangeSelected, 'Fund über den Suchpfad');
      mDialog.SelectRow(1);
      Assert.IsFalse(mDialog.CanChangeSelected, 'Fund im Bibliothekspfad');
      mDialog.SelectRow(2);
      Assert.IsFalse(mDialog.CanChangeSelected, 'Unit ohne Fund');
    finally
      mDialog.Free;
    end;
  finally
    mCalls.Free;
  end;
end;

procedure TAtlasUnitSourcesDialogTests.DeleteOnlyForRowsWithCompiledFile;
var
  mCalls: TCalls;
  mDialog: TAtlasUnitSourcesDialog;
begin
  mCalls := TCalls.Create;
  try
    mDialog := NewDialog(mCalls);
    try
      mDialog.SelectRow(0);
      Assert.IsFalse(mDialog.CanDeleteSelected, 'keine .dcu an diesem Fundort');
      mDialog.SelectRow(1);
      Assert.IsTrue(mDialog.CanDeleteSelected);
    finally
      mDialog.Free;
    end;
  finally
    mCalls.Free;
  end;
end;

procedure TAtlasUnitSourcesDialogTests.RemoveAsksAndDoesNothingOnNo;
var
  mCalls: TCalls;
  mDialog: TAtlasUnitSourcesDialog;
begin
  mCalls := TCalls.Create;
  try
    mCalls.Answer := False;
    mDialog := NewDialog(mCalls);
    try
      mDialog.SelectRow(0);
      mDialog.ChangeSelected(TAtlasSearchPathAction.Remove);
      Assert.AreEqual(1, mCalls.Questions);
      Assert.AreEqual(0, mCalls.PathCalls, 'bei Nein bleibt der Suchpfad');
    finally
      mDialog.Free;
    end;
  finally
    mCalls.Free;
  end;
end;

procedure TAtlasUnitSourcesDialogTests.RemoveAndMoveCallTheHookWithTheFolder;
var
  mCalls: TCalls;
  mDialog: TAtlasUnitSourcesDialog;
begin
  mCalls := TCalls.Create;
  try
    mCalls.Answer := True;
    mDialog := NewDialog(mCalls);
    try
      mDialog.SelectRow(0);
      mDialog.ChangeSelected(TAtlasSearchPathAction.Remove);
      Assert.AreEqual('C:\Libs\DUnitX\Source', mCalls.PathFolder);
      Assert.IsTrue(mCalls.PathAction = TAtlasSearchPathAction.Remove);
      mDialog.ChangeSelected(TAtlasSearchPathAction.MoveLast);
      Assert.IsTrue(mCalls.PathAction = TAtlasSearchPathAction.MoveLast);
      Assert.AreEqual(1, mCalls.Questions, 'Verschieben fragt nicht');
      Assert.AreEqual(2, mCalls.PathCalls);
    finally
      mDialog.Free;
    end;
  finally
    mCalls.Free;
  end;
end;

procedure TAtlasUnitSourcesDialogTests.DeleteAsksAndCallsTheHook;
var
  mCalls: TCalls;
  mDialog: TAtlasUnitSourcesDialog;
begin
  mCalls := TCalls.Create;
  try
    mCalls.Answer := False;
    mDialog := NewDialog(mCalls);
    try
      mDialog.SelectRow(1);
      mDialog.DeleteSelected;
      Assert.AreEqual('', mCalls.DeletedFile, 'bei Nein bleibt die Datei');
      mCalls.Answer := True;
      mDialog.DeleteSelected;
      Assert.AreEqual('C:\BDS\source\DUnitX.TestFramework.dcu', mCalls.DeletedFile);
      Assert.AreEqual(2, mCalls.Questions);
    finally
      mDialog.Free;
    end;
  finally
    mCalls.Free;
  end;
end;

procedure TAtlasUnitSourcesDialogTests.OpenFolderCallsTheHook;
var
  mCalls: TCalls;
  mDialog: TAtlasUnitSourcesDialog;
begin
  mCalls := TCalls.Create;
  try
    mDialog := NewDialog(mCalls);
    try
      mDialog.SelectRow(1);
      mDialog.OpenSelected;
      Assert.AreEqual('C:\BDS\source', mCalls.Opened);
    finally
      mDialog.Free;
    end;
  finally
    mCalls.Free;
  end;
end;

procedure TAtlasUnitSourcesDialogTests.SetReportReplacesTheRows;
var
  mCalls: TCalls;
  mDialog: TAtlasUnitSourcesDialog;
begin
  mCalls := TCalls.Create;
  try
    mDialog := NewDialog(mCalls);
    try
      mDialog.SetReport(Default(TAtlasUnitSourcesReport));
      Assert.AreEqual(0, Integer(Length(mDialog.Rows)));
      Assert.IsFalse(mDialog.CanChangeSelected);
    finally
      mDialog.Free;
    end;
  finally
    mCalls.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasUnitSourcesDialogTests);

end.
