unit Atlas.IDE.Build.RuntimeFiles.Providers.View.Tests;

// „Laufzeitdateien ermitteln“ (#573), Kern: Antwort des Servers lesen, Argumente des Befehls, Liste für die
// Zwischenablage, Zahlen für die Meldung nach dem Release-Build und der Kopierplan („neben die exe kopieren“).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasRuntimeFilesViewTests = class
  public
    [Test]
    procedure ReadsFirstEntryWithFiles;
    [Test]
    procedure NullAndBrokenAreNoReport;
    [Test]
    procedure ArgumentsCarryProjectConfigAndPlatform;
    [Test]
    procedure ArgumentsOmitEmptyConfig;
    [Test]
    procedure CountsMissingAndInstallation;
    [Test]
    procedure CopiesSkipExistingAndNonCopyable;
    [Test]
    procedure CopiesNeedAnExeFolder;
    [Test]
    procedure ListTextHasOneLinePerFile;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.RuntimeFiles.Contract,
  Atlas.IDE.Build.RuntimeFiles.Providers.View;

/// <summary>Die geprüfte Rechnung über ihren Vertrag, wie die Shell sie nutzt.</summary>
function Logic: IAtlasRuntimeFilesLogic;
begin
  Result := TAtlasRuntimeFilesReader.Create;
end;

const
  cAnswer =
    '{"entries":[{"project":"C:\\p\\App.dproj","config":"Release","platform":"Win32","exeFolder":"C:\\p\\bin",' +
    '"tableError":"","files":[' +
    '{"name":"midas.dll","kind":"library","reason":"DBClient","file":"C:\\Windows\\SysWOW64\\midas.dll",' +
    '"location":"systemFolder","canCopy":false},' +
    '{"name":"libeay32.dll","kind":"library","reason":"IdSSLOpenSSL","file":"C:\\Tools\\libeay32.dll",' +
    '"location":"searchPath","canCopy":true},' +
    '{"name":"vcl290.bpl","kind":"package","reason":"Laufzeit-Package","file":"C:\\Delphi\\bin\\vcl290.bpl",' +
    '"location":"installation","version":"29.0","canCopy":true},' +
    '{"name":"sk4d.dll","kind":"library","reason":"Skia","file":"","location":"notFound","canCopy":false}]}]}';

function ReportOfAnswer: TAtlasRuntimeReport;
begin
  Assert.IsTrue(Logic.Read(cAnswer, Result));
end;

{ TAtlasRuntimeFilesViewTests }

procedure TAtlasRuntimeFilesViewTests.ReadsFirstEntryWithFiles;
var
  mReport: TAtlasRuntimeReport;
begin
  mReport := ReportOfAnswer;
  Assert.AreEqual('Release', mReport.Config);
  Assert.AreEqual('Win32', mReport.Platform);
  Assert.AreEqual('C:\p\bin', mReport.ExeFolder);
  Assert.AreEqual(4, Integer(Length(mReport.Files)));
  Assert.AreEqual('midas.dll', mReport.Files[0].Name);
  Assert.IsTrue(mReport.Files[0].Location = TAtlasRuntimeLocation.SystemFolder);
  Assert.IsTrue(mReport.Files[2].Location = TAtlasRuntimeLocation.Installation);
  Assert.AreEqual('29.0', mReport.Files[2].Version);
  Assert.IsTrue(mReport.Files[3].Location = TAtlasRuntimeLocation.NotFound);
end;

procedure TAtlasRuntimeFilesViewTests.NullAndBrokenAreNoReport;
var
  mReport: TAtlasRuntimeReport;
begin
  Assert.IsFalse(Logic.Read('', mReport));
  Assert.IsFalse(Logic.Read('null', mReport));
  Assert.IsFalse(Logic.Read('{"entries":[]}', mReport));
  Assert.IsFalse(Logic.Read('{kaputt', mReport));
end;

procedure TAtlasRuntimeFilesViewTests.ArgumentsCarryProjectConfigAndPlatform;
begin
  Assert.AreEqual('[{"project":"C:\\p\\App.dproj","config":"Release","platform":"Win32"}]',
    Logic.Arguments('C:\p\App.dproj', 'Release', 'Win32'));
end;

procedure TAtlasRuntimeFilesViewTests.ArgumentsOmitEmptyConfig;
begin
  Assert.AreEqual('[{"project":"C:\\p\\App.dproj"}]', Logic.Arguments('C:\p\App.dproj', '', ''));
end;

procedure TAtlasRuntimeFilesViewTests.CountsMissingAndInstallation;
var
  mMissing, mInstallation: Integer;
begin
  Logic.Counts(ReportOfAnswer, mMissing, mInstallation);
  Assert.AreEqual(1, mMissing);
  Assert.AreEqual(1, mInstallation);
end;

procedure TAtlasRuntimeFilesViewTests.CopiesSkipExistingAndNonCopyable;
var
  mCopies: TArray<TAtlasRuntimeCopy>;
begin
  mCopies := Logic.Copies(ReportOfAnswer,
    function(AName: string): Boolean
    begin
      Result := SameText(ExtractFileName(AName), 'libeay32.dll');
    end);
  // midas.dll liegt im System (nie kopieren), libeay32.dll liegt schon bei der exe, sk4d.dll fehlt überall.
  Assert.AreEqual(1, Integer(Length(mCopies)));
  Assert.AreEqual('C:\Delphi\bin\vcl290.bpl', mCopies[0].Source);
  Assert.AreEqual('vcl290.bpl', ExtractFileName(mCopies[0].Destination));
end;

procedure TAtlasRuntimeFilesViewTests.CopiesNeedAnExeFolder;
var
  mReport: TAtlasRuntimeReport;
begin
  mReport := ReportOfAnswer;
  mReport.ExeFolder := '';
  Assert.AreEqual(0, Integer(Length(Logic.Copies(mReport, nil))));
end;

procedure TAtlasRuntimeFilesViewTests.ListTextHasOneLinePerFile;
var
  mText: string;
begin
  mText := Logic.ListText(ReportOfAnswer);
  Assert.AreEqual(4, Integer(Length(mText.Split([sLineBreak]))));
  Assert.IsTrue(mText.Contains('midas.dll' + #9 + 'systemFolder'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRuntimeFilesViewTests);

end.
