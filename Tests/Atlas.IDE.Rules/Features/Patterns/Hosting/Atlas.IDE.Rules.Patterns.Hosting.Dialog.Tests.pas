unit Atlas.IDE.Rules.Patterns.Hosting.Dialog.Tests;

// Tests zum Dialog „Muster in Unterdrückungen und Baseline“ (#2614): die Gruppen der Regeln in der Liste, Einzelheiten
// und Vorschlag der Wahl, „Übernehmen“ nur dort, wo die Regel die Option hat, Zwischenablage ohne Pfade, „Muster als
// Fehlalarm melden“ mit der gewählten Gruppe.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Rules.Patterns.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasPatternDialogTests = class
  private
    FLanguage: TAtlasLanguage;
    FApplied: string;
    FCopied: string;
    FReported: string;
    function Session: TAtlasPatternSession;
    function Actions: TAtlasPatternActions;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ListsEveryGroupWithItsLine;
    [Test]
    procedure SelectionShowsDetailsAndSuggestion;
    [Test]
    procedure ApplyOnlyWhereTheRuleHasTheOption;
    [Test]
    procedure ApplyCallsTheActionAndShowsItsMessage;
    [Test]
    procedure CopyPutsTheIssueTextOnTheClipboard;
    [Test]
    procedure ReportPassesTheSelectedGroup;
    [Test]
    procedure ButtonsAreDisabledWithoutActionsOrGroups;
    [Test]
    procedure NoGroupsSaysSo;
    [Test]
    procedure SmokeRealizesWindows;
  end;

implementation

uses
  Vcl.Forms,
  Atlas.Tests.DialogSmoke,
  Atlas.IDE.Rules.Patterns.Internals.Report,
  Atlas.IDE.Rules.Patterns.Hosting.Dialog;

const
  cAnswer = '{"patterns":[{"rule":"catch-all-without-raise","total":44,"suppressions":30,"baselined":14,"rest":0,' +
    '"groups":[{"key":"shape=result|access=file-read","title":"Handler mit Vorgabewert beim Lesen nach Kräften",' +
    '"count":33,"suppressions":24,"baselined":9,"examples":[{"path":"Source/A.pas","line":12}],' +
    '"suggestion":{"kind":"newOption","option":"allowFileReadFallback","default":"false","values":[],' +
    '"applicable":false,"text":"Neue Option"}},{"key":"call=Pos|arg=2","title":"Aufruf Pos, Argument 2","count":11,' +
    '"suppressions":11,"baselined":0,"examples":[],"suggestion":{"kind":"option","option":"allowed",' +
    '"default":"[1]","values":["0"],"applicable":true,"text":"Zahlen in allowed aufnehmen"}}]}],"files":7,' +
    '"minSize":10}';

{ TAtlasPatternDialogTests }

procedure TAtlasPatternDialogTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FApplied := '';
  FCopied := '';
  FReported := '';
end;

procedure TAtlasPatternDialogTests.TearDown;
begin
  FApplied := '';
  FCopied := '';
  FReported := '';
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasPatternDialogTests.Session: TAtlasPatternSession;
begin
  Result := Default(TAtlasPatternSession);
  Assert.IsTrue(TAtlasPatternReport.ParseAnswer(cAnswer, Result.Found));
  Result.Text := TAtlasPatternReportText.Create;
end;

function TAtlasPatternDialogTests.Actions: TAtlasPatternActions;
begin
  Result := Default(TAtlasPatternActions);
  Result.Apply :=
    function(const AGroup: TAtlasPatternGroup): string
    begin
      FApplied := AGroup.Key;
      Result := 'Übernommen: ' + AGroup.Option;
    end;
  Result.CopyText :=
    procedure(AText: string)
    begin
      FCopied := AText;
    end;
  Result.ReportFalseAlarm :=
    procedure(AGroup: TAtlasPatternGroup)
    begin
      FReported := AGroup.Key;
    end;
end;

procedure TAtlasPatternDialogTests.ListsEveryGroupWithItsLine;
var
  mDialog: TAtlasPatternDialog;
begin
  mDialog := TAtlasPatternDialog.CreateDialog(nil, Session, Actions);
  try
    mDialog.HandleNeeded;
    mDialog.Fill;
    Assert.AreEqual(2, Integer(mDialog.GroupList.Items.Count));
    Assert.AreEqual('catch-all-without-raise · 33 · Handler mit Vorgabewert beim Lesen nach Kräften',
      mDialog.GroupList.Items[0]);
    Assert.AreEqual(0, mDialog.GroupList.ItemIndex, 'die erste Gruppe ist gewählt');
    Assert.IsTrue(Pos('1 Regeln mit Mustern in 7 Dateien', mDialog.InfoLabel.Caption) > 0, mDialog.InfoLabel.Caption);
    mDialog.Fill;
    Assert.AreEqual(2, Integer(mDialog.GroupList.Items.Count), 'zweimal Füllen verdoppelt nichts');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasPatternDialogTests.SelectionShowsDetailsAndSuggestion;
var
  mDialog: TAtlasPatternDialog;
begin
  mDialog := TAtlasPatternDialog.CreateDialog(nil, Session, Actions);
  try
    mDialog.HandleNeeded;
    mDialog.Fill;
    Assert.IsTrue(Pos('Fälle: 33 (24 Unterdrückungen, 9 in der Baseline)', mDialog.DetailMemo.Lines.Text) > 0,
      mDialog.DetailMemo.Lines.Text);
    Assert.IsTrue(Pos('Vorschlag: Neue Option', mDialog.DetailMemo.Lines.Text) > 0);
    Assert.IsTrue(Pos('Source/A.pas:12', mDialog.DetailMemo.Lines.Text) > 0, 'Beispielstellen im Dialog');
    mDialog.GroupList.ItemIndex := 1;
    mDialog.GroupList.OnClick(mDialog.GroupList);
    Assert.IsTrue(Pos('Fälle: 11', mDialog.DetailMemo.Lines.Text) > 0, mDialog.DetailMemo.Lines.Text);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasPatternDialogTests.ApplyOnlyWhereTheRuleHasTheOption;
var
  mDialog: TAtlasPatternDialog;
begin
  mDialog := TAtlasPatternDialog.CreateDialog(nil, Session, Actions);
  try
    mDialog.HandleNeeded;
    mDialog.Fill;
    // Die erste Gruppe schlägt eine neue Option vor: nur als Issue-Text.
    Assert.IsFalse(mDialog.ApplyButton.Enabled);
    Assert.IsTrue(Pos('lässt sich nicht übernehmen', mDialog.StatusLabel.Caption) > 0, mDialog.StatusLabel.Caption);
    Assert.IsTrue(mDialog.CopyButton.Enabled);
    mDialog.GroupList.ItemIndex := 1;
    mDialog.GroupList.OnClick(mDialog.GroupList);
    Assert.IsTrue(mDialog.ApplyButton.Enabled);
    Assert.AreEqual('', mDialog.StatusLabel.Caption);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasPatternDialogTests.ApplyCallsTheActionAndShowsItsMessage;
var
  mDialog: TAtlasPatternDialog;
begin
  mDialog := TAtlasPatternDialog.CreateDialog(nil, Session, Actions);
  try
    mDialog.HandleNeeded;
    mDialog.Fill;
    mDialog.GroupList.ItemIndex := 1;
    mDialog.GroupList.OnClick(mDialog.GroupList);
    mDialog.ApplyButton.Click;
    Assert.AreEqual('call=Pos|arg=2', FApplied);
    Assert.AreEqual('Übernommen: allowed', mDialog.StatusLabel.Caption);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasPatternDialogTests.CopyPutsTheIssueTextOnTheClipboard;
var
  mDialog: TAtlasPatternDialog;
begin
  mDialog := TAtlasPatternDialog.CreateDialog(nil, Session, Actions);
  try
    mDialog.HandleNeeded;
    mDialog.Fill;
    mDialog.CopyButton.Click;
    Assert.IsTrue(Pos('catch-all-without-raise', FCopied) > 0, FCopied);
    Assert.IsTrue(Pos('shape=result|access=file-read', FCopied) > 0, FCopied);
    Assert.AreEqual(0, Pos('Source/A.pas', FCopied), 'keine Pfade im Issue-Text');
    Assert.IsTrue(mDialog.StatusLabel.Caption <> '', 'Meldung in der Statuszeile');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasPatternDialogTests.ReportPassesTheSelectedGroup;
var
  mDialog: TAtlasPatternDialog;
begin
  mDialog := TAtlasPatternDialog.CreateDialog(nil, Session, Actions);
  try
    mDialog.HandleNeeded;
    mDialog.Fill;
    mDialog.GroupList.ItemIndex := 1;
    mDialog.GroupList.OnClick(mDialog.GroupList);
    mDialog.ReportButton.Click;
    Assert.AreEqual('call=Pos|arg=2', FReported);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasPatternDialogTests.ButtonsAreDisabledWithoutActionsOrGroups;
var
  mDialog: TAtlasPatternDialog;
begin
  mDialog := TAtlasPatternDialog.CreateDialog(nil, Session, Default(TAtlasPatternActions));
  try
    mDialog.HandleNeeded;
    mDialog.Fill;
    Assert.IsFalse(mDialog.ApplyButton.Enabled);
    Assert.IsFalse(mDialog.CopyButton.Enabled);
    Assert.IsFalse(mDialog.ReportButton.Enabled, 'ohne Aktion kein Knopf, etwa bei ausgeschaltetem Fehlalarm melden');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasPatternDialogTests.NoGroupsSaysSo;
var
  mSession: TAtlasPatternSession;
  mDialog: TAtlasPatternDialog;
begin
  mSession := Session;
  mSession.Found := Default(TAtlasPatternResult);
  mSession.Found.Files := 4;
  mSession.Found.MinSize := 10;
  mDialog := TAtlasPatternDialog.CreateDialog(nil, mSession, Actions);
  try
    mDialog.HandleNeeded;
    mDialog.Fill;
    Assert.AreEqual(0, Integer(mDialog.GroupList.Items.Count));
    Assert.AreEqual('Keine Gruppe gefunden.', Trim(mDialog.DetailMemo.Lines.Text));
    Assert.IsTrue(Pos('Keine Gruppe ab 10 Fällen in 4 Dateien', mDialog.InfoLabel.Caption) > 0,
      mDialog.InfoLabel.Caption);
    Assert.IsFalse(mDialog.ApplyButton.Enabled);
    Assert.IsFalse(mDialog.CopyButton.Enabled);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasPatternDialogTests.SmokeRealizesWindows;
var
  mDialog: TAtlasPatternDialog;
begin
  mDialog := TAtlasPatternDialog.CreateDialog(nil, Session, Actions);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
  finally
    mDialog.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPatternDialogTests);

end.
