unit Atlas.Windows.Updates.Adapters.Builder.Tests;

// Tests des Baus aus dem Quelltext in AtlasUpdate (#4371): Dateien und Aufruf für einen Projektordner mit Umlaut und
// Sonderzeichen von cmd, Protokoll und Exit-Code. MSBuild ersetzt ein Prozessläufer, der festhält, was er vorfindet.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Process.Contract;

type
  [TestFixture]
  TWindowsUpdateBuilderTests = class
  private
    FRoot: string;
    FFolder: string;
    FLines: string;
    /// <summary>Baut das Projekt in FFolder für Win32 mit ARunner und sammelt die Ausgabe in FLines.</summary>
    function Build(const ARunner: IProcessRunner): Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>cmd liest eine Batch in der Codepage der Konsole: Sie enthält nur den festen Text, ohne Kennung am Anfang.
    /// </summary>
    [Test]
    procedure ScriptHoldsOnlyTheFixedText;
    /// <summary>Umlaut, „&amp;“ und „%NAME%“ im Pfad schaden nicht, wenn ihn weder cmd noch MSBuild liest.</summary>
    [Test]
    procedure FolderAppearsInNoFileAndNoArgument;
    [Test]
    procedure BuildsReleaseForThePlatform;
    [Test]
    procedure UsesTheChosenInstallation;
    [Test]
    procedure PassesLogAndExitCode;
    /// <summary>Endet der Aufruf vor MSBuild, gilt nicht das Protokoll eines früheren Laufs.</summary>
    [Test]
    procedure IgnoresLogOfEarlierRun;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Compiler.MsBuild,
  Atlas.Common.Updates.Contract,
  Atlas.Tests.Files,
  Atlas.Tests.UpdateFakes,
  Atlas.Windows.Updates.Adapters.Builder;

const
  cProject = 'Atlas.IDE.Base.dproj';
  cScript = 'build.cmd';
  cResponse = 'build.rsp';
  cLog = 'build.log';
  cDelphi = 'C:\Delphi 12';
  /// <summary>Ordner unter dem Profil eines Benutzers mit Umlaut und Zeichen, die cmd deutet.</summary>
  cFolderName = 'Jörg & Co %TEMP%';

type
  /// <summary>Prozessläufer, der statt MSBuild nur ein Protokoll schreibt.</summary>
  TFakeRunner = class(TInterfacedObject, IProcessRunner)
  private
    FRequest: TProcessRequest;
    FLog: string;
    FExitCode: Integer;
  public
    /// <summary>ALog: Inhalt des Protokolls, '' = keines.</summary>
    constructor Create(const ALog: string; AExitCode: Integer);
    function Run(const ARequest: TProcessRequest; const AOnLine: TProcessLineEvent): Integer;
    procedure Cancel;
    /// <summary>Der letzte Aufruf.</summary>
    property Request: TProcessRequest read FRequest;
  end;

{ TFakeRunner }

constructor TFakeRunner.Create(const ALog: string; AExitCode: Integer);
begin
  inherited Create;
  FLog := ALog;
  FExitCode := AExitCode;
end;

function TFakeRunner.Run(const ARequest: TProcessRequest; const AOnLine: TProcessLineEvent): Integer;
begin
  FRequest := ARequest;
  AOnLine('Konsole');
  if FLog <> '' then
  begin
    TFile.WriteAllText(TPath.Combine(ARequest.WorkingDir, cLog), FLog, TEncoding.UTF8);
  end;
  Result := FExitCode;
end;

procedure TFakeRunner.Cancel;
begin
  // Läuft nie nebenher.
end;

{ TWindowsUpdateBuilderTests }

procedure TWindowsUpdateBuilderTests.Setup;
begin
  FRoot := TPath.Combine(TPath.GetTempPath, 'AtlasUpdateBuilder' + IntToStr(Random(1000000)));
  FFolder := TPath.Combine(FRoot, cFolderName);
  ForceDirectories(FFolder);
  FLines := '';
end;

procedure TWindowsUpdateBuilderTests.TearDown;
begin
  TTestData.DeleteFolder(FRoot);
  FRoot := '';
  FFolder := '';
  FLines := '';
end;

function TWindowsUpdateBuilderTests.Build(const ARunner: IProcessRunner): Integer;
var
  mRegistry: TFakeRegistry;
  mRegistryAccess: IUpdateRegistry;
  mBuilder: IUpdateBuilder;
begin
  mRegistry := TFakeRegistry.Create;
  mRegistryAccess := mRegistry;
  mRegistry.SetRootDir('23.0', cDelphi);
  mBuilder := TUpdateWindowsBuilder.Create(mRegistryAccess, ARunner);
  Result := mBuilder.Build('23.0', 'Win32', TPath.Combine(FFolder, cProject),
    procedure(const AText: string)
    begin
      FLines := FLines + AText + '|';
    end);
end;

procedure TWindowsUpdateBuilderTests.ScriptHoldsOnlyTheFixedText;
var
  mRunner: IProcessRunner;
begin
  mRunner := TFakeRunner.Create('', 0);
  Build(mRunner);
  Assert.AreEqual(TTestData.Hex(TEncoding.ASCII.GetBytes(TMsBuild.Script)),
    TTestData.Hex(TFile.ReadAllBytes(TPath.Combine(FFolder, cScript))));
end;

procedure TWindowsUpdateBuilderTests.FolderAppearsInNoFileAndNoArgument;
var
  mRunner: TFakeRunner;
  mAccess: IProcessRunner;
begin
  mRunner := TFakeRunner.Create('', 0);
  mAccess := mRunner;
  Build(mAccess);
  Assert.AreEqual(FFolder, mRunner.Request.WorkingDir);
  Assert.DoesNotContain(string.Join('|', mRunner.Request.Arguments), '%TEMP%');
  Assert.DoesNotContain(TFile.ReadAllText(TPath.Combine(FFolder, cScript), TEncoding.UTF8), '%TEMP%');
  Assert.DoesNotContain(TFile.ReadAllText(TPath.Combine(FFolder, cResponse), TEncoding.UTF8), '%TEMP%');
end;

procedure TWindowsUpdateBuilderTests.BuildsReleaseForThePlatform;
var
  mRunner: IProcessRunner;
  mText: string;
begin
  mRunner := TFakeRunner.Create('', 0);
  Build(mRunner);
  mText := TFile.ReadAllText(TPath.Combine(FFolder, cResponse), TEncoding.UTF8);
  Assert.Contains(mText, '"' + cProject + '"');
  Assert.Contains(mText, '/t:Build');
  Assert.Contains(mText, '"/p:Config=Release"');
  Assert.Contains(mText, '"/p:Platform=Win32"');
end;

procedure TWindowsUpdateBuilderTests.UsesTheChosenInstallation;
var
  mRunner: TFakeRunner;
  mAccess: IProcessRunner;
begin
  mRunner := TFakeRunner.Create('', 0);
  mAccess := mRunner;
  Build(mAccess);
  Assert.Contains(string.Join('|', mRunner.Request.Arguments), cDelphi + '\bin\rsvars.bat');
end;

procedure TWindowsUpdateBuilderTests.PassesLogAndExitCode;
var
  mRunner: IProcessRunner;
begin
  mRunner := TFakeRunner.Create('Jörg.pas(3): error E2003'#13#10'Ende'#13#10, 1);
  Assert.AreEqual(1, Build(mRunner));
  Assert.AreEqual('Konsole|Jörg.pas(3): error E2003|Ende|', FLines);
end;

procedure TWindowsUpdateBuilderTests.IgnoresLogOfEarlierRun;
var
  mRunner: IProcessRunner;
begin
  TFile.WriteAllText(TPath.Combine(FFolder, cLog), 'alt', TEncoding.UTF8);
  mRunner := TFakeRunner.Create('', 1);
  Build(mRunner);
  Assert.AreEqual('Konsole|', FLines);
end;

initialization
  TDUnitX.RegisterTestFixture(TWindowsUpdateBuilderTests);

end.
