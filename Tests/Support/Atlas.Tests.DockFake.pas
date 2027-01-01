/// <summary>Andockbares Fenster für Tests ohne IDE.</summary>
unit Atlas.Tests.DockFake;

interface

uses
  System.IniFiles,
  Vcl.ActnList,
  Vcl.ImgList,
  Vcl.Menus,
  Vcl.ComCtrls,
  Vcl.Forms,
  DesignIntf,
  ToolsAPI;

type
  /// <summary>Andockbares Fenster ohne Inhalt: nur die Kennung und die Klasse des Frames.</summary>
  TFakeDock = class(TInterfacedObject, INTACustomDockableForm)
  public const
    /// <summary>Kennung des Fensters.</summary>
    cIdentifier = 'AtlasPluginTestDock';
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
    /// <summary>Wie die IDE: legt eine Form mit dem Frame von ADock an und meldet ihn; beide gehören danach dem
    /// Fenster hinter ADock.</summary>
    class function Deliver(const ADock: INTACustomDockableForm): TCustomFrame; static;
  end;

implementation

uses
  Atlas.Vcl.Diagnostics.PluginFrame;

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

class function TFakeDock.Deliver(const ADock: INTACustomDockableForm): TCustomFrame;
var
  mForm: TForm;
begin
  mForm := TForm.CreateNew(nil);
  Result := ADock.GetFrameClass.Create(mForm);
  Result.Parent := mForm;
  ADock.FrameCreated(Result);
end;

end.
