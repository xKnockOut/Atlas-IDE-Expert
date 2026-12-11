unit Atlas.IDE.Build.Tasks.Hosting.SetupDialog.Tests;

// Dialog „Projektaufgaben einrichten“ (#2298): Er baut sich mit allen Steuerelementen, zeigt je Kandidat Befehl,
// Gruppe, Muster und Hinweis mit den Vorab-Haken, und Knopf-Aufschrift, Haken „vor dem Build“ und Vorschau folgen
// der Auswahl.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Build.Tasks.Setup.Fakes;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTaskSetupDialogTests = class
  private
    FFake: TAtlasTaskSetupFake;
    FRoot: string;
    FLanguage: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure BuildsWithAllControls;
    [Test]
    procedure UncheckingUpdatesButtonAndPreview;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Tests.DialogSmoke,
  Atlas.IDE.Build.Tasks.Setup.Contract,
  Atlas.IDE.Build.Tasks.Setup.Flow,
  Atlas.IDE.Build.Tasks.Setup.Model,
  Atlas.IDE.Build.Tasks.Setup.Texts,
  Atlas.IDE.Build.Tasks.Hosting.SetupDialog;

procedure TAtlasTaskSetupDialogTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FFake := TAtlasTaskSetupFake.Create;
  FRoot := TAtlasTaskSetupFake.Root('atlas');
  FFake.Add(TAtlasTaskSetupFake.Path(FRoot, 'Tools/Check-A.ps1'), '');
  FFake.Add(TAtlasTaskSetupFake.Path(FRoot, 'Tools/Check-B.ps1'), 'param([Parameter(Mandatory)]$X)');
  FFake.Add(TAtlasTaskSetupFake.Path(FRoot, 'Tools/Test-C.py'), '');
  FFake.Add(TAtlasTaskSetupFake.Path(FRoot, 'Tools/Update-D.ps1'), '');
end;

procedure TAtlasTaskSetupDialogTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
  FreeAndNil(FFake);
  FRoot := '';
end;

procedure TAtlasTaskSetupDialogTests.BuildsWithAllControls;
var
  mPlan: TAtlasTaskSetupPlan;
  mModel: IAtlasTaskSetupModel;
  mDialog: TAtlasTaskSetupDialog;
begin
  mPlan := TAtlasTaskSetup.Scan(TAtlasTaskSetupFake.Path(FRoot, 'App.dproj'), '', nil, FFake.Files);
  mModel := TAtlasTaskSetupModel.Create(mPlan);
  mDialog := TAtlasTaskSetupDialog.CreateDialog(nil, mModel, TAtlasTaskSetupTexts.ForDialog(mPlan.Targets),
    'Projektaufgaben einrichten', 'Gefunden in Tools/ (4)');
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual('Projektaufgaben einrichten', mDialog.Caption);
    Assert.AreEqual(4, Integer(mDialog.List.Items.Count));
    Assert.AreEqual('pwsh Tools/Check-A.ps1', mDialog.List.Items[0].Caption);
    Assert.AreEqual('check', mDialog.List.Items[0].SubItems[0]);
    Assert.AreEqual('pwsh', mDialog.List.Items[0].SubItems[1]);
    Assert.IsTrue(mDialog.List.Items[0].Checked, 'Prüfung ohne Pflichtparameter vorab angehakt');
    Assert.IsFalse(mDialog.List.Items[1].Checked, 'Pflichtparameter: nicht vorab');
    Assert.AreEqual('braucht Parameter', mDialog.List.Items[1].SubItems[2]);
    Assert.IsFalse(mDialog.List.Items[3].Checked, 'Gruppe other: nicht vorab');
    Assert.AreEqual('2 Aufgaben anlegen', mDialog.ApplyButton.Caption);
    Assert.IsTrue(mDialog.ApplyButton.Enabled);
    Assert.AreEqual('Vorschau JSON', mDialog.PreviewButton.Caption);
    Assert.IsFalse(mDialog.PreviewMemo.Visible);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTaskSetupDialogTests.UncheckingUpdatesButtonAndPreview;
var
  mPlan: TAtlasTaskSetupPlan;
  mModel: IAtlasTaskSetupModel;
  mDialog: TAtlasTaskSetupDialog;
begin
  mPlan := TAtlasTaskSetup.Scan(TAtlasTaskSetupFake.Path(FRoot, 'App.dproj'), '', nil, FFake.Files);
  mModel := TAtlasTaskSetupModel.Create(mPlan);
  mDialog := TAtlasTaskSetupDialog.CreateDialog(nil, mModel, TAtlasTaskSetupTexts.ForDialog(mPlan.Targets),
    'Projektaufgaben einrichten', 'Gefunden in Tools/ (4)');
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.PreviewButton.Click;
    Assert.IsTrue(mDialog.PreviewMemo.Visible);
    Assert.AreEqual('Vorschau ausblenden', mDialog.PreviewButton.Caption);
    Assert.IsTrue(Pos('"name": "Check-A"', mDialog.PreviewMemo.Lines.Text) > 0);
    mDialog.List.Items[0].Checked := False;
    Assert.IsFalse(mModel.Checked(0));
    Assert.AreEqual('1 Aufgabe anlegen', mDialog.ApplyButton.Caption);
    mDialog.List.Items[2].Checked := False;
    Assert.IsFalse(mDialog.ApplyButton.Enabled, 'ohne Auswahl nichts anzulegen');
    Assert.IsTrue(Pos('"name"', mDialog.PreviewMemo.Lines.Text) = 0);
  finally
    mDialog.Free;
  end;
end;

end.
