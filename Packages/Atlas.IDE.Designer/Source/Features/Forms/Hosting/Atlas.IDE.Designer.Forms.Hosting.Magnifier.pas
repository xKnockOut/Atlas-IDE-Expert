/// <summary>Lupe für den Designer in der IDE.</summary>
/// <remarks>
/// Lupe für den Designer (#743, designer.magnifier) in der IDE:
/// - Eigener Knopf in der Designer-Leiste: Symbol öffnet und schließt die
///   Lupe (TAtlasMagnifierWindow), Pfeil = Menü (auch Kontextmenü der Lupe)
///   mit Einfrieren, Stufe, Raster, Kanten und Kopieren.
/// - Taste designer.magnifier.key (Vorgabe Strg+Alt+L), solange ein Designer
///   gezeigt wird: öffnet die Lupe, bei offener Lupe friert sie den Ausschnitt
///   ein bzw. lässt ihn wieder der Maus folgen. Eingefroren verschieben die
///   Pfeiltasten im Designer den Ausschnitt um ein Pixel.
/// - Ein eigener Takt (30 ms) holt den Ausschnitt nur, wenn sich die Maus
///   bewegt hat oder seit dem letzten Mal 300 ms vergangen sind (Designer
///   geändert). Über der Lupe selbst bleibt das letzte Bild stehen.
/// - Kopfzeile: Koordinaten in DFM-Pixeln des Formulars (Bildschirmpixel über
///   CurrentPPI und PixelsPerInch des Formulars, IAtlasMagnifier.ToDesign) und
///   relativ zum Elternelement der Komponente darunter. Fußzeile: Farbe als
///   Hex, Systemfarben und VCL-Name, Name der Komponente.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.Magnifier;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Menus,
  Atlas.IDE.Designer.Forms.Contract.Magnifier,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Designer.Forms.Hosting.Context,
  Atlas.IDE.Designer.Forms.Hosting.BarView,
  Atlas.IDE.Designer.Forms.Hosting.MagnifierView,
  Atlas.ToolsApi.Keys.Hook,
  Atlas.IDE.Designer.Forms.Hosting.Tool;

type
  /// <summary>Zustand der Lupe: Zoomstufe, Raster, Kanten, eingefroren und Mitte des Ausschnitts.</summary>
  TAtlasMagnifierState = record
    Zoom: Integer;
    Grid: Boolean;
    Edges: Boolean;
    Frozen: Boolean;
    Center: TPoint;
  end;

  TAtlasIdeMagnifier = class;

  /// <summary>Taste der Lupe und, eingefroren, die Pfeiltasten.</summary>
  TAtlasMagnifierKeys = class(TAtlasKeyClient)
  private
    FOwner: TAtlasIdeMagnifier;
  protected
    function WantsKey(AKey: Word; AShift: TShiftState): Boolean; override;
    procedure HandleKey(AKey: Word; AShift: TShiftState); override;
  end;

  TAtlasIdeMagnifier = class(TAtlasIdeDesignerTool)
  public const
    cId = 'magnifier';
  private
    FWindow: TAtlasMagnifierWindow;
    FMenu: TPopupMenu;
    FTimer: TTimer;
    FKeys: TAtlasMagnifierKeys;
    FSystemColors: TArray<TAtlasNamedColor>;
    FState: TAtlasMagnifierState;
    FLastCapture: UInt64;
    FCoordinates: string;
    FColorText: string;
    /// <summary>Legt das Fenster der Lupe an, wenn es fehlt.</summary>
    procedure EnsureWindow;
    /// <summary>Öffnet die Lupe über dem aktuellen Formular; False, wenn das nicht geht.</summary>
    function Open: Boolean;
    /// <summary>Ausschnitt holen, wenn sich die Maus bewegt hat, AForce gilt oder
    /// TAtlasMagnifier.cRefreshMs vergangen ist.</summary>
    procedure UpdateView(AForce: Boolean);
    /// <summary>Takt: aktualisiert die Ansicht geschützt.</summary>
    procedure TimerTick(Sender: TObject);
    /// <summary>Kopf- und Fußzeile: Stufe, Koordinaten, Steuerelement und Farbe unter der Maus.</summary>
    procedure Describe;
    /// <summary>Koordinaten der Maus in Pixeln der DFM; AControl: Steuerelement darunter.</summary>
    function CoordinatesOf(ARoot: TWinControl; out AControl: TControl): string;
    /// <summary>Text der Farbe ARgb mit Namen; leer ohne.</summary>
    function ColorTextOf(ARgb: Cardinal): string;
    /// <summary>Kanten der Steuerelemente im Ausschnitt.</summary>
    function EdgeLines: TArray<TAtlasMagnifierLine>;
    /// <summary>Hängt die Kanten von AControl an ALines an; ASelected: markiert.</summary>
    procedure AddEdges(var ALines: TArray<TAtlasMagnifierLine>; AControl: TControl; ASelected: Boolean);
    /// <summary>Baut das Kontextmenü auf.</summary>
    procedure BuildMenu;
    /// <summary>Eintrag ACaption mit ATag im Kontextmenü.</summary>
    procedure AddEntry(const ACaption: string; ATag: Integer; AChecked: Boolean);
    /// <summary>Öffnet das Kontextmenü neu aufgebaut.</summary>
    procedure MenuPopup(Sender: TObject);
    /// <summary>Klick im Kontextmenü: führt den Befehl geschützt aus.</summary>
    procedure MenuClick(Sender: TObject);
    /// <summary>Kopiert AText in die Zwischenablage.</summary>
    procedure CopyText(const AText: string);
    /// <summary>Setzt die Stufe AZoom und zeichnet neu.</summary>
    procedure SetZoom(AZoom: Integer);
  public
    /// <summary>AOnMessage: Zeile in der Meldungsansicht.</summary>
    constructor Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>);
    destructor Destroy; override;
    /// <summary>Ist die Lupe eingeschaltet?</summary>
    class function Available(const ASettings: TAtlasPluginSettings): Boolean; static;
    /// <summary>Knopf der Designer-Leiste: gedrückt, solange die Lupe offen ist.</summary>
    function Button: TAtlasDesignerButton;
    /// <summary>Klick auf das Symbol: Lupe öffnen oder schließen.</summary>
    procedure Toggle;
    /// <summary>Taste: öffnen, sonst einfrieren bzw. wieder folgen.</summary>
    procedure KeyPressed;
    /// <summary>Eingefroren: Ausschnitt um ADX, ADY Pixel verschieben.</summary>
    procedure Nudge(ADX, ADY: Integer);
    /// <summary>Öffnet das Kontextmenü an APoint.</summary>
    procedure Popup(const APoint: TPoint);
    /// <summary>Takt der Leiste: Tasten an- und abmelden.</summary>
    procedure Tick;
    /// <summary>Schließt die Lupe.</summary>
    procedure Hide;
    procedure ApplyTheme; override;
    /// <summary>Ist die Lupe zu sehen?</summary>
    function Shown: Boolean;
    /// <summary>Ist die Ansicht eingefroren?</summary>
    property Frozen: Boolean read FState.Frozen;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  System.UITypes,
  System.Generics.Collections,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.Clipbrd,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Toolbar.Icons,
  Atlas.IDE.Designer.Forms.Hosting.Settings,
  Atlas.IDE.Designer.Forms.Hosting.ToolTexts,
  Atlas.IDE.Designer.Forms.Hosting.Access,
  Atlas.ToolsApi.Theme.Style,
  Atlas.Plugin.Settings.Access;

const
  cKeyPriority = 42;
  cInterval = 30;
  cMenuShow = 0;
  cMenuFreeze = 1;
  cMenuZoom = 10;
  cMenuGrid = 20;
  cMenuEdges = 21;
  cMenuCopyColor = 30;
  cMenuCopyPos = 31;

type
  /// <summary>Sammelt die Systemfarben (Bezeichner und Wert) für GetColorValues.</summary>
  TAtlasColorCollector = class
  private
    FContext: TAtlasDesignerContext;
    FColors: TArray<TAtlasNamedColor>;
  public
    constructor Create(AContext: TAtlasDesignerContext);
    procedure Add(const AName: string);
    property Colors: TArray<TAtlasNamedColor> read FColors;
  end;

{ TAtlasColorCollector }

constructor TAtlasColorCollector.Create(AContext: TAtlasDesignerContext);
begin
  inherited Create;
  FContext := AContext;
end;

procedure TAtlasColorCollector.Add(const AName: string);
var
  mColor: Integer;
  mRgb: TColor;
begin
  if not IdentToColor(AName, mColor) or (mColor >= 0) then
  begin
    Exit;
  end;
  mRgb := ColorToRGB(mColor);
  FColors := FColors + [TAtlasNamedColor.Create(AName, FContext.Tool.Magnifier.RgbOf(GetRValue(mRgb), GetGValue(mRgb),
    GetBValue(mRgb)))];
end;

{ TAtlasMagnifierKeys }

function TAtlasMagnifierKeys.WantsKey(AKey: Word; AShift: TShiftState): Boolean;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Current;
  Result := False;
  if (FOwner = nil) or not mSettings.DesignerMagnifier or not TAtlasDesignerAccess.Shown then
  begin
    Exit;
  end;
  if (mSettings.DesignerMagnifierKey <> 0) and
    (ShortCut(AKey, AShift) = TShortCut(mSettings.DesignerMagnifierKey)) then
  begin
    Exit(True);
  end;
  Result := FOwner.Shown and FOwner.Frozen and (AShift = []) and TAtlasDesignerAccess.Focused and
    ((AKey = VK_LEFT) or (AKey = VK_RIGHT) or (AKey = VK_UP) or (AKey = VK_DOWN));
end;

procedure TAtlasMagnifierKeys.HandleKey(AKey: Word; AShift: TShiftState);
var
  mOwner: TAtlasIdeMagnifier;
  mKey: Word;
begin
  mOwner := FOwner;
  mKey := AKey;
  TAtlasGuard.Run(TAtlasFeature.DesignerBar,
    procedure
    begin
      if mKey = VK_LEFT then
      begin
        mOwner.Nudge(-1, 0);
      end
      else if mKey = VK_RIGHT then
      begin
        mOwner.Nudge(1, 0);
      end
      else if mKey = VK_UP then
      begin
        mOwner.Nudge(0, -1);
      end
      else if mKey = VK_DOWN then
      begin
        mOwner.Nudge(0, 1);
      end
      else
      begin
        mOwner.KeyPressed;
      end;
    end);
end;

{ TAtlasIdeMagnifier }

constructor TAtlasIdeMagnifier.Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>);
var
  mCollector: TAtlasColorCollector;
begin
  inherited Create(AContext, AOnMessage);
  FMenu := TPopupMenu.Create(nil);
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := cInterval;
  FTimer.OnTimer := TimerTick;
  FKeys := TAtlasMagnifierKeys.Create(cKeyPriority);
  FKeys.FOwner := Self;
  mCollector := TAtlasColorCollector.Create(AContext);
  try
    GetColorValues(mCollector.Add);
    FSystemColors := mCollector.Colors;
  finally
    mCollector.Free;
  end;
end;

destructor TAtlasIdeMagnifier.Destroy;
begin
  TAtlasKeyHook.Remove(FKeys);
  FKeys.Free;
  FTimer.Free;
  FWindow.Free;
  FMenu.Free;
  inherited Destroy;
end;

procedure TAtlasIdeMagnifier.ApplyTheme;
begin
  inherited ApplyTheme;
  ThemeWindow(FWindow);
end;

procedure TAtlasIdeMagnifier.EnsureWindow;
var
  mOwner: TAtlasIdeMagnifier;
begin
  if FWindow <> nil then
  begin
    Exit;
  end;
  mOwner := Self;
  FWindow := TAtlasMagnifierWindow.CreateMagnifier(nil, Application.MainFormHandle, TAtlasIdeStyle.Colors, Context);
  FWindow.Caption := TAtlasDesignerToolStrings.Text(TAtlasDesignerToolTextId.MagTitle);
  FWindow.PopupMenu := FMenu;
  FMenu.OnPopup := MenuPopup;
  FWindow.OnCopy :=
    procedure
    begin
      mOwner.CopyText(mOwner.FColorText);
    end;
  FWindow.OnWheel :=
    procedure(ADelta: Integer)
    begin
      mOwner.SetZoom(Context.Tool.Magnifier.NextZoom(mOwner.FState.Zoom, ADelta));
    end;
  FWindow.OnClosed :=
    procedure
    begin
      mOwner.FTimer.Enabled := False;
    end;
end;

function TAtlasIdeMagnifier.Open: Boolean;
var
  mDesigner: TAtlasDesignerValues;
  mSettings: TAtlasPluginSettings;
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mOrigin: TPoint;
  mArea: TRect;
begin
  mSettings := TAtlasSettings.Current;
  mDesigner := TAtlasDesignerSettings.From(mSettings);
  Result := mSettings.DesignerMagnifier and TAtlasDesignerAccess.Current(mEditor, mRoot) and (mRoot is TWinControl);
  if not Result then
  begin
    Exit;
  end;
  EnsureWindow;
  FState.Zoom := Context.Tool.Magnifier.NormalizeZoom(mDesigner.DesignerMagnifierZoom);
  FState.Grid := mDesigner.DesignerMagnifierGrid;
  FState.Edges := mDesigner.DesignerMagnifierEdges;
  FState.Frozen := False;
  mArea := TRect.Empty;
  TAtlasDesignerAccess.ClientArea(TWinControl(mRoot), 0, mOrigin, mArea);
  FWindow.ShowNear(mArea);
  FTimer.Enabled := True;
  UpdateView(True);
end;

procedure TAtlasIdeMagnifier.UpdateView(AForce: Boolean);
var
  mCursor: TPoint;
  mMoved: Boolean;
begin
  if not Shown then
  begin
    FTimer.Enabled := False;
    Exit;
  end;
  mMoved := False;
  if not FState.Frozen and GetCursorPos(mCursor) and not FWindow.Contains(mCursor) then
  begin
    mMoved := mCursor <> FState.Center;
    FState.Center := mCursor;
  end;
  if not Context.Tool.Magnifier.RefreshDue(AForce, mMoved, GetTickCount64, FLastCapture) then
  begin
    Exit;
  end;
  FLastCapture := GetTickCount64;
  FWindow.Capture(Context.Tool.Magnifier.SourceRect(FState.Center, FWindow.ViewSize, FState.Zoom), FState.Zoom,
    FState.Grid);
  if FState.Edges then
  begin
    FWindow.SetLines(EdgeLines);
  end
  else
  begin
    FWindow.SetLines(nil);
  end;
  Describe;
end;

procedure TAtlasIdeMagnifier.TimerTick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.DesignerBar,
    procedure
    begin
      UpdateView(False);
    end);
end;

procedure TAtlasIdeMagnifier.Describe;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mControl: TControl;
  mRgb: Cardinal;
  mHeader, mFooter: string;
begin
  mControl := nil;
  FCoordinates := TAtlasDesignerToolStrings.Text(TAtlasDesignerToolTextId.MagOutside);
  mHeader := TAtlasDesignerToolStrings.Fmt(TAtlasDesignerToolTextId.MagZoom, [FState.Zoom]) + '   ' + FCoordinates;
  if TAtlasDesignerAccess.Current(mEditor, mRoot) and (mRoot is TWinControl) then
  begin
    mHeader := CoordinatesOf(TWinControl(mRoot), mControl);
  end;
  if FState.Frozen then
  begin
    mHeader := mHeader + TAtlasDesignerToolStrings.Text(TAtlasDesignerToolTextId.MagFrozen);
  end;
  FColorText := '';
  if FWindow.ColorAt(FState.Center, mRgb) then
  begin
    FColorText := Context.Tool.Magnifier.HexOf(mRgb);
  end;
  mFooter := ColorTextOf(mRgb);
  if mControl <> nil then
  begin
    mFooter := mFooter + '   ·   ' + mControl.Name;
  end;
  FWindow.SetTexts(mHeader, mFooter);
end;

function TAtlasIdeMagnifier.CoordinatesOf(ARoot: TWinControl; out AControl: TControl): string;
var
  mCurrent, mDesign: Integer;
  mOffset, mParent: TPoint;
begin
  AControl := nil;
  mCurrent := ARoot.CurrentPPI;
  mDesign := Screen.PixelsPerInch;
  if ARoot is TCustomForm then
  begin
    mDesign := TCustomForm(ARoot).PixelsPerInch;
  end;
  mOffset := ARoot.ScreenToClient(FState.Center);
  FCoordinates := Format('%d, %d', [Context.Tool.Magnifier.ToDesign(mOffset.X, mCurrent, mDesign),
    Context.Tool.Magnifier.ToDesign(mOffset.Y, mCurrent, mDesign)]);
  Result := TAtlasDesignerToolStrings.Fmt(TAtlasDesignerToolTextId.MagHeader, [FState.Zoom,
    Context.Tool.Magnifier.ToDesign(mOffset.X, mCurrent, mDesign), Context.Tool.Magnifier.ToDesign(mOffset.Y, mCurrent,
    mDesign)]);
  if not ARoot.ClientRect.Contains(mOffset) then
  begin
    Exit;
  end;
  AControl := ARoot.ControlAtPos(mOffset, True, True, True);
  if (AControl = nil) or (AControl.Parent = nil) or (AControl.Parent = ARoot) then
  begin
    Exit;
  end;
  mParent := AControl.Parent.ScreenToClient(FState.Center);
  Result := Result + TAtlasDesignerToolStrings.Fmt(TAtlasDesignerToolTextId.MagHeaderParent,
    [Context.Tool.Magnifier.ToDesign(mParent.X, mCurrent, mDesign), Context.Tool.Magnifier.ToDesign(mParent.Y, mCurrent,
    mDesign), AControl.Parent.Name]);
end;

function TAtlasIdeMagnifier.ColorTextOf(ARgb: Cardinal): string;
var
  mName, mStandard: string;
begin
  if FColorText = '' then
  begin
    Exit('');
  end;
  Result := FColorText;
  for mName in Context.Tool.Magnifier.NamesOf(ARgb, FSystemColors) do
  begin
    Result := Result + '   ' + TAtlasDesignerToolStrings.Fmt(TAtlasDesignerToolTextId.MagSystem, [mName]);
  end;
  mStandard := Context.Tool.Magnifier.StandardName(ARgb);
  if mStandard <> '' then
  begin
    Result := Result + '   ' + mStandard;
  end;
end;

function TAtlasIdeMagnifier.EdgeLines: TArray<TAtlasMagnifierLine>;
var
  mEditor: IOTAFormEditor;
  mRoot, mComponent: TComponent;
  mControl: TControl;
  mIndex: Integer;
  mSelected: TArray<TComponent>;
  mDone: THashSet<TObject>;
begin
  Result := nil;
  if not TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Exit;
  end;
  mSelected := TAtlasDesignerAccess.Selection(mEditor, mRoot);
  mDone := THashSet<TObject>.Create;
  try
    for mComponent in mSelected do
    begin
      if (mComponent is TControl) and (TControl(mComponent).Parent <> nil) then
      begin
        mDone.Add(mComponent);
        AddEdges(Result, TControl(mComponent), True);
      end;
    end;
    // Nachbarn: übrige Kinder der Elternelemente der Auswahl.
    for mComponent in mSelected do
    begin
      if not (mComponent is TControl) or (TControl(mComponent).Parent = nil) then
      begin
        Continue;
      end;
      for mIndex := 0 to TControl(mComponent).Parent.ControlCount - 1 do
      begin
        mControl := TControl(mComponent).Parent.Controls[mIndex];
        if mDone.Add(mControl) then
        begin
          AddEdges(Result, mControl, False);
        end;
      end;
    end;
  finally
    mDone.Free;
  end;
end;

procedure TAtlasIdeMagnifier.AddEdges(var ALines: TArray<TAtlasMagnifierLine>; AControl: TControl;
  ASelected: Boolean);
var
  mSource: TRect;
  mTopLeft: TPoint;
  mRect: TRect;
begin
  if AControl.Parent = nil then
  begin
    Exit;
  end;
  mSource := FWindow.Source;
  mTopLeft := AControl.Parent.ClientToScreen(AControl.BoundsRect.TopLeft);
  mRect := Rect(mTopLeft.X, mTopLeft.Y, mTopLeft.X + AControl.Width, mTopLeft.Y + AControl.Height);
  // Nur Kanten, die den Ausschnitt schneiden.
  if not Context.Tool.Magnifier.Crosses(mRect, mSource) then
  begin
    Exit;
  end;
  ALines := ALines + [TAtlasMagnifierLine.Create(True, Context.Tool.Magnifier.ToView(mRect.Left, mSource.Left,
    FState.Zoom),
    ASelected),
    TAtlasMagnifierLine.Create(True, Context.Tool.Magnifier.ToView(mRect.Right, mSource.Left, FState.Zoom),
    ASelected),
    TAtlasMagnifierLine.Create(False, Context.Tool.Magnifier.ToView(mRect.Top, mSource.Top, FState.Zoom), ASelected),
    TAtlasMagnifierLine.Create(False, Context.Tool.Magnifier.ToView(mRect.Bottom, mSource.Top, FState.Zoom),
    ASelected)];
end;

procedure TAtlasIdeMagnifier.BuildMenu;
var
  mZoom: Integer;
begin
  FMenu.Items.Clear;
  AddEntry(TAtlasDesignerToolStrings.Text(TAtlasDesignerToolTextId.MagShow), cMenuShow, Shown);
  AddEntry(TAtlasDesignerToolStrings.Text(TAtlasDesignerToolTextId.MagFreeze), cMenuFreeze, FState.Frozen);
  FMenu.Items.Add(NewLine);
  for mZoom in Context.Tool.Magnifier.Zooms do
  begin
    AddEntry(TAtlasDesignerToolStrings.Fmt(TAtlasDesignerToolTextId.MagZoom, [mZoom]), cMenuZoom + mZoom,
      mZoom = FState.Zoom);
  end;
  AddEntry(TAtlasDesignerToolStrings.Text(TAtlasDesignerToolTextId.MagGrid), cMenuGrid, FState.Grid);
  AddEntry(TAtlasDesignerToolStrings.Text(TAtlasDesignerToolTextId.MagEdges), cMenuEdges, FState.Edges);
  FMenu.Items.Add(NewLine);
  AddEntry(TAtlasDesignerToolStrings.Text(TAtlasDesignerToolTextId.MagCopyColor), cMenuCopyColor, False);
  AddEntry(TAtlasDesignerToolStrings.Text(TAtlasDesignerToolTextId.MagCopyPos), cMenuCopyPos, False);
end;

procedure TAtlasIdeMagnifier.AddEntry(const ACaption: string; ATag: Integer; AChecked: Boolean);
begin
  AddMenuItem(FMenu, ACaption, ATag, AChecked, MenuClick);
end;

procedure TAtlasIdeMagnifier.MenuPopup(Sender: TObject);
begin
  BuildMenu;
end;

procedure TAtlasIdeMagnifier.MenuClick(Sender: TObject);
var
  mTag: NativeInt;
  mOwner: TAtlasIdeMagnifier;
begin
  mTag := TMenuItem(Sender).Tag;
  mOwner := Self;
  TAtlasGuard.Run(TAtlasFeature.DesignerBar,
    procedure
    begin
      case mTag of
        cMenuShow:
          mOwner.Toggle;
        cMenuFreeze:
          mOwner.KeyPressed;
        cMenuGrid:
          begin
            mOwner.FState.Grid := not mOwner.FState.Grid;
            mOwner.UpdateView(True);
          end;
        cMenuEdges:
          begin
            mOwner.FState.Edges := not mOwner.FState.Edges;
            mOwner.UpdateView(True);
          end;
        cMenuCopyColor:
          mOwner.CopyText(mOwner.FColorText);
        cMenuCopyPos:
          mOwner.CopyText(mOwner.FCoordinates);
      else
        mOwner.SetZoom(Integer(mTag) - cMenuZoom);
      end;
    end);
end;

procedure TAtlasIdeMagnifier.CopyText(const AText: string);
begin
  if AText = '' then
  begin
    Exit;
  end;
  Clipboard.AsText := AText;
  Say(TAtlasDesignerToolStrings.Fmt(TAtlasDesignerToolTextId.MagCopied, [AText]));
end;

procedure TAtlasIdeMagnifier.SetZoom(AZoom: Integer);
begin
  FState.Zoom := Context.Tool.Magnifier.NormalizeZoom(AZoom);
  UpdateView(True);
end;

class function TAtlasIdeMagnifier.Available(const ASettings: TAtlasPluginSettings): Boolean;
begin
  Result := ASettings.DesignerMagnifier;
end;

function TAtlasIdeMagnifier.Button: TAtlasDesignerButton;
begin
  Result := TAtlasDesignerButton.Create(cId, TAtlasToolbarIcon.Magnifier,
    TAtlasDesignerToolStrings.Text(TAtlasDesignerToolTextId.MagHint));
  Result.Pressed := Shown;
  Result.Menu := True;
end;

procedure TAtlasIdeMagnifier.Toggle;
begin
  if Shown then
  begin
    Hide;
  end
  else
  begin
    Open;
  end;
end;

procedure TAtlasIdeMagnifier.KeyPressed;
begin
  if not Shown then
  begin
    Open;
    Exit;
  end;
  FState.Frozen := not FState.Frozen;
  UpdateView(True);
end;

procedure TAtlasIdeMagnifier.Nudge(ADX, ADY: Integer);
begin
  if Shown and FState.Frozen then
  begin
    FState.Center := Point(FState.Center.X + ADX, FState.Center.Y + ADY);
    UpdateView(True);
  end;
end;

procedure TAtlasIdeMagnifier.Popup(const APoint: TPoint);
begin
  // OnPopup baut das Menü.
  FMenu.Popup(APoint.X, APoint.Y);
end;

procedure TAtlasIdeMagnifier.Tick;
begin
  if TAtlasSettings.Current.DesignerMagnifier and TAtlasDesignerAccess.Shown then
  begin
    TAtlasKeyHook.Add(FKeys);
  end
  else
  begin
    TAtlasKeyHook.Remove(FKeys);
    Hide;
  end;
end;

procedure TAtlasIdeMagnifier.Hide;
begin
  FTimer.Enabled := False;
  FState.Frozen := False;
  if FWindow <> nil then
  begin
    FWindow.HideWindow;
  end;
end;

function TAtlasIdeMagnifier.Shown: Boolean;
begin
  Result := (FWindow <> nil) and FWindow.Shown;
end;

end.
