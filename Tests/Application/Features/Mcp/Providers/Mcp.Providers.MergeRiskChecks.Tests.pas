unit Mcp.Providers.MergeRiskChecks.Tests;

// Prüfung der Merge-Risiken für --merge-risks (#3637) über dem Projekt aus Atlas.Tests.McpProject: findet einen Namen,
// den der andere Stand entfernt hat, und schweigt bei einem passenden Stand.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpMergeRiskChecksProviderTests = class
  public
    /// <summary>Farben ohne TFarbTafel: Wahl benutzt den Typ noch.</summary>
    [Test]
    procedure ReportsRemovedType;
    /// <summary>Unveränderte Units haben keinen Befund.</summary>
    [Test]
    procedure AcceptsMatchingUnits;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Index.Extractor,
  Atlas.Tests.McpProject,
  Mcp.Contract.MergeRisks,
  Mcp.Providers.MergeRiskChecks;

const
  cSystem = 'unit System;'#13#10'interface'#13#10'type'#13#10'  Integer = -2147483648..2147483647;'#13#10 +
    '  string = type AnsiString;'#13#10'  TObject = class'#13#10'  end;'#13#10'implementation'#13#10'end.'#13#10;

function UnitOf(AProject: TTestMcpProject; const AName, AText: string): TMcpMergeRiskUnit;
begin
  Result := Default(TMcpMergeRiskUnit);
  Result.Path := AName;
  Result.FileName := AProject.PathOf(AName);
  Result.Text := AText;
end;

/// <summary>Zahl der Befunde für Wahl.pas zusammen mit AFarben als Farben.pas.</summary>
function FindingsWith(AProject: TTestMcpProject; const AFarben: string): Integer;
var
  mChecks: IMcpMergeRiskChecks;
  mCheck: TMcpMergeRiskCheck;
  mFindings: TArray<TMcpMergeRiskFinding>;
begin
  // Ohne die Unit System gilt die Prüfung als nicht aussagekräftig.
  AProject.Services.Index.AddUnit(TIndexExtractor.ExtractText(cSystem, AProject.PathOf('lib/System.pas'), nil));
  mChecks := TMcpMergeRiskChecksProvider.Create(AProject.Services.McpWorkspace, AProject.Services.Host.Adapters.TextChecks,
    AProject.Services.ImpactOptions(), AProject.Folder);
  mCheck := mChecks.Check;
  Assert.IsTrue(mCheck([UnitOf(AProject, 'Farben.pas', AFarben),
    UnitOf(AProject, 'Wahl.pas', TFile.ReadAllText(AProject.PathOf('Wahl.pas')))], mFindings), 'aussagekräftig');
  Result := Length(mFindings);
end;

{ TMcpMergeRiskChecksProviderTests }

procedure TMcpMergeRiskChecksProviderTests.ReportsRemovedType;
var
  mProject: TTestMcpProject;
begin
  mProject := TTestMcpProject.Create;
  try
    mProject.Start;
    Assert.IsTrue(FindingsWith(mProject, 'unit Farben;'#13#10'interface'#13#10'type'#13#10 +
      '  TFarbe = (fbRot, fbGruen);'#13#10'implementation'#13#10'end.'#13#10) > 0, 'TFarbTafel fehlt');
  finally
    mProject.Free;
  end;
end;

procedure TMcpMergeRiskChecksProviderTests.AcceptsMatchingUnits;
var
  mProject: TTestMcpProject;
begin
  mProject := TTestMcpProject.Create;
  try
    mProject.Start;
    Assert.AreEqual(0, FindingsWith(mProject, TFile.ReadAllText(mProject.PathOf('Farben.pas'))));
  finally
    mProject.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpMergeRiskChecksProviderTests);

end.
