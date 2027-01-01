/// <summary>Tests des Fensters „Atlas-Suche: Ersetzen“ (TAtlasIdeSearchReplaceWindow) ohne IDE: Kennung, Ruhe ohne Fenster, gelieferter Frame.</summary>
unit Atlas.IDE.Search.Find.Hosting.ReplaceWindow.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Search.Find.Hosting.ReplaceWindow;

type
  /// <summary>Das Fenster meldet sich unter seiner Kennung an und zeigt ohne IDE nichts.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasIdeSearchReplaceWindowTests = class
  private
    /// <summary>Prüfling.</summary>
    FWindow: TAtlasIdeSearchReplaceWindow;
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
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.IDE.Search.Find.Hosting.ReplaceFrame,
  Atlas.Tests.DockFake;

procedure TAtlasIdeSearchReplaceWindowTests.Setup;
begin
  FWindow := TAtlasIdeSearchReplaceWindow.Create;
end;

procedure TAtlasIdeSearchReplaceWindowTests.TearDown;
begin
  FreeAndNil(FWindow);
end;

procedure TAtlasIdeSearchReplaceWindowTests.IdentifierStaysTheSame;
begin
  Assert.AreEqual('AtlasSearchReplace', FWindow.Dock.GetIdentifier);
  Assert.AreNotEqual('', FWindow.Dock.GetCaption);
end;

procedure TAtlasIdeSearchReplaceWindowTests.WithoutIdeNothingIsShown;
begin
  Assert.IsTrue(FWindow.Open = nil, 'gezeigt');
  Assert.IsTrue(FWindow.ReplaceFrame = nil, 'Inhalt');
end;

procedure TAtlasIdeSearchReplaceWindowTests.DeliveredFrameIsKnown;
begin
  Assert.IsTrue(TFakeDock.Deliver(FWindow.Dock) is TAtlasSearchReplaceFrame);
  Assert.IsTrue(FWindow.ReplaceFrame <> nil);
end;

end.
