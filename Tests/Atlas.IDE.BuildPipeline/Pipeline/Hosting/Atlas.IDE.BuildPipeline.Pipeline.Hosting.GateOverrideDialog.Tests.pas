unit Atlas.IDE.BuildPipeline.Pipeline.Hosting.GateOverrideDialog.Tests;

// Tests des Dialogs „Build blockiert“ (#2639): Titel und Befundarten, „Einmal trotzdem bauen“ erst mit Grund, die
// Antwort aus dem Ergebnis des Dialogs. Nur unter Delphi (VCL).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasGateOverrideDialogTests = class
  private
    FSaved: Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Titel, Befundarten und Hinweis stehen da, „Einmal trotzdem bauen“ ist noch gesperrt.</summary>
    [Test]
    procedure StartsWithTheFindingsAndLockedButton;
    /// <summary>Ein Grund mit Text gibt den Knopf frei und nimmt den Hinweis weg; nur Leerraum nicht.</summary>
    [Test]
    procedure ReasonUnlocksTheButton;
    /// <summary>Einmal bauen liefert den Grund ohne Leerraum außen, Befunde zeigen und Abbrechen keinen.</summary>
    [Test]
    procedure AnswerFollowsTheModalResult;
    /// <summary>Ohne Grund wird auch ein Ok nicht zu „einmal bauen“.</summary>
    [Test]
    procedure OkWithoutReasonCancels;
  end;

implementation

uses
  System.SysUtils,
  System.UITypes,
  Vcl.Controls,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.GateOverride,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.GateOverrideDialog;

function Ask: TAtlasGateOverrideAsk;
begin
  Result := Default(TAtlasGateOverrideAsk);
  Result.Source := TAtlasGateOverrideSource.Gate;
  Result.Project.FileName := 'C:\Projekte\Kasse.dproj';
  Result.Count := 3;
  Result.Kinds := [TAtlasProjectGateKind.Create('metric-method-length', 2),
    TAtlasProjectGateKind.Create('unused-uses', 1)];
end;

procedure TAtlasGateOverrideDialogTests.Setup;
begin
  FSaved := Ord(TAtlasStrings.Language);
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasGateOverrideDialogTests.TearDown;
begin
  TAtlasStrings.Language := TAtlasLanguage(FSaved);
end;

procedure TAtlasGateOverrideDialogTests.StartsWithTheFindingsAndLockedButton;
var
  mDialog: TAtlasGateOverrideDialog;
begin
  mDialog := TAtlasGateOverrideDialog.CreateDialog(nil, Ask);
  try
    Assert.AreEqual('Build blockiert · 3 Befund(e) vor dem Compile', mDialog.Caption);
    Assert.AreEqual('metric-method-length (2), unused-uses (1)', mDialog.KindsLabel.Caption);
    Assert.IsFalse(mDialog.BuildOnceButton.Enabled, 'ohne Grund gesperrt');
    Assert.AreNotEqual('', mDialog.NoteLabel.Caption, 'Hinweis, dass ein Grund nötig ist');
    Assert.IsTrue(mDialog.ShowFindingsButton.Enabled);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasGateOverrideDialogTests.ReasonUnlocksTheButton;
var
  mDialog: TAtlasGateOverrideDialog;
begin
  mDialog := TAtlasGateOverrideDialog.CreateDialog(nil, Ask);
  try
    mDialog.ReasonEdit.Text := '   ';
    Assert.IsFalse(mDialog.BuildOnceButton.Enabled, 'nur Leerraum zählt nicht');
    mDialog.ReasonEdit.Text := 'Probe für den Absturz beim Speichern';
    Assert.IsTrue(mDialog.BuildOnceButton.Enabled);
    Assert.AreEqual('', mDialog.NoteLabel.Caption, 'Hinweis weg');
    mDialog.ReasonEdit.Text := '';
    Assert.IsFalse(mDialog.BuildOnceButton.Enabled);
    Assert.AreNotEqual('', mDialog.NoteLabel.Caption);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasGateOverrideDialogTests.AnswerFollowsTheModalResult;
var
  mDialog: TAtlasGateOverrideDialog;
begin
  mDialog := TAtlasGateOverrideDialog.CreateDialog(nil, Ask);
  try
    mDialog.ReasonEdit.Text := '  Notfall  ';
    mDialog.ModalResult := mrOk;
    Assert.AreEqual(Ord(TAtlasGateOverrideChoice.BuildOnce), Ord(mDialog.Answer.Choice));
    Assert.AreEqual('Notfall', mDialog.Answer.Reason);
    mDialog.ModalResult := mrIgnore;
    Assert.AreEqual(Ord(TAtlasGateOverrideChoice.ShowFindings), Ord(mDialog.Answer.Choice));
    Assert.AreEqual('', mDialog.Answer.Reason);
    mDialog.ModalResult := mrCancel;
    Assert.AreEqual(Ord(TAtlasGateOverrideChoice.Cancel), Ord(mDialog.Answer.Choice));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasGateOverrideDialogTests.OkWithoutReasonCancels;
var
  mDialog: TAtlasGateOverrideDialog;
begin
  mDialog := TAtlasGateOverrideDialog.CreateDialog(nil, Ask);
  try
    mDialog.ModalResult := mrOk;
    Assert.AreEqual(Ord(TAtlasGateOverrideChoice.Cancel), Ord(mDialog.Answer.Choice));
  finally
    mDialog.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGateOverrideDialogTests);

end.
