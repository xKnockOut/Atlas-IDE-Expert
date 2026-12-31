unit Atlas.IDE.Build.Tasks.Internals.Commands.Tests;

// Tests für die Befehlszeile von Projektaufgaben (#900): Programmsuche über
// Arbeitsordner, PATH und PATHEXT, Umgebung, Anführungszeichen nach
// CommandLineToArgvW und der Umweg über cmd.exe für .bat/.cmd.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTaskCommandsTests = class
  public
    [Test]
    procedure ProgramIsFoundInCwdThenPathWithExtensions;
    [Test]
    procedure ProgramWithPathIsResolvedAgainstCwd;
    [Test]
    procedure MissingProgramGivesEmpty;
    [Test]
    procedure EnvironmentIsOverwrittenAndExtended;
    [Test]
    procedure BatchFilesRunThroughCmd;
    /// <summary>Ein &amp; im Ordner- oder Dateinamen bleibt Teil des Namens (#4364).</summary>
    [Test]
    procedure BatchFilesKeepShellCharactersInNames;
    /// <summary>Was sich für cmd.exe nicht schützen lässt, ergibt keine Befehlszeile (#4364).</summary>
    [Test]
    procedure BatchFilesRefuseQuotesAndVariables;
    /// <summary>Programme ohne cmd.exe bekommen auch " und % (#4364).</summary>
    [Test]
    procedure ProgramsTakeEveryArgument;
    /// <summary>cmd /c mit Batchdatei nimmt denselben Weg wie die Batchdatei selbst (#4364).</summary>
    [Test]
    procedure ShellCallOfABatchFileIsUnwrapped;
    /// <summary>Eine freie Befehlszeile für cmd bleibt, wie sie dasteht (#4364).</summary>
    [Test]
    procedure FreeShellLinesStay;
    /// <summary>In einer freien Befehlszeile wirken nur die Zeichen, die in der atlas.json stehen (#4364).</summary>
    [Test]
    procedure FreeShellLinesRefuseInsertedShellCharacters;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.Tasks.Internals.Matchers,
  Atlas.IDE.Build.Tasks.Internals.Commands;

function Native(const APath: string): string;
begin
  Result := StringReplace(APath, '\', PathDelim, [rfReplaceAll]);
end;

function ExistsIn(const AFiles: TArray<string>): TAtlasTaskFileExists;
begin
  Result :=
    function(const AFileName: string): Boolean
    var
      Item: string;
    begin
      for Item in AFiles do
      begin
        if SameText(Native(Item), Native(AFileName)) then
        begin
          Exit(True);
        end;
      end;
      Result := False;
    end;
end;

/// <summary>Befehlszeile für AProgram; prüft, dass sie zustande kommt und ob sie über cmd.exe läuft.</summary>
function LineOf(const AProgram: string; const AArgs: TArray<string>; AThroughShell: Boolean): string;
var
  mLine: TAtlasTaskCommandLine;
begin
  Assert.IsTrue(TAtlasTaskCommands.TryBuildCommandLine(AProgram, AArgs, AArgs, mLine), 'abgelehnt: ' + mLine.Refused);
  Assert.AreEqual(AThroughShell, mLine.ThroughShell, 'über cmd.exe');
  Result := mLine.Text;
end;

/// <summary>Programm und Argumente nach UnwrapShell, mit | getrennt; AWritten: Argumente wie in der atlas.json. Auf
/// der Platte liegen nur AFiles.</summary>
function Unwrapped(const AProgram: string; const AArgs, AWritten, AFiles: TArray<string>): string; overload;
var
  mProgram: string;
  mArgs: TArray<string>;
  mExists: TAtlasTaskFileExists;
  mFind: TAtlasTaskFindProgram;
begin
  mExists := ExistsIn(AFiles);
  mFind :=
    function(const ACommand: string): string
    begin
      Result := TAtlasTaskCommands.FindProgram(ACommand, 'C:\Proj', '', '', mExists);
    end;
  mProgram := AProgram;
  mArgs := AArgs;
  TAtlasTaskCommands.UnwrapShell(mFind, AWritten, mProgram, mArgs);
  mProgram := StringReplace(mProgram, PathDelim, '\', [rfReplaceAll]);
  Result := string.Join('|', TArray<string>.Create(mProgram) + mArgs);
end;

/// <summary>Wie oben für Argumente ohne Variablen.</summary>
function Unwrapped(const AProgram: string; const AArgs, AFiles: TArray<string>): string; overload;
begin
  Result := Unwrapped(AProgram, AArgs, AArgs, AFiles);
end;

/// <summary>Abgelehntes Wort einer freien Befehlszeile für cmd; '' wenn sie laufen darf.</summary>
function RefusedInShell(const AArgs, AWritten: TArray<string>): string;
var
  mLine: TAtlasTaskCommandLine;
begin
  Assert.AreEqual(not TAtlasTaskCommands.TryBuildCommandLine('C:\Windows\System32\cmd.exe', AArgs, AWritten, mLine),
    mLine.Refused <> '');
  Result := mLine.Refused;
end;

{ TAtlasTaskCommandsTests }

procedure TAtlasTaskCommandsTests.ProgramIsFoundInCwdThenPathWithExtensions;
var
  mExists: TAtlasTaskFileExists;
begin
  mExists := ExistsIn(TArray<string>.Create('C:\Tools\pwsh.exe', 'C:\Proj\build.cmd', 'C:\Bin\pwsh.exe'));
  Assert.AreEqual(Native('C:\Tools\pwsh.exe'), TAtlasTaskCommands.FindProgram('pwsh', 'C:\Proj',
    'C:\Tools;"C:\Bin"', '.COM;.EXE;.BAT;.CMD', mExists), 'PATH in Reihenfolge');
  Assert.AreEqual(Native('C:\Proj\build.cmd'), TAtlasTaskCommands.FindProgram('build', 'C:\Proj', 'C:\Tools',
    '.COM;.EXE;.BAT;.CMD', mExists), 'der Arbeitsordner zuerst');
  Assert.AreEqual(Native('C:\Tools\pwsh.exe'), TAtlasTaskCommands.FindProgram('pwsh.exe', '', 'C:\Tools', '',
    mExists), 'mit Endung und ohne PATHEXT');
  Assert.AreEqual(Native('C:\Bin\pwsh.exe'), TAtlasTaskCommands.FindProgram('pwsh', '', ';;C:\Bin\', '', mExists),
    'leere Einträge und Trenner am Ende');
end;

procedure TAtlasTaskCommandsTests.ProgramWithPathIsResolvedAgainstCwd;
var
  mExists: TAtlasTaskFileExists;
begin
  mExists := ExistsIn(TArray<string>.Create('C:\Proj\Tools\Check.cmd', 'D:\x\run.exe'));
  Assert.AreEqual(Native('C:\Proj\Tools\Check.cmd'), TAtlasTaskCommands.FindProgram('Tools\Check', 'C:\Proj',
    'D:\x', '.exe;.cmd', mExists), 'relativ zum Arbeitsordner, nicht in PATH');
  Assert.AreEqual(Native('D:\x\run.exe'), Native(TAtlasTaskCommands.FindProgram('D:\x\run', 'C:\Proj', '',
    '.exe', mExists)), 'mit Laufwerk');
  Assert.AreEqual('', TAtlasTaskCommands.FindProgram('x\run', 'C:\Proj', 'D:\', '.exe', mExists),
    'ein Pfadteil sucht nicht in PATH');
end;

procedure TAtlasTaskCommandsTests.MissingProgramGivesEmpty;
var
  mExists: TAtlasTaskFileExists;
begin
  mExists := ExistsIn(nil);
  Assert.AreEqual('', TAtlasTaskCommands.FindProgram('pwsh', 'C:\Proj', 'C:\Tools', '.exe', mExists));
  Assert.AreEqual('', TAtlasTaskCommands.FindProgram('  ', 'C:\Proj', 'C:\Tools', '.exe', mExists), 'leer');
end;

procedure TAtlasTaskCommandsTests.EnvironmentIsOverwrittenAndExtended;
var
  mMerged: TArray<string>;
begin
  mMerged := TAtlasTaskCommands.MergeEnvironment(TArray<string>.Create('=C:=C:\', 'Path=C:\Windows', 'TEMP=C:\t'),
    TArray<string>.Create('PATH', 'ATLAS_CI', ' '), TArray<string>.Create('C:\Tools', '1', 'leer'));
  Assert.AreEqual(4, Integer(Length(mMerged)));
  Assert.AreEqual('=C:=C:\', mMerged[0], 'Laufwerkseinträge bleiben');
  Assert.AreEqual('PATH=C:\Tools', mMerged[1], 'ohne Groß-/Kleinschreibung ersetzt');
  Assert.AreEqual('TEMP=C:\t', mMerged[2]);
  Assert.AreEqual('ATLAS_CI=1', mMerged[3], 'neu angehängt; leere Namen entfallen');
end;

procedure TAtlasTaskCommandsTests.BatchFilesRunThroughCmd;
begin
  Assert.AreEqual('C:\Tools\pwsh.exe -File "Tools\Check Delphi12.ps1"',
    LineOf('C:\Tools\pwsh.exe', TArray<string>.Create('-File', 'Tools\Check Delphi12.ps1'), False));
  Assert.AreEqual('cmd.exe /d /v:off /s /c ""C:\My Proj\build.cmd" release"',
    LineOf('C:\My Proj\build.cmd', TArray<string>.Create('release'), True));
  Assert.IsTrue(TAtlasTaskCommands.IsBatch('C:\x\Build.CMD'));
  Assert.IsTrue(TAtlasTaskCommands.IsBatch('run.bat'));
  Assert.IsFalse(TAtlasTaskCommands.IsBatch('pwsh.exe'));
end;

procedure TAtlasTaskCommandsTests.BatchFilesKeepShellCharactersInNames;
begin
  Assert.AreEqual('cmd.exe /d /v:off /s /c ""C:\Dev\R&D\App\build.cmd" "C:\Dev\R&D\App""',
    LineOf('C:\Dev\R&D\App\build.cmd', TArray<string>.Create('C:\Dev\R&D\App'), True));
  Assert.AreEqual('cmd.exe /d /v:off /s /c ""C:\Src\lint.cmd" "C:\Src\a&calc&.pas""',
    LineOf('C:\Src\lint.cmd', TArray<string>.Create('C:\Src\a&calc&.pas'), True));
end;

procedure TAtlasTaskCommandsTests.BatchFilesRefuseQuotesAndVariables;
var
  mLine: TAtlasTaskCommandLine;
begin
  Assert.IsFalse(TAtlasTaskCommands.TryBuildCommandLine('C:\b.cmd', TArray<string>.Create('ok', 'a"&calc'), nil,
    mLine));
  Assert.AreEqual('a"&calc', mLine.Refused);
  Assert.AreEqual('', mLine.Text);
  Assert.IsFalse(TAtlasTaskCommands.TryBuildCommandLine('C:\b.bat', TArray<string>.Create('50%TEMP%'), nil, mLine));
  Assert.AreEqual('50%TEMP%', mLine.Refused);
end;

procedure TAtlasTaskCommandsTests.ProgramsTakeEveryArgument;
begin
  Assert.AreEqual('C:\t.exe "a\"b" %TEMP% a&b', LineOf('C:\t.exe', TArray<string>.Create('a"b', '%TEMP%', 'a&b'),
    False));
end;

procedure TAtlasTaskCommandsTests.ShellCallOfABatchFileIsUnwrapped;
const
  cShell = 'C:\Windows\System32\cmd.exe';
var
  mFiles: TArray<string>;
begin
  mFiles := TArray<string>.Create('C:\Proj\Tools\Build All.cmd', 'C:\Proj\run.bat');
  Assert.AreEqual('C:\Proj\Tools\Build All.cmd|a&b', Unwrapped(cShell, TArray<string>.Create('/c',
    'Tools\Build All.cmd', 'a&b'), TArray<string>.Create('/c', 'Tools\Build All.cmd', '${file}'), mFiles),
    'das & kommt aus einem Dateinamen');
  Assert.AreEqual('C:\Proj\run.bat', Unwrapped(cShell, TArray<string>.Create('/D', '/s', '/C', 'run.bat'), mFiles));
end;

procedure TAtlasTaskCommandsTests.FreeShellLinesStay;
const
  cShell = 'C:\Windows\System32\cmd.exe';
var
  mFiles: TArray<string>;
begin
  mFiles := TArray<string>.Create('C:\Proj\a.cmd');
  Assert.AreEqual(cShell + '|/c|dir', Unwrapped(cShell, TArray<string>.Create('/c', 'dir'), mFiles));
  Assert.AreEqual(cShell + '|/c|call a.cmd', Unwrapped(cShell, TArray<string>.Create('/c', 'call a.cmd'), mFiles),
    'Befehl in einem Wort');
  Assert.AreEqual(cShell + '|/c|a.cmd|&&|b.cmd', Unwrapped(cShell, TArray<string>.Create('/c', 'a.cmd', '&&',
    'b.cmd'), mFiles), 'Verkettung');
  Assert.AreEqual(cShell + '|/c|a.cmd|2>nul', Unwrapped(cShell, TArray<string>.Create('/c', 'a.cmd', '2>nul'),
    mFiles), 'Umleitung');
  Assert.AreEqual(cShell + '|/c|a.cmd|x>log.txt', Unwrapped(cShell, TArray<string>.Create('/c', 'a.cmd',
    'x>log.txt'), mFiles), 'Umleitung im Wort');
  Assert.AreEqual(cShell + '|/c|a.cmd|%USERNAME%', Unwrapped(cShell, TArray<string>.Create('/c', 'a.cmd',
    '%USERNAME%'), mFiles), 'Variable von cmd');
  Assert.AreEqual(cShell + '|/k|a.cmd', Unwrapped(cShell, TArray<string>.Create('/k', 'a.cmd'), mFiles));
  Assert.AreEqual(cShell + '|/c', Unwrapped(cShell, TArray<string>.Create('/c'), mFiles));
  Assert.AreEqual(cShell, Unwrapped(cShell, nil, mFiles));
  Assert.AreEqual('C:\t.exe|/c|a.cmd', Unwrapped('C:\t.exe', TArray<string>.Create('/c', 'a.cmd'), mFiles),
    'nur cmd.exe');
end;

procedure TAtlasTaskCommandsTests.FreeShellLinesRefuseInsertedShellCharacters;
const
  cBad = 'C:\Src\a&calc&.pas';
begin
  Assert.AreEqual('', RefusedInShell(TArray<string>.Create('/c', 'type', 'C:\Program Files (x86)\a.pas', '>x.log'),
    TArray<string>.Create('/c', 'type', '${file}', '>x.log')), 'Klammern und Leerzeichen');
  Assert.AreEqual('', RefusedInShell(TArray<string>.Create('/c', 'a.cmd&b.cmd', '%TEMP%'), TArray<string>.Create('/c',
    'a.cmd&b.cmd', '%TEMP%')), 'so geschrieben');
  Assert.AreEqual(cBad, RefusedInShell(TArray<string>.Create('/c', 'type', cBad), TArray<string>.Create('/c', 'type',
    '${file}')));
  Assert.AreEqual('x&' + cBad, RefusedInShell(TArray<string>.Create('/c', 'x&' + cBad), TArray<string>.Create('/c',
    'x&${file}')), 'zusätzlich zu geschriebenen Zeichen');
  Assert.AreEqual('C:\%X%', RefusedInShell(TArray<string>.Create('/c', 'dir', 'C:\%X%'), TArray<string>.Create('/c',
    'dir', '${projectDir}')));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTaskCommandsTests);

end.
