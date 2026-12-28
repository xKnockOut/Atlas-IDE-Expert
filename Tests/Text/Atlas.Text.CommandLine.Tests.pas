unit Atlas.Text.CommandLine.Tests;

// Tests für TTextCommandLine: Anführungszeichen nach CommandLineToArgvW,
// für Delphi-Programme (ParamStr) und für cmd.exe.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTextCommandLineTests = class
  public
    [Test]
    procedure PlainArgumentsStayUnchanged;
    [Test]
    procedure EmptyAndBlankArgumentsAreQuoted;
    [Test]
    procedure QuotesAndBackslashesFollowCommandLineToArgv;
    [Test]
    procedure JoinQuotesProgramAndArguments;
    [Test]
    procedure JoinArgumentsWithoutProgram;
    [Test]
    procedure ParamStrQuotingDropsQuotes;
    /// <summary>Steuerzeichen von cmd.exe stehen in Anführungszeichen, einfache Wörter bleiben ohne (#4364).</summary>
    [Test]
    [TestCase('&', 'a&b,"a&b"')]
    [TestCase('|', 'a|b,"a|b"')]
    [TestCase('<', 'a<b,"a<b"')]
    [TestCase('>', 'a>b,"a>b"')]
    [TestCase('^', 'a^b,"a^b"')]
    [TestCase('Klammern', '(x86),"(x86)"')]
    [TestCase('Ausrufezeichen', 'a!b!,"a!b!"')]
    [TestCase('Gleichheitszeichen', 'a=b,"a=b"')]
    [TestCase('Semikolon', 'a;b,"a;b"')]
    [TestCase('Leerzeichen und &', 'a & b,"a & b"')]
    [TestCase('leer', ',""')]
    [TestCase('Backslash am Ende', 'C:\R&D\,"C:\R&D\\"')]
    [TestCase('einfaches Wort', 'release,release')]
    [TestCase('Schalter', '/t:Build,/t:Build')]
    [TestCase('einfacher Pfad', 'C:\a_b\c-1.pas,C:\a_b\c-1.pas')]
    procedure CmdArgumentsAreShielded(const AArgument, AExpected: string);
    /// <summary>Das Programm steht immer in Anführungszeichen; Komma und Zeichen außerhalb von ASCII ebenso (#4364).
    /// </summary>
    [Test]
    procedure CmdProgramAndUnusualCharactersAreQuoted;
    /// <summary>", % und Steuerzeichen lassen sich für cmd.exe nicht schützen (#4364).</summary>
    [Test]
    procedure CmdRefusesWhatCannotBeShielded;
  end;

implementation

uses
  Atlas.Text.CommandLine;

procedure TTextCommandLineTests.PlainArgumentsStayUnchanged;
begin
  Assert.AreEqual('-Q', TTextCommandLine.Quote('-Q'));
  Assert.AreEqual('abc', TTextCommandLine.Quote('abc'));
  Assert.AreEqual('C:\a\b', TTextCommandLine.Quote('C:\a\b'), 'Backslashes ohne Anführungszeichen');
end;

procedure TTextCommandLineTests.EmptyAndBlankArgumentsAreQuoted;
begin
  Assert.AreEqual('""', TTextCommandLine.Quote(''));
  Assert.AreEqual('"a b"', TTextCommandLine.Quote('a b'));
  Assert.AreEqual('"a'#9'b"', TTextCommandLine.Quote('a'#9'b'));
  Assert.AreEqual('"C:\Program Files\x.dpr"', TTextCommandLine.Quote('C:\Program Files\x.dpr'));
end;

procedure TTextCommandLineTests.QuotesAndBackslashesFollowCommandLineToArgv;
begin
  Assert.AreEqual('"a\"b"', TTextCommandLine.Quote('a"b'));
  Assert.AreEqual('"a\\\"b c"', TTextCommandLine.Quote('a\"b c'), 'Backslash vor Anführungszeichen verdoppelt');
  Assert.AreEqual('"C:\Program Files\\"', TTextCommandLine.Quote('C:\Program Files\'),
    'Backslash vor dem schließenden Anführungszeichen verdoppelt');
  Assert.AreEqual('"-UC:\a b\\"', TTextCommandLine.Quote('-UC:\a b\'));
  Assert.AreEqual('"a\b c"', TTextCommandLine.Quote('a\b c'), 'Backslash in der Mitte bleibt einfach');
end;

procedure TTextCommandLineTests.JoinQuotesProgramAndArguments;
begin
  Assert.AreEqual('C:\Tools\pwsh.exe -File "Tools\Check Delphi12.ps1"',
    TTextCommandLine.Join('C:\Tools\pwsh.exe', TArray<string>.Create('-File', 'Tools\Check Delphi12.ps1')));
  Assert.AreEqual('"C:\Program Files\Git\git.exe"', TTextCommandLine.Join('C:\Program Files\Git\git.exe', nil),
    'ohne Argumente kein Leerzeichen am Ende');
  Assert.AreEqual('git.exe "" x', TTextCommandLine.Join('git.exe', TArray<string>.Create('', 'x')),
    'leeres Argument bleibt erhalten');
end;

procedure TTextCommandLineTests.JoinArgumentsWithoutProgram;
begin
  Assert.AreEqual('', TTextCommandLine.JoinArguments(nil));
  Assert.AreEqual('prepare "C:\a b\\"', TTextCommandLine.JoinArguments(TArray<string>.Create('prepare', 'C:\a b\')));
end;

procedure TTextCommandLineTests.ParamStrQuotingDropsQuotes;
begin
  Assert.AreEqual('"--xmlfile:C:\Mit Leer\r.xml"', TTextCommandLine.QuoteForParamStr('--xmlfile:C:\Mit Leer\r.xml'));
  Assert.AreEqual('--run:A.B', TTextCommandLine.QuoteForParamStr('--run:A.B'));
  Assert.AreEqual('"a bc"', TTextCommandLine.QuoteForParamStr('a "b"c'), 'Anführungszeichen fallen weg');
  Assert.AreEqual('"C:\x y\"', TTextCommandLine.QuoteForParamStr('C:\x y\'), 'Backslash ohne Sonderrolle');
end;

procedure TTextCommandLineTests.CmdArgumentsAreShielded(const AArgument, AExpected: string);
var
  mLine, mRefused: string;
begin
  Assert.IsTrue(TTextCommandLine.TryJoinForCmd('b.cmd', TArray<string>.Create(AArgument), mLine, mRefused));
  Assert.AreEqual('"b.cmd" ' + AExpected, mLine);
  Assert.AreEqual('', mRefused);
end;

procedure TTextCommandLineTests.CmdProgramAndUnusualCharactersAreQuoted;
var
  mLine, mRefused: string;
begin
  Assert.IsTrue(TTextCommandLine.TryJoinForCmd('C:\Dev\R&D\build.cmd', nil, mLine, mRefused));
  Assert.AreEqual('"C:\Dev\R&D\build.cmd"', mLine);
  Assert.IsTrue(TTextCommandLine.TryJoinForCmd('Tools/build.cmd', TArray<string>.Create('a,b', 'c'), mLine, mRefused));
  Assert.AreEqual('"Tools/build.cmd" "a,b" c', mLine);
  Assert.IsTrue(TTextCommandLine.TryJoinForCmd('b.cmd', TArray<string>.Create('Größe', '日本'), mLine, mRefused));
  Assert.AreEqual('"b.cmd" "Größe" "日本"', mLine, 'Zeichen außerhalb von ASCII');
end;

procedure TTextCommandLineTests.CmdRefusesWhatCannotBeShielded;
var
  mBad, mLine, mRefused: string;
begin
  for mBad in TArray<string>.Create('a"b', '%TEMP%', '50%', 'a'#13#10'b', 'a'#10'b', 'a'#0'b') do
  begin
    Assert.IsFalse(TTextCommandLine.TryJoinForCmd('b.cmd', TArray<string>.Create('x', mBad), mLine, mRefused), mBad);
    Assert.AreEqual(mBad, mRefused);
    Assert.AreEqual('', mLine, 'keine halbe Befehlszeile');
  end;
  Assert.IsFalse(TTextCommandLine.TryJoinForCmd('C:\100%\b.cmd', nil, mLine, mRefused), 'auch im Programmpfad');
  Assert.AreEqual('C:\100%\b.cmd', mRefused);
end;

initialization
  TDUnitX.RegisterTestFixture(TTextCommandLineTests);

end.
