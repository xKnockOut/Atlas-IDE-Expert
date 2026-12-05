unit Atlas.IDE.Designer.Forms.Hosting.Structure;

// Fenster „Atlas-Struktur“ (#609, designer.structure): Knopf in der
// Designer-Leiste, der ein andockbares Fenster (TAtlasIdeDockWindow) mit
// TAtlasStructureFrame öffnet und schließt.
// - Inhalt: das Formular im aktiven Designer, seine Steuerelemente (nach
//   Parent) und seine nichtvisuellen Komponenten (ohne Elternobjekt, also
//   ohne Menüeinträge, Aktionen und Felder), als Zeilen von TAtlasStructure.
//   Verweise sind die veröffentlichten Eigenschaften vom Typ einer
//   Komponente (RTTI); Ziele in einem Datenmodul heißen „dmDaten.dsKunden“.
//   Ein Takt (300 ms) vergleicht eine Kennung aus Namen, Klassen, Eltern und
//   Verweisen und füllt bei Änderung neu; so erscheinen neue, gelöschte und
//   umbenannte Komponenten sofort. Die Kennung rechnet er nur, wenn der
//   Designer eine Änderung gemeldet hat (TAtlasDesignerOpenWatch.Revision),
//   das Formular gewechselt hat oder seit dem letzten Mal 3 s vergangen sind
//   (TAtlasDesignerChanges): Sie liest alle Komponenten.
// - Ist das Fenster nicht zu sehen (Reiter im Hintergrund, eingeklappte
//   Leiste, vom Desktop-Wechsel versteckt, mit dem X geschlossen), ruht der
//   Takt. Er wacht auf, sobald der Baum wieder gezeichnet wird (OnPainted):
//   Nur daran merkt man das Wiederzeigen, denn Reiter, Leiste und Desktop
//   zeigen das Fenster ohne Atlas wieder.
// - Auch über Ansicht › Atlas › Designer und Atlas › Designer zu öffnen
//   (Present: öffnet oder holt nach vorn, schließt nie).
// - Klick wählt im Designer (bei einer Verknüpfung ihr Ziel), Doppelklick
//   ruft den Komponenten-Editor (wie im Designer), Rechtsklick zeigt dessen
//   Befehle. Die Auswahl im Designer wird im Baum markiert.
// - Ziehen aus der Palette auf den Baum legt die dort gewählte nichtvisuelle
//   Komponente an einer freien Stelle am unteren Rand des Formulars an.
// - Ziehen eines Steuerelements auf einen Container im Baum hängt es (samt
//   Auswahl) dorthin um (#2565, designer.structureReparent, TAtlasIdeReparent).
// - Symbole auf der Formularfläche: über den Befehl der IDE
//   „Nichtvisuelle Komponenten ausblenden“
//   (ToggleNonVisualComponentVisibilityCommand), wenn
//   designer.structureHideOnForm an ist; beim Schließen gilt wieder der
//   vorherige Zustand. Left/Top (DesignInfo) bleiben unverändert.
//   Der Befehl schaltet eine Umgebungsoption, und die IDE meldet das jedem
//   Designer (DesignerOptionsChanged). Mit einem Datenmodul oder einem
//   halb auf- bzw. abgebauten Designer (Öffnen, Schließen, Formularwechsel)
//   stürzt die IDE dabei ab. Öffnen und Schließen merken daher nur den
//   Wunsch; ausgeführt wird im Takt, sobald ein visuelles Formular seit dem
//   vorigen Takt unverändert im Designer steht (TAtlasStructureHide).
// Nur im Hauptthread.

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.ExtCtrls,
  Vcl.Menus,
  Vcl.Controls,
  Vcl.Forms,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.ActivityBar.Contract,
  Atlas.IDE.Designer.Forms.Contract.Structure,
  Atlas.IDE.Designer.Forms.Hosting.BarView,
  Atlas.IDE.Designer.Forms.Hosting.StructureFrame,
  Atlas.ToolsApi.Windows.DockWindow,
  Atlas.IDE.Designer.Forms.Hosting.PaletteImages,
  Atlas.IDE.Designer.Forms.Hosting.OpenWatch;

type
  /// <summary>Symbole auf der Formularfläche über den Befehl der IDE aus- und wieder einblenden, nur wenn ein
  /// visuelles Formular fertig im Designer steht.</summary>
  TAtlasIdeStructureHide = class
  private
    FOnMessage: TProc<string>;
    /// <summary>Atlas hat ausgeblendet und stellt beim Schließen zurück.</summary>
    FHid: Boolean;
    /// <summary>Symbole sollen ausgeblendet sein (Fenster offen und Einstellung an).</summary>
    FWanted: Boolean;
    FPending: Boolean;
    /// <summary>Wurzel des Designers beim vorigen Versuch; nur verglichen, nie benutzt.</summary>
    FSettledRoot: Pointer;
    /// <summary>Ein visuelles Formular steht fertig im Designer, seit dem vorigen Aufruf dasselbe (AFinal: ohne
    /// diesen Vergleich, beim Entladen).</summary>
    function DesignerSettled(AFinal: Boolean): Boolean;
  public
    /// <summary>AOnMessage: Zeile in der Meldungsansicht.</summary>
    constructor Create(const AOnMessage: TProc<string>);
    /// <summary>Wunsch merken; ausgeführt wird erst mit Apply.</summary>
    procedure Want(AHidden: Boolean);
    /// <summary>Vorgemerktes Aus- bzw. Einblenden ausführen, wenn der Designer es zulässt; sonst vorgemerkt
    /// lassen (außer AFinal).</summary>
    procedure Apply(AFinal: Boolean);
    /// <summary>Wunsch noch nicht umgesetzt: Der Takt läuft weiter, auch bei verstecktem Fenster.</summary>
    function Pending: Boolean;
  end;

  TAtlasIdeStructure = class
  public const
    cId = 'structure';
  private
    FOnMessage: TProc<string>;
    FHost: TAtlasIdeDockWindow;
    FTimer: TTimer;
    FPalette: TAtlasPaletteImages;
    FMenu: TPopupMenu;
    FMenuComponent: string;
    FSignature: string;
    FMarked: string;
    FFilter: string;
    FByKind: Boolean;
    FHide: TAtlasIdeStructureHide;
    /// <summary>Meldungen des Designers: Kennung nur bei neuem Stand rechnen.</summary>
    FChanges: TAtlasDesignerChanges;
    /// <summary>Fenster offen (Form sichtbar, auch als Reiter im Hintergrund): Symbole auf der Formularfläche
    /// folgen designer.structureHideOnForm.</summary>
    FOpen: Boolean;
    function Frame: TAtlasStructureFrame;
    /// <summary>Fenster bei der IDE anmelden (Desktop), noch ohne es anzulegen.</summary>
    procedure EnsureHost;
    /// <summary>Neuer Frame, auch vom Desktop beim Start angelegt: verdrahten und dem Designer folgen.</summary>
    procedure FrameArrived(AFrame: TCustomFrame);
    function Open: Boolean;
    procedure CloseWindow;
    /// <summary>Offen bzw. geschlossen merken; beim Wechsel das Umschalten der Symbole auf der Formularfläche
    /// vormerken (TAtlasIdeStructureHide.Apply im Takt).</summary>
    procedure SetOpen(AOpen: Boolean);
    procedure Wire(AFrame: TAtlasStructureFrame);
    procedure Place;
    procedure Tick(Sender: TObject);
    /// <summary>Der Baum wird gezeichnet: ruhenden Takt wecken.</summary>
    procedure Painted;
    /// <summary>Kennung des Formulars im Designer für TAtlasDesignerChangePoll; leer ohne.</summary>
    class function RootKey: string; static;
    function Items(ARoot: TComponent): TArray<TAtlasStructureItem>;
    procedure Fill(AForce: Boolean);
    procedure SyncSelection;
    function NodeImage(const ANode: TAtlasStructureNode): Integer;
    procedure SelectName(const AName: string);
    class procedure OpenName(const AName: string); static;
    procedure MenuFor(const AName: string; const APoint: TPoint);
    procedure MenuClick(Sender: TObject);
    procedure Drop;
  public
    /// <summary>AOnMessage: Zeile in der Meldungsansicht.</summary>
    constructor Create(const AOnMessage: TProc<string>);
    destructor Destroy; override;
    /// <summary>Knopf nach den Einstellungen; Id leer, wenn ausgeschaltet.</summary>
    function Button(const ASettings: TAtlasPluginSettings): TAtlasDesignerButton;
    /// <summary>Klick: Fenster öffnen bzw. schließen.</summary>
    procedure Toggle;
    /// <summary>Menü Ansicht › Atlas: Fenster öffnen bzw. nach vorn holen, nie schließen.</summary>
    procedure Present;
    /// <summary>Wirklich zu sehen (Aktivitätsleiste, #3055).</summary>
    function IsShown: Boolean;
    /// <summary>Fenster schließen, wenn es zu sehen ist.</summary>
    procedure HideWindow;
    /// <summary>Auf der Seite ASide einer Aktivitätsleiste andocken; nichts ohne Fenster.</summary>
    procedure DockTo(ASide: TAtlasActivitySide);
    procedure ApplyTheme;
  end;

implementation

uses
  System.Actions,
  Vcl.ActnList,
  ToolsAPI,
  PaletteAPI,
  DesignIntf,
  DesignEditors,
  Atlas.Plugin.Toolbar.Icons,
  Atlas.IDE.Designer.Forms.Hosting.ClassProps,
  Atlas.IDE.Designer.Forms.Hosting.ViewTexts,
  Atlas.IDE.Designer.Forms.Hosting.Access,
  Atlas.IDE.Designer.Forms.Hosting.Model,
  Atlas.IDE.Designer.Forms.Hosting.StructureDock,
  Atlas.IDE.Designer.Forms.Hosting.Reparent,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Designer.Forms.Hosting.ModelLogic;

const
  cTick = 300;
  /// <summary>Kennung spätestens nach dieser Zeit neu rechnen, auch ohne Meldung des Designers.</summary>
  cFullMs = 3000;
  cWindowWidth = 320;
  cBasePpi = 96;
  cHideAction = 'ToggleNonVisualComponentVisibilityCommand';

{ Hilfen }

/// <summary>Nichtvisuelle Komponente, wie der Designer sie als Symbol zeigt.</summary>
function IsNonVisual(AComponent, ARoot: TComponent): Boolean;
begin
  Result := (AComponent.Owner = ARoot) and not (AComponent is TControl) and not AComponent.HasParent and
    (AComponent.Name <> '');
end;

function PositionOf(AComponent: TComponent): TPoint;
begin
  // DesignInfo: Left im unteren, Top im oberen Wort, wie Left/Top in der DFM.
  Result := TAtlasModelLogic.StructureModel.PositionOf(AComponent.DesignInfo);
end;

/// <summary>Name des Ziels eines Verweises: im eigenen Formular der Name, sonst „Besitzer.Name“.</summary>
function TargetName(AComponent, ARoot: TComponent): string;
begin
  Result := '';
  if AComponent = nil then
  begin
    Exit;
  end;
  // Aus einem eingebetteten Frame: mit dem Namen des Frames davor.
  if (AComponent <> ARoot) and (AComponent.Owner <> ARoot) and (AComponent.Owner <> nil) then
  begin
    Exit(TAtlasModelLogic.StructureModel.QualifiedName(AComponent.Name, AComponent.Owner.Name, True));
  end;
  Result := AComponent.Name;
end;

/// <summary>Veröffentlichte Eigenschaften vom Typ einer Komponente, ohne Unterkomponenten (EditLabel …); die
/// Eigenschaften je Klasse aus AProps.</summary>
function RefsOf(AComponent, ARoot: TComponent; AProps: TAtlasDesignerClassProps): TArray<TAtlasStructureRef>;
var
  mRefs: TArray<TAtlasComponentRef>;
  mIndex: Integer;
begin
  Result := nil;
  mRefs := AProps.Referenced(AComponent);
  SetLength(Result, Length(mRefs));
  for mIndex := 0 to High(mRefs) do
  begin
    Result[mIndex] := TAtlasStructureRef.Create(mRefs[mIndex].Name, TargetName(mRefs[mIndex].Target, ARoot));
  end;
end;

function FindHideAction: TContainedAction;
var
  mServices: INTAServices;
  mIndex: Integer;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, INTAServices, mServices) or (mServices.ActionList = nil) then
  begin
    Exit;
  end;
  for mIndex := 0 to mServices.ActionList.ActionCount - 1 do
  begin
    if SameText(mServices.ActionList.Actions[mIndex].Name, cHideAction) then
    begin
      Exit(mServices.ActionList.Actions[mIndex]);
    end;
  end;
end;

/// <summary>Klasse der in der Palette gewählten Komponente; nil ohne Auswahl oder bei einem Steuerelement.
/// </summary>
function PaletteClass: TComponentClass;
var
  mPalette: IOTAPaletteServices;
  mItem: IOTAComponentPaletteItem;
  mClass: TPersistentClass;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, IOTAPaletteServices, mPalette) or
    not Supports(mPalette.SelectedTool, IOTAComponentPaletteItem, mItem) then
  begin
    Exit;
  end;
  mClass := GetClass(mItem.ClassName);
  if (mClass <> nil) and mClass.InheritsFrom(TComponent) and not mClass.InheritsFrom(TControl) then
  begin
    Result := TComponentClass(mClass);
  end;
end;

function CanDrop: Boolean;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
begin
  Result := (PaletteClass <> nil) and TAtlasDesignerAccess.Current(mEditor, mRoot);
end;

/// <summary>Komponente AName im Formular ARoot, auch das Formular selbst; nil ohne sie.</summary>
function ComponentOf(ARoot: TComponent; const AName: string): TComponent;
begin
  if SameText(ARoot.Name, AName) then
  begin
    Exit(ARoot);
  end;
  Result := ARoot.FindComponent(AName);
end;

{ TAtlasIdeStructureHide }

constructor TAtlasIdeStructureHide.Create(const AOnMessage: TProc<string>);
begin
  inherited Create;
  FOnMessage := AOnMessage;
end;

procedure TAtlasIdeStructureHide.Want(AHidden: Boolean);
begin
  FWanted := AHidden;
  FPending := FWanted <> FHid;
  // Der Designer muss ab jetzt zwei Takte lang derselbe sein.
  FSettledRoot := nil;
end;

function TAtlasIdeStructureHide.Pending: Boolean;
begin
  Result := FPending;
end;

function TAtlasIdeStructureHide.DesignerSettled(AFinal: Boolean): Boolean;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mPrevious: Pointer;
begin
  mPrevious := FSettledRoot;
  FSettledRoot := nil;
  // Nur ein visuelles Formular oder ein Frame: Ein Datenmodul besteht ganz aus nichtvisuellen Komponenten.
  if not TAtlasDesignerAccess.Current(mEditor, mRoot) or not (mRoot is TWinControl) or
    ([csLoading, csReading, csDestroying] * mRoot.ComponentState <> []) then
  begin
    Exit(False);
  end;
  FSettledRoot := mRoot;
  Result := AFinal or (mPrevious = Pointer(mRoot));
end;

procedure TAtlasIdeStructureHide.Apply(AFinal: Boolean);
var
  mAction: TContainedAction;
  mState: TAtlasStructureHideState;
begin
  if not FPending then
  begin
    Exit;
  end;
  FPending := False;
  mAction := FindHideAction;
  if not (mAction is TCustomAction) then
  begin
    if FWanted then
    begin
      FOnMessage(TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.StHideMissing));
    end;
    Exit;
  end;
  mState := Default(TAtlasStructureHideState);
  mState.Wanted := FWanted;
  mState.Hid := FHid;
  mState.Settled := DesignerSettled(AFinal);
  if mState.Settled then
  begin
    mAction.Update;
    // Checked = ausgeblendet.
    mState.Checked := TCustomAction(mAction).Checked;
    mState.Enabled := mAction.Enabled;
  end;
  case TAtlasModelLogic.StructureHide.Step(mState) of
    TAtlasStructureHideStep.Execute:
      begin
        // Arbeit der IDE (alle offenen Designer), nicht von Atlas Structure.
        TAtlasGuard.RunIde(
          procedure
          begin
            mAction.Execute;
          end);
        FHid := FWanted;
      end;
    TAtlasStructureHideStep.Forget:
      begin
        FHid := False;
      end;
    TAtlasStructureHideStep.Wait:
      begin
        FPending := not AFinal;
      end;
  end;
end;

{ TAtlasIdeStructure }

constructor TAtlasIdeStructure.Create(const AOnMessage: TProc<string>);
begin
  inherited Create;
  FOnMessage := AOnMessage;
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := cTick;
  FTimer.OnTimer := Tick;
  FHide := TAtlasIdeStructureHide.Create(AOnMessage);
  FChanges := TAtlasDesignerChanges.Create;
  FPalette := TAtlasPaletteImages.Create;
  FMenu := TPopupMenu.Create(nil);
  // Vor dem Laden des Desktops anmelden, sonst verliert das angedockte Fenster seinen Platz.
  EnsureHost;
end;

destructor TAtlasIdeStructure.Destroy;
var
  mFrame: TAtlasStructureFrame;
begin
  FTimer.Enabled := False;
  CloseWindow;
  FTimer.Enabled := False;
  // Letzter Versuch, ausgeblendete Symbole zurückzugeben; ohne fertigen Designer bleibt es dabei.
  if FHide <> nil then
  begin
    FHide.Apply(True);
  end;
  // Der Frame im angedockten Fenster kann dieses Objekt überleben: nichts darf es danach noch erreichen.
  mFrame := Frame;
  if mFrame <> nil then
  begin
    mFrame.OnSelect := nil;
    mFrame.OnOpen := nil;
    mFrame.OnMenu := nil;
    mFrame.Drops.Clear;
    mFrame.OnChanged := nil;
    mFrame.OnPainted := nil;
    // Die Symbolquelle (NodeImage dieses Objekts) gehört zu den Zeilen: leeren statt ins Leere zu zeichnen.
    mFrame.ShowNodes(nil, nil);
  end;
  FreeAndNil(FHost);
  FTimer.Free;
  FMenu.Free;
  FPalette.Free;
  FHide.Free;
  FChanges.Free;
  inherited Destroy;
end;

function TAtlasIdeStructure.Frame: TAtlasStructureFrame;
begin
  Result := nil;
  if (FHost <> nil) and (FHost.Frame is TAtlasStructureFrame) then
  begin
    Result := TAtlasStructureFrame(FHost.Frame);
  end;
end;

procedure TAtlasIdeStructure.EnsureHost;
begin
  if FHost <> nil then
  begin
    Exit;
  end;
  FHost := TAtlasStructureDock.NewHost(
    procedure(AFrame: TCustomFrame)
    begin
      FrameArrived(AFrame);
    end);
end;

procedure TAtlasIdeStructure.FrameArrived(AFrame: TCustomFrame);
begin
  FHost.FrameCreated(AFrame);
  if Frame = nil then
  begin
    Exit;
  end;
  Wire(Frame);
  FSignature := '';
  FChanges.Reset;
  // Vom Desktop verdeckt angelegt (Reiter im Hintergrund): Der erste Takt legt sich schlafen, OnPainted weckt.
  FTimer.Enabled := True;
end;

function TAtlasIdeStructure.Open: Boolean;
var
  mCreated: Boolean;
begin
  EnsureHost;
  Result := FHost.Show(mCreated) and (Frame <> nil);
  if not Result then
  begin
    Exit;
  end;
  if mCreated then
  begin
    Place;
  end;
  Wire(Frame);
  FSignature := '';
  FChanges.Reset;
  Fill(True);
end;

procedure TAtlasIdeStructure.CloseWindow;
begin
  FTimer.Enabled := False;
  SetOpen(False);
  if TAtlasIdeDockWindow.IsShown(FHost) then
  begin
    FHost.Hide;
  end;
end;

procedure TAtlasIdeStructure.SetOpen(AOpen: Boolean);
begin
  if AOpen = FOpen then
  begin
    Exit;
  end;
  FOpen := AOpen;
  FHide.Want(AOpen and TAtlasSettings.Current.DesignerStructureHideOnForm);
  if FHide.Pending then
  begin
    FTimer.Enabled := True;
  end;
end;

procedure TAtlasIdeStructure.Wire(AFrame: TAtlasStructureFrame);
begin
  AFrame.Images := FPalette.Images;
  AFrame.OnSelect :=
    procedure(AName: string)
    begin
      SelectName(AName);
    end;
  AFrame.OnOpen :=
    procedure(AName: string)
    begin
      OpenName(AName);
    end;
  AFrame.OnMenu :=
    procedure(AName: string; APoint: TPoint)
    begin
      MenuFor(AName, APoint);
    end;
  AFrame.Drops.OnCanDrop := CanDrop;
  AFrame.Drops.OnDrop := Drop;
  AFrame.Drops.OnCanMove :=
    function(AName, ATarget: string): Boolean
    begin
      Result := TAtlasIdeReparent.CanMove(AName, ATarget);
    end;
  AFrame.Drops.OnMove :=
    procedure(AName, ATarget: string)
    begin
      TAtlasGuard.Run(TAtlasFeature.DesignerBar,
        procedure
        begin
          TAtlasIdeReparent.MoveOnce(FOnMessage, AName, ATarget);
        end);
      Fill(True);
    end;
  AFrame.OnChanged :=
    procedure(AFilter: string; AByKind: Boolean)
    begin
      FFilter := AFilter;
      FByKind := AByKind;
      Fill(True);
    end;
  AFrame.OnPainted :=
    procedure
    begin
      Painted;
    end;
end;

procedure TAtlasIdeStructure.Place;
var
  mEditors: INTAEditorServices;
  mEdit: TRect;
  mForm: TCustomForm;
  mWidth: Integer;
begin
  mForm := FHost.Form;
  if (mForm = nil) or (mForm.Parent <> nil) then
  begin
    // Schon angedockt: dort lassen.
    Exit;
  end;
  if not Supports(BorlandIDEServices, INTAEditorServices, mEditors) or (mEditors.TopEditWindow = nil) or
    (mEditors.TopEditWindow.Form = nil) then
  begin
    Exit;
  end;
  mEdit := mEditors.TopEditWindow.Form.BoundsRect;
  // Ganzzahlig wie MulDiv, ohne Winapi.Windows (Zahl der Units).
  mWidth := (cWindowWidth * mForm.CurrentPPI + cBasePpi div 2) div cBasePpi;
  // Schwebend am rechten Rand des Editorfensters; danach dockt man es wie jedes Fenster der IDE an.
  mForm.SetBounds(mEdit.Right - mWidth, mEdit.Top, mWidth, mEdit.Height);
end;

procedure TAtlasIdeStructure.Tick(Sender: TObject);
begin
  if (FHost = nil) or not FHost.Shown then
  begin
    // Nicht zu sehen: ruhen, bis der Baum wieder gezeichnet wird. Nur eine versteckte Form ist geschlossen (X,
    // Desktop-Wechsel); ein Reiter im Hintergrund oder eine eingeklappte Leiste bleibt offen. Ein vorgemerktes
    // Ein- oder Ausblenden hält den Takt wach.
    SetOpen((FHost <> nil) and (FHost.Form <> nil) and FHost.Form.Visible);
    FHide.Apply(False);
    FTimer.Enabled := FHide.Pending;
    Exit;
  end;
  SetOpen(True);
  FHide.Apply(False);
  if FChanges.Due(RootKey, cFullMs) then
  begin
    Fill(False);
  end;
  SyncSelection;
end;

class function TAtlasIdeStructure.RootKey: string;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
begin
  Result := '';
  if TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Result := mEditor.FileName.ToLower + #0 + mRoot.Name;
  end;
end;

procedure TAtlasIdeStructure.Painted;
begin
  FTimer.Enabled := True;
end;

function TAtlasIdeStructure.Items(ARoot: TComponent): TArray<TAtlasStructureItem>;
var
  mIndex, mCount: Integer;
  mComponent: TComponent;
  mProps: TAtlasDesignerClassProps;
begin
  Result := nil;
  FPalette.Forget;
  // Läuft in jedem Takt über alle Komponenten: Eigenschaften und Klassenkette je Klasse nur einmal ermitteln,
  // das Ergebnis vorab in voller Länge anlegen (Anhängen kopierte bei jeder Zeile alle vorigen).
  mProps := TAtlasDesignerClassProps.Create(nil);
  try
    SetLength(Result, ARoot.ComponentCount + 1);
    mCount := 0;
    for mIndex := -1 to ARoot.ComponentCount - 1 do
    begin
      if mIndex < 0 then
      begin
        mComponent := ARoot;
      end
      else
      begin
        mComponent := ARoot.Components[mIndex];
      end;
      if not (mComponent is TControl) and not IsNonVisual(mComponent, ARoot) then
      begin
        Continue;
      end;
      Result[mCount] := Default(TAtlasStructureItem);
      Result[mCount].Name := mComponent.Name;
      Result[mCount].ClassChain := mProps.Chain(mComponent.ClassType);
      // Das Formular ist die Wurzel des Baums, auch als Datenmodul.
      Result[mCount].IsControl := (mComponent is TControl) or (mComponent = ARoot);
      if Result[mCount].IsControl and (mComponent <> ARoot) then
      begin
        Result[mCount].Parent := TargetName(TControl(mComponent).Parent, ARoot);
      end;
      Result[mCount].Position := PositionOf(mComponent);
      Result[mCount].Refs := RefsOf(mComponent, ARoot, mProps);
      FPalette.Remember(mComponent.ClassType);
      Inc(mCount);
    end;
    SetLength(Result, mCount);
  finally
    mProps.Free;
  end;
end;

procedure TAtlasIdeStructure.Fill(AForce: Boolean);
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mFrame: TAtlasStructureFrame;
  mItems: TArray<TAtlasStructureItem>;
  mSignature, mRootName: string;
begin
  mFrame := Frame;
  if mFrame = nil then
  begin
    Exit;
  end;
  mItems := nil;
  mSignature := '';
  mRootName := '';
  if TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    mItems := Items(mRoot);
    mSignature := TAtlasModelLogic.StructureModel.Signature(mItems, mRoot.Name);
    mRootName := mRoot.Name;
  end;
  if not AForce and (mSignature = FSignature) then
  begin
    Exit;
  end;
  FSignature := mSignature;
  FMarked := '';
  mFrame.ShowNodes(TAtlasModelLogic.Structure.Nodes(mItems, mRootName, FByKind, FFilter),
    function(ANode: TAtlasStructureNode): Integer
    begin
      Result := NodeImage(ANode);
    end);
end;

procedure TAtlasIdeStructure.SyncSelection;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mSelected: TArray<TComponent>;
  mName: string;
begin
  mName := '';
  if TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    mSelected := TAtlasDesignerAccess.Selection(mEditor, mRoot);
    if Length(mSelected) = 1 then
    begin
      mName := mSelected[0].Name;
    end;
  end;
  if (mName <> FMarked) and (Frame <> nil) then
  begin
    FMarked := mName;
    Frame.MarkName(mName);
  end;
end;

function TAtlasIdeStructure.NodeImage(const ANode: TAtlasStructureNode): Integer;
begin
  Result := FPalette.IndexOfName(ANode.ClassName);
end;

procedure TAtlasIdeStructure.SelectName(const AName: string);
var
  mEditor: IOTAFormEditor;
  mRoot, mComponent: TComponent;
begin
  if not TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Exit;
  end;
  mComponent := ComponentOf(mRoot, AName);
  if mComponent <> nil then
  begin
    FMarked := mComponent.Name;
    TAtlasDesignerAccess.Select(TAtlasDesignerAccess.DesignerOf(mEditor), mRoot, [mComponent]);
  end;
end;

class procedure TAtlasIdeStructure.OpenName(const AName: string);
var
  mEditor: IOTAFormEditor;
  mRoot, mComponent: TComponent;
  mDesigner: IDesigner;
begin
  if not TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Exit;
  end;
  mComponent := ComponentOf(mRoot, AName);
  mDesigner := TAtlasDesignerAccess.DesignerOf(mEditor);
  if (mComponent = nil) or (mDesigner = nil) then
  begin
    Exit;
  end;
  // Wie Doppelklick im Designer: Standardbefehl des Komponenten-Editors.
  mDesigner.Edit(mComponent);
end;

procedure TAtlasIdeStructure.MenuFor(const AName: string; const APoint: TPoint);
var
  mEditor: IOTAFormEditor;
  mRoot, mComponent: TComponent;
  mDesigner: IDesigner;
  mComponentEditor: IComponentEditor;
  mIndex: Integer;
  mItem: TMenuItem;
begin
  if not TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Exit;
  end;
  mComponent := ComponentOf(mRoot, AName);
  mDesigner := TAtlasDesignerAccess.DesignerOf(mEditor);
  if (mComponent = nil) or (mDesigner = nil) then
  begin
    Exit;
  end;
  SelectName(AName);
  mComponentEditor := GetComponentEditor(mComponent, mDesigner);
  if (mComponentEditor = nil) or (mComponentEditor.GetVerbCount = 0) then
  begin
    Exit;
  end;
  FMenuComponent := AName;
  FMenu.Items.Clear;
  for mIndex := 0 to mComponentEditor.GetVerbCount - 1 do
  begin
    mItem := TMenuItem.Create(FMenu);
    mItem.Caption := mComponentEditor.GetVerb(mIndex);
    mItem.Tag := mIndex;
    mItem.OnClick := MenuClick;
    FMenu.Items.Add(mItem);
  end;
  FMenu.Popup(APoint.X, APoint.Y);
end;

procedure TAtlasIdeStructure.MenuClick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.DesignerBar,
    procedure
    var
      mEditor: IOTAFormEditor;
      mRoot, mComponent: TComponent;
      mDesigner: IDesigner;
      mComponentEditor: IComponentEditor;
    begin
      if not (Sender is TMenuItem) or not TAtlasDesignerAccess.Current(mEditor, mRoot) then
      begin
        Exit;
      end;
      mComponent := ComponentOf(mRoot, FMenuComponent);
      mDesigner := TAtlasDesignerAccess.DesignerOf(mEditor);
      if (mComponent = nil) or (mDesigner = nil) then
      begin
        Exit;
      end;
      mComponentEditor := GetComponentEditor(mComponent, mDesigner);
      if (mComponentEditor <> nil) and (TMenuItem(Sender).Tag < mComponentEditor.GetVerbCount) then
      begin
        mComponentEditor.ExecuteVerb(TMenuItem(Sender).Tag);
      end;
    end);
end;

procedure TAtlasIdeStructure.Drop;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mClass: TComponentClass;
  mCreated: IOTAComponent;
  mComponent: TComponent;
  mPoint: TPoint;
begin
  mClass := PaletteClass;
  if (mClass = nil) or not TAtlasDesignerAccess.Current(mEditor, mRoot) or not (mRoot is TWinControl) then
  begin
    Exit;
  end;
  mPoint := TAtlasModelLogic.Structure.FreePosition(TAtlasModelLogic.StructureModel.Occupied(Items(mRoot)),
    TAtlasDesignerModel.ClientOf(TWinControl(mRoot)));
  try
    mCreated := mEditor.CreateComponent(mEditor.GetRootComponent, mClass.ClassName, mPoint.X, mPoint.Y, 0, 0);
  except
    on E: Exception do
    begin
      FOnMessage(TAtlasDesignerViewStrings.Fmt(TAtlasDesignerViewTextId.StCreateFailed,
        [mClass.ClassName, E.Message]));
      raise;
    end;
  end;
  if (mCreated = nil) or not (TObject(mCreated.GetComponentHandle) is TComponent) then
  begin
    Exit;
  end;
  mComponent := TComponent(mCreated.GetComponentHandle);
  // Lage in Pixeln der DFM, unabhängig davon, wie CreateComponent X/Y deutet.
  mComponent.DesignInfo := TAtlasModelLogic.StructureModel.DesignInfoOf(mPoint);
  TAtlasDesignerAccess.DesignerOf(mEditor).Modified;
  FOnMessage(TAtlasDesignerViewStrings.Fmt(TAtlasDesignerViewTextId.StCreated, [mComponent.Name]));
  Fill(True);
  SelectName(mComponent.Name);
end;

function TAtlasIdeStructure.Button(const ASettings: TAtlasPluginSettings): TAtlasDesignerButton;
begin
  if not ASettings.DesignerStructure then
  begin
    CloseWindow;
    Exit(Default(TAtlasDesignerButton));
  end;
  Result := TAtlasDesignerButton.Create(cId, TAtlasToolbarIcon.Structure,
    TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.StHint));
  Result.Pressed := TAtlasIdeDockWindow.IsShown(FHost);
end;

procedure TAtlasIdeStructure.Toggle;
begin
  if TAtlasIdeDockWindow.IsShown(FHost) then
  begin
    CloseWindow;
  end
  else if Open then
  begin
    SetOpen(True);
    FTimer.Enabled := True;
  end;
end;

procedure TAtlasIdeStructure.Present;
begin
  if TAtlasIdeDockWindow.IsShown(FHost) then
  begin
    FHost.Present;
  end
  else
  begin
    Toggle;
  end;
end;

function TAtlasIdeStructure.IsShown: Boolean;
begin
  Result := TAtlasIdeDockWindow.IsShown(FHost);
end;

procedure TAtlasIdeStructure.HideWindow;
begin
  if IsShown then
  begin
    CloseWindow;
  end;
end;

procedure TAtlasIdeStructure.DockTo(ASide: TAtlasActivitySide);
begin
  TAtlasIdeDockWindow.DockToSide(FHost, ASide);
end;

procedure TAtlasIdeStructure.ApplyTheme;
begin
  if Frame <> nil then
  begin
    TAtlasIdeDockWindow.ApplyIdeTheme(Frame);
  end;
end;

end.
