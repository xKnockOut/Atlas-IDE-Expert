/// <summary>Tests des Werkzeugs find_breaking_change: Argumente, Vorgaben und Fehler.</summary>
/// <remarks>
/// Eine Attrappe des Hosts merkt sich die Anfrage.</remarks>
unit Mcp.Internals.Tools.BreakingChange.Tests;

interface

uses
  DUnitX.TestFramework,
  Mcp.Contract.BreakingChange;

type
  /// <summary>Attrappe des Hosts: merkt sich die Anfrage und antwortet mit festem Text.</summary>
  TFakeBreakingChanges = class(TInterfacedObject, IMcpBreakingChanges)
  public
    /// <summary>Zahl der Aufrufe.</summary>
    Calls: Integer;
    /// <summary>Letzte Anfrage.</summary>
    Query: TMcpBreakingChangeQuery;
    /// <summary>Meldet jeden Lauf als gescheitert.</summary>
    Failed: Boolean;
    /// <inheritdoc/>
    function Run(const AQuery: TMcpBreakingChangeQuery; out AFailed: Boolean): string;
  end;

  /// <summary>Tests von RegisterBreakingChangeTool.</summary>
  [TestFixture]
  TMcpBreakingChangeToolTests = class
  private
    /// <summary>Arbeitsordner.</summary>
    FFolder: string;
    /// <summary>Merkt sich die Anfrage.</summary>
    FHost: TFakeBreakingChanges;
    /// <summary>Hält FHost am Leben.</summary>
    FKeep: IMcpBreakingChanges;
    /// <summary>Ruft das Werkzeug mit AArguments (JSON-Text) auf; False bei einem Fehler des Werkzeugs.</summary>
    function Invoke(const AArguments: string; out AText: string): Boolean;
  public
    /// <summary>Arbeitsordner mit einem Testprojekt.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Entfernt den Arbeitsordner.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Vorgaben: HEAD, 30 Läufe, Text, mit Probe und Abbruch.</summary>
    [Test]
    procedure PassesDefaults;
    /// <summary>Alle Argumente gesetzt; mit dryRun ohne Probe.</summary>
    [Test]
    procedure PassesAllArguments;
    /// <summary>Fehlender Test, maxRuns außerhalb 1 bis 100, unbekanntes Format: Fehler, ohne den Host zu fragen.
    /// </summary>
    [Test]
    [TestCase('OhneTest', '{}|test', '|')]
    [TestCase('NullLaeufe', '{"test":"U.F.M","maxRuns":0}|maxRuns', '|')]
    [TestCase('ZuVieleLaeufe', '{"test":"U.F.M","maxRuns":101}|maxRuns', '|')]
    [TestCase('Format', '{"test":"U.F.M","format":"xml"}|format', '|')]
    procedure RejectsBadArguments(const AArguments, ANamed: string);
    /// <summary>Ein Fehler des Laufs ist ein Fehler des Werkzeugs mit dem Text des Hosts.</summary>
    [Test]
    procedure ReportsFailedRun;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Atlas.Tests.FakeTestProject,
  Atlas.Tests.TempFolder,
  Mcp.Internals.Server,
  Mcp.Internals.Tools.BreakingChange,
  Mcp.Internals.Tools.Context;

{ TFakeBreakingChanges }

function TFakeBreakingChanges.Run(const AQuery: TMcpBreakingChangeQuery; out AFailed: Boolean): string;
begin
  Inc(Calls);
  Query := AQuery;
  AFailed := Failed;
  Result := 'Bericht';
end;

{ TMcpBreakingChangeToolTests }

procedure TMcpBreakingChangeToolTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-breaking-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  TFakeTestProject.Write(FFolder, TFakeTestProject.cExeOutput);
  FHost := TFakeBreakingChanges.Create;
  FKeep := FHost;
end;

procedure TMcpBreakingChangeToolTests.TearDown;
begin
  FHost := nil;
  FKeep := nil;
  TTestTempFolder.Remove(FFolder);
end;

function TMcpBreakingChangeToolTests.Invoke(const AArguments: string; out AText: string): Boolean;
var
  mServer: TMcpServer;
  mContext: TMcpToolContext;
  mArguments: TJSONObject;
begin
  mArguments := nil;
  mServer := TMcpServer.Create('Atlas', '0');
  try
    mContext := Default(TMcpToolContext);
    mContext.Server := mServer;
    mContext.Root := FFolder;
    mContext.Adapters.BreakingChanges := FKeep;
    RegisterBreakingChangeTool(mContext);
    mArguments := TJSONObject.ParseJSONValue(AArguments) as TJSONObject;
    Result := mServer.InvokeTool('find_breaking_change', mArguments, AText);
  finally
    mArguments.Free;
    mServer.Free;
  end;
end;

procedure TMcpBreakingChangeToolTests.PassesDefaults;
var
  mText: string;
begin
  Assert.IsTrue(Invoke('{"test":"U.F.M"}', mText), mText);
  Assert.AreEqual('Bericht', mText);
  Assert.AreEqual(FFolder, FHost.Query.Root);
  Assert.AreEqual('U.F.M', string.Join('|', FHost.Query.Tests));
  Assert.AreEqual('', FHost.Query.Base);
  Assert.AreEqual(30, FHost.Query.MaxRuns);
  Assert.IsFalse(FHost.Query.Json);
  Assert.IsTrue(Assigned(FHost.Query.Probe));
  Assert.IsFalse(FHost.Query.Cancelled());
end;

procedure TMcpBreakingChangeToolTests.PassesAllArguments;
var
  mText: string;
begin
  Assert.IsTrue(Invoke('{"test":"U.F","base":"v2.5.2","project":"Pruefung","maxRuns":5,"dryRun":true,' +
    '"format":"json"}', mText), mText);
  Assert.AreEqual('v2.5.2', FHost.Query.Base);
  Assert.AreEqual(5, FHost.Query.MaxRuns);
  Assert.IsTrue(FHost.Query.DryRun);
  Assert.IsTrue(FHost.Query.Json);
  Assert.IsFalse(Assigned(FHost.Query.Probe));
end;

procedure TMcpBreakingChangeToolTests.RejectsBadArguments(const AArguments, ANamed: string);
var
  mText: string;
begin
  Assert.IsFalse(Invoke(AArguments, mText));
  Assert.Contains(mText, ANamed);
  Assert.AreEqual(0, FHost.Calls);
end;

procedure TMcpBreakingChangeToolTests.ReportsFailedRun;
var
  mText: string;
begin
  FHost.Failed := True;
  Assert.IsFalse(Invoke('{"test":"U.F.M"}', mText));
  Assert.AreEqual('Bericht', mText);
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpBreakingChangeToolTests);

end.
