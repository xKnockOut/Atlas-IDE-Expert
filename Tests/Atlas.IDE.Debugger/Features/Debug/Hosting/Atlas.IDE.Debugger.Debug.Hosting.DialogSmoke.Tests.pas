unit Atlas.IDE.Debugger.Debug.Hosting.DialogSmoke.Tests;

// Rauchtest der Dialoge von Atlas.IDE.Debugger: Jeder Dialog entsteht mit kleinster Eingabe, bekommt Fenster für
// sich und alle Steuerelemente, durchläuft DoShow wie beim Zeigen und wird freigegeben (TAtlasDialogSmoke).
// Dialoge mit eigenen Tests stehen dort; Tools/Check-DialogTests.ps1 prüft, dass jeder Dialog gebaut wird.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Debugger.Debug.Internals.EditValue,
  Atlas.IDE.Debugger.Debug.Contract.EditValue;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebuggerDialogSmokeTests = class
  private
    procedure RealizeEditValue(const AInfo: TAtlasEditInfo);
  public
    [Test]
    procedure Viewer;
    /// <summary>#3878: Tabelle des Visualisierers sortiert per Spaltenkopf; Kopieren nimmt die gezeigte Zeile.
    /// </summary>
    [Test]
    procedure ViewerTableSortsAndCopiesTheShownRow;
    [Test]
    procedure EditValuePlain;
    [Test]
    procedure EditValueEnum;
    [Test]
    procedure EditValueSet;
    [Test]
    procedure LaunchGroups;
    [Test]
    procedure Logpoint;
    [Test]
    procedure ProcessChoice;
    /// <summary>Logdateien (#4002): ein Pfad je Zeile, der Hinweis nennt ein unbekanntes Makro.</summary>
    [Test]
    procedure LogFiles;
    /// <summary>Logdateien eines Profils aus der .atlas (#4002) sind nur lesbar.</summary>
    [Test]
    procedure LogFilesOfTeamProfile;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Internals.LaunchGroups,
  Atlas.IDE.Debugger.Debug.Internals.Reattach,
  Atlas.IDE.Debugger.Debug.Hosting.EditValueDialog,
  Atlas.IDE.Debugger.Debug.Hosting.LaunchGroupsDialog,
  Atlas.IDE.Debugger.Debug.Hosting.LogFilesDialog,
  Atlas.IDE.Debugger.Debug.Hosting.LogpointDialog,
  Atlas.IDE.Debugger.Debug.Hosting.ProcessChoice,
  Atlas.IDE.Debugger.Debug.Hosting.Viewer,
  Atlas.Tests.DialogSmoke,
  Atlas.Tests.DebugLogic,
  Atlas.IDE.Debugger.Debug.Contract.Launch,
  Atlas.IDE.Debugger.Debug.Contract.Visualizers,
  Atlas.Plugin.StartProfiles.LogFiles,
  Atlas.Vcl.Controls.ListView,
  Atlas.IDE.Debugger.Debug.Contract.Reattach;

{ TAtlasDebuggerDialogSmokeTests }

procedure TAtlasDebuggerDialogSmokeTests.RealizeEditValue(const AInfo: TAtlasEditInfo);
var
  mDialog: TAtlasEditValueDialog;
begin
  mDialog := TAtlasEditValueDialog.CreateFor(TestDebugLogic, nil, AInfo, 'Rot');
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasDebuggerDialogSmokeTests.Viewer;
var
  mDialog: TAtlasDebugViewer;
begin
  mDialog := TAtlasDebugViewer.CreateViewer(TestDebugLogic, nil);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    mDialog.MarkUnavailable('Prozess beendet');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasDebuggerDialogSmokeTests.ViewerTableSortsAndCopiesTheShownRow;
var
  mDialog: TAtlasDebugViewer;
  mView: TAtlasVisualizerView;
begin
  mView := Default(TAtlasVisualizerView);
  mView.Mode := TAtlasVisualizerViewMode.Table;
  mView.Columns := TArray<TAtlasVisualizerColumn>.Create(TAtlasVisualizerColumn.Index, TAtlasVisualizerColumn.Value);
  mView.Rows := TArray<TArray<string>>.Create(TArray<string>.Create('0', 'b'), TArray<string>.Create('1', 'c'),
    TArray<string>.Create('2', 'a'));
  mDialog := TAtlasDebugViewer.CreateViewer(TestDebugLogic, nil);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.ShowView('mListe', mView);
    Assert.IsTrue(mDialog.List.Sortable, 'Tabelle sortierbar');
    mDialog.List.SortBy(1, False);
    Assert.AreEqual('2', mDialog.List.Items[0].Caption, 'nach Wert aufsteigend');
    mDialog.List.Items[0].Selected := True;
    Assert.AreEqual('2'#9'a', mDialog.SelectedText, 'Kopieren nimmt die gezeigte Zeile');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasDebuggerDialogSmokeTests.EditValuePlain;
begin
  RealizeEditValue(TAtlasEditInfo.Plain('mText'));
end;

procedure TAtlasDebuggerDialogSmokeTests.EditValueEnum;
var
  mInfo: TAtlasEditInfo;
begin
  mInfo := TAtlasEditInfo.Plain('mFarbe');
  mInfo.Kind := TAtlasEditKind.Enum;
  mInfo.TypeName := 'TFarbe';
  mInfo.Values := TArray<string>.Create('Rot', 'Gruen');
  RealizeEditValue(mInfo);
end;

procedure TAtlasDebuggerDialogSmokeTests.EditValueSet;
var
  mInfo: TAtlasEditInfo;
begin
  mInfo := TAtlasEditInfo.Plain('mFarben');
  mInfo.Kind := TAtlasEditKind.Set_;
  mInfo.TypeName := 'TFarben';
  mInfo.Values := TArray<string>.Create('Rot', 'Gruen');
  RealizeEditValue(mInfo);
end;

procedure TAtlasDebuggerDialogSmokeTests.LaunchGroups;
var
  mGroup: TAtlasLaunchGroup;
  mItem: TAtlasLaunchItem;
  mDialog: TAtlasLaunchGroupsDialog;
begin
  mItem := Default(TAtlasLaunchItem);
  mItem.Project := 'Server.dproj';
  mItem.Debug := True;
  mGroup := Default(TAtlasLaunchGroup);
  mGroup.Name := 'Alle';
  mGroup.Items := TArray<TAtlasLaunchItem>.Create(mItem);
  mDialog := TAtlasLaunchGroupsDialog.CreateFor(nil, TArray<TAtlasLaunchGroup>.Create(mGroup), 'Alle');
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasDebuggerDialogSmokeTests.Logpoint;
var
  mDialog: TAtlasLogpointDialog;
begin
  mDialog := TAtlasLogpointDialog.CreateFor(TestDebugLogic, nil, 'Unit1.pas:12', True, True);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasDebuggerDialogSmokeTests.ProcessChoice;
var
  mDialog: TAtlasProcessChoiceDialog;
begin
  mDialog := TAtlasProcessChoiceDialog.CreateFor(TestDebugLogic, nil, 'Kunden.exe',
    TArray<TAtlasReattachProcess>.Create(TAtlasReattachProcess.Create(42, 'C:\Kunden\Kunden.exe', 'Kunden.exe')));
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual(1, Integer(mDialog.List.Items.Count), 'Prozesse nach DoShow');
  finally
    mDialog.Free;
  end;
end;

/// <summary>Liste mit einer Datei ohne und einer mit Makro; ATeam = Profil aus der .atlas.</summary>
function NewLogFileList(ATeam: Boolean): TAtlasStartLogFileList;
begin
  Result := Default(TAtlasStartLogFileList);
  Result.Profile := 'Kunden Test';
  Result.Team := ATeam;
  Result.BaseFolder := 'C:\Kunden';
  Result.Files := TArray<string>.Create('Logs\app.log', '$(FEHLT)\db.log');
end;

procedure TAtlasDebuggerDialogSmokeTests.LogFiles;
var
  mDialog: TAtlasLogFilesDialog;
begin
  mDialog := TAtlasLogFilesDialog.CreateFor(nil, NewLogFileList(False), nil);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.IsFalse(mDialog.FilesMemo.ReadOnly);
    Assert.AreEqual(2, Integer(mDialog.FilesMemo.Lines.Count), 'ein Pfad je Zeile');
    Assert.Contains(mDialog.Note.Caption, 'FEHLT');
    mDialog.FilesMemo.Text := 'Logs\app.log';
    Assert.DoesNotContain(mDialog.Note.Caption, 'FEHLT');
    Assert.Contains(mDialog.Note.Caption, 'C:\Kunden');
    Assert.AreEqual('Logs\app.log', string.Join('|', mDialog.Files));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasDebuggerDialogSmokeTests.LogFilesOfTeamProfile;
var
  mDialog: TAtlasLogFilesDialog;
begin
  mDialog := TAtlasLogFilesDialog.CreateFor(nil, NewLogFileList(True), nil);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.IsTrue(mDialog.FilesMemo.ReadOnly);
    Assert.DoesNotContain(mDialog.Note.Caption, 'FEHLT', 'nur der Hinweis auf die .atlas');
  finally
    mDialog.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebuggerDialogSmokeTests);

end.
