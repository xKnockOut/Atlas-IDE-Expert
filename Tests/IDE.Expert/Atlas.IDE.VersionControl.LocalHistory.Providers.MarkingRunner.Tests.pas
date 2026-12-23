unit Atlas.IDE.VersionControl.LocalHistory.Providers.MarkingRunner.Tests;

// Läufer der Versionsverwaltung mit Marke davor (#4005): erst die Marke, dann der Befehl, unverändert und mit seinem
// Ergebnis; ein Fehler der Marke hält ihn nicht auf.

interface

uses
  DUnitX.TestFramework,
  Atlas.VersionControl.Repository.Contract;

type
  /// <summary>Läufer, der nur mitschreibt.</summary>
  TNotingRunner = class(TInterfacedObject, IAtlasVcsRunner)
  private
    FNotes: string;
  public
    function Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal): TAtlasVcsRunResult;
    /// <summary>Aufrufe und Marken in der Reihenfolge.</summary>
    property Notes: string read FNotes write FNotes;
  end;

  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLocalHistoryMarkingRunnerTests = class
  private
    FInner: TNotingRunner;
    FInnerRef: IAtlasVcsRunner;
    FRunner: IAtlasVcsRunner;
    /// <summary>Die Marke löst eine Ausnahme aus.</summary>
    FFail: Boolean;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Vor dem Befehl kommt die Marke mit seinem Namen und Ordner.</summary>
    [Test]
    procedure MarkComesBeforeTheCommand;
    /// <summary>Lesende Befehle laufen ohne Marke.</summary>
    [Test]
    procedure ReadingCommandRunsAlone;
    /// <summary>Scheitert die Marke, läuft der Befehl trotzdem.</summary>
    [Test]
    procedure FailingMarkDoesNotStopTheCommand;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.VersionControl.LocalHistory.Providers.MarkingRunner;

{ TNotingRunner }

function TNotingRunner.Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
  ATimeoutMs: Cardinal): TAtlasVcsRunResult;
begin
  FNotes := FNotes + Format('%s %s in %s, %d ms;', [AExecutable, string.Join(' ', AArguments), AWorkingDir,
    ATimeoutMs]);
  Result := Default(TAtlasVcsRunResult);
  Result.ExitCode := 3;
end;

{ TAtlasLocalHistoryMarkingRunnerTests }

procedure TAtlasLocalHistoryMarkingRunnerTests.Setup;
begin
  FFail := False;
  FInner := TNotingRunner.Create;
  FInnerRef := FInner;
  FRunner := TAtlasLocalHistoryMarkingRunner.Create(FInnerRef,
    procedure(ACommand, AFolder: string)
    begin
      if FFail then
      begin
        raise EInvalidOpException.Create('Test');
      end;
      FInner.Notes := FInner.Notes + Format('Marke %s in %s;', [ACommand, AFolder]);
    end);
end;

procedure TAtlasLocalHistoryMarkingRunnerTests.TearDown;
begin
  FRunner := nil;
  FInnerRef := nil;
  FInner := nil;
  TAtlasGuard.Fuse.ResetAll;
end;

procedure TAtlasLocalHistoryMarkingRunnerTests.MarkComesBeforeTheCommand;
var
  mResult: TAtlasVcsRunResult;
begin
  mResult := FRunner.Run('git', ['-c', 'x=y', 'pull'], 'C:\Projekt', 5000);
  Assert.AreEqual('Marke git pull in C:\Projekt;git -c x=y pull in C:\Projekt, 5000 ms;', FInner.Notes);
  Assert.AreEqual<Integer>(3, mResult.ExitCode);
end;

procedure TAtlasLocalHistoryMarkingRunnerTests.ReadingCommandRunsAlone;
begin
  FRunner.Run('git', ['status'], 'C:\Projekt', 5000);
  Assert.AreEqual('git status in C:\Projekt, 5000 ms;', FInner.Notes);
end;

procedure TAtlasLocalHistoryMarkingRunnerTests.FailingMarkDoesNotStopTheCommand;
begin
  FFail := True;
  FRunner.Run('svn', ['update', '.'], 'C:\Projekt', 5000);
  Assert.AreEqual('svn update . in C:\Projekt, 5000 ms;', FInner.Notes);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLocalHistoryMarkingRunnerTests);

end.
