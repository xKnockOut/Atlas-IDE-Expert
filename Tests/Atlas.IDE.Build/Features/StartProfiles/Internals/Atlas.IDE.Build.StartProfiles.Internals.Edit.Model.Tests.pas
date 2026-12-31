unit Atlas.IDE.Build.StartProfiles.Internals.Edit.Model.Tests;

// Tests für den Stand des Dialogs „Startprofile bearbeiten“ (#2300) ohne VCL: Zeilen aus den Profilen der Auswahl,
// gemeinsame Profile nur lesbar, Neu, Kopieren und Löschen mit eindeutigen Namen, Mängel (leerer oder doppelter
// Name, Umgebung), fehlende Aufgaben als Hinweis und die Übergabe an die lokale Datei.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.StartProfiles.Store,
  Atlas.IDE.Build.StartProfiles.Edit.Contract,
  Atlas.IDE.Build.StartProfiles.Internals.Edit.Model;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasStartEditModelTests = class
  private
    FModel: TAtlasStartEditModel;
    FHold: IAtlasStartEditModel;
    procedure Open(const AEntries: TArray<TAtlasStartProfileEntry>);
    function Sample: TArray<TAtlasStartProfileEntry>;
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure RowsFollowEntriesAndMarkTeamRows;
    [Test]
    procedure TeamRowsStayAsTheyAre;
    [Test]
    procedure MissingTaskIsAHintNotAProblem;
    [Test]
    procedure EditedFieldsGoToThePersonalProfile;
    /// <summary>Logdateien des Profils (#4002) bleiben beim Bearbeiten anderer Felder und in einer Kopie.</summary>
    [Test]
    procedure LogFilesSurviveEditingAndCopying;
    [Test]
    procedure EmptyNameIsAProblem;
    [Test]
    procedure DuplicateNameIsAProblemAlsoAgainstTeamProfiles;
    [Test]
    procedure BadEnvironmentIsAProblem;
    [Test]
    procedure NewProfilesGetUniqueNames;
    [Test]
    procedure CopyOfATeamProfileIsPersonal;
    [Test]
    procedure RemoveChoosesTheNextRow;
    [Test]
    procedure PersonalDecodesTheEnvironment;
    [Test]
    procedure ActiveFollowsRenaming;
    [Test]
    procedure ProblemRowIsTheFirstOne;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.Tests.StartProfileEntries;

{ TAtlasStartEditModelTests }

procedure TAtlasStartEditModelTests.TearDown;
begin
  FHold := nil;
  FModel := nil;
end;

/// <summary>Team „Kasse mit Testdaten“, persönlich „Kasse Demo“ (mit Parametern und Umgebung) und „Ohne Drucker“.
/// </summary>
function TAtlasStartEditModelTests.Sample: TArray<TAtlasStartProfileEntry>;
var
  mDemo: TAtlasStartProfileEntry;
begin
  mDemo := TAtlasStartProfileEntries.Make('Kasse Demo', False, 'Mock-Server starten', 'Protokolle einsammeln');
  mDemo.Profile.Parameters := '--demo';
  mDemo.Profile.WorkingDir := 'Daten';
  SetLength(mDemo.Profile.Environment, 1);
  mDemo.Profile.Environment[0].Name := 'KASSE_MODE';
  mDemo.Profile.Environment[0].Value := 'demo';
  Result := TArray<TAtlasStartProfileEntry>.Create(
    TAtlasStartProfileEntries.Make('Kasse mit Testdaten', True, 'Testdatenbank zurücksetzen', 'Protokolle einsammeln'), mDemo,
    TAtlasStartProfileEntries.Make('Ohne Drucker', False, '', ''));
end;

procedure TAtlasStartEditModelTests.Open(const AEntries: TArray<TAtlasStartProfileEntry>);
begin
  FModel := TAtlasStartEditModel.Create(AEntries,
    TArray<string>.Create('Testdatenbank zurücksetzen', 'Mock-Server starten', 'Protokolle einsammeln'),
    'Neues Profil', '%s (Kopie)');
  FHold := FModel;
end;

procedure TAtlasStartEditModelTests.RowsFollowEntriesAndMarkTeamRows;
var
  mRow: TAtlasStartEditRow;
begin
  Open(Sample);
  Assert.AreEqual(3, Integer(FModel.Count));
  Assert.IsTrue(FModel.Row(0).Team);
  Assert.IsFalse(FModel.Row(1).Team);
  mRow := FModel.Row(1);
  Assert.AreEqual('Kasse Demo', mRow.Name);
  Assert.AreEqual('--demo', mRow.Parameters);
  Assert.AreEqual('Daten', mRow.WorkingDir);
  Assert.AreEqual('KASSE_MODE=demo', mRow.Environment);
  Assert.AreEqual('Mock-Server starten', mRow.Before);
  Assert.AreEqual('Protokolle einsammeln', mRow.After);
  Assert.AreEqual(3, Integer(Length(FModel.Tasks)));
  Assert.IsFalse(FModel.Changed);
  Assert.IsTrue(FModel.Problem = TAtlasStartEditProblem.None);
  Assert.AreEqual(-1, FModel.ProblemRow);
end;

procedure TAtlasStartEditModelTests.TeamRowsStayAsTheyAre;
begin
  Open(Sample);
  FModel.SetField(0, TAtlasStartEditField.Name, 'Anders');
  FModel.SetField(0, TAtlasStartEditField.Before, '');
  Assert.AreEqual('Kasse mit Testdaten', FModel.Row(0).Name);
  Assert.AreEqual('Testdatenbank zurücksetzen', FModel.Row(0).Before);
  Assert.AreEqual(0, FModel.Remove(0), 'gemeinsames Profil bleibt');
  Assert.AreEqual(3, Integer(FModel.Count));
  Assert.IsFalse(FModel.Changed, 'nichts geändert');
  Assert.AreEqual(2, Integer(Length(FModel.Personal)), 'gemeinsame Profile gehören nicht in die lokale Datei');
end;

procedure TAtlasStartEditModelTests.MissingTaskIsAHintNotAProblem;
begin
  Open(Sample);
  FModel.SetField(1, TAtlasStartEditField.Before, 'Alte Aufgabe');
  Assert.IsTrue(FModel.Row(1).BeforeMissing);
  Assert.IsFalse(FModel.Row(1).AfterMissing);
  Assert.IsTrue(FModel.Problem = TAtlasStartEditProblem.None, 'speicherbar');
  Assert.AreEqual('Alte Aufgabe', FModel.Personal[0].Before, 'bleibt stehen');
  FModel.SetField(1, TAtlasStartEditField.Before, 'mock-server STARTEN');
  Assert.IsFalse(FModel.Row(1).BeforeMissing, 'ohne Groß-/Kleinschreibung');
  FModel.SetField(1, TAtlasStartEditField.Before, '');
  Assert.IsFalse(FModel.Row(1).BeforeMissing, 'keine Aufgabe ist nicht fehlend');
end;

procedure TAtlasStartEditModelTests.EditedFieldsGoToThePersonalProfile;
var
  mProfile: TAtlasStartProfile;
begin
  Open(Sample);
  FModel.SetField(1, TAtlasStartEditField.Name, '  Kasse Test  ');
  FModel.SetField(1, TAtlasStartEditField.Parameters, '--test --x');
  FModel.SetField(1, TAtlasStartEditField.WorkingDir, ' Daten2 ');
  FModel.SetField(1, TAtlasStartEditField.Host, ' C:\Host.exe ');
  FModel.SetField(1, TAtlasStartEditField.After, '');
  FModel.SetField(1, TAtlasStartEditField.LogFiles, ' log\a.log;; C:\b.log ');
  Assert.IsTrue(FModel.Changed);
  mProfile := FModel.Personal[0];
  Assert.AreEqual('Kasse Test', mProfile.Name, 'Name getrimmt');
  Assert.AreEqual('--test --x', mProfile.Parameters);
  Assert.AreEqual('Daten2', mProfile.WorkingDir);
  Assert.AreEqual('C:\Host.exe', mProfile.Host);
  Assert.AreEqual('', mProfile.After);
  Assert.AreEqual('Mock-Server starten', mProfile.Before);
  Assert.AreEqual('log\a.log|C:\b.log', string.Join('|', mProfile.LogFiles));
end;

procedure TAtlasStartEditModelTests.LogFilesSurviveEditingAndCopying;
var
  mEntries: TArray<TAtlasStartProfileEntry>;
begin
  mEntries := Sample;
  mEntries[1].Profile.LogFiles := TArray<string>.Create('$(OUTPUTDIR)\kasse.log', 'log\b.log');
  Open(mEntries);
  Assert.AreEqual('$(OUTPUTDIR)\kasse.log; log\b.log', FModel.Row(1).LogFiles);
  FModel.SetField(1, TAtlasStartEditField.Parameters, '-x');
  Assert.AreEqual(2, Integer(Length(FModel.Personal[0].LogFiles)), 'andere Felder ändern sie nicht');
  Assert.AreEqual(FModel.Row(1).LogFiles, FModel.Row(FModel.Duplicate(1)).LogFiles, 'die Kopie liest dieselben mit');
end;

procedure TAtlasStartEditModelTests.EmptyNameIsAProblem;
begin
  Open(Sample);
  FModel.SetField(2, TAtlasStartEditField.Name, '   ');
  Assert.IsTrue(FModel.Row(2).Problem = TAtlasStartEditProblem.EmptyName);
  Assert.IsTrue(FModel.Problem = TAtlasStartEditProblem.EmptyName);
  Assert.AreEqual(2, FModel.ProblemRow);
end;

procedure TAtlasStartEditModelTests.DuplicateNameIsAProblemAlsoAgainstTeamProfiles;
begin
  Open(Sample);
  FModel.SetField(2, TAtlasStartEditField.Name, 'kasse DEMO');
  Assert.IsTrue(FModel.Row(2).Problem = TAtlasStartEditProblem.DuplicateName, 'gegen ein persönliches');
  Assert.IsTrue(FModel.Row(1).Problem = TAtlasStartEditProblem.DuplicateName, 'beide Zeilen melden es');
  FModel.SetField(2, TAtlasStartEditField.Name, 'Kasse mit Testdaten');
  Assert.IsTrue(FModel.Row(2).Problem = TAtlasStartEditProblem.DuplicateName,
    'ein gemeinsames Profil würde das persönliche verdecken');
  Assert.IsTrue(FModel.Row(0).Problem = TAtlasStartEditProblem.None, 'gemeinsames Profil ist nie der Mangel');
  FModel.SetField(2, TAtlasStartEditField.Name, 'Ohne Drucker');
  Assert.IsTrue(FModel.Problem = TAtlasStartEditProblem.None);
end;

procedure TAtlasStartEditModelTests.BadEnvironmentIsAProblem;
begin
  Open(Sample);
  FModel.SetField(1, TAtlasStartEditField.Environment, 'A=1;OHNE');
  Assert.IsTrue(FModel.Row(1).Problem = TAtlasStartEditProblem.BadEnvironment);
  FModel.SetField(1, TAtlasStartEditField.Environment, 'A=1;=x');
  Assert.IsTrue(FModel.Row(1).Problem = TAtlasStartEditProblem.BadEnvironment, 'ohne Namen');
  FModel.SetField(1, TAtlasStartEditField.Environment, 'A=1;B=;"C=x;y"');
  Assert.IsTrue(FModel.Row(1).Problem = TAtlasStartEditProblem.None, 'leerer Wert und Anführungszeichen gehen');
  FModel.SetField(1, TAtlasStartEditField.Environment, '');
  Assert.IsTrue(FModel.Row(1).Problem = TAtlasStartEditProblem.None);
end;

procedure TAtlasStartEditModelTests.NewProfilesGetUniqueNames;
var
  mFirst, mSecond: Integer;
begin
  Open(Sample);
  mFirst := FModel.AddNew;
  mSecond := FModel.AddNew;
  Assert.AreEqual(3, mFirst, 'hinten angefügt');
  Assert.AreEqual(4, mSecond);
  Assert.AreEqual('Neues Profil', FModel.Row(mFirst).Name);
  Assert.AreEqual('Neues Profil 2', FModel.Row(mSecond).Name);
  Assert.IsFalse(FModel.Row(mFirst).Team);
  Assert.IsTrue(FModel.Changed);
  Assert.IsTrue(FModel.Problem = TAtlasStartEditProblem.None);
end;

procedure TAtlasStartEditModelTests.CopyOfATeamProfileIsPersonal;
var
  mFirst, mSecond: Integer;
begin
  Open(Sample);
  mFirst := FModel.Duplicate(0);
  mSecond := FModel.Duplicate(0);
  Assert.AreEqual('Kasse mit Testdaten (Kopie)', FModel.Row(mFirst).Name);
  Assert.AreEqual('Kasse mit Testdaten (Kopie) 2', FModel.Row(mSecond).Name);
  Assert.IsFalse(FModel.Row(mFirst).Team, 'die Kopie ist änderbar');
  Assert.AreEqual('Testdatenbank zurücksetzen', FModel.Row(mFirst).Before);
  Assert.AreEqual('Protokolle einsammeln', FModel.Row(mFirst).After);
  Assert.AreEqual(4, Integer(Length(FModel.Personal)));
  Assert.AreEqual(-1, FModel.Duplicate(99), 'ohne Zeile nichts');
end;

procedure TAtlasStartEditModelTests.RemoveChoosesTheNextRow;
begin
  Open(Sample);
  Assert.AreEqual(1, FModel.Remove(1), 'die nächste rückt nach');
  Assert.AreEqual('Ohne Drucker', FModel.Row(1).Name);
  Assert.AreEqual(0, FModel.Remove(1), 'war die letzte: die davor');
  Assert.AreEqual(1, Integer(FModel.Count));
  Assert.IsTrue(FModel.Changed);
  Assert.AreEqual(0, Integer(Length(FModel.Personal)));
  FHold := nil;
  FModel := nil;
  Open(TArray<TAtlasStartProfileEntry>.Create(TAtlasStartProfileEntries.Make('Einziges', False, '', '')));
  Assert.AreEqual(-1, FModel.Remove(0), 'ohne Zeilen keine Auswahl');
  Assert.AreEqual(0, Integer(FModel.Count));
end;

procedure TAtlasStartEditModelTests.PersonalDecodesTheEnvironment;
var
  mVariables: TArray<TAtlasTeamVariable>;
begin
  Open(Sample);
  FModel.SetField(1, TAtlasStartEditField.Environment, 'A=1;"B=x;y"');
  mVariables := FModel.Personal[0].Environment;
  Assert.AreEqual(2, Integer(Length(mVariables)));
  Assert.AreEqual('A', mVariables[0].Name);
  Assert.AreEqual('1', mVariables[0].Value);
  Assert.AreEqual('B', mVariables[1].Name);
  Assert.AreEqual('x;y', mVariables[1].Value);
  mVariables := nil;
end;

procedure TAtlasStartEditModelTests.ActiveFollowsRenaming;
var
  mCopy: Integer;
begin
  Open(Sample);
  Assert.AreEqual('Kasse Demo', FModel.ActiveAfter('Kasse Demo'), 'unverändert');
  FModel.SetField(1, TAtlasStartEditField.Name, 'Kasse Demo 2');
  Assert.AreEqual('Kasse Demo 2', FModel.ActiveAfter('kasse demo'), 'umbenannt: das aktive Profil folgt');
  Assert.AreEqual('Andere', FModel.ActiveAfter('Andere'));
  Assert.AreEqual('Kasse mit Testdaten', FModel.ActiveAfter('Kasse mit Testdaten'), 'gemeinsames bleibt');
  mCopy := FModel.Duplicate(1);
  FModel.SetField(mCopy, TAtlasStartEditField.Name, 'Kasse Demo');
  Assert.AreEqual('Kasse Demo 2', FModel.ActiveAfter('Kasse Demo'), 'eine Kopie erbt die Aktivität nicht');
end;

procedure TAtlasStartEditModelTests.ProblemRowIsTheFirstOne;
begin
  Open(Sample);
  FModel.SetField(2, TAtlasStartEditField.Environment, 'X');
  FModel.SetField(1, TAtlasStartEditField.Name, '');
  Assert.AreEqual(1, FModel.ProblemRow);
  Assert.IsTrue(FModel.Problem = TAtlasStartEditProblem.EmptyName);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasStartEditModelTests);

end.
