unit Atlas.IDE.Rules.FalseAlarm.Hosting.Dialog.Tests;

// Tests des Dialogs „Fehlalarm melden“ (#2604): Fall und Zeile dazu, Fall ohne Treffer, Zwischenablage, Datei und
// Browser über die Aktionen, geänderter Fall und Grund im Text, „Namen ersetzen“ mit Neuanfrage (gelungen, gescheitert,
// Antwort nach dem Schließen) und der Rauchtest (jedes Steuerelement bekommt ein Fenster).

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Rules.FalseAlarm.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasFalseAlarmDialogTests = class
  private
    FCopied: string;
    FOpened: string;
    FSavedName: string;
    FSavedText: string;
    FSavePath: string;
    FRebuildDone: TAtlasFalseAlarmDone;
    FRebuildNeutralize: Boolean;
    FRebuilds: Integer;
    FReportUrl: string;
    FFiresStill: Boolean;
    function Session: TAtlasFalseAlarmSession;
    function Actions: TAtlasFalseAlarmActions;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ShowsCaseAndSummary;
    [Test]
    procedure NoCaseDisablesFieldAndExplains;
    [Test]
    procedure PatternHidesCaseAndNamesAndPresetsTheReason;
    [Test]
    procedure PatternCopyHasNoCaseText;
    [Test]
    procedure CopyPutsIssueTextOnClipboard;
    [Test]
    procedure EditedCaseAndReasonReachTheText;
    [Test]
    procedure SaveOffersFileNameAndTellsPath;
    [Test]
    procedure BrowserCopiesFullTextAndOpensUrl;
    [Test]
    procedure BrowserRefusesNonWebUrl;
    [Test]
    procedure NamesSwitchRebuildsTheCase;
    [Test]
    procedure FailedRebuildKeepsCaseAndChoice;
    [Test]
    procedure LateAnswerAfterCloseIsIgnored;
    [Test]
    procedure SmokeRealizesWindows;
  end;

implementation

uses
  Atlas.IDE.Rules.FalseAlarm.Providers.Text,
  Vcl.Forms,
  Atlas.Tests.DialogSmoke,
  Atlas.IDE.Rules.FalseAlarm.Internals.Report,
  Atlas.IDE.Rules.FalseAlarm.Hosting.Dialog;

const
  cCase = 'procedure A;' + sLineBreak + 'begin' + sLineBreak + 'end;';

{ TAtlasFalseAlarmDialogTests }

procedure TAtlasFalseAlarmDialogTests.Setup;
begin
  FCopied := '';
  FOpened := '';
  FSavedName := '';
  FSavedText := '';
  FSavePath := 'C:\Temp\false-alarm.md';
  FRebuildDone := nil;
  FRebuildNeutralize := True;
  FRebuilds := 0;
  FReportUrl := 'https://example.org/owner/repo/issues/new';
  FFiresStill := True;
end;

procedure TAtlasFalseAlarmDialogTests.TearDown;
begin
  FCopied := '';
  FOpened := '';
  FSavedName := '';
  FSavedText := '';
  FSavePath := '';
  FReportUrl := '';
  FRebuildDone := nil;
end;

function TAtlasFalseAlarmDialogTests.Session: TAtlasFalseAlarmSession;
begin
  Result := Default(TAtlasFalseAlarmSession);
  Result.Rule := 'empty-block';
  Result.Version := '2.5.0';
  Result.ReportUrl := FReportUrl;
  Result.Found.Text := cCase;
  Result.Found.FiresStill := FFiresStill;
  Result.Found.Reduced := True;
  Result.Found.Checks := 12;
  Result.Found.OriginalLines := 80;
  Result.Found.Lines := 3;
  Result.Found.FindingMessage := 'Leerer Block';
  Result.Text := TAtlasFalseAlarmReportText.Create;
  Result.NamesReplaced := True;
  Result.Rebuild :=
    procedure(ANeutralize: Boolean; const ADone: TAtlasFalseAlarmDone)
    begin
      FRebuildNeutralize := ANeutralize;
      FRebuildDone := ADone;
      Inc(FRebuilds);
    end;
end;

function TAtlasFalseAlarmDialogTests.Actions: TAtlasFalseAlarmActions;
begin
  Result := Default(TAtlasFalseAlarmActions);
  Result.CopyText :=
    procedure(AText: string)
    begin
      FCopied := AText;
    end;
  Result.SaveText :=
    function(AName, AText: string): string
    begin
      FSavedName := AName;
      FSavedText := AText;
      Result := FSavePath;
    end;
  Result.OpenUrl :=
    procedure(AUrl: string)
    begin
      FOpened := AUrl;
    end;
end;

procedure TAtlasFalseAlarmDialogTests.ShowsCaseAndSummary;
var
  mDialog: TAtlasFalseAlarmDialog;
begin
  mDialog := TAtlasFalseAlarmDialog.CreateDialog(nil, Session, Actions);
  try
    Assert.AreEqual(cCase, Trim(mDialog.View.CaseMemo.Lines.Text));
    Assert.IsTrue(mDialog.View.CaseMemo.Enabled);
    Assert.IsTrue(mDialog.View.NamesCheck.Checked, 'Namen sind anfangs ersetzt');
    Assert.IsTrue(mDialog.View.NamesCheck.Enabled);
    Assert.IsTrue(Pos('80', mDialog.View.InfoLabel.Caption) > 0, mDialog.View.InfoLabel.Caption);
    Assert.IsTrue(Pos('empty-block', mDialog.Caption) > 0, mDialog.Caption);
    Assert.AreEqual('', mDialog.View.StatusLabel.Caption);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasFalseAlarmDialogTests.NoCaseDisablesFieldAndExplains;
var
  mDialog: TAtlasFalseAlarmDialog;
begin
  FFiresStill := False;
  mDialog := TAtlasFalseAlarmDialog.CreateDialog(nil, Session, Actions);
  try
    Assert.AreEqual('', Trim(mDialog.View.CaseMemo.Lines.Text), 'die ganze Unit wird nicht angeboten');
    Assert.IsFalse(mDialog.View.CaseMemo.Enabled);
    Assert.IsTrue(mDialog.View.InfoLabel.Caption <> '');
    // Melden bleibt möglich: der Nutzer beschreibt den Fall.
    mDialog.View.CopyButton.Click;
    Assert.AreEqual(0, Pos('procedure A;', FCopied), 'kein Text der Unit im Issue');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasFalseAlarmDialogTests.PatternHidesCaseAndNamesAndPresetsTheReason;
var
  mSession: TAtlasFalseAlarmSession;
  mDialog: TAtlasFalseAlarmDialog;
begin
  mSession := Session;
  mSession.Pattern := True;
  mSession.Found := Default(TAtlasFalseAlarmCase);
  mSession.Reason := 'Muster in 33 Unterdrückungen';
  mDialog := TAtlasFalseAlarmDialog.CreateDialog(nil, mSession, Actions);
  try
    Assert.IsFalse(mDialog.View.CaseMemo.Visible, 'kein Fall');
    Assert.IsFalse(mDialog.View.NamesCheck.Visible, 'keine Namen zu ersetzen');
    Assert.AreEqual('Muster in 33 Unterdrückungen', Trim(mDialog.View.ReasonMemo.Lines.Text));
    Assert.IsTrue(mDialog.View.InfoLabel.Caption <> '', 'Hinweis zum Muster');
    // Der Grund nimmt den Platz des Falls ein.
    Assert.IsTrue(mDialog.View.ReasonMemo.Top < mDialog.View.StatusLabel.Top);
    Assert.IsTrue(mDialog.View.ReasonMemo.Height > mDialog.View.StatusLabel.Height * 2);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasFalseAlarmDialogTests.PatternCopyHasNoCaseText;
var
  mSession: TAtlasFalseAlarmSession;
  mDialog: TAtlasFalseAlarmDialog;
begin
  mSession := Session;
  mSession.Pattern := True;
  mSession.Found := Default(TAtlasFalseAlarmCase);
  mSession.Reason := 'Muster in 33 Unterdrückungen';
  mDialog := TAtlasFalseAlarmDialog.CreateDialog(nil, mSession, Actions);
  try
    mDialog.View.CopyButton.Click;
    Assert.IsTrue(Pos('Muster in 33 Unterdrückungen', FCopied) > 0, FCopied);
    Assert.IsTrue(mDialog.Draft.Pattern);
    Assert.AreEqual(0, Pos('```', FCopied), FCopied);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasFalseAlarmDialogTests.CopyPutsIssueTextOnClipboard;
var
  mDialog: TAtlasFalseAlarmDialog;
begin
  mDialog := TAtlasFalseAlarmDialog.CreateDialog(nil, Session, Actions);
  try
    mDialog.View.CopyButton.Click;
    Assert.AreEqual(TAtlasFalseAlarmReport.Body(mDialog.Draft), FCopied);
    Assert.IsTrue(Pos('`empty-block`', FCopied) > 0, FCopied);
    Assert.IsTrue(mDialog.View.StatusLabel.Caption <> '', 'Meldung in der Statuszeile');
    Assert.AreEqual('', FOpened, 'Kopieren öffnet keinen Browser');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasFalseAlarmDialogTests.EditedCaseAndReasonReachTheText;
var
  mDialog: TAtlasFalseAlarmDialog;
begin
  mDialog := TAtlasFalseAlarmDialog.CreateDialog(nil, Session, Actions);
  try
    mDialog.View.CaseMemo.Lines.Text := 'begin end.';
    mDialog.View.ReasonMemo.Lines.Text := 'Absicht';
    mDialog.View.CopyButton.Click;
    Assert.IsTrue(Pos('begin end.', FCopied) > 0, FCopied);
    Assert.AreEqual(0, Pos('procedure A;', FCopied), 'der geänderte Fall ersetzt den gelieferten');
    Assert.IsTrue(Pos('Absicht', FCopied) > 0, FCopied);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasFalseAlarmDialogTests.SaveOffersFileNameAndTellsPath;
var
  mDialog: TAtlasFalseAlarmDialog;
begin
  mDialog := TAtlasFalseAlarmDialog.CreateDialog(nil, Session, Actions);
  try
    mDialog.View.SaveButton.Click;
    Assert.AreEqual('false-alarm-empty-block.md', FSavedName);
    Assert.AreEqual(TAtlasFalseAlarmReport.Body(mDialog.Draft), FSavedText);
    Assert.IsTrue(Pos(FSavePath, mDialog.View.StatusLabel.Caption) > 0, mDialog.View.StatusLabel.Caption);
    // Ohne Wahl des Nutzers ('') bleibt die Zeile, wie sie war.
    FSavePath := '';
    mDialog.View.StatusLabel.Caption := 'alt';
    mDialog.View.SaveButton.Click;
    Assert.AreEqual('alt', mDialog.View.StatusLabel.Caption);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasFalseAlarmDialogTests.BrowserCopiesFullTextAndOpensUrl;
var
  mDialog: TAtlasFalseAlarmDialog;
begin
  mDialog := TAtlasFalseAlarmDialog.CreateDialog(nil, Session, Actions);
  try
    mDialog.View.BrowserButton.Click;
    Assert.AreEqual(TAtlasFalseAlarmReport.Body(mDialog.Draft), FCopied, 'der volle Text liegt in der Zwischenablage');
    Assert.AreEqual(TAtlasFalseAlarmReport.IssueUrl(FReportUrl, mDialog.Draft), FOpened);
    Assert.IsTrue(Pos(FReportUrl + '?title=', FOpened) = 1, FOpened);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasFalseAlarmDialogTests.BrowserRefusesNonWebUrl;
var
  mDialog: TAtlasFalseAlarmDialog;
begin
  FReportUrl := 'file:///C:/Windows/System32/calc.exe';
  mDialog := TAtlasFalseAlarmDialog.CreateDialog(nil, Session, Actions);
  try
    mDialog.View.BrowserButton.Click;
    Assert.AreEqual('', FOpened, 'nur Webadressen');
    Assert.AreEqual('', FCopied);
    Assert.IsTrue(mDialog.View.StatusLabel.Caption <> '');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasFalseAlarmDialogTests.NamesSwitchRebuildsTheCase;
var
  mDialog: TAtlasFalseAlarmDialog;
  mFound: TAtlasFalseAlarmCase;
begin
  mDialog := TAtlasFalseAlarmDialog.CreateDialog(nil, Session, Actions);
  try
    mDialog.View.NamesCheck.Checked := False;
    mDialog.View.NamesCheck.OnClick(mDialog.View.NamesCheck);
    Assert.AreEqual(1, FRebuilds, 'eine Neuanfrage, auch bei doppeltem Klick');
    Assert.IsFalse(FRebuildNeutralize);
    Assert.IsTrue(mDialog.Busy);
    Assert.IsFalse(mDialog.View.CopyButton.Enabled, 'gesperrt, solange der Server baut');
    Assert.IsFalse(mDialog.View.NamesCheck.Enabled);
    mFound := Session.Found;
    mFound.Text := 'procedure Kunde;' + sLineBreak + 'begin' + sLineBreak + 'end;';
    FRebuildDone(mFound, True);
    Assert.IsFalse(mDialog.Busy);
    Assert.IsTrue(mDialog.View.CopyButton.Enabled);
    Assert.IsTrue(mDialog.View.NamesCheck.Enabled);
    Assert.IsFalse(mDialog.View.NamesCheck.Checked);
    Assert.IsTrue(Pos('procedure Kunde;', mDialog.View.CaseMemo.Lines.Text) > 0, mDialog.View.CaseMemo.Lines.Text);
    Assert.IsFalse(mDialog.Draft.NamesReplaced, 'der Text sagt, dass Namen stehen blieben');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasFalseAlarmDialogTests.FailedRebuildKeepsCaseAndChoice;
var
  mDialog: TAtlasFalseAlarmDialog;
begin
  mDialog := TAtlasFalseAlarmDialog.CreateDialog(nil, Session, Actions);
  try
    mDialog.View.NamesCheck.Checked := False;
    FRebuildDone(Default(TAtlasFalseAlarmCase), False);
    Assert.IsFalse(mDialog.Busy);
    Assert.IsTrue(mDialog.View.NamesCheck.Checked, 'die Wahl springt zurück');
    Assert.AreEqual(1, FRebuilds, 'das Zurückspringen fragt nicht noch einmal');
    Assert.AreEqual(cCase, Trim(mDialog.View.CaseMemo.Lines.Text), 'der alte Fall bleibt');
    Assert.IsTrue(mDialog.View.StatusLabel.Caption <> '');
    Assert.IsTrue(mDialog.Draft.NamesReplaced);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasFalseAlarmDialogTests.LateAnswerAfterCloseIsIgnored;
var
  mDialog: TAtlasFalseAlarmDialog;
  mFound: TAtlasFalseAlarmCase;
begin
  mDialog := TAtlasFalseAlarmDialog.CreateDialog(nil, Session, Actions);
  try
    mDialog.View.NamesCheck.Checked := False;
  finally
    mDialog.Free;
  end;
  // Der Server antwortet erst nach dem Schließen: nichts darf mehr am Dialog ziehen.
  mFound := Session.Found;
  FRebuildDone(mFound, True);
  FRebuildDone(mFound, False);
  Assert.AreEqual(1, FRebuilds);
end;

procedure TAtlasFalseAlarmDialogTests.SmokeRealizesWindows;
var
  mDialog: TAtlasFalseAlarmDialog;
begin
  mDialog := TAtlasFalseAlarmDialog.CreateDialog(nil, Session, Actions);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
  finally
    mDialog.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasFalseAlarmDialogTests);

end.
