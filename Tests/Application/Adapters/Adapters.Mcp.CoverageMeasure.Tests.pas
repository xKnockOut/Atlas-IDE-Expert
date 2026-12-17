unit Adapters.Mcp.CoverageMeasure.Tests;

// Tests des Adapters von measure_test_coverage (#4052): Anfrage kommt als Aufruf von Measure-Coverage.sh beim Host
// an, status nennt nur den Stand.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpCoverageMeasureAdapterTests = class
  private
    FRoot: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Bereich, Testunits und Zeitgrenze kommen als Argumente des Skripts an; Exit-Code 2 ist ein Fehler.
    /// </summary>
    [Test]
    procedure PassesQueryToScript;
    /// <summary>status: kein Aufruf, Stand none als JSON.</summary>
    [Test]
    procedure StatusStartsNothing;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.TempFolder,
  Atlas.Common.Compiler.Contract,
  Mcp.Contract.CoverageMeasure,
  Core.CoverageMeasure,
  Adapters.Mcp.CoverageMeasure;

procedure TMcpCoverageMeasureAdapterTests.Setup;
begin
  FRoot := TPath.Combine(TPath.GetTempPath, 'AtlasMeasureAdapter' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(FRoot);
end;

procedure TMcpCoverageMeasureAdapterTests.TearDown;
begin
  TTestTempFolder.Remove(FRoot);
end;

function HostWith(const ACalls: TProc<string>; AExitCode: Integer): TCoverageMeasureHost;
begin
  Result := Default(TCoverageMeasureHost);
  Result.Run :=
    function(const ARequest: TCompilerRequest; const AOnLine: TCompilerLineEvent): Integer
    begin
      ACalls(string.Join(' ', ARequest.Arguments));
      AOnLine('Weder Unit noch Bereich');
      Result := AExitCode;
    end;
  Result.Running :=
    function(APid: Cardinal): Boolean
    begin
      Result := False;
    end;
end;

procedure TMcpCoverageMeasureAdapterTests.PassesQueryToScript;
var
  mCalls: TArray<string>;
  mQuery: TMcpCoverageMeasureQuery;
  mFailed: Boolean;
  mText: string;
begin
  mQuery := Default(TMcpCoverageMeasureQuery);
  mQuery.Root := FRoot;
  mQuery.Area := 'Atlas.Text';
  mQuery.TimeoutMinutes := 45;
  mText := TMcpCoverageMeasureAdapter.New(HostWith(
    procedure(ACall: string)
    begin
      mCalls := mCalls + [ACall];
    end, 2)).Run(mQuery, mFailed);
  Assert.IsTrue(mFailed);
  Assert.Contains(mText, 'Weder Unit noch Bereich');
  Assert.AreEqual(1, Integer(Length(mCalls)));
  Assert.Contains(mCalls[0], '--background --timeout 45m --area Atlas.Text');
end;

procedure TMcpCoverageMeasureAdapterTests.StatusStartsNothing;
var
  mCalls: TArray<string>;
  mQuery: TMcpCoverageMeasureQuery;
  mFailed: Boolean;
  mText: string;
begin
  mQuery := Default(TMcpCoverageMeasureQuery);
  mQuery.Root := FRoot;
  mQuery.StatusOnly := True;
  mQuery.Json := True;
  mText := TMcpCoverageMeasureAdapter.New(HostWith(
    procedure(ACall: string)
    begin
      mCalls := mCalls + [ACall];
    end, 0)).Run(mQuery, mFailed);
  Assert.IsFalse(mFailed);
  Assert.Contains(mText, '"state":"none"');
  Assert.AreEqual(0, Integer(Length(mCalls)));
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpCoverageMeasureAdapterTests);

end.
