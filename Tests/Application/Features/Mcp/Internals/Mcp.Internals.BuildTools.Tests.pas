unit Mcp.Internals.BuildTools.Tests;

// Tests für get_last_build (#556) mit gespeicherten Build-Daten.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpBuildToolsTests = class
  public
    [Test]
    procedure NoBuildYet;
    [Test]
    procedure FileRoundTripAndReport;
    /// <summary>#261: Builds von Claude Code (build_project) tragen requestedBy.</summary>
    [Test]
    procedure KeepsRequestedBy;
    [Test]
    procedure UnreadableFinishedAtIsUnknown;
    [Test]
    procedure OmitsFilesOutsideWorkspaceAndFiltersProject;
    [Test]
    procedure BuildFileSameForBothProcesses;
    /// <summary>#2302: steps und ein Abbruch vor dem Compile gehen durch die Datei und stehen im Ergebnis; Fundstellen
    /// außerhalb des Arbeitsordners entfallen, der Schritt bleibt.</summary>
    [Test]
    procedure ReportsStepsAndCancelledBuild;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Compiler.Contract.IdeBuild,
  Atlas.Common.Index.CacheDirectory,
  Mcp.Internals.BuildTools;

function Message(const AFile: string; ALine: Integer; ASeverity: TCompilerSeverity;
  const ACode: string): TCompilerMessage;
begin
  Result := Default(TCompilerMessage);
  Result.FileName := AFile;
  Result.Line := ALine;
  Result.Column := 4;
  Result.Severity := ASeverity;
  Result.Code := ACode;
  Result.Text := 'Text ' + ACode;
end;

function Sample: TIdeBuild;
begin
  Result := Default(TIdeBuild);
  Result.Known := True;
  Result.Project := 'C:\P\App.dproj';
  Result.Kind := 'build';
  Result.Configuration := 'Debug';
  Result.Platform := 'Win32';
  Result.Success := False;
  Result.DurationMs := 4200;
  Result.FinishedAt := EncodeDate(2026, 10, 10) + EncodeTime(10, 30, 0, 0);
  Result.Messages := [Message('C:\P\Main.pas', 9, TCompilerSeverity.Error, 'E2003'),
    Message('C:\P\Main.pas', 2, TCompilerSeverity.Hint, 'H2164'),
    Message('C:\Lib\Fremd.pas', 0, TCompilerSeverity.Warning, 'W1000')];
end;

function CancelledSample: TIdeBuild;
var
  mGate: TIdeBuildStep;
begin
  Result := Default(TIdeBuild);
  Result.Known := True;
  Result.Project := 'C:\P\App.dproj';
  Result.Kind := 'build';
  Result.Configuration := 'Debug';
  Result.Platform := 'Win32';
  Result.Cancelled := True;
  Result.Reason := 'App.dproj: 1 Fehler';
  Result.FinishedAt := EncodeDate(2026, 10, 10) + EncodeTime(10, 30, 0, 0);
  mGate := Default(TIdeBuildStep);
  mGate.Id := 'gate';
  mGate.Name := 'Prüfung vor dem Compile';
  mGate.Result := 'cancelled';
  mGate.Text := '1 Fehler';
  mGate.Detail := 'block';
  mGate.DurationMs := 400;
  mGate.FileName := 'C:\Lib\Fremd.pas';
  mGate.Line := 12;
  mGate.Column := 3;
  Result.Steps := [mGate, TIdeBuildStep.Make('compile', 'Compile', 'skipped', '')];
end;

{ TMcpBuildToolsTests }

procedure TMcpBuildToolsTests.NoBuildYet;
begin
  Assert.Contains(TMcpBuildTools.Report(Default(TIdeBuild), 'C:\P', ''), 'Noch kein Build');
end;

procedure TMcpBuildToolsTests.FileRoundTripAndReport;
var
  mBuild: TIdeBuild;
  mReport: TJSONObject;
  mFirst: TJSONObject;
begin
  Assert.IsTrue(TMcpBuildTools.FromFileText(TMcpBuildTools.ToFileText(Sample), mBuild));
  Assert.AreEqual('C:\P\App.dproj', mBuild.Project);
  Assert.AreEqual(3, Integer(Length(mBuild.Messages)));
  Assert.AreEqual(9, mBuild.Messages[0].Line);
  mReport := TJSONObject.ParseJSONValue(TMcpBuildTools.Report(mBuild, '', '')) as TJSONObject;
  try
    Assert.AreEqual('failed', mReport.GetValue<string>('result'));
    Assert.AreEqual('build', mReport.GetValue<string>('kind'));
    Assert.AreEqual(1, mReport.GetValue<Integer>('errors'));
    Assert.AreEqual(1, mReport.GetValue<Integer>('warnings'));
    Assert.AreEqual(1, mReport.GetValue<Integer>('hints'));
    mFirst := mReport.GetValue<TJSONArray>('messages').Items[0] as TJSONObject;
    // 1-basiert wie in der IDE.
    Assert.AreEqual(10, mFirst.GetValue<Integer>('line'));
    Assert.AreEqual(5, mFirst.GetValue<Integer>('column'));
    Assert.AreEqual('E2003', mFirst.GetValue<string>('code'));
    Assert.AreEqual('error', mFirst.GetValue<string>('severity'));
  finally
    mReport.Free;
  end;
end;

procedure TMcpBuildToolsTests.ReportsStepsAndCancelledBuild;
var
  mBuild: TIdeBuild;
  mReport: TJSONObject;
  mSteps: TJSONArray;
  mGate: TJSONObject;
begin
  Assert.IsTrue(TMcpBuildTools.FromFileText(TMcpBuildTools.ToFileText(CancelledSample), mBuild));
  Assert.IsTrue(mBuild.Cancelled);
  Assert.AreEqual(2, Integer(Length(mBuild.Steps)));
  Assert.AreEqual('C:\Lib\Fremd.pas', mBuild.Steps[0].FileName, 'Datei bleibt in der Datei zwischen den Prozessen');
  mReport := TJSONObject.ParseJSONValue(TMcpBuildTools.Report(mBuild, 'C:\P', '')) as TJSONObject;
  try
    Assert.AreEqual('cancelled', mReport.GetValue<string>('result'));
    Assert.AreEqual('App.dproj: 1 Fehler', mReport.GetValue<string>('reason'));
    mSteps := mReport.GetValue<TJSONArray>('steps');
    Assert.AreEqual(2, Integer(mSteps.Count));
    mGate := mSteps.Items[0] as TJSONObject;
    Assert.AreEqual('gate', mGate.GetValue<string>('id'));
    Assert.AreEqual('cancelled', mGate.GetValue<string>('result'));
    Assert.AreEqual('block', mGate.GetValue<string>('detail'));
    Assert.AreEqual(400, mGate.GetValue<Integer>('durationMs'));
    Assert.IsNull(mGate.GetValue('file'), 'außerhalb des Arbeitsordners');
    Assert.IsNull((mSteps.Items[1] as TJSONObject).GetValue('durationMs'), 'ungemessen');
  finally
    mReport.Free;
  end;
  // Ohne Schritte und Abbruch bleibt die Antwort wie bisher.
  mReport := TJSONObject.ParseJSONValue(TMcpBuildTools.Report(Sample, '', '')) as TJSONObject;
  try
    Assert.IsNull(mReport.GetValue('steps'));
    Assert.IsNull(mReport.GetValue('reason'));
  finally
    mReport.Free;
  end;
end;

procedure TMcpBuildToolsTests.KeepsRequestedBy;
var
  mRequested, mBuild: TIdeBuild;
  mReport: TJSONObject;
begin
  Assert.IsTrue(TMcpBuildTools.FromFileText(TMcpBuildTools.ToFileText(Sample), mBuild));
  Assert.AreEqual('', mBuild.RequestedBy, 'Build des Benutzers');
  mRequested := Sample;
  mRequested.RequestedBy := 'mcp';
  Assert.IsTrue(TMcpBuildTools.FromFileText(TMcpBuildTools.ToFileText(mRequested), mBuild));
  Assert.AreEqual('mcp', mBuild.RequestedBy);
  mReport := TJSONObject.ParseJSONValue(TMcpBuildTools.Report(mBuild, '', '')) as TJSONObject;
  try
    Assert.AreEqual('mcp', mReport.GetValue<string>('requestedBy'));
  finally
    mReport.Free;
  end;
end;

procedure TMcpBuildToolsTests.UnreadableFinishedAtIsUnknown;
var
  mBuild: TIdeBuild;
begin
  // Unlesbarer oder fehlender Zeitpunkt: der Build bleibt bekannt, nur der Zeitpunkt ist 0.
  Assert.IsTrue(TMcpBuildTools.FromFileText('{"project":"C:\\P\\App.dproj","finishedAt":"gestern"}', mBuild));
  Assert.AreEqual('C:\P\App.dproj', mBuild.Project);
  Assert.AreEqual(Double(0), Double(mBuild.FinishedAt));
  Assert.IsTrue(TMcpBuildTools.FromFileText('{"project":"C:\\P\\App.dproj"}', mBuild));
  Assert.AreEqual(Double(0), Double(mBuild.FinishedAt));
end;

procedure TMcpBuildToolsTests.OmitsFilesOutsideWorkspaceAndFiltersProject;
var
  mReport: TJSONObject;
begin
  mReport := TJSONObject.ParseJSONValue(TMcpBuildTools.Report(Sample, 'C:\P', 'App')) as TJSONObject;
  try
    Assert.AreEqual(2, mReport.GetValue<TJSONArray>('messages').Count);
    Assert.AreEqual(1, mReport.GetValue<Integer>('omittedOutsideWorkspace'));
  finally
    mReport.Free;
  end;
  Assert.Contains(TMcpBuildTools.Report(Sample, 'C:\P', 'Anderes.dproj'), 'nicht Anderes.dproj');
  // ".." führt nicht aus dem Arbeitsordner hinaus.
  mReport := TJSONObject.ParseJSONValue(TMcpBuildTools.Report(Sample, 'C:\P\..\Q', '')) as TJSONObject;
  try
    Assert.AreEqual(0, mReport.GetValue<TJSONArray>('messages').Count);
  finally
    mReport.Free;
  end;
end;

procedure TMcpBuildToolsTests.BuildFileSameForBothProcesses;
begin
  // LSP kennt den Ordner aus der URI, MCP aus --root: Schreibweise und Trenner am Ende egal.
  Assert.AreEqual(TIndexCacheDirectory.BuildFileFor('C:\Cache', 'C:\Projekte\App'),
    TIndexCacheDirectory.BuildFileFor('C:\Cache', 'c:\projekte\app\'));
  Assert.Contains(TIndexCacheDirectory.BuildFileFor('C:\Cache', 'C:\Projekte\App'), 'build-');
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpBuildToolsTests);

end.