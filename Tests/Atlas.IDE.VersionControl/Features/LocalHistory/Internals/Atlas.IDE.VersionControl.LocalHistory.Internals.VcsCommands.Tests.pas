unit Atlas.IDE.VersionControl.LocalHistory.Internals.VcsCommands.Tests;

// Befehle der Versionsverwaltung, vor denen der lokale Verlauf eine Marke setzt (#4005): Programm und Unterbefehl
// hinter den globalen Optionen, nur Befehle, die Dateien der Arbeitskopie ändern.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLocalHistoryVcsCommandsTests = class
  private
    /// <summary>Name der Marke zum Aufruf ACommand („Programm|Argument|Argument“); '' ohne.</summary>
    function NameOf(const ACommand: string): string;
  public
    /// <summary>Befehle, die Dateien ändern, heißen „Programm Unterbefehl“.</summary>
    [Test]
    [TestCase('Pull', 'git|pull|--ff-only,git pull')]
    [TestCase('Checkout', 'git|checkout|--quiet|main,git checkout')]
    [TestCase('Merge', 'git|merge|--no-edit|main,git merge')]
    [TestCase('Beiseitelegen', 'git|stash|push|-m|Text,git stash')]
    [TestCase('Beiseitelegen ohne Unterbefehl', 'git|stash,git stash')]
    [TestCase('Update', 'svn|update|.,svn update')]
    [TestCase('Switch', 'svn|switch|^/trunk,svn switch')]
    [TestCase('SVN-Merge', 'svn|merge|^/trunk|.,svn merge')]
    procedure ChangingCommands(const ACommand, AExpected: string);
    /// <summary>Globale Optionen vor dem Unterbefehl zählen nicht, auch nicht ihr Wert.</summary>
    [Test]
    [TestCase('Wie Atlas aufruft', 'git|--no-optional-locks|-c|core.quotepath=off|-c|color.ui=false|pull,git pull')]
    [TestCase('Ordner mit dem Namen eines Befehls', 'git|-C|merge|status,')]
    [TestCase('Lange Optionen mit eigenem Wert', 'git|--git-dir|pull|--work-tree|x|checkout|main,git checkout')]
    [TestCase('Lange Option mit Wert dahinter', 'git|--git-dir=x|checkout|main,git checkout')]
    [TestCase('SVN', 'svn|--non-interactive|--username|merge|update,svn update')]
    procedure GlobalOptionsAreSkipped(const ACommand, AExpected: string);
    /// <summary>Lesende Befehle und der Abbruch eines Merges setzen keine Marke.</summary>
    [Test]
    [TestCase('Status', 'git|status')]
    [TestCase('Liste', 'git|stash|list|--format=%H')]
    [TestCase('Ansicht', 'git|stash|show|-p')]
    [TestCase('Verworfen', 'git|stash|drop')]
    [TestCase('Abbruch', 'git|merge|--abort')]
    [TestCase('Probe', 'svn|merge|--dry-run|^/trunk')]
    [TestCase('Neuer Ordner', 'svn|checkout|https://example.org/svn/trunk|C:/Neu')]
    [TestCase('Merge-Basis', 'git|merge-base|main|HEAD')]
    [TestCase('Ohne Befehl', 'git|--version')]
    [TestCase('Nur Programm', 'svn')]
    [TestCase('Anderes Programm', 'ssh|pull')]
    procedure OtherCommandsSetNoMark(const ACommand: string);
    /// <summary>Das Programm steht mit vollem Pfad da, mit beiden Trennern und Endung.</summary>
    [Test]
    [TestCase('Windows', 'C:\Program Files\Git\cmd\GIT.EXE|pull,git pull')]
    [TestCase('Schrägstriche', 'C:/Tools/svn.exe|update,svn update')]
    [TestCase('Linux', '/usr/bin/git|pull,git pull')]
    procedure ProgramIsRecognizedByItsName(const ACommand, AExpected: string);
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.VersionControl.LocalHistory.Internals.VcsCommands;

{ TAtlasLocalHistoryVcsCommandsTests }

function TAtlasLocalHistoryVcsCommandsTests.NameOf(const ACommand: string): string;
var
  mParts: TArray<string>;
begin
  mParts := ACommand.Split(['|']);
  Result := TAtlasLocalHistoryVcsCommands.NameOf(mParts[0], Copy(mParts, 1, Length(mParts) - 1));
end;

procedure TAtlasLocalHistoryVcsCommandsTests.ChangingCommands(const ACommand, AExpected: string);
begin
  Assert.AreEqual(AExpected, NameOf(ACommand));
end;

procedure TAtlasLocalHistoryVcsCommandsTests.GlobalOptionsAreSkipped(const ACommand, AExpected: string);
begin
  Assert.AreEqual(AExpected, NameOf(ACommand));
end;

procedure TAtlasLocalHistoryVcsCommandsTests.OtherCommandsSetNoMark(const ACommand: string);
begin
  Assert.AreEqual('', NameOf(ACommand));
end;

procedure TAtlasLocalHistoryVcsCommandsTests.ProgramIsRecognizedByItsName(const ACommand, AExpected: string);
begin
  Assert.AreEqual(AExpected, NameOf(ACommand));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLocalHistoryVcsCommandsTests);

end.
