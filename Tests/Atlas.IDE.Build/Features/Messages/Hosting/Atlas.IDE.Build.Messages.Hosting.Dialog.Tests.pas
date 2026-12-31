unit Atlas.IDE.Build.Messages.Hosting.Dialog.Tests;

// Dialog „Compilermeldungen“ (#518): entsteht mit kleinster Eingabe und bekommt Fenster für sich und alle
// Steuerelemente (TAtlasDialogSmoke), zeigt je Gruppe einen Kopf, gruppiert nach Unit, Nummer und Schweregrad, filtert
// nach Schweregrad, Suchtext und „Nur Änderungen“, nennt im Hover die Erklärung der Nummer, springt nur zu Meldungen mit
// Stelle und zeigt den Verlauf der Builds je Projekt.

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.Framework.BuildReport.History,
  Atlas.IDE.Build.Messages.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasMessagesDialogTests = class
  private
    FHistory: TAtlasBuildHistory;
    FClock: Integer;
    function Warn(const AFileName: string; ALine: Integer; const ACode, AText: string): TAtlasCompilerMessage;
    function Err(const AFileName: string; ALine: Integer; const ACode, AText: string): TAtlasCompilerMessage;
    /// <summary>Zwei Fehler in einer Datei (Zeile 9 und 11), alle Zeilen in einer Routine.</summary>
    procedure BuildWithFollowUp;
    procedure Build(const AProject, APlatform: string; const AMessages: TArray<TAtlasCompilerMessage>);
    /// <summary>Dienste ohne IDE: nur die Rechenschritte des Kerns.</summary>
    function Services: TAtlasBuildMessagesServices;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure BuildsWithWindowAndShowsHeadersAndMessages;
    [Test]
    procedure GroupingByCodeChangesTheHeaders;
    [Test]
    procedure SeverityFilterHidesHints;
    [Test]
    procedure SearchFiltersByText;
    [Test]
    procedure OnlyChangesShowsNewAndFixed;
    [Test]
    procedure HoverNamesTheExplanation;
    [Test]
    procedure HoverWithoutServiceStillNamesTheMessage;
    [Test]
    procedure JumpNeedsAMessageWithAPlace;
    [Test]
    procedure JumpClosesWithOk;
    [Test]
    procedure HistoryShowsOneRowPerBuild;
    [Test]
    procedure ProjectChoiceShowsTheOtherProject;
    [Test]
    procedure UnknownActiveProjectFallsBackToTheLatest;
    [Test]
    procedure FollowUpsStartWithTheSetting;
    [Test]
    procedure FollowUpsWithoutServiceAreOn;
    [Test]
    procedure DimCheckBoxSwitchesTheMarks;
  end;

implementation

uses
  System.UITypes,
  Atlas.IDE.Build.Framework.BuildReport.Contract,
  Atlas.IDE.Build.Messages.Providers.View,
  Atlas.IDE.Build.Messages.Hosting.Dialog,
  Atlas.Tests.DialogSmoke;

const
  cProject = 'C:\P\App.dproj';
  cOther = 'C:\P\Other.dproj';

{ TAtlasMessagesDialogTests }

procedure TAtlasMessagesDialogTests.Setup;
begin
  FHistory := TAtlasBuildHistory.Create;
  FClock := 0;
end;

procedure TAtlasMessagesDialogTests.TearDown;
begin
  FreeAndNil(FHistory);
end;

function TAtlasMessagesDialogTests.Warn(const AFileName: string; ALine: Integer; const ACode,
  AText: string): TAtlasCompilerMessage;
begin
  Result := Default(TAtlasCompilerMessage);
  Result.Severity := TAtlasCompilerSeverity.Warning;
  Result.FileName := AFileName;
  Result.Line := ALine;
  Result.Column := 1;
  Result.Code := ACode;
  Result.Text := AText;
end;

function TAtlasMessagesDialogTests.Err(const AFileName: string; ALine: Integer; const ACode,
  AText: string): TAtlasCompilerMessage;
begin
  Result := Warn(AFileName, ALine, ACode, AText);
  Result.Severity := TAtlasCompilerSeverity.Error;
end;

procedure TAtlasMessagesDialogTests.BuildWithFollowUp;
begin
  FHistory.RoutineStart :=
    function(const AFileName: string; ALine: Integer): Integer
    begin
      Result := 1;
    end;
  Build(cProject, 'Win32', [Err('C:\P\A.pas', 9, 'E2066', 'Fehlendes ;'),
    Err('C:\P\A.pas', 11, 'E2003', 'Unbekannt')]);
end;

procedure TAtlasMessagesDialogTests.Build(const AProject, APlatform: string;
  const AMessages: TArray<TAtlasCompilerMessage>);
var
  mProject: TAtlasCompileProject;
begin
  mProject := Default(TAtlasCompileProject);
  mProject.FileName := AProject;
  mProject.Platform := APlatform;
  mProject.Configuration := 'Debug';
  mProject.DurationMs := 2500;
  Inc(FClock);
  FHistory.Add(TAtlasBuildRecord.Create(AMessages, mProject, True, 46000.0 + FClock / 1440.0));
end;

function TAtlasMessagesDialogTests.Services: TAtlasBuildMessagesServices;
begin
  Result := Default(TAtlasBuildMessagesServices);
  Result.Logic := TAtlasMessagesView.Create;
end;

procedure TAtlasMessagesDialogTests.BuildsWithWindowAndShowsHeadersAndMessages;
var
  mDialog: TAtlasMessagesDialog;
  mServices: TAtlasBuildMessagesServices;
begin
  Build(cProject, 'Win32', [Warn('C:\P\A.pas', 3, 'W1036', 'Variable x'), Warn('C:\P\B.pas', 4, 'W1035', 'Rückgabe')]);
  mServices := Services;
  mDialog := TAtlasMessagesDialog.CreateDialog(nil, FHistory, mServices, '', TAtlasMessageGrouping.ByUnit);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    // Zwei Köpfe und zwei Meldungen.
    Assert.AreEqual(4, Integer(Length(mDialog.Rows)));
    Assert.AreEqual(2, mDialog.Report.Total);
    Assert.AreEqual(-1, mDialog.JumpRow);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasMessagesDialogTests.GroupingByCodeChangesTheHeaders;
var
  mDialog: TAtlasMessagesDialog;
  mServices: TAtlasBuildMessagesServices;
begin
  Build(cProject, 'Win32', [Warn('C:\P\A.pas', 3, 'W1036', 'Variable x'), Warn('C:\P\B.pas', 4, 'W1036', 'Variable y')]);
  mServices := Services;
  mDialog := TAtlasMessagesDialog.CreateDialog(nil, FHistory, mServices, '', TAtlasMessageGrouping.ByUnit);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.AreEqual(4, Integer(Length(mDialog.Rows)));
    mDialog.SetGrouping(TAtlasMessageGrouping.ByCode);
    Assert.AreEqual(3, Integer(Length(mDialog.Rows)));
    Assert.AreEqual('W1036 (2)', mDialog.Rows[0].Caption);
    Assert.AreEqual(Ord(TAtlasMessageGrouping.ByCode), Ord(mDialog.Grouping));
    mDialog.SetGrouping(TAtlasMessageGrouping.BySeverity);
    Assert.AreEqual(3, Integer(Length(mDialog.Rows)));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasMessagesDialogTests.SeverityFilterHidesHints;
var
  mDialog: TAtlasMessagesDialog;
  mServices: TAtlasBuildMessagesServices;
  mHint: TAtlasCompilerMessage;
begin
  mHint := Warn('C:\P\A.pas', 1, 'H2443', 'Inline');
  mHint.Severity := TAtlasCompilerSeverity.Hint;
  Build(cProject, 'Win32', [mHint, Warn('C:\P\A.pas', 3, 'W1036', 'Variable x')]);
  mServices := Services;
  mDialog := TAtlasMessagesDialog.CreateDialog(nil, FHistory, mServices, '', TAtlasMessageGrouping.ByUnit);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.AreEqual(2, mDialog.Report.Shown);
    mDialog.SetFilter('', True, True, False, False);
    Assert.AreEqual(1, mDialog.Report.Shown);
    Assert.AreEqual(2, mDialog.Report.Total);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasMessagesDialogTests.SearchFiltersByText;
var
  mDialog: TAtlasMessagesDialog;
  mServices: TAtlasBuildMessagesServices;
begin
  Build(cProject, 'Win32', [Warn('C:\P\Alpha.pas', 3, 'W1036', 'Variable x'),
    Warn('C:\P\Beta.pas', 4, 'W1035', 'Rückgabe')]);
  mServices := Services;
  mDialog := TAtlasMessagesDialog.CreateDialog(nil, FHistory, mServices, '', TAtlasMessageGrouping.ByUnit);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.SetFilter('beta', True, True, True, False);
    Assert.AreEqual(1, mDialog.Report.Shown);
    Assert.AreEqual('Beta.pas (1)', mDialog.Rows[0].Caption);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasMessagesDialogTests.OnlyChangesShowsNewAndFixed;
var
  mDialog: TAtlasMessagesDialog;
  mServices: TAtlasBuildMessagesServices;
begin
  Build(cProject, 'Win32', [Warn('C:\P\A.pas', 3, 'W1036', 'Variable x'), Warn('C:\P\B.pas', 4, 'W1035', 'Rückgabe')]);
  Build(cProject, 'Win32', [Warn('C:\P\A.pas', 3, 'W1036', 'Variable x'), Warn('C:\P\C.pas', 2, 'W1000', 'Veraltet')]);
  mServices := Services;
  mDialog := TAtlasMessagesDialog.CreateDialog(nil, FHistory, mServices, '', TAtlasMessageGrouping.ByUnit);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.AreEqual(1, mDialog.Report.AddedCount);
    Assert.AreEqual(1, mDialog.Report.FixedCount);
    mDialog.SetFilter('', True, True, True, True);
    // Kopf und Meldung von C.pas, dazu Kopf und Meldung der behobenen.
    Assert.AreEqual(4, Integer(Length(mDialog.Rows)));
    Assert.AreEqual('neu', mDialog.Rows[1].State);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasMessagesDialogTests.HoverNamesTheExplanation;
var
  mDialog: TAtlasMessagesDialog;
  mServices: TAtlasBuildMessagesServices;
  mHover: string;
begin
  Build(cProject, 'Win32', [Warn('C:\P\A.pas', 3, 'W1036', 'Variable x')]);
  mServices := Services;
  mServices.Explain :=
    function(const ACode: string): string
    begin
      Result := 'Erklärung zu ' + ACode;
    end;
  mDialog := TAtlasMessagesDialog.CreateDialog(nil, FHistory, mServices, '', TAtlasMessageGrouping.ByUnit);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mHover := mDialog.HoverText(1);
    Assert.Contains(mHover, 'W1036 Variable x');
    Assert.Contains(mHover, 'Erklärung zu W1036');
    Assert.AreEqual('', mDialog.HoverText(0), 'ein Kopf hat keinen Hover');
    Assert.AreEqual('', mDialog.HoverText(99));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasMessagesDialogTests.HoverWithoutServiceStillNamesTheMessage;
var
  mDialog: TAtlasMessagesDialog;
  mServices: TAtlasBuildMessagesServices;
begin
  Build(cProject, 'Win32', [Warn('C:\P\A.pas', 3, 'W1036', 'Variable x')]);
  mServices := Services;
  mDialog := TAtlasMessagesDialog.CreateDialog(nil, FHistory, mServices, '', TAtlasMessageGrouping.ByUnit);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.AreEqual('W1036 Variable x', mDialog.HoverText(1));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasMessagesDialogTests.JumpNeedsAMessageWithAPlace;
var
  mDialog: TAtlasMessagesDialog;
  mServices: TAtlasBuildMessagesServices;
begin
  Build(cProject, 'Win32', [Warn('C:\P\A.pas', 3, 'W1036', 'Variable x')]);
  mServices := Services;
  mDialog := TAtlasMessagesDialog.CreateDialog(nil, FHistory, mServices, '', TAtlasMessageGrouping.ByUnit);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    // Zeile 0 ist der Kopf der Gruppe.
    mDialog.SelectRow(0);
    mDialog.JumpSelected;
    Assert.AreEqual(-1, mDialog.JumpRow);
    Assert.AreEqual(0, Integer(mDialog.ModalResult));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasMessagesDialogTests.JumpClosesWithOk;
var
  mDialog: TAtlasMessagesDialog;
  mServices: TAtlasBuildMessagesServices;
begin
  Build(cProject, 'Win32', [Warn('C:\P\A.pas', 3, 'W1036', 'Variable x')]);
  mServices := Services;
  mDialog := TAtlasMessagesDialog.CreateDialog(nil, FHistory, mServices, '', TAtlasMessageGrouping.ByUnit);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.SelectRow(1);
    mDialog.JumpSelected;
    Assert.AreEqual(1, mDialog.JumpRow);
    Assert.AreEqual(Integer(mrOk), Integer(mDialog.ModalResult));
    Assert.AreEqual('C:\P\A.pas', mDialog.Rows[mDialog.JumpRow].FileName);
    Assert.AreEqual(3, mDialog.Rows[mDialog.JumpRow].Line);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasMessagesDialogTests.HistoryShowsOneRowPerBuild;
var
  mDialog: TAtlasMessagesDialog;
  mServices: TAtlasBuildMessagesServices;
  mIndex: Integer;
begin
  for mIndex := 1 to 3 do
  begin
    Build(cProject, 'Win32', [Warn('C:\P\A.pas', 3, 'W1036', 'Variable x')]);
  end;
  mServices := Services;
  mDialog := TAtlasMessagesDialog.CreateDialog(nil, FHistory, mServices, '', TAtlasMessageGrouping.ByUnit);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.AreEqual(3, mDialog.HistoryCount);
    Assert.AreEqual(3, mDialog.ChartBars);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasMessagesDialogTests.ProjectChoiceShowsTheOtherProject;
var
  mDialog: TAtlasMessagesDialog;
  mServices: TAtlasBuildMessagesServices;
begin
  Build(cProject, 'Win32', [Warn('C:\P\A.pas', 3, 'W1036', 'Variable x')]);
  Build(cOther, 'Win64', [Warn('C:\P\X.pas', 1, 'W1000', 'Veraltet'), Warn('C:\P\Y.pas', 2, 'W1000', 'Veraltet')]);
  mServices := Services;
  // Das jüngste Projekt zuerst: Other; mit dem aktiven Projekt App beginnt der Dialog dort.
  mDialog := TAtlasMessagesDialog.CreateDialog(nil, FHistory, mServices, cProject, TAtlasMessageGrouping.ByUnit);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.AreEqual(1, mDialog.Report.Total);
    mDialog.SelectProject(0);
    Assert.AreEqual(2, mDialog.Report.Total);
    Assert.AreEqual(cOther, mDialog.Report.Project);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasMessagesDialogTests.UnknownActiveProjectFallsBackToTheLatest;
var
  mDialog: TAtlasMessagesDialog;
  mServices: TAtlasBuildMessagesServices;
begin
  Build(cProject, 'Win32', [Warn('C:\P\A.pas', 3, 'W1036', 'Variable x')]);
  mServices := Services;
  mDialog := TAtlasMessagesDialog.CreateDialog(nil, FHistory, mServices, 'C:\gibt\es\nicht.dproj',
    TAtlasMessageGrouping.ByUnit);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.AreEqual(cProject, mDialog.Report.Project);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasMessagesDialogTests.FollowUpsStartWithTheSetting;
var
  mDialog: TAtlasMessagesDialog;
  mServices: TAtlasBuildMessagesServices;
begin
  BuildWithFollowUp;
  mServices := Services;
  mServices.DimFollowUps :=
    function: Boolean
    begin
      Result := False;
    end;
  mDialog := TAtlasMessagesDialog.CreateDialog(nil, FHistory, mServices, '', TAtlasMessageGrouping.ByUnit);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.IsFalse(mDialog.FollowUps, 'Einstellung aus');
    Assert.IsFalse(mDialog.Rows[2].FollowUp);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasMessagesDialogTests.FollowUpsWithoutServiceAreOn;
var
  mDialog: TAtlasMessagesDialog;
  mServices: TAtlasBuildMessagesServices;
begin
  BuildWithFollowUp;
  mServices := Services;
  mDialog := TAtlasMessagesDialog.CreateDialog(nil, FHistory, mServices, '', TAtlasMessageGrouping.ByUnit);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.IsTrue(mDialog.FollowUps);
    Assert.IsFalse(mDialog.Rows[1].FollowUp, 'Ursache');
    Assert.IsTrue(mDialog.Rows[2].FollowUp);
    Assert.AreEqual(1, mDialog.Report.FollowUpCount);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasMessagesDialogTests.DimCheckBoxSwitchesTheMarks;
var
  mDialog: TAtlasMessagesDialog;
  mServices: TAtlasBuildMessagesServices;
begin
  BuildWithFollowUp;
  mServices := Services;
  mDialog := TAtlasMessagesDialog.CreateDialog(nil, FHistory, mServices, '', TAtlasMessageGrouping.ByUnit);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.IsTrue(mDialog.Rows[2].FollowUp);
    mDialog.SetFollowUps(False);
    Assert.IsFalse(mDialog.FollowUps);
    Assert.IsFalse(mDialog.Rows[2].FollowUp);
    Assert.AreEqual('', mDialog.Rows[2].State);
    mDialog.SetFollowUps(True);
    Assert.IsTrue(mDialog.Rows[2].FollowUp);
  finally
    mDialog.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMessagesDialogTests);

end.
