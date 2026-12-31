unit Atlas.IDE.Build.StartProfiles.Hosting.EditDialog.Tests;

// Dialog „Startprofile bearbeiten“ (#2300): Er baut sich mit allen Steuerelementen, zeigt je Profil Name, Quelle und
// Aufgaben, sperrt gemeinsame Profile, meldet eine fehlende Aufgabe und sperrt Speichern bei einem Mangel; Neu,
// Kopieren und Löschen folgen dem Stand.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Build.StartProfiles.Contract.Edit,
  Atlas.IDE.Build.StartProfiles.Internals.Edit.Model;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasStartEditDialogTests = class
  private
    FLanguage: TAtlasLanguage;
    FModel: TAtlasStartEditModel;
    FHold: IAtlasStartEditModel;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure BuildsWithAllControls;
    [Test]
    procedure TeamProfileIsLockedAndOffersTheTeamFile;
    [Test]
    procedure MissingTaskStaysAndIsWarnedAbout;
    [Test]
    procedure ProblemLocksSaveAndNamesTheMistake;
    [Test]
    procedure NewCopyAndDeleteFollowTheModel;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.StartProfiles.Store,
  Atlas.Tests.StartProfileEntries,
  Vcl.StdCtrls,
  Atlas.Plugin.Style.Signal,
  Atlas.Tests.DialogSmoke,
  Atlas.IDE.Build.StartProfiles.Internals.Edit.Texts,
  Atlas.IDE.Build.StartProfiles.Hosting.EditDialog;

{ TAtlasStartEditDialogTests }

procedure TAtlasStartEditDialogTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FModel := TAtlasStartEditModel.Create(
    TArray<TAtlasStartProfileEntry>.Create(
      TAtlasStartProfileEntries.Make('Kasse mit Testdaten', True, 'Testdatenbank zurücksetzen', 'Protokolle einsammeln'),
      TAtlasStartProfileEntries.Make('Kasse Demo', False, 'Mock-Server starten', 'Alte Aufgabe'),
      TAtlasStartProfileEntries.Make('Ohne Drucker', False, '', '')),
    TArray<string>.Create('Testdatenbank zurücksetzen', 'Mock-Server starten', 'Protokolle einsammeln'),
    TAtlasStartEditTexts.Text(TAtlasStartEditTextId.NewName),
    TAtlasStartEditTexts.Text(TAtlasStartEditTextId.CopyFormat));
  FHold := FModel;
end;

procedure TAtlasStartEditDialogTests.TearDown;
begin
  FHold := nil;
  FModel := nil;
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasStartEditDialogTests.BuildsWithAllControls;
var
  mDialog: TAtlasStartEditDialog;
begin
  mDialog := TAtlasStartEditDialog.CreateDialog(nil, FHold, TAtlasStartEditTexts.ForDialog, 'Kasse.dproj');
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual('Atlas-Startprofile bearbeiten', mDialog.Caption);
    Assert.AreEqual(3, Integer(mDialog.List.Items.Count));
    Assert.AreEqual('Kasse mit Testdaten', mDialog.List.Items[0].Caption);
    Assert.AreEqual('Team', mDialog.List.Items[0].SubItems[0]);
    Assert.AreEqual('Testdatenbank zurücksetzen', mDialog.List.Items[0].SubItems[1]);
    Assert.AreEqual('Persönlich', mDialog.List.Items[2].SubItems[0]);
    Assert.AreEqual('—', mDialog.List.Items[2].SubItems[1], 'ohne Aufgabe ein Strich');
    Assert.AreEqual(0, mDialog.List.Selected.Index, 'erste Zeile gewählt');
    Assert.AreEqual('Speichern', mDialog.SaveButton.Caption);
    Assert.IsTrue(mDialog.SaveButton.Enabled);
    Assert.IsTrue(mDialog.SaveButton.Default, 'Enter speichert');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasStartEditDialogTests.TeamProfileIsLockedAndOffersTheTeamFile;
var
  mDialog: TAtlasStartEditDialog;
begin
  mDialog := TAtlasStartEditDialog.CreateDialog(nil, FHold, TAtlasStartEditTexts.ForDialog, 'Kasse.dproj');
  try
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.IsFalse(mDialog.Fields.NameEdit.Enabled, 'gemeinsames Profil nur lesbar');
    Assert.IsFalse(mDialog.Fields.BeforeCombo.Enabled);
    Assert.IsFalse(mDialog.DeleteButton.Enabled);
    Assert.IsTrue(mDialog.CopyButton.Enabled, 'kopieren geht, die Kopie ist persönlich');
    Assert.IsTrue(mDialog.OpenTeamButton.Visible);
    Assert.IsTrue(mDialog.OpenTeamButton.Enabled, 'nichts geändert');
    Assert.AreEqual<TAtlasSignalKind>(TAtlasSignalKind.Info, mDialog.NoteLabel.Kind);
    Assert.IsTrue(Pos('.atlas', mDialog.NoteLabel.Caption) > 0);
    mDialog.List.Items[1].Selected := True;
    Assert.IsTrue(mDialog.Fields.NameEdit.Enabled);
    Assert.IsTrue(mDialog.DeleteButton.Enabled);
    Assert.IsFalse(mDialog.OpenTeamButton.Visible, 'nur bei einem gemeinsamen Profil');
    mDialog.Fields.NameEdit.Text := 'Kasse Demo 2';
    mDialog.List.Items[0].Selected := True;
    Assert.IsFalse(mDialog.OpenTeamButton.Enabled, 'mit Änderungen erst speichern oder verwerfen');
    Assert.AreEqual<TAtlasStartEditOutcome>(TAtlasStartEditOutcome.Cancelled, mDialog.Outcome);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasStartEditDialogTests.MissingTaskStaysAndIsWarnedAbout;
var
  mDialog: TAtlasStartEditDialog;
begin
  mDialog := TAtlasStartEditDialog.CreateDialog(nil, FHold, TAtlasStartEditTexts.ForDialog, 'Kasse.dproj');
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.List.Items[1].Selected := True;
    Assert.AreEqual('Alte Aufgabe (nicht gefunden)', mDialog.Fields.AfterCombo.Text, 'die fehlende Aufgabe bleibt sichtbar');
    Assert.AreEqual(5, Integer(mDialog.Fields.AfterCombo.Items.Count), 'keine, drei Aufgaben und die fehlende');
    Assert.AreEqual<TAtlasSignalKind>(TAtlasSignalKind.Warn, mDialog.NoteLabel.Kind);
    Assert.IsTrue(Pos('Alte Aufgabe', mDialog.NoteLabel.Caption) > 0);
    Assert.IsTrue(mDialog.SaveButton.Enabled, 'eine fehlende Aufgabe verhindert Speichern nicht');
    mDialog.Fields.AfterCombo.ItemIndex := 3;
    mDialog.Fields.AfterCombo.OnChange(mDialog.Fields.AfterCombo);
    Assert.AreEqual('Protokolle einsammeln', FModel.Row(1).After);
    Assert.AreEqual('Protokolle einsammeln', mDialog.List.Items[1].SubItems[2]);
    Assert.AreEqual('', mDialog.NoteLabel.Caption, 'Warnung weg');
    mDialog.Fields.BeforeCombo.ItemIndex := 0;
    mDialog.Fields.BeforeCombo.OnChange(mDialog.Fields.BeforeCombo);
    Assert.AreEqual('', FModel.Row(1).Before, '„(keine)“ leert die Aufgabe');
    Assert.AreEqual('—', mDialog.List.Items[1].SubItems[1]);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasStartEditDialogTests.ProblemLocksSaveAndNamesTheMistake;
var
  mDialog: TAtlasStartEditDialog;
begin
  mDialog := TAtlasStartEditDialog.CreateDialog(nil, FHold, TAtlasStartEditTexts.ForDialog, 'Kasse.dproj');
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.List.Items[2].Selected := True;
    mDialog.Fields.NameEdit.Text := 'kasse demo';
    Assert.IsFalse(mDialog.SaveButton.Enabled, 'doppelter Name');
    Assert.AreEqual<TAtlasSignalKind>(TAtlasSignalKind.Error, mDialog.NoteLabel.Kind);
    Assert.IsTrue(Pos('gibt es schon', mDialog.NoteLabel.Caption) > 0);
    mDialog.Fields.NameEdit.Text := 'Ohne Drucker';
    Assert.IsTrue(mDialog.SaveButton.Enabled);
    mDialog.Fields.EnvironmentEdit.Text := 'OHNE';
    Assert.IsFalse(mDialog.SaveButton.Enabled, 'Umgebung ohne Gleichheitszeichen');
    mDialog.Fields.EnvironmentEdit.Text := 'A=1';
    Assert.IsTrue(mDialog.SaveButton.Enabled);
    mDialog.Fields.NameEdit.Text := '';
    Assert.IsFalse(mDialog.SaveButton.Enabled, 'leerer Name');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasStartEditDialogTests.NewCopyAndDeleteFollowTheModel;
var
  mDialog: TAtlasStartEditDialog;
begin
  mDialog := TAtlasStartEditDialog.CreateDialog(nil, FHold, TAtlasStartEditTexts.ForDialog, 'Kasse.dproj');
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.NewButton.Click;
    Assert.AreEqual(4, Integer(mDialog.List.Items.Count));
    Assert.AreEqual('Neues Profil', mDialog.List.Items[3].Caption);
    Assert.AreEqual(3, mDialog.List.Selected.Index, 'das neue Profil ist gewählt');
    Assert.AreEqual('Neues Profil', mDialog.Fields.NameEdit.Text);
    mDialog.CopyButton.Click;
    Assert.AreEqual(5, Integer(mDialog.List.Items.Count));
    Assert.AreEqual('Neues Profil (Kopie)', mDialog.List.Items[4].Caption);
    mDialog.DeleteButton.Click;
    Assert.AreEqual(4, Integer(mDialog.List.Items.Count));
    Assert.AreEqual(3, mDialog.List.Selected.Index, 'die davor ist gewählt');
    Assert.AreEqual(4, Integer(FModel.Count));
    Assert.IsTrue(FModel.Changed);
  finally
    mDialog.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasStartEditDialogTests);

end.
