unit Atlas.ToolsApi.Windows.FrameDock.Tests;

// Andockbares Fenster aus Kennung, Titel und Frame-Klasse (#2583). Das Testprogramm läuft außerhalb der IDE: Der Test
// meldet den Frame wie die IDE über FrameCreated.

interface

uses
  Vcl.Forms,
  DUnitX.TestFramework,
  Atlas.ToolsApi.Windows.FrameDock;

type
  [TestFixture]
  TAtlasFrameDockTests = class
  private
    FDock: TAtlasFrameDock;
    FSeen: TCustomFrame;
    FCaption: string;
    FSaves: Integer;
    /// <summary>Wie die IDE: Form mit dem Frame anlegen und melden.</summary>
    function Deliver: TCustomFrame;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure NamesIdentifierCaptionAndFrameClass;
    [Test]
    procedure CaptionIsReadEachTime;
    [Test]
    procedure WithoutIdeNothingIsShown;
    [Test]
    procedure NewFrameIsRememberedAndReported;
    [Test]
    procedure OtherFramesAreIgnored;
    /// <summary>Speichert die IDE den Desktop, läuft AOnSave; nach dem Freigeben nicht mehr.</summary>
    [Test]
    procedure SavingTheDesktopIsReportedUntilFreed;
    /// <summary>Ohne Form gibt es nichts anzudocken und keine neue Form.</summary>
    [Test]
    procedure WithoutFormDockingDoesNothing;
    /// <summary>Die Fassungen für „falls es ein Fenster gibt“ nehmen nil an.</summary>
    [Test]
    procedure CallsWithoutDockDoNothing;
    [Test]
    procedure HideKeepsTheFrame;
    [Test]
    procedure FreedDockReportsNothing;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.ActivityBar.Contract,
  Atlas.Vcl.Diagnostics.PluginFrame;

const
  cIdentifier = 'AtlasPluginTestFrameDock';

{ TAtlasFrameDockTests }

procedure TAtlasFrameDockTests.Setup;
begin
  FSeen := nil;
  FSaves := 0;
  FCaption := 'Test';
  FDock := TAtlasFrameDock.Create(cIdentifier,
    function: string
    begin
      Result := FCaption;
    end, TAtlasDiagnosticsFrame,
    procedure(AFrame: TCustomFrame)
    begin
      FSeen := AFrame;
    end,
    procedure
    begin
      Inc(FSaves);
    end);
end;

procedure TAtlasFrameDockTests.TearDown;
begin
  // Gibt auch die gemeldete Form frei.
  FreeAndNil(FDock);
  FSeen := nil;
  FCaption := '';
end;

function TAtlasFrameDockTests.Deliver: TCustomFrame;
var
  mForm: TForm;
begin
  mForm := TForm.CreateNew(nil);
  Result := TAtlasDiagnosticsFrame.Create(mForm);
  Result.Parent := mForm;
  FDock.Dock.FrameCreated(Result);
end;

procedure TAtlasFrameDockTests.NamesIdentifierCaptionAndFrameClass;
begin
  Assert.AreEqual(cIdentifier, FDock.Dock.GetIdentifier);
  Assert.AreEqual('Test', FDock.Dock.GetCaption);
  Assert.IsTrue(FDock.Dock.GetFrameClass = TAtlasDiagnosticsFrame);
end;

procedure TAtlasFrameDockTests.CaptionIsReadEachTime;
begin
  Assert.AreEqual('Test', FDock.Dock.GetCaption);
  FCaption := 'Other';
  Assert.AreEqual('Other', FDock.Dock.GetCaption);
end;

procedure TAtlasFrameDockTests.WithoutIdeNothingIsShown;
begin
  Assert.IsNull(FDock.Show);
  Assert.IsNull(FDock.Frame);
  Assert.IsFalse(FDock.Visible);
end;

procedure TAtlasFrameDockTests.NewFrameIsRememberedAndReported;
var
  mFrame: TCustomFrame;
begin
  mFrame := Deliver;
  Assert.AreSame(mFrame, FSeen);
  Assert.AreSame(mFrame, FDock.Frame);
end;

procedure TAtlasFrameDockTests.OtherFramesAreIgnored;
var
  mFrame: TFrame;
begin
  mFrame := TFrame.Create(nil);
  try
    FDock.Dock.FrameCreated(mFrame);
    Assert.IsNull(FSeen);
    Assert.IsNull(FDock.Frame);
  finally
    mFrame.Free;
  end;
end;

procedure TAtlasFrameDockTests.SavingTheDesktopIsReportedUntilFreed;
var
  mDock: INTACustomDockableForm;
begin
  mDock := FDock.Dock;
  mDock.SaveWindowState(nil, '', False);
  Assert.AreEqual(1, FSaves);
  FreeAndNil(FDock);
  mDock.SaveWindowState(nil, '', False);
  Assert.AreEqual(1, FSaves, 'nach dem Freigeben nicht mehr');
end;

procedure TAtlasFrameDockTests.WithoutFormDockingDoesNothing;
var
  mCreated: Boolean;
begin
  FDock.DockTo(TAtlasActivitySide.Left);
  Assert.IsNull(FDock.Form);
  Assert.IsFalse(FDock.Show(mCreated));
  Assert.IsFalse(mCreated);
end;

procedure TAtlasFrameDockTests.CallsWithoutDockDoNothing;
begin
  TAtlasFrameDock.HideIfAny(nil);
  TAtlasFrameDock.DockIfAny(nil, TAtlasActivitySide.Right);
  TAtlasFrameDock.ThemeIfAny(nil);
  Assert.IsFalse(TAtlasFrameDock.IsShown(nil));
end;

procedure TAtlasFrameDockTests.HideKeepsTheFrame;
begin
  TForm(Deliver.Parent).Show;
  Assert.IsTrue(FDock.Visible);
  FDock.Hide;
  Assert.IsFalse(FDock.Visible);
  Assert.IsNotNull(FDock.Frame);
end;

procedure TAtlasFrameDockTests.FreedDockReportsNothing;
var
  mDock: INTACustomDockableForm;
  mForm: TForm;
  mFrame: TCustomFrame;
begin
  mDock := FDock.Dock;
  FCaption := 'Other';
  FreeAndNil(FDock);
  // Die IDE kann das Fenster länger halten als sein Modul: Die Überschrift ist dann eine Kopie.
  FCaption := 'Gone';
  Assert.AreEqual('Other', mDock.GetCaption);
  mForm := TForm.CreateNew(nil);
  try
    mFrame := TAtlasDiagnosticsFrame.Create(mForm);
    mFrame.Parent := mForm;
    mDock.FrameCreated(mFrame);
    Assert.IsNull(FSeen);
  finally
    mForm.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasFrameDockTests);

end.
