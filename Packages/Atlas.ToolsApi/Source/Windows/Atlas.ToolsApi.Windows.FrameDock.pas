/// <summary>Andockbares Atlas-Fenster aus Kennung, Titel und Frame-Klasse ohne eigene INTACustomDockableForm.</summary>
/// <remarks>
/// Andockbares Fenster eines Moduls (#2583): eine INTACustomDockableForm für jeden Frame. Das Fenster nennt Kennung,
/// Titel (jedes Mal neu gelesen, also in der aktuellen Sprache), Frame-Klasse und was bei einem neuen Frame geschieht;
/// Menü, Leiste und eigener Stand im Desktop bleiben leer.
/// - Verwaltung der Form (Desktop speichern, X versteckt nur, die IDE gibt sie selbst frei) in TAtlasIdeDockWindow.
/// - Ein neuer Frame bekommt Atlas-Symbol und IDE-Thema, danach läuft der Rückruf.
/// - Nach dem Freigeben erreicht die IDE den Rückruf nicht mehr, auch wenn sie das Fenster noch hält (Regel 3).
/// Nur im Hauptthread.</remarks>
unit Atlas.ToolsApi.Windows.FrameDock;

interface

uses
  System.SysUtils,
  Vcl.Forms,
  ToolsAPI,
  Atlas.Plugin.ActivityBar.Contract,
  Atlas.ToolsApi.Windows.DockWindow,
  Atlas.Text.TestSeam;

type
  /// <summary>Andockbares Fenster mit einem Frame.</summary>
  TAtlasFrameDock = class
  private
    FHost: TAtlasIdeDockWindow;
    FDock: INTACustomDockableForm;
    /// <summary>Dasselbe Objekt wie FDock, um beim Freigeben den Rückruf zu lösen.</summary>
    FDockable: TObject;
    FOnFrame: TProc<TCustomFrame>;
    /// <summary>Frame, der schon beim Anmelden kam; nil, sobald FHost ihn kennt.</summary>
    FEarly: TCustomFrame;
    /// <summary>Übergibt AFrame an FHost und setzt sein Symbol.</summary>
    procedure Adopt(AFrame: TCustomFrame);
    /// <summary>Neuer Frame der IDE: merken, Symbol und Thema setzen, Rückruf.</summary>
    procedure FrameCreated(AFrame: TCustomFrame);
  public
    /// <summary>Meldet das Fenster bei der IDE an, damit der Desktop es speichert und wiederherstellt; gezeigt wird es
    /// erst mit Show. AIdentifier: feste Kennung im Desktop, AOnFrame: neuer Frame zum Verdrahten.</summary>
    constructor Create(const AIdentifier: string; const ACaption: TFunc<string>; AFrameClass: TCustomFrameClass;
      const AOnFrame: TProc<TCustomFrame>); overload;
    /// <summary>Wie oben; AOnSave: die IDE speichert den Desktop (nil = nichts zu sichern).</summary>
    constructor Create(const AIdentifier: string; const ACaption: TFunc<string>; AFrameClass: TCustomFrameClass;
      const AOnFrame: TProc<TCustomFrame>; const AOnSave: TProc); overload;
    /// <summary>Meldet ab und gibt die Form frei, falls sie noch lebt.</summary>
    destructor Destroy; override;
    /// <summary>Zeigt das Fenster, legt es bei Bedarf an; nil, wenn die IDE keine andockbaren Fenster anbietet.
    /// </summary>
    function Show: TCustomFrame; overload;
    /// <summary>Wie Show; ACreated: Die Form ist eben erst entstanden. False ohne Frame.</summary>
    function Show(out ACreated: Boolean): Boolean; overload;
    /// <summary>Wie Show; ein neu angelegtes, schwebendes Fenster dockt einmal als Reiter neben die Projektverwaltung
    /// der IDE (Vorgabeplatz rechts; APlaced: schon einmal so angedockt). True, wenn es jetzt angedockt hat; der
    /// Aufrufer merkt sich das.</summary>
    function PresentBesideProjectManager(APlaced: Boolean): Boolean;
    /// <summary>Lebende Form des Fensters oder nil; legt nichts an.</summary>
    function Form: TCustomForm;
    /// <summary>Lebender Frame oder nil; legt nichts an.</summary>
    function Frame: TCustomFrame;
    /// <summary>Ist das Fenster wirklich zu sehen?</summary>
    function Visible: Boolean;
    /// <summary>Versteckt das Fenster wie das X der IDE.</summary>
    procedure Hide;
    /// <summary>Dockt das Fenster auf der Seite ASide einer Aktivitätsleiste an (#3055); nichts ohne Form.</summary>
    procedure DockTo(ASide: TAtlasActivitySide);
    /// <summary>IDE-Thema und Symbol neu setzen (nach einem Themenwechsel).</summary>
    procedure ApplyTheme;
    /// <summary>Wie Visible; ohne ADock False.</summary>
    class function IsShown(ADock: TAtlasFrameDock): Boolean; static;
    /// <summary>Wie Hide; nichts ohne ADock.</summary>
    class procedure HideIfAny(ADock: TAtlasFrameDock); static;
    /// <summary>Wie DockTo; nichts ohne ADock.</summary>
    class procedure DockIfAny(ADock: TAtlasFrameDock; ASide: TAtlasActivitySide); static;
    /// <summary>Wie ApplyTheme; nichts ohne ADock.</summary>
    class procedure ThemeIfAny(ADock: TAtlasFrameDock); static;
    /// <summary>Fenster, wie die IDE es sieht (für Tests).</summary>
    [TestSeam]
    property Dock: INTACustomDockableForm read FDock;
  end;

implementation

uses
  System.IniFiles,
  Vcl.ActnList,
  Vcl.ImgList,
  Vcl.Menus,
  Vcl.ComCtrls,
  DesignIntf;

type
  /// <summary>INTACustomDockableForm ohne eigenes Menü, eigene Leiste und eigenen Stand im Desktop.</summary>
  TFrameDockable = class(TInterfacedObject, INTACustomDockableForm)
  private
    FIdentifier: string;
    FCaption: TFunc<string>;
    /// <summary>Überschrift nach dem Lösen; vorher ''.</summary>
    FLastCaption: string;
    FFrameClass: TCustomFrameClass;
    FOnCreated: TProc<TCustomFrame>;
    FOnSave: TProc;
  public
    constructor Create(const AIdentifier: string; const ACaption: TFunc<string>; AFrameClass: TCustomFrameClass;
      const AOnCreated: TProc<TCustomFrame>; const AOnSave: TProc);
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
    /// <summary>Neue Frames melden sich nicht mehr, die Überschrift bleibt als Text stehen: Danach ruft die IDE nichts
    /// mehr im Modul auf.</summary>
    procedure Detach;
  end;

{ TFrameDockable }

constructor TFrameDockable.Create(const AIdentifier: string; const ACaption: TFunc<string>;
  AFrameClass: TCustomFrameClass; const AOnCreated: TProc<TCustomFrame>; const AOnSave: TProc);
begin
  inherited Create;
  FIdentifier := AIdentifier;
  FCaption := ACaption;
  FFrameClass := AFrameClass;
  FOnCreated := AOnCreated;
  FOnSave := AOnSave;
end;

function TFrameDockable.GetCaption: string;
begin
  Result := FLastCaption;
  if Assigned(FCaption) then
  begin
    Result := FCaption();
  end;
end;

function TFrameDockable.GetIdentifier: string;
begin
  Result := FIdentifier;
end;

function TFrameDockable.GetFrameClass: TCustomFrameClass;
begin
  Result := FFrameClass;
end;

procedure TFrameDockable.FrameCreated(AFrame: TCustomFrame);
begin
  if Assigned(FOnCreated) and (AFrame is FFrameClass) then
  begin
    FOnCreated(AFrame);
  end;
end;

function TFrameDockable.GetMenuActionList: TCustomActionList;
begin
  Result := nil;
end;

function TFrameDockable.GetMenuImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TFrameDockable.CustomizePopupMenu(PopupMenu: TPopupMenu);
begin
end;

function TFrameDockable.GetToolbarActionList: TCustomActionList;
begin
  Result := nil;
end;

function TFrameDockable.GetToolbarImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TFrameDockable.CustomizeToolBar(ToolBar: TToolBar);
begin
end;

procedure TFrameDockable.SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
begin
  if Assigned(FOnSave) then
  begin
    FOnSave();
  end;
end;

procedure TFrameDockable.LoadWindowState(Desktop: TCustomIniFile; const Section: string);
begin
end;

function TFrameDockable.GetEditState: TEditState;
begin
  Result := [];
end;

function TFrameDockable.EditAction(Action: TEditAction): Boolean;
begin
  Result := False;
end;

procedure TFrameDockable.Detach;
begin
  FLastCaption := GetCaption;
  FCaption := nil;
  FOnCreated := nil;
  FOnSave := nil;
end;

{ TAtlasFrameDock }

constructor TAtlasFrameDock.Create(const AIdentifier: string; const ACaption: TFunc<string>;
  AFrameClass: TCustomFrameClass; const AOnFrame: TProc<TCustomFrame>);
begin
  Create(AIdentifier, ACaption, AFrameClass, AOnFrame, nil);
end;

constructor TAtlasFrameDock.Create(const AIdentifier: string; const ACaption: TFunc<string>;
  AFrameClass: TCustomFrameClass; const AOnFrame: TProc<TCustomFrame>; const AOnSave: TProc);
var
  mDock: TFrameDockable;
begin
  inherited Create;
  FOnFrame := AOnFrame;
  mDock := TFrameDockable.Create(AIdentifier, ACaption, AFrameClass, FrameCreated, AOnSave);
  FDockable := mDock;
  FDock := mDock;
  FHost := TAtlasIdeDockWindow.Create(FDock, True);
  if FEarly <> nil then
  begin
    Adopt(FEarly);
    FEarly := nil;
  end;
end;

destructor TAtlasFrameDock.Destroy;
begin
  // Zuerst den Rückruf lösen: Die IDE kann das Fenster länger halten als dieses Objekt.
  if FDockable <> nil then
  begin
    TFrameDockable(FDockable).Detach;
  end;
  FHost.Free;
  FDock := nil;
  inherited;
end;

procedure TAtlasFrameDock.Adopt(AFrame: TCustomFrame);
begin
  FHost.FrameCreated(AFrame);
  TAtlasIdeDockWindow.UpdateIcon(FHost);
end;

procedure TAtlasFrameDock.FrameCreated(AFrame: TCustomFrame);
begin
  // Beim Anmelden (Desktop laden) kann der Frame kommen, bevor der Gastgeber steht.
  if FHost <> nil then
  begin
    Adopt(AFrame);
  end
  else
  begin
    FEarly := AFrame;
  end;
  TAtlasIdeDockWindow.ApplyIdeTheme(AFrame);
  if Assigned(FOnFrame) then
  begin
    FOnFrame(AFrame);
  end;
end;

function TAtlasFrameDock.Show: TCustomFrame;
begin
  FHost.Present;
  Result := FHost.Frame;
end;

function TAtlasFrameDock.Show(out ACreated: Boolean): Boolean;
begin
  Result := FHost.Show(ACreated);
end;

function TAtlasFrameDock.PresentBesideProjectManager(APlaced: Boolean): Boolean;
begin
  Result := FHost.PresentBesideProjectManager(APlaced);
end;

function TAtlasFrameDock.Form: TCustomForm;
begin
  Result := FHost.Form;
end;

function TAtlasFrameDock.Frame: TCustomFrame;
begin
  Result := FHost.Frame;
end;

function TAtlasFrameDock.Visible: Boolean;
begin
  Result := FHost.Shown;
end;

procedure TAtlasFrameDock.Hide;
begin
  FHost.Hide;
end;

procedure TAtlasFrameDock.DockTo(ASide: TAtlasActivitySide);
begin
  TAtlasIdeDockWindow.DockToSide(FHost, ASide);
end;

procedure TAtlasFrameDock.ApplyTheme;
begin
  if FHost.Frame <> nil then
  begin
    TAtlasIdeDockWindow.ApplyIdeTheme(FHost.Frame);
  end;
  TAtlasIdeDockWindow.UpdateIcon(FHost);
end;

class function TAtlasFrameDock.IsShown(ADock: TAtlasFrameDock): Boolean;
begin
  Result := (ADock <> nil) and ADock.Visible;
end;

class procedure TAtlasFrameDock.HideIfAny(ADock: TAtlasFrameDock);
begin
  if ADock <> nil then
  begin
    ADock.Hide;
  end;
end;

class procedure TAtlasFrameDock.DockIfAny(ADock: TAtlasFrameDock; ASide: TAtlasActivitySide);
begin
  if ADock <> nil then
  begin
    ADock.DockTo(ASide);
  end;
end;

class procedure TAtlasFrameDock.ThemeIfAny(ADock: TAtlasFrameDock);
begin
  if ADock <> nil then
  begin
    ADock.ApplyTheme;
  end;
end;

end.
