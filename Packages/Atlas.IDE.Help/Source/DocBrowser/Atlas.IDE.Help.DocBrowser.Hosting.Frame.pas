unit Atlas.IDE.Help.DocBrowser.Hosting.Frame;

// Inhalt des Fensters „Atlas-Doku“ (#2430), reine VCL, nach Variante A des Issues: oben eine fließende Leiste mit
// ◀ ▶ (Verlauf), „Zur Quelle“, „Doku anlegen“, „Im Browser öffnen“, „Nur undokumentiert“, „Mit Editor verknüpfen“
// und dem Suchfeld; darunter eine Meldungszeile (nur mit Meldung), links der Baum Unit › Typ › Mitglied mit
// Abdeckung je Unit (undokumentierte Einträge grau), rechts die gesetzte Doku (TAtlasDocBrowserBox); unten Status-
// und Tastenzeile. Was geschieht, entscheidet der Dienst (Hosting.Service) über die Handler; der Frame zeigt nur.
// Ist das Suchfeld gefüllt, zeigt der Baum die Treffer flach. Zurück und Vor auch mit den Maustasten 4/5
// (WM_APPCOMMAND) und Alt+←/→. Die DFM ist leer, aufgebaut wird im Code; der Baum braucht ein Fenster, darum
// hält der Frame seine Knoten selbst und füllt in CreateWnd nach.

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Winapi.Messages,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Forms,
  Atlas.Plugin.Documentation.Contract,
  Atlas.IDE.Help.DocBrowser.Contract,
  Atlas.IDE.Help.DocBrowser.Hosting.Outline,
  Atlas.IDE.Help.DocBrowser.Hosting.DocBox;

type
  TAtlasDocBrowserFrame = class(TFrame)
  private type
    TParts = record
      Bar: TFlowPanel;
      Back: TButton;
      Ahead: TButton;
      Source: TButton;
      CreateDoc: TButton;
      Browser: TButton;
      OnlyUndocumented: TCheckBox;
      LinkEditor: TCheckBox;
      Search: TEdit;
      MessageLine: TLabel;
      Tree: TTreeView;
      Splitter: TSplitter;
      Box: TAtlasDocBrowserBox;
      Keys: TLabel;
      Status: TLabel;
      SearchTimer: TTimer;
    end;

    THandlers = record
      OnBack: TProc;
      OnForward: TProc;
      OnSelect: TProc<TAtlasDocAddress>;
      OnExpand: TProc<TAtlasDocAddress>;
      OnOpenSource: TProc<TAtlasDocAddress>;
      OnCreateDoc: TProc;
      OnOpenBrowser: TProc;
      OnSearch: TProc<string>;
      OnFilterChanged: TProc;
      OnLinkChanged: TProc;
      OnReference: TProc<TAtlasDocTarget>;
      OnUrl: TProc<string>;
    end;

    /// <summary>Ereignisse der Steuerelemente; gehört dem Frame.</summary>
    TEvents = class(TComponent)
    private
      FFrame: TAtlasDocBrowserFrame;
    public
      constructor Create(AFrame: TAtlasDocBrowserFrame); reintroduce;
      procedure BackClick(Sender: TObject);
      procedure ForwardClick(Sender: TObject);
      procedure SourceClick(Sender: TObject);
      procedure CreateDocClick(Sender: TObject);
      procedure BrowserClick(Sender: TObject);
      procedure FilterClick(Sender: TObject);
      procedure LinkClick(Sender: TObject);
      procedure SearchChange(Sender: TObject);
      procedure SearchTimer(Sender: TObject);
      procedure SearchKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
      procedure TreeChange(Sender: TObject; Node: TTreeNode);
      procedure TreeExpanding(Sender: TObject; Node: TTreeNode; var AllowExpansion: Boolean);
      procedure TreeDblClick(Sender: TObject);
      procedure TreeKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
      procedure TreeCustomDrawItem(Sender: TCustomTreeView; Node: TTreeNode; State: TCustomDrawState;
        var DefaultDraw: Boolean);
      procedure BoxKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    end;
  private
    FParts: TParts;
    FHandlers: THandlers;
    /// <summary>Gezeigte Knoten; TTreeNode.Data ist die Nummer darin.</summary>
    FNodes: TList<TAtlasDocNode>;
    /// <summary>Wurzeln (Units bzw. Treffer) und geladene Kinder je Schlüssel; daraus baut CreateWnd neu.</summary>
    FRoots: TArray<TAtlasDocNode>;
    FChildren: TDictionary<string, TArray<TAtlasDocNode>>;
    FSelectedKey: string;
    FUpdating: Boolean;
    procedure WMAppCommand(var AMessage: TMessage); message WM_APPCOMMAND;
    function AddNode(AParent: TTreeNode; const ANode: TAtlasDocNode): TTreeNode;
    procedure AddChildren(AParent: TTreeNode; const AKey: string);
    function FindNode(const AAddress: TAtlasDocAddress): TTreeNode;
    procedure Rebuild;
    function NodeOf(ATreeNode: TTreeNode): TAtlasDocNode;
    /// <summary>Alt+←/→ (Verlauf); True, wenn behandelt.</summary>
    function HistoryKey(AKey: Word; AShift: TShiftState): Boolean;
  protected
    procedure CreateWnd; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Units als Wurzeln; geladene Kinder, aufgeklappte Knoten und Auswahl bleiben, soweit es sie gibt.
    /// </summary>
    procedure ShowUnits(const ANodes: TArray<TAtlasDocNode>);
    /// <summary>Treffer der Suche flach als Wurzeln.</summary>
    procedure ShowHits(const ANodes: TArray<TAtlasDocNode>);
    /// <summary>Kinder des Knotens AParent (geladen bzw. neu gefiltert); AExpand klappt ihn auf.</summary>
    procedure SetChildren(const AParent: TAtlasDocAddress; const ANodes: TArray<TAtlasDocNode>; AExpand: Boolean);
    /// <summary>Geladene Kinder vergessen (neuer Baum).</summary>
    procedure ForgetChildren;
    /// <summary>Knoten zu AAddress wählen und den Weg dahin aufklappen, ohne OnSelect.</summary>
    procedure SelectAddress(const APath: TArray<TAtlasDocAddress>);
    function SelectedAddress: TAtlasDocAddress;
    procedure ShowDoc(const ADoc: TAtlasDoc; const ASignature: TAtlasDocSignature);
    procedure ShowEmpty(const AText: string);
    /// <summary>Meldung über dem Baum; '' blendet sie aus.</summary>
    procedure SetMessage(const AText: string);
    procedure SetStatus(const AText: string);
    procedure SetCommands(ACanBack, ACanForward, AHasSource, ACanCreateDoc, ACanBrowse: Boolean);
    procedure ApplyTheme;
    function SearchText: string;
    procedure SetOptions(AOnlyUndocumented, ALinkEditor: Boolean);
    function OnlyUndocumented: Boolean;
    function LinkWithEditor: Boolean;
    property Search: TEdit read FParts.Search;
    property Tree: TTreeView read FParts.Tree;
    property Box: TAtlasDocBrowserBox read FParts.Box;
    property OnBack: TProc read FHandlers.OnBack write FHandlers.OnBack;
    property OnForward: TProc read FHandlers.OnForward write FHandlers.OnForward;
    property OnSelect: TProc<TAtlasDocAddress> read FHandlers.OnSelect write FHandlers.OnSelect;
    property OnExpand: TProc<TAtlasDocAddress> read FHandlers.OnExpand write FHandlers.OnExpand;
    property OnOpenSource: TProc<TAtlasDocAddress> read FHandlers.OnOpenSource write FHandlers.OnOpenSource;
    property OnCreateDoc: TProc read FHandlers.OnCreateDoc write FHandlers.OnCreateDoc;
    property OnOpenBrowser: TProc read FHandlers.OnOpenBrowser write FHandlers.OnOpenBrowser;
    property OnSearch: TProc<string> read FHandlers.OnSearch write FHandlers.OnSearch;
    property OnFilterChanged: TProc read FHandlers.OnFilterChanged write FHandlers.OnFilterChanged;
    property OnLinkChanged: TProc read FHandlers.OnLinkChanged write FHandlers.OnLinkChanged;
    property OnReference: TProc<TAtlasDocTarget> read FHandlers.OnReference write FHandlers.OnReference;
    property OnUrl: TProc<string> read FHandlers.OnUrl write FHandlers.OnUrl;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  System.UITypes,
  Vcl.Graphics,
  Atlas.Vcl.Theme.Scaling,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Help.DocBrowser.Hosting.Texts;

{$R *.dfm}

const
  /// <summary>Breiten bei 96 dpi: Verlaufsknöpfe, Befehle (Textbreite + 32 am längeren Text), Suchfeld.</summary>
  cHistoryWidth = 32;
  cSourceWidth = 100;
  cCreateDocWidth = 100;
  cBrowserWidth = 120;
  cSearchWidth = 200;
  /// <summary>Kontrollkästchen: Textbreite + 24 am längeren Text.</summary>
  cUndocumentedWidth = 150;
  cLinkWidth = 160;
  /// <summary>Breite des Baums beim ersten Anlegen und kleinste beim Ziehen, 96 dpi.</summary>
  cTreeWidth = 260;
  cTreeMinWidth = 120;
  /// <summary>Wartezeit der Suche nach der letzten Taste.</summary>
  cSearchDelayMs = 300;
  /// <summary>WM_APPCOMMAND: Maustasten 4/5 bzw. Browser-Tasten.</summary>
  cAppCommandBack = 1;
  cAppCommandForward = 2;
  cAppCommandMask = $F000;
  cArrowBack = '◀';
  cArrowForward = '▶';

type
  TFrameOf = TAtlasDocBrowserFrame;

function NewButton(AFrame: TFrameOf; const ACaption: string; AWidth: Integer;
  const AOnClick: TNotifyEvent): TButton;
begin
  Result := TButton.Create(AFrame);
  Result.Parent := AFrame.FParts.Bar;
  Result.AlignWithMargins := True;
  Result.Caption := ACaption;
  Result.Width := Result.ScaleValue(AWidth);
  Result.OnClick := AOnClick;
end;

function NewCheck(AFrame: TFrameOf; const ACaption: string; AWidth: Integer;
  const AOnClick: TNotifyEvent): TCheckBox;
begin
  Result := TCheckBox.Create(AFrame);
  Result.Parent := AFrame.FParts.Bar;
  Result.AlignWithMargins := True;
  Result.Caption := ACaption;
  Result.Width := Result.ScaleValue(AWidth);
  Result.OnClick := AOnClick;
end;

function DocText(AId: TAtlasDocBrowserTextId): string;
begin
  Result := TAtlasDocBrowserStrings.Text(AId);
end;

procedure BuildBar(AFrame: TFrameOf; AEvents: TFrameOf.TEvents);
var
  mBar: TFlowPanel;
begin
  // Fließende Leiste: bei schmalem Fenster brechen die Bedienelemente in weitere Zeilen um.
  mBar := TFlowPanel.Create(AFrame);
  mBar.Parent := AFrame;
  mBar.Align := alTop;
  mBar.BevelOuter := bvNone;
  mBar.ShowCaption := False;
  mBar.AutoWrap := True;
  mBar.AutoSize := True;
  AFrame.FParts.Bar := mBar;
  AFrame.FParts.Back := NewButton(AFrame, cArrowBack, cHistoryWidth, AEvents.BackClick);
  AFrame.FParts.Back.Hint := DocText(TAtlasDocBrowserTextId.BackHint);
  AFrame.FParts.Back.ShowHint := True;
  AFrame.FParts.Ahead := NewButton(AFrame, cArrowForward, cHistoryWidth, AEvents.ForwardClick);
  AFrame.FParts.Ahead.Hint := DocText(TAtlasDocBrowserTextId.ForwardHint);
  AFrame.FParts.Ahead.ShowHint := True;
  AFrame.FParts.Source := NewButton(AFrame, DocText(TAtlasDocBrowserTextId.GoToSource), cSourceWidth,
    AEvents.SourceClick);
  AFrame.FParts.CreateDoc := NewButton(AFrame, DocText(TAtlasDocBrowserTextId.CreateDoc), cCreateDocWidth,
    AEvents.CreateDocClick);
  AFrame.FParts.Browser := NewButton(AFrame, DocText(TAtlasDocBrowserTextId.OpenInBrowser), cBrowserWidth,
    AEvents.BrowserClick);
  AFrame.FParts.OnlyUndocumented := NewCheck(AFrame, DocText(TAtlasDocBrowserTextId.OnlyUndocumented),
    cUndocumentedWidth, AEvents.FilterClick);
  AFrame.FParts.LinkEditor := NewCheck(AFrame, DocText(TAtlasDocBrowserTextId.LinkWithEditor), cLinkWidth,
    AEvents.LinkClick);
  AFrame.FParts.Search := TEdit.Create(AFrame);
  AFrame.FParts.Search.Parent := mBar;
  AFrame.FParts.Search.AlignWithMargins := True;
  AFrame.FParts.Search.Width := AFrame.FParts.Search.ScaleValue(cSearchWidth);
  AFrame.FParts.Search.TextHint := DocText(TAtlasDocBrowserTextId.SearchHint);
  AFrame.FParts.Search.OnChange := AEvents.SearchChange;
  AFrame.FParts.Search.OnKeyDown := AEvents.SearchKeyDown;
  AFrame.FParts.SearchTimer := TTimer.Create(AFrame);
  AFrame.FParts.SearchTimer.Enabled := False;
  AFrame.FParts.SearchTimer.Interval := cSearchDelayMs;
  AFrame.FParts.SearchTimer.OnTimer := AEvents.SearchTimer;
end;

function NewLine(AFrame: TFrameOf; AAlign: TAlign): TLabel;
begin
  Result := TLabel.Create(AFrame);
  Result.Parent := AFrame;
  Result.Align := AAlign;
  Result.AlignWithMargins := True;
  Result.AutoSize := False;
  Result.Height := Result.ScaleValue(16);
  Result.ShowAccelChar := False;
  Result.EllipsisPosition := epEndEllipsis;
  Result.ShowHint := True;
  Result.Caption := '';
end;

/// <summary>Meldungszeile oben, Status- und Tastenzeile unten (von unten nach oben angelegt).</summary>
procedure BuildLines(AFrame: TFrameOf);
begin
  AFrame.FParts.MessageLine := NewLine(AFrame, alTop);
  AFrame.FParts.MessageLine.Top := AFrame.FParts.Bar.Top + AFrame.FParts.Bar.Height + 1;
  AFrame.FParts.MessageLine.Visible := False;
  AFrame.FParts.Status := NewLine(AFrame, alBottom);
  AFrame.FParts.Keys := NewLine(AFrame, alBottom);
  AFrame.FParts.Keys.Caption := DocText(TAtlasDocBrowserTextId.KeysLine);
  TAtlasUiTheme.UseFontColor(AFrame.FParts.Keys, clGrayText);
  TAtlasUiTheme.UseFontColor(AFrame.FParts.Status, clGrayText);
end;

procedure BuildMain(AFrame: TFrameOf; AEvents: TFrameOf.TEvents);
var
  mTree: TTreeView;
  mBox: TAtlasDocBrowserBox;
begin
  mTree := TTreeView.Create(AFrame);
  mTree.Parent := AFrame;
  mTree.Width := mTree.ScaleValue(cTreeWidth);
  mTree.Align := alLeft;
  mTree.AlignWithMargins := True;
  mTree.ReadOnly := True;
  mTree.RowSelect := True;
  mTree.HideSelection := False;
  mTree.ShowHint := True;
  mTree.OnChange := AEvents.TreeChange;
  mTree.OnExpanding := AEvents.TreeExpanding;
  mTree.OnDblClick := AEvents.TreeDblClick;
  mTree.OnKeyDown := AEvents.TreeKeyDown;
  mTree.OnCustomDrawItem := AEvents.TreeCustomDrawItem;
  AFrame.FParts.Tree := mTree;
  AFrame.FParts.Splitter := TSplitter.Create(AFrame);
  AFrame.FParts.Splitter.Parent := AFrame;
  AFrame.FParts.Splitter.Left := mTree.Left + mTree.Width + 1;
  AFrame.FParts.Splitter.Align := alLeft;
  AFrame.FParts.Splitter.MinSize := AFrame.ScaleValue(cTreeMinWidth);
  mBox := TAtlasDocBrowserBox.Create(AFrame);
  mBox.Parent := AFrame;
  mBox.Align := alClient;
  mBox.AlignWithMargins := True;
  mBox.EmptyText := DocText(TAtlasDocBrowserTextId.Empty);
  mBox.OnKeyDown := AEvents.BoxKeyDown;
  AFrame.FParts.Box := mBox;
end;

{ TAtlasDocBrowserFrame.TEvents }

constructor TAtlasDocBrowserFrame.TEvents.Create(AFrame: TAtlasDocBrowserFrame);
begin
  inherited Create(AFrame);
  FFrame := AFrame;
end;

procedure TAtlasDocBrowserFrame.TEvents.BackClick(Sender: TObject);
begin
  if Assigned(FFrame.FHandlers.OnBack) then
  begin
    FFrame.FHandlers.OnBack();
  end;
end;

procedure TAtlasDocBrowserFrame.TEvents.ForwardClick(Sender: TObject);
begin
  if Assigned(FFrame.FHandlers.OnForward) then
  begin
    FFrame.FHandlers.OnForward();
  end;
end;

procedure TAtlasDocBrowserFrame.TEvents.SourceClick(Sender: TObject);
begin
  if Assigned(FFrame.FHandlers.OnOpenSource) and not FFrame.SelectedAddress.IsEmpty then
  begin
    FFrame.FHandlers.OnOpenSource(FFrame.SelectedAddress);
  end;
end;

procedure TAtlasDocBrowserFrame.TEvents.CreateDocClick(Sender: TObject);
begin
  if Assigned(FFrame.FHandlers.OnCreateDoc) then
  begin
    FFrame.FHandlers.OnCreateDoc();
  end;
end;

procedure TAtlasDocBrowserFrame.TEvents.BrowserClick(Sender: TObject);
begin
  if Assigned(FFrame.FHandlers.OnOpenBrowser) then
  begin
    FFrame.FHandlers.OnOpenBrowser();
  end;
end;

procedure TAtlasDocBrowserFrame.TEvents.FilterClick(Sender: TObject);
begin
  if not FFrame.FUpdating and Assigned(FFrame.FHandlers.OnFilterChanged) then
  begin
    FFrame.FHandlers.OnFilterChanged();
  end;
end;

procedure TAtlasDocBrowserFrame.TEvents.LinkClick(Sender: TObject);
begin
  if not FFrame.FUpdating and Assigned(FFrame.FHandlers.OnLinkChanged) then
  begin
    FFrame.FHandlers.OnLinkChanged();
  end;
end;

procedure TAtlasDocBrowserFrame.TEvents.SearchChange(Sender: TObject);
begin
  // Erst nach einer kurzen Pause fragen, nicht bei jeder Taste.
  FFrame.FParts.SearchTimer.Enabled := False;
  FFrame.FParts.SearchTimer.Enabled := True;
end;

procedure TAtlasDocBrowserFrame.TEvents.SearchTimer(Sender: TObject);
begin
  FFrame.FParts.SearchTimer.Enabled := False;
  if Assigned(FFrame.FHandlers.OnSearch) then
  begin
    FFrame.FHandlers.OnSearch(FFrame.SearchText);
  end;
end;

procedure TAtlasDocBrowserFrame.TEvents.SearchKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if FFrame.HistoryKey(Key, Shift) then
  begin
    Key := 0;
    Exit;
  end;
  case Key of
    VK_RETURN:
      begin
        SearchTimer(Sender);
        Key := 0;
      end;
    VK_ESCAPE:
      begin
        FFrame.FParts.Search.Text := '';
        SearchTimer(Sender);
        Key := 0;
      end;
    VK_DOWN:
      if FFrame.FParts.Tree.CanFocus and FFrame.FParts.Tree.Showing then
      begin
        FFrame.FParts.Tree.SetFocus;
        if (FFrame.FParts.Tree.Selected = nil) and (FFrame.FParts.Tree.Items.Count > 0) then
        begin
          FFrame.FParts.Tree.Selected := FFrame.FParts.Tree.Items.GetFirstNode;
        end;
        Key := 0;
      end;
  end;
end;

procedure TAtlasDocBrowserFrame.TEvents.TreeChange(Sender: TObject; Node: TTreeNode);
begin
  if FFrame.FUpdating or (Node = nil) then
  begin
    Exit;
  end;
  FFrame.FSelectedKey := FFrame.NodeOf(Node).Address.Key;
  if Assigned(FFrame.FHandlers.OnSelect) then
  begin
    FFrame.FHandlers.OnSelect(FFrame.NodeOf(Node).Address);
  end;
end;

procedure TAtlasDocBrowserFrame.TEvents.TreeExpanding(Sender: TObject; Node: TTreeNode;
  var AllowExpansion: Boolean);
var
  mNode: TAtlasDocNode;
begin
  mNode := FFrame.NodeOf(Node);
  // Kinder kommen mit der Seite; bis dahin bleibt der Knoten zu.
  if not FFrame.FChildren.ContainsKey(mNode.Address.Key) then
  begin
    AllowExpansion := False;
    if Assigned(FFrame.FHandlers.OnExpand) then
    begin
      FFrame.FHandlers.OnExpand(mNode.Address);
    end;
  end;
end;

procedure TAtlasDocBrowserFrame.TEvents.TreeDblClick(Sender: TObject);
begin
  SourceClick(Sender);
end;

procedure TAtlasDocBrowserFrame.TEvents.TreeKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if FFrame.HistoryKey(Key, Shift) then
  begin
    Key := 0;
  end
  else if Key = VK_RETURN then
  begin
    SourceClick(Sender);
    Key := 0;
  end;
end;

procedure TAtlasDocBrowserFrame.TEvents.TreeCustomDrawItem(Sender: TCustomTreeView; Node: TTreeNode;
  State: TCustomDrawState; var DefaultDraw: Boolean);
begin
  // Undokumentiertes grau, die Auswahl in den Farben des Themas.
  TAtlasUiTheme.RowColors(Sender.Canvas, Sender, Node.Selected, not FFrame.NodeOf(Node).Documented);
  DefaultDraw := True;
end;

procedure TAtlasDocBrowserFrame.TEvents.BoxKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if FFrame.HistoryKey(Key, Shift) then
  begin
    Key := 0;
  end;
end;

{ TAtlasDocBrowserFrame }

constructor TAtlasDocBrowserFrame.Create(AOwner: TComponent);
var
  mEvents: TEvents;
begin
  inherited Create(AOwner);
  // Der Name aus der DFM stört, wenn mehrere Frames denselben Besitzer haben.
  Name := '';
  FNodes := TList<TAtlasDocNode>.Create;
  FChildren := TDictionary<string, TArray<TAtlasDocNode>>.Create;
  mEvents := TEvents.Create(Self);
  BuildBar(Self, mEvents);
  BuildLines(Self);
  BuildMain(Self, mEvents);
  FParts.Box.OnReference :=
    procedure(ATarget: TAtlasDocTarget)
    begin
      if Assigned(FHandlers.OnReference) then
      begin
        FHandlers.OnReference(ATarget);
      end;
    end;
  FParts.Box.OnUrl :=
    procedure(AUrl: string)
    begin
      if Assigned(FHandlers.OnUrl) then
      begin
        FHandlers.OnUrl(AUrl);
      end;
    end;
  SetCommands(False, False, False, False, False);
end;

destructor TAtlasDocBrowserFrame.Destroy;
begin
  FHandlers := Default(THandlers);
  inherited Destroy;
  FChildren.Free;
  FNodes.Free;
end;

procedure TAtlasDocBrowserFrame.CreateWnd;
begin
  inherited CreateWnd;
  // Der Baum hält seine Knoten im Fenster: erst jetzt füllen.
  Rebuild;
end;

procedure TAtlasDocBrowserFrame.WMAppCommand(var AMessage: TMessage);
var
  mCommand: Integer;
begin
  mCommand := HiWord(AMessage.LParam) and not cAppCommandMask;
  if (mCommand = cAppCommandBack) and Assigned(FHandlers.OnBack) then
  begin
    FHandlers.OnBack();
    AMessage.Result := 1;
  end
  else if (mCommand = cAppCommandForward) and Assigned(FHandlers.OnForward) then
  begin
    FHandlers.OnForward();
    AMessage.Result := 1;
  end
  else
  begin
    inherited;
  end;
end;

function TAtlasDocBrowserFrame.HistoryKey(AKey: Word; AShift: TShiftState): Boolean;
begin
  Result := (ssAlt in AShift) and ((AKey = VK_LEFT) or (AKey = VK_RIGHT));
  if not Result then
  begin
    Exit;
  end;
  if (AKey = VK_LEFT) and Assigned(FHandlers.OnBack) then
  begin
    FHandlers.OnBack();
  end
  else if (AKey = VK_RIGHT) and Assigned(FHandlers.OnForward) then
  begin
    FHandlers.OnForward();
  end;
end;

function TAtlasDocBrowserFrame.NodeOf(ATreeNode: TTreeNode): TAtlasDocNode;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasDocNode);
  Result.Documented := True;
  if ATreeNode = nil then
  begin
    Exit;
  end;
  mIndex := Integer(NativeInt(ATreeNode.Data));
  if (mIndex >= 0) and (mIndex < FNodes.Count) then
  begin
    Result := FNodes[mIndex];
  end;
end;

function NodeCaption(const ANode: TAtlasDocNode): string;
begin
  Result := ANode.Name;
  if ANode.Percent >= 0 then
  begin
    Result := Format('%s  %d %%', [ANode.Name, Round(ANode.Percent)]);
  end
  else if (ANode.Address.Path <> '') and (Pos('.', ANode.Address.Path) = 0) and (ANode.Kind <> '') and
    not ANode.Expandable then
  begin
    // Routine der Unit bzw. Treffer: Art dazu.
    Result := Format('%s  (%s)', [ANode.Name, ANode.Kind]);
  end;
end;

function TAtlasDocBrowserFrame.AddNode(AParent: TTreeNode; const ANode: TAtlasDocNode): TTreeNode;
begin
  FNodes.Add(ANode);
  Result := FParts.Tree.Items.AddChildObject(AParent, NodeCaption(ANode), Pointer(NativeInt(FNodes.Count - 1)));
  Result.HasChildren := ANode.Expandable;
end;

procedure TAtlasDocBrowserFrame.AddChildren(AParent: TTreeNode; const AKey: string);
var
  mChildren: TArray<TAtlasDocNode>;
  mChild: TAtlasDocNode;
  mNode: TTreeNode;
begin
  if not FChildren.TryGetValue(AKey, mChildren) then
  begin
    Exit;
  end;
  AParent.HasChildren := Length(mChildren) > 0;
  for mChild in mChildren do
  begin
    mNode := AddNode(AParent, mChild);
    AddChildren(mNode, mChild.Address.Key);
  end;
end;

procedure TAtlasDocBrowserFrame.Rebuild;
var
  mExpanded: TDictionary<string, Boolean>;
  mItem: TTreeNode;
  mRoot: TAtlasDocNode;
  mNode, mSelected: TTreeNode;
  mTop: string;
begin
  if not FParts.Tree.HandleAllocated then
  begin
    if not HandleAllocated then
    begin
      Exit;
    end;
    FParts.Tree.HandleNeeded;
  end;
  mExpanded := TDictionary<string, Boolean>.Create;
  FUpdating := True;
  FParts.Tree.Items.BeginUpdate;
  try
    // Aufklappzustand und obersten Knoten merken (R-LISTEN-13).
    mTop := '';
    if FParts.Tree.TopItem <> nil then
    begin
      mTop := NodeOf(FParts.Tree.TopItem).Address.Key;
    end;
    for mItem in FParts.Tree.Items do
    begin
      if mItem.Expanded then
      begin
        mExpanded.AddOrSetValue(NodeOf(mItem).Address.Key, True);
      end;
    end;
    FParts.Tree.Items.Clear;
    FNodes.Clear;
    for mRoot in FRoots do
    begin
      mNode := AddNode(nil, mRoot);
      AddChildren(mNode, mRoot.Address.Key);
    end;
    mSelected := nil;
    for mItem in FParts.Tree.Items do
    begin
      if mExpanded.ContainsKey(NodeOf(mItem).Address.Key) and FChildren.ContainsKey(NodeOf(mItem).Address.Key) then
      begin
        mItem.Expanded := True;
      end;
      if NodeOf(mItem).Address.Key = FSelectedKey then
      begin
        mSelected := mItem;
      end;
      if (mTop <> '') and (NodeOf(mItem).Address.Key = mTop) then
      begin
        FParts.Tree.TopItem := mItem;
      end;
    end;
    FParts.Tree.Selected := mSelected;
  finally
    FParts.Tree.Items.EndUpdate;
    FUpdating := False;
    mExpanded.Free;
  end;
end;

function TAtlasDocBrowserFrame.FindNode(const AAddress: TAtlasDocAddress): TTreeNode;
var
  mItem: TTreeNode;
begin
  for mItem in FParts.Tree.Items do
  begin
    if NodeOf(mItem).Address.SameAs(AAddress) then
    begin
      Exit(mItem);
    end;
  end;
  Result := nil;
end;

procedure TAtlasDocBrowserFrame.ShowUnits(const ANodes: TArray<TAtlasDocNode>);
begin
  FRoots := Copy(ANodes);
  Rebuild;
end;

procedure TAtlasDocBrowserFrame.ShowHits(const ANodes: TArray<TAtlasDocNode>);
var
  mIndex: Integer;
begin
  FRoots := Copy(ANodes);
  // Treffer stehen flach; aufklappen gibt es in der Trefferliste nicht.
  for mIndex := 0 to High(FRoots) do
  begin
    FRoots[mIndex].Expandable := False;
  end;
  Rebuild;
end;

procedure TAtlasDocBrowserFrame.SetChildren(const AParent: TAtlasDocAddress; const ANodes: TArray<TAtlasDocNode>;
  AExpand: Boolean);
var
  mNode: TTreeNode;
begin
  FChildren.AddOrSetValue(AParent.Key, Copy(ANodes));
  Rebuild;
  mNode := FindNode(AParent);
  if AExpand and (mNode <> nil) and (Length(ANodes) > 0) then
  begin
    FUpdating := True;
    try
      mNode.Expanded := True;
    finally
      FUpdating := False;
    end;
  end;
end;

procedure TAtlasDocBrowserFrame.ForgetChildren;
begin
  FChildren.Clear;
end;

procedure TAtlasDocBrowserFrame.SelectAddress(const APath: TArray<TAtlasDocAddress>);
var
  mAddress: TAtlasDocAddress;
  mNode: TTreeNode;
begin
  if Length(APath) = 0 then
  begin
    Exit;
  end;
  FSelectedKey := APath[High(APath)].Key;
  FUpdating := True;
  try
    mNode := nil;
    for mAddress in APath do
    begin
      if mNode <> nil then
      begin
        mNode.Expanded := True;
      end;
      mNode := FindNode(mAddress);
      if mNode = nil then
      begin
        Break;
      end;
    end;
    if mNode <> nil then
    begin
      FParts.Tree.Selected := mNode;
      mNode.MakeVisible;
    end;
  finally
    FUpdating := False;
  end;
end;

function TAtlasDocBrowserFrame.SelectedAddress: TAtlasDocAddress;
begin
  Result := NodeOf(FParts.Tree.Selected).Address;
end;

procedure TAtlasDocBrowserFrame.ShowDoc(const ADoc: TAtlasDoc; const ASignature: TAtlasDocSignature);
begin
  FParts.Box.SetDoc(ADoc, ASignature);
end;

procedure TAtlasDocBrowserFrame.ShowEmpty(const AText: string);
begin
  FParts.Box.EmptyText := AText;
  FParts.Box.ClearDoc;
end;

procedure TAtlasDocBrowserFrame.SetMessage(const AText: string);
begin
  FParts.MessageLine.Caption := AText;
  FParts.MessageLine.Hint := AText;
  FParts.MessageLine.Visible := AText <> '';
end;

procedure TAtlasDocBrowserFrame.SetStatus(const AText: string);
begin
  FParts.Status.Caption := AText;
  FParts.Status.Hint := AText;
end;

procedure TAtlasDocBrowserFrame.SetCommands(ACanBack, ACanForward, AHasSource, ACanCreateDoc, ACanBrowse: Boolean);
begin
  FParts.Back.Enabled := ACanBack;
  FParts.Ahead.Enabled := ACanForward;
  FParts.Source.Enabled := AHasSource;
  FParts.CreateDoc.Enabled := ACanCreateDoc;
  FParts.Browser.Enabled := ACanBrowse;
end;

procedure TAtlasDocBrowserFrame.ApplyTheme;
begin
  FParts.Box.SetColors(TAtlasUiTheme.WindowColors(Self));
  FParts.Tree.Invalidate;
end;

function TAtlasDocBrowserFrame.SearchText: string;
begin
  Result := Trim(FParts.Search.Text);
end;

procedure TAtlasDocBrowserFrame.SetOptions(AOnlyUndocumented, ALinkEditor: Boolean);
begin
  FUpdating := True;
  try
    FParts.OnlyUndocumented.Checked := AOnlyUndocumented;
    FParts.LinkEditor.Checked := ALinkEditor;
  finally
    FUpdating := False;
  end;
end;

function TAtlasDocBrowserFrame.OnlyUndocumented: Boolean;
begin
  Result := FParts.OnlyUndocumented.Checked;
end;

function TAtlasDocBrowserFrame.LinkWithEditor: Boolean;
begin
  Result := FParts.LinkEditor.Checked;
end;

end.
