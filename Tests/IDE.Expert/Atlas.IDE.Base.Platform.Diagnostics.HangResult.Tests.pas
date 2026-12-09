unit Atlas.IDE.Base.Platform.Diagnostics.HangResult.Tests;

// Fenster mit dem Ergebnis von „Auswerten“ (#3636): zeigt den Text der Auswertung oder, ohne Auswertung, den Grund;
// die Issues der bekannten Ursachen stehen als Links über dem Text, ein Klick öffnet nur die Adresse des Issues über
// den Aufrufer; „Kopieren“ legt den Text in die Zwischenablage.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasHangResultDialogTests = class
  public
    [Test]
    procedure ShownTextIsTheAnalysis;
    [Test]
    procedure ShownTextIsTheProblemWithoutAnalysis;
    [Test]
    procedure IssueUrlPointsToTheIssuePage;
    [Test]
    procedure DialogShowsTextAndOneLinkPerIssue;
    [Test]
    procedure WithoutIssuesThereAreNoLinks;
    [Test]
    procedure ClickOpensOnlyTheAddressOfTheIssue;
    [Test]
    procedure CopyPutsTheTextIntoTheClipboard;
    [Test]
    procedure ProblemIsShownInTheMemo;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Vcl.Controls,
  Vcl.Clipbrd,
  Vcl.StdCtrls,
  Atlas.IDE.Base.Platform.Diagnostics.HangAnalysis,
  Atlas.IDE.Base.Platform.Diagnostics.HangResult,
  Atlas.Plugin.Diagnostics.Strings;

function Outcome(const AText: string; const AIssues: TArray<Integer>; const AProblem: string): TAtlasHangOutcome;
begin
  Result := Default(TAtlasHangOutcome);
  Result.Text := AText;
  Result.Issues := AIssues;
  Result.Problem := AProblem;
end;

{ TAtlasHangResultDialogTests }

procedure TAtlasHangResultDialogTests.ShownTextIsTheAnalysis;
begin
  Assert.AreEqual('Auswertung', TAtlasHangResultDialog.ShownText(Outcome('Auswertung', nil, '')));
end;

procedure TAtlasHangResultDialogTests.ShownTextIsTheProblemWithoutAnalysis;
var
  mText: string;
begin
  mText := TAtlasHangResultDialog.ShownText(Outcome('', nil, 'no log'));
  Assert.AreEqual(TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.HangEvalNothing, ['no log']), mText);
  Assert.IsTrue(ContainsText(mText, 'no log'));
end;

procedure TAtlasHangResultDialogTests.IssueUrlPointsToTheIssuePage;
begin
  Assert.AreEqual('https://github.com/xKnockOut/Atlas-IDE-Expert/issues/3603',
    TAtlasHangResultDialog.IssueUrl(3603));
end;

procedure TAtlasHangResultDialogTests.DialogShowsTextAndOneLinkPerIssue;
var
  mDialog: TAtlasHangResultDialog;
begin
  mDialog := TAtlasHangResultDialog.CreateResult(nil, Outcome('Zeile 1' + sLineBreak + 'Zeile 2',
    TArray<Integer>.Create(3603, 2604), ''), nil);
  try
    Assert.AreEqual(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.HangEvalTitle), mDialog.Caption);
    Assert.IsTrue(mDialog.Memo.ReadOnly, 'der Text wird nur gelesen');
    Assert.AreEqual(2, Integer(mDialog.Memo.Lines.Count));
    Assert.AreEqual('Zeile 1', mDialog.Memo.Lines[0]);
    Assert.AreEqual(2, mDialog.LinkCount);
    Assert.AreEqual('#3603', mDialog.LinkAt(0).Caption);
    Assert.AreEqual('#2604', mDialog.LinkAt(1).Caption);
    Assert.AreEqual(TAtlasHangResultDialog.IssueUrl(3603), mDialog.LinkAt(0).Hint, 'die Adresse steht im Hinweis');
    Assert.AreEqual(Integer(crHandPoint), Integer(mDialog.LinkAt(0).Cursor));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasHangResultDialogTests.WithoutIssuesThereAreNoLinks;
var
  mDialog: TAtlasHangResultDialog;
begin
  mDialog := TAtlasHangResultDialog.CreateResult(nil, Outcome('Text', nil, ''), nil);
  try
    Assert.AreEqual(0, mDialog.LinkCount);
    Assert.AreEqual('Text', mDialog.Memo.Lines.Text.TrimRight);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasHangResultDialogTests.ClickOpensOnlyTheAddressOfTheIssue;
var
  mDialog: TAtlasHangResultDialog;
  mOpened: TArray<string>;
begin
  mDialog := TAtlasHangResultDialog.CreateResult(nil, Outcome('Text', TArray<Integer>.Create(3603, 2604), ''),
    procedure(AUrl: string)
    begin
      mOpened := mOpened + [AUrl];
    end);
  try
    Assert.AreEqual(0, Integer(Length(mOpened)), 'von selbst öffnet sich nichts');
    mDialog.LinkAt(1).OnClick(mDialog.LinkAt(1));
    Assert.AreEqual(1, Integer(Length(mOpened)));
    Assert.AreEqual(TAtlasHangResultDialog.IssueUrl(2604), mOpened[0]);
    mDialog.OpenIssue(3603);
    Assert.AreEqual(TAtlasHangResultDialog.IssueUrl(3603), mOpened[1]);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasHangResultDialogTests.CopyPutsTheTextIntoTheClipboard;
var
  mDialog: TAtlasHangResultDialog;
begin
  mDialog := TAtlasHangResultDialog.CreateResult(nil, Outcome('Kopierter Text', nil, ''), nil);
  try
    mDialog.CopyText;
    Assert.AreEqual('Kopierter Text', Clipboard.AsText);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasHangResultDialogTests.ProblemIsShownInTheMemo;
var
  mDialog: TAtlasHangResultDialog;
begin
  mDialog := TAtlasHangResultDialog.CreateResult(nil, Outcome('', nil, 'no log'), nil);
  try
    Assert.IsTrue(ContainsText(mDialog.Memo.Lines.Text, 'no log'));
    Assert.AreEqual(0, mDialog.LinkCount);
  finally
    mDialog.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasHangResultDialogTests);

end.
