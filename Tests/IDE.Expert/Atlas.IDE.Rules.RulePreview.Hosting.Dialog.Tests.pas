unit Atlas.IDE.Rules.RulePreview.Hosting.Dialog.Tests;

// Dialog „Folgen prüfen“ (#2602): baut mit Fenstern, startet den Lauf erst beim Zeigen, zeigt den Stand des Laufs,
// sperrt „Einschalten“ bis zum Ende, springt per Doppelklick zur Stelle und löst den Lauf beim Freigeben.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasRulePreviewDialogTests = class
  public
    [Test]
    procedure BuildsWithWindowsAndStartsRunOnShow;
    [Test]
    procedure RunningOnlyAllowsCancel;
    [Test]
    procedure DoneAllowsEnableAndListsSamples;
    [Test]
    procedure ChoiceFollowsTheButton;
    [Test]
    procedure DoubleClickOpensTheSample;
    [Test]
    procedure NoProjectStillAllowsEnable;
    [Test]
    procedure FreeingDetachesTheRun;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Controls,
  Atlas.Tests.DialogSmoke,
  Atlas.IDE.Rules.RulePreview.Contract,
  Atlas.IDE.Rules.RulePreview.Hosting.Dialog;

type
  /// <summary>Lauf mit festem Stand: zählt Start, Abbruch und Sprünge.</summary>
  TFakeRun = class(TInterfacedObject, IAtlasRulePreviewRun)
  private
    FOutcome: TAtlasRulePreviewResult;
    FOnChanged: TProc;
  public
    Started: Integer;
    Cancelled: Integer;
    Opened: TArray<TAtlasRulePreviewSample>;
    function GetRule: string;
    function GetOutcome: TAtlasRulePreviewResult;
    function GetOnChanged: TProc;
    procedure SetOnChanged(const AValue: TProc);
    procedure Start;
    procedure Cancel;
    procedure Open(const ASample: TAtlasRulePreviewSample);
    procedure SetOutcome(const AOutcome: TAtlasRulePreviewResult);
  end;

function TFakeRun.GetRule: string;
begin
  Result := 'metric-method-length';
end;

function TFakeRun.GetOutcome: TAtlasRulePreviewResult;
begin
  Result := FOutcome;
end;

function TFakeRun.GetOnChanged: TProc;
begin
  Result := FOnChanged;
end;

procedure TFakeRun.SetOnChanged(const AValue: TProc);
begin
  FOnChanged := AValue;
end;

procedure TFakeRun.Start;
begin
  Inc(Started);
end;

procedure TFakeRun.Cancel;
begin
  Inc(Cancelled);
end;

procedure TFakeRun.Open(const ASample: TAtlasRulePreviewSample);
begin
  Opened := Opened + TArray<TAtlasRulePreviewSample>.Create(ASample);
end;

procedure TFakeRun.SetOutcome(const AOutcome: TAtlasRulePreviewResult);
begin
  FOutcome := AOutcome;
  if Assigned(FOnChanged) then
  begin
    FOnChanged();
  end;
end;

function DoneOutcome: TAtlasRulePreviewResult;
begin
  Result := Default(TAtlasRulePreviewResult);
  Result.State := TAtlasRulePreviewState.Done;
  Result.Total := 12;
  Result.Checked := 12;
  Result.Before.Findings := 2;
  Result.Before.Files := 1;
  Result.After.Findings := 5;
  Result.After.Files := 3;
  Result.Fixable := 1;
  SetLength(Result.Samples, 2);
  Result.Samples[0].FileName := 'C:\P\Unit1.pas';
  Result.Samples[0].Line := 3;
  Result.Samples[0].Character := 4;
  Result.Samples[0].Message := 'Zu lang';
  Result.Samples[1].FileName := 'C:\P\Unit2.pas';
  Result.Samples[1].Line := 9;
  Result.Samples[1].Message := 'Zu lang';
end;

{ TAtlasRulePreviewDialogTests }

procedure TAtlasRulePreviewDialogTests.BuildsWithWindowsAndStartsRunOnShow;
var
  mRun: TFakeRun;
  mIntf: IAtlasRulePreviewRun;
  mDialog: TAtlasRulePreviewDialog;
begin
  mRun := TFakeRun.Create;
  mIntf := mRun;
  mDialog := TAtlasRulePreviewDialog.CreateDialog(nil, mIntf);
  try
    Assert.AreEqual(0, mRun.Started, 'vor dem Zeigen kein Start');
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual(1, mRun.Started, 'Start beim Zeigen');
    Assert.IsTrue(mDialog.CancelButton.Cancel, 'Esc bricht ab');
    Assert.IsTrue(Assigned(mRun.GetOnChanged()), 'hört auf den Lauf');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasRulePreviewDialogTests.RunningOnlyAllowsCancel;
var
  mRun: TFakeRun;
  mIntf: IAtlasRulePreviewRun;
  mDialog: TAtlasRulePreviewDialog;
begin
  mRun := TFakeRun.Create;
  mIntf := mRun;
  mDialog := TAtlasRulePreviewDialog.CreateDialog(nil, mIntf);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.IsFalse(mDialog.EnableButton.Enabled);
    Assert.IsFalse(mDialog.BaselineButton.Enabled);
    Assert.IsTrue(mDialog.CancelButton.Enabled);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasRulePreviewDialogTests.DoneAllowsEnableAndListsSamples;
var
  mRun: TFakeRun;
  mIntf: IAtlasRulePreviewRun;
  mDialog: TAtlasRulePreviewDialog;
begin
  mRun := TFakeRun.Create;
  mIntf := mRun;
  mDialog := TAtlasRulePreviewDialog.CreateDialog(nil, mIntf);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mRun.SetOutcome(DoneOutcome);
    Assert.IsTrue(mDialog.EnableButton.Enabled);
    Assert.IsTrue(mDialog.BaselineButton.Enabled);
    Assert.AreEqual(2, Integer(mDialog.SamplesList.Items.Count));
    Assert.IsTrue(Pos('5', mDialog.InfoLabel.Caption) > 0, 'Zahl der Treffer');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasRulePreviewDialogTests.ChoiceFollowsTheButton;
var
  mRun: TFakeRun;
  mIntf: IAtlasRulePreviewRun;
  mDialog: TAtlasRulePreviewDialog;
begin
  mRun := TFakeRun.Create;
  mIntf := mRun;
  mDialog := TAtlasRulePreviewDialog.CreateDialog(nil, mIntf);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.AreEqual(Ord(TAtlasRulePreviewChoice.Cancel), Ord(mDialog.Choice), 'ohne Wahl: Abbrechen');
    mRun.SetOutcome(DoneOutcome);
    mDialog.BaselineButton.Click;
    Assert.AreEqual(Ord(TAtlasRulePreviewChoice.EnableWithBaseline), Ord(mDialog.Choice));
    Assert.AreEqual(Integer(mrOk), Integer(mDialog.ModalResult));
    mDialog.EnableButton.Click;
    Assert.AreEqual(Ord(TAtlasRulePreviewChoice.Enable), Ord(mDialog.Choice));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasRulePreviewDialogTests.DoubleClickOpensTheSample;
var
  mRun: TFakeRun;
  mIntf: IAtlasRulePreviewRun;
  mDialog: TAtlasRulePreviewDialog;
begin
  mRun := TFakeRun.Create;
  mIntf := mRun;
  mDialog := TAtlasRulePreviewDialog.CreateDialog(nil, mIntf);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mRun.SetOutcome(DoneOutcome);
    mDialog.SamplesList.ItemIndex := 1;
    mDialog.SamplesList.OnDblClick(mDialog.SamplesList);
    Assert.AreEqual(1, Integer(Length(mRun.Opened)));
    Assert.AreEqual('C:\P\Unit2.pas', mRun.Opened[0].FileName);
    Assert.AreEqual(9, mRun.Opened[0].Line);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasRulePreviewDialogTests.NoProjectStillAllowsEnable;
var
  mRun: TFakeRun;
  mIntf: IAtlasRulePreviewRun;
  mDialog: TAtlasRulePreviewDialog;
  mOutcome: TAtlasRulePreviewResult;
begin
  mRun := TFakeRun.Create;
  mIntf := mRun;
  mDialog := TAtlasRulePreviewDialog.CreateDialog(nil, mIntf);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mOutcome := Default(TAtlasRulePreviewResult);
    mOutcome.State := TAtlasRulePreviewState.NoProject;
    mRun.SetOutcome(mOutcome);
    Assert.IsTrue(mDialog.EnableButton.Enabled, 'Einschalten bleibt möglich');
    Assert.IsFalse(mDialog.BaselineButton.Enabled, 'ohne Projekt keine Baseline');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasRulePreviewDialogTests.FreeingDetachesTheRun;
var
  mRun: TFakeRun;
  mIntf: IAtlasRulePreviewRun;
  mDialog: TAtlasRulePreviewDialog;
begin
  mRun := TFakeRun.Create;
  mIntf := mRun;
  mDialog := TAtlasRulePreviewDialog.CreateDialog(nil, mIntf);
  TAtlasDialogSmoke.Realize(mDialog);
  mDialog.Free;
  Assert.IsFalse(Assigned(mRun.GetOnChanged()), 'eine späte Antwort erreicht den Dialog nicht mehr');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRulePreviewDialogTests);

end.
