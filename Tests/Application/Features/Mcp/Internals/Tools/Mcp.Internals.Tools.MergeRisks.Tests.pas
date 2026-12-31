unit Mcp.Internals.Tools.MergeRisks.Tests;

// Tests des Werkzeugs get_merge_risks (#3637) über eine Attrappe des Hosts: Argumente kommen als Anfrage an (Vorgaben
// für depth und Format), depth außerhalb 0..3 und ein unbekanntes Format sind Fehler, ein Fehler des Laufs ist ein
// Fehler des Werkzeugs, und der Host bekommt die Prüfung je Stand über den Index des Servers mit den Namespaces des
// Projekts.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpMergeRisksToolTests = class
  public
    /// <summary>Vorgaben: depth 1, Text, Branch und Ziel leer; Arbeitsordner als Root; die Prüfung ist gesetzt.
    /// </summary>
    [Test]
    procedure PassesArgumentsWithDefaults;
    [Test]
    procedure PassesAllArguments;
    /// <summary>Die Zuordnungen aus vcs.projects gehen mit, damit der Host den Hauptbranch des Projekts findet.
    /// </summary>
    [Test]
    procedure PassesProjectsOfSettings;
    /// <summary>Die Prüfung löst Units mit den Namespaces des Projekts auf: Mit Ref gilt uses Basis für Ref.Basis, ohne
    /// ist der Name daraus unbekannt.</summary>
    [Test]
    procedure ChecksWithNamespacesOfProject;
    /// <summary>depth außerhalb 0..3 und unbekanntes Format: Fehler, der Host wird nicht gefragt.</summary>
    [Test]
    procedure RejectsBadDepthAndFormat;
    /// <summary>Fehler des Laufs: Fehler des Werkzeugs mit dem Text des Hosts.</summary>
    [Test]
    procedure ReportsFailedRun;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Mcp.Internals.Server,
  Mcp.Internals.CodeTools,
  Mcp.Internals.Tools.Context,
  Mcp.Contract.MergeRisks,
  Mcp.Contract.Workspace,
  Atlas.Common.Index.Extractor,
  Atlas.Tests.McpWorkspace,
  Core.MergeRisks.TestSupport,
  Mcp.Internals.Tools.MergeRisks;

type
  /// <summary>Attrappe des Hosts: merkt sich die Anfrage, ruft die Prüfung einmal auf und antwortet mit festem Text.
  /// </summary>
  TFakeMergeRisks = class(TInterfacedObject, IMcpMergeRisks)
  public
    Calls: Integer;
    Query: TMcpMergeRiskQuery;
    Failed: Boolean;
    CheckResult: Boolean;
    /// <summary>Units des Stands für die Prüfung.</summary>
    Units: TArray<TMcpMergeRiskUnit>;
    /// <summary>Befunde der Prüfung.</summary>
    Findings: TArray<TMcpMergeRiskFinding>;
    function Run(const AQuery: TMcpMergeRiskQuery; const ACheck: TMcpMergeRiskCheck; out AFailed: Boolean): string;
  end;

function TFakeMergeRisks.Run(const AQuery: TMcpMergeRiskQuery; const ACheck: TMcpMergeRiskCheck;
  out AFailed: Boolean): string;
begin
  Inc(Calls);
  Query := AQuery;
  AFailed := Failed;
  CheckResult := Assigned(ACheck) and ACheck(Units, Findings);
  Result := 'Antwort';
end;

/// <summary>Ruft get_merge_risks mit AArguments (JSON-Text) im Arbeitsbereich AWorkspace (nil = keiner) über AIndex
/// auf; False bei einem Fehler des Werkzeugs.</summary>
function InvokeOver(const AIndex: ISymbolIndex; const AWorkspace: IMcpWorkspace; const AFake: TFakeMergeRisks;
  const AArguments: string; out AText: string): Boolean;
var
  mServer: TMcpServer;
  mContext: TMcpToolContext;
  mArguments: TJSONObject;
begin
  mServer := TMcpServer.Create('Atlas', '0');
  try
    mContext := Default(TMcpToolContext);
    mContext.Server := mServer;
    mContext.Root := '/repo';
    mContext.Index := AIndex;
    mContext.Workspace := AWorkspace;
    mContext.Code := TMcpCodeTools.Create(AIndex, nil, nil);
    try
      mContext.Adapters.MergeRisks := AFake;
      RegisterMergeRisksTool(mContext);
      mArguments := TJSONObject.ParseJSONValue(AArguments) as TJSONObject;
      try
        Result := mServer.InvokeTool('get_merge_risks', mArguments, AText);
      finally
        mArguments.Free;
      end;
    finally
      mContext.Code.Free;
    end;
  finally
    mServer.Free;
  end;
end;

/// <summary>Wie InvokeOver mit leerem Index.</summary>
function InvokeIn(const AWorkspace: IMcpWorkspace; const AFake: TFakeMergeRisks; const AArguments: string;
  out AText: string): Boolean;
var
  mIndex: ISymbolIndex;
begin
  mIndex := TSymbolIndex.Create;
  Result := InvokeOver(mIndex, AWorkspace, AFake, AArguments, AText);
end;

function Invoke(const AFake: TFakeMergeRisks; const AArguments: string; out AText: string): Boolean;
begin
  Result := InvokeIn(nil, AFake, AArguments, AText);
end;

procedure TMcpMergeRisksToolTests.PassesProjectsOfSettings;
var
  mFake: TFakeMergeRisks;
  mKeep: IMcpMergeRisks;
  mWorkspace: IMcpWorkspace;
  mSettings: TServerSettings;
  mText: string;
begin
  mFake := TFakeMergeRisks.Create;
  mKeep := mFake;
  mSettings := TServerSettings.Default;
  mSettings.VcsProjects := '[{"match": "/repo", "mainBranch": "develop"}]';
  mWorkspace := TFakeMcpWorkspace.Create(mSettings);
  Assert.IsTrue(InvokeIn(mWorkspace, mFake, '{}', mText), mText);
  Assert.AreEqual(mSettings.VcsProjects, mFake.Query.Projects);
  mSettings := Default(TServerSettings);
end;

/// <summary>Zahl der Befunde einer Unit mit uses Basis, die eine Routine aus Ref.Basis ruft, mit den Namespaces
/// ANamespaces im Arbeitsbereich.</summary>
function FindingsWithNamespaces(const ANamespaces: TArray<string>): Integer;
const
  cBasisUnit = 'unit Ref.Basis;'#10'interface'#10'procedure Zaehle;'#10'implementation'#10'procedure Zaehle;'#10 +
    'begin'#10'end;'#10'end.';
  cUserUnit = 'unit Nutzer;'#10'interface'#10'implementation'#10'uses Basis;'#10'procedure Los;'#10'begin'#10 +
    '  Zaehle;'#10'end;'#10'end.';
var
  mFake: TFakeMergeRisks;
  mKeep: IMcpMergeRisks;
  mFakeWorkspace: TFakeMcpWorkspace;
  mWorkspace: IMcpWorkspace;
  mIndex: ISymbolIndex;
  mText: string;
begin
  mIndex := TMergeRiskRepository.SystemIndex;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cBasisUnit, '/repo/Ref.Basis.pas', nil));
  mFakeWorkspace := TFakeMcpWorkspace.Create(TServerSettings.Default);
  mWorkspace := mFakeWorkspace;
  mFakeWorkspace.UsedNamespaces := ANamespaces;
  mFake := TFakeMergeRisks.Create;
  mKeep := mFake;
  SetLength(mFake.Units, 1);
  mFake.Units[0].Path := 'Nutzer.pas';
  mFake.Units[0].FileName := '/repo/Nutzer.pas';
  mFake.Units[0].Text := cUserUnit;
  Assert.IsTrue(InvokeOver(mIndex, mWorkspace, mFake, '{}', mText), mText);
  Assert.IsTrue(mFake.CheckResult, 'Prüfung aussagekräftig');
  Result := Length(mFake.Findings);
end;

procedure TMcpMergeRisksToolTests.ChecksWithNamespacesOfProject;
begin
  Assert.AreEqual(0, FindingsWithNamespaces(['Ref']));
end;

procedure TMcpMergeRisksToolTests.PassesArgumentsWithDefaults;
var
  mFake: TFakeMergeRisks;
  mKeep: IMcpMergeRisks;
  mText: string;
begin
  mFake := TFakeMergeRisks.Create;
  mKeep := mFake;
  mFake.CheckResult := True;
  Assert.IsTrue(Invoke(mFake, '{}', mText), mText);
  Assert.AreEqual('Antwort', mText);
  Assert.AreEqual('/repo', mFake.Query.Root);
  Assert.AreEqual('', mFake.Query.Branch);
  Assert.AreEqual('', mFake.Query.Target);
  Assert.AreEqual('', mFake.Query.Projects, 'ohne Arbeitsbereich keine Einstellungen');
  Assert.AreEqual(1, mFake.Query.Depth);
  Assert.IsFalse(mFake.Query.Json);
  Assert.IsFalse(mFake.CheckResult, 'leerer Index ohne System: Prüfung nicht aussagekräftig');
end;

procedure TMcpMergeRisksToolTests.PassesAllArguments;
var
  mFake: TFakeMergeRisks;
  mKeep: IMcpMergeRisks;
  mText: string;
begin
  mFake := TFakeMergeRisks.Create;
  mKeep := mFake;
  Assert.IsTrue(Invoke(mFake, '{"target":" main ","branch":"feature/x","depth":0,"format":"json"}', mText), mText);
  Assert.AreEqual('main', mFake.Query.Target);
  Assert.AreEqual('feature/x', mFake.Query.Branch);
  Assert.AreEqual(0, mFake.Query.Depth);
  Assert.IsTrue(mFake.Query.Json);
end;

procedure TMcpMergeRisksToolTests.RejectsBadDepthAndFormat;
var
  mFake: TFakeMergeRisks;
  mKeep: IMcpMergeRisks;
  mText: string;
begin
  mFake := TFakeMergeRisks.Create;
  mKeep := mFake;
  Assert.IsFalse(Invoke(mFake, '{"depth":-1}', mText));
  Assert.Contains(mText, 'depth');
  Assert.IsFalse(Invoke(mFake, '{"depth":4}', mText));
  Assert.IsFalse(Invoke(mFake, '{"format":"xml"}', mText));
  Assert.AreEqual(0, mFake.Calls);
end;

procedure TMcpMergeRisksToolTests.ReportsFailedRun;
var
  mFake: TFakeMergeRisks;
  mKeep: IMcpMergeRisks;
  mText: string;
begin
  mFake := TFakeMergeRisks.Create;
  mKeep := mFake;
  mFake.Failed := True;
  Assert.IsFalse(Invoke(mFake, '{}', mText));
  Assert.AreEqual('Antwort', mText);
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpMergeRisksToolTests);

end.
