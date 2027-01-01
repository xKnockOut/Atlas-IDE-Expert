/// <summary>Tests des Fensters „Atlas-Baseline“ (TAtlasIdeBaselineWindow) ohne IDE: Kennung, Ruhe ohne Fenster, gelieferter Frame.</summary>
unit Atlas.IDE.Rules.BaselineView.Hosting.Window.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Rules.BaselineView.Contract,
  Atlas.IDE.Rules.BaselineView.Hosting.Window;

type
  /// <summary>Das Fenster meldet sich unter seiner Kennung an und zeigt ohne IDE nichts.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasIdeBaselineWindowTests = class
  private
    /// <summary>Prüfling.</summary>
    FWindow: TAtlasIdeBaselineWindow;
    /// <summary>Auswertung, die nur einen Hinweis zeigt.</summary>
    function Session: TAtlasBaselineSession;
    /// <summary>Liefert einen Frame wie die IDE und nennt den Hinweis, den er zeigt.</summary>
    function DeliveredMessage: string;
  public
    /// <summary>Neues, angemeldetes Fenster.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt das Fenster mit einer gelieferten Form frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Unter dieser Kennung steht das Fenster im gespeicherten Desktop.</summary>
    [Test]
    procedure IdentifierStaysTheSame;
    /// <summary>Ohne andockbare Fenster wartet die Auswertung auf den Frame und erscheint, sobald er da ist.</summary>
    [Test]
    procedure PendingSessionReachesTheFrame;
    /// <summary>Ein zweiter Frame bekommt die schon gezeigte Auswertung nicht noch einmal.</summary>
    [Test]
    procedure SessionIsShownOnce;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.IDE.Rules.BaselineView.Hosting.Frame,
  Atlas.Tests.DockFake;

const
  cMessage = 'keine Baseline';

procedure TAtlasIdeBaselineWindowTests.Setup;
begin
  FWindow := TAtlasIdeBaselineWindow.Create;
end;

procedure TAtlasIdeBaselineWindowTests.TearDown;
begin
  FreeAndNil(FWindow);
end;

procedure TAtlasIdeBaselineWindowTests.IdentifierStaysTheSame;
begin
  Assert.AreEqual('AtlasBaseline', FWindow.Dock.GetIdentifier);
  Assert.AreNotEqual('', FWindow.Dock.GetCaption);
end;

procedure TAtlasIdeBaselineWindowTests.PendingSessionReachesTheFrame;
begin
  Assert.IsFalse(FWindow.ShowSession(Session), 'ohne IDE');
  Assert.AreEqual(cMessage, DeliveredMessage);
end;

procedure TAtlasIdeBaselineWindowTests.SessionIsShownOnce;
begin
  FWindow.ShowSession(Session);
  DeliveredMessage;
  // Die IDE gibt die Form frei und legt das Fenster später neu an.
  FWindow.Form.Free;
  Assert.AreEqual('', DeliveredMessage);
end;

function TAtlasIdeBaselineWindowTests.Session: TAtlasBaselineSession;
begin
  Result := Default(TAtlasBaselineSession);
  Result.Message := cMessage;
end;

function TAtlasIdeBaselineWindowTests.DeliveredMessage: string;
begin
  Result := (TFakeDock.Deliver(FWindow.Dock) as TAtlasBaselineFrame).Session.Message;
end;

end.
