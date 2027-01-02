/// <summary>Inhalt des Fensters „Atlas-Doku“ (reine VCL): Leiste, Suchfeld, Baum und Doku-Box.</summary>
/// <remarks>
/// Aufbau (#2430): oben eine fließende Leiste mit
/// ◀ ▶ (Verlauf), „Zur Quelle“, „Doku anlegen“, „Im Browser öffnen“, „Nur undokumentiert“ und „Mit Editor
/// verknüpfen“; darunter eine Meldungszeile (nur mit Meldung), links das Suchfeld mit ✕ und darunter der Baum
/// Unit › Typ › Mitglied mit Abdeckung je Unit (undokumentierte Einträge grau; beide so breit wie die linke Seite und
/// mit dem Teiler verschiebbar), rechts die gesetzte Doku (TAtlasDocBrowserBox); unten Status- und Tastenzeile. Was
/// geschieht, entscheidet der Dienst (Hosting.Service) über die Handler; der Frame zeigt nur.
/// Ist das Suchfeld gefüllt, zeigt der Baum die Treffer flach; ✕ oder Esc leert es. Zurück und Vor auch mit den
/// Maustasten 4/5 (WM_APPCOMMAND) und Alt+←/→. „Nach Ordnern“ (#3885) neben „Nur undokumentiert“ schaltet auf die
/// Ordneransicht (ShowLayout); gekürzte Unit-Namen zeigen den vollen Namen im Tooltip. Die DFM ist leer, aufgebaut
/// wird im Code; der Baum braucht ein Fenster, darum hält der Frame seine Knoten selbst und füllt in CreateWnd nach.
/// </remarks>
unit Atlas.IDE.Help.DocBrowser.Hosting.Frame;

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
  Atlas.IDE.Help.DocBrowser.Contract.Outline,
  Atlas.IDE.Help.DocBrowser.Hosting.DocBox;

type
  /// <summary>Was der Dienst auf Bedienung des Fensters tut; leere Felder tun nichts.</summary>
  TAtlasDocBrowserHandlers = record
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
      ByFolder: TCheckBox;
      LinkEditor: TCheckBox;
      Side: TPanel;
      SearchRow: TPanel;
      Search: TEdit;
      ClearSearch: TButton;
      MessageLine: TLabel;
      Tree: TTreeView;
      Splitter: TSplitter;
      Box: TAtlasDocBrowserBox;
      Keys: TLabel;
      Status: TLabel;
      SearchTimer: TTimer;
    end;

    /// <summary>Oberste Ebene des Baums.</summary>
    TRoots = record
      /// <summary>Units, Projekte und Ordner bzw. Treffer der Suche.</summary>
      Nodes: TArray<TAtlasDocNode>;
      /// <summary>Flache Trefferliste? Dann hängt AddChildren nichts an, auch wenn FChildren die Kinder der Unit
      /// aus der Ordneransicht noch kennt.</summary>
      Flat: Boolean;
    end;

    /// <summary>Ereignisse der Steuerelemente; gehört dem Frame.</summary>
    TEvents = class(TComponent)
    private
      FFrame: TAtlasDocBrowserFrame;
    public
      /// <summary>Ereignisse für die Steuerelemente von AFrame; AFrame besitzt das Objekt.</summary>
      constructor Create(AFrame: TAtlasDocBrowserFrame); reintroduce;
      /// <summary>Klick auf ◀: OnBack (eine Seite zurück im Verlauf).</summary>
      procedure BackClick(Sender: TObject);
      /// <summary>Klick auf ▶: OnForward (eine Seite vor im Verlauf).</summary>
      procedure ForwardClick(Sender: TObject);
      /// <summary>„Zur Quelle“: OnOpenSource mit der gewählten Adresse; ohne Auswahl nichts.</summary>
      procedure SourceClick(Sender: TObject);
      /// <summary>„Doku anlegen“: OnCreateDoc.</summary>
      procedure CreateDocClick(Sender: TObject);
      /// <summary>„Im Browser öffnen“: OnOpenBrowser.</summary>
      procedure BrowserClick(Sender: TObject);
      /// <summary>„Nur undokumentiert“ umgeschaltet: OnFilterChanged, nicht während das Frame selbst setzt.</summary>
      procedure FilterClick(Sender: TObject);
      /// <summary>„Mit Editor verknüpfen“ umgeschaltet: OnLinkChanged, nicht während das Frame selbst setzt.</summary>
      procedure LinkClick(Sender: TObject);
      /// <summary>Suchtext geändert: zeigt ✕ und startet den Zeitgeber neu, damit erst nach einer kurzen Pause gesucht
      /// wird.</summary>
      procedure SearchChange(Sender: TObject);
      /// <summary>✕ leert das Suchfeld, sucht sofort und setzt den Fokus zurück ins Feld.</summary>
      procedure ClearSearchClick(Sender: TObject);
      /// <summary>Pause nach der letzten Taste abgelaufen: OnSearch mit dem Suchtext.</summary>
      procedure SearchTimer(Sender: TObject);
      /// <summary>Tasten im Suchfeld: Alt+←/→ Verlauf, Eingabe sucht sofort, Esc leert, ↓ springt in den
      /// Baum.</summary>
      procedure SearchKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
      /// <summary>Neuer Knoten gewählt: merkt den Schlüssel und meldet OnSelect, nicht während das Frame selbst
      /// setzt.</summary>
      procedure TreeChange(Sender: TObject; Node: TTreeNode);
      /// <summary>Hält einen Knoten ohne geladene Kinder zu und fordert die Seite über OnExpand an.</summary>
      procedure TreeExpanding(Sender: TObject; Node: TTreeNode; var AllowExpansion: Boolean);
      /// <summary>Doppelklick im Baum springt wie „Zur Quelle“ an die Deklaration.</summary>
      procedure TreeDblClick(Sender: TObject);
      /// <summary>Tooltip mit dem vollen Unit-Namen über gekürzten Units der Ordneransicht.</summary>
      procedure TreeMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
      /// <summary>Tasten im Baum: Alt+←/→ Verlauf, Eingabe wie „Zur Quelle“.</summary>
      procedure TreeKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
      /// <summary>Zeichnet undokumentierte Einträge grau und die Auswahl in den Farben des Themas.</summary>
      procedure TreeCustomDrawItem(Sender: TCustomTreeView; Node: TTreeNode; State: TCustomDrawState;
        var DefaultDraw: Boolean);
      /// <summary>Alt+←/→ in der Doku-Box blättern im Verlauf.</summary>
      procedure BoxKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    end;
  private
    FParts: TParts;
    FHandlers: TAtlasDocBrowserHandlers;
    /// <summary>Gezeigte Knoten; TTreeNode.Data ist die Nummer darin.</summary>
    FNodes: TList<TAtlasDocNode>;
    /// <summary>Wurzeln und geladene Kinder je Schlüssel; daraus baut CreateWnd neu.</summary>
    FRoots: TRoots;
    FChildren: TDictionary<string, TArray<TAtlasDocNode>>;
    FSelectedKey: string;
    FUpdating: Boolean;
    /// <summary>Maustasten 4 und 5 (WM_APPCOMMAND Zurück/Vor) blättern im Verlauf.</summary>
    procedure WMAppCommand(var AMessage: TMessage); message WM_APPCOMMAND;
    /// <summary>Neuer Baumknoten für ANode unter AParent (nil = Wurzel); Data ist die Nummer in FNodes.</summary>
    function AddNode(AParent: TTreeNode; const ANode: TAtlasDocNode): TTreeNode;
    /// <summary>Hängt die geladenen Kinder zum Schlüssel AKey rekursiv unter AParent; ohne geladene Kinder
    /// nichts.</summary>
    procedure AddChildren(AParent: TTreeNode; const AKey: string);
    /// <summary>Baumknoten zu AAddress; nil, wenn er nicht im Baum steht.</summary>
    function FindNode(const AAddress: TAtlasDocAddress): TTreeNode;
    /// <summary>Baut den Baum aus FRoots und FChildren neu; Aufklappzustand, oberster Knoten und Auswahl
    /// bleiben.</summary>
    procedure Rebuild;
    /// <summary>Ersetzt die Kinder von AParent durch die geladenen; Aufklappzustand und Auswahl darunter
    /// bleiben.</summary>
    procedure ReplaceChildren(AParent: TTreeNode);
    /// <summary>Knoten zum Baumknoten ATreeNode; bei nil ein leerer Knoten, der als dokumentiert gilt.</summary>
    function NodeOf(ATreeNode: TTreeNode): TAtlasDocNode;
    /// <summary>Alt+←/→ (Verlauf); True, wenn behandelt.</summary>
    function HistoryKey(AKey: Word; AShift: TShiftState): Boolean;
  protected
    procedure CreateWnd; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Baum aus IAtlasDocOutline.Layout: Wurzeln (Units, Projekte bzw. Ordner der Ordneransicht, #3885) und
    /// die festen Kinder der Projekte und Ordner, deren Aufklappen nichts lädt; geladene Kinder, aufgeklappte Knoten
    /// und Auswahl bleiben, soweit es sie gibt.</summary>
    procedure ShowLayout(const ALayout: TAtlasDocLayout);
    /// <summary>Treffer der Suche flach als Wurzeln.</summary>
    procedure ShowHits(const ANodes: TArray<TAtlasDocNode>);
    /// <summary>Kinder des Knotens AParent (geladen bzw. neu gefiltert); AExpand klappt ihn auf.</summary>
    procedure SetChildren(const AParent: TAtlasDocAddress; const ANodes: TArray<TAtlasDocNode>; AExpand: Boolean);
    /// <summary>Geladene Kinder vergessen (neuer Baum).</summary>
    procedure ForgetChildren;
    /// <summary>Knoten zu AAddress wählen und den Weg dahin aufklappen, ohne OnSelect.</summary>
    procedure SelectAddress(const APath: TArray<TAtlasDocAddress>);
    /// <summary>Adresse des gewählten Knotens; leer ohne Auswahl.</summary>
    function SelectedAddress: TAtlasDocAddress;
    /// <summary>Zeigt ADoc in der Doku-Box; ASignature ordnet die Parameter.</summary>
    procedure ShowDoc(const ADoc: TAtlasDoc; const ASignature: TAtlasDocSignature);
    /// <summary>Leert die Doku-Box und zeigt AText als Leertext.</summary>
    procedure ShowEmpty(const AText: string);
    /// <summary>Meldung über dem Baum; '' blendet sie aus.</summary>
    procedure SetMessage(const AText: string);
    /// <summary>Zeile unter dem Baum (Abdeckung, Anzahl); '' leert sie.</summary>
    procedure SetStatus(const AText: string);
    /// <summary>Schaltet die Knöpfe der Leiste nach dem Zustand von Verlauf und Auswahl frei.</summary>
    procedure SetCommands(ACanBack, ACanForward, AHasSource, ACanCreateDoc, ACanBrowse: Boolean);
    /// <summary>Setzt die Farben des IDE-Themas in der Doku-Box und zeichnet den Baum neu.</summary>
    procedure ApplyTheme;
    /// <summary>Suchtext ohne Leerzeichen am Rand.</summary>
    function SearchText: string;
    /// <summary>Schalter setzen, ohne OnFilterChanged bzw. OnLinkChanged; AByFolder „Nach Ordnern“ (#3885).
    /// </summary>
    procedure SetOptions(AOnlyUndocumented, ALinkEditor, AByFolder: Boolean);
    /// <summary>Ist „Nur undokumentiert“ gewählt?</summary>
    function OnlyUndocumented: Boolean;
    /// <summary>Ordneransicht gewählt; ausgeblendet (Leiste anpassen) gilt die flache Ansicht.</summary>
    function ByFolder: Boolean;
    /// <summary>Ist „Mit Editor verknüpfen“ gewählt?</summary>
    function LinkWithEditor: Boolean;
    /// <summary>Handler setzen; Default(TAtlasDocBrowserHandlers) löst das Fenster vom Dienst.</summary>
    procedure SetHandlers(const AHandlers: TAtlasDocBrowserHandlers);
    /// <summary>Suchfeld über dem Baum.</summary>
    property Search: TEdit read FParts.Search;
    /// <summary>Baum Unit › Typ › Mitglied.</summary>
    property Tree: TTreeView read FParts.Tree;
    /// <summary>Doku-Box rechts.</summary>
    property Box: TAtlasDocBrowserBox read FParts.Box;
  end;

implementation

uses
  Atlas.Vcl.Controls.SplitPane,
  Winapi.Windows,
  System.Math,
  System.UITypes,
  Vcl.Graphics,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Help.DocBrowser.Hosting.Texts,
  Atlas.Vcl.Controls.BarCustomizer;

{$R *.dfm}

const
  /// <summary>Breiten bei 96 dpi: Verlaufsknöpfe, Befehle (Textbreite + 32 am längeren Text).</summary>
  cHistoryWidth = 32;
  cSourceWidth = 100;
  cCreateDocWidth = 100;
  cBrowserWidth = 120;
  /// <summary>Knopf ✕ rechts im Suchfeld und Höhe der Suchzeile, 96 dpi.</summary>
  cClearWidth = 24;
  cSearchRowHeight = 23;
  /// <summary>Abstand zwischen Suchzeile und Baum, 96 dpi.</summary>
  cSearchGap = 3;
  cClearCaption = '✕';
  /// <summary>Kontrollkästchen: Textbreite + 24 am längeren Text.</summary>
  cUndocumentedWidth = 150;
  cByFolderWidth = 110;
  cLinkWidth = 160;
  /// <summary>Breite des Baums beim ersten Anlegen und kleinste beim Ziehen, 96 dpi.</summary>
  cTreeWidth = 260;
  cTreeMinWidth = 120;
  /// <summary>Höhe der Meldungs-, Status- und Tastenzeile bei 96 dpi.</summary>
  cLineHeight = 16;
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
  AFrame.FParts.ByFolder := NewCheck(AFrame, DocText(TAtlasDocBrowserTextId.ByFolder), cByFolderWidth,
    AEvents.FilterClick);
  AFrame.FParts.ByFolder.Hint := DocText(TAtlasDocBrowserTextId.ByFolderHint);
  AFrame.FParts.ByFolder.ShowHint := True;
  AFrame.FParts.LinkEditor := NewCheck(AFrame, DocText(TAtlasDocBrowserTextId.LinkWithEditor), cLinkWidth,
    AEvents.LinkClick);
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
  Result.Height := Result.ScaleValue(cLineHeight);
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

/// <summary>Randloser Behälter ohne Beschriftung; Parent setzt der Aufrufer nach Lage und Größe.</summary>
function NewPanel(AFrame: TFrameOf): TPanel;
begin
  Result := TPanel.Create(AFrame);
  Result.BevelOuter := bvNone;
  Result.ShowCaption := False;
end;

/// <summary>Suchzeile über dem Baum: Feld und ✕ (nur mit Text sichtbar).</summary>
procedure BuildSearch(AFrame: TFrameOf; AEvents: TFrameOf.TEvents);
var
  mRow: TPanel;
  mEdit: TEdit;
  mClear: TButton;
begin
  // alTop: Top und Height vor Align und Parent.
  mRow := NewPanel(AFrame);
  mRow.Top := 0;
  mRow.Height := mRow.ScaleValue(cSearchRowHeight);
  mRow.Align := alTop;
  mRow.Parent := AFrame.FParts.Side;
  AFrame.FParts.SearchRow := mRow;
  mClear := TButton.Create(AFrame);
  mClear.Width := mClear.ScaleValue(cClearWidth);
  mClear.Align := alRight;
  mClear.Parent := mRow;
  mClear.Caption := cClearCaption;
  mClear.Hint := DocText(TAtlasDocBrowserTextId.ClearSearch);
  mClear.ShowHint := True;
  mClear.TabStop := False;
  mClear.Visible := False;
  mClear.OnClick := AEvents.ClearSearchClick;
  AFrame.FParts.ClearSearch := mClear;
  mEdit := TEdit.Create(AFrame);
  mEdit.Align := alClient;
  mEdit.Parent := mRow;
  mEdit.TextHint := DocText(TAtlasDocBrowserTextId.SearchHint);
  mEdit.OnChange := AEvents.SearchChange;
  mEdit.OnKeyDown := AEvents.SearchKeyDown;
  AFrame.FParts.Search := mEdit;
end;

procedure BuildMain(AFrame: TFrameOf; AEvents: TFrameOf.TEvents);
var
  mSide: TPanel;
  mTree: TTreeView;
  mBox: TAtlasDocBrowserBox;
begin
  // Linke Seite: Suchzeile und Baum; der Teiler verschiebt beide zusammen.
  mSide := NewPanel(AFrame);
  mSide.Width := mSide.ScaleValue(cTreeWidth);
  mSide.Align := alLeft;
  mSide.AlignWithMargins := True;
  mSide.Parent := AFrame;
  AFrame.FParts.Side := mSide;
  BuildSearch(AFrame, AEvents);
  mTree := TTreeView.Create(AFrame);
  mTree.Parent := mSide;
  mTree.Align := alClient;
  mTree.AlignWithMargins := True;
  mTree.Margins.SetBounds(0, mTree.ScaleValue(cSearchGap), 0, 0);
  mTree.ReadOnly := True;
  mTree.RowSelect := True;
  mTree.HideSelection := False;
  mTree.ShowHint := True;
  mTree.OnChange := AEvents.TreeChange;
  mTree.OnExpanding := AEvents.TreeExpanding;
  mTree.OnDblClick := AEvents.TreeDblClick;
  mTree.OnMouseMove := AEvents.TreeMouseMove;
  mTree.OnKeyDown := AEvents.TreeKeyDown;
  mTree.OnCustomDrawItem := AEvents.TreeCustomDrawItem;
  AFrame.FParts.Tree := mTree;
  AFrame.FParts.Splitter := TAtlasSplitPane.Place(AFrame, AFrame, mSide, alLeft, cTreeMinWidth);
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
  FFrame.FParts.ClearSearch.Visible := FFrame.FParts.Search.Text <> '';
  FFrame.FParts.SearchTimer.Enabled := False;
  FFrame.FParts.SearchTimer.Enabled := True;
end;

procedure TAtlasDocBrowserFrame.TEvents.ClearSearchClick(Sender: TObject);
begin
  FFrame.FParts.Search.Text := '';
  SearchTimer(Sender);
  if FFrame.FParts.Search.CanFocus and FFrame.FParts.Search.Showing then
  begin
    FFrame.FParts.Search.SetFocus;
  end;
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

procedure TAtlasDocBrowserFrame.TEvents.TreeMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  mNode: TAtlasDocNode;
  mHint: string;
begin
  // Gekürzte Units der Ordneransicht (#3885): voller Name im Tooltip.
  mNode := FFrame.NodeOf(FFrame.FParts.Tree.GetNodeAt(X, Y));
  mHint := '';
  if mNode.ShortName <> '' then
  begin
    mHint := mNode.Name;
  end;
  if mHint <> FFrame.FParts.Tree.Hint then
  begin
    FFrame.FParts.Tree.Hint := mHint;
    Application.CancelHint;
  end;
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

/// <summary>Leiste anpassen (#3546): Knopfleiste, Tasten- und Statuszeile; ausgeblendete Filter wirken nicht.
/// </summary>
procedure CustomizeBar(AFrame: TAtlasDocBrowserFrame);
var
  mBars: TAtlasBarCustomizer;
begin
  mBars := TAtlasBarCustomizer.Create(AFrame, 'help.docBrowser');
  mBars.AddControl('back', AFrame.FParts.Back);
  mBars.AddControl('forward', AFrame.FParts.Ahead);
  mBars.AddControl('source', AFrame.FParts.Source);
  mBars.AddControl('createDoc', AFrame.FParts.CreateDoc);
  mBars.AddControl('browser', AFrame.FParts.Browser);
  mBars.EndGroup;
  mBars.AddControl('onlyUndocumented', AFrame.FParts.OnlyUndocumented);
  mBars.SetOnHide('onlyUndocumented',
    procedure
    begin
      AFrame.FParts.OnlyUndocumented.Checked := False;
    end);
  mBars.AddControl('byFolder', AFrame.FParts.ByFolder);
  mBars.SetOnHide('byFolder',
    procedure
    begin
      AFrame.FParts.ByFolder.Checked := False;
    end);
  mBars.AddControl('linkEditor', AFrame.FParts.LinkEditor);
  mBars.Add('search', TAtlasBarCustomizer.Text(TAtlasBarTextId.SearchField), [AFrame.FParts.SearchRow]);
  mBars.SetOnHide('search',
    procedure
    begin
      AFrame.FParts.Search.Text := '';
    end);
  mBars.EndGroup;
  mBars.Add('keys', TAtlasBarCustomizer.Text(TAtlasBarTextId.KeyLine), [AFrame.FParts.Keys]);
  mBars.Add('status', TAtlasBarCustomizer.Text(TAtlasBarTextId.StatusLine), [AFrame.FParts.Status]);
  mBars.AddBars([AFrame.FParts.Bar]);
  mBars.AttachMenu(AFrame.FParts.Tree);
  mBars.AttachMenu(AFrame.FParts.Keys);
  mBars.AttachMenu(AFrame.FParts.Status);
  mBars.Load;
end;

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
  CustomizeBar(Self);
end;

destructor TAtlasDocBrowserFrame.Destroy;
begin
  FHandlers := Default(TAtlasDocBrowserHandlers);
  // Der Baum zeichnet beim Abbau nicht mehr über NodeOf.
  FParts.Tree.OnCustomDrawItem := nil;
  FParts.Tree.OnChange := nil;
  FParts.Tree.OnExpanding := nil;
  FParts.Tree.OnMouseMove := nil;
  FreeAndNil(FChildren);
  FreeAndNil(FNodes);
  inherited Destroy;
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
  if (ATreeNode = nil) or (FNodes = nil) then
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
    // In der Ordneransicht steht die Unit gekürzt da (#3885); der volle Name im Tooltip und rechts.
    if ANode.ShortName <> '' then
    begin
      Result := ANode.ShortName;
    end;
    Result := Format('%s  %d %%', [Result, Trunc(ANode.Percent)]);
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
  if FRoots.Flat or not FChildren.TryGetValue(AKey, mChildren) then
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

/// <summary>Merkt Aufklappzustand und obersten Knoten, damit der Baum nach dem Neuaufbau nicht springt.</summary>
procedure RememberTree(AFrame: TFrameOf; AExpanded: TDictionary<string, Boolean>; out ATop: string);
var
  mItem: TTreeNode;
begin
  ATop := '';
  if AFrame.FParts.Tree.TopItem <> nil then
  begin
    ATop := AFrame.NodeOf(AFrame.FParts.Tree.TopItem).Address.Key;
  end;
  for mItem in AFrame.FParts.Tree.Items do
  begin
    if mItem.Expanded then
    begin
      AExpanded.AddOrSetValue(AFrame.NodeOf(mItem).Address.Key, True);
    end;
  end;
end;

/// <summary>Gemerkten Zustand wiederherstellen und die Auswahl setzen.</summary>
procedure RestoreTree(AFrame: TFrameOf; AExpanded: TDictionary<string, Boolean>; const ATop: string);
var
  mItem, mSelected: TTreeNode;
  mKey: string;
begin
  mSelected := nil;
  for mItem in AFrame.FParts.Tree.Items do
  begin
    mKey := AFrame.NodeOf(mItem).Address.Key;
    if AExpanded.ContainsKey(mKey) and AFrame.FChildren.ContainsKey(mKey) then
    begin
      mItem.Expanded := True;
    end;
    if mKey = AFrame.FSelectedKey then
    begin
      mSelected := mItem;
    end;
    if (ATop <> '') and (mKey = ATop) then
    begin
      AFrame.FParts.Tree.TopItem := mItem;
    end;
  end;
  AFrame.FParts.Tree.Selected := mSelected;
end;

procedure TAtlasDocBrowserFrame.Rebuild;
var
  mExpanded: TDictionary<string, Boolean>;
  mRoot: TAtlasDocNode;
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
    RememberTree(Self, mExpanded, mTop);
    FParts.Tree.Items.Clear;
    FNodes.Clear;
    for mRoot in FRoots.Nodes do
    begin
      AddChildren(AddNode(nil, mRoot), mRoot.Address.Key);
    end;
    RestoreTree(Self, mExpanded, mTop);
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

procedure TAtlasDocBrowserFrame.ShowLayout(const ALayout: TAtlasDocLayout);
var
  mBranch: TAtlasDocBranch;
begin
  FRoots.Flat := False;
  FRoots.Nodes := Copy(ALayout.Roots);
  for mBranch in ALayout.Branches do
  begin
    FChildren.AddOrSetValue(mBranch.Node.Address.Key, Copy(mBranch.Children));
  end;
  Rebuild;
end;

procedure TAtlasDocBrowserFrame.ShowHits(const ANodes: TArray<TAtlasDocNode>);
var
  mIndex: Integer;
begin
  FRoots.Flat := True;
  FRoots.Nodes := Copy(ANodes);
  // Treffer stehen flach; aufklappen gibt es in der Trefferliste nicht.
  for mIndex := 0 to High(FRoots.Nodes) do
  begin
    FRoots.Nodes[mIndex].Expandable := False;
  end;
  Rebuild;
end;

/// <summary>Unter AParent aufgeklappte Knoten und die Auswahl merken (Schlüssel).</summary>
procedure RememberSubtree(AFrame: TFrameOf; AParent: TTreeNode; AExpanded: TDictionary<string, Boolean>;
  out ASelected: string);
var
  mItem: TTreeNode;
begin
  ASelected := '';
  mItem := AParent.GetNext;
  while (mItem <> nil) and mItem.HasAsParent(AParent) do
  begin
    if mItem.Expanded then
    begin
      AExpanded.AddOrSetValue(AFrame.NodeOf(mItem).Address.Key, True);
    end;
    if mItem.Selected then
    begin
      ASelected := AFrame.NodeOf(mItem).Address.Key;
    end;
    mItem := mItem.GetNext;
  end;
end;

/// <summary>Gemerkten Zustand unter AParent wiederherstellen.</summary>
procedure RestoreSubtree(AFrame: TFrameOf; AParent: TTreeNode; AExpanded: TDictionary<string, Boolean>;
  const ASelected: string);
var
  mItem: TTreeNode;
  mKey: string;
begin
  mItem := AParent.GetNext;
  while (mItem <> nil) and mItem.HasAsParent(AParent) do
  begin
    mKey := AFrame.NodeOf(mItem).Address.Key;
    if AExpanded.ContainsKey(mKey) and AFrame.FChildren.ContainsKey(mKey) then
    begin
      mItem.Expanded := True;
    end;
    if (ASelected <> '') and (mKey = ASelected) then
    begin
      AFrame.FParts.Tree.Selected := mItem;
    end;
    mItem := mItem.GetNext;
  end;
end;

/// <summary>Kinder nur dieses Knotens neu setzen. Den ganzen Baum neu aufzubauen (Rebuild) kostet in einer
/// Projektgruppe mit Tausenden Knoten bei jeder geladenen Seite Sekunden im Hauptthread.</summary>
procedure TAtlasDocBrowserFrame.ReplaceChildren(AParent: TTreeNode);
var
  mExpanded: TDictionary<string, Boolean>;
  mSelected: string;
begin
  mExpanded := TDictionary<string, Boolean>.Create;
  FUpdating := True;
  FParts.Tree.Items.BeginUpdate;
  try
    RememberSubtree(Self, AParent, mExpanded, mSelected);
    AParent.DeleteChildren;
    AddChildren(AParent, NodeOf(AParent).Address.Key);
    RestoreSubtree(Self, AParent, mExpanded, mSelected);
  finally
    FParts.Tree.Items.EndUpdate;
    FUpdating := False;
    mExpanded.Free;
  end;
end;

procedure TAtlasDocBrowserFrame.SetChildren(const AParent: TAtlasDocAddress; const ANodes: TArray<TAtlasDocNode>;
  AExpand: Boolean);
var
  mItem: TTreeNode;
  mTargets: TList<TTreeNode>;
  mTarget: TTreeNode;
begin
  FChildren.AddOrSetValue(AParent.Key, Copy(ANodes));
  if not FParts.Tree.HandleAllocated then
  begin
    Rebuild;
    Exit;
  end;
  // Dieselbe Unit steht in einer Projektgruppe unter jedem Projekt, das sie enthält: alle Stellen.
  mTargets := TList<TTreeNode>.Create;
  try
    for mItem in FParts.Tree.Items do
    begin
      if NodeOf(mItem).Address.SameAs(AParent) then
      begin
        mTargets.Add(mItem);
      end;
    end;
    for mTarget in mTargets do
    begin
      ReplaceChildren(mTarget);
    end;
    if AExpand and (mTargets.Count > 0) and (Length(ANodes) > 0) then
    begin
      FUpdating := True;
      try
        mTargets[0].Expanded := True;
      finally
        FUpdating := False;
      end;
    end;
  finally
    mTargets.Free;
  end;
end;

procedure TAtlasDocBrowserFrame.ForgetChildren;
begin
  FChildren.Clear;
end;

/// <summary>Projekt- und Ordnerknoten über ANode aufklappen.</summary>
procedure ExpandParents(ANode: TTreeNode);
var
  mParent: TTreeNode;
begin
  mParent := ANode.Parent;
  while mParent <> nil do
  begin
    if not mParent.Expanded then
    begin
      mParent.Expanded := True;
    end;
    mParent := mParent.Parent;
  end;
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
      // Die Unit liegt in der Ordneransicht unter Projekt und Ordnern (#3885): den Weg dahin aufklappen.
      ExpandParents(mNode);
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

procedure TAtlasDocBrowserFrame.SetOptions(AOnlyUndocumented, ALinkEditor, AByFolder: Boolean);
begin
  FUpdating := True;
  try
    FParts.OnlyUndocumented.Checked := AOnlyUndocumented;
    FParts.LinkEditor.Checked := ALinkEditor;
    FParts.ByFolder.Checked := AByFolder;
  finally
    FUpdating := False;
  end;
end;

function TAtlasDocBrowserFrame.OnlyUndocumented: Boolean;
begin
  // Ausgeblendet (Leiste anpassen, #3546) wirkt der Filter nicht.
  Result := FParts.OnlyUndocumented.Checked and FParts.OnlyUndocumented.Visible;
end;

function TAtlasDocBrowserFrame.ByFolder: Boolean;
begin
  Result := FParts.ByFolder.Checked and FParts.ByFolder.Visible;
end;

function TAtlasDocBrowserFrame.LinkWithEditor: Boolean;
begin
  Result := FParts.LinkEditor.Checked;
end;

procedure TAtlasDocBrowserFrame.SetHandlers(const AHandlers: TAtlasDocBrowserHandlers);
begin
  FHandlers := AHandlers;
end;

end.
