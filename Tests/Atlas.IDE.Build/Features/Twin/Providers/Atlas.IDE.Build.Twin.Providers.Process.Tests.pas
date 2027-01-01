unit Atlas.IDE.Build.Twin.Providers.Process.Tests;

// Bauprozess des Bau-Zwillings (#2303) mit cmd.exe und einer Batchdatei an der Stelle des Servers. Läuft nur unter
// Windows.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.Twin.Contract.Process;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTwinProcessTests = class
  private
    FFolder: string;
    FServer: string;
    FProcess: IAtlasTwinProcess;
    FProgress: string;
    FOutput: string;
    FExitCode: Integer;
    FDone: Integer;
    /// <summary>Startet die Batchdatei mit dem Inhalt AScript; False, wenn nichts startet (AReason).</summary>
    function Start(const AScript: string; out AReason: string): Boolean;
    /// <summary>Fragt den Prozess ab, bis sein Ende gemeldet ist, höchstens zehn Sekunden.</summary>
    procedure WaitForTheEnd;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure OutputProgressAndExitCodeArrive;
    [Test]
    procedure MissingServerNamesItsPath;
    [Test]
    procedure KillEndsTheRun;
    [Test]
    procedure WithoutProcessKillSucceeds;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.IDE.Build.Twin.Providers.Process,
  Atlas.Tests.TempFolder;

const
  cLineEnd = #13#10;

{ TAtlasTwinProcessTests }

procedure TAtlasTwinProcessTests.SetUp;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-twinprocess-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  TDirectory.CreateDirectory(FFolder);
  FServer := GetEnvironmentVariable('ComSpec');
  FProgress := '';
  FOutput := '';
  FExitCode := 0;
  FDone := 0;
  FProcess := TAtlasTwinProcess.Create(
    function: string
    begin
      Result := FServer;
    end);
end;

procedure TAtlasTwinProcessTests.TearDown;
var
  mMessage: string;
begin
  FProcess.Kill(mMessage);
  FProcess := nil;
  TTestTempFolder.Remove(FFolder);
  FFolder := '';
  FServer := '';
  FProgress := '';
  FOutput := '';
end;

function TAtlasTwinProcessTests.Start(const AScript: string; out AReason: string): Boolean;
begin
  TFile.WriteAllText(TPath.Combine(FFolder, 'lauf.cmd'), '@echo off' + cLineEnd + AScript + cLineEnd,
    TEncoding.ASCII);
  // Mit „.\“: Ist NoDefaultCurrentDirectoryInExePath gesetzt, sucht cmd nicht im aktuellen Ordner.
  Result := FProcess.Run(FFolder, '/c .\lauf.cmd',
    procedure(const AOutput: string; AExitCode: Integer; const AError: string)
    begin
      Inc(FDone);
      FOutput := AOutput;
      FExitCode := AExitCode;
    end, AReason);
end;

procedure TAtlasTwinProcessTests.WaitForTheEnd;
const
  cTries = 200;
  cWaitMs = 50;
var
  mTry: Integer;
begin
  for mTry := 1 to cTries do
  begin
    FProcess.Poll(
      procedure(AText: string)
      begin
        FProgress := AText;
      end);
    if FDone > 0 then
    begin
      Exit;
    end;
    Sleep(cWaitMs);
  end;
end;

procedure TAtlasTwinProcessTests.OutputProgressAndExitCodeArrive;
var
  mReason: string;
begin
  Assert.IsTrue(Start('echo Ergebnis' + cLineEnd + 'echo Schritt 1>&2' + cLineEnd + 'exit 7', mReason), mReason);
  WaitForTheEnd;
  Assert.AreEqual(1, FDone);
  Assert.AreEqual('Ergebnis', Trim(FOutput));
  Assert.AreEqual('Schritt', Trim(FProgress));
  Assert.AreEqual(7, FExitCode);
end;

procedure TAtlasTwinProcessTests.MissingServerNamesItsPath;
var
  mReason: string;
begin
  FServer := TPath.Combine(FFolder, 'fehlt.exe');
  Assert.IsFalse(Start('', mReason));
  Assert.Contains(mReason, 'fehlt.exe');
  WaitForTheEnd;
  Assert.AreEqual(0, FDone);
end;

procedure TAtlasTwinProcessTests.KillEndsTheRun;
var
  mReason, mMessage: string;
begin
  // Ohne Kindprozess: Einer hielte den Testordner nach dem Ende womöglich noch kurz fest.
  Assert.IsTrue(Start(':warten' + cLineEnd + 'goto warten', mReason), mReason);
  Assert.IsTrue(FProcess.Kill(mMessage), mMessage);
  WaitForTheEnd;
  Assert.AreEqual(1, FDone);
end;

procedure TAtlasTwinProcessTests.WithoutProcessKillSucceeds;
var
  mMessage: string;
begin
  Assert.IsTrue(FProcess.Kill(mMessage));
  Assert.AreEqual('', mMessage);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTwinProcessTests);

end.
