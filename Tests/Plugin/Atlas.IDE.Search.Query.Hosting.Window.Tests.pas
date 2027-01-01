/// <summary>Tests des Fensters „Atlas-Abfrage“ (TAtlasIdeCodeQueryWindow) ohne IDE: Kennung, Ruhe ohne Fenster, gelieferter Frame.</summary>
unit Atlas.IDE.Search.Query.Hosting.Window.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Search.Query.Hosting.Window;

type
  /// <summary>Das Fenster meldet sich unter seiner Kennung an und zeigt ohne IDE nichts.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasIdeCodeQueryWindowTests = class
  private
    /// <summary>Prüfling.</summary>
    FWindow: TAtlasIdeCodeQueryWindow;
    /// <summary>Verdrahtete Frames.</summary>
    FWired: Integer;
    /// <summary>Rückrufe, die noch jemand hält.</summary>
    FReceivers: Integer;
    /// <summary>Fenster, dessen Rückruf die Frames zählt.</summary>
    function NewWindow: TAtlasIdeCodeQueryWindow;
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
    /// <summary>Ohne andockbare Fenster gibt es keinen Inhalt.</summary>
    [Test]
    procedure WithoutIdeNothingIsShown;
    /// <summary>Nach dem Anlegen durch die IDE liefert das Fenster seinen Frame.</summary>
    [Test]
    procedure DeliveredFrameIsKnown;
    /// <summary>Jeder neue Frame läuft durch das Verdrahten des Besitzers, und zwar genau einmal.</summary>
    [Test]
    procedure DeliveredFrameIsWiredOnce;
    /// <summary>Nach dem Freigeben hält das Fenster den Rückruf seines Besitzers nicht mehr.</summary>
    [Test]
    procedure FreedWindowDropsTheCallback;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.IDE.Search.Query.Hosting.Frame,
  Atlas.Tests.DockFake,
  Atlas.Tests.LifeToken;

procedure TAtlasIdeCodeQueryWindowTests.Setup;
begin
  FWired := 0;
  FReceivers := 0;
  FWindow := NewWindow;
end;

procedure TAtlasIdeCodeQueryWindowTests.TearDown;
begin
  FreeAndNil(FWindow);
end;

procedure TAtlasIdeCodeQueryWindowTests.IdentifierStaysTheSame;
begin
  Assert.AreEqual('AtlasQuery', FWindow.Dock.GetIdentifier);
  Assert.AreNotEqual('', FWindow.Dock.GetCaption);
end;

procedure TAtlasIdeCodeQueryWindowTests.WithoutIdeNothingIsShown;
begin
  Assert.IsTrue(FWindow.Open = nil, 'gezeigt');
  Assert.IsTrue(FWindow.QueryFrame = nil, 'Inhalt');
end;

procedure TAtlasIdeCodeQueryWindowTests.DeliveredFrameIsKnown;
begin
  Assert.IsTrue(TFakeDock.Deliver(FWindow.Dock) is TAtlasCodeQueryFrame);
  Assert.IsTrue(FWindow.QueryFrame <> nil);
end;

procedure TAtlasIdeCodeQueryWindowTests.DeliveredFrameIsWiredOnce;
begin
  TFakeDock.Deliver(FWindow.Dock);
  Assert.AreEqual(1, FWired);
end;

procedure TAtlasIdeCodeQueryWindowTests.FreedWindowDropsTheCallback;
begin
  Assert.AreEqual(1, FReceivers, 'angemeldet');
  FreeAndNil(FWindow);
  Assert.AreEqual(0, FReceivers, 'freigegeben');
end;

function TAtlasIdeCodeQueryWindowTests.NewWindow: TAtlasIdeCodeQueryWindow;
var
  mToken: IInterface;
begin
  mToken := TLifeToken.New(@FReceivers);
  Result := TAtlasIdeCodeQueryWindow.Create(
    procedure(AFrame: TAtlasCodeQueryFrame)
    begin
      Assert.IsNotNull(mToken);
      Inc(FWired);
    end);
end;

end.
