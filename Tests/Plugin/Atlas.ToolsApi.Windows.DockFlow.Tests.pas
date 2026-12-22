/// <summary>Ende und Thema eines andockbaren Fensters mit Ablauf (TAtlasDockFlow).</summary>
unit Atlas.ToolsApi.Windows.DockFlow.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.ToolsApi.Windows.Contract.DockSession;

type
  /// <summary>Ablauf, der seine Aufrufe zählt.</summary>
  TCountingSession = class(TInterfacedObject, IAtlasDockSession)
  public
    Closed: Integer;
    procedure Close;
    procedure EnsureData;
  end;

  /// <summary>TAtlasDockFlow.</summary>
  [TestFixture]
  TAtlasDockFlowTests = class
  public
    /// <summary>Release beendet den Ablauf auch ohne Fenster; ohne beides geschieht nichts.</summary>
    [Test]
    procedure ReleaseClosesSession;
    /// <summary>Ohne Fenster lässt ApplyTheme alles, wie es ist.</summary>
    [Test]
    procedure ThemeNeedsNoWindow;
  end;

implementation

uses
  Atlas.ToolsApi.Windows.DockFlow,
  Atlas.ToolsApi.Windows.FrameDock;

{ TCountingSession }

procedure TCountingSession.Close;
begin
  Inc(Closed);
end;

procedure TCountingSession.EnsureData;
begin
  // Ohne Fenster nichts zu holen.
end;

{ TAtlasDockFlowTests }

procedure TAtlasDockFlowTests.ReleaseClosesSession;
var
  mDock: TAtlasFrameDock;
  mSession: TCountingSession;
  mRef: IAtlasDockSession;
begin
  mDock := nil;
  mSession := TCountingSession.Create;
  mRef := mSession;
  TAtlasDockFlow.Release(nil, mDock);
  Assert.AreEqual(0, mSession.Closed);
  TAtlasDockFlow.Release(mRef, mDock);
  Assert.AreEqual(1, mSession.Closed);
end;

procedure TAtlasDockFlowTests.ThemeNeedsNoWindow;
var
  mDock: TAtlasFrameDock;
begin
  mDock := nil;
  TAtlasDockFlow.ApplyTheme(mDock);
  Assert.IsTrue(mDock = nil);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDockFlowTests);

end.
