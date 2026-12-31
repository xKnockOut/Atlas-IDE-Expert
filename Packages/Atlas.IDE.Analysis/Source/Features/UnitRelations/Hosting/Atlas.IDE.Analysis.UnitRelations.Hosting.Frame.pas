/// <summary>Inhalt des Fensters „Unit-Beziehungen“, reine VCL: Titel, Kosten, Filter, Tiefe und Baum der
/// uses-Beziehungen.</summary>
/// <remarks>
/// Inhalt des Fensters „Unit-Beziehungen“ (#593), reine VCL, aufgebaut im Code
/// wie das Ergebnisfenster (#400; die DFM ist leer):
/// - Titelzeile mit Atlas-Symbol (#751) und Unit-Name, darunter eine Zeile mit
///   den Kosten („N Units neu übersetzen“), dem Zyklus der Unit und wie viele
///   interface-Einträge sich ins implementation-uses verschieben lassen
///   (#554).
/// - Leiste mit Filterfeld und dem Umschalter „direkt“ / „alle Ebenen“
///   (OnDepthChanged; der Dienst fragt dann den Server neu).
/// - Baum mit „Verwendet (n)“ und „Wird verwendet von (n)“. „Verwendet“ teilt
///   sich in „Interface“ und „Implementation“ (je mit der Bibliothek in einer
///   eingeklappten Gruppe), „Wird verwendet von“ in „über interface-uses“ und
///   „über implementation-uses“ (#554, „Abhängigkeiten dieser Unit“): Nur die
///   ersten geben eine interface-Änderung weiter. Die direkten Einträge stehen
///   damit schon unter ihrem Abschnitt; erst tiefere Ebenen tragen intf bzw.
///   impl. Zyklen rot mit „Zyklus“ (Rundweg im Hinweis unter der Maus),
///   ungenutzte Einträge und Bibliotheks-Units (RTL, VCL) abgeblendet. Mit
///   „alle Ebenen“ hängen die weiteren Ebenen darunter; eine Unit, die weiter
///   oben schon aufgeklappt ist, trägt „siehe oben“. Die Knoten einer tieferen
///   Ebene entstehen erst beim Aufklappen (OnExpanding): Alle Ebenen eines
///   großen Projekts als Knoten anzulegen hielt die IDE bis 30 s an.
///   interface-Einträge, die nur im implementation-Teil gebraucht werden,
///   tragen „nur in implementation gebraucht“.
/// - Doppelklick oder Enter öffnet die Unit, Strg+Doppelklick bzw. Strg+Enter
///   springt zum uses-Eintrag (bei „Verwendet“ in der Unit selbst, bei „Wird
///   verwendet von“ in der verwendenden Unit), beides über OnOpen.
/// - Kontextmenü auf den direkten Einträgen von „Verwendet“: „In
///   implementation verschieben“ bzw. „In interface verschieben“ (OnMove),
///   „Eintrag entfernen“ nur bei ungenutzten (OnRemove); „Pfad kopieren“ bei
///   allen Einträgen mit Datei.
/// - Neue Daten (SetRelations) behalten aufgeklappte Knoten und die Auswahl,
///   solange es dieselbe Unit ist: Der Dienst fragt im Hintergrund regelmäßig
///   nach.</remarks>
unit Atlas.IDE.Analysis.UnitRelations.Hosting.Frame;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Vcl.Forms,
  Vcl.Menus,
  Vcl.ExtCtrls,
  Atlas.IDE.Analysis.UnitRelations.Contract,
  Atlas.Vcl.Images.Symbol;

type
  /// <summary>Datei öffnen; ALine = -1: nur die Unit, sonst die Stelle (0-basiert).</summary>
  TAtlasUnitRelationsOpen = reference to procedure(const AFileName: string; ALine, ACharacter: Integer);
  TAtlasUnitRelationsMove = reference to procedure(const AUnit: string; AToInterface: Boolean);
  TAtlasUnitRelationsRemove = reference to procedure(const AUnit: string);

  TAtlasUnitRelationsFrame = class(TFrame)
  private type
{$SCOPEDENUMS ON}
    TNodeKind = (Section, LibraryGroup, SectionGroup, Entry);
{$SCOPEDENUMS OFF}
    TNodeData = record
      Kind: TNodeKind;
      Relation: TAtlasUnitRelation;
      /// <summary>Unter „Verwendet“ (sonst „Wird verwendet von“).</summary>
      UsesSide: Boolean;
      /// <summary>Direkter Eintrag der Unit (nicht in einer tieferen Ebene).</summary>
      TopLevel: Boolean;
      /// <summary>Weg von der Wurzel, um Aufklappen und Auswahl nach neuen Daten wiederzufinden.</summary>
      Key: string;
    end;

    /// <summary>Steuerelemente des Frames.</summary>
    TParts = record
      Symbol: TAtlasSymbolImage;
      Title: TLabel;
      Info: TLabel;
      Filter: TEdit;
      Direct: TRadioButton;
      AllLevels: TRadioButton;
      Tree: TTreeView;
      Menu: TPopupMenu;
      MoveImplementationItem: TMenuItem;
      MoveInterfaceItem: TMenuItem;
      RemoveItem: TMenuItem;
      CopyPathItem: TMenuItem;
    end;

    /// <summary>Rückrufe an die IDE-Schicht.</summary>
    THandlers = record
      OnOpen: TAtlasUnitRelationsOpen;
      OnMove: TAtlasUnitRelationsMove;
      OnRemove: TAtlasUnitRelationsRemove;
      OnDepthChanged: TProc<Boolean>;
    end;

    /// <summary>Gezeigte Daten und Zustand des Baums.</summary>
    TState = record
      Relations: TAtlasUnitRelations;
      HasRelations: Boolean;
      RenderedFile: string;
      HintNode: TTreeNode;
      UpdatingDepth: Boolean;
    end;

    /// <summary>Ereignisse der Steuerelemente; gehört dem Frame.</summary>
    TEvents = class(TComponent)
    private
      FFrame: TAtlasUnitRelationsFrame;
    public
      /// <summary>Erzeugt die Ereignisse des Frames AFrame; der Frame ist Besitzer.</summary>
      constructor Create(AFrame: TAtlasUnitRelationsFrame); reintroduce;
      /// <summary>Filter geändert: baut den Baum neu, sofern Daten da sind.</summary>
      procedure FilterChange(Sender: TObject);
      /// <summary>Tiefe umgeschaltet: meldet „alle Ebenen“ an OnDepthChanged (nicht beim Setzen aus dem
      /// Code).</summary>
      procedure DepthClick(Sender: TObject);
      /// <summary>Doppelklick im Baum: öffnet die Unit des Eintrags, mit Strg die Fundstelle des
      /// uses-Eintrags.</summary>
      procedure TreeDblClick(Sender: TObject);
      /// <summary>Enter im Baum wirkt wie ein Doppelklick (mit Strg an den uses-Eintrag).</summary>
      procedure TreeKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
      /// <summary>Maus über dem Baum: setzt den Hinweis zum Knoten unter dem Mauszeiger, wenn der Knoten
      /// wechselt.</summary>
      procedure TreeMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
      /// <summary>Zeichnet Abschnitte, Bibliotheks-Units und Einträge mit Farben des IDE-Themas.</summary>
      procedure TreeCustomDrawItem(Sender: TCustomTreeView; Node: TTreeNode; State: TCustomDrawState;
        var DefaultDraw: Boolean);
      /// <summary>Vor dem Aufklappen: hängt die Einträge unter dem Knoten an.</summary>
      procedure TreeExpanding(Sender: TObject; Node: TTreeNode; var AllowExpansion: Boolean);
      /// <summary>Kontextmenü: aktiviert die Einträge passend zum gewählten Knoten.</summary>
      procedure MenuPopup(Sender: TObject);
      /// <summary>Kontextmenü „Ins implementation-uses verschieben“: ruft OnMove.</summary>
      procedure MoveImplementationClick(Sender: TObject);
      /// <summary>Kontextmenü „Ins interface-uses verschieben“: ruft OnMove.</summary>
      procedure MoveInterfaceClick(Sender: TObject);
      /// <summary>Kontextmenü „Entfernen“ (nur ungenutzte Einträge): ruft OnRemove.</summary>
      procedure RemoveClick(Sender: TObject);
      /// <summary>Kontextmenü „Pfad kopieren“: legt den Dateipfad des Eintrags in die Zwischenablage.</summary>
      procedure CopyPathClick(Sender: TObject);
    end;
  private
    FParts: TParts;
    FHandlers: THandlers;
    FState: TState;
    FData: TList<TNodeData>;
    /// <summary>Baut den Baum aus Relations neu; bei derselben Unit bleiben aufgeklappte Knoten und Auswahl
    /// erhalten.</summary>
    procedure Render;
    /// <summary>True, wenn „alle Ebenen“ gewählt ist.</summary>
    function GetAllLevels: Boolean;
    /// <summary>Setzt die Tiefe ohne Ereignis OnDepthChanged.</summary>
    procedure SetAllLevels(AValue: Boolean);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Neue Daten; bei derselben Unit bleiben Aufklappen und Auswahl.</summary>
    procedure SetRelations(const ARelations: TAtlasUnitRelations);
    /// <summary>Meldung statt Daten (keine Datei, kein Server, Fehler).</summary>
    procedure SetMessage(const AText: string);
    /// <summary>Wie Doppelklick (AToEntry = Strg gedrückt) auf ANode.</summary>
    procedure OpenNode(ANode: TTreeNode; AToEntry: Boolean);
    /// <summary>Kontextmenü für die Auswahl vorbereiten (OnPopup).</summary>
    procedure UpdateMenu;
    /// <summary>Eintrag hinter ANode; False bei Abschnitten und Gruppen.</summary>
    function EntryOf(ANode: TTreeNode; out ARelation: TAtlasUnitRelation): Boolean;
    /// <summary>Knoten des Eintrags AName unter „Verwendet“ (AUsesSide) bzw. „Wird verwendet von“; nil ohne.</summary>
    function FindEntry(const AName: string; AUsesSide: Boolean): TTreeNode;
    /// <summary>Hinweis unter der Maus für ANode: Rundweg bei Zyklen, sonst die Datei.</summary>
    function HintOf(ANode: TTreeNode): string;
    /// <summary>True, wenn ANode die Gruppe der Bibliotheks-Units ist.</summary>
    function IsLibraryGroup(ANode: TTreeNode): Boolean;
    /// <summary>Gruppe nach dem uses-Abschnitt: „Interface“/„Implementation“ unter „Verwendet“, „über
    /// interface-uses“/„über implementation-uses“ unter „Wird verwendet von“.</summary>
    function IsSectionGroup(ANode: TTreeNode): Boolean;
    /// <summary>Gezeigte Beziehungen der letzten Antwort.</summary>
    property Relations: TAtlasUnitRelations read FState.Relations;
    /// <summary>True, sobald Beziehungen gezeigt werden.</summary>
    property HasRelations: Boolean read FState.HasRelations;
    /// <summary>Tiefe: alle Ebenen statt nur direkt; Setzen löst kein OnDepthChanged aus.</summary>
    property AllLevels: Boolean read GetAllLevels write SetAllLevels;
    /// <summary>Baum der Beziehungen.</summary>
    property Tree: TTreeView read FParts.Tree;
    /// <summary>Filterfeld.</summary>
    property Filter: TEdit read FParts.Filter;
    /// <summary>Titelzeile mit dem Unit-Namen.</summary>
    property Title: TLabel read FParts.Title;
    /// <summary>Zeile mit Kosten, Zyklus und verschiebbaren Einträgen.</summary>
    property Info: TLabel read FParts.Info;
    /// <summary>Umschalter „direkt“.</summary>
    property DirectButton: TRadioButton read FParts.Direct;
    /// <summary>Umschalter „alle Ebenen“.</summary>
    property AllLevelsButton: TRadioButton read FParts.AllLevels;
    /// <summary>Kontextmenü „Ins implementation-uses verschieben“.</summary>
    property MoveImplementationItem: TMenuItem read FParts.MoveImplementationItem;
    /// <summary>Kontextmenü „Ins interface-uses verschieben“.</summary>
    property MoveInterfaceItem: TMenuItem read FParts.MoveInterfaceItem;
    /// <summary>Kontextmenü „Entfernen“.</summary>
    property RemoveItem: TMenuItem read FParts.RemoveItem;
    /// <summary>Kontextmenü „Pfad kopieren“.</summary>
    property CopyPathItem: TMenuItem read FParts.CopyPathItem;
    /// <summary>Eintrag öffnen (Datei und Fundstelle).</summary>
    property OnOpen: TAtlasUnitRelationsOpen read FHandlers.OnOpen write FHandlers.OnOpen;
    /// <summary>uses-Eintrag verschieben (Unit und Ziel interface oder implementation).</summary>
    property OnMove: TAtlasUnitRelationsMove read FHandlers.OnMove write FHandlers.OnMove;
    /// <summary>Ungenutzten uses-Eintrag entfernen.</summary>
    property OnRemove: TAtlasUnitRelationsRemove read FHandlers.OnRemove write FHandlers.OnRemove;
    /// <summary>Umschalter „direkt“ / „alle Ebenen“ betätigt; True = alle Ebenen.</summary>
    property OnDepthChanged: TProc<Boolean> read FHandlers.OnDepthChanged write FHandlers.OnDepthChanged;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Vcl.Controls.FilterBar,
  Atlas.IDE.Analysis.UnitRelations.Hosting.Lists,
  System.UITypes,
  Winapi.Windows,
  Vcl.Clipbrd,
  Vcl.Themes,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Style.Symbol,
  Atlas.IDE.Analysis.UnitRelations.Hosting.Texts,
  Atlas.Vcl.Controls.Menus,
  Atlas.Vcl.Theme.Service;

{$R *.dfm}

const
  // Höhen der Titelzeile und der Leiste sowie Breiten der Tiefenauswahl in logischen Pixeln (96 dpi).
  cHeaderHeight = 22;
  cBarHeight = 26;
  cAllLevelsWidth = 90;
  cDirectWidth = 70;

type
  TRelationsFrame = TAtlasUnitRelationsFrame;
  TNodeData = TAtlasUnitRelationsFrame.TNodeData;
  TNodeKind = TAtlasUnitRelationsFrame.TNodeKind;

function DataOf(AFrame: TRelationsFrame; ANode: TTreeNode): TNodeData;
var
  mIndex: Integer;
begin
  Result := Default(TNodeData);
  if ANode = nil then
  begin
    Exit;
  end;
  mIndex := Integer(NativeInt(ANode.Data));
  if (mIndex >= 0) and (mIndex < AFrame.FData.Count) then
  begin
    Result := AFrame.FData[mIndex];
  end;
end;

function AddNode(AFrame: TRelationsFrame; AParent: TTreeNode; const AText: string; const AData: TNodeData): TTreeNode;
begin
  Result := AFrame.FParts.Tree.Items.AddChildObject(AParent, AText, Pointer(NativeInt(AFrame.FData.Count)));
  AFrame.FData.Add(AData);
end;

/// <summary>Merkmale hinter dem Namen; ein Abschnittsmerkmal (intf/impl) nur in tieferen Ebenen, die direkten
/// Einträge stehen schon unter ihrer Abschnittsgruppe.</summary>
function EntryMarks(const ARelation: TAtlasUnitRelation; ATopLevel: Boolean): TArray<string>;
begin
  Result := nil;
  if not ATopLevel and ARelation.InInterface then
  begin
    Result := Result + [TAtlasUnitRelationsStrings.Text(TAtlasUnitRelationsTextId.UnitRelationsInterface)];
  end
  else if not ATopLevel then
  begin
    Result := Result + [TAtlasUnitRelationsStrings.Text(TAtlasUnitRelationsTextId.UnitRelationsImplementation)];
  end;
  if ARelation.Cycle then
  begin
    Result := Result + [TAtlasUnitRelationsStrings.Text(TAtlasUnitRelationsTextId.UnitRelationsCycle)];
  end;
  if ARelation.Unused then
  begin
    Result := Result + [TAtlasUnitRelationsStrings.Text(TAtlasUnitRelationsTextId.UnitRelationsUnused)];
  end
  else if ARelation.OnlyImplementation and ARelation.InInterface then
  begin
    Result := Result + [TAtlasUnitRelationsStrings.Text(TAtlasUnitRelationsTextId.UnitRelationsOnlyImplementation)];
  end;
  if ARelation.Repeated then
  begin
    Result := Result + [TAtlasUnitRelationsStrings.Text(TAtlasUnitRelationsTextId.UnitRelationsRepeated)];
  end;
end;

function EntryText(const ARelation: TAtlasUnitRelation; ATopLevel: Boolean): string;
var
  mMarks: TArray<string>;
begin
  Result := ARelation.Name;
  mMarks := EntryMarks(ARelation, ATopLevel);
  if mMarks <> nil then
  begin
    Result := Result + '  ' + string.Join(' · ', mMarks);
  end;
end;

/// <summary>Eine Ebene von Einträgen unter AParent; Einträge mit Kindern bekommen nur das Aufklapp-Zeichen,
/// ihre Knoten legt AddChildEntries beim Aufklappen an.</summary>
procedure AddEntries(AFrame: TRelationsFrame; AParent: TTreeNode; const AItems: TAtlasUnitRelationList;
  AUsesSide, ATopLevel: Boolean; const AKey: string);
var
  mItem: TAtlasUnitRelation;
  mData: TNodeData;
  mNode: TTreeNode;
begin
  for mItem in AItems do
  begin
    mData := Default(TNodeData);
    mData.Kind := TNodeKind.Entry;
    mData.Relation := mItem;
    mData.UsesSide := AUsesSide;
    mData.TopLevel := ATopLevel;
    mData.Key := AKey + '/' + LowerCase(mItem.Name);
    mNode := AddNode(AFrame, AParent, EntryText(mItem, ATopLevel), mData);
    mNode.HasChildren := mItem.Children <> nil;
  end;
end;

/// <summary>Knoten der nächsten Ebene unter dem Eintrag ANode, wenn sie noch fehlen.</summary>
procedure AddChildEntries(AFrame: TRelationsFrame; ANode: TTreeNode);
var
  mData: TNodeData;
begin
  if (ANode = nil) or (ANode.Count > 0) then
  begin
    Exit;
  end;
  mData := DataOf(AFrame, ANode);
  if (mData.Kind = TNodeKind.Entry) and (mData.Relation.Children <> nil) then
  begin
    AddEntries(AFrame, ANode, mData.Relation.Children, mData.UsesSide, False, mData.Key);
  end;
end;

/// <summary>Aufgeklappte Knoten und Auswahl merken (nach dem Schlüssel jedes Knotens).</summary>
procedure SaveState(AFrame: TRelationsFrame; AExpanded: TDictionary<string, Boolean>; out ASelected: string);
var
  mNode: TTreeNode;
begin
  ASelected := '';
  mNode := AFrame.FParts.Tree.Items.GetFirstNode;
  while mNode <> nil do
  begin
    if mNode.HasChildren then
    begin
      AExpanded.AddOrSetValue(DataOf(AFrame, mNode).Key, mNode.Expanded);
    end;
    mNode := mNode.GetNext;
  end;
  if AFrame.FParts.Tree.Selected <> nil then
  begin
    ASelected := DataOf(AFrame, AFrame.FParts.Tree.Selected).Key;
  end;
end;

procedure RestoreState(AFrame: TRelationsFrame; AExpanded: TDictionary<string, Boolean>; const ASelected: string);
var
  mNode: TTreeNode;
  mData: TNodeData;
  mExpanded: Boolean;
begin
  mNode := AFrame.FParts.Tree.Items.GetFirstNode;
  while mNode <> nil do
  begin
    mData := DataOf(AFrame, mNode);
    if mNode.HasChildren then
    begin
      // Unbekannte Knoten: Abschnitte und Abschnittsgruppen offen, Bibliothek und tiefere Ebenen zu; mit Filter
      // alles offen.
      if not AExpanded.TryGetValue(mData.Key, mExpanded) then
      begin
        mExpanded := (mData.Kind in [TNodeKind.Section, TNodeKind.SectionGroup])
          or (Trim(AFrame.FParts.Filter.Text) <> '');
      end;
      mNode.Expanded := mExpanded;
    end;
    if (ASelected <> '') and (mData.Key = ASelected) then
    begin
      AFrame.FParts.Tree.Selected := mNode;
    end;
    mNode := mNode.GetNext;
  end;
end;

/// <summary>Zeile unter dem Titel: Kosten, verschiebbare Einträge, Zyklus.</summary>
function InfoLine(const ARelations: TAtlasUnitRelations): string;
var
  mMovable: Integer;
begin
  if not ARelations.Found then
  begin
    Result := TAtlasUnitRelationsStrings.Text(TAtlasUnitRelationsTextId.UnitRelationsNotInGraph);
  end
  else if ARelations.RecompileCount = 1 then
  begin
    Result := TAtlasUnitRelationsStrings.Text(TAtlasUnitRelationsTextId.UnitRelationsRecompileOne);
  end
  else
  begin
    Result := TAtlasUnitRelationsStrings.Fmt(TAtlasUnitRelationsTextId.UnitRelationsRecompile,
      [ARelations.RecompileCount]);
  end;
  mMovable := TAtlasUnitRelationLists.Movable(ARelations.Uses_);
  if mMovable > 0 then
  begin
    Result := Result + ' · ' + TAtlasUnitRelationsStrings.Fmt(TAtlasUnitRelationsTextId.UnitRelationsMovable,
      [mMovable]);
  end;
  if ARelations.InCycle then
  begin
    Result := Result + ' · ' + TAtlasUnitRelationsStrings.Text(TAtlasUnitRelationsTextId.UnitRelationsCycle);
  end;
end;

procedure ShowInfo(AFrame: TRelationsFrame);
var
  mRelations: TAtlasUnitRelations;
begin
  mRelations := AFrame.FState.Relations;
  AFrame.FParts.Title.Caption := mRelations.UnitName;
  AFrame.FParts.Info.Caption := InfoLine(mRelations);
  AFrame.FParts.Info.Hint := mRelations.CyclePath;
  if mRelations.InCycle then
  begin
    AFrame.FParts.Info.Font.Color := TColor(TAtlasColors.ForBackground(TAtlasColor(ColorToRGB(
      StyleServices(AFrame).GetSystemColor(clWindow)))).Error);
  end
  else
  begin
    AFrame.FParts.Info.ParentFont := True;
  end;
end;

function GroupData(AKind: TNodeKind; AUsesSide: Boolean; const AKey: string): TNodeData;
begin
  Result := Default(TNodeData);
  Result.Kind := AKind;
  Result.UsesSide := AUsesSide;
  Result.Key := AKey;
end;

/// <summary>Gruppe „Interface“ bzw. „Implementation“ unter „Verwendet“ mit der Bibliothek in einer eigenen
/// Gruppe; leere Gruppen entfallen. Die Schlüssel der Einträge hängen nicht an der Gruppe: Ein verschobener
/// Eintrag bleibt ausgewählt.</summary>
procedure AddUsesGroup(AFrame: TRelationsFrame; ASection: TTreeNode; AText: TAtlasUnitRelationsTextId;
  const AItems: TAtlasUnitRelationList; const AKey: string);
var
  mProject, mLibrary: TAtlasUnitRelationList;
  mGroup, mLibraryGroup: TTreeNode;
begin
  if AItems = nil then
  begin
    Exit;
  end;
  TAtlasUnitRelationLists.SplitLibrary(AItems, mProject, mLibrary);
  mGroup := AddNode(AFrame, ASection, TAtlasUnitRelationsStrings.Fmt(AText, [Length(AItems)]),
    GroupData(TNodeKind.SectionGroup, True, AKey));
  AddEntries(AFrame, mGroup, mProject, True, True, 'uses');
  if mLibrary <> nil then
  begin
    mLibraryGroup := AddNode(AFrame, mGroup,
      TAtlasUnitRelationsStrings.Fmt(TAtlasUnitRelationsTextId.UnitRelationsLibrary,
      [Length(mLibrary)]), GroupData(TNodeKind.LibraryGroup, True, AKey + '/#library'));
    AddEntries(AFrame, mLibraryGroup, mLibrary, True, True, 'uses/#library');
  end;
end;

/// <summary>Abschnitt „Verwendet“, geteilt nach dem eigenen uses-Abschnitt wie „Wird verwendet von“.</summary>
procedure AddUses(AFrame: TRelationsFrame);
var
  mUses, mInterface, mImplementation: TAtlasUnitRelationList;
  mSection: TTreeNode;
begin
  mUses := TAtlasUnitRelationLists.Filter(AFrame.FState.Relations.Uses_, AFrame.FParts.Filter.Text);
  mSection := AddNode(AFrame, nil, TAtlasUnitRelationsStrings.Fmt(TAtlasUnitRelationsTextId.UnitRelationsUses,
    [Length(mUses)]), GroupData(TNodeKind.Section, True, 'uses'));
  TAtlasUnitRelationLists.SplitUsedBy(mUses, mInterface, mImplementation);
  AddUsesGroup(AFrame, mSection, TAtlasUnitRelationsTextId.UnitRelationsUsesInterface, mInterface, 'uses/#interface');
  AddUsesGroup(AFrame, mSection, TAtlasUnitRelationsTextId.UnitRelationsUsesImplementation, mImplementation,
    'uses/#implementation');
end;

/// <summary>Gruppe unter „Wird verwendet von“; leere Gruppen entfallen.</summary>
procedure AddUsedByGroup(AFrame: TRelationsFrame; ASection: TTreeNode; AText: TAtlasUnitRelationsTextId;
  const AItems: TAtlasUnitRelationList; const AKey: string);
var
  mGroup: TTreeNode;
begin
  if AItems = nil then
  begin
    Exit;
  end;
  mGroup := AddNode(AFrame, ASection, TAtlasUnitRelationsStrings.Fmt(AText, [Length(AItems)]),
    GroupData(TNodeKind.SectionGroup, False, AKey));
  AddEntries(AFrame, mGroup, AItems, False, True, AKey);
end;

/// <summary>Abschnitt „Wird verwendet von“, geteilt nach dem Abschnitt in der verwendenden Unit (#554).</summary>
procedure AddUsedBy(AFrame: TRelationsFrame);
var
  mUsedBy, mByInterface, mByImplementation: TAtlasUnitRelationList;
  mSection: TTreeNode;
begin
  mUsedBy := TAtlasUnitRelationLists.Filter(AFrame.FState.Relations.UsedBy, AFrame.FParts.Filter.Text);
  mSection := AddNode(AFrame, nil, TAtlasUnitRelationsStrings.Fmt(TAtlasUnitRelationsTextId.UnitRelationsUsedBy,
    [Length(mUsedBy)]), GroupData(TNodeKind.Section, False, 'usedBy'));
  TAtlasUnitRelationLists.SplitUsedBy(mUsedBy, mByInterface, mByImplementation);
  AddUsedByGroup(AFrame, mSection, TAtlasUnitRelationsTextId.UnitRelationsUsedByInterface, mByInterface,
    'usedBy/#interface');
  AddUsedByGroup(AFrame, mSection, TAtlasUnitRelationsTextId.UnitRelationsUsedByImplementation, mByImplementation,
    'usedBy/#implementation');
end;

function NewMenuItem(AMenu: TPopupMenu; AText: TAtlasUnitRelationsTextId; const AOnClick: TNotifyEvent): TMenuItem;
begin
  Result := TAtlasMenus.Add(AMenu, TAtlasUnitRelationsStrings.Text(AText), AOnClick);
end;

/// <summary>Leiste oben im Rahmen; AHeight in logischen Pixeln (96 dpi).</summary>
function NewPanel(AFrame: TRelationsFrame; AHeight: Integer): TPanel;
begin
  Result := TPanel.Create(AFrame);
  Result.Parent := AFrame;
  Result.Align := alTop;
  Result.BevelOuter := bvNone;
  Result.ParentBackground := True;
  Result.Height := Result.ScaleValue(AHeight);
end;

/// <summary>Titelzeile mit Symbol (#751) und Unit, darunter Kosten und Zyklus der Unit.</summary>
procedure BuildHeader(AFrame: TRelationsFrame);
var
  mHeader: TPanel;
begin
  mHeader := NewPanel(AFrame, cHeaderHeight);
  AFrame.FParts.Symbol := TAtlasSymbolImage.Create(AFrame);
  AFrame.FParts.Symbol.Parent := mHeader;
  AFrame.FParts.Symbol.LogicalSize := TAtlasSymbol.cMenuSize;
  AFrame.FParts.Symbol.Align := alLeft;
  AFrame.FParts.Symbol.AlignWithMargins := True;
  AFrame.FParts.Title := TLabel.Create(AFrame);
  AFrame.FParts.Title.Parent := mHeader;
  AFrame.FParts.Title.Align := alClient;
  AFrame.FParts.Title.Layout := tlCenter;
  AFrame.FParts.Title.AlignWithMargins := True;
  AFrame.FParts.Title.ShowAccelChar := False;
  AFrame.FParts.Title.EllipsisPosition := epEndEllipsis;
  AFrame.FParts.Title.Font.Style := [fsBold];
  AFrame.FParts.Info := TLabel.Create(AFrame);
  AFrame.FParts.Info.Parent := AFrame;
  AFrame.FParts.Info.Align := alTop;
  AFrame.FParts.Info.Top := mHeader.Top + mHeader.Height;
  AFrame.FParts.Info.AlignWithMargins := True;
  AFrame.FParts.Info.ShowAccelChar := False;
  AFrame.FParts.Info.EllipsisPosition := epEndEllipsis;
  AFrame.FParts.Info.ShowHint := True;
end;

/// <summary>Auswahl der Tiefe rechts in ABar; AWidth in logischen Pixeln (96 dpi).</summary>
function NewRadio(ABar: TPanel; AWidth: Integer; AText: TAtlasUnitRelationsTextId;
  AEvents: TRelationsFrame.TEvents): TRadioButton;
begin
  Result := TRadioButton.Create(ABar.Owner);
  Result.Parent := ABar;
  Result.Align := alRight;
  Result.AlignWithMargins := True;
  Result.Width := Result.ScaleValue(AWidth);
  Result.Caption := TAtlasUnitRelationsStrings.Text(AText);
  Result.OnClick := AEvents.DepthClick;
end;

/// <summary>Leiste mit Filter und Tiefe.</summary>
procedure BuildBar(AFrame: TRelationsFrame; AEvents: TRelationsFrame.TEvents);
var
  mBar: TPanel;
  mFilterBar: TAtlasFilterBar;
begin
  mBar := NewPanel(AFrame, cBarHeight);
  mBar.Top := AFrame.FParts.Info.Top + AFrame.FParts.Info.Height + 1;
  AFrame.FParts.AllLevels := NewRadio(mBar, cAllLevelsWidth, TAtlasUnitRelationsTextId.UnitRelationsAllLevels, AEvents);
  AFrame.FParts.Direct := NewRadio(mBar, cDirectWidth, TAtlasUnitRelationsTextId.UnitRelationsDirect, AEvents);
  AFrame.FParts.Direct.Checked := True;
  mFilterBar := TAtlasFilterBar.Create(AFrame);
  mFilterBar.Parent := mBar;
  mFilterBar.Align := alClient;
  mFilterBar.Delay := 0;
  mFilterBar.OnFilter := AEvents.FilterChange;
  AFrame.FParts.Filter := mFilterBar.Edit;
  AFrame.FParts.Filter.TextHint := TAtlasUnitRelationsStrings.Text(TAtlasUnitRelationsTextId.UnitRelationsFilterHint);
end;

/// <summary>Baum und Kontextmenü.</summary>
procedure BuildTree(AFrame: TRelationsFrame; AEvents: TRelationsFrame.TEvents);
var
  mTree: TTreeView;
  mMenu: TPopupMenu;
begin
  mTree := TTreeView.Create(AFrame);
  mTree.Parent := AFrame;
  mTree.Align := alClient;
  mTree.ReadOnly := True;
  mTree.HideSelection := False;
  mTree.RowSelect := True;
  mTree.ShowLines := False;
  mTree.RightClickSelect := True;
  mTree.BorderStyle := bsNone;
  mTree.OnDblClick := AEvents.TreeDblClick;
  mTree.OnKeyDown := AEvents.TreeKeyDown;
  mTree.OnMouseMove := AEvents.TreeMouseMove;
  mTree.OnCustomDrawItem := AEvents.TreeCustomDrawItem;
  mTree.OnExpanding := AEvents.TreeExpanding;
  mTree.ShowHint := True;
  AFrame.FParts.Tree := mTree;
  mMenu := TPopupMenu.Create(AFrame);
  mMenu.OnPopup := AEvents.MenuPopup;
  AFrame.FParts.Menu := mMenu;
  AFrame.FParts.MoveImplementationItem := NewMenuItem(mMenu, TAtlasUnitRelationsTextId.UnitRelationsMoveImplementation,
    AEvents.MoveImplementationClick);
  AFrame.FParts.MoveInterfaceItem := NewMenuItem(mMenu, TAtlasUnitRelationsTextId.UnitRelationsMoveInterface,
    AEvents.MoveInterfaceClick);
  AFrame.FParts.RemoveItem := NewMenuItem(mMenu, TAtlasUnitRelationsTextId.UnitRelationsRemove, AEvents.RemoveClick);
  AFrame.FParts.CopyPathItem := NewMenuItem(mMenu, TAtlasUnitRelationsTextId.UnitRelationsCopyPath,
    AEvents.CopyPathClick);
  mTree.PopupMenu := mMenu;
end;

{ TAtlasUnitRelationsFrame.TEvents }

constructor TAtlasUnitRelationsFrame.TEvents.Create(AFrame: TAtlasUnitRelationsFrame);
begin
  inherited Create(AFrame);
  FFrame := AFrame;
end;

procedure TAtlasUnitRelationsFrame.TEvents.FilterChange(Sender: TObject);
begin
  if FFrame.FState.HasRelations then
  begin
    // Neuer Filter: aufgeklappt wird nach Vorgabe (mit Filter alles).
    FFrame.FState.RenderedFile := '';
    FFrame.Render;
  end;
end;

procedure TAtlasUnitRelationsFrame.TEvents.DepthClick(Sender: TObject);
begin
  if FFrame.FState.UpdatingDepth or not (Sender as TRadioButton).Checked then
  begin
    Exit;
  end;
  if Assigned(FFrame.FHandlers.OnDepthChanged) then
  begin
    FFrame.FHandlers.OnDepthChanged(FFrame.FParts.AllLevels.Checked);
  end;
end;

procedure TAtlasUnitRelationsFrame.TEvents.TreeDblClick(Sender: TObject);
begin
  FFrame.OpenNode(FFrame.FParts.Tree.Selected, GetKeyState(VK_CONTROL) < 0);
end;

procedure TAtlasUnitRelationsFrame.TEvents.TreeKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    FFrame.OpenNode(FFrame.FParts.Tree.Selected, ssCtrl in Shift);
    Key := 0;
  end;
end;

procedure TAtlasUnitRelationsFrame.TEvents.TreeMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  mNode: TTreeNode;
begin
  mNode := FFrame.FParts.Tree.GetNodeAt(X, Y);
  if mNode = FFrame.FState.HintNode then
  begin
    Exit;
  end;
  FFrame.FState.HintNode := mNode;
  FFrame.FParts.Tree.Hint := FFrame.HintOf(mNode);
  Application.CancelHint;
end;

procedure TAtlasUnitRelationsFrame.TEvents.TreeExpanding(Sender: TObject; Node: TTreeNode;
  var AllowExpansion: Boolean);
begin
  AddChildEntries(FFrame, Node);
end;

procedure TAtlasUnitRelationsFrame.TEvents.TreeCustomDrawItem(Sender: TCustomTreeView; Node: TTreeNode;
  State: TCustomDrawState; var DefaultDraw: Boolean);
var
  mData: TNodeData;
  mColors: TAtlasColors;
begin
  DefaultDraw := True;
  mData := DataOf(FFrame, Node);
  // Wer hier Schrift ändert, zeichnet Hintergrund und Schrift selbst: Ohne Stilfarben wären sie clWindow und
  // clWindowText ohne Stil, also weiß bzw. schwarz im dunklen Thema. Gewählt laut Node.Selected (cdsSelected ist in der
  // IDE bei jeder Zeile gesetzt).
  TAtlasUiTheme.RowColors(Sender.Canvas, Sender, Node.Selected, False);
  if mData.Kind = TNodeKind.Section then
  begin
    Sender.Canvas.Font.Style := [fsBold];
    Exit;
  end;
  // Gewählte Zeile in den Farben der Auswahl lassen.
  if Node.Selected then
  begin
    Exit;
  end;
  mColors := TAtlasColors.ForBackground(TAtlasColor(ColorToRGB(Sender.Canvas.Brush.Color)));
  if (mData.Kind = TNodeKind.Entry) and mData.Relation.Cycle then
  begin
    Sender.Canvas.Font.Color := TColor(mColors.Error);
  end
  else if (mData.Kind = TNodeKind.LibraryGroup) or mData.Relation.Library_ or mData.Relation.Unused then
  begin
    Sender.Canvas.Font.Color := TColor(mColors.Muted);
  end;
end;

procedure TAtlasUnitRelationsFrame.TEvents.MenuPopup(Sender: TObject);
begin
  FFrame.UpdateMenu;
end;

procedure TAtlasUnitRelationsFrame.TEvents.MoveImplementationClick(Sender: TObject);
var
  mRelation: TAtlasUnitRelation;
begin
  if FFrame.EntryOf(FFrame.FParts.Tree.Selected, mRelation) and Assigned(FFrame.FHandlers.OnMove) then
  begin
    FFrame.FHandlers.OnMove(mRelation.Name, False);
  end;
end;

procedure TAtlasUnitRelationsFrame.TEvents.MoveInterfaceClick(Sender: TObject);
var
  mRelation: TAtlasUnitRelation;
begin
  if FFrame.EntryOf(FFrame.FParts.Tree.Selected, mRelation) and Assigned(FFrame.FHandlers.OnMove) then
  begin
    FFrame.FHandlers.OnMove(mRelation.Name, True);
  end;
end;

procedure TAtlasUnitRelationsFrame.TEvents.RemoveClick(Sender: TObject);
var
  mRelation: TAtlasUnitRelation;
begin
  if FFrame.EntryOf(FFrame.FParts.Tree.Selected, mRelation) and mRelation.Unused
    and Assigned(FFrame.FHandlers.OnRemove) then
  begin
    FFrame.FHandlers.OnRemove(mRelation.Name);
  end;
end;

procedure TAtlasUnitRelationsFrame.TEvents.CopyPathClick(Sender: TObject);
var
  mRelation: TAtlasUnitRelation;
begin
  if FFrame.EntryOf(FFrame.FParts.Tree.Selected, mRelation) and (mRelation.FileName <> '') then
  begin
    Clipboard.AsText := mRelation.FileName;
  end;
end;

{ TAtlasUnitRelationsFrame }

constructor TAtlasUnitRelationsFrame.Create(AOwner: TComponent);
var
  mEvents: TEvents;
begin
  inherited Create(AOwner);
  FData := TList<TNodeData>.Create;
  mEvents := TEvents.Create(Self);
  BuildHeader(Self);
  BuildBar(Self, mEvents);
  BuildTree(Self, mEvents);
end;

destructor TAtlasUnitRelationsFrame.Destroy;
begin
  FData.Free;
  inherited Destroy;
end;

function TAtlasUnitRelationsFrame.GetAllLevels: Boolean;
begin
  Result := FParts.AllLevels.Checked;
end;

procedure TAtlasUnitRelationsFrame.SetAllLevels(AValue: Boolean);
begin
  // Von außen gesetzt: kein OnDepthChanged.
  FState.UpdatingDepth := True;
  try
    FParts.AllLevels.Checked := AValue;
    FParts.Direct.Checked := not AValue;
  finally
    FState.UpdatingDepth := False;
  end;
end;

procedure TAtlasUnitRelationsFrame.Render;
var
  mExpanded: TDictionary<string, Boolean>;
  mSelected: string;
begin
  mExpanded := TDictionary<string, Boolean>.Create;
  try
    mSelected := '';
    // Andere Unit oder neuer Filter: Vorgaben statt des alten Zustands.
    if TPathKeys.Same(FState.RenderedFile, FState.Relations.FileName) then
    begin
      SaveState(Self, mExpanded, mSelected);
    end;
    FState.RenderedFile := FState.Relations.FileName;
    FState.HintNode := nil;
    FParts.Tree.Items.BeginUpdate;
    try
      FParts.Tree.Items.Clear;
      FData.Clear;
      ShowInfo(Self);
      AddUses(Self);
      AddUsedBy(Self);
      RestoreState(Self, mExpanded, mSelected);
    finally
      FParts.Tree.Items.EndUpdate;
    end;
  finally
    mExpanded.Free;
  end;
end;

procedure TAtlasUnitRelationsFrame.SetRelations(const ARelations: TAtlasUnitRelations);
begin
  if not TPathKeys.Same(ARelations.FileName, FState.Relations.FileName) then
  begin
    FState.RenderedFile := '';
  end;
  FState.Relations := ARelations;
  FState.HasRelations := True;
  SetAllLevels(ARelations.Depth <> 1);
  Render;
end;

procedure TAtlasUnitRelationsFrame.SetMessage(const AText: string);
begin
  FState.HasRelations := False;
  FState.Relations := Default(TAtlasUnitRelations);
  FState.RenderedFile := '';
  FState.HintNode := nil;
  FParts.Title.Caption := '';
  FParts.Info.Caption := AText;
  FParts.Info.Hint := '';
  FParts.Info.ParentFont := True;
  FParts.Tree.Items.BeginUpdate;
  try
    FParts.Tree.Items.Clear;
    FData.Clear;
  finally
    FParts.Tree.Items.EndUpdate;
  end;
end;

procedure TAtlasUnitRelationsFrame.OpenNode(ANode: TTreeNode; AToEntry: Boolean);
var
  mRelation: TAtlasUnitRelation;
  mOpen: TAtlasUnitRelationsOpen;
begin
  mOpen := FHandlers.OnOpen;
  if not EntryOf(ANode, mRelation) or not Assigned(mOpen) then
  begin
    Exit;
  end;
  if AToEntry and (mRelation.LocationFile <> '') and (mRelation.Line >= 0) then
  begin
    mOpen(mRelation.LocationFile, mRelation.Line, mRelation.Character);
  end
  else if mRelation.FileName <> '' then
  begin
    mOpen(mRelation.FileName, -1, -1);
  end
  else if (mRelation.LocationFile <> '') and (mRelation.Line >= 0) then
  begin
    // Unit ohne Quelltext (RTL ohne Pfad): wenigstens der Eintrag.
    mOpen(mRelation.LocationFile, mRelation.Line, mRelation.Character);
  end;
end;

procedure TAtlasUnitRelationsFrame.UpdateMenu;
var
  mData: TNodeData;
  mIsEntry, mDirect: Boolean;
begin
  mData := DataOf(Self, FParts.Tree.Selected);
  mIsEntry := (FParts.Tree.Selected <> nil) and (mData.Kind = TNodeKind.Entry);
  // Ändern lassen sich nur die eigenen uses: direkte Einträge unter „Verwendet“.
  mDirect := mIsEntry and mData.UsesSide and mData.TopLevel and Assigned(FHandlers.OnMove);
  FParts.MoveImplementationItem.Visible := mDirect and mData.Relation.InInterface;
  FParts.MoveInterfaceItem.Visible := mDirect and not mData.Relation.InInterface;
  FParts.RemoveItem.Visible := mIsEntry and mData.UsesSide and mData.TopLevel and mData.Relation.Unused and
    Assigned(FHandlers.OnRemove);
  FParts.CopyPathItem.Visible := mIsEntry and (mData.Relation.FileName <> '');
end;

function TAtlasUnitRelationsFrame.EntryOf(ANode: TTreeNode; out ARelation: TAtlasUnitRelation): Boolean;
var
  mData: TNodeData;
begin
  mData := DataOf(Self, ANode);
  ARelation := mData.Relation;
  Result := (ANode <> nil) and (mData.Kind = TNodeKind.Entry);
end;

function TAtlasUnitRelationsFrame.FindEntry(const AName: string; AUsesSide: Boolean): TTreeNode;
var
  mNode: TTreeNode;
  mData: TNodeData;
begin
  mNode := FParts.Tree.Items.GetFirstNode;
  while mNode <> nil do
  begin
    mData := DataOf(Self, mNode);
    if (mData.Kind = TNodeKind.Entry) and mData.TopLevel and (mData.UsesSide = AUsesSide) and
      SameText(mData.Relation.Name, AName) then
    begin
      Exit(mNode);
    end;
    mNode := mNode.GetNext;
  end;
  Result := nil;
end;

function TAtlasUnitRelationsFrame.HintOf(ANode: TTreeNode): string;
var
  mRelation: TAtlasUnitRelation;
begin
  Result := '';
  if not EntryOf(ANode, mRelation) then
  begin
    Exit;
  end;
  if mRelation.Cycle and (mRelation.CyclePath <> '') then
  begin
    Result := TAtlasUnitRelationsStrings.Fmt(TAtlasUnitRelationsTextId.UnitRelationsCyclePath, [mRelation.CyclePath]);
  end
  else if mRelation.OnlyImplementation and mRelation.InInterface and not mRelation.Unused then
  begin
    Result := TAtlasUnitRelationsStrings.Fmt(TAtlasUnitRelationsTextId.UnitRelationsOnlyImplementationHint,
      [mRelation.Name]);
  end
  else
  begin
    Result := mRelation.FileName;
  end;
end;

function TAtlasUnitRelationsFrame.IsLibraryGroup(ANode: TTreeNode): Boolean;
begin
  Result := (ANode <> nil) and (DataOf(Self, ANode).Kind = TNodeKind.LibraryGroup);
end;

function TAtlasUnitRelationsFrame.IsSectionGroup(ANode: TTreeNode): Boolean;
begin
  Result := (ANode <> nil) and (DataOf(Self, ANode).Kind = TNodeKind.SectionGroup);
end;

end.
