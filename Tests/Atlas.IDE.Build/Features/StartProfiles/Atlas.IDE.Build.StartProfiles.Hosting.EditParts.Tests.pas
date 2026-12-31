unit Atlas.IDE.Build.StartProfiles.Hosting.EditParts.Tests;

// Bausteine des Dialogs „Startprofile bearbeiten“ (#2300): Die Liste folgt dem Modell und meldet nur die Wahl des
// Anwenders; die Felder schreiben Änderungen ins Modell, nie das eigene Setzen, und sperren ein gemeinsames Profil.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Build.StartProfiles.Contract.Edit,
  Atlas.IDE.Build.StartProfiles.Internals.Edit.Model;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasStartEditPartsTests = class
  private
    FLanguage: TAtlasLanguage;
    FModel: TAtlasStartEditModel;
    FHold: IAtlasStartEditModel;
    FHost: TAtlasDialog;
    FPicks: TArray<Integer>;
    FEdits: Integer;
    procedure Picked(AIndex: Integer);
    procedure Edited(Sender: TObject);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ListFillShowsTheRowsAndPicksTheFirst;
    [Test]
    procedure ListReportsOnlyWhatTheUserOrPickChooses;
    [Test]
    procedure FieldsLockTeamProfilesAndShowNothingWithoutRow;
    [Test]
    procedure FieldsWriteUserEditsToTheModelButNotTheirOwnSetting;
    [Test]
    procedure FocusNameWithoutWindowDoesNothing;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.StartProfiles.Store,
  Atlas.Tests.StartProfileEntries,
  Atlas.Tests.DialogSmoke,
  Atlas.IDE.Build.StartProfiles.Internals.Edit.Texts,
  Atlas.IDE.Build.StartProfiles.Hosting.EditParts;

{ TAtlasStartEditPartsTests }

procedure TAtlasStartEditPartsTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FModel := TAtlasStartEditModel.Create(
    TArray<TAtlasStartProfileEntry>.Create(
      TAtlasStartProfileEntries.Make('Kasse mit Testdaten', True, '', ''),
      TAtlasStartProfileEntries.Make('Kasse Demo', False, '', 'Alte Aufgabe'),
      TAtlasStartProfileEntries.Make('Ohne Drucker', False, '', '')),
    TArray<string>.Create('Testdatenbank zurücksetzen', 'Protokolle einsammeln'),
    TAtlasStartEditTexts.Text(TAtlasStartEditTextId.NewName),
    TAtlasStartEditTexts.Text(TAtlasStartEditTextId.CopyFormat));
  FHold := FModel;
  FHost := TAtlasDialog.CreateDialog(nil, 'Test', 660);
  FPicks := nil;
  FEdits := 0;
end;

procedure TAtlasStartEditPartsTests.TearDown;
begin
  FHost.Free;
  FHost := nil;
  FHold := nil;
  FModel := nil;
  FPicks := nil;
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasStartEditPartsTests.Picked(AIndex: Integer);
begin
  SetLength(FPicks, Length(FPicks) + 1);
  FPicks[High(FPicks)] := AIndex;
end;

procedure TAtlasStartEditPartsTests.Edited(Sender: TObject);
begin
  Inc(FEdits);
end;

procedure TAtlasStartEditPartsTests.ListFillShowsTheRowsAndPicksTheFirst;
var
  mList: TAtlasStartEditList;
begin
  mList := TAtlasStartEditList.CreateList(FHost, 0, FHold, TAtlasStartEditTexts.ForDialog);
  mList.OnPick := Picked;
  TAtlasDialogSmoke.Realize(FHost);
  mList.Fill;
  Assert.AreEqual(3, Integer(mList.Items.Count));
  Assert.AreEqual('Kasse Demo', mList.Items[1].Caption);
  Assert.AreEqual('Alte Aufgabe', mList.Items[1].SubItems[2]);
  Assert.AreEqual('—', mList.Items[1].SubItems[1], 'ohne Aufgabe ein Strich');
  Assert.AreEqual(0, mList.Current, 'die erste Zeile ist gewählt');
  Assert.AreEqual(1, Integer(Length(FPicks)), 'einmal gemeldet, nicht je Zeile');
  Assert.AreEqual(0, FPicks[0]);
end;

procedure TAtlasStartEditPartsTests.ListReportsOnlyWhatTheUserOrPickChooses;
var
  mList: TAtlasStartEditList;
  mIndex: Integer;
begin
  mList := TAtlasStartEditList.CreateList(FHost, 0, FHold, TAtlasStartEditTexts.ForDialog);
  mList.OnPick := Picked;
  TAtlasDialogSmoke.Realize(FHost);
  mList.Fill;
  FPicks := nil;
  mList.Items[2].Selected := True;
  Assert.AreEqual(1, Integer(Length(FPicks)), 'die Wahl des Anwenders');
  Assert.AreEqual(2, FPicks[0]);
  FPicks := nil;
  mIndex := FModel.AddNew;
  mList.AppendRow(mIndex);
  Assert.AreEqual(4, Integer(mList.Items.Count));
  Assert.AreEqual(0, Integer(Length(FPicks)), 'Anfügen wählt nichts');
  mList.Pick(mIndex);
  Assert.AreEqual(mIndex, mList.Current);
  Assert.AreEqual(1, Integer(Length(FPicks)), 'Pick meldet einmal');
  FModel.Remove(mIndex);
  mList.RemoveRow(mIndex);
  Assert.AreEqual(3, Integer(mList.Items.Count));
  Assert.AreEqual(1, Integer(Length(FPicks)), 'Entfernen meldet nichts');
  mList.Pick(-1);
  Assert.AreEqual(-1, FPicks[High(FPicks)], 'ohne Zeile meldet Pick -1');
end;

procedure TAtlasStartEditPartsTests.FieldsLockTeamProfilesAndShowNothingWithoutRow;
var
  mFields: TAtlasStartEditFields;
begin
  mFields := TAtlasStartEditFields.CreateFields(FHost, FHold, TAtlasStartEditTexts.ForDialog);
  TAtlasDialogSmoke.Realize(FHost);
  mFields.ShowRow(0);
  Assert.IsFalse(mFields.Editable, 'gemeinsames Profil nur lesbar');
  Assert.IsFalse(mFields.NameEdit.Enabled);
  Assert.IsFalse(mFields.AfterCombo.Enabled);
  Assert.IsFalse(mFields.LogFilesEdit.Enabled);
  Assert.AreEqual('Kasse mit Testdaten', mFields.NameEdit.Text);
  mFields.ShowRow(1);
  Assert.IsTrue(mFields.Editable);
  Assert.IsTrue(mFields.HostEdit.Enabled);
  Assert.AreEqual(4, Integer(mFields.AfterCombo.Items.Count), 'keine, zwei Aufgaben und die fehlende');
  Assert.AreEqual('Alte Aufgabe (nicht gefunden)', mFields.AfterCombo.Text);
  mFields.ShowRow(-1);
  Assert.IsFalse(mFields.Editable);
  Assert.AreEqual('', mFields.NameEdit.Text);
  Assert.IsFalse(mFields.EnvironmentEdit.Enabled);
end;

procedure TAtlasStartEditPartsTests.FieldsWriteUserEditsToTheModelButNotTheirOwnSetting;
var
  mFields: TAtlasStartEditFields;
begin
  mFields := TAtlasStartEditFields.CreateFields(FHost, FHold, TAtlasStartEditTexts.ForDialog);
  mFields.OnEdited := Edited;
  TAtlasDialogSmoke.Realize(FHost);
  mFields.ShowRow(1);
  Assert.AreEqual(0, FEdits, 'das eigene Setzen meldet nichts');
  Assert.IsFalse(FModel.Changed, 'und ändert nichts');
  mFields.ParametersEdit.Text := '-v';
  Assert.AreEqual('-v', FModel.Row(1).Parameters);
  Assert.AreEqual(1, FEdits);
  mFields.AfterCombo.ItemIndex := 2;
  mFields.AfterCombo.OnChange(mFields.AfterCombo);
  Assert.AreEqual('Protokolle einsammeln', FModel.Row(1).After);
  Assert.AreEqual(2, FEdits);
  mFields.LogFilesEdit.Text := 'log\a.log';
  Assert.AreEqual('log\a.log', FModel.Row(1).LogFiles);
  Assert.AreEqual(3, FEdits);
  mFields.ShowRow(-1);
  mFields.NameEdit.Text := 'Nirgends';
  Assert.AreEqual(3, FEdits, 'ohne gezeigte Zeile gibt es nichts zu schreiben');
  Assert.AreEqual('Kasse Demo', FModel.Row(1).Name);
end;

procedure TAtlasStartEditPartsTests.FocusNameWithoutWindowDoesNothing;
var
  mFields: TAtlasStartEditFields;
begin
  mFields := TAtlasStartEditFields.CreateFields(FHost, FHold, TAtlasStartEditTexts.ForDialog);
  mFields.ShowRow(1);
  mFields.FocusName;
  Assert.IsFalse(FHost.Showing, 'der Dialog wird nicht gezeigt');
  Assert.IsTrue(mFields.NameEdit.Enabled);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasStartEditPartsTests);

end.
