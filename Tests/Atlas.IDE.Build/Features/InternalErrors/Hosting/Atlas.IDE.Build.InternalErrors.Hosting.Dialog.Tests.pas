unit Atlas.IDE.Build.InternalErrors.Hosting.Dialog.Tests;

// Dialog „Interner Compilerfehler“ (#566): entsteht mit kleinster Eingabe und bekommt Fenster für sich und alle
// Steuerelemente (TAtlasDialogSmoke), zeigt je Schritt einen Knopf in der Reihenfolge der Vorgabe, trägt am zuletzt
// erfolgreichen den Zusatz, nennt die Unit, lässt den Schritt „DCUs löschen“ ohne bekannte Unit nicht zu und schließt mit
// Ok, wenn ein Schritt oder der Fehlerbericht gewählt ist.

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  Atlas.Plugin.Build.Contract.InternalError;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasInternalDialogTests = class
  private
    function Error(const AFileName, AUnit: string; AKind: TAtlasInternalErrorKind): TAtlasInternalError;
    function Order: TArray<TAtlasFixStep>;
  public
    [Test]
    procedure BuildsWithWindowAndOneButtonPerStep;
    [Test]
    procedure ButtonsFollowTheGivenOrderAndTheLastHelpedOneCarriesTheNote;
    [Test]
    procedure NoteNamesTheUnitAndTheKind;
    [Test]
    procedure StepOneNeedsAKnownUnit;
    [Test]
    procedure PressedStepClosesWithOkAndNamesTheStep;
    [Test]
    procedure PressedReportClosesWithoutAStep;
    [Test]
    procedure WithoutPressNothingIsChosen;
  end;

implementation

uses
  System.UITypes,
  Atlas.Plugin.Build.InternalError,
  Atlas.IDE.Build.InternalErrors.Hosting.Dialog,
  Atlas.IDE.Build.InternalErrors.Hosting.Texts,
  Atlas.Tests.DialogSmoke;

{ TAtlasInternalDialogTests }

function TAtlasInternalDialogTests.Error(const AFileName, AUnit: string;
  AKind: TAtlasInternalErrorKind): TAtlasInternalError;
begin
  Result := Default(TAtlasInternalError);
  Result.Kind := AKind;
  Result.Code := 'F2084';
  Result.Text := 'Internal Error: URW1175';
  Result.FileName := AFileName;
  Result.UnitName := AUnit;
end;

function TAtlasInternalDialogTests.Order: TArray<TAtlasFixStep>;
begin
  Result := TArray<TAtlasFixStep>.Create(TAtlasFixStep.DeleteDcus, TAtlasFixStep.CleanBuild,
    TAtlasFixStep.RestartIde);
end;

procedure TAtlasInternalDialogTests.BuildsWithWindowAndOneButtonPerStep;
var
  mDialog: TAtlasInternalDialog;
begin
  mDialog := TAtlasInternalDialog.CreateDialog(nil, Error('C:\P\Main.pas', 'Main', TAtlasInternalErrorKind.Internal),
    Order, False, TAtlasFixStep.DeleteDcus);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual(3, mDialog.StepCount);
    Assert.IsFalse(mDialog.HasChoice, 'ohne Wahl kein Schritt');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasInternalDialogTests.ButtonsFollowTheGivenOrderAndTheLastHelpedOneCarriesTheNote;
var
  mDialog: TAtlasInternalDialog;
  mSteps: TArray<TAtlasFixStep>;
  mNote: string;
begin
  mSteps := TAtlasInternalErrors.Steps(True, TAtlasFixStep.RestartIde);
  mDialog := TAtlasInternalDialog.CreateDialog(nil, Error('C:\P\Main.pas', 'Main', TAtlasInternalErrorKind.Internal),
    mSteps, True, TAtlasFixStep.RestartIde);
  try
    mNote := TAtlasInternalStrings.Text(TAtlasInternalTextId.LastHelped);
    Assert.AreEqual(Ord(TAtlasFixStep.RestartIde), Ord(mDialog.StepAt(0)));
    Assert.AreEqual(Ord(TAtlasFixStep.DeleteDcus), Ord(mDialog.StepAt(1)));
    Assert.AreEqual(Ord(TAtlasFixStep.CleanBuild), Ord(mDialog.StepAt(2)));
    Assert.IsTrue(Pos(mNote, mDialog.CaptionAt(0)) > 0, 'der Schritt, der zuletzt half, trägt den Zusatz');
    Assert.AreEqual(0, Pos(mNote, mDialog.CaptionAt(1)));
    Assert.AreEqual(0, Pos(mNote, mDialog.CaptionAt(2)));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasInternalDialogTests.NoteNamesTheUnitAndTheKind;
var
  mDialog: TAtlasInternalDialog;
begin
  mDialog := TAtlasInternalDialog.CreateDialog(nil, Error('C:\P\Main.pas', 'Main', TAtlasInternalErrorKind.Internal),
    Order, False, TAtlasFixStep.DeleteDcus);
  try
    Assert.IsTrue(Pos('URW1175', mDialog.NoteText) > 0, 'die Meldung des Compilers');
    Assert.IsTrue(Pos('Main', mDialog.NoteText) > 0, 'die betroffene Unit');
    Assert.IsTrue(Pos('Main', mDialog.CaptionAt(0)) > 0, 'die Unit im Knopf des ersten Schritts');
  finally
    mDialog.Free;
  end;
  mDialog := TAtlasInternalDialog.CreateDialog(nil, Error('C:\P\Big.pas', 'Big', TAtlasInternalErrorKind.OutOfMemory),
    Order, False, TAtlasFixStep.DeleteDcus);
  try
    Assert.AreEqual(TAtlasInternalStrings.Fmt(TAtlasInternalTextId.NoteMemory, ['Internal Error: URW1175']) + ' ' +
      TAtlasInternalStrings.Fmt(TAtlasInternalTextId.NoteUnit, ['Big']), mDialog.NoteText);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasInternalDialogTests.StepOneNeedsAKnownUnit;
var
  mDialog: TAtlasInternalDialog;
begin
  mDialog := TAtlasInternalDialog.CreateDialog(nil, Error('', '', TAtlasInternalErrorKind.Internal), Order, False,
    TAtlasFixStep.DeleteDcus);
  try
    Assert.IsFalse(mDialog.StepEnabled(0), 'ohne Unit lässt sich „DCUs löschen“ nicht wählen');
    Assert.IsTrue(mDialog.StepEnabled(1));
    Assert.IsTrue(mDialog.StepEnabled(2));
    mDialog.PressStep(0);
    Assert.IsFalse(mDialog.HasChoice);
    Assert.AreEqual(Ord(mrNone), Ord(mDialog.ModalResult));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasInternalDialogTests.PressedStepClosesWithOkAndNamesTheStep;
var
  mDialog: TAtlasInternalDialog;
begin
  mDialog := TAtlasInternalDialog.CreateDialog(nil, Error('C:\P\Main.pas', 'Main', TAtlasInternalErrorKind.Internal),
    Order, False, TAtlasFixStep.DeleteDcus);
  try
    mDialog.PressStep(1);
    Assert.IsTrue(mDialog.HasChoice);
    Assert.AreEqual(Ord(TAtlasFixStep.CleanBuild), Ord(mDialog.Chosen));
    Assert.AreEqual(Ord(mrOk), Ord(mDialog.ModalResult));
    Assert.IsFalse(mDialog.ReportWanted);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasInternalDialogTests.PressedReportClosesWithoutAStep;
var
  mDialog: TAtlasInternalDialog;
begin
  mDialog := TAtlasInternalDialog.CreateDialog(nil, Error('C:\P\Main.pas', 'Main', TAtlasInternalErrorKind.Internal),
    Order, False, TAtlasFixStep.DeleteDcus);
  try
    mDialog.PressReport;
    Assert.IsTrue(mDialog.ReportWanted);
    Assert.IsFalse(mDialog.HasChoice);
    Assert.AreEqual(Ord(mrOk), Ord(mDialog.ModalResult));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasInternalDialogTests.WithoutPressNothingIsChosen;
var
  mDialog: TAtlasInternalDialog;
begin
  mDialog := TAtlasInternalDialog.CreateDialog(nil, Error('C:\P\Main.pas', 'Main', TAtlasInternalErrorKind.Internal),
    nil, False, TAtlasFixStep.DeleteDcus);
  try
    Assert.AreEqual(0, mDialog.StepCount);
    mDialog.PressStep(0);
    mDialog.PressStep(-1);
    Assert.IsFalse(mDialog.HasChoice);
    Assert.IsFalse(mDialog.ReportWanted);
  finally
    mDialog.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasInternalDialogTests);

end.
