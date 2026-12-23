unit Atlas.ToolsApi.Windows.DockWindow.Tests;

// Verwaltung der Atlas-Dockfenster (Atlas.ToolsApi.Windows.DockWindow, #3536): Das Testprogramm läuft außerhalb der
// IDE (BorlandIDEServices = nil), ein Fenster legt hier also niemand an. Geprüft wird alles, was an einem Fenster
// hängt, das die IDE „liefert“: Der Test meldet den Frame wie die IDE über FrameCreated, zeigt, versteckt und gibt die
// Form wie die IDE frei. Dazu die Antworten ohne Fenster (nil-Gastgeber) und die Projektverwaltung.

interface

uses
  Vcl.Forms,
  DUnitX.TestFramework,
  Atlas.ToolsApi.Windows.DockWindow;

type
  [TestFixture]
  TIdeDockWindowTests = class
  private
    FHost: TAtlasIdeDockWindow;
    FOther: TForm;
    FSeenId: string;
    FSeenFrame: TCustomFrame;
    /// <summary>Zahl der Meldungen über OnHidden.</summary>
    FHidden: Integer;
    /// <summary>Wie die IDE: Form mit Frame anlegen und dem Gastgeber melden.</summary>
    function Deliver(out AForm: TForm): TCustomFrame;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WithoutFormThereIsNothing;
    [Test]
    procedure PresentWithoutIdeCreatesNothing;
    [Test]
    procedure ShowWithoutIdeIsFalseAndNotCreated;
    [Test]
    procedure PresentFrameCreatesTheHostOnce;
    [Test]
    procedure FrameCreatedRemembersFrameAndForm;
    [Test]
    procedure FrameCreatedReportsTheIdentifier;
    [Test]
    procedure FrameCreatedNamesTheFormAfterTheIdentifier;
    [Test]
    procedure TheFormIsADockFormOthersAreNot;
    [Test]
    procedure PresentShowsAndHideHides;
    /// <summary>OnHidden kommt, wenn die Form selbst verschwindet (X der IDE, Hide), je Schließen einmal.</summary>
    [Test]
    procedure ReportsThatTheFormIsHidden;
    /// <summary>Verschwindet nur der Gastgeber (anderer Dock-Reiter), kommt OnHidden nicht.</summary>
    [Test]
    procedure HiddenHostIsNotReported;
    /// <summary>Ein Fehler in OnHidden erreicht die IDE nicht.</summary>
    [Test]
    procedure FailingReportIsHarmless;
    [Test]
    procedure IsShownAndHideIfAnyFollowTheHost;
    [Test]
    procedure TheIdeFreeingTheFormClearsFormAndFrame;
    [Test]
    procedure DestroyFreesALivingForm;
    [Test]
    procedure DestroyAfterTheIdeFreedTheFormIsHarmless;
    [Test]
    procedure NilHostsAreHarmless;
    [Test]
    procedure PersistentWithoutIdeIsNotRegistered;
    [Test]
    procedure ProjectManagerIsFoundByName;
    [Test]
    procedure ProjectManagerIsNilWithoutSuchAForm;
    [Test]
    procedure ApplyIdeThemeWithoutIdeLeavesTheForm;
    [Test]
    procedure UpdateIconWithAFormIsHarmless;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IniFiles,
  Vcl.ActnList,
  Vcl.ImgList,
  Vcl.Menus,
  Vcl.ComCtrls,
  Vcl.ExtCtrls,
  Vcl.Graphics,
  DesignIntf,
  ToolsAPI,
  Atlas.IDE.Base.Platform.Diagnostics.PluginFrame;

const
  cIdentifier = 'AtlasPluginTestDock';

type
  /// <summary>Andockbares Fenster ohne Inhalt: nur die Kennung und die Klasse des Frames.</summary>
  TFakeDock = class(TInterfacedObject, INTACustomDockableForm)
  public
    function GetCaption: string;
    function GetIdentifier: string;
    function GetFrameClass: TCustomFrameClass;
    procedure FrameCreated(AFrame: TCustomFrame);
    function GetMenuActionList: TCustomActionList;
    function GetMenuImageList: TCustomImageList;
    procedure CustomizePopupMenu(PopupMenu: TPopupMenu);
    function GetToolbarActionList: TCustomActionList;
    function GetToolbarImageList: TCustomImageList;
    procedure CustomizeToolBar(ToolBar: TToolBar);
    procedure SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
    procedure LoadWindowState(Desktop: TCustomIniFile; const Section: string);
    function GetEditState: TEditState;
    function EditAction(Action: TEditAction): Boolean;
  end;

{ TFakeDock }

function TFakeDock.GetCaption: string;
begin
  Result := 'Test';
end;

function TFakeDock.GetIdentifier: string;
begin
  Result := cIdentifier;
end;

function TFakeDock.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasDiagnosticsFrame;
end;

procedure TFakeDock.FrameCreated(AFrame: TCustomFrame);
begin
end;

function TFakeDock.GetMenuActionList: TCustomActionList;
begin
  Result := nil;
end;

function TFakeDock.GetMenuImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TFakeDock.CustomizePopupMenu(PopupMenu: TPopupMenu);
begin
end;

function TFakeDock.GetToolbarActionList: TCustomActionList;
begin
  Result := nil;
end;

function TFakeDock.GetToolbarImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TFakeDock.CustomizeToolBar(ToolBar: TToolBar);
begin
end;

procedure TFakeDock.SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
begin
end;

procedure TFakeDock.LoadWindowState(Desktop: TCustomIniFile; const Section: string);
begin
end;

function TFakeDock.GetEditState: TEditState;
begin
  Result := [];
end;

function TFakeDock.EditAction(Action: TEditAction): Boolean;
begin
  Result := False;
end;

{ TIdeDockWindowTests }

procedure TIdeDockWindowTests.Setup;
begin
  FHost := TAtlasIdeDockWindow.Create(TFakeDock.Create, False);
  FOther := nil;
  FSeenId := '';
  FSeenFrame := nil;
  FHidden := 0;
end;

procedure TIdeDockWindowTests.TearDown;
begin
  TAtlasIdeDockWindow.OnFrameCreated := nil;
  // Gibt eine lebende Form mit frei (wie die Freigabe in der IDE).
  FreeAndNil(FHost);
  FreeAndNil(FOther);
  FSeenFrame := nil;
  FSeenId := '';
end;

function TIdeDockWindowTests.Deliver(out AForm: TForm): TCustomFrame;
begin
  AForm := TForm.CreateNew(nil);
  Result := TAtlasDiagnosticsFrame.Create(AForm);
  Result.Parent := AForm;
  FHost.FrameCreated(Result);
end;

procedure TIdeDockWindowTests.WithoutFormThereIsNothing;
begin
  Assert.IsNull(FHost.Form, 'Form');
  Assert.IsNull(FHost.Frame, 'Frame');
  Assert.IsFalse(FHost.Shown, 'sichtbar');
end;

procedure TIdeDockWindowTests.PresentWithoutIdeCreatesNothing;
begin
  FHost.Present;
  Assert.IsNull(FHost.Form);
  Assert.IsNull(FHost.Frame);
end;

procedure TIdeDockWindowTests.ShowWithoutIdeIsFalseAndNotCreated;
var
  mCreated: Boolean;
begin
  mCreated := True;
  Assert.IsFalse(FHost.Show(mCreated));
  Assert.IsFalse(mCreated);
end;

procedure TIdeDockWindowTests.PresentFrameCreatesTheHostOnce;
var
  mHost: TAtlasIdeDockWindow;
  mMade: Integer;
  mMake: TFunc<TAtlasIdeDockWindow>;
begin
  mHost := nil;
  mMade := 0;
  mMake :=
    function: TAtlasIdeDockWindow
    begin
      Inc(mMade);
      Result := TAtlasIdeDockWindow.Create(TFakeDock.Create, False);
    end;
  try
    // Ohne IDE gibt es kein Fenster, der Gastgeber aber wird angelegt und bleibt.
    Assert.IsNull(TAtlasIdeDockWindow.PresentFrame(mHost, mMake));
    Assert.IsNotNull(mHost);
    Assert.IsNull(TAtlasIdeDockWindow.PresentFrame(mHost, mMake));
    Assert.AreEqual(1, mMade, 'nur einmal angelegt');
  finally
    mHost.Free;
  end;
end;

procedure TIdeDockWindowTests.FrameCreatedRemembersFrameAndForm;
var
  mForm: TForm;
  mFrame: TCustomFrame;
begin
  mFrame := Deliver(mForm);
  Assert.AreSame(mFrame, FHost.Frame, 'Frame');
  Assert.AreSame(mForm, FHost.Form, 'Form aus dem Besitzer des Frames');
end;

procedure TIdeDockWindowTests.FrameCreatedReportsTheIdentifier;
var
  mForm: TForm;
  mFrame: TCustomFrame;
begin
  TAtlasIdeDockWindow.OnFrameCreated :=
    procedure(AIdentifier: string; AFrame: TCustomFrame)
    begin
      FSeenId := AIdentifier;
      FSeenFrame := AFrame;
    end;
  mFrame := Deliver(mForm);
  Assert.AreEqual(cIdentifier, FSeenId);
  Assert.AreSame(mFrame, FSeenFrame);
end;

procedure TIdeDockWindowTests.FrameCreatedNamesTheFormAfterTheIdentifier;
var
  mForm: TForm;
begin
  Deliver(mForm);
  Assert.AreEqual(cIdentifier, mForm.Name, 'fester Name, damit der Desktop das Fenster wiederfindet');
end;

procedure TIdeDockWindowTests.TheFormIsADockFormOthersAreNot;
var
  mForm: TForm;
begin
  Deliver(mForm);
  FOther := TForm.CreateNew(nil);
  Assert.IsTrue(TAtlasIdeDockWindow.IsDockForm(mForm), 'Form des Fensters');
  Assert.IsFalse(TAtlasIdeDockWindow.IsDockForm(FOther), 'fremde Form');
  Assert.IsFalse(TAtlasIdeDockWindow.IsDockForm(nil), 'nil');
end;

procedure TIdeDockWindowTests.PresentShowsAndHideHides;
var
  mForm: TForm;
begin
  Deliver(mForm);
  Assert.IsFalse(FHost.Shown, 'noch versteckt');
  FHost.Present;
  Assert.IsTrue(FHost.Shown, 'gezeigt');
  FHost.Hide;
  Assert.IsFalse(FHost.Shown, 'versteckt');
  Assert.AreSame(mForm, FHost.Form, 'die Form lebt weiter (das X versteckt nur)');
end;

procedure TIdeDockWindowTests.ReportsThatTheFormIsHidden;
var
  mForm: TForm;
begin
  FHost.OnHidden :=
    procedure
    begin
      Inc(FHidden);
    end;
  Deliver(mForm);
  FHost.Present;
  Assert.AreEqual(0, FHidden, 'gezeigt');
  mForm.Visible := False;
  Assert.AreEqual(1, FHidden, 'wie das X der IDE');
  FHost.Hide;
  Assert.AreEqual(1, FHidden, 'schon versteckt');
  FHost.Present;
  FHost.Hide;
  Assert.AreEqual(2, FHidden);
end;

procedure TIdeDockWindowTests.HiddenHostIsNotReported;
var
  mForm: TForm;
  mHost: TPanel;
begin
  FHost.OnHidden :=
    procedure
    begin
      Inc(FHidden);
    end;
  FOther := TForm.CreateNew(nil);
  mHost := TPanel.Create(FOther);
  mHost.Parent := FOther;
  FOther.Show;
  Deliver(mForm);
  mForm.Parent := mHost;
  FHost.Present;
  mHost.Visible := False;
  Assert.IsFalse(FHost.Shown, 'verdeckt');
  Assert.AreEqual(0, FHidden);
  mForm.Parent := nil;
end;

procedure TIdeDockWindowTests.FailingReportIsHarmless;
var
  mForm: TForm;
begin
  FHost.OnHidden :=
    procedure
    begin
      Inc(FHidden);
      raise EInvalidOpException.Create('Test');
    end;
  Deliver(mForm);
  FHost.Present;
  Assert.WillNotRaise(
    procedure
    begin
      FHost.Hide;
    end);
  Assert.AreEqual(1, FHidden);
end;

procedure TIdeDockWindowTests.IsShownAndHideIfAnyFollowTheHost;
var
  mForm: TForm;
begin
  Deliver(mForm);
  FHost.Present;
  Assert.IsTrue(TAtlasIdeDockWindow.IsShown(FHost));
  TAtlasIdeDockWindow.HideIfAny(FHost);
  Assert.IsFalse(TAtlasIdeDockWindow.IsShown(FHost));
end;

procedure TIdeDockWindowTests.TheIdeFreeingTheFormClearsFormAndFrame;
var
  mForm: TForm;
begin
  Deliver(mForm);
  // Wie die IDE beim Entladen, Desktop-Wechsel oder Beenden: Die Form geht, der Gastgeber erfährt es.
  mForm.Free;
  Assert.IsNull(FHost.Form, 'Form');
  Assert.IsNull(FHost.Frame, 'Frame');
  Assert.IsFalse(FHost.Shown);
end;

procedure TIdeDockWindowTests.DestroyFreesALivingForm;
var
  mForm: TForm;
  mForms: Integer;
begin
  Deliver(mForm);
  mForms := Screen.CustomFormCount;
  FreeAndNil(FHost);
  Assert.AreEqual(mForms - 1, Screen.CustomFormCount, 'die Form des Fensters ist mit freigegeben');
end;

procedure TIdeDockWindowTests.DestroyAfterTheIdeFreedTheFormIsHarmless;
var
  mForm: TForm;
begin
  Deliver(mForm);
  mForm.Free;
  Assert.WillNotRaise(
    procedure
    begin
      FreeAndNil(FHost);
    end);
end;

procedure TIdeDockWindowTests.NilHostsAreHarmless;
begin
  Assert.IsFalse(TAtlasIdeDockWindow.IsShown(nil));
  Assert.WillNotRaise(
    procedure
    begin
      TAtlasIdeDockWindow.HideIfAny(nil);
      TAtlasIdeDockWindow.UpdateIcon(nil);
    end);
end;

procedure TIdeDockWindowTests.PersistentWithoutIdeIsNotRegistered;
var
  mHost: TAtlasIdeDockWindow;
begin
  mHost := TAtlasIdeDockWindow.Create(TFakeDock.Create, True);
  Assert.WillNotRaise(
    procedure
    begin
      mHost.Free;
    end);
end;

procedure TIdeDockWindowTests.ProjectManagerIsFoundByName;
begin
  FOther := TForm.CreateNew(nil);
  FOther.Name := 'ProjectManagerForm';
  Assert.AreSame(FOther, TAtlasIdeDockWindow.ProjectManager);
end;

procedure TIdeDockWindowTests.ProjectManagerIsNilWithoutSuchAForm;
begin
  FOther := TForm.CreateNew(nil);
  FOther.Name := 'EineAndereForm';
  Assert.IsNull(TAtlasIdeDockWindow.ProjectManager);
end;

procedure TIdeDockWindowTests.ApplyIdeThemeWithoutIdeLeavesTheForm;
var
  mForm: TForm;
  mColor: TColor;
begin
  Deliver(mForm);
  mColor := mForm.Color;
  Assert.WillNotRaise(
    procedure
    begin
      TAtlasIdeDockWindow.ApplyIdeTheme(nil);
      TAtlasIdeDockWindow.ApplyIdeTheme(mForm);
    end);
  Assert.AreEqual(Integer(mColor), Integer(mForm.Color), 'ohne IDE-Thema bleibt die Farbe');
  Assert.AreEqual('', mForm.StyleName, 'und der Stil');
end;

procedure TIdeDockWindowTests.UpdateIconWithAFormIsHarmless;
var
  mForm: TForm;
begin
  Deliver(mForm);
  Assert.WillNotRaise(
    procedure
    begin
      TAtlasIdeDockWindow.UpdateIcon(FHost);
    end);
end;

end.
