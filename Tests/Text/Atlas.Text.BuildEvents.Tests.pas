unit Atlas.Text.BuildEvents.Tests;

// Tests der Auswertung von Build-Ereignissen (#3950), gemeinsam für die Prüfregel release-build-events und den
// Release-Wächter: absolute Pfade, Lage unter dem Projektordner, ungeprüfte Dateibefehle und der Rückgabewert des
// letzten Befehls.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTextBuildEventsTests = class
  public
    [Test]
    procedure AbsolutePathsFindsDriveAndUncPaths;
    /// <summary>Makros, relative Pfade und Laufwerksbuchstaben mitten im Wort sind keine absoluten Pfade.</summary>
    [Test]
    procedure AbsolutePathsSkipsMacrosAndRelativePaths;
    [Test]
    procedure AbsolutePathsKeepsQuotedSpaces;
    /// <summary>Ohne Anführungszeichen endet ein Pfad auch an den Zeichen, die cmd als Trenner oder Verknüpfung liest.
    /// </summary>
    [Test]
    procedure AbsolutePathsEndAtOperators;
    /// <summary>Kommentarzeilen (rem, @rem, ::, @::) führt cmd nicht aus; ihre Pfade zählen nicht.</summary>
    [Test]
    procedure AbsolutePathsSkipsCommentLines;
    [Test]
    procedure IsBelowComparesWholeFolders;
    /// <summary>".." und "." sind aufgelöst: Was am Ende im Projektordner liegt, gehört dazu.</summary>
    [Test]
    procedure IsBelowResolvesParentFolders;
    /// <summary>Der Ordner selbst und ein Projekt im Stamm eines Laufwerks oder einer Freigabe.</summary>
    [Test]
    procedure IsBelowKnowsTheFolderItselfAndDriveRoots;
    [Test]
    procedure UncheckedCommandsNamesWordAndLine;
    /// <summary>errorlevel in der nächsten Zeile, "||" in der Zeile oder der letzte Befehl gelten als geprüft.
    /// </summary>
    [Test]
    procedure CheckedCommandsStaySilent;
    /// <summary>errorlevel in derselben Zeile wertet den Befehl aus.</summary>
    [Test]
    procedure ErrorLevelInTheSameLineCounts;
    /// <summary>Eine Kommentarzeile hinter dem letzten Befehl macht ihn nicht zum vorletzten.</summary>
    [Test]
    procedure CommentLinesAreNoCommands;
    [Test]
    procedure LastCommandCountsWhenExitCodeIsIgnored;
    [Test]
    procedure IgnoresExitCodeReadsBothProperties;
    /// <summary>Text einer .dproj mit und ohne eines der drei Ereignisse.</summary>
    [Test]
    procedure MentionsFindsEachEvent;
    /// <summary>Ein wörtlich über den Projektordner nach oben führender Pfad zieht mit dem Projekt um.</summary>
    [Test]
    procedure StartsAtFollowsTheFolderUpwards;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.BuildEvents;

const
  cLf = #13#10;

function Joined(const AItems: TArray<string>): string;
begin
  Result := string.Join('|', AItems);
end;

function Commands(const AItems: TArray<TBuildEventCommand>): string;
var
  mItem: TBuildEventCommand;
begin
  Result := '';
  for mItem in AItems do
  begin
    Result := Result + mItem.Name + '@' + IntToStr(mItem.Line) + ';';
  end;
end;

{ TTextBuildEventsTests }

procedure TTextBuildEventsTests.AbsolutePathsFindsDriveAndUncPaths;
begin
  Assert.AreEqual('C:\Tools\Kasse\|\\server\share\out', Joined(TBuildEventScan.AbsolutePaths(
    'copy "$(OUTPUTPATH)" C:\Tools\Kasse\' + cLf + 'xcopy a.dll \\server\share\out')));
  Assert.AreEqual('d:/deploy', Joined(TBuildEventScan.AbsolutePaths('copy x d:/deploy')));
end;

procedure TTextBuildEventsTests.AbsolutePathsSkipsMacrosAndRelativePaths;
begin
  Assert.AreEqual('', Joined(TBuildEventScan.AbsolutePaths(
    'copy "$(OUTPUTPATH)" "$(PROJECTDIR)\..\Deploy\"' + cLf + 'copy a.dll ..\out\' + cLf + 'echo abc:\x')));
end;

procedure TTextBuildEventsTests.AbsolutePathsKeepsQuotedSpaces;
begin
  Assert.AreEqual('C:\Program Files\Kasse\a.ini', Joined(TBuildEventScan.AbsolutePaths(
    'copy "C:\Program Files\Kasse\a.ini" .')));
end;

procedure TTextBuildEventsTests.AbsolutePathsEndAtOperators;
begin
  Assert.AreEqual('C:\Out\', Joined(TBuildEventScan.AbsolutePaths('copy a.dll C:\Out\&&echo fertig')));
  Assert.AreEqual('C:\a.txt|C:\b.txt', Joined(TBuildEventScan.AbsolutePaths('type C:\a.txt>C:\b.txt')));
  Assert.AreEqual('C:\Eins|D:\Zwei', Joined(TBuildEventScan.AbsolutePaths('set PATH=C:\Eins;D:\Zwei')));
  Assert.AreEqual('C:\Tools\sign.exe', Joined(TBuildEventScan.AbsolutePaths('echo los&C:\Tools\sign.exe a.exe')));
  Assert.AreEqual('C:\Eins & Zwei\', Joined(TBuildEventScan.AbsolutePaths('copy a.dll "C:\Eins & Zwei\"')));
end;

procedure TTextBuildEventsTests.AbsolutePathsSkipsCommentLines;
begin
  Assert.AreEqual('', Joined(TBuildEventScan.AbsolutePaths('rem frueher: copy x C:\Alt\' + cLf + ':: C:\Alt' + cLf +
    '  @rem C:\Alt' + cLf + '@ :: C:\Alt' + cLf + 'REM'#9'\\server\alt')));
  Assert.AreEqual('C:\Neu', Joined(TBuildEventScan.AbsolutePaths('rem copy x "C:\Alt' + cLf + 'copy x C:\Neu')),
    'die Zeile nach dem Kommentar zählt');
  Assert.AreEqual('C:\Neu', Joined(TBuildEventScan.AbsolutePaths('remove C:\Neu')), 'nur das ganze Wort rem');
end;

procedure TTextBuildEventsTests.IsBelowResolvesParentFolders;
begin
  Assert.IsTrue(TBuildEventScan.IsBelow('C:\P\Sub\..\x', 'C:\P'));
  Assert.IsTrue(TBuildEventScan.IsBelow('C:\P\.\Sub\\x', 'C:\P'));
  Assert.IsTrue(TBuildEventScan.IsBelow('C:\P\Sub\..', 'C:\P'));
  Assert.IsFalse(TBuildEventScan.IsBelow('C:\P\Sub\..\..\x', 'C:\P'));
  Assert.IsTrue(TBuildEventScan.IsBelow('C:\..\P\x', 'C:\P'), 'über den Stamm hinaus geht es nicht');
  Assert.IsTrue(TBuildEventScan.IsBelow('C:\P\a..b\x', 'C:\P'), 'zwei Punkte im Namen');
end;

procedure TTextBuildEventsTests.IsBelowKnowsTheFolderItselfAndDriveRoots;
begin
  Assert.IsTrue(TBuildEventScan.IsBelow('C:\P\', 'C:\P'));
  Assert.IsTrue(TBuildEventScan.IsBelow('C:\P', 'C:\P\'));
  Assert.IsTrue(TBuildEventScan.IsBelow('C:\Sub\y', 'C:\'));
  Assert.IsFalse(TBuildEventScan.IsBelow('D:\Sub\y', 'C:\'));
  Assert.IsTrue(TBuildEventScan.IsBelow('\\srv\Quellen\P\x\..\y', '\\srv\Quellen\P'));
  Assert.IsFalse(TBuildEventScan.IsBelow('\\srv\Quellen\P\..\y', '\\srv\Quellen\P'));
end;

procedure TTextBuildEventsTests.IsBelowComparesWholeFolders;
begin
  Assert.IsTrue(TBuildEventScan.IsBelow('C:\P\Deploy\a.dll', 'C:\P'));
  Assert.IsTrue(TBuildEventScan.IsBelow('c:/p/Deploy', 'C:\P\'));
  Assert.IsFalse(TBuildEventScan.IsBelow('C:\Projekte\a.dll', 'C:\P'));
  Assert.IsFalse(TBuildEventScan.IsBelow('C:\P\..\Tools\a.dll', 'C:\P'));
  Assert.IsFalse(TBuildEventScan.IsBelow('C:\Tools', ''));
end;

procedure TTextBuildEventsTests.UncheckedCommandsNamesWordAndLine;
begin
  Assert.AreEqual('copy@1;xcopy@3;', Commands(TBuildEventScan.UncheckedCommands(
    'copy a b' + cLf + 'rem Kommentar' + cLf + '@XCopy.exe c d' + cLf + 'echo fertig', False)));
end;

procedure TTextBuildEventsTests.CheckedCommandsStaySilent;
begin
  Assert.AreEqual('', Commands(TBuildEventScan.UncheckedCommands(
    'copy a b' + cLf + 'if errorlevel 1 exit 1' + cLf + 'del c || exit 1' + cLf + 'robocopy d e', False)));
end;

procedure TTextBuildEventsTests.ErrorLevelInTheSameLineCounts;
begin
  Assert.AreEqual('', Commands(TBuildEventScan.UncheckedCommands('copy a b & if errorlevel 1 exit 1' + cLf +
    'echo fertig', False)));
end;

procedure TTextBuildEventsTests.CommentLinesAreNoCommands;
begin
  Assert.AreEqual('', Commands(TBuildEventScan.UncheckedCommands('copy a b' + cLf + '@rem fertig' + cLf + '@:: Ende' +
    cLf + 'rem'#9'Ende', False)));
  Assert.AreEqual('', Commands(TBuildEventScan.UncheckedCommands('copy a b' + cLf + '@rem Fehler prüfen' + cLf +
    'if errorlevel 1 exit 1' + cLf + 'echo fertig', False)));
end;

procedure TTextBuildEventsTests.LastCommandCountsWhenExitCodeIsIgnored;
begin
  Assert.AreEqual('robocopy@2;', Commands(TBuildEventScan.UncheckedCommands('echo los' + cLf + 'robocopy d e' +
    cLf + ':: Ende', True)));
end;

procedure TTextBuildEventsTests.IgnoresExitCodeReadsBothProperties;
begin
  Assert.IsTrue(TBuildEventScan.IgnoresExitCode(' True ', ''));
  Assert.IsTrue(TBuildEventScan.IgnoresExitCode('', 'false'));
  Assert.IsFalse(TBuildEventScan.IgnoresExitCode('false', 'true'));
  Assert.IsFalse(TBuildEventScan.IgnoresExitCode('', ''));
end;

procedure TTextBuildEventsTests.MentionsFindsEachEvent;
var
  mEvent: string;
begin
  for mEvent in TBuildEventScan.cEvents do
  begin
    Assert.IsTrue(TBuildEventScan.Mentions('<Project><' + LowerCase(mEvent) + '>echo</' + mEvent + '></Project>'),
      mEvent);
  end;
  Assert.IsFalse(TBuildEventScan.Mentions('<Project><DCC_Define>DEBUG</DCC_Define></Project>'));
  Assert.IsFalse(TBuildEventScan.Mentions(''));
end;

procedure TTextBuildEventsTests.StartsAtFollowsTheFolderUpwards;
begin
  Assert.IsTrue(TBuildEventScan.StartsAt('C:\P\Sub\a.dll', 'C:\P'), 'darunter');
  Assert.IsTrue(TBuildEventScan.StartsAt('c:\p\..\tools\build.cmd', 'C:\P\'), 'nach oben');
  Assert.IsTrue(TBuildEventScan.StartsAt('C:/P/../tools/build.cmd', 'C:\P'), 'mit /');
  Assert.IsFalse(TBuildEventScan.StartsAt('C:\tools\build.cmd', 'C:\P'));
  Assert.IsFalse(TBuildEventScan.StartsAt('C:\P2\..\tools\build.cmd', 'C:\P'));
  Assert.IsFalse(TBuildEventScan.StartsAt('C:\..\tools', ''));
end;

end.
