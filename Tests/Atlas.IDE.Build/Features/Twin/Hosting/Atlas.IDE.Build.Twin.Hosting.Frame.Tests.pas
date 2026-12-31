/// <summary>Inhalt des Fensters „Bau-Zwilling“: Listen, Befehle, Filter, Auswahl und Aufteilung der Höhe.</summary>
/// <remarks>
/// Fenster „Bau-Zwilling“ (#2303): Leertext, Zeilen und Meldungen, Befehle im Lauf und danach, Auswahl über neue Stände
/// hinweg, Filter, Öffnen und Kopieren, Höhe der Meldungen.</remarks>
unit Atlas.IDE.Build.Twin.Hosting.Frame.Tests;

interface

uses
  Vcl.Forms,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Build.Twin.Contract,
  Atlas.IDE.Build.Twin.Hosting.Frame;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTwinFrameTests = class
  private
    FForm: TForm;
    FFrame: TAtlasTwinFrame;
    FState: TAtlasTwinRunState;
    FOpened: string;
    FCommands: string;
    FSavedLanguage: TAtlasLanguage;
    /// <summary>Zeigt FState zwei Minuten nach dem Ende des Laufs.</summary>
    procedure Show;
    /// <summary>Stand mit laufendem zweiten Projekt.</summary>
    procedure LetRun;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure EmptyStateExplainsTheTwin;
    [Test]
    procedure FinishedRunListsProjectsAndSelectsTheFirstBad;
    [Test]
    procedure RunningStateLocksBuildAndShowsProgress;
    [Test]
    procedure ErrorIsShownAboveTheList;
    [Test]
    procedure SelectionSurvivesNewStates;
    [Test]
    procedure SelectedMessageSurvivesNewStates;
    [Test]
    procedure NotableFilterAndSearchNarrowTheList;
    [Test]
    procedure RowWithoutMessagesSaysWhy;
    [Test]
    procedure ButtonsRunTheirCommands;
    [Test]
    procedure OpenPassesTheSelectedMessage;
    [Test]
    procedure CopyPutsAllMessagesIntoTheClipboard;
    [Test]
    procedure MessagesGiveWayInASmallWindow;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Clipbrd,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.Framework.MatrixRows.Contract,
  Atlas.IDE.Build.Twin.Hosting.View,
  Atlas.Tests.MatrixRows;

/// <summary>Fehler in Zeile ALine von AFile.</summary>
function Error(const AFile: string; ALine: Integer; const AText: string): TAtlasCompilerMessage;
begin
  Result := Default(TAtlasCompilerMessage);
  Result.Severity := TAtlasCompilerSeverity.Error;
  Result.FileName := AFile;
  Result.Line := ALine;
  Result.Text := AText;
end;

{ TAtlasTwinFrameTests }

procedure TAtlasTwinFrameTests.SetUp;
begin
  FSavedLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FForm := TForm.CreateNew(nil);
  FForm.Width := 660;
  FForm.Height := 640;
  FFrame := TAtlasTwinFrame.Create(FForm);
  FFrame.Parent := FForm;
  FFrame.Align := alClient;
  FForm.HandleNeeded;
  FFrame.HandleNeeded;
  FOpened := '';
  FCommands := '';
  FFrame.OnBuild :=
    procedure
    begin
      FCommands := FCommands + 'Bauen ';
    end;
  FFrame.OnCancel :=
    procedure
    begin
      FCommands := FCommands + 'Abbrechen ';
    end;
  FFrame.OnOptions :=
    procedure
    begin
      FCommands := FCommands + 'Optionen ';
    end;
  FFrame.OnOpen :=
    procedure(const AMessage: TAtlasCompilerMessage)
    begin
      FOpened := AMessage.FileName + ':' + IntToStr(AMessage.Line);
    end;
  FState := Default(TAtlasTwinRunState);
  FState.Project := 'Atlas.groupproj';
  FState.StartedAt := EncodeDate(2026, 12, 22) + EncodeTime(14, 26, 0, 0);
  FState.FinishedAt := FState.StartedAt + EncodeTime(0, 6, 0, 0);
  FState.Rows := [TMatrixRows.Project('A.dproj', TAtlasMatrixState.Succeeded),
    TMatrixRows.Project('B.dproj', TAtlasMatrixState.Failed),
    TMatrixRows.Project('C.dproj', TAtlasMatrixState.Skipped)];
  FState.Rows[1].Errors := 2;
  FState.Rows[1].Messages := [Error('Eins.pas', 11, 'E1 eins'), Error('Zwei.pas', 22, 'E2 zwei')];
  FState.Rows[2].Reason := 'B';
end;

procedure TAtlasTwinFrameTests.TearDown;
begin
  FForm.Free;
  FForm := nil;
  FFrame := nil;
  FState := Default(TAtlasTwinRunState);
  FOpened := '';
  FCommands := '';
  TAtlasStrings.Language := FSavedLanguage;
end;

procedure TAtlasTwinFrameTests.Show;
begin
  FFrame.ShowState(FState, FState.FinishedAt + EncodeTime(0, 2, 0, 0));
end;

procedure TAtlasTwinFrameTests.LetRun;
begin
  FState.Phase := TAtlasTwinPhase.Project;
  FState.FinishedAt := 0;
  FState.Step := 'B';
  FState.StepTarget := 'Win64/Debug';
  FState.Done := 1;
  FState.Total := 4;
  FState.Rows := [TMatrixRows.Project('A.dproj', TAtlasMatrixState.Succeeded),
    TMatrixRows.Project('B.dproj', TAtlasMatrixState.Building),
    TMatrixRows.Project('C.dproj', TAtlasMatrixState.Pending),
    TMatrixRows.Project('D.dproj', TAtlasMatrixState.Pending)];
end;

procedure TAtlasTwinFrameTests.EmptyStateExplainsTheTwin;
begin
  FFrame.ShowState(Default(TAtlasTwinRunState), 0);
  Assert.IsTrue(FFrame.Parts.Empty.Visible);
  Assert.IsFalse(FFrame.Parts.Projects.Visible);
  Assert.IsTrue(string(FFrame.Parts.Empty.Caption).Contains('Jetzt bauen'));
  Assert.IsTrue(FFrame.Parts.Build.Enabled);
  Assert.IsFalse(FFrame.Parts.Cancel.Enabled);
  Assert.IsFalse(FFrame.Parts.Open.Enabled);
  Assert.IsFalse(FFrame.Parts.Copy.Enabled);
  Assert.AreEqual('Meldungen', string(FFrame.Parts.Title.Caption));
end;

procedure TAtlasTwinFrameTests.FinishedRunListsProjectsAndSelectsTheFirstBad;
begin
  Show;
  Assert.AreEqual(3, Integer(FFrame.Parts.Projects.Items.Count));
  Assert.AreEqual('A', FFrame.Parts.Projects.Items[0].Caption);
  Assert.AreEqual('0/0/0', FFrame.Parts.Projects.Items[0].SubItems[1]);
  Assert.AreEqual('2 Fehler', FFrame.Parts.Projects.Items[1].SubItems[1]);
  Assert.AreEqual(1, FFrame.Parts.Projects.SelectedRow);
  Assert.AreEqual(2, Integer(FFrame.Parts.Messages.Items.Count));
  Assert.AreEqual('Fehler', FFrame.Parts.Messages.Items[0].Caption);
  Assert.AreEqual('Eins.pas', FFrame.Parts.Messages.Items[0].SubItems[0]);
  Assert.AreEqual('Meldungen von B · Win64/Debug', string(FFrame.Parts.Title.Caption));
  Assert.IsFalse(FFrame.Parts.Run.Visible);
  Assert.IsTrue(string(FFrame.Parts.Status.Caption).StartsWith('Gebaut um 14:32 (vor 2 min) in 6:00'));
end;

procedure TAtlasTwinFrameTests.RunningStateLocksBuildAndShowsProgress;
begin
  LetRun;
  FFrame.ShowState(FState, FState.StartedAt + EncodeTime(0, 1, 0, 0));
  Assert.IsFalse(FFrame.Parts.Build.Enabled);
  Assert.IsFalse(FFrame.Parts.BuildItem.Enabled);
  Assert.IsTrue(FFrame.Parts.Cancel.Enabled);
  Assert.IsTrue(FFrame.Parts.Run.Visible);
  Assert.AreEqual(25, FFrame.Parts.Progress.Position);
  Assert.AreEqual('Projekt 2 von 4: B, Win64/Debug …', string(FFrame.Parts.Step.Caption));
  Assert.AreEqual(-1, FFrame.Parts.Projects.SelectedRow, 'im Lauf wählt das Fenster nichts');
end;

procedure TAtlasTwinFrameTests.ErrorIsShownAboveTheList;
begin
  LetRun;
  FFrame.ShowState(FState, FState.StartedAt);
  Assert.IsFalse(FFrame.Parts.Error.Visible);
  FState.Error := 'Kein Skript';
  FFrame.ShowState(FState, FState.StartedAt);
  Assert.IsTrue(FFrame.Parts.Error.Visible);
  Assert.AreEqual('Kein Skript', string(FFrame.Parts.Error.Caption));
  Assert.IsTrue(FFrame.Parts.Head.Top < FFrame.Parts.Error.Top, 'unter dem gebauten Stand');
  Assert.IsTrue(FFrame.Parts.Error.Top < FFrame.Parts.Run.Top, 'über dem Fortschritt');
end;

procedure TAtlasTwinFrameTests.SelectionSurvivesNewStates;
begin
  LetRun;
  FFrame.ShowState(FState, FState.StartedAt);
  FFrame.Parts.Projects.SelectDataRow(2);
  FState.Rows := FState.Rows + [TMatrixRows.Project('E.dproj', TAtlasMatrixState.Pending)];
  FFrame.ShowState(FState, FState.StartedAt);
  Assert.AreEqual(5, Integer(FFrame.Parts.Projects.Items.Count));
  Assert.AreEqual(2, FFrame.Parts.Projects.SelectedRow);
  Assert.AreEqual('Meldungen von C · Win64/Debug', string(FFrame.Parts.Title.Caption));
  FFrame.Parts.Projects.SortBy(0, True);
  FFrame.ShowState(FState, FState.StartedAt);
  Assert.AreEqual('E', FFrame.Parts.Projects.Items[0].Caption);
  Assert.AreEqual(2, FFrame.Parts.Projects.SelectedRow, 'auch in sortierter Liste');
end;

procedure TAtlasTwinFrameTests.SelectedMessageSurvivesNewStates;
begin
  Show;
  FFrame.Parts.Messages.SelectDataRow(1);
  Show;
  Assert.AreEqual(1, FFrame.Parts.Messages.SelectedRow);
  FFrame.Parts.Projects.SelectDataRow(0);
  FFrame.Parts.Projects.SelectDataRow(1);
  Assert.AreEqual(0, FFrame.Parts.Messages.SelectedRow, 'eine andere Zeile beginnt oben');
end;

procedure TAtlasTwinFrameTests.NotableFilterAndSearchNarrowTheList;
begin
  Show;
  FFrame.Parts.OnlyNotable.Checked := True;
  Assert.AreEqual(2, Integer(FFrame.Parts.Projects.Items.Count));
  Assert.AreEqual('B', FFrame.Parts.Projects.Items[0].Caption);
  Assert.AreEqual(0, FFrame.Parts.Projects.SelectedRow, 'dasselbe Projekt an neuer Stelle');
  FFrame.Parts.Search.Edit.Text := 'gibt es nicht';
  FFrame.Parts.Search.FilterNow;
  Assert.IsTrue(FFrame.Parts.Empty.Visible);
  Assert.AreEqual('Kein Projekt passt zum Filter.', string(FFrame.Parts.Empty.Caption));
  FFrame.Parts.Search.Edit.Text := 'zwei';
  FFrame.Parts.Search.FilterNow;
  Assert.AreEqual(1, Integer(FFrame.Parts.Projects.Items.Count));
end;

procedure TAtlasTwinFrameTests.RowWithoutMessagesSaysWhy;
begin
  Show;
  FFrame.Parts.Projects.SelectDataRow(2);
  Assert.IsTrue(FFrame.Parts.Note.Visible);
  Assert.AreEqual('Nicht gebaut: C braucht B, und das ist fehlgeschlagen.', string(FFrame.Parts.Note.Caption));
  Assert.IsFalse(FFrame.Parts.Open.Enabled);
  Assert.IsFalse(FFrame.Parts.Copy.Enabled);
end;

procedure TAtlasTwinFrameTests.ButtonsRunTheirCommands;
begin
  Show;
  FFrame.Parts.Build.Click;
  FFrame.Parts.Options.Click;
  LetRun;
  FFrame.ShowState(FState, FState.StartedAt);
  FFrame.Parts.Cancel.Click;
  Assert.AreEqual('Bauen Optionen Abbrechen ', FCommands);
end;

procedure TAtlasTwinFrameTests.OpenPassesTheSelectedMessage;
var
  mKey: Word;
begin
  Show;
  FFrame.Parts.Open.Click;
  Assert.AreEqual('Eins.pas:11', FOpened);
  FFrame.Parts.Messages.SelectDataRow(1);
  mKey := 13;
  FFrame.Parts.Projects.OnKeyDown(FFrame.Parts.Projects, mKey, []);
  Assert.AreEqual('Zwei.pas:22', FOpened);
  Assert.AreEqual(0, Integer(mKey));
end;

procedure TAtlasTwinFrameTests.CopyPutsAllMessagesIntoTheClipboard;
begin
  Show;
  FFrame.Parts.Copy.Click;
  Assert.AreEqual('Eins.pas(11): Fehler: E1 eins' + sLineBreak + 'Zwei.pas(22): Fehler: E2 zwei' + sLineBreak,
    Clipboard.AsText);
end;

procedure TAtlasTwinFrameTests.MessagesGiveWayInASmallWindow;
var
  mHigh: Integer;
begin
  Show;
  mHigh := FFrame.Parts.Lower.Height;
  Assert.IsTrue(FFrame.Parts.Projects.Height >= FFrame.ScaleValue(TAtlasTwinView.cListMinimum));
  FForm.Height := 420;
  Assert.IsTrue(FFrame.Parts.Lower.Height < mHigh, 'die Meldungen geben nach');
  Assert.IsTrue(FFrame.Parts.Lower.Height >= FFrame.ScaleValue(TAtlasTwinView.cMessagesMinimum));
  FForm.Height := 640;
  Assert.AreEqual(mHigh, FFrame.Parts.Lower.Height, 'die gewünschte Höhe kehrt zurück');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTwinFrameTests);

end.
