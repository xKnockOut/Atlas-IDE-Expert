unit Mcp.Internals.WorkspaceTools.Tests;

// Werkzeuge über dem Arbeitsbereich des Hosts (Projekt aus Atlas.Tests.McpProject): Pfadregeln für den Arbeitsordner,
// Codewerkzeuge mit Symbolen des Projekts und das Protokoll der schreibenden Aufrufe.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpWorkspaceToolsTests = class
  public
    /// <summary>Alle Werkzeuge entstehen; die Bearbeitung bekommt Dateioperationen und Protokoll.</summary>
    [Test]
    procedure CreatesConnectedTools;
    /// <summary>Pfade im Arbeitsordner gelten, darüber hinaus nicht (#99).</summary>
    [Test]
    procedure GuardKeepsToWorkingFolder;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.McpProject,
  Mcp.Contract.Errors,
  Mcp.Contract.Host,
  Mcp.Internals.WorkspaceTools;

{ TMcpWorkspaceToolsTests }

procedure TMcpWorkspaceToolsTests.CreatesConnectedTools;
var
  mProject: TTestMcpProject;
  mTools: TMcpWorkspaceTools;
  mHost: TMcpHost;
  mAudit: string;
begin
  mProject := TTestMcpProject.Create;
  try
    mProject.Start;
    mHost := mProject.Services.Host;
    mHost.Audit :=
      procedure(AText: string)
      begin
        mAudit := AText;
      end;
    mTools := TMcpWorkspaceTools.Create(mHost, mProject.Services.ImpactOptions());
    try
      Assert.IsNotNull(mTools.Index);
      Assert.IsTrue(Assigned(mTools.Edit.Files.CreateFile), 'Dateioperationen');
      Assert.IsTrue(Assigned(mTools.Code.CheckSource), 'Symbole des Projekts');
      mTools.Edit.Audit('geschrieben');
      Assert.AreEqual('geschrieben', mAudit);
    finally
      mTools.Free;
    end;
  finally
    mProject.Free;
  end;
end;

procedure TMcpWorkspaceToolsTests.GuardKeepsToWorkingFolder;
var
  mProject: TTestMcpProject;
  mTools: TMcpWorkspaceTools;
begin
  mProject := TTestMcpProject.Create;
  try
    mProject.Start;
    mTools := TMcpWorkspaceTools.Create(mProject.Services.Host, mProject.Services.ImpactOptions());
    try
      Assert.AreEqual('Farben.pas', ExtractFileName(mTools.Guard.Resolve('Farben.pas')));
      Assert.WillRaise(
        procedure
        begin
          mTools.Guard.Resolve(TPath.Combine('..', 'fremd.pas'));
        end, EMcpToolError);
    finally
      mTools.Free;
    end;
  finally
    mProject.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpWorkspaceToolsTests);

end.
