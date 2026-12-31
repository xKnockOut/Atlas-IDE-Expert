unit Mcp.Internals.Tools.IdeContext.Tests;

// Tests für get_ide_context am Server: liest den Zustand der laufenden IDE und nennt den Grund, wenn es keinen gibt.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.McpToolBench;

type
  [TestFixture]
  TMcpToolsIdeContextTests = class
  private
    FBench: TMcpToolBench;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ReportsRunningIde;
    /// <summary>Ohne IDE und mit einer IDE ohne Zustand sind verschiedene Antworten, keine Fehler.</summary>
    [Test]
    procedure WithoutStateExplainsWhy;
    [Test]
    procedure UnknownIdeIsError;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Text.IdeContext.Contract,
  Atlas.Text.IdeContext,
  Mcp.Internals.Tools.IdeContext;

procedure TMcpToolsIdeContextTests.Setup;
begin
  FBench := TMcpToolBench.Create(TServerSettings.Default);
  RegisterIdeContextTools(FBench.NewContext);
end;

procedure TMcpToolsIdeContextTests.TearDown;
begin
  FreeAndNil(FBench);
end;

procedure TMcpToolsIdeContextTests.ReportsRunningIde;
var
  mContext: TIdeContext;
begin
  mContext := Default(TIdeContext);
  mContext.Pid := FBench.Plugin.Pid;
  // Ohne Zeitangabe gälte der Stand als Jahrhunderte alt; das Alter prüft Mcp.Internals.IdeContext.Tests.
  mContext.AtUtc := Now;
  mContext.Project.FileName := 'C:\P\App.dproj';
  FBench.Plugin.PublishContext(TIdeContexts.ToJson(mContext));
  Assert.Contains(FBench.Text('get_ide_context', '{}'), 'App.dproj');
  Assert.Contains(FBench.Text('get_ide_context', '{"format":"json"}'), UIntToStr(FBench.Plugin.Pid));
end;

procedure TMcpToolsIdeContextTests.WithoutStateExplainsWhy;
begin
  Assert.AreEqual('Keine IDE mit Atlas-Plugin gefunden.', FBench.Text('get_ide_context', '{}'));
  FBench.Plugin.Publish('"files":[]');
  Assert.Contains(FBench.Text('get_ide_context', '{}'), UIntToStr(FBench.Plugin.Pid));
end;

procedure TMcpToolsIdeContextTests.UnknownIdeIsError;
var
  mContext: TIdeContext;
begin
  mContext := Default(TIdeContext);
  mContext.Pid := FBench.Plugin.Pid;
  FBench.Plugin.PublishContext(TIdeContexts.ToJson(mContext));
  Assert.Contains(FBench.Error('get_ide_context', '{"ide":7}'), 'Prozess 7');
  Assert.Contains(FBench.Error('get_ide_context', '{"format":"xml"}'), '"format"');
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpToolsIdeContextTests);

end.
