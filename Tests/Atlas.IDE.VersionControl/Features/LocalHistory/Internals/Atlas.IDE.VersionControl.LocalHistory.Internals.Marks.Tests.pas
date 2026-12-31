unit Atlas.IDE.VersionControl.LocalHistory.Internals.Marks.Tests;

// Marken des lokalen Verlaufs (#4005): welche Builds, Testläufe und Umbauten eine ergeben und wie sie heißen; Projekte
// eines Laufs ergeben zusammen eine.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Undo.Contract,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLocalHistoryMarksTests = class
  private
    /// <summary>Beendetes Projekt mit dem Ziel ATarget („Win64 Debug“).</summary>
    function Project(const ATarget: string): TAtlasCompileProject;
    /// <summary>Datei AName, deren Text AOld zu ANew wird; Zeilen mit „|“ getrennt.</summary>
    function Edit(const AName, AOld, ANew: string): TAtlasFileChange;
    /// <summary>Marke zum Umbau AAction über AFiles; „-“ ohne, sonst ihr Text.</summary>
    function EditMark(const AAction: string; const AFiles: TArray<TAtlasFileChange>): string;
  public
    [TearDown]
    procedure TearDown;
    /// <summary>Alle Tests bestanden: grün mit beiden Zahlen.</summary>
    [Test]
    procedure GreenTestsNameTheCount;
    /// <summary>Ein Fehler: rot, zuerst die fehlgeschlagenen.</summary>
    [Test]
    procedure RedTestsNameTheFailures;
    /// <summary>Ein Lauf ohne auswertbare Tests setzt keine Marke.</summary>
    [Test]
    procedure RunWithoutTestsSetsNoMark;
    /// <summary>Die Zahlen folgen der Sprache der Oberfläche.</summary>
    [Test]
    procedure CountsFollowTheLanguage;
    /// <summary>Es zählen Kompilieren und Erzeugen durch den Benutzer, nichts im Hintergrund oder für andere.</summary>
    [Test]
    procedure OnlyBuildsOfTheUserCount;
    /// <summary>Ein einzelnes Projekt: Plattform und Konfiguration, Zeit seines Endes.</summary>
    [Test]
    procedure BuildNamesPlatformAndConfiguration;
    /// <summary>Projekte einer Gruppe ergeben eine Marke; ein Fehler macht sie rot, gleiche Ziele stehen einmal da.
    /// </summary>
    [Test]
    procedure GroupBuildGivesOneMark;
    /// <summary>Ohne die Dauer der Gruppe ist der Lauf erst mit dem Ende des Compilers vorbei.</summary>
    [Test]
    procedure BuildWaitsForTheEndOfTheRun;
    /// <summary>Nach dem Nehmen beginnt der nächste Lauf leer.</summary>
    [Test]
    procedure TakenBuildIsForgotten;
    /// <summary>Mehrere Dateien: immer eine Marke mit dem Namen des Umbaus.</summary>
    [Test]
    procedure EditOfSeveralFilesIsMarked;
    /// <summary>Eine angelegte oder gelöschte Datei: Marke, auch allein.</summary>
    [Test]
    procedure CreatedFileIsMarked;
    /// <summary>Eine Einfügehilfe (nur neue Zeilen oder eine Stelle) in einer Datei ist kein Umbau.</summary>
    [Test]
    [TestCase('uses ergänzt und Text eingefügt', 'uses A;|x|y,uses A;|B;|x|neu|y')]
    [TestCase('Eine Stelle ersetzt', 'a|b|c,a|B|c')]
    [TestCase('Nichts geändert', 'a|b,a|b')]
    procedure InsertHelpIsNotMarked(const AOld, ANew: string);
    /// <summary>Mehrere Stellen einer Datei, davon eine ersetzt oder gelöscht: ein Umbau.</summary>
    [Test]
    [TestCase('Methode herausgezogen', 'a|b1|b2|c|d,a|Neu;|c|procedure Neu;|d')]
    [TestCase('Zwei Stellen umbenannt', 'Alt|x|Alt,Neu|x|Neu')]
    procedure ScatteredEditIsMarked(const AOld, ANew: string);
    /// <summary>Umbenennen setzt immer eine Marke, auch an einer Stelle.</summary>
    [Test]
    procedure RenameIsAlwaysMarked;
    /// <summary>Die Marke bekommt die Texte vor dem Umbau, eine neue Datei keinen.</summary>
    [Test]
    procedure MarkKeepsTheTextsBefore;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Files.Contract,
  Atlas.Plugin.Localization.Language,
  Atlas.Tests.LocalHistory,
  Atlas.IDE.VersionControl.LocalHistory.Internals.Marks;

const
  /// <summary>Anfang der Namen von Umbenennungen, wie ihn die IDE liefert.</summary>
  cRenamePrefix = 'Umbenennen: ';

{ TAtlasLocalHistoryMarksTests }

procedure TAtlasLocalHistoryMarksTests.TearDown;
begin
  TAtlasTextLanguage.Current := TAtlasLanguage.German;
end;

function TAtlasLocalHistoryMarksTests.Project(const ATarget: string): TAtlasCompileProject;
var
  mParts: TArray<string>;
begin
  Result := Default(TAtlasCompileProject);
  mParts := ATarget.Split([' ']);
  Result.Platform := mParts[0];
  Result.Configuration := mParts[1];
end;

/// <summary>Text mit einer Zeile je Teil von ALines („a|b“).</summary>
function TextOf(const ALines: string): TAtlasTextFileContent;
begin
  Result := Default(TAtlasTextFileContent);
  Result.Text := ALines.Replace('|', sLineBreak);
end;

function TAtlasLocalHistoryMarksTests.Edit(const AName, AOld, ANew: string): TAtlasFileChange;
begin
  Result := TAtlasFileChange.Modified(AName, TextOf(AOld), TextOf(ANew));
end;

function TAtlasLocalHistoryMarksTests.EditMark(const AAction: string; const AFiles: TArray<TAtlasFileChange>): string;
var
  mMark: TAtlasLocalHistoryMark;
begin
  Result := '-';
  if TAtlasLocalHistoryMarks.IsRebuild(AAction, cRenamePrefix, AFiles) then
  begin
    mMark := TAtlasLocalHistoryMarks.BeforeEdit(AAction, AFiles);
    Assert.AreEqual<TAtlasLocalHistoryKind>(TAtlasLocalHistoryKind.BeforeEdit, mMark.Kind);
    Result := mMark.Text;
  end;
end;

procedure TAtlasLocalHistoryMarksTests.GreenTestsNameTheCount;
var
  mMark: TAtlasLocalHistoryMark;
begin
  Assert.IsTrue(TAtlasLocalHistoryMarks.TryTests(312, 0, mMark));
  Assert.AreEqual<TAtlasLocalHistoryKind>(TAtlasLocalHistoryKind.TestsGreen, mMark.Kind);
  Assert.AreEqual('312 von 312', mMark.Text);
end;

procedure TAtlasLocalHistoryMarksTests.RedTestsNameTheFailures;
var
  mMark: TAtlasLocalHistoryMark;
begin
  Assert.IsTrue(TAtlasLocalHistoryMarks.TryTests(310, 2, mMark));
  Assert.AreEqual<TAtlasLocalHistoryKind>(TAtlasLocalHistoryKind.TestsRed, mMark.Kind);
  Assert.AreEqual('2 von 312', mMark.Text);
end;

procedure TAtlasLocalHistoryMarksTests.RunWithoutTestsSetsNoMark;
var
  mMark: TAtlasLocalHistoryMark;
begin
  Assert.IsFalse(TAtlasLocalHistoryMarks.TryTests(0, 0, mMark));
end;

procedure TAtlasLocalHistoryMarksTests.CountsFollowTheLanguage;
var
  mMark: TAtlasLocalHistoryMark;
begin
  TAtlasTextLanguage.Current := TAtlasLanguage.English;
  Assert.IsTrue(TAtlasLocalHistoryMarks.TryTests(5, 1, mMark));
  Assert.AreEqual('1 of 6', mMark.Text);
end;

procedure TAtlasLocalHistoryMarksTests.OnlyBuildsOfTheUserCount;
var
  mProject: TAtlasCompileProject;
begin
  mProject := Project('Win64 Debug');
  mProject.Kind := TAtlasCompileKind.Make;
  Assert.IsTrue(TAtlasLocalHistoryBuilds.IsOfUser(mProject), 'Kompilieren');
  mProject.Kind := TAtlasCompileKind.Build;
  Assert.IsTrue(TAtlasLocalHistoryBuilds.IsOfUser(mProject), 'Erzeugen');
  mProject.Kind := TAtlasCompileKind.Check;
  Assert.IsFalse(TAtlasLocalHistoryBuilds.IsOfUser(mProject), 'Syntaxprüfung');
  mProject.Kind := TAtlasCompileKind.Build;
  mProject.Background := True;
  Assert.IsFalse(TAtlasLocalHistoryBuilds.IsOfUser(mProject), 'Hintergrundprüfung');
  mProject.Background := False;
  mProject.RequestedBy := 'mcp';
  Assert.IsFalse(TAtlasLocalHistoryBuilds.IsOfUser(mProject), 'Assistent');
end;

procedure TAtlasLocalHistoryMarksTests.BuildNamesPlatformAndConfiguration;
var
  mBuilds: TAtlasLocalHistoryBuilds;
  mMark: TAtlasLocalHistoryMark;
  mProject: TAtlasCompileProject;
begin
  mBuilds := TAtlasLocalHistoryBuilds.New;
  mProject := Project('Win64 Debug');
  mProject.GroupDurationMs := 1200;
  mBuilds.Add(mProject, True, TLocalHistorySample.At(5));
  Assert.IsTrue(mBuilds.TryTake(True, mMark));
  Assert.AreEqual<TAtlasLocalHistoryKind>(TAtlasLocalHistoryKind.BuildOk, mMark.Kind);
  Assert.AreEqual('Win64 Debug', mMark.Text);
  Assert.AreEqual<TDateTime>(TLocalHistorySample.At(5), mMark.TimeUtc);
end;

procedure TAtlasLocalHistoryMarksTests.GroupBuildGivesOneMark;
var
  mBuilds: TAtlasLocalHistoryBuilds;
  mMark: TAtlasLocalHistoryMark;
begin
  mBuilds := TAtlasLocalHistoryBuilds.New;
  mBuilds.Add(Project('Win64 Debug'), True, TLocalHistorySample.At(1));
  mBuilds.Add(Project('Win32 Debug'), False, TLocalHistorySample.At(2));
  mBuilds.Add(Project('Win64 Debug'), True, TLocalHistorySample.At(3));
  Assert.IsTrue(mBuilds.TryTake(False, mMark));
  Assert.AreEqual<TAtlasLocalHistoryKind>(TAtlasLocalHistoryKind.BuildFailed, mMark.Kind);
  Assert.AreEqual('Win64 Debug, Win32 Debug', mMark.Text);
  Assert.AreEqual<TDateTime>(TLocalHistorySample.At(3), mMark.TimeUtc);
end;

procedure TAtlasLocalHistoryMarksTests.BuildWaitsForTheEndOfTheRun;
var
  mBuilds: TAtlasLocalHistoryBuilds;
  mMark: TAtlasLocalHistoryMark;
begin
  mBuilds := TAtlasLocalHistoryBuilds.New;
  Assert.IsFalse(mBuilds.TryTake(False, mMark), 'noch nichts gemeldet');
  mBuilds.Add(Project('Win64 Debug'), True, TLocalHistorySample.At(1));
  Assert.IsFalse(mBuilds.TryTake(True, mMark), 'der Compiler läuft noch');
  Assert.IsTrue(mBuilds.TryTake(False, mMark), 'der Compiler ist fertig');
end;

procedure TAtlasLocalHistoryMarksTests.TakenBuildIsForgotten;
var
  mBuilds: TAtlasLocalHistoryBuilds;
  mMark: TAtlasLocalHistoryMark;
begin
  mBuilds := TAtlasLocalHistoryBuilds.New;
  mBuilds.Add(Project('Win32 Release'), False, TLocalHistorySample.At(1));
  Assert.IsTrue(mBuilds.TryTake(False, mMark));
  Assert.IsFalse(mBuilds.TryTake(False, mMark));
  mBuilds.Add(Project('Win64 Debug'), True, TLocalHistorySample.At(2));
  Assert.IsTrue(mBuilds.TryTake(False, mMark));
  Assert.AreEqual<TAtlasLocalHistoryKind>(TAtlasLocalHistoryKind.BuildOk, mMark.Kind);
  Assert.AreEqual('Win64 Debug', mMark.Text);
end;

procedure TAtlasLocalHistoryMarksTests.EditOfSeveralFilesIsMarked;
begin
  Assert.AreEqual('Klasse verschieben', EditMark('Klasse verschieben',
    TArray<TAtlasFileChange>.Create(Edit('A.pas', 'a', 'b'), Edit('B.pas', 'a', 'a|b'))));
end;

procedure TAtlasLocalHistoryMarksTests.CreatedFileIsMarked;
begin
  Assert.AreEqual('Test-Unit anlegen', EditMark('Test-Unit anlegen',
    TArray<TAtlasFileChange>.Create(TAtlasFileChange.Created('ATests.pas', '', TextOf('unit ATests;')))));
end;

procedure TAtlasLocalHistoryMarksTests.InsertHelpIsNotMarked(const AOld, ANew: string);
begin
  Assert.AreEqual('-', EditMark('Einfügen', TArray<TAtlasFileChange>.Create(Edit('A.pas', AOld, ANew))));
end;

procedure TAtlasLocalHistoryMarksTests.ScatteredEditIsMarked(const AOld, ANew: string);
begin
  Assert.AreEqual('Methode extrahieren', EditMark('Methode extrahieren',
    TArray<TAtlasFileChange>.Create(Edit('A.pas', AOld, ANew))));
end;

procedure TAtlasLocalHistoryMarksTests.RenameIsAlwaysMarked;
begin
  Assert.AreEqual('Umbenennen: Alt → Neu', EditMark('Umbenennen: Alt → Neu',
    TArray<TAtlasFileChange>.Create(Edit('A.pas', 'a|Alt|c', 'a|Neu|c'))));
  Assert.IsFalse(TAtlasLocalHistoryMarks.IsRebuild('Umbenennen: Alt → Neu', '',
    TArray<TAtlasFileChange>.Create(Edit('A.pas', 'a|Alt|c', 'a|Neu|c'))), 'ohne Anfang ist jeder Name wie andere');
end;

procedure TAtlasLocalHistoryMarksTests.MarkKeepsTheTextsBefore;
var
  mMark: TAtlasLocalHistoryMark;
begin
  mMark := TAtlasLocalHistoryMarks.BeforeEdit('Unit aufteilen', TArray<TAtlasFileChange>.Create(
    Edit('A.pas', 'alt', 'neu'), TAtlasFileChange.Created('B.pas', '', TextOf('unit B;')),
    TAtlasFileChange.Deleted('C.pas', '', TextOf('unit C;'))));
  Assert.AreEqual<Integer>(2, Length(mMark.Buffers));
  Assert.AreEqual('A.pas', mMark.Buffers[0].FileName);
  Assert.AreEqual('alt', mMark.Buffers[0].Text);
  Assert.AreEqual('C.pas', mMark.Buffers[1].FileName);
  Assert.AreEqual('unit C;', mMark.Buffers[1].Text);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLocalHistoryMarksTests);

end.
