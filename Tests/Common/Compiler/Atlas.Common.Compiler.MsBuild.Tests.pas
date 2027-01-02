unit Atlas.Common.Compiler.MsBuild.Tests;

// Tests des Baus mit MSBuild (#2303): Batch und Antwortdatei eines Laufs, Meldungen aus dem Protokoll (doppelte
// Nummer, Projekt in Klammern, Meldungen von MSBuild selbst).

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Process.Contract;

type
  [TestFixture]
  TMsBuildTests = class
  private
    function Single(const ALine: string): TCompilerMessage;
  public
    [Test]
    procedure ScriptLoadsTheInstallationFirst;
    [Test]
    procedure ResponseFileNamesProjectAndTarget;
    [Test]
    procedure ResponseFileLeavesOpenWhatTheProjectDecides;
    [Test]
    procedure ResponseFileWritesUtf8Log;
    [Test]
    procedure RequestRunsInItsFolderInTheBackground;
    [Test]
    procedure ReadsCompilerLines;
    [Test]
    procedure ReadsHints;
    /// <summary>Eckige Klammern im Pfad des Projekts gehören nicht zur Meldung.</summary>
    [Test]
    procedure ProjectWithBracketsIsCutOff;
    /// <summary>Fehler von rc.exe behält Datei und Zeile und verdrängt „exited with code“.</summary>
    [Test]
    procedure ReadsMessagesOfOtherTools;
    /// <summary>Die C++-Compiler melden ohne Nummer; Datei und Zeile bleiben trotzdem.</summary>
    [Test]
    procedure ReadsMessagesWithoutNumber;
    [Test]
    procedure ErrorOfTheTargetsFileBelongsToTheProject;
    [Test]
    procedure WarningTreatedAsErrorIsAnError;
    [Test]
    procedure ReadsMessagesOfMsBuildItself;
    [Test]
    procedure ExitCodeMessageOnlyWithoutCompilerError;
    [Test]
    procedure SameMessageCountsOnce;
    [Test]
    procedure OtherLinesAreNoMessages;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Compiler.MsBuild;

const
  cProject = 'C:\P\App.dproj';

/// <summary>Bau des Projekts cProject mit der Installation unter C:\Delphi.</summary>
function Call(const AConfig, APlatform: string; ARebuild: Boolean): TMsBuildCall;
begin
  Result := Default(TMsBuildCall);
  Result.ProjectFile := cProject;
  Result.Config := AConfig;
  Result.Platform := APlatform;
  Result.Rebuild := ARebuild;
end;

/// <summary>AText als Zeilen, durch „|“ getrennt.</summary>
function InOneLine(const AText: string): string;
begin
  Result := AText.Replace(#13#10, '|');
end;

{ TMsBuildTests }

function TMsBuildTests.Single(const ALine: string): TCompilerMessage;
var
  mFound: TArray<TCompilerMessage>;
begin
  mFound := TMsBuild.Messages([ALine], cProject);
  Assert.AreEqual(1, Integer(Length(mFound)), ALine);
  Result := mFound[0];
end;

procedure TMsBuildTests.ScriptLoadsTheInstallationFirst;
begin
  Assert.AreEqual('@echo off|call %1|msbuild @build.rsp|exit /b %ERRORLEVEL%|', InOneLine(TMsBuild.Script));
end;

procedure TMsBuildTests.ResponseFileNamesProjectAndTarget;
var
  mText: string;
begin
  mText := InOneLine(TMsBuild.ResponseFile(Call('Debug', 'Win64', False)));
  Assert.IsTrue(mText.StartsWith('"C:\P\App.dproj"|/t:Make|"/p:Config=Debug"|"/p:Platform=Win64"|'), mText);
  Assert.Contains(InOneLine(TMsBuild.ResponseFile(Call('Debug', 'Win64', True))), '|/t:Build|');
end;

procedure TMsBuildTests.ResponseFileLeavesOpenWhatTheProjectDecides;
begin
  Assert.DoesNotContain(TMsBuild.ResponseFile(Call('', '', False)), '/p:');
end;

procedure TMsBuildTests.ResponseFileWritesUtf8Log;
var
  mText: string;
begin
  mText := InOneLine(TMsBuild.ResponseFile(Call('', '', False)));
  // Die Konsole ersetzt Zeichen, die ihre Codepage nicht kennt; das Protokoll nicht.
  Assert.Contains(mText, '|"/flp:LogFile=build.log;Verbosity=minimal;Encoding=UTF-8;NoSummary"|');
  // Ein Arbeitsprozess, der den Bau überlebt, hielte die Ausgaben gesperrt.
  Assert.Contains(mText, '|/nodeReuse:false|');
end;

procedure TMsBuildTests.RequestRunsInItsFolderInTheBackground;
var
  mRequest: TProcessRequest;
begin
  mRequest := TMsBuild.Request('C:\Temp Ordner\x', 'C:\Windows\cmd.exe', 'C:\Program Files (x86)\Studio');
  Assert.AreEqual('C:\Windows\cmd.exe', mRequest.Executable);
  Assert.AreEqual('/d|/c|.\build.cmd|C:\Program Files (x86)\Studio\bin\rsvars.bat',
    string.Join('|', mRequest.Arguments),
    'ohne den Ordner: cmd nähme die Anführungszeichen eines Pfads mit Leerzeichen weg');
  Assert.AreEqual('C:\Temp Ordner\x', mRequest.WorkingDir);
  Assert.IsTrue(mRequest.WholeTree, 'Abbrechen endet auch dcc');
  Assert.IsTrue(mRequest.LowPriority);
  Assert.IsTrue(mRequest.ConsoleOutput, 'cmd und MSBuild schreiben in der Codepage der Konsole');
end;

procedure TMsBuildTests.ReadsCompilerLines;
var
  mItem: TCompilerMessage;
begin
  mItem := Single('  C:\P\Unit1.pas(12): error E2003: E2003 Undeclared identifier: ''x'' [C:\P\App.dproj]');
  Assert.AreEqual('C:\P\Unit1.pas', mItem.FileName);
  Assert.AreEqual(11, mItem.Line);
  Assert.AreEqual('E2003', mItem.Code);
  Assert.AreEqual('Undeclared identifier: ''x''', mItem.Text);
  Assert.AreEqual(Ord(TCompilerSeverity.Error), Ord(mItem.Severity));
  // Relative Namen gelten ab dem Ordner des Projekts.
  mItem := Single('Src\Unit2.pas(7): warning W1000: W1000 Symbol ''Old'' is deprecated [C:\P\App.dproj]');
  Assert.AreEqual('C:\P\Src\Unit2.pas', mItem.FileName);
  Assert.AreEqual('Symbol ''Old'' is deprecated', mItem.Text);
  Assert.AreEqual(Ord(TCompilerSeverity.Warning), Ord(mItem.Severity));
  // Klammern am Ende des Textes gehören zur Meldung.
  mItem := Single('Unit2.pas(7): error E2010: E2010 Incompatible types: ''TArray [1]''');
  Assert.AreEqual('Incompatible types: ''TArray [1]''', mItem.Text);
end;

procedure TMsBuildTests.ProjectWithBracketsIsCutOff;
var
  mItems: TArray<TCompilerMessage>;
begin
  mItems := TMsBuild.Messages(['C:\P [alt]\U.pas(3): error E2003: E2003 x [C:\P [alt]\App.dproj]'],
    'C:\P [alt]\App.dproj');
  Assert.AreEqual(1, Integer(Length(mItems)));
  Assert.AreEqual('x', mItems[0].Text);
  Assert.AreEqual('C:\P [alt]\U.pas', mItems[0].FileName);
end;

procedure TMsBuildTests.ReadsMessagesOfOtherTools;
var
  mItems: TArray<TCompilerMessage>;
begin
  mItems := TMsBuild.Messages(['App.rc(3): error RC2135: file not found: a.ico [C:\P\App.dproj]',
    'C:\S\CodeGear.Common.Targets(5): error MSB3073: "rc.exe" exited with code 1. [C:\P\App.dproj]'],
    'C:\P\App.dproj');
  Assert.AreEqual(1, Integer(Length(mItems)));
  Assert.AreEqual('C:\P\App.rc', mItems[0].FileName);
  Assert.AreEqual(2, mItems[0].Line);
  Assert.AreEqual('RC2135', mItems[0].Code);
  Assert.AreEqual('file not found: a.ico', mItems[0].Text);
  mItems := TMsBuild.Messages(['App.rc(3): fatal error RC1015: cannot open include file ''x.h'''], 'C:\P\App.dproj');
  Assert.AreEqual(1, Integer(Length(mItems)));
  Assert.AreEqual('RC1015', mItems[0].Code);
  Assert.AreEqual(Ord(TCompilerSeverity.Error), Ord(mItems[0].Severity));
end;

procedure TMsBuildTests.ReadsMessagesWithoutNumber;
var
  mItems: TArray<TCompilerMessage>;
begin
  mItems := TMsBuild.Messages([
    'Unit1.cpp(5,3): error : use of undeclared identifier ''x'' [C:\P\Kern.cbproj]',
    'C:\S\CodeGear.Cpp.Targets(5): error : Aufgabe gescheitert [C:\P\Kern.cbproj]',
    'C:\S\CodeGear.Cpp.Targets(9,1): error MSB3073: "bcc32c.exe" exited with code 1. [C:\P\Kern.cbproj]'],
    'C:\P\Kern.cbproj');
  Assert.AreEqual(1, Integer(Length(mItems)), 'die Zeilen der Targets sagen daneben nichts Neues');
  Assert.AreEqual('C:\P\Unit1.cpp', mItems[0].FileName);
  Assert.AreEqual(4, mItems[0].Line);
  Assert.AreEqual('', mItems[0].Code);
end;

procedure TMsBuildTests.ReadsHints;
begin
  Assert.AreEqual(Ord(TCompilerSeverity.Hint), Ord(Single(
    'C:\P\Unit1.pas(3): hint warning H2164: H2164 Variable ''I'' is declared but never used [C:\P\App.dproj]').
    Severity));
  Assert.AreEqual(Ord(TCompilerSeverity.Hint), Ord(Single(
    'C:\P\Unit1.pas(205) hint: H2219 Private symbol ''GetCodePage'' declared but never used').Severity));
end;

procedure TMsBuildTests.ErrorOfTheTargetsFileBelongsToTheProject;
var
  mItem: TCompilerMessage;
begin
  mItem := Single('C:\Program Files (x86)\Embarcadero\Studio\37.0\Bin\CodeGear.Delphi.Targets(405,5): ' +
    'error F1026: F1026 File not found: ''App.dpr'' [C:\P\App.dproj]');
  Assert.AreEqual(cProject, mItem.FileName);
  Assert.AreEqual(-1, mItem.Line);
  Assert.AreEqual('File not found: ''App.dpr''', mItem.Text);
  Assert.AreEqual(Ord(TCompilerSeverity.Fatal), Ord(mItem.Severity));
end;

procedure TMsBuildTests.WarningTreatedAsErrorIsAnError;
begin
  Assert.AreEqual(Ord(TCompilerSeverity.Error), Ord(Single(
    'C:\P\Unit1.pas(3): error W1036: W1036 Variable ''I'' might not have been initialized [C:\P\App.dproj]').
    Severity));
end;

procedure TMsBuildTests.ReadsMessagesOfMsBuildItself;
var
  mItem: TCompilerMessage;
begin
  mItem := Single('MSBUILD : error MSB1009: Project file does not exist.');
  Assert.AreEqual('MSB1009', mItem.Code);
  Assert.AreEqual('Project file does not exist.', mItem.Text);
  Assert.AreEqual(cProject, mItem.FileName);
  Assert.AreEqual(Ord(TCompilerSeverity.Error), Ord(mItem.Severity));
  mItem := Single('C:\Studio\Bin\CodeGear.Common.Targets(97,5): error MSB3073: The command "x.cmd" exited with ' +
    'code 1. [C:\P\App.dproj]');
  Assert.AreEqual('MSB3073', mItem.Code);
  Assert.AreEqual('The command "x.cmd" exited with code 1.', mItem.Text);
  Assert.AreEqual(-1, mItem.Line);
  // Ohne Nummer.
  mItem := Single('C:\Studio\Bin\CodeGear.Delphi.Targets : warning : C:\Lib\X.dcu ist älter [C:\P\App.dproj]');
  Assert.AreEqual('', mItem.Code);
  Assert.AreEqual('C:\Lib\X.dcu ist älter', mItem.Text);
  Assert.AreEqual(Ord(TCompilerSeverity.Warning), Ord(mItem.Severity));
end;

procedure TMsBuildTests.ExitCodeMessageOnlyWithoutCompilerError;
const
  cExit = 'C:\Studio\Bin\CodeGear.Delphi.Targets(405,5): error MSB6006: "dcc32.exe" exited with code 1. ' +
    '[C:\P\App.dproj]';
var
  mFound: TArray<TCompilerMessage>;
begin
  mFound := TMsBuild.Messages(['Unit1.pas(12): error E2003: E2003 X [C:\P\App.dproj]', cExit], cProject);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('E2003', mFound[0].Code);
  mFound := TMsBuild.Messages(['Unit1.pas(12): warning W1000: W1000 X [C:\P\App.dproj]', cExit], cProject);
  Assert.AreEqual(2, Integer(Length(mFound)), 'der einzige Hinweis auf den Fehler bleibt');
end;

procedure TMsBuildTests.SameMessageCountsOnce;
begin
  Assert.AreEqual(1, Integer(Length(TMsBuild.Messages(['Unit1.pas(12): error E2003: E2003 X [C:\P\App.dproj]',
    '  Unit1.pas(12): error E2003: E2003 X [C:\P\App.dproj]'], cProject))));
end;

procedure TMsBuildTests.OtherLinesAreNoMessages;
begin
  Assert.AreEqual(0, Integer(Length(TMsBuild.Messages(['', '  Embarcadero Delphi for Win32 compiler version 37.0',
    '  269261 lines, 2.61 seconds, 2496188 bytes code, 595788 bytes data.', 'Build succeeded.',
    '    0 Error(s)', '    0 Warning(s)', '  Unit1.pas(120)'], cProject))));
end;

initialization
  TDUnitX.RegisterTestFixture(TMsBuildTests);

end.
