unit Atlas.IDE.Build.Tasks.Hosting.SetupDialog.Tests;

// Dialog „Projektaufgaben einrichten“ (#2298): Er baut sich mit allen Steuerelementen, zeigt je Kandidat Befehl,
// Gruppe, Muster und Hinweis mit den Vorab-Haken, und Knopf-Aufschrift, Haken „vor dem Build“ und Vorschau folgen
// der Auswahl.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Build.Tasks.Contract.Setup,
  Atlas.IDE.Build.Tasks.Setup.Fakes;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTaskSetupDialogTests = class
  private
    FFake: TAtlasTaskSetupFake;
    FRoot: string;
    FLanguage: TAtlasLanguage;
    /// <summary>Einrichtung der Projektaufgaben, wie die Shell sie dem Dialog gibt.</summary>
    function NewSetup: IAtlasTaskSetup;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure BuildsWithAllControls;
    [Test]
    procedure UncheckingUpdatesButtonAndPreview;
    [Test]
    procedure NoteColumnFillsRestWidth;
    [Test]
    procedure NothingOverlapsAtMinimumSize;
    [Test]
    procedure NothingOverlapsAtMinimumSizeWith150Percent;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Graphics,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Atlas.Tests.DialogSmoke,
  Atlas.IDE.Build.Tasks.Providers.Setup,
  Atlas.IDE.Build.Tasks.Internals.Setup.Model,
  Atlas.IDE.Build.Tasks.Hosting.SetupTexts,
  Atlas.IDE.Build.Tasks.Hosting.SetupLayout,
  Atlas.IDE.Build.Tasks.Hosting.SetupDialog;

const
  // Fundzeile wie im Bericht: länger als das Fenster bei Mindestbreite.
  cLongFound = 'Gefunden in Tools/ (56) und .github/workflows/linux-server.yml (1) und ' +
    '.github/workflows/package-dependencies.yml (1) und .github/workflows/release.yml (2)';

function Overlaps(const A, B: TRect): Boolean;
begin
  // Berührende Kanten zählen nicht.
  Result := (A.Left < B.Right) and (B.Left < A.Right) and (A.Top < B.Bottom) and (B.Top < A.Bottom);
end;

/// <summary>Jedes sichtbare Kind von AParent liegt ganz in dessen Innenfläche, ist nicht leer und überlappt kein
/// Geschwister; in Panels (Zeilen, Gruppen, Knopfleiste) rekursiv.</summary>
procedure AssertLayout(AParent: TWinControl; const APath: string);
var
  mIndex, mOther: Integer;
  mControl: TControl;
  mRect: TRect;
  mName: string;
begin
  for mIndex := 0 to AParent.ControlCount - 1 do
  begin
    mControl := AParent.Controls[mIndex];
    if not mControl.Visible then
    begin
      Continue;
    end;
    mRect := mControl.BoundsRect;
    mName := APath + '/' + mControl.ClassName + '#' + IntToStr(mIndex);
    Assert.IsTrue((mRect.Width > 0) and (mRect.Height > 0), mName + ' ist leer');
    Assert.IsTrue((mRect.Left >= 0) and (mRect.Top >= 0) and (mRect.Right <= AParent.ClientWidth) and
      (mRect.Bottom <= AParent.ClientHeight), Format('%s (%d,%d,%d,%d) ragt aus %dx%d', [mName, mRect.Left, mRect.Top,
      mRect.Right, mRect.Bottom, AParent.ClientWidth, AParent.ClientHeight]));
    for mOther := mIndex + 1 to AParent.ControlCount - 1 do
    begin
      if AParent.Controls[mOther].Visible then
      begin
        Assert.IsFalse(Overlaps(mRect, AParent.Controls[mOther].BoundsRect),
          mName + ' überlappt ' + AParent.Controls[mOther].ClassName + '#' + IntToStr(mOther));
      end;
    end;
    if mControl is TCustomPanel then
    begin
      AssertLayout(TWinControl(mControl), mName);
    end;
  end;
end;

/// <summary>ADialog auf Mindestgröße bringen und das Layout prüfen, ohne und mit Vorschau.</summary>
procedure AssertMinimumLayout(ADialog: TAtlasTaskSetupDialog);
var
  mLineHeight: Integer;
begin
  ADialog.Width := ADialog.Constraints.MinWidth;
  ADialog.Height := ADialog.Constraints.MinHeight;
  // TConstraintSize ist ein Teilbereich: ohne Integer(...) E2532.
  Assert.AreEqual(Integer(ADialog.Constraints.MinWidth), ADialog.Width);
  AssertLayout(ADialog, 'ohne Vorschau');
  Assert.IsTrue(ADialog.List.Height >= TAtlasTaskSetupLayout.cListMinHeight - 1,
    'Liste behält ihre Mindesthöhe');
  mLineHeight := ADialog.Canvas.TextHeight('Ag');
  Assert.IsTrue(ADialog.Header.Height >= 2 * mLineHeight, 'lange Fundzeile bricht um');
  ADialog.PreviewButton.Click;
  ADialog.Height := ADialog.Constraints.MinHeight;
  AssertLayout(ADialog, 'mit Vorschau');
  Assert.IsTrue(ADialog.List.Height >= TAtlasTaskSetupLayout.cListMinHeight - 1,
    'Liste behält mit Vorschau ihre Mindesthöhe');
end;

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

function TAtlasTaskSetupDialogTests.NewSetup: IAtlasTaskSetup;
begin
  Result := TAtlasTaskSetup.Create;
end;

procedure TAtlasTaskSetupDialogTests.BuildsWithAllControls;
var
  mPlan: TAtlasTaskSetupPlan;
  mModel: IAtlasTaskSetupModel;
  mDialog: TAtlasTaskSetupDialog;
begin
  mPlan := NewSetup.Scan(TAtlasTaskSetupFake.Path(FRoot, 'App.dproj'), '', nil, FFake.Files);
  mModel := TAtlasTaskSetupModel.Create(mPlan);
  mDialog := TAtlasTaskSetupDialog.CreateDialog(nil, mModel, TAtlasTaskSetupTexts.ForDialog(mPlan.Targets, NewSetup),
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
  mPlan := NewSetup.Scan(TAtlasTaskSetupFake.Path(FRoot, 'App.dproj'), '', nil, FFake.Files);
  mModel := TAtlasTaskSetupModel.Create(mPlan);
  mDialog := TAtlasTaskSetupDialog.CreateDialog(nil, mModel, TAtlasTaskSetupTexts.ForDialog(mPlan.Targets, NewSetup),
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

procedure TAtlasTaskSetupDialogTests.NoteColumnFillsRestWidth;
var
  mPlan: TAtlasTaskSetupPlan;
  mModel: IAtlasTaskSetupModel;
  mDialog: TAtlasTaskSetupDialog;
  mIndex, mSum: Integer;
begin
  mPlan := NewSetup.Scan(TAtlasTaskSetupFake.Path(FRoot, 'App.dproj'), '', nil, FFake.Files);
  mModel := TAtlasTaskSetupModel.Create(mPlan);
  mDialog := TAtlasTaskSetupDialog.CreateDialog(nil, mModel, TAtlasTaskSetupTexts.ForDialog(mPlan.Targets, NewSetup),
    'Projektaufgaben einrichten', cLongFound);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.Width := mDialog.Width + mDialog.CurrentPPI;
    mDialog.List.FitColumns;
    mSum := 0;
    for mIndex := 0 to mDialog.List.Columns.Count - 1 do
    begin
      Inc(mSum, mDialog.List.Columns[mIndex].Width);
    end;
    Assert.IsTrue(mSum <= mDialog.List.ClientWidth, 'Spalten ragen nicht rechts hinaus');
    Assert.IsTrue(mDialog.List.ClientWidth - mSum < mDialog.CurrentPPI div 4, '„Hinweis“ nimmt die Restbreite');
    Assert.AreEqual('braucht Parameter', mDialog.List.Items[1].SubItems[2]);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTaskSetupDialogTests.NothingOverlapsAtMinimumSize;
var
  mPlan: TAtlasTaskSetupPlan;
  mModel: IAtlasTaskSetupModel;
  mDialog: TAtlasTaskSetupDialog;
begin
  mPlan := NewSetup.Scan(TAtlasTaskSetupFake.Path(FRoot, 'App.dproj'), '', nil, FFake.Files);
  mModel := TAtlasTaskSetupModel.Create(mPlan);
  mDialog := TAtlasTaskSetupDialog.CreateDialog(nil, mModel, TAtlasTaskSetupTexts.ForDialog(mPlan.Targets, NewSetup),
    'Projektaufgaben einrichten', cLongFound);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    AssertLayout(mDialog, 'Startgröße');
    AssertMinimumLayout(mDialog);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTaskSetupDialogTests.NothingOverlapsAtMinimumSizeWith150Percent;
var
  mPlan: TAtlasTaskSetupPlan;
  mModel: IAtlasTaskSetupModel;
  mDialog: TAtlasTaskSetupDialog;
  mPPI, mFontHeight: Integer;
begin
  mPlan := NewSetup.Scan(TAtlasTaskSetupFake.Path(FRoot, 'App.dproj'), '', nil, FFake.Files);
  mModel := TAtlasTaskSetupModel.Create(mPlan);
  mDialog := TAtlasTaskSetupDialog.CreateDialog(nil, mModel, TAtlasTaskSetupTexts.ForDialog(mPlan.Targets, NewSetup),
    'Projektaufgaben einrichten', cLongFound);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mPPI := mDialog.CurrentPPI;
    mFontHeight := mDialog.Font.Height;
    mDialog.ScaleForPPI(mPPI * 3 div 2);
    Assert.IsTrue(Abs(mDialog.Font.Height) > Abs(mFontHeight), 'Schrift wächst mit');
    AssertLayout(mDialog, '150 %');
    AssertMinimumLayout(mDialog);
  finally
    mDialog.Free;
  end;
end;

end.
