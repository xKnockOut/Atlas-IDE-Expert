/// <summary>Fenster „Atlas-Struktur“: Knopf in der Designer-Leiste und andockbares Fenster.</summary>
/// <remarks>
/// Fenster „Atlas-Struktur“ (#609, designer.structure): Knopf in der
/// Designer-Leiste, der ein andockbares Fenster (TAtlasFrameDock) mit
/// TAtlasStructureFrame öffnet und schließt.
/// - Inhalt: das Formular im aktiven Designer, seine Steuerelemente (nach
///   Parent) und seine nichtvisuellen Komponenten (ohne Elternobjekt, also
///   ohne Menüeinträge, Aktionen und Felder), als Zeilen von TAtlasStructure.
///   Verweise sind die veröffentlichten Eigenschaften vom Typ einer
///   Komponente (RTTI); Ziele in einem Datenmodul heißen „dmDaten.dsKunden“.
///   Ein Takt (300 ms) vergleicht eine Kennung aus Namen, Klassen, Eltern und
///   Verweisen und füllt bei Änderung neu; so erscheinen neue, gelöschte und
///   umbenannte Komponenten sofort. Die Kennung rechnet er nur, wenn der
///   Designer eine Änderung gemeldet hat (TAtlasDesignerOpenWatch.Revision),
///   das Formular gewechselt hat oder seit dem letzten Mal 3 s vergangen sind
///   (TAtlasDesignerChanges): Sie liest alle Komponenten.
/// - Ist das Fenster nicht zu sehen (Reiter im Hintergrund, eingeklappte
///   Leiste, vom Desktop-Wechsel versteckt, mit dem X geschlossen), ruht der
///   Takt. Er wacht auf, sobald der Baum wieder gezeichnet wird (OnPainted):
///   Nur daran merkt man das Wiederzeigen, denn Reiter, Leiste und Desktop
///   zeigen das Fenster ohne Atlas wieder.
/// - Auch über Ansicht › Atlas › Designer und Atlas › Designer zu öffnen
///   (Present: öffnet oder holt nach vorn, schließt nie).
/// - Klick wählt im Designer (bei einer Verknüpfung ihr Ziel), Doppelklick
///   ruft den Komponenten-Editor (wie im Designer), Rechtsklick zeigt dessen
///   Befehle. Die Auswahl im Designer wird im Baum markiert.
/// - Ziehen aus der Palette auf den Baum legt die dort gewählte nichtvisuelle
///   Komponente an einer freien Stelle am unteren Rand des Formulars an.
/// - Ziehen eines Steuerelements auf einen Container im Baum hängt es (samt
///   Auswahl) dorthin um (#2565, designer.structureReparent, TAtlasIdeReparent).
/// - Symbole auf der Formularfläche: über den Befehl der IDE
///   „Nichtvisuelle Komponenten ausblenden“
///   (ToggleNonVisualComponentVisibilityCommand), wenn
///   designer.structureHideOnForm an ist; beim Schließen gilt wieder der
///   vorherige Zustand. Left/Top (DesignInfo) bleiben unverändert.
///   Der Befehl schaltet eine Umgebungsoption, und die IDE meldet das jedem
///   Designer (DesignerOptionsChanged). Mit einem Datenmodul oder einem
///   halb auf- bzw. abgebauten Designer (Öffnen, Schließen, Formularwechsel)
///   stürzt die IDE dabei ab. Öffnen und Schließen merken daher nur den
///   Wunsch; ausgeführt wird im Takt, sobald ein visuelles Formular seit dem
///   vorigen Takt unverändert im Designer steht (TAtlasIdeStructureHide in
///   Atlas.IDE.Designer.Forms.Hosting.StructureHide).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.Structure;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Menus,
  Vcl.Controls,
  Vcl.Forms,
  Atlas.Plugin.ActivityBar.Contract,
  Atlas.IDE.Designer.Forms.Contract.Structure,
  Atlas.IDE.Designer.Forms.Hosting.Context,
  Atlas.IDE.Designer.Forms.Hosting.BarView,
  Atlas.IDE.Designer.Forms.Hosting.Settings,
  Atlas.IDE.Designer.Forms.Hosting.StructureFrame,
  Atlas.ToolsApi.Windows.FrameDock,
  Atlas.IDE.Designer.Forms.Hosting.PaletteImages,
  Atlas.IDE.Designer.Forms.Hosting.Pulse,
  Atlas.IDE.Designer.Forms.Hosting.StructureHide;

type
  TAtlasIdeStructure = class
  public const
    cId = 'structure';
  private type
    /// <summary>Einstellungen der Ansicht: Filtertext, nach Art statt Klasse.</summary>
    TView = record
      Filter: string;
      ByKind: Boolean;
    end;
  private
    FContext: TAtlasDesignerContext;
    FOnMessage: TProc<string>;
    FDock: TAtlasFrameDock;
    /// <summary>Takt des Fensters; rechnet die Kennung nur nach einer Meldung des Designers.</summary>
    FPulse: TAtlasDesignerPulse;
    FPalette: TAtlasPaletteImages;
    FMenu: TPopupMenu;
    FMenuComponent: string;
    FSignature: string;
    FMarked: string;
    FView: TView;
    FHide: TAtlasIdeStructureHide;
    /// <summary>Fenster offen (Form sichtbar, auch als Reiter im Hintergrund): Symbole auf der Formularfläche
    /// folgen designer.structureHideOnForm.</summary>
    FOpen: Boolean;
    /// <summary>Frame im Fenster; nil ohne.</summary>
    function Frame: TAtlasStructureFrame;
    /// <summary>Fenster bei der IDE anmelden (Desktop), noch ohne es anzulegen.</summary>
    procedure EnsureHost;
    /// <summary>Neuer Frame, auch vom Desktop beim Start angelegt: verdrahten und dem Designer folgen.</summary>
    procedure FrameArrived(AFrame: TCustomFrame);
    /// <summary>Öffnet das Fenster; False, wenn das nicht geht.</summary>
    function Open: Boolean;
    /// <summary>Schließt das Fenster.</summary>
    procedure CloseWindow;
    /// <summary>Offen bzw. geschlossen merken; wechselt das oder designer.structureHideOnForm, das Umschalten der
    /// Symbole auf der Formularfläche vormerken (TAtlasIdeStructureHide.Apply im Takt).</summary>
    procedure SetOpen(AOpen: Boolean);
    /// <summary>Verbindet Bilder und Ereignisse des Frames AFrame.</summary>
    procedure Wire(AFrame: TAtlasStructureFrame);
    /// <summary>Ein Durchgang des Takts, geschützt aufgerufen: folgt Sichtbarkeit, Formular und Auswahl.</summary>
    procedure Follow;
    /// <summary>Ein Durchgang bei abgeschalteter Funktion (#4009): gibt auf der Formularfläche ausgeblendete Symbole
    /// zurück. Solange das Fenster zu sehen ist, läuft der Takt weiter und folgt nach dem Einschalten wieder.</summary>
    procedure Rest;
    /// <summary>Der Baum wird gezeichnet: ruhenden Takt wecken.</summary>
    procedure Painted;
    /// <summary>Einträge der Komponenten von ARoot.</summary>
    function Items(ARoot: TComponent): TArray<TAtlasStructureItem>;
    /// <summary>Füllt den Baum neu, wenn sich etwas geändert hat oder AForce gesetzt ist; geschützt, unter dem Namen
    /// der Atlas-Struktur (#4009).</summary>
    procedure Fill(AForce: Boolean);
    /// <summary>Wie Fill, ohne Schutz.</summary>
    procedure FillTree(AForce: Boolean);
    /// <summary>Markiert im Baum die Auswahl des Designers.</summary>
    procedure SyncSelection;
    /// <summary>Bild der Klasse des Knotens ANode.</summary>
    function NodeImage(const ANode: TAtlasStructureNode): Integer;
    /// <summary>Wählt die Komponente AName im Designer.</summary>
    procedure SelectName(const AName: string);
    /// <summary>Kontextmenü für die Komponente AName an APoint.</summary>
    procedure MenuFor(const AName: string; const APoint: TPoint);
    /// <summary>Klick im Kontextmenü: führt den Befehl geschützt aus.</summary>
    procedure MenuClick(Sender: TObject);
    /// <summary>Legt die in der Palette gewählte Komponente an einer freien Stelle des Formulars an.</summary>
    procedure Drop;
  public
    /// <summary>AOnMessage: Zeile in der Meldungsansicht; APulse: Takt, gehört dem Fenster.</summary>
    constructor Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>; APulse: TAtlasDesignerPulse);
    destructor Destroy; override;
    /// <summary>Knopf nach den Einstellungen; Id leer, wenn ausgeschaltet.</summary>
    function Button(const ASettings: TAtlasDesignerValues): TAtlasDesignerButton;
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
    /// <summary>Übernimmt die Farben der IDE in den Frame.</summary>
    procedure ApplyTheme;
  end;

implementation

uses
  ToolsAPI,
  PaletteAPI,
  DesignIntf,
  DesignEditors,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Toolbar.Icons,
  Atlas.IDE.Designer.Forms.Hosting.ClassProps,
  Atlas.IDE.Designer.Forms.Hosting.ViewTexts,
  Atlas.IDE.Designer.Forms.Hosting.Access,
  Atlas.IDE.Designer.Forms.Hosting.Model,
  Atlas.IDE.Designer.Forms.Hosting.Reparent,
  Atlas.Plugin.Diagnostics.Guard;

const
  /// <summary>Kennung spätestens nach dieser Zeit neu rechnen, auch ohne Meldung des Designers; gebremst später.
  /// </summary>
  cFullMs = 3000;
  cWindowWidth = 320;
  cBasePpi = 96;

{ Hilfen }

/// <summary>Nichtvisuelle Komponente, wie der Designer sie als Symbol zeigt.</summary>
function IsNonVisual(AComponent, ARoot: TComponent): Boolean;
begin
  Result := (AComponent.Owner = ARoot) and not (AComponent is TControl) and not AComponent.HasParent and
    (AComponent.Name <> '');
end;

function PositionOf(AContext: TAtlasDesignerContext; AComponent: TComponent): TPoint;
begin
  // DesignInfo: Left im unteren, Top im oberen Wort, wie Left/Top in der DFM.
  Result := AContext.Model.StructureModel.PositionOf(AComponent.DesignInfo);
end;

/// <summary>Name des Ziels eines Verweises: im eigenen Formular der Name, sonst „Besitzer.Name“.</summary>
function TargetName(AContext: TAtlasDesignerContext; AComponent, ARoot: TComponent): string;
begin
  Result := '';
  if AComponent = nil then
  begin
    Exit;
  end;
  // Aus einem eingebetteten Frame: mit dem Namen des Frames davor.
  if (AComponent <> ARoot) and (AComponent.Owner <> ARoot) and (AComponent.Owner <> nil) then
  begin
    Exit(AContext.Model.StructureModel.QualifiedName(AComponent.Name, AComponent.Owner.Name, True));
  end;
  Result := AComponent.Name;
end;

/// <summary>Veröffentlichte Eigenschaften vom Typ einer Komponente, ohne Unterkomponenten (EditLabel …); die
/// Eigenschaften je Klasse aus AProps.</summary>
function RefsOf(AContext: TAtlasDesignerContext; AComponent, ARoot: TComponent;
  AProps: TAtlasDesignerClassProps): TArray<TAtlasStructureRef>;
var
  mRefs: TArray<TAtlasComponentRef>;
  mIndex: Integer;
begin
  Result := nil;
  mRefs := AProps.Referenced(AComponent);
  SetLength(Result, Length(mRefs));
  for mIndex := 0 to High(mRefs) do
  begin
    Result[mIndex] := TAtlasStructureRef.Create(mRefs[mIndex].Name, TargetName(AContext, mRefs[mIndex].Target, ARoot));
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

/// <summary>Setzt das schwebende Fenster AForm an den rechten Rand des Editorfensters; ein angedocktes bleibt.
/// </summary>
procedure PlaceBesideEditor(AForm: TCustomForm);
var
  mEditors: INTAEditorServices;
  mEdit: TRect;
  mWidth: Integer;
begin
  if (AForm = nil) or (AForm.Parent <> nil) then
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
  mWidth := (cWindowWidth * AForm.CurrentPPI + cBasePpi div 2) div cBasePpi;
  // Danach dockt man es wie jedes Fenster der IDE an.
  AForm.SetBounds(mEdit.Right - mWidth, mEdit.Top, mWidth, mEdit.Height);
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

/// <summary>Kennung des Formulars im Designer für TAtlasDesignerChangePoll; leer ohne.</summary>
function DesignerRootKey: string;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
begin
  Result := '';
  if TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Result := TPathKeys.KeyOf(mEditor.FileName) + #0 + mRoot.Name;
  end;
end;

/// <summary>Komponente AName wie mit Doppelklick im Designer öffnen (Standardbefehl ihres Editors).</summary>
procedure OpenComponent(const AName: string);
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

{ TAtlasIdeStructure }

constructor TAtlasIdeStructure.Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>;
  APulse: TAtlasDesignerPulse);
begin
  inherited Create;
  FContext := AContext;
  FPulse := APulse;
  FPulse.Beat.OnTick := Follow;
  FPulse.Beat.OnSwitchedOff := Rest;
  FOnMessage := AOnMessage;
  FHide := TAtlasIdeStructureHide.Create(AContext, AOnMessage);
  FPalette := TAtlasPaletteImages.Create(AContext);
  FMenu := TPopupMenu.Create(nil);
  // Vor dem Laden des Desktops anmelden, sonst verliert das angedockte Fenster seinen Platz.
  EnsureHost;
end;

destructor TAtlasIdeStructure.Destroy;
var
  mFrame: TAtlasStructureFrame;
begin
  FPulse.Enabled := False;
  CloseWindow;
  FPulse.Enabled := False;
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
  FreeAndNil(FDock);
  FPulse.Free;
  FMenu.Free;
  FPalette.Free;
  FHide.Free;
  inherited Destroy;
end;

function TAtlasIdeStructure.Frame: TAtlasStructureFrame;
begin
  Result := nil;
  if (FDock <> nil) and (FDock.Frame is TAtlasStructureFrame) then
  begin
    Result := TAtlasStructureFrame(FDock.Frame);
  end;
end;

procedure TAtlasIdeStructure.EnsureHost;
begin
  if FDock <> nil then
  begin
    Exit;
  end;
  FDock := TAtlasFrameDock.Create('AtlasStructure',
    function: string
    begin
      Result := TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.StCaption);
    end, TAtlasStructureFrame,
    procedure(AFrame: TCustomFrame)
    begin
      FrameArrived(AFrame);
    end);
end;

procedure TAtlasIdeStructure.FrameArrived(AFrame: TCustomFrame);
begin
  // Der Frame kann schon beim Anmelden kommen, bevor FDock steht: nicht über Frame gehen.
  Wire(TAtlasStructureFrame(AFrame));
  FSignature := '';
  FPulse.Reset;
  // Vom Desktop verdeckt angelegt (Reiter im Hintergrund): Der erste Takt legt sich schlafen, OnPainted weckt.
  FPulse.Enabled := True;
end;

function TAtlasIdeStructure.Open: Boolean;
var
  mCreated: Boolean;
begin
  EnsureHost;
  Result := FDock.Show(mCreated) and (Frame <> nil);
  if not Result then
  begin
    Exit;
  end;
  if mCreated then
  begin
    PlaceBesideEditor(FDock.Form);
  end;
  Wire(Frame);
  FSignature := '';
  FPulse.Reset;
  Fill(True);
end;

procedure TAtlasIdeStructure.CloseWindow;
begin
  SetOpen(False);
  // Jeder Takt der Leiste kommt hierher, solange die Struktur aus ist: Ein ausstehendes Einblenden der Symbole braucht
  // den Zeitgeber noch.
  FPulse.Enabled := (FHide <> nil) and FHide.Pending;
  if IsShown then
  begin
    FDock.Hide;
  end;
end;

procedure TAtlasIdeStructure.SetOpen(AOpen: Boolean);
begin
  FOpen := AOpen;
  // Ohne FHide: Abbau nach einem gescheiterten Konstruktor.
  if FHide = nil then
  begin
    Exit;
  end;
  FHide.Want(AOpen and TAtlasDesignerSettings.Current.DesignerStructureHideOnForm);
  if FHide.Pending then
  begin
    FPulse.Enabled := True;
  end;
end;

procedure TAtlasIdeStructure.Wire(AFrame: TAtlasStructureFrame);
begin
  AFrame.Logic := FContext;
  AFrame.Images := FPalette.Images;
  AFrame.OnSelect :=
    procedure(AName: string)
    begin
      SelectName(AName);
    end;
  AFrame.OnOpen :=
    procedure(AName: string)
    begin
      OpenComponent(AName);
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
      Result := TAtlasIdeReparent.CanMove(FContext, AName, ATarget);
    end;
  AFrame.Drops.OnMove :=
    procedure(AName, ATarget: string)
    begin
      TAtlasGuard.Run(TAtlasFeature.DesignerBar,
        procedure
        begin
          TAtlasIdeReparent.MoveOnce(FContext, FOnMessage, AName, ATarget);
        end);
      Fill(True);
    end;
  AFrame.OnChanged :=
    procedure(AFilter: string; AByKind: Boolean)
    begin
      FView.Filter := AFilter;
      FView.ByKind := AByKind;
      Fill(True);
    end;
  AFrame.OnPainted :=
    procedure
    begin
      Painted;
    end;
end;

procedure TAtlasIdeStructure.Follow;
begin
  if not TAtlasFrameDock.IsShown(FDock) then
  begin
    // Nicht zu sehen: ruhen, bis der Baum wieder gezeichnet wird. Nur eine versteckte Form ist geschlossen (X,
    // Desktop-Wechsel); ein Reiter im Hintergrund oder eine eingeklappte Leiste bleibt offen. Ein vorgemerktes
    // Ein- oder Ausblenden hält den Takt wach.
    SetOpen((FDock <> nil) and (FDock.Form <> nil) and FDock.Form.Visible);
    FHide.Apply(False);
    FPulse.Enabled := FHide.Pending;
    Exit;
  end;
  SetOpen(True);
  FHide.Apply(False);
  if FPulse.Due(DesignerRootKey, cFullMs) then
  begin
    FillTree(False);
  end;
  SyncSelection;
end;

procedure TAtlasIdeStructure.Rest;
begin
  SetOpen(False);
  FHide.Apply(False);
  FPulse.Enabled := FHide.Pending or IsShown;
end;

procedure TAtlasIdeStructure.Painted;
begin
  FPulse.Enabled := True;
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
        Result[mCount].Parent := TargetName(FContext, TControl(mComponent).Parent, ARoot);
      end;
      Result[mCount].Position := PositionOf(FContext, mComponent);
      Result[mCount].Refs := RefsOf(FContext, mComponent, ARoot, mProps);
      FPalette.Remember(mComponent.ClassType);
      Inc(mCount);
    end;
    SetLength(Result, mCount);
  finally
    mProps.Free;
  end;
end;

procedure TAtlasIdeStructure.Fill(AForce: Boolean);
begin
  FPulse.Beat.Run(
    procedure
    begin
      FillTree(AForce);
    end);
end;

procedure TAtlasIdeStructure.FillTree(AForce: Boolean);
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
    mSignature := FContext.Model.StructureModel.Signature(mItems, mRoot.Name);
    mRootName := mRoot.Name;
  end;
  if not AForce and (mSignature = FSignature) then
  begin
    Exit;
  end;
  FSignature := mSignature;
  FMarked := '';
  mFrame.ShowNodes(FContext.Model.Structure.Nodes(mItems, mRootName, FView.ByKind, FView.Filter),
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
  mPoint := FContext.Model.Structure.FreePosition(FContext.Model.StructureModel.Occupied(Items(mRoot)),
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
  mComponent.DesignInfo := FContext.Model.StructureModel.DesignInfoOf(mPoint);
  TAtlasDesignerAccess.DesignerOf(mEditor).Modified;
  FOnMessage(TAtlasDesignerViewStrings.Fmt(TAtlasDesignerViewTextId.StCreated, [mComponent.Name]));
  Fill(True);
  SelectName(mComponent.Name);
end;

function TAtlasIdeStructure.Button(const ASettings: TAtlasDesignerValues): TAtlasDesignerButton;
begin
  if not ASettings.DesignerStructure then
  begin
    CloseWindow;
    Exit(Default(TAtlasDesignerButton));
  end;
  // Die Leiste fragt nach jeder Änderung der Einstellungen: bei offenem Fenster gleich anwenden.
  SetOpen(FOpen);
  Result := TAtlasDesignerButton.Create(cId, TAtlasToolbarIcon.Structure,
    TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.StHint));
  Result.Pressed := IsShown;
end;

procedure TAtlasIdeStructure.Toggle;
begin
  if IsShown then
  begin
    CloseWindow;
  end
  else if Open then
  begin
    SetOpen(True);
    FPulse.Enabled := True;
  end;
end;

procedure TAtlasIdeStructure.Present;
begin
  if IsShown then
  begin
    FDock.Show;
  end
  else
  begin
    Toggle;
  end;
end;

function TAtlasIdeStructure.IsShown: Boolean;
begin
  Result := TAtlasFrameDock.IsShown(FDock);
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
  TAtlasFrameDock.DockIfAny(FDock, ASide);
end;

procedure TAtlasIdeStructure.ApplyTheme;
begin
  TAtlasFrameDock.ThemeIfAny(FDock);
end;

end.
