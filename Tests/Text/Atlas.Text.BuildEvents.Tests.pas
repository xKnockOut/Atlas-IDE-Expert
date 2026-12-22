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
    [Test]
    procedure IsBelowComparesWholeFolders;
    [Test]
    procedure UncheckedCommandsNamesWordAndLine;
    /// <summary>errorlevel in der nächsten Zeile, "||" in der Zeile oder der letzte Befehl gelten als geprüft.
    /// </summary>
    [Test]
    procedure CheckedCommandsStaySilent;
    /// <summary>errorlevel in derselben Zeile wertet den Befehl aus.</summary>
    [Test]
    procedure ErrorLevelInTheSameLineCounts;
    [Test]
    procedure LastCommandCountsWhenExitCodeIsIgnored;
    [Test]
    procedure IgnoresExitCodeReadsBothProperties;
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

end.
