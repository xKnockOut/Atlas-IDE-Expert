/// <summary>Knopf „Tab-Reihenfolge“ der Designer-Leiste (#1442, #603) in der IDE.</summary>
/// <remarks>
/// - Klick auf das Symbol blendet die Marken ein und aus
///   (TAtlasTabOrderOverlay); mit designer.tabOrderOverlay gehen sie für jedes
///   Formular beim ersten Zeigen von selbst an. Auffällige Marken (Rücksprung
///   gegen die Lesereihenfolge, Lücke, Doppelte; TAtlasTabOrder.Issues) in
///   Fehlerfarbe mit Hinweis, Steuerelemente ohne TabStop grau mit „–“,
///   verschachtelte als Pfad „2.1“ mit designer.tabOrderPaths, in Farben je
///   Container mit Rahmen mit designer.tabOrderColors (nicht im Modus
///   „Reihenfolge klicken“). Der Hinweis an einer verschachtelten Marke nennt
///   den Weg mit Namen. Nur sichtbare Steuerelemente bekommen eine Marke,
///   nicht die auf verborgenen Registerseiten. Leserichtung rechts nach
///   links, wenn das Formular BiDiMode bdRightToLeft hat.
/// - Menü am Pfeil: Zeigen, „Reihenfolge klicken“, „Nach Lesereihenfolge
///   sortieren“ und „Tab-Reihenfolge rückgängig“; die ändernden Befehle nur mit
///   editor.designerBar.tabOrderClick.
/// - Modus „Reihenfolge klicken“: Klicks auf die Marken vergeben je
///   Elternelement 0, 1, 2 …, nicht geklickte rücken dahinter (Setter der
///   VCL). Enter oder ein Klick auf das Symbol übernimmt, Esc stellt den
///   alten Stand her. Andere Datei oder Designer weg: übernehmen.
/// - Rückgängig: Stand vor dem letzten Sortieren bzw. Klicken; solange die
///   Marken zu sehen sind und der Designer den Fokus hat, auch mit Strg+Z.
/// Tasten über TAtlasKeyHook, angemeldet nur, solange sie etwas tun. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.TabOrder;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Menus,
  Atlas.IDE.Designer.Forms.Contract.TabOrder,
  Atlas.IDE.Designer.Forms.Hosting.Context,
  Atlas.IDE.Designer.Forms.Hosting.BarView,
  Atlas.IDE.Designer.Forms.Hosting.Settings,
  Atlas.IDE.Designer.Forms.Hosting.TabOverlay,
  Atlas.ToolsApi.Keys.Hook,
  Atlas.IDE.Designer.Forms.Hosting.Tool;

type
  TAtlasIdeDesignerTabOrder = class;

  /// <summary>Esc und Enter im Modus „Reihenfolge klicken“, Strg+Z für „Tab-Reihenfolge rückgängig“.</summary>
  TAtlasDesignerTabKeys = class(TAtlasKeyClient)
  private
    FOwner: TAtlasIdeDesignerTabOrder;
  protected
    function WantsKey(AKey: Word; AShift: TShiftState): Boolean; override;
    procedure HandleKey(AKey: Word; AShift: TShiftState); override;
  end;

  TAtlasIdeDesignerTabOrder = class(TAtlasIdeDesignerTool)
  public const
    cId = 'tabOrder';
  private
    FOverlay: TAtlasTabOrderOverlay;
    FMenu: TPopupMenu;
    FKeys: TAtlasDesignerTabKeys;
    FShown: Boolean;
    /// <summary>Datei des Formulars, für das die Marken zuletzt galten.</summary>
    FFile: string;
    /// <summary>Formulare, für die designer.tabOrderOverlay schon gegriffen hat.</summary>
    FAutoShown: TStringList;
    FClicks: IAtlasTabClicks;
    FUndo: TArray<TAtlasTabAssignment>;
    FUndoFile: string;
    /// <summary>Pfade für diese Sitzung umgeschaltet (Menü); Vorgabe aus designer.tabOrderPaths.</summary>
    FPathsToggled: Boolean;
    /// <summary>Farben für diese Sitzung umgeschaltet (Menü); Vorgabe aus designer.tabOrderColors.</summary>
    FColorsToggled: Boolean;
    /// <summary>Sollen die Marken Pfade zeigen (Einstellung, für die Sitzung umgeschaltet)?</summary>
    function PathsWanted: Boolean;
    /// <summary>Sollen die Marken Farbgruppen zeigen (Einstellung, für die Sitzung umgeschaltet)?</summary>
    function ColorsWanted: Boolean;
    /// <summary>Legt das Overlay beim ersten Bedarf an und verbindet die Klicks auf die Marken.</summary>
    procedure EnsureOverlay;
    /// <summary>Klick im Menü: führt den Befehl geschützt aus.</summary>
    procedure ItemClick(Sender: TObject);
    /// <summary>Eintrag ACaption mit ATag am Ende des Menüs; AEnabled und AChecked setzen Zustand und Haken.</summary>
    function AddItem(const ACaption: string; ATag: Integer; AEnabled, AChecked: Boolean): TMenuItem;
    /// <summary>Setzt unter ARoot die TabOrder aus AList, nur wo sie abweicht.</summary>
    procedure Apply(ARoot: TComponent; const AList: TArray<TAtlasTabAssignment>);
    /// <summary>Klick auf die Marke AName im Modus „Reihenfolge klicken“: vergibt die nächste Nummer.</summary>
    procedure BadgeClicked(const AName: string);
    /// <summary>Anderes Formular AFileName: beendet einen laufenden Modus und blendet nach designer.tabOrderOverlay
    /// ein.</summary>
    procedure FormChanged(const AFileName: string);
  public
    /// <summary>AOnMessage: Zeile in der Meldungsansicht.</summary>
    constructor Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>);
    destructor Destroy; override;
    /// <summary>Knopf der Leiste: Symbol blendet ein und aus, Pfeil öffnet das Menü.</summary>
    function Button(const ASettings: TAtlasDesignerValues): TAtlasDesignerButton;
    /// <summary>Klick auf das Symbol: im Modus übernehmen, sonst ein- und ausblenden.</summary>
    procedure Toggle;
    /// <summary>Menü an APoint (Bildschirm).</summary>
    procedure Popup(const APoint: TPoint);
    /// <summary>Takt der Leiste: Marken nachführen, Hinweis unter der Maus.</summary>
    procedure Update;
    /// <summary>Marken ausblenden (Leiste aus, Sicherung ausgelöst); ein laufender Modus wird übernommen.</summary>
    procedure Hide;
    /// <summary>Modus „Reihenfolge klicken“ beginnen.</summary>
    procedure StartClicks;
    /// <summary>Modus beenden; AKeep = False stellt den alten Stand her.</summary>
    procedure FinishClicks(AKeep: Boolean);
    /// <summary>Nach Lesereihenfolge sortieren.</summary>
    procedure SortByReading;
    /// <summary>Lässt sich die letzte Änderung der Tab-Reihenfolge im aktuellen Formular zurücknehmen?</summary>
    function CanUndo: Boolean;
    /// <summary>Stellt die Tab-Reihenfolge vor der letzten Änderung wieder her.</summary>
    procedure Undo;
    /// <summary>Tasten an- oder abmelden (Designer gezeigt).</summary>
    procedure UpdateKeys(AWanted: Boolean);
    procedure ApplyTheme; override;
    /// <summary>Sind die Marken eingeblendet?</summary>
    property Shown: Boolean read FShown;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.DwmApi,
  Vcl.Controls,
  Vcl.Forms,
  ToolsAPI,
  DesignIntf,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Toolbar.Icons,
  Atlas.IDE.Designer.Forms.Hosting.Texts,
  Atlas.IDE.Designer.Forms.Hosting.Access,
  Atlas.ToolsApi.Theme.Style;

const
  cKeyPriority = 60;
  cShow = 1;
  cClicks = 2;
  cSort = 3;
  cUndo = 4;
  cPaths = 5;
  cColors = 6;

/// <summary>Formular des Designers für die Marken: aktiv, mit sichtbarem Fenster.</summary>
function OverlayForm(out AEditor: IOTAFormEditor; out AForm: TWinControl): Boolean;
var
  mRoot: TComponent;
begin
  AForm := nil;
  Result := Application.Active and TAtlasDesignerAccess.Current(AEditor, mRoot) and (mRoot is TWinControl);
  if Result then
  begin
    AForm := TWinControl(mRoot);
    Result := AForm.HandleAllocated and IsWindowVisible(AForm.Handle);
  end;
end;

/// <summary>Ist AWindow ein sichtbares Fenster, das wirklich auf dem Bildschirm steht (nicht minimiert, nicht von
/// DWM verborgen wie Fenster anderer virtueller Desktops)?</summary>
function ShownOnScreen(AWindow: HWND): Boolean;
var
  mCloaked: DWORD;
begin
  Result := IsWindowVisible(AWindow) and not IsIconic(AWindow);
  if Result and (DwmGetWindowAttribute(AWindow, DWMWA_CLOAKED, @mCloaked, SizeOf(mCloaked)) = S_OK) then
  begin
    Result := mCloaked = 0;
  end;
end;

/// <summary>Bereich für das Overlay über AVisible (Bildschirm) ohne alle Fenster, die in der Z-Reihenfolge über
/// ARoot (oberstes Fenster des Designers) liegen: schwebende Atlas-Fenster, Dialoge, andere Programme. Das Overlay
/// gehört dem Hauptfenster und läge sonst über ihnen. ASkip: das Overlay selbst. Koordinaten relativ zu AVisible.
/// </summary>
function UncoveredRegion(const AVisible: TRect; ARoot, ASkip: HWND): HRGN;
var
  mWindow: HWND;
  mRect: TRect;
  mHole: HRGN;
begin
  Result := CreateRectRgn(0, 0, AVisible.Width, AVisible.Height);
  mWindow := GetTopWindow(0);
  while (mWindow <> 0) and (mWindow <> ARoot) do
  begin
    if (mWindow <> ASkip) and ShownOnScreen(mWindow) and GetWindowRect(mWindow, mRect) and
      mRect.IntersectsWith(AVisible) then
    begin
      mRect.Offset(-AVisible.Left, -AVisible.Top);
      mHole := CreateRectRgnIndirect(mRect);
      CombineRgn(Result, Result, mHole, RGN_DIFF);
      DeleteObject(mHole);
    end;
    mWindow := GetWindow(mWindow, GW_HWNDNEXT);
  end;
end;

/// <summary>Enthält AControl ein Steuerelement, in das Tab führen kann?</summary>
function HasWindowedChild(AControl: TWinControl): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  for mIndex := 0 to AControl.ControlCount - 1 do
  begin
    Result := Result or (AControl.Controls[mIndex] is TWinControl);
  end;
end;

/// <summary>Steuerelemente mit TabOrder (TWinControl mit Namen und Elternelement) des Formulars.</summary>
function TabStopsOf(ARoot: TComponent): TArray<TAtlasTabStop>;
var
  mIndex: Integer;
  mComponent: TComponent;
  mControl: TWinControl;
  mStop: TAtlasTabStop;
begin
  Result := nil;
  if not (ARoot is TWinControl) then
  begin
    Exit;
  end;
  for mIndex := 0 to ARoot.ComponentCount - 1 do
  begin
    mComponent := ARoot.Components[mIndex];
    if not (mComponent is TWinControl) or (mComponent.Name = '') or (TWinControl(mComponent).Parent = nil) then
    begin
      Continue;
    end;
    mControl := TWinControl(mComponent);
    mStop := TAtlasTabStop.Create(mControl.Name, TAtlasDesignerAccess.ParentNameOf(mControl, ARoot),
      mControl.TabOrder, TAtlasDesignerAccess.BoundsInRoot(mControl, TWinControl(ARoot)));
    mStop.Focusable := mControl.TabStop;
    mStop.Container := (csAcceptsControls in mControl.ControlStyle) and HasWindowedChild(mControl);
    // Showing: auch Elternelemente sichtbar; falsch auf verborgenen Registerseiten.
    mStop.Shown := mControl.Showing;
    Result := Result + [mStop];
  end;
end;

function RightToLeft(AForm: TWinControl): Boolean;
begin
  Result := AForm.BiDiMode = bdRightToLeft;
end;

/// <summary>Client des Formulars auf dem Bildschirm (AScreen) und der sichtbare Teil davon (AVisible): Der
/// Designer kann es abschneiden oder scrollen. False, wenn nichts sichtbar ist.</summary>
function VisibleArea(AForm: TWinControl; out AScreen, AVisible: TRect): Boolean;
var
  mOrigin: TPoint;
  mHost: HWND;
  mClient: TRect;
begin
  mOrigin := AForm.ClientToScreen(Point(0, 0));
  AScreen := Rect(mOrigin.X, mOrigin.Y, mOrigin.X + AForm.ClientWidth, mOrigin.Y + AForm.ClientHeight);
  AVisible := AScreen;
  // An jedem Elternfenster bis zum obersten abschneiden: Die Fläche des Designers ist breiter als der sichtbare
  // Editorbereich, das Overlay reichte sonst unter angedockte Fenster (Atlas-Struktur).
  mHost := GetParent(AForm.Handle);
  while (mHost <> 0) and not AVisible.IsEmpty do
  begin
    if GetClientRect(mHost, mClient) then
    begin
      MapWindowPoints(mHost, 0, mClient, 2);
      AVisible.Intersect(mClient);
    end;
    if (GetWindowLongPtr(mHost, GWL_STYLE) and WS_CHILD) = 0 then
    begin
      Break;
    end;
    mHost := GetParent(mHost);
  end;
  Result := not AVisible.IsEmpty;
end;

function IssueText(AIssue: TAtlasTabIssue): string;
begin
  case AIssue of
    TAtlasTabIssue.Jump:
      Result := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerTabJump);
    TAtlasTabIssue.Gap:
      Result := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerTabGap);
    TAtlasTabIssue.Duplicate:
      Result := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerTabDuplicate);
  else
    Result := '';
  end;
end;

/// <summary>Verschiebung vom Client des Formulars (AScreen) in den Client des Fensters (AVisible).</summary>
function OffsetOf(const AScreen, AVisible: TRect): TPoint;
begin
  Result := Point(AScreen.Left - AVisible.Left, AScreen.Top - AVisible.Top);
end;

const
  cBadgeStyles: array[TAtlasTabMarkStyle] of TAtlasTabBadgeStyle = (TAtlasTabBadgeStyle.Normal,
    TAtlasTabBadgeStyle.Warn, TAtlasTabBadgeStyle.Muted, TAtlasTabBadgeStyle.Picked);

/// <summary>Marken als Badges: Hinweis mit dem Weg bei verschachtelten, mit Grund bei grauen und auffälligen.
/// </summary>
function BadgesOf(const AMarks: TArray<TAtlasTabMark>): TArray<TAtlasTabBadge>;
var
  mMark: TAtlasTabMark;
  mBadge: TAtlasTabBadge;
begin
  Result := nil;
  for mMark in AMarks do
  begin
    mBadge := TAtlasTabBadge.Create(mMark.Name, mMark.Text, cBadgeStyles[mMark.Style], mMark.Anchor);
    if mMark.Group >= 0 then
    begin
      mBadge.Group := mMark.Group;
    end;
    if mMark.Nested then
    begin
      mBadge.Hint := mMark.Path;
    end;
    if mMark.Style = TAtlasTabMarkStyle.Muted then
    begin
      mBadge.Hint := mMark.Path + ': ' + TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerTabNoStop);
    end
    else if mMark.Style = TAtlasTabMarkStyle.Warn then
    begin
      mBadge.Hint := mMark.Path + ': ' + IssueText(mMark.Issue);
    end;
    Result := Result + [mBadge];
  end;
end;

/// <summary>Gestrichelte Rahmen der sichtbaren Container mit Farbgruppe.</summary>
function FramesOf(AContext: TAtlasDesignerContext; const AStops: TArray<TAtlasTabStop>; const AGroups: TArray<Integer>;
  const AOffset: TPoint): TArray<TAtlasTabFrame>;
var
  mIndex: Integer;
  mBounds: TRect;
begin
  Result := nil;
  for mIndex in AContext.Tool.TabMarks.Frames(AStops, AGroups) do
  begin
    mBounds := AStops[mIndex].Bounds;
    mBounds.Offset(AOffset);
    Result := Result + [TAtlasTabFrame.Create(mBounds, AGroups[mIndex])];
  end;
end;

{ TAtlasDesignerTabKeys }

function TAtlasDesignerTabKeys.WantsKey(AKey: Word; AShift: TShiftState): Boolean;
begin
  if not TAtlasDesignerAccess.Focused then
  begin
    Exit(False);
  end;
  if FOwner.FClicks.Active then
  begin
    Result := (AShift = []) and ((AKey = VK_ESCAPE) or (AKey = VK_RETURN));
  end
  else
  begin
    Result := FOwner.FShown and (AShift = [ssCtrl]) and (AKey = Ord('Z')) and FOwner.CanUndo;
  end;
end;

procedure TAtlasDesignerTabKeys.HandleKey(AKey: Word; AShift: TShiftState);
var
  mOwner: TAtlasIdeDesignerTabOrder;
  mKey: Word;
begin
  mOwner := FOwner;
  mKey := AKey;
  TAtlasGuard.Run(TAtlasFeature.DesignerBar,
    procedure
    begin
      if mKey = VK_ESCAPE then
      begin
        mOwner.FinishClicks(False);
      end
      else if mKey = VK_RETURN then
      begin
        mOwner.FinishClicks(True);
      end
      else
      begin
        mOwner.Undo;
      end;
    end);
end;

{ TAtlasIdeDesignerTabOrder }

constructor TAtlasIdeDesignerTabOrder.Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>);
begin
  inherited Create(AContext, AOnMessage);
  FShown := AContext.State.StoredButtons.Pressed(cId, False);
  FMenu := TPopupMenu.Create(nil);
  FClicks := AContext.Tool.TabClickStates.New;
  FAutoShown := TStringList.Create;
  FAutoShown.CaseSensitive := False;
  FKeys := TAtlasDesignerTabKeys.Create(cKeyPriority);
  FKeys.FOwner := Self;
end;

destructor TAtlasIdeDesignerTabOrder.Destroy;
begin
  TAtlasKeyHook.Remove(FKeys);
  FKeys.Free;
  FOverlay.Free;
  FAutoShown.Free;
  FClicks := nil;
  FMenu.Free;
  inherited Destroy;
end;

procedure TAtlasIdeDesignerTabOrder.ApplyTheme;
begin
  inherited ApplyTheme;
  ThemeWindow(FOverlay);
end;

function TAtlasIdeDesignerTabOrder.PathsWanted: Boolean;
begin
  Result := TAtlasDesignerSettings.Current.DesignerTabOrderPaths <> FPathsToggled;
end;

function TAtlasIdeDesignerTabOrder.ColorsWanted: Boolean;
begin
  Result := TAtlasDesignerSettings.Current.DesignerTabOrderColors <> FColorsToggled;
end;

procedure TAtlasIdeDesignerTabOrder.EnsureOverlay;
begin
  if FOverlay <> nil then
  begin
    Exit;
  end;
  FOverlay := TAtlasTabOrderOverlay.CreateOverlay(nil, Application.MainFormHandle, TAtlasIdeStyle.Colors);
  FOverlay.OnBadgeClick :=
    procedure(AName: string)
    var
      mName: string;
    begin
      mName := AName;
      TAtlasGuard.Run(TAtlasFeature.DesignerBar,
        procedure
        begin
          BadgeClicked(mName);
        end);
    end;
end;

procedure TAtlasIdeDesignerTabOrder.ItemClick(Sender: TObject);
var
  mTag: Integer;
  mOwner: TAtlasIdeDesignerTabOrder;
begin
  mTag := TMenuItem(Sender).Tag;
  mOwner := Self;
  TAtlasGuard.Run(TAtlasFeature.DesignerBar,
    procedure
    begin
      case mTag of
        cShow:
          mOwner.Toggle;
        cPaths:
          begin
            // Wahl für die Sitzung; dauerhaft über designer.tabOrderPaths.
            mOwner.FPathsToggled := not mOwner.FPathsToggled;
            mOwner.Update;
          end;
        cColors:
          begin
            // Wahl für die Sitzung; dauerhaft über designer.tabOrderColors.
            mOwner.FColorsToggled := not mOwner.FColorsToggled;
            mOwner.Update;
          end;
        cClicks:
          if mOwner.FClicks.Active then
          begin
            mOwner.FinishClicks(True);
          end
          else
          begin
            mOwner.StartClicks;
          end;
        cSort:
          mOwner.SortByReading;
        cUndo:
          mOwner.Undo;
      end;
    end);
end;

function TAtlasIdeDesignerTabOrder.AddItem(const ACaption: string; ATag: Integer;
  AEnabled, AChecked: Boolean): TMenuItem;
begin
  Result := TMenuItem.Create(FMenu);
  Result.Caption := ACaption;
  Result.Tag := ATag;
  Result.Enabled := AEnabled;
  Result.Checked := AChecked;
  if ATag > 0 then
  begin
    Result.OnClick := ItemClick;
  end;
  FMenu.Items.Add(Result);
end;

procedure TAtlasIdeDesignerTabOrder.Apply(ARoot: TComponent; const AList: TArray<TAtlasTabAssignment>);
var
  mAssignment: TAtlasTabAssignment;
  mComponent: TComponent;
begin
  for mAssignment in AList do
  begin
    mComponent := ARoot.FindComponent(mAssignment.Name);
    if (mComponent is TWinControl) and (TWinControl(mComponent).TabOrder <> mAssignment.Order) then
    begin
      TWinControl(mComponent).TabOrder := mAssignment.Order;
    end;
  end;
end;

procedure TAtlasIdeDesignerTabOrder.BadgeClicked(const AName: string);
var
  mEditor: IOTAFormEditor;
  mRoot, mComponent: TComponent;
  mDesigner: IDesigner;
  mOrder: Integer;
begin
  if not FClicks.Active or not TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Exit;
  end;
  mComponent := mRoot.FindComponent(AName);
  mDesigner := TAtlasDesignerAccess.DesignerOf(mEditor);
  if not (mComponent is TWinControl) or (mDesigner = nil) then
  begin
    Exit;
  end;
  mOrder := FClicks.Next(AName, TAtlasDesignerAccess.ParentNameOf(TWinControl(mComponent), mRoot));
  if mOrder < 0 then
  begin
    Exit;
  end;
  // Der Setter der VCL schiebt die übrigen Geschwister weiter: Der Zähler je Elternelement genügt.
  TWinControl(mComponent).TabOrder := mOrder;
  mDesigner.Modified;
  Say(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerBarTabOrderSet,
    [AName, TWinControl(mComponent).TabOrder]));
  Update;
end;

procedure TAtlasIdeDesignerTabOrder.FormChanged(const AFileName: string);
begin
  // Anderes Formular: ein laufender Modus gilt als übernommen.
  if FClicks.Active then
  begin
    FClicks.Reset;
  end;
  FFile := AFileName;
  if TAtlasDesignerSettings.Current.DesignerTabOrderOverlay and (FAutoShown.IndexOf(AFileName) < 0) then
  begin
    FAutoShown.Add(AFileName);
    FShown := True;
  end;
end;

function TAtlasIdeDesignerTabOrder.Button(const ASettings: TAtlasDesignerValues): TAtlasDesignerButton;
var
  mHint: string;
begin
  if FClicks.Active then
  begin
    mHint := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerTabModeHint);
  end
  else if ASettings.DesignerTabOrderClick then
  begin
    mHint := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerBarTabOrderClickHint);
  end
  else
  begin
    mHint := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerBarTabOrderHint);
  end;
  Result := TAtlasDesignerButton.Create(cId, TAtlasToolbarIcon.TabOrder, mHint);
  Result.Pressed := FShown;
  Result.Menu := True;
end;

procedure TAtlasIdeDesignerTabOrder.Toggle;
begin
  if FClicks.Active then
  begin
    FinishClicks(True);
    Exit;
  end;
  FShown := not FShown;
  Context.State.StoredButtons.Remember(cId, FShown);
  Update;
end;

procedure TAtlasIdeDesignerTabOrder.Popup(const APoint: TPoint);
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mForm, mChange: Boolean;
begin
  mForm := TAtlasDesignerAccess.Current(mEditor, mRoot) and (mRoot is TWinControl);
  mChange := mForm and TAtlasDesignerSettings.Current.DesignerTabOrderClick;
  FMenu.Items.Clear;
  AddItem(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerBarTabOrderHint), cShow, mForm, FShown);
  AddItem(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerTabPaths), cPaths, mForm, PathsWanted);
  AddItem(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerTabColors), cColors, mForm, ColorsWanted);
  AddItem('-', 0, True, False);
  AddItem(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerTabClickMode), cClicks, mChange, FClicks.Active);
  AddItem(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerTabSort), cSort, mChange and not FClicks.Active,
    False);
  AddItem(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerTabUndo), cUndo,
    mChange and not FClicks.Active and CanUndo, False);
  FMenu.Popup(APoint.X, APoint.Y);
end;

procedure TAtlasIdeDesignerTabOrder.Update;
var
  mEditor: IOTAFormEditor;
  mForm: TWinControl;
  mScreen, mVisible: TRect;
  mClicks: IAtlasTabClicks;
  mStops: TArray<TAtlasTabStop>;
  mGroups: TArray<Integer>;
begin
  if not OverlayForm(mEditor, mForm) then
  begin
    if FOverlay <> nil then
    begin
      FOverlay.HideOverlay;
    end;
    Exit;
  end;
  if not TPathKeys.Same(mEditor.FileName, FFile) then
  begin
    FormChanged(mEditor.FileName);
  end;
  if not (FShown or FClicks.Active) or not VisibleArea(mForm, mScreen, mVisible) then
  begin
    if FOverlay <> nil then
    begin
      FOverlay.HideOverlay;
    end;
    Exit;
  end;
  EnsureOverlay;
  mClicks := FClicks;
  FOverlay.Clickable := FClicks.Active;
  mStops := TabStopsOf(mForm);
  mGroups := nil;
  // Beim Klicken ruhen die Farben: Grün heißt dort „schon geklickt“.
  if ColorsWanted and not FClicks.Active then
  begin
    mGroups := Context.Tool.TabOrder.Groups(mStops, TAtlasTabOrderOverlay.GroupCount);
  end;
  FOverlay.SetFrames(FramesOf(Context, mStops, mGroups, OffsetOf(mScreen, mVisible)));
  FOverlay.SetBadges(BadgesOf(Context.Tool.TabMarks.Marks(mStops, RightToLeft(mForm), PathsWanted, mGroups,
    OffsetOf(mScreen, mVisible),
    function(AName: string): Boolean
    begin
      Result := mClicks.Active and mClicks.Clicked(AName);
    end)));
  if not FOverlay.Shown or (FOverlay.BoundsRect <> mVisible) then
  begin
    FOverlay.ShowAt(mVisible);
  end;
  // Bei jedem Takt neu: Fenster über dem Designer (schwebend, Dialoge) aus dem Overlay aussparen.
  FOverlay.SetRegion(UncoveredRegion(mVisible, GetAncestor(mForm.Handle, GA_ROOT), FOverlay.Handle));
  FOverlay.UpdateHint(Mouse.CursorPos);
end;

procedure TAtlasIdeDesignerTabOrder.Hide;
begin
  if FClicks.Active then
  begin
    FClicks.Reset;
  end;
  if FOverlay <> nil then
  begin
    FOverlay.HideOverlay;
  end;
end;

procedure TAtlasIdeDesignerTabOrder.StartClicks;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mStops: TArray<TAtlasTabStop>;
begin
  if not TAtlasDesignerSettings.Current.DesignerTabOrderClick or not TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Exit;
  end;
  mStops := TabStopsOf(mRoot);
  FClicks.Start(mStops);
  FFile := mEditor.FileName;
  Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerTabClickStarted));
  Update;
end;

procedure TAtlasIdeDesignerTabOrder.FinishClicks(AKeep: Boolean);
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mDesigner: IDesigner;
  mRestore: TArray<TAtlasTabAssignment>;
  mCount: Integer;
begin
  if not FClicks.Active then
  begin
    Exit;
  end;
  mRestore := FClicks.Restore;
  mCount := FClicks.Count;
  FClicks.Reset;
  if not TAtlasDesignerAccess.Current(mEditor, mRoot) or not TPathKeys.Same(mEditor.FileName, FFile) then
  begin
    Update;
    Exit;
  end;
  mDesigner := TAtlasDesignerAccess.DesignerOf(mEditor);
  if AKeep then
  begin
    if mCount > 0 then
    begin
      FUndo := mRestore;
      FUndoFile := FFile;
    end;
    Say(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerTabClickDone, [mCount]));
  end
  else
  begin
    Apply(mRoot, mRestore);
    if (mDesigner <> nil) and (mCount > 0) then
    begin
      mDesigner.Modified;
    end;
    Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerTabClickCanceled));
  end;
  Update;
end;

procedure TAtlasIdeDesignerTabOrder.SortByReading;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mDesigner: IDesigner;
  mPlan: TAtlasTabSortPlan;
begin
  if not TAtlasDesignerSettings.Current.DesignerTabOrderClick or not TAtlasDesignerAccess.Current(mEditor, mRoot) or
    not (mRoot is TWinControl) then
  begin
    Exit;
  end;
  mDesigner := TAtlasDesignerAccess.DesignerOf(mEditor);
  mPlan := Context.Tool.TabMarks.SortPlan(TabStopsOf(mRoot), RightToLeft(TWinControl(mRoot)));
  if (Length(mPlan.Apply) = 0) or (mDesigner = nil) then
  begin
    Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerTabSortedNone));
    Exit;
  end;
  FUndo := mPlan.Undo;
  FUndoFile := mEditor.FileName;
  Apply(mRoot, mPlan.Apply);
  mDesigner.Modified;
  Say(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerTabSorted, [mPlan.Changed]));
  Update;
end;

function TAtlasIdeDesignerTabOrder.CanUndo: Boolean;
begin
  Result := (Length(FUndo) > 0) and TAtlasDesignerAccess.IsCurrentForm(FUndoFile);
end;

procedure TAtlasIdeDesignerTabOrder.Undo;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mDesigner: IDesigner;
begin
  if not CanUndo or not TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Exit;
  end;
  Apply(mRoot, FUndo);
  FUndo := nil;
  FUndoFile := '';
  mDesigner := TAtlasDesignerAccess.DesignerOf(mEditor);
  if mDesigner <> nil then
  begin
    mDesigner.Modified;
  end;
  Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerTabUndone));
  Update;
end;

procedure TAtlasIdeDesignerTabOrder.UpdateKeys(AWanted: Boolean);
begin
  if AWanted and (FClicks.Active or (FShown and (Length(FUndo) > 0))) then
  begin
    TAtlasKeyHook.Add(FKeys);
  end
  else
  begin
    TAtlasKeyHook.Remove(FKeys);
  end;
end;

end.
