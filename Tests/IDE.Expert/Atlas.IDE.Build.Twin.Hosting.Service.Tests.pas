unit Atlas.IDE.Build.Twin.Hosting.Service.Tests;

// Tests des Ablaufs des Bau-Zwillings (#2303) mit gefälschten Diensten.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Plugin.Build.Contract.Matrix,
  Atlas.IDE.Build.Twin.Contract,
  Atlas.IDE.Build.Twin.Hosting.Service;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTwinServiceTests = class
  private
    FService: TAtlasTwinService;
    FProject: string;
    FScript: string;
    FTargets: string;
    FBusy: Boolean;
    FStartRefusal: string;
    FCalls: TList<string>;
    FDones: TList<TAtlasTwinDone>;
    FMessages: TList<string>;
    FStopped: Integer;
    FFinishedRows: TArray<TAtlasMatrixRow>;
    FFinishedCount: Integer;
    FFinishedCancelled: Boolean;
    procedure Make;
    function Services: TAtlasTwinServices;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure RefusesWithoutProject;
    [Test]
    procedure RefusesWithoutScript;
    [Test]
    procedure RefusesWhileOwnIdeBuilds;
    [Test]
    procedure RunsTargetsOneAfterAnother;
    [Test]
    procedure WithoutTargetsOneCallWithDefaults;
    [Test]
    procedure BadResultIsReportedAndRunContinues;
    [Test]
    procedure CancelStopsAndFinishesCancelled;
    [Test]
    procedure StartFailureEndsTheRun;
    [Test]
    procedure LateAnswerAfterFreeIsIgnored;
    [Test]
    procedure SecondStartWhileRunningIsRefused;
    [Test]
    procedure RetriggerStartsAnAutomaticRun;
    [Test]
    procedure ManualStartIsNotAutomatic;
    [Test]
    procedure RetriggerWhileRunningRestarts;
    [Test]
    procedure CancelAfterRetriggerDoesNotRestart;
    [Test]
    procedure RetriggerRefusedWhileOwnIdeBuilds;
  end;

implementation

const
  cOk = '{"steps":[{"project":"C:\\G\\A.dproj","ok":true,"seconds":1,"messages":[]}]}';

procedure TAtlasTwinServiceTests.SetUp;
begin
  FCalls := TList<string>.Create;
  FDones := TList<TAtlasTwinDone>.Create;
  FMessages := TList<string>.Create;
  FProject := 'C:\G\Atlas.groupproj';
  FScript := 'C:\T\Build-Ide.ps1';
  FTargets := 'Win64/Debug, Win32/Debug';
  FBusy := False;
  FStartRefusal := '';
  FStopped := 0;
  FFinishedCount := 0;
  FFinishedCancelled := False;
  Make;
end;

procedure TAtlasTwinServiceTests.TearDown;
begin
  FreeAndNil(FService);
  FreeAndNil(FCalls);
  FreeAndNil(FDones);
  FreeAndNil(FMessages);
  FProject := '';
  FScript := '';
  FTargets := '';
  FStartRefusal := '';
  FFinishedRows := nil;
end;

function TAtlasTwinServiceTests.Services: TAtlasTwinServices;
begin
  Result := Default(TAtlasTwinServices);
  Result.Project := function: string begin Result := FProject; end;
  Result.Script := function: string begin Result := FScript; end;
  Result.Targets := function: string begin Result := FTargets; end;
  Result.Busy := function: Boolean begin Result := FBusy; end;
  Result.Run :=
    function(const AArguments: string; const ADone: TAtlasTwinDone; out AReason: string): Boolean
    begin
      AReason := FStartRefusal;
      Result := FStartRefusal = '';
      if Result then
      begin
        FCalls.Add(AArguments);
        FDones.Add(ADone);
      end;
    end;
  Result.Stop := procedure begin Inc(FStopped); end;
  Result.Finished :=
    procedure(const ARows: TArray<TAtlasMatrixRow>; ACancelled: Boolean)
    begin
      FFinishedRows := ARows;
      FFinishedCancelled := ACancelled;
      Inc(FFinishedCount);
    end;
  Result.Message := procedure(AText: string) begin FMessages.Add(AText); end;
end;

procedure TAtlasTwinServiceTests.Make;
begin
  FreeAndNil(FService);
  FService := TAtlasTwinService.Create(Services);
end;

procedure TAtlasTwinServiceTests.RefusesWithoutProject;
begin
  FProject := '';
  Assert.IsFalse(FService.Start);
  Assert.AreEqual(1, Integer(FMessages.Count));
  Assert.AreEqual(0, Integer(FCalls.Count));
end;

procedure TAtlasTwinServiceTests.RefusesWithoutScript;
begin
  FScript := '';
  Assert.IsFalse(FService.Start);
  Assert.AreEqual(0, Integer(FCalls.Count));
  Assert.IsFalse(FService.Running);
end;

procedure TAtlasTwinServiceTests.RefusesWhileOwnIdeBuilds;
begin
  FBusy := True;
  Assert.IsFalse(FService.Start);
  Assert.AreEqual(0, Integer(FCalls.Count));
end;

procedure TAtlasTwinServiceTests.RunsTargetsOneAfterAnother;
begin
  Assert.IsTrue(FService.Start);
  Assert.AreEqual(1, Integer(FCalls.Count), 'erst das erste Ziel');
  Assert.IsTrue(FCalls[0].Contains('-Platform Win64'), FCalls[0]);
  FDones[0](cOk, 0, '');
  Assert.AreEqual(2, Integer(FCalls.Count));
  Assert.IsTrue(FCalls[1].Contains('-Platform Win32'), FCalls[1]);
  Assert.IsTrue(FService.Running);
  FDones[1](cOk, 0, '');
  Assert.IsFalse(FService.Running);
  Assert.AreEqual(1, FFinishedCount);
  Assert.AreEqual(2, Integer(Length(FFinishedRows)));
  Assert.IsFalse(FFinishedCancelled);
  Assert.AreEqual('Win32', FFinishedRows[1].Combo.Platform);
end;

procedure TAtlasTwinServiceTests.WithoutTargetsOneCallWithDefaults;
begin
  FTargets := '';
  Assert.IsTrue(FService.Start);
  Assert.IsFalse(FCalls[0].Contains('-Platform'), FCalls[0]);
  FDones[0](cOk, 0, '');
  Assert.AreEqual(1, Integer(FCalls.Count));
  Assert.AreEqual(1, FFinishedCount);
end;

procedure TAtlasTwinServiceTests.BadResultIsReportedAndRunContinues;
begin
  Assert.IsTrue(FService.Start);
  FDones[0]('Fehler: Project fehlt', 1, '');
  Assert.AreEqual(2, Integer(FCalls.Count), 'das nächste Ziel läuft trotzdem');
  FDones[1](cOk, 0, '');
  Assert.AreEqual(1, Integer(Length(FFinishedRows)));
  Assert.IsTrue(FMessages.Count >= 2);
end;

procedure TAtlasTwinServiceTests.CancelStopsAndFinishesCancelled;
begin
  Assert.IsTrue(FService.Start);
  FDones[0](cOk, 0, '');
  FService.Cancel;
  Assert.AreEqual(1, FStopped);
  FDones[1]('', 1, 'abgebrochen');
  Assert.IsFalse(FService.Running);
  Assert.IsTrue(FFinishedCancelled);
  Assert.AreEqual(2, Integer(FCalls.Count), 'kein drittes Ziel');
end;

procedure TAtlasTwinServiceTests.StartFailureEndsTheRun;
begin
  FStartRefusal := 'pwsh fehlt';
  Assert.IsTrue(FService.Start);
  Assert.IsFalse(FService.Running);
  Assert.AreEqual(0, Integer(FCalls.Count));
  Assert.AreEqual(0, FFinishedCount, 'ohne Zeilen kein Fenster');
end;

procedure TAtlasTwinServiceTests.LateAnswerAfterFreeIsIgnored;
var
  mDone: TAtlasTwinDone;
begin
  Assert.IsTrue(FService.Start);
  mDone := FDones[0];
  FreeAndNil(FService);
  Assert.AreEqual(1, FStopped, 'der Prozess wird beim Freigeben beendet');
  mDone(cOk, 0, '');
  Assert.AreEqual(0, FFinishedCount);
  Assert.AreEqual(1, Integer(FCalls.Count));
  Make;
end;

procedure TAtlasTwinServiceTests.SecondStartWhileRunningIsRefused;
begin
  Assert.IsTrue(FService.Start);
  Assert.IsFalse(FService.Start);
  Assert.AreEqual(1, Integer(FCalls.Count));
end;

procedure TAtlasTwinServiceTests.RetriggerStartsAnAutomaticRun;
begin
  FService.Retrigger;
  Assert.IsTrue(FService.Running);
  Assert.IsTrue(FService.Automatic);
  Assert.AreEqual(1, Integer(FCalls.Count));
end;

procedure TAtlasTwinServiceTests.ManualStartIsNotAutomatic;
begin
  FService.Retrigger;
  FDones[0](cOk, 0, '');
  FDones[1](cOk, 0, '');
  Assert.IsTrue(FService.Start);
  Assert.IsFalse(FService.Automatic);
end;

procedure TAtlasTwinServiceTests.RetriggerWhileRunningRestarts;
begin
  Assert.IsTrue(FService.Start);
  FService.Retrigger;
  Assert.AreEqual(1, FStopped, 'der laufende Bau wird beendet');
  FDones[0]('', 1, 'abgebrochen');
  Assert.AreEqual(0, FFinishedCount, 'kein Ergebnis des abgebrochenen Laufs');
  Assert.IsTrue(FService.Running, 'neu gestartet');
  Assert.IsTrue(FService.Automatic);
  Assert.AreEqual(2, Integer(FCalls.Count));
  Assert.IsTrue(FCalls[1].Contains('-Platform Win64'), 'wieder vom ersten Ziel an');
  FDones[1](cOk, 0, '');
  FDones[2](cOk, 0, '');
  Assert.AreEqual(1, FFinishedCount);
  Assert.IsFalse(FFinishedCancelled);
end;

procedure TAtlasTwinServiceTests.CancelAfterRetriggerDoesNotRestart;
begin
  Assert.IsTrue(FService.Start);
  FService.Retrigger;
  FService.Cancel;
  FDones[0]('', 1, 'abgebrochen');
  Assert.IsFalse(FService.Running);
  Assert.AreEqual(1, Integer(FCalls.Count));
end;

procedure TAtlasTwinServiceTests.RetriggerRefusedWhileOwnIdeBuilds;
begin
  FBusy := True;
  FService.Retrigger;
  Assert.IsFalse(FService.Running);
  Assert.AreEqual(0, Integer(FCalls.Count));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTwinServiceTests);

end.
