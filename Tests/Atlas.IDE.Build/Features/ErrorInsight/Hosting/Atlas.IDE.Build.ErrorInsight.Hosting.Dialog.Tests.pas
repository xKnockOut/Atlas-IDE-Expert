unit Atlas.IDE.Build.ErrorInsight.Hosting.Dialog.Tests;

// Dialog „Error Insight: Fehler, die der Compiler nicht bestätigt“ (#567): entsteht mit kleinster Eingabe und bekommt
// Fenster für sich und alle Steuerelemente (TAtlasDialogSmoke), zeigt je Fehler eine Zeile, springt nur zu einer
// gewählten Stelle, nennt je Anlass die passende Erklärung und schaltet Error Insight über den Dienst um.

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  Atlas.IDE.Build.ErrorInsight.Contract.Verdict,
  Atlas.IDE.Build.ErrorInsight.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasInsightDialogTests = class
  private
    FInsightOn: Boolean;
    FSwitchResult: Boolean;
    FSwitchCalls: Integer;
    function Insight(const AFileName: string; ALine: Integer; const AText: string): TAtlasInsightError;
    function Errors: TArray<TAtlasInsightError>;
    /// <summary>Dienste ohne IDE: Error Insight an bzw. aus nach FInsightOn, Schalten zählt mit.</summary>
    function Services: TAtlasErrorInsightServices;
  public
    [Setup]
    procedure Setup;
    [Test]
    procedure BuildsWithWindowAndOneRowPerError;
    [Test]
    procedure BuildsWithoutAnyServiceAndErrors;
    [Test]
    procedure JumpNeedsASelectedRow;
    [Test]
    procedure JumpClosesWithOkAndNamesThePlace;
    [Test]
    procedure SortedListStillJumpsToTheChosenError;
    [Test]
    procedure NoteFollowsTheMode;
    [Test]
    procedure NoteSaysSoWhenInsightIsOff;
    [Test]
    procedure SwitchTurnsInsightOffAndOnAgain;
    [Test]
    procedure FailedSwitchKeepsTheCaptionAndWarns;
  end;

implementation

uses
  System.UITypes,
  Atlas.Vcl.Controls.ListView,
  Atlas.IDE.Build.ErrorInsight.Hosting.Dialog,
  Atlas.IDE.Build.ErrorInsight.Hosting.Texts,
  Atlas.Tests.DialogSmoke;

{ TAtlasInsightDialogTests }

procedure TAtlasInsightDialogTests.Setup;
begin
  FInsightOn := True;
  FSwitchResult := True;
  FSwitchCalls := 0;
end;

function TAtlasInsightDialogTests.Insight(const AFileName: string; ALine: Integer;
  const AText: string): TAtlasInsightError;
begin
  Result := Default(TAtlasInsightError);
  Result.FileName := AFileName;
  Result.Line := ALine;
  Result.Column := 3;
  Result.Text := AText;
end;

function TAtlasInsightDialogTests.Errors: TArray<TAtlasInsightError>;
begin
  Result := [Insight('C:\P\A.pas', 12, 'Undeklarierter Bezeichner: ''X'''),
    Insight('C:\P\B.pas', 40, 'Inkompatible Typen')];
end;

function TAtlasInsightDialogTests.Services: TAtlasErrorInsightServices;
begin
  Result := Default(TAtlasErrorInsightServices);
  Result.InsightOn :=
    function: Boolean
    begin
      Result := FInsightOn;
    end;
  Result.SetInsight :=
    function(AEnabled: Boolean): Boolean
    begin
      Inc(FSwitchCalls);
      Result := FSwitchResult;
      if FSwitchResult then
      begin
        FInsightOn := AEnabled;
      end;
    end;
end;

procedure TAtlasInsightDialogTests.BuildsWithWindowAndOneRowPerError;
var
  mDialog: TAtlasInsightDialog;
  mServices: TAtlasErrorInsightServices;
begin
  mServices := Services;
  mDialog := TAtlasInsightDialog.CreateDialog(nil, Errors, mServices, TAtlasInsightMode.List);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual(2, Integer(mDialog.Count));
    Assert.IsFalse(mDialog.HasJump, 'ohne Wahl kein Sprung');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasInsightDialogTests.BuildsWithoutAnyServiceAndErrors;
var
  mDialog: TAtlasInsightDialog;
  mServices: TAtlasErrorInsightServices;
begin
  mServices := Default(TAtlasErrorInsightServices);
  mDialog := TAtlasInsightDialog.CreateDialog(nil, nil, mServices, TAtlasInsightMode.Unreadable);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual(0, Integer(mDialog.Count));
    // Ohne Dienst bleibt der Schalter ohne Wirkung und der Dialog heil.
    mDialog.PressSwitch;
    Assert.AreEqual(TAtlasInsightStrings.Text(TAtlasInsightTextId.SwitchOff), mDialog.SwitchCaption);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasInsightDialogTests.JumpNeedsASelectedRow;
var
  mDialog: TAtlasInsightDialog;
  mServices: TAtlasErrorInsightServices;
begin
  mServices := Services;
  mDialog := TAtlasInsightDialog.CreateDialog(nil, Errors, mServices, TAtlasInsightMode.List);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.PressJump;
    Assert.IsFalse(mDialog.HasJump);
    Assert.AreEqual(Ord(mrNone), Ord(mDialog.ModalResult));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasInsightDialogTests.JumpClosesWithOkAndNamesThePlace;
var
  mDialog: TAtlasInsightDialog;
  mServices: TAtlasErrorInsightServices;
begin
  mServices := Services;
  mDialog := TAtlasInsightDialog.CreateDialog(nil, Errors, mServices, TAtlasInsightMode.List);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.SelectRow(1);
    mDialog.PressJump;
    Assert.IsTrue(mDialog.HasJump);
    Assert.AreEqual(Ord(mrOk), Ord(mDialog.ModalResult));
    Assert.AreEqual('C:\P\B.pas', mDialog.JumpTarget.FileName);
    Assert.AreEqual(40, mDialog.JumpTarget.Line);
    Assert.AreEqual(3, mDialog.JumpTarget.Column);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasInsightDialogTests.SortedListStillJumpsToTheChosenError;
var
  mDialog: TAtlasInsightDialog;
  mServices: TAtlasErrorInsightServices;
begin
  // #3878: Nach Klick auf den Spaltenkopf steht B.pas oben; die Zeile bleibt ihrem Fehler zugeordnet.
  mServices := Services;
  mDialog := TAtlasInsightDialog.CreateDialog(nil, Errors, mServices, TAtlasInsightMode.List);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.IsTrue(mDialog.List.Sortable);
    mDialog.List.SortBy(0, True);
    Assert.AreEqual('B.pas', mDialog.List.Items[0].Caption, 'absteigend');
    mDialog.SelectRow(0);
    Assert.AreEqual('A.pas', mDialog.List.Selected.Caption, 'Zeile der Daten');
    mDialog.PressJump;
    Assert.AreEqual('C:\P\A.pas', mDialog.JumpTarget.FileName);
    Assert.AreEqual(12, mDialog.JumpTarget.Line);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasInsightDialogTests.NoteFollowsTheMode;
var
  mDialog: TAtlasInsightDialog;
  mServices: TAtlasErrorInsightServices;
begin
  mServices := Services;
  mDialog := TAtlasInsightDialog.CreateDialog(nil, Errors, mServices, TAtlasInsightMode.Offer);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.AreEqual(TAtlasInsightStrings.Text(TAtlasInsightTextId.NoteOffer), mDialog.NoteText);
  finally
    mDialog.Free;
  end;
  mDialog := TAtlasInsightDialog.CreateDialog(nil, nil, mServices, TAtlasInsightMode.Unreadable);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.AreEqual(TAtlasInsightStrings.Text(TAtlasInsightTextId.NoteUnreadable), mDialog.NoteText);
  finally
    mDialog.Free;
  end;
  mDialog := TAtlasInsightDialog.CreateDialog(nil, nil, mServices, TAtlasInsightMode.List);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.AreEqual(TAtlasInsightStrings.Text(TAtlasInsightTextId.NoteEmpty), mDialog.NoteText);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasInsightDialogTests.NoteSaysSoWhenInsightIsOff;
var
  mDialog: TAtlasInsightDialog;
  mServices: TAtlasErrorInsightServices;
begin
  FInsightOn := False;
  mServices := Services;
  mDialog := TAtlasInsightDialog.CreateDialog(nil, Errors, mServices, TAtlasInsightMode.List);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.AreEqual(TAtlasInsightStrings.Text(TAtlasInsightTextId.NoteIsOff), mDialog.NoteText);
    Assert.AreEqual(TAtlasInsightStrings.Text(TAtlasInsightTextId.SwitchOn), mDialog.SwitchCaption);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasInsightDialogTests.SwitchTurnsInsightOffAndOnAgain;
var
  mDialog: TAtlasInsightDialog;
  mServices: TAtlasErrorInsightServices;
begin
  mServices := Services;
  mDialog := TAtlasInsightDialog.CreateDialog(nil, Errors, mServices, TAtlasInsightMode.List);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.AreEqual(TAtlasInsightStrings.Text(TAtlasInsightTextId.SwitchOff), mDialog.SwitchCaption);
    mDialog.PressSwitch;
    Assert.IsFalse(FInsightOn, 'Error Insight ist abgeschaltet');
    Assert.AreEqual(TAtlasInsightStrings.Text(TAtlasInsightTextId.SwitchOn), mDialog.SwitchCaption);
    mDialog.PressSwitch;
    Assert.IsTrue(FInsightOn, 'Error Insight ist wieder an');
    Assert.AreEqual(TAtlasInsightStrings.Text(TAtlasInsightTextId.SwitchOff), mDialog.SwitchCaption);
    Assert.AreEqual(2, FSwitchCalls);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasInsightDialogTests.FailedSwitchKeepsTheCaptionAndWarns;
var
  mDialog: TAtlasInsightDialog;
  mServices: TAtlasErrorInsightServices;
begin
  FSwitchResult := False;
  mServices := Services;
  mDialog := TAtlasInsightDialog.CreateDialog(nil, Errors, mServices, TAtlasInsightMode.List);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.PressSwitch;
    Assert.AreEqual(1, FSwitchCalls);
    Assert.IsTrue(FInsightOn, 'der Wert blieb, wie er war');
    Assert.AreEqual(TAtlasInsightStrings.Text(TAtlasInsightTextId.SwitchOff), mDialog.SwitchCaption);
  finally
    mDialog.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasInsightDialogTests);

end.
