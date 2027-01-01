/// <summary>Inhalt des Fensters „Atlas-Struktur“ in der VCL: Leiste, Filter und Baum mit Auf- und Zuklappen, Auswahl,
/// Ziehen und Ablegen.</summary>
/// <remarks>
/// Inhalt des Fensters „Atlas-Struktur“ (#609), reine VCL:
///   [+] [−] | [Nach Klasse] [Nach Art]          [x] Bilder
///   [Filter nach Name oder Klasse        ]
///   ▾ Steuerelemente (7)
///     ▾ MainForm: TMainForm
///         CenterPanel: TPanel
///   ▾ Nichtvisuelle Komponenten (6)
///     ▾ TPopupMenu (3)
///       ▸ PopupMenu2
///           ← PopupMenu: SchemaCombo
///   Klick: wählen · Doppelklick: Editor · Rechtsklick: Befehle
/// - Filter und Gruppierung meldet OnChanged (Filtertext, nach Art).
/// - Zeilen aus IAtlasStructure.Nodes; Symbole über Images (setzt die
///   IDE-Seite) und die Funktion an ShowNodes. Bereiche, Gruppen und
///   Steuerelemente sind anfangs offen, die Verknüpfungen einer Komponente
///   zu. Was der Benutzer auf- oder zuklappt, bleibt über ShowNodes hinweg
///   erhalten (nach dem Schlüssel der Zeile).
/// - ShowNodes passt den Baum an, statt ihn zu leeren und neu zu füllen
///   (TAtlasStructurePatch): bleibende Zeilen behalten ihren Knoten, nur
///   gelöschte und neue Zeilen kosten Arbeit. Bei über 1 500 Komponenten war
///   das Neufüllen bei jeder Änderung spürbar.
/// - Symbole erst beim Zeichnen (OnGetImageIndex): Beim Neufüllen kostete das
///   Setzen je Knoten zwei Nachrichten an den Baum, bei vielen Komponenten
///   Sekunden; gezeichnet werden nur die sichtbaren Zeilen.
/// - Neufüllen klappt mit einer Nachricht je offener Elternzeile auf
///   (ExpandQuietly), ohne Rückfragen und Meldungen des Baums: Jede Nachricht
///   läuft durch die Hooks aller Module der IDE.
/// - Befunde (leerer Pflichtverweis, unbenutzt) rot, Verknüpfungen grau.
/// - Klick auf eine Komponente meldet OnSelect mit ihrem Namen, auf eine
///   Verknüpfung mit dem Ziel; Doppelklick OnOpen, Rechtsklick OnMenu (mit
///   Bildschirmpunkt). Ziehen auf den Baum meldet Drops.OnDrop, wenn
///   Drops.OnCanDrop zustimmt (Komponente aus der Palette).
/// - Ziehen eines Steuerelements auf ein anderes im Baum (#2565) meldet
///   Drops.OnMove (gezogenes, Ziel), wenn Drops.OnCanMove zustimmt; sonst
///   zeigt der Mauszeiger das Verbotszeichen. Ohne OnCanMove beginnt kein
///   Ziehen (TAtlasStructureDrops).
/// - OnPainted: Der Baum wird gezeichnet, das Fenster ist also zu sehen (Reiter
///   gewählt, Leiste aufgeklappt, vom Desktop wieder gezeigt). Daran wacht der
///   ruhende Takt der IDE-Seite wieder auf.
/// - Pfeiltasten (#3466): Solange eine Taste zum Wandern gedrückt ist, meldet
///   der Baum kein OnSelect; beim Loslassen (oder wenn der Baum den Fokus
///   verliert) einmal für die Zeile, auf der er steht (TAtlasStructureWalk).</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.StructureFrame;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Buttons,
  Vcl.ComCtrls,
  Vcl.ImgList,
  Atlas.IDE.Designer.Forms.Hosting.Logic,
  Atlas.IDE.Designer.Forms.Contract.Structure;

type
  /// <summary>Ziehen auf den Baum: Komponente aus der Palette und Steuerelement auf einen Container (#2565).
  /// </summary>
  TAtlasStructureDrops = class
  private
    FTree: TTreeView;
    /// <summary>Name des Steuerelements unter einem Punkt im Baum; leer ohne.</summary>
    FControlAt: TFunc<Integer, Integer, string>;
    /// <summary>Name des Steuerelements, das gerade im Baum gezogen wird.</summary>
    FDragName: string;
    FOnCanDrop: TFunc<Boolean>;
    FOnDrop: TProc;
    FOnCanMove: TFunc<string, string, Boolean>;
    FOnMove: TProc<string, string>;
    /// <summary>Linke Maustaste auf einem Steuerelement: Name merken, Ziehen erst nach Bewegung.</summary>
    procedure TreeMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
  public
    /// <summary>Hängt sich an OnMouseDown von ATree; AControlAt nennt das Steuerelement unter einem Punkt im Baum.
    /// </summary>
    constructor Create(ATree: TTreeView; const AControlAt: TFunc<Integer, Integer, string>);
    destructor Destroy; override;
    /// <summary>Darf ASource an AX, AY abgelegt werden?</summary>
    function Accepts(ASource: TObject; AX, AY: Integer): Boolean;
    /// <summary>ASource an AX, AY abgelegt: ein Steuerelement aus dem Baum meldet OnMove (gezogenes, Ziel), sonst
    /// OnDrop.</summary>
    procedure Dropped(ASource: TObject; AX, AY: Integer);
    /// <summary>Alle Rückrufe lösen.</summary>
    procedure Clear;
    /// <summary>Komponente aus der Palette: ablegen erlaubt?</summary>
    property OnCanDrop: TFunc<Boolean> read FOnCanDrop write FOnCanDrop;
    /// <summary>Komponente aus der Palette abgelegt.</summary>
    property OnDrop: TProc read FOnDrop write FOnDrop;
    /// <summary>Steuerelement (erstes Argument) auf ein anderes ziehen: erlaubt?</summary>
    property OnCanMove: TFunc<string, string, Boolean> read FOnCanMove write FOnCanMove;
    /// <summary>Steuerelement (erstes Argument) auf ein anderes (zweites) gezogen.</summary>
    property OnMove: TProc<string, string> read FOnMove write FOnMove;
  end;

  /// <summary>Hält die Auswahl beim Wandern mit gedrückter Taste zurück (#3466): Changed merkt sich den Namen,
  /// solange eine Taste zum Wandern unten ist; KeyUp bzw. Flush melden ihn einmal über OnSelect.</summary>
  TAtlasStructureWalk = class
  private
    FTree: TTreeView;
    /// <summary>Name der Komponente einer Zeile; leer, wenn sie nichts auswählt (oder der Baum gerade
    /// gefüllt wird).</summary>
    FNameOf: TFunc<TTreeNode, string>;
    FHeld: Boolean;
    FPending: string;
    FOnSelect: TProc<string>;
    /// <summary>Zeile gewählt: meldet OnSelect sofort oder hält die Auswahl beim Wandern zurück.</summary>
    procedure TreeChange(Sender: TObject; Node: TTreeNode);
    /// <summary>Taste im Baum gedrückt (KeyDown).</summary>
    procedure TreeKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Taste im Baum losgelassen (KeyUp).</summary>
    procedure TreeKeyUp(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Der Baum verliert den Fokus: zurückgehaltene Auswahl melden (Flush).</summary>
    procedure TreeExit(Sender: TObject);
  public
    /// <summary>Hängt sich an OnChange, OnKeyDown, OnKeyUp und OnExit von ATree (nil: nur die Methoden).
    /// </summary>
    constructor Create(ATree: TTreeView; const ANameOf: TFunc<TTreeNode, string>);
    destructor Destroy; override;
    /// <summary>Taste zum Wandern (Pfeile, Pos1, Ende, Bild auf/ab)?</summary>
    class function IsWalkKey(AKey: Word): Boolean; static;
    /// <summary>Taste AKey gedrückt; eine Taste zum Wandern hält die Auswahl zurück.</summary>
    procedure KeyDown(AKey: Word);
    /// <summary>Taste AKey losgelassen; eine Taste zum Wandern meldet die zurückgehaltene Auswahl.</summary>
    procedure KeyUp(AKey: Word);
    /// <summary>Zeile AName gewählt; True: zurückgehalten, bis die Taste losgelassen wird.</summary>
    function Changed(const AName: string): Boolean;
    /// <summary>Zurückgehaltene Auswahl jetzt melden (Fokus verloren).</summary>
    procedure Flush;
    /// <summary>Gewählte Zeile (Name der Komponente), beim Wandern erst nach dem Loslassen.</summary>
    property OnSelect: TProc<string> read FOnSelect write FOnSelect;
  end;

  /// <summary>Zeilen im Baum: auf- oder zugeklappt je Schlüssel (bleibt über ShowNodes hinweg) und der Knoten je
  /// Zeile. Node liefert ihn ohne Nachrichten an den Baum (GetNext kostet je Knoten mehrere); hat der Baum einen
  /// Knoten gelöscht (OnDeletion) oder sein Fenster neu angelegt (anderes Handle), geht Node einmal durch den Baum.
  /// Beim Neuanlegen gibt die VCL alle Knoten frei, ohne OnDeletion zu melden (TTreeNode.Destroy, csRecreating).
  /// </summary>
  TAtlasStructureRows = class
  private
    FTree: TTreeView;
    FOpen: TDictionary<string, Boolean>;
    FNodes: TArray<TTreeNode>;
    /// <summary>Fenster des Baums, zu dem FNodes gehört.</summary>
    FNodesWindow: THandle;
    /// <summary>Der Baum hat einen Knoten gelöscht: Node geht beim nächsten Mal durch den Baum.</summary>
    procedure TreeDeletion(Sender: TObject; Node: TTreeNode);
  public
    /// <summary>Hängt sich an OnDeletion von ATree.</summary>
    constructor Create(ATree: TTreeView);
    destructor Destroy; override;
    /// <summary>Soll die Zeile offen sein: wie zuletzt vom Benutzer gesetzt, sonst DefaultOpen.</summary>
    function IsOpen(const ANode: TAtlasStructureNode): Boolean;
    /// <summary>Der Benutzer hat die Zeile mit dem Schlüssel AKey auf- (AOpen) oder zugeklappt.</summary>
    procedure Toggled(const AKey: string; AOpen: Boolean);
    /// <summary>Knoten je Zeile nach dem Füllen bzw. Anpassen des Baums.</summary>
    procedure Assign(const ANodes: TArray<TTreeNode>);
    /// <summary>Knoten der Zeile AIndex (Data) von ACount Zeilen; nil ohne.</summary>
    function Node(AIndex, ACount: Integer): TTreeNode;
  end;

  TAtlasStructureFrame = class(TFrame)
  private type
    /// <summary>Steuerelemente der oberen Zeile.</summary>
    TBar = record
      ByKind: TSpeedButton;
      ShowImages: TCheckBox;
      Filter: TEdit;
    end;

    /// <summary>Rückrufe an die IDE-Seite.</summary>
    TEvents = record
      OnSelect: TProc<string>;
      OnOpen: TProc<string>;
      OnMenu: TProc<string, TPoint>;
      OnChanged: TProc<string, Boolean>;
      OnPainted: TProc;
      /// <summary>Symbol je Zeile aus ShowNodes, gefragt beim Zeichnen.</summary>
      ImageIndex: TFunc<TAtlasStructureNode, Integer>;
    end;
  private
    FLogic: TAtlasDesignerLogic;
    FBar: TBar;
    FTree: TTreeView;
    FImages: TCustomImageList;
    FNodes: TArray<TAtlasStructureNode>;
    FRows: TAtlasStructureRows;
    FUpdating: Boolean;
    FEvents: TEvents;
    FDrops: TAtlasStructureDrops;
    FWalk: TAtlasStructureWalk;
    /// <summary>Zeile in FNodes zum Knoten ATreeNode (Data); -1 ohne.</summary>
    function NodeOf(ATreeNode: TTreeNode): Integer;
    /// <summary>Name der Komponente bzw. des Ziels einer Verknüpfung; '' bei Bereichen und Gruppen.</summary>
    function NameOf(ATreeNode: TTreeNode): string;
    /// <summary>Bildliste setzen (mit Freigabemeldung); im Baum nur, solange „Bilder“ angehakt ist.</summary>
    procedure SetImages(AImages: TCustomImageList);
    /// <summary>Baum anlegen und seine Ereignisse verdrahten.</summary>
    procedure CreateTree;
    /// <summary>Knoten mit Kindern so auf- oder zuklappen, wie es FRows für seine Zeile vorgibt.</summary>
    procedure RestoreOpenOf(ATreeNode: TTreeNode);
    procedure FillAll(const ANodes: TArray<TAtlasStructureNode>);
    /// <summary>Filter oder Gruppierung geändert: meldet OnChanged.</summary>
    procedure Changed(Sender: TObject);
    /// <summary>Knopf [+] (Tag 1) klappt alle Zeilen auf, [−] alle zu.</summary>
    procedure ExpandClick(Sender: TObject);
    /// <summary>Häkchen „Bilder“: Symbole im Baum zeigen oder ausblenden.</summary>
    procedure ImagesClick(Sender: TObject);
    /// <summary>Der Benutzer hat eine Zeile auf- oder zugeklappt: in FRows merken (nicht beim Füllen).</summary>
    procedure TreeToggled(Sender: TObject; Node: TTreeNode);
    /// <summary>Symbol einer Zeile erst, wenn der Baum sie zeichnet.</summary>
    procedure TreeGetImage(Sender: TObject; Node: TTreeNode);
    /// <summary>Doppelklick: meldet OnOpen für die gewählte Komponente.</summary>
    procedure TreeDblClick(Sender: TObject);
    /// <summary>Rechtsklick oder Menütaste: meldet OnMenu mit Name und Bildschirmpunkt; auf leerer Fläche bleibt das
    /// Menü des Andockfensters.</summary>
    procedure TreeContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
    /// <summary>Farben einer Zeile über den Stil: Befunde rot, Verknüpfungen grau.</summary>
    procedure TreeCustomDraw(Sender: TCustomTreeView; Node: TTreeNode; State: TCustomDrawState;
      var DefaultDraw: Boolean);
    /// <summary>Der Baum wird gezeichnet: meldet OnPainted.</summary>
    procedure TreePaint(Sender: TCustomTreeView; const ARect: TRect; var DefaultDraw: Boolean);
    /// <summary>Ziehen über dem Baum: erlaubt, wenn Drops zustimmt.</summary>
    procedure TreeDragOver(Sender, Source: TObject; X, Y: Integer; State: TDragState; var Accept: Boolean);
    /// <summary>Abgelegt im Baum: an Drops weitergeben.</summary>
    procedure TreeDragDrop(Sender, Source: TObject; X, Y: Integer);
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Zeilen zeigen; AImageIndex liefert das Symbol je Zeile (-1 ohne), auch später beim Zeichnen.
    /// </summary>
    procedure ShowNodes(const ANodes: TArray<TAtlasStructureNode>;
      const AImageIndex: TFunc<TAtlasStructureNode, Integer>);
    /// <summary>Markiert die Komponente AName ohne OnSelect; '' hebt die Markierung auf.</summary>
    procedure MarkName(const AName: string);
    /// <summary>Logik des Features; setzt das Werkzeug, sobald es den Frame bekommt.</summary>
    property Logic: TAtlasDesignerLogic read FLogic write FLogic;
    /// <summary>Symbole der Zeilen; setzt die IDE-Seite.</summary>
    property Images: TCustomImageList read FImages write SetImages;
    /// <summary>Klick auf eine Komponente (ihr Name) oder eine Verknüpfung (das Ziel).</summary>
    property OnSelect: TProc<string> read FEvents.OnSelect write FEvents.OnSelect;
    /// <summary>Doppelklick auf eine Zeile (Name der Komponente).</summary>
    property OnOpen: TProc<string> read FEvents.OnOpen write FEvents.OnOpen;
    /// <summary>Rechtsklick auf eine Zeile (Name der Komponente, Bildschirmpunkt).</summary>
    property OnMenu: TProc<string, TPoint> read FEvents.OnMenu write FEvents.OnMenu;
    /// <summary>Ziehen auf den Baum (Palette, Steuerelemente umhängen).</summary>
    property Drops: TAtlasStructureDrops read FDrops;
    /// <summary>Filter oder Gruppierung geändert (Filtertext, nach Art statt Klasse): neu füllen.</summary>
    property OnChanged: TProc<string, Boolean> read FEvents.OnChanged write FEvents.OnChanged;
    /// <summary>Der Baum wird gezeichnet, ist also zu sehen; bei jedem Zeichnen, auch ohne Änderung.</summary>
    property OnPainted: TProc read FEvents.OnPainted write FEvents.OnPainted;
  end;

implementation

uses
  Atlas.Vcl.Controls.FilterBar,
  Winapi.Windows,
  Winapi.CommCtrl,
  Vcl.Graphics,
  Atlas.Plugin.Style.Signal,
  Atlas.Plugin.Diagnostics.Hangs,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Designer.Forms.Hosting.ViewTexts,
  Atlas.Vcl.Forms.Dialog,
  Atlas.Vcl.Controls.BarCustomizer;

{$R *.dfm}

const
  cBasePpi = 96;
  cBarHeight = 30;
  /// <summary>Rand der Leiste über und unter den Knöpfen (zusammen), logische Pixel.</summary>
  cBarPadding = 6;
  /// <summary>Breite des Kästchens eines Häkchens samt Abstand zum Text, logische Pixel.</summary>
  cCheckBox = 24;
  cSmallButton = 26;
  cWideButton = 84;
  cGroupTexts: array[TAtlasStructureKind] of TAtlasDesignerViewTextId = (TAtlasDesignerViewTextId.StGroupData,
    TAtlasDesignerViewTextId.StGroupActions, TAtlasDesignerViewTextId.StGroupDialogs,
    TAtlasDesignerViewTextId.StGroupImages, TAtlasDesignerViewTextId.StGroupOther);
  cArrows: array[Boolean] of string = ('→', '←');
  cCountFormat = '%s (%d)';
  cLinkFormat = '%s %s: %s';
  cItemFormat = '%s: %s';
  cUnusedFormat = '%s – %s';

{ Hilfen }

function NewButton(ABar: TFlowPanel; const ACaption, AHint: string; AWidth: Integer): TSpeedButton;
begin
  Result := TSpeedButton.Create(ABar.Owner);
  Result.Parent := ABar;
  Result.AlignWithMargins := True;
  Result.Width := MulDiv(AWidth, ABar.CurrentPPI, cBasePpi);
  Result.Height := MulDiv(cBarHeight - cBarPadding, ABar.CurrentPPI, cBasePpi);
  Result.Flat := True;
  Result.Caption := ACaption;
  Result.Hint := AHint;
  Result.ShowHint := AHint <> '';
end;

function CountText(AId: TAtlasDesignerViewTextId; ACount: Integer): string;
begin
  Result := Format(cCountFormat, [TAtlasDesignerViewStrings.Text(AId), ACount]);
end;

function TextOf(const ANode: TAtlasStructureNode): string;
begin
  case ANode.Kind of
    TAtlasStructureNodeKind.Controls:
      Result := CountText(TAtlasDesignerViewTextId.StControls, ANode.Count);
    TAtlasStructureNodeKind.NonVisual:
      Result := CountText(TAtlasDesignerViewTextId.StNonVisual, ANode.Count);
    TAtlasStructureNodeKind.Group:
      if ANode.ClassName <> '' then
      begin
        Result := Format(cCountFormat, [ANode.ClassName, ANode.Count]);
      end
      else
      begin
        Result := CountText(cGroupTexts[ANode.StructureKind], ANode.Count);
      end;
    TAtlasStructureNodeKind.Link:
      if ANode.Finding = TAtlasStructureFinding.Empty then
      begin
        Result := Format(cLinkFormat, [cArrows[ANode.Incoming], ANode.Prop,
          TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.StEmpty)]);
      end
      else
      begin
        Result := Format(cLinkFormat, [cArrows[ANode.Incoming], ANode.Prop, ANode.Name]);
      end;
  else
    Result := Format(cItemFormat, [ANode.Name, ANode.ClassName]);
    if ANode.Finding = TAtlasStructureFinding.Unused then
    begin
      Result := Format(cUnusedFormat, [Result, TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.StUnused)]);
    end;
  end;
end;

/// <summary>Hinweiszeile unten: Klick, Doppelklick, Rechtsklick.</summary>
function AddStatus(AFrame: TFrame): TLabel;
begin
  Result := TLabel.Create(AFrame);
  Result.Parent := AFrame;
  Result.Align := alBottom;
  Result.AlignWithMargins := True;
  Result.Caption := TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.StStatus);
end;

/// <summary>Verknüpfungen einer Komponente sind anfangs zu, alles andere offen.</summary>
function DefaultOpen(const ANode: TAtlasStructureNode): Boolean;
begin
  Result := ANode.Kind <> TAtlasStructureNodeKind.Component;
end;

procedure SetNodeImage(ATreeNode: TTreeNode; const ANode: TAtlasStructureNode;
  const AImageIndex: TFunc<TAtlasStructureNode, Integer>);
var
  mImage: Integer;
begin
  mImage := -1;
  if Assigned(AImageIndex) then
  begin
    mImage := AImageIndex(ANode);
  end;
  if ATreeNode.ImageIndex <> mImage then
  begin
    ATreeNode.ImageIndex := mImage;
  end;
  if ATreeNode.SelectedIndex <> mImage then
  begin
    ATreeNode.SelectedIndex := mImage;
  end;
end;

/// <summary>Frisch eingefügten Knoten mit Kindern aufklappen, ohne dass der Baum meldet: TVM_SETITEM mit TVIS_EXPANDED
/// ist eine Nachricht. TTreeNode.Expanded fragt dagegen Kinder und Zustand ab und schickt TVM_EXPAND, worauf der Baum
/// TVN_ITEMEXPANDING und TVN_ITEMEXPANDED an den Frame meldet und die VCL beide als CN_NOTIFY zurückreicht. Jede
/// Nachricht im Hauptthread läuft durch die Hooks aller geladenen Module (WH_CALLWNDPROC); bei tausenden Zeilen
/// waren das Sekunden („Atlas-Struktur: Aufklappen“ 5,4 s). Die Meldungen braucht hier niemand (FUpdating).</summary>
procedure ExpandQuietly(ATreeNode: TTreeNode);
var
  mItem: TTVItem;
begin
  mItem := Default(TTVItem);
  mItem.mask := TVIF_STATE;
  mItem.hItem := ATreeNode.ItemId;
  mItem.stateMask := TVIS_EXPANDED;
  mItem.state := TVIS_EXPANDED;
  TreeView_SetItem(ATreeNode.Handle, mItem);
end;

/// <summary>Die ersten ACount Knoten in Baumreihenfolge (Reihenfolge der Zeilen). Über GetNext statt
/// Items[Index], das bei tausenden Zeilen quadratisch wird.</summary>
function NodesInOrder(AItems: TTreeNodes; ACount: Integer): TArray<TTreeNode>;
var
  mNode: TTreeNode;
  mCount: Integer;
begin
  Result := nil;
  SetLength(Result, ACount);
  mCount := 0;
  mNode := AItems.GetFirstNode;
  while (mNode <> nil) and (mCount < ACount) do
  begin
    Result[mCount] := mNode;
    Inc(mCount);
    mNode := mNode.GetNext;
  end;
end;

/// <summary>Neue Zeile AIndex einfügen: vor ihr bleibendes Geschwister (dessen Knoten steht in AOld), sonst als
/// letztes Kind der Elternzeile bzw. ganz unten.</summary>
function InsertRow(AItems: TTreeNodes; const APatch: TAtlasStructurePatch; const AOld, ANew: TArray<TTreeNode>;
  AIndex: Integer; const AText: string): TTreeNode;
var
  mData: Pointer;
begin
  mData := Pointer(NativeInt(AIndex));
  if APatch.Before[AIndex] >= 0 then
  begin
    Result := AItems.InsertObject(AOld[APatch.OldIndex[APatch.Before[AIndex]]], AText, mData);
  end
  else if APatch.Parents[AIndex] >= 0 then
  begin
    Result := AItems.AddChildObject(ANew[APatch.Parents[AIndex]], AText, mData);
  end
  else
  begin
    Result := AItems.AddObject(nil, AText, mData);
  end;
end;

/// <summary>Baum mit AOldCount Zeilen nach APatch auf ANodes bringen; Ergebnis: Knoten je neue Zeile.</summary>
function PatchTree(AItems: TTreeNodes; AOldCount: Integer; const ANodes: TArray<TAtlasStructureNode>;
  const APatch: TAtlasStructurePatch; const AImageIndex: TFunc<TAtlasStructureNode, Integer>): TArray<TTreeNode>;
var
  mOld: TArray<TTreeNode>;
  mNode: TTreeNode;
  mIndex: Integer;
  mText: string;
begin
  mOld := NodesInOrder(AItems, AOldCount);
  // Gelöschte Zeilen samt Kindern; deren Einträge in mOld werden danach nicht mehr gelesen.
  for mIndex := High(APatch.Deletes) downto 0 do
  begin
    mOld[APatch.Deletes[mIndex]].Delete;
  end;
  Result := nil;
  SetLength(Result, Length(ANodes));
  for mIndex := 0 to High(ANodes) do
  begin
    mText := TextOf(ANodes[mIndex]);
    if APatch.OldIndex[mIndex] < 0 then
    begin
      mNode := InsertRow(AItems, APatch, mOld, Result, mIndex, mText);
    end
    else
    begin
      mNode := mOld[APatch.OldIndex[mIndex]];
      // Zahl in der Überschrift („TPopupMenu (3)“) oder Befund kann sich geändert haben.
      if mNode.Text <> mText then
      begin
        mNode.Text := mText;
      end;
      mNode.Data := Pointer(NativeInt(mIndex));
    end;
    SetNodeImage(mNode, ANodes[mIndex], AImageIndex);
    Result[mIndex] := mNode;
  end;
end;

/// <summary>Knoten, deren Auf- und Zuklappen neu zu setzen ist: neue Zeilen und ihre Elternzeilen (bekam eine
/// das erste Kind, ist sie sonst zu).</summary>
function AddedAndParents(const ANew: TArray<TTreeNode>; const APatch: TAtlasStructurePatch): TArray<TTreeNode>;
var
  mIndex, mCount: Integer;
begin
  Result := nil;
  SetLength(Result, 2 * Length(ANew));
  mCount := 0;
  for mIndex := 0 to High(ANew) do
  begin
    if APatch.OldIndex[mIndex] < 0 then
    begin
      if APatch.Parents[mIndex] >= 0 then
      begin
        Result[mCount] := ANew[APatch.Parents[mIndex]];
        Inc(mCount);
      end;
      Result[mCount] := ANew[mIndex];
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

{ TAtlasStructureWalk }

constructor TAtlasStructureWalk.Create(ATree: TTreeView; const ANameOf: TFunc<TTreeNode, string>);
begin
  inherited Create;
  FTree := ATree;
  FNameOf := ANameOf;
  if FTree <> nil then
  begin
    FTree.OnChange := TreeChange;
    FTree.OnKeyDown := TreeKeyDown;
    FTree.OnKeyUp := TreeKeyUp;
    FTree.OnExit := TreeExit;
  end;
end;

destructor TAtlasStructureWalk.Destroy;
begin
  if FTree <> nil then
  begin
    FTree.OnChange := nil;
    FTree.OnKeyDown := nil;
    FTree.OnKeyUp := nil;
    FTree.OnExit := nil;
  end;
  FOnSelect := nil;
  FNameOf := nil;
  inherited Destroy;
end;

procedure TAtlasStructureWalk.TreeChange(Sender: TObject; Node: TTreeNode);
var
  mName: string;
begin
  mName := FNameOf(Node);
  if (mName <> '') and not Changed(mName) and Assigned(FOnSelect) then
  begin
    FOnSelect(mName);
  end;
end;

procedure TAtlasStructureWalk.TreeKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  KeyDown(Key);
end;

procedure TAtlasStructureWalk.TreeKeyUp(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  KeyUp(Key);
end;

procedure TAtlasStructureWalk.TreeExit(Sender: TObject);
begin
  Flush;
end;

class function TAtlasStructureWalk.IsWalkKey(AKey: Word): Boolean;
begin
  Result := (AKey = VK_UP) or (AKey = VK_DOWN) or (AKey = VK_LEFT) or (AKey = VK_RIGHT) or (AKey = VK_HOME) or
    (AKey = VK_END) or (AKey = VK_PRIOR) or (AKey = VK_NEXT);
end;

procedure TAtlasStructureWalk.KeyDown(AKey: Word);
begin
  if IsWalkKey(AKey) then
  begin
    FHeld := True;
  end;
end;

procedure TAtlasStructureWalk.KeyUp(AKey: Word);
begin
  if IsWalkKey(AKey) then
  begin
    Flush;
  end;
end;

function TAtlasStructureWalk.Changed(const AName: string): Boolean;
begin
  Result := FHeld;
  if Result then
  begin
    FPending := AName;
  end;
end;

procedure TAtlasStructureWalk.Flush;
var
  mName: string;
begin
  mName := FPending;
  FHeld := False;
  FPending := '';
  if (mName <> '') and Assigned(FOnSelect) then
  begin
    FOnSelect(mName);
  end;
end;

{ TAtlasStructureDrops }

constructor TAtlasStructureDrops.Create(ATree: TTreeView; const AControlAt: TFunc<Integer, Integer, string>);
begin
  inherited Create;
  FTree := ATree;
  FControlAt := AControlAt;
  FTree.OnMouseDown := TreeMouseDown;
end;

destructor TAtlasStructureDrops.Destroy;
begin
  FTree.OnMouseDown := nil;
  Clear;
  inherited Destroy;
end;

procedure TAtlasStructureDrops.Clear;
begin
  FOnCanDrop := nil;
  FOnDrop := nil;
  FOnCanMove := nil;
  FOnMove := nil;
  FDragName := '';
end;

procedure TAtlasStructureDrops.TreeMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
begin
  FDragName := '';
  if (Button = mbLeft) and Assigned(FOnCanMove) and (FControlAt(X, Y) <> '') then
  begin
    FDragName := FControlAt(X, Y);
    // Erst nach einigen Pixeln Bewegung: Ein Klick wählt weiter nur aus.
    FTree.BeginDrag(False);
  end;
end;

function TAtlasStructureDrops.Accepts(ASource: TObject; AX, AY: Integer): Boolean;
begin
  if ASource = FTree then
  begin
    Result := (FDragName <> '') and (FControlAt(AX, AY) <> '') and Assigned(FOnCanMove) and
      FOnCanMove(FDragName, FControlAt(AX, AY));
  end
  else
  begin
    Result := (ASource <> nil) and Assigned(FOnCanDrop) and FOnCanDrop();
  end;
end;

procedure TAtlasStructureDrops.Dropped(ASource: TObject; AX, AY: Integer);
var
  mName, mTarget: string;
begin
  if ASource = FTree then
  begin
    mName := FDragName;
    mTarget := FControlAt(AX, AY);
    FDragName := '';
    if (mName <> '') and (mTarget <> '') and Assigned(FOnMove) then
    begin
      FOnMove(mName, mTarget);
    end;
  end
  else if Assigned(FOnDrop) then
  begin
    FOnDrop();
  end;
end;

{ TAtlasStructureRows }

constructor TAtlasStructureRows.Create(ATree: TTreeView);
begin
  inherited Create;
  FTree := ATree;
  FOpen := TDictionary<string, Boolean>.Create;
  FTree.OnDeletion := TreeDeletion;
end;

destructor TAtlasStructureRows.Destroy;
begin
  FTree.OnDeletion := nil;
  FOpen.Free;
  FNodes := nil;
  inherited Destroy;
end;

procedure TAtlasStructureRows.TreeDeletion(Sender: TObject; Node: TTreeNode);
begin
  FNodes := nil;
end;

function TAtlasStructureRows.IsOpen(const ANode: TAtlasStructureNode): Boolean;
var
  mOpen: Boolean;
begin
  if FOpen.TryGetValue(ANode.Key, mOpen) then
  begin
    Result := mOpen;
  end
  else
  begin
    Result := DefaultOpen(ANode);
  end;
end;

procedure TAtlasStructureRows.Toggled(const AKey: string; AOpen: Boolean);
begin
  FOpen.AddOrSetValue(AKey, AOpen);
end;

procedure TAtlasStructureRows.Assign(const ANodes: TArray<TTreeNode>);
begin
  FNodes := ANodes;
  FNodesWindow := FTree.Handle;
end;

function TAtlasStructureRows.Node(AIndex, ACount: Integer): TTreeNode;
begin
  Result := nil;
  if (AIndex < 0) or (AIndex >= ACount) then
  begin
    Exit;
  end;
  // Handle legt das Fenster bei Bedarf an; nach einem Neuanlegen sind die gemerkten Knoten freigegeben. Einmal neu
  // holen und merken, sonst ginge jedes Markieren bis zum nächsten Füllen durch den ganzen Baum.
  if (Length(FNodes) <> ACount) or (FTree.Handle <> FNodesWindow) then
  begin
    Assign(NodesInOrder(FTree.Items, ACount));
  end;
  Result := FNodes[AIndex];
end;

{ TAtlasStructureFrame }

/// <summary>Leiste anpassen (#3546): Knöpfe der Leiste, Filterfeld und Hinweiszeile; der Baum hat das Menü der
/// IDE, der Weg zurück liegt deshalb auf der Hinweiszeile.</summary>
procedure CustomizeStructureBar(AFrame: TFrame; ABar: TFlowPanel; AFilter: TEdit; AStatus: TLabel);
const
  // Kinder der Leiste in der Reihenfolge des Anlegens.
  cExpand = 0;
  cCollapse = 1;
  cByClass = 2;
  cByKind = 3;
  cImages = 4;
var
  mBars: TAtlasBarCustomizer;
  mFilter: TEdit;
begin
  mBars := TAtlasBarCustomizer.Create(AFrame, 'designer.structure');
  mBars.Add('expandAll', ABar.Controls[cExpand].Hint, [ABar.Controls[cExpand]]);
  mBars.Add('collapseAll', ABar.Controls[cCollapse].Hint, [ABar.Controls[cCollapse]]);
  mBars.EndGroup;
  mBars.Add('grouping', TAtlasBarCustomizer.Text(TAtlasBarTextId.Grouping),
    [ABar.Controls[cByClass], ABar.Controls[cByKind]]);
  mBars.AddControl('images', ABar.Controls[cImages]);
  mFilter := AFilter;
  // Die Filterleiste um das Feld ein- und ausblenden.
  mBars.Add('filter', TAtlasBarCustomizer.Text(TAtlasBarTextId.SearchField), [mFilter.Parent]);
  mBars.SetOnHide('filter',
    procedure
    begin
      mFilter.Text := '';
    end);
  mBars.EndGroup;
  mBars.Add('keys', TAtlasBarCustomizer.Text(TAtlasBarTextId.KeyLine), [AStatus]);
  mBars.AddBars([ABar]);
  mBars.AttachMenu(AStatus);
  mBars.AttachMenu(ABar);
  mBars.Load;
end;

constructor TAtlasStructureFrame.Create(AOwner: TComponent);
var
  mBar: TFlowPanel;
  mButton: TSpeedButton;
  mFilterBar: TAtlasFilterBar;
begin
  inherited Create(AOwner);
  // Der Name aus der DFM stört, wenn mehrere Frames denselben Besitzer haben.
  Name := '';
  // Fließende Leiste: Ist das Fenster schmal, bricht „Bilder“ in eine zweite Zeile um, statt die Knöpfe zu
  // überdecken, wie es alLeft-Knöpfe und ein alRight-Häkchen in einem festen Panel täten.
  mBar := TFlowPanel.Create(Self);
  mBar.Parent := Self;
  mBar.Align := alTop;
  mBar.AutoSize := True;
  mBar.AutoWrap := True;
  mBar.BevelOuter := bvNone;
  mBar.ShowCaption := False;
  mButton := NewButton(mBar, '+', TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.StExpandAll), cSmallButton);
  mButton.Tag := 1;
  mButton.OnClick := ExpandClick;
  mButton := NewButton(mBar, '−', TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.StCollapseAll),
    cSmallButton);
  mButton.OnClick := ExpandClick;
  mButton := NewButton(mBar, TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.StByClass), '', cWideButton);
  mButton.GroupIndex := 1;
  mButton.Down := True;
  mButton.OnClick := Changed;
  FBar.ByKind := NewButton(mBar, TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.StByKind), '', cWideButton);
  FBar.ByKind.GroupIndex := 1;
  FBar.ByKind.OnClick := Changed;
  FBar.ShowImages := TCheckBox.Create(Self);
  FBar.ShowImages.Parent := mBar;
  FBar.ShowImages.AlignWithMargins := True;
  FBar.ShowImages.Caption := TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.StShowImages);
  FBar.ShowImages.Height := MulDiv(cBarHeight - cBarPadding, CurrentPPI, cBasePpi);
  FBar.ShowImages.Width := TAtlasDialog.TextWidth(Font, FBar.ShowImages.Caption) +
    MulDiv(cCheckBox, CurrentPPI, cBasePpi);
  FBar.ShowImages.Checked := True;
  FBar.ShowImages.OnClick := ImagesClick;
  mFilterBar := TAtlasFilterBar.Create(Self);
  mFilterBar.FitToEdit;
  mFilterBar.Top := mBar.Height;
  mFilterBar.Align := alTop;
  mFilterBar.Parent := Self;
  mFilterBar.Delay := 0;
  mFilterBar.OnFilter := Changed;
  FBar.Filter := mFilterBar.Edit;
  FBar.Filter.TextHint := TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.StFilter);
  CreateTree;
  CustomizeStructureBar(Self, mBar, FBar.Filter, AddStatus(Self));
end;

destructor TAtlasStructureFrame.Destroy;
begin
  FEvents := Default(TEvents);
  FDrops.Free;
  FWalk.Free;
  FRows.Free;
  inherited Destroy;
end;

procedure TAtlasStructureFrame.SetImages(AImages: TCustomImageList);
begin
  if FImages <> nil then
  begin
    FImages.RemoveFreeNotification(Self);
  end;
  FImages := AImages;
  if FImages <> nil then
  begin
    FImages.FreeNotification(Self);
  end;
  if FBar.ShowImages.Checked then
  begin
    FTree.Images := AImages;
  end;
end;

procedure TAtlasStructureFrame.CreateTree;
begin
  FTree := TTreeView.Create(Self);
  FTree.Parent := Self;
  FTree.Align := alClient;
  FTree.ReadOnly := True;
  FTree.HideSelection := False;
  FTree.RowSelect := True;
  FTree.DragMode := dmManual;
  FRows := TAtlasStructureRows.Create(FTree);
  FWalk := TAtlasStructureWalk.Create(FTree,
    function(ANode: TTreeNode): string
    begin
      Result := '';
      if not FUpdating and Assigned(FEvents.OnSelect) then
      begin
        Result := NameOf(ANode);
      end;
    end);
  FWalk.OnSelect :=
    procedure(AName: string)
    begin
      if Assigned(FEvents.OnSelect) then
      begin
        FEvents.OnSelect(AName);
      end;
    end;
  FTree.OnExpanded := TreeToggled;
  FTree.OnCollapsed := TreeToggled;
  FTree.OnGetImageIndex := TreeGetImage;
  FTree.OnGetSelectedIndex := TreeGetImage;
  FTree.OnDblClick := TreeDblClick;
  // Kontextmenü über WM_CONTEXTMENU (auch Menütaste, Umschalt+F10) und als behandelt melden: Sonst läuft die
  // Nachricht zum Andockfenster weiter, das zuerst sein eigenes Menü (Andockbar …) zeigt.
  FTree.OnContextPopup := TreeContextPopup;
  FTree.OnCustomDrawItem := TreeCustomDraw;
  FTree.OnCustomDraw := TreePaint;
  FTree.OnDragOver := TreeDragOver;
  FTree.OnDragDrop := TreeDragDrop;
  FDrops := TAtlasStructureDrops.Create(FTree,
    function(AX, AY: Integer): string
    var
      mIndex: Integer;
    begin
      Result := '';
      mIndex := NodeOf(FTree.GetNodeAt(AX, AY));
      if (mIndex >= 0) and (FNodes[mIndex].Kind = TAtlasStructureNodeKind.Control) then
      begin
        Result := FNodes[mIndex].Name;
      end;
    end);
end;

procedure TAtlasStructureFrame.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification(AComponent, Operation);
  if (Operation = opRemove) and (AComponent = FImages) then
  begin
    FImages := nil;
  end;
end;

function TAtlasStructureFrame.NodeOf(ATreeNode: TTreeNode): Integer;
begin
  Result := -1;
  if (ATreeNode <> nil) and (NativeInt(ATreeNode.Data) <= High(FNodes)) then
  begin
    Result := NativeInt(ATreeNode.Data);
  end;
end;

function TAtlasStructureFrame.NameOf(ATreeNode: TTreeNode): string;
var
  mIndex: Integer;
begin
  Result := '';
  mIndex := NodeOf(ATreeNode);
  if (mIndex >= 0) and (FNodes[mIndex].Kind in [TAtlasStructureNodeKind.Control, TAtlasStructureNodeKind.Component,
    TAtlasStructureNodeKind.Link]) then
  begin
    Result := FNodes[mIndex].Name;
  end;
end;

procedure TAtlasStructureFrame.RestoreOpenOf(ATreeNode: TTreeNode);
var
  mIndex: Integer;
  mOpen: Boolean;
begin
  mIndex := NodeOf(ATreeNode);
  if (mIndex >= 0) and ATreeNode.HasChildren then
  begin
    mOpen := FRows.IsOpen(FNodes[mIndex]);
    if ATreeNode.Expanded <> mOpen then
    begin
      ATreeNode.Expanded := mOpen;
    end;
  end;
end;

procedure TAtlasStructureFrame.Changed(Sender: TObject);
begin
  if Assigned(FEvents.OnChanged) then
  begin
    FEvents.OnChanged(FBar.Filter.Text, FBar.ByKind.Down);
  end;
end;

procedure TAtlasStructureFrame.ExpandClick(Sender: TObject);
begin
  // Tag 1: alle aufklappen, sonst alle zuklappen.
  if (Sender as TComponent).Tag = 1 then
  begin
    FTree.FullExpand;
  end
  else
  begin
    FTree.FullCollapse;
  end;
end;

procedure TAtlasStructureFrame.ImagesClick(Sender: TObject);
begin
  if FBar.ShowImages.Checked then
  begin
    FTree.Images := FImages;
  end
  else
  begin
    FTree.Images := nil;
  end;
end;

procedure TAtlasStructureFrame.TreeToggled(Sender: TObject; Node: TTreeNode);
begin
  if not FUpdating and (NodeOf(Node) >= 0) then
  begin
    FRows.Toggled(FNodes[NodeOf(Node)].Key, Node.Expanded);
  end;
end;

procedure TAtlasStructureFrame.TreeDblClick(Sender: TObject);
begin
  if Assigned(FEvents.OnOpen) and (NameOf(FTree.Selected) <> '') then
  begin
    FEvents.OnOpen(NameOf(FTree.Selected));
  end;
end;

procedure TAtlasStructureFrame.TreeContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
var
  mNode: TTreeNode;
  mRect: TRect;
begin
  // Tastatur (Menütaste): MousePos = (-1, -1), dann der ausgewählte Knoten.
  if (MousePos.X < 0) and (MousePos.Y < 0) then
  begin
    mNode := FTree.Selected;
    if mNode <> nil then
    begin
      mRect := mNode.DisplayRect(True);
      MousePos := Point(mRect.Left, mRect.Bottom);
    end;
  end
  else
  begin
    mNode := FTree.GetNodeAt(MousePos.X, MousePos.Y);
  end;
  // Auf leerer Fläche bleibt das Menü des Andockfensters (Andockbar, Vordergrund) erreichbar.
  if (NameOf(mNode) = '') or not Assigned(FEvents.OnMenu) then
  begin
    Exit;
  end;
  Handled := True;
  FTree.Selected := mNode;
  FEvents.OnMenu(NameOf(mNode), FTree.ClientToScreen(MousePos));
end;

procedure TAtlasStructureFrame.TreeCustomDraw(Sender: TCustomTreeView; Node: TTreeNode; State: TCustomDrawState;
  var DefaultDraw: Boolean);
var
  mIndex: Integer;
begin
  DefaultDraw := True;
  // Fläche und Schrift über den Stil: Systemfarben auf der Canvas wären im dunklen IDE-Thema hell.
  TAtlasUiTheme.RowColors(Sender.Canvas, Sender, Node.Selected, False);
  mIndex := NodeOf(Node);
  if (mIndex < 0) or Node.Selected then
  begin
    Exit;
  end;
  if FNodes[mIndex].Finding <> TAtlasStructureFinding.None then
  begin
    Sender.Canvas.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Error);
  end
  else if FNodes[mIndex].Kind = TAtlasStructureNodeKind.Link then
  begin
    Sender.Canvas.Font.Color := TAtlasUiTheme.SystemColor(Sender, clGrayText);
  end;
end;

procedure TAtlasStructureFrame.TreePaint(Sender: TCustomTreeView; const ARect: TRect; var DefaultDraw: Boolean);
begin
  DefaultDraw := True;
  if Assigned(FEvents.OnPainted) then
  begin
    FEvents.OnPainted();
  end;
end;

procedure TAtlasStructureFrame.TreeDragOver(Sender, Source: TObject; X, Y: Integer; State: TDragState;
  var Accept: Boolean);
begin
  Accept := FDrops.Accepts(Source, X, Y);
end;

procedure TAtlasStructureFrame.TreeDragDrop(Sender, Source: TObject; X, Y: Integer);
begin
  FDrops.Dropped(Source, X, Y);
end;

/// <summary>Baum neu füllen. Die drei Schritte melden sich einzeln beim Einfrier-Wächter an (#3504: 0,9 s bei
/// 1 500 Zeilen ohne Zuordnung, welcher Teil die Zeit braucht).</summary>
procedure TAtlasStructureFrame.FillAll(const ANodes: TArray<TAtlasStructureNode>);
const
  // Namen im Diagnoseprotokoll (nicht übersetzt, wie das übrige Protokoll).
  cActivityClear = 'Atlas-Struktur: Baum leeren';
  cActivityInsert = 'Atlas-Struktur: Zeilen einfügen'; // german-ok: Protokollzeile
  cActivityExpand = 'Atlas-Struktur: Aufklappen';
var
  mParents, mRows: TArray<TTreeNode>;
  mIndex, mRow: Integer;
  mNode: TTreeNode;
  mActivity: IInterface;
begin
  mActivity := TAtlasActivity.Scope(cActivityClear);
  FTree.Items.Clear;
  mActivity := nil;
  mActivity := TAtlasActivity.Scope(cActivityInsert);
  FNodes := ANodes;
  mParents := nil;
  SetLength(mParents, 1);
  mParents[0] := nil;
  mRows := nil;
  SetLength(mRows, Length(ANodes));
  for mIndex := 0 to High(ANodes) do
  begin
    SetLength(mParents, ANodes[mIndex].Level + 2);
    // Ohne Symbol: TreeGetImage setzt es beim Zeichnen (nur sichtbare Zeilen).
    mNode := FTree.Items.AddChildObject(mParents[ANodes[mIndex].Level], TextOf(ANodes[mIndex]),
      Pointer(NativeInt(mIndex)));
    mParents[ANodes[mIndex].Level + 1] := mNode;
    mRows[mIndex] := mNode;
  end;
  mActivity := nil;
  mActivity := TAtlasActivity.Scope(cActivityExpand);
  // Frisch eingefügt ist alles zu: nur Zeilen mit Kindern öffnen, die offen sein sollen, ohne den Baum je Knoten
  // zu fragen (ExpandQuietly).
  for mRow in FLogic.Model.Structure.RowsWithChildren(ANodes) do
  begin
    if FRows.IsOpen(ANodes[mRow]) then
    begin
      ExpandQuietly(mRows[mRow]);
    end;
  end;
  FRows.Assign(mRows);
end;

procedure TAtlasStructureFrame.TreeGetImage(Sender: TObject; Node: TTreeNode);
var
  mIndex: Integer;
begin
  mIndex := NodeOf(Node);
  if mIndex >= 0 then
  begin
    SetNodeImage(Node, FNodes[mIndex], FEvents.ImageIndex);
  end;
end;

procedure TAtlasStructureFrame.ShowNodes(const ANodes: TArray<TAtlasStructureNode>;
  const AImageIndex: TFunc<TAtlasStructureNode, Integer>);
var
  mSelected: string;
  mPatch: TAtlasStructurePatch;
  mNode: TTreeNode;
  mNodes: TArray<TTreeNode>;
begin
  mSelected := NameOf(FTree.Selected);
  // Bildliste bei jedem Füllen nach dem Häkchen setzen: SetImages kann vor dem Häkchen kommen, dann blieb der
  // Baum ohne Bilder (nicht einmal Platz dafür).
  if FBar.ShowImages.Checked then
  begin
    FTree.Images := FImages;
  end;
  FEvents.ImageIndex := AImageIndex;
  mPatch := FLogic.Model.Structure.PatchOf(FNodes, ANodes);
  FUpdating := True;
  FTree.Items.BeginUpdate;
  try
    // Ohne Fenster zählt der Baum keine Knoten; dann und bei großen Änderungen neu füllen.
    if mPatch.Rebuild or (FTree.Items.Count <> Length(FNodes)) then
    begin
      FillAll(ANodes);
    end
    else
    begin
      mNodes := PatchTree(FTree.Items, Length(FNodes), ANodes, mPatch, AImageIndex);
      FNodes := ANodes;
      FRows.Assign(mNodes);
      for mNode in AddedAndParents(mNodes, mPatch) do
      begin
        RestoreOpenOf(mNode);
      end;
    end;
  finally
    FTree.Items.EndUpdate;
    FUpdating := False;
  end;
  MarkName(mSelected);
end;

procedure TAtlasStructureFrame.MarkName(const AName: string);
var
  mNode: TTreeNode;
begin
  if SameText(NameOf(FTree.Selected), AName) then
  begin
    Exit;
  end;
  FUpdating := True;
  try
    FTree.Selected := nil;
    if AName <> '' then
    begin
      mNode := FRows.Node(FLogic.Model.Structure.IndexOfName(FNodes, AName), Length(FNodes));
      if mNode <> nil then
      begin
        FTree.Selected := mNode;
      end;
    end;
  finally
    FUpdating := False;
  end;
end;

end.
