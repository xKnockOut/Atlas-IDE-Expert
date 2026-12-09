unit Atlas.IDE.Tests.Testing.Hosting.ExplorerFrame;

// Inhalt des Fensters „Atlas-Tests“ (#1776), reine VCL:
// - oben (TAtlasTestsExplorerBar) die Wahl des Testprojekts (nur bei
//   mehreren), die Knöpfe „Alle ausführen“, „Ausgewählte ausführen“,
//   „Ausgewählte debuggen“ und „Neu einlesen“, darunter Filter, Suchfeld und
//   Statuszeile,
// - der Baum Testunit → Fixture → Test → Fall mit einem farbigen Punkt je
//   Zeile (grün, rot, gelb, grau, grauer Ring für veraltet), Mehrfachauswahl
//   mit Strg und Umschalt,
// - unter dem Baum der Tastenhinweis, darunter der Teiler und die
//   Einzelheiten zum gewählten Test (Meldung, erwartet, erhalten, Stacktrace)
//   und daneben als Reiter sein Protokoll (#2168), beides in
//   Atlas.IDE.Tests.Testing.Hosting.ExplorerDetails.
// Größen: Der Baum nimmt den freien Platz. Die Einzelheiten behalten die
// gezogene Höhe, geben bei kleinem Fenster aber nach, bis der Baum seine
// Mindesthöhe hat (TAtlasTestExplorerLayout); wird das Fenster wieder größer,
// kehren sie zur gezogenen Höhe zurück. Knöpfe und Filter brechen bei
// schmalem Fenster um, die Statuszeile kürzt mit „…“. Bei einem DPI-Wechsel
// werden die Punktbilder neu gezeichnet.
// Unter den Leisten die Testlisten (#2167, Atlas.IDE.Tests.Testing.Hosting.ListBar).
// Tasten im Baum: Enter springt zum Test, Strg+R führt die Auswahl aus,
// Strg+D debuggt sie. Die IDE-Schicht (Atlas.IDE.Tests.Testing.ExplorerController) setzt die
// Zeilen und die Ereignisse (SetHandlers). Die DFM ist leer; aufgebaut wird
// im Code, gefüllt erst mit Fenster (CreateWnd).

interface

uses
  Atlas.Vcl.Controls.FilterBar,
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.ImgList,
  Vcl.Forms,
  Atlas.IDE.Tests.Testing.Contract.Lists,
  Atlas.IDE.Tests.Testing.Contract.Explorer,
  Atlas.IDE.Tests.Testing.Hosting.ExplorerDetails,
  Atlas.IDE.Tests.Testing.Hosting.ListBar,
  Atlas.Vcl.Controls.BarCustomizer,
  Atlas.Vcl.Forms.FillFrame;

type
  /// <summary>Obere Leisten des Fensters: Testprojekt, Knöpfe, Filter, Suche und Statuszeile. Die Steuerelemente
  /// gehören dem Frame und liegen auf ihm.</summary>
  TAtlasTestsExplorerBar = class(TComponent)
  private
    FFrame: TCustomFrame;
    FProjectBar: TPanel;
    FProject: TComboBox;
    FRunAll: TButton;
    FRunSelected: TButton;
    FDebugSelected: TButton;
    FRefresh: TButton;
    FFilterChecks: array[TAtlasTestFilter] of TCheckBox;
    FSearchBar: TAtlasFilterBar;
    FSearch: TEdit;
    FStatus: TLabel;
    FStatusBar: TPanel;
    /// <summary>Fließende Leisten (Knöpfe, Filter) für „Leiste anpassen“.</summary>
    FFlows: TArray<TWinControl>;
    FBars: TAtlasBarCustomizer;
    FProjects: TArray<string>;
    FProjectIndex: Integer;
    FHandlers: TAtlasTestsExplorerHandlers;
    function Scaled96(AValue: Integer): Integer;
    function NewPanel(ATop, AHeight: Integer): TPanel;
    function NewFlow(ATop: Integer): TFlowPanel;
    function TextWidth(const AText: string): Integer;
    function NewButton(AParent: TWinControl; ALeft: Integer; const ACaption: string): TButton;
    procedure BuildProjectRow;
    function BuildButtonRow(ATop: Integer): Integer;
    function BuildFilterRow(ATop: Integer): Integer;
    procedure ButtonClick(Sender: TObject);
    procedure FilterChange(Sender: TObject);
    procedure ProjectChange(Sender: TObject);
    /// <summary>Leiste anpassen (#3546): Elemente beim Baustein melden; geladen wird im Frame.</summary>
    procedure CustomizeBar;
  public
    /// <summary>Leisten oben auf AFrame anlegen.</summary>
    constructor Create(AFrame: TCustomFrame); reintroduce;
    procedure SetProjects(const ANames: TArray<string>; AIndex: Integer);
    /// <summary>Liste der Testprojekte füllen (braucht ein Fenster).</summary>
    procedure FillProjects;
    procedure SetStatus(const AStatus: string);
    procedure SetBusy(ABusy: Boolean);
    function Filters: TAtlasTestFilters;
    /// <summary>Genau die Filter AFilters ankreuzen (Befehl „Wackelnde Tests zeigen“, #1773); meldet OnFilter
    /// einmal.</summary>
    procedure SetFilters(AFilters: TAtlasTestFilters);
    function SearchText: string;
    property Handlers: TAtlasTestsExplorerHandlers read FHandlers write FHandlers;
    property StatusLabel: TLabel read FStatus;
    property Bars: TAtlasBarCustomizer read FBars;
  end;

  /// <summary>Teiler über den Einzelheiten: merkt die zuletzt gezogene Höhe und passt sie an den Platz neben dem
  /// Baum an (TAtlasTestExplorerLayout).</summary>
  TAtlasTestsDetailsSplit = class(TComponent)
  private
    FFrame: TCustomFrame;
    FDetails: TPanel;
    FTreeArea: TPanel;
    /// <summary>Höhe der Einzelheiten, die zuletzt gezogen wurde (Pixel bei CurrentPPI).</summary>
    FWanted: Integer;
    procedure Moved(Sender: TObject);
    procedure SetTreeArea(AValue: TPanel);
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    /// <summary>Teiler über ADetails in AFrame anlegen; gehört AFrame.</summary>
    constructor CreateIn(AFrame: TCustomFrame; ADetails: TPanel);
    /// <summary>Höhe der Einzelheiten an den Platz anpassen; ohne Baumfläche nichts.</summary>
    procedure Fit;
    /// <summary>Gewünschte Höhe mit AM/AD skalieren.</summary>
    procedure Scale(AM, AD: Integer);
    property TreeArea: TPanel read FTreeArea write SetTreeArea;
  end;

  /// <summary>Inhalt des Fensters; als IAtlasTestsExplorerView ohne Referenzzählung (TComponent), er gehört dem
  /// Fenster.</summary>
  TAtlasTestsExplorerFrame = class(TAtlasFillFrame, IAtlasTestsExplorerView)
  private
    FBar: TAtlasTestsExplorerBar;
    FListBar: TAtlasTestsListBar;
    FTree: TTreeView;
    FDetails: TAtlasTestsExplorerDetails;
    FSplit: TAtlasTestsDetailsSplit;
    FImages: TImageList;
    FRows: TArray<TAtlasTestRow>;
    FHandlers: TAtlasTestsExplorerHandlers;
    /// <summary>Baum mit dem Tastenhinweis darunter; nimmt den übrigen Platz.</summary>
    procedure BuildTree;
    /// <summary>Baumknoten zu FRows anlegen; Index je Zeile in AItems, der früher fokussierte Knoten in
    /// AFocusItem.</summary>
    procedure AddItems(AFocused: Integer; out AItems: TArray<TTreeNode>; out AFocusItem: TTreeNode);
    /// <summary>Testunits und Fixtures aufklappen, die früher gewählten Knoten wieder wählen.</summary>
    procedure Restore(const AItems: TArray<TTreeNode>; const AWasSelected: TArray<Integer>);
    procedure TreeDblClick(Sender: TObject);
    procedure TreeKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure TreeChange(Sender: TObject; Node: TTreeNode);
  protected
    procedure FillControls; override;
    procedure Resize; override;
    procedure ChangeScale(AM, AD: Integer; AIsDpiChange: Boolean); override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <inheritdoc/>
    procedure SetHandlers(const AHandlers: TAtlasTestsExplorerHandlers);
    /// <inheritdoc/>
    procedure SetProjects(const ANames: TArray<string>; AIndex: Integer);
    /// <inheritdoc/>
    procedure SetRows(const ARows: TArray<TAtlasTestRow>; const AStatus: string);
    /// <inheritdoc/>
    procedure SetStatus(const AStatus: string);
    /// <inheritdoc/>
    procedure SetDetails(const ALines: TArray<TAtlasTestStackLine>);
    /// <inheritdoc/>
    procedure SetLog(const ALines: TArray<TAtlasTestStackLine>; ACount: Integer; AEnabled: Boolean);
    /// <inheritdoc/>
    procedure SetPinCase(AOffered: Boolean);
    /// <inheritdoc/>
    procedure SetBusy(ABusy: Boolean);
    function Filters: TAtlasTestFilters;
    function SearchText: string;
    /// <inheritdoc/>
    function SelectedNodes: TArray<Integer>;
    /// <inheritdoc/>
    function FocusedNode: Integer;
    procedure SetFilters(AFilters: TAtlasTestFilters);
    procedure SetSeriesHandlers(const AHandlers: TAtlasTestsSeriesHandlers);
    procedure SetListHandlers(const AHandlers: TAtlasTestsListHandlers);
    procedure SetListsActive(AActive: Boolean);
    procedure SetLists(const ALists: TArray<TAtlasTestsListTab>; ACurrent: Integer);
    procedure SetListHeader(const AList: TAtlasTestList; AInList, ATotal: Integer);
    property Bar: TAtlasTestsExplorerBar read FBar;
    property ListBar: TAtlasTestsListBar read FListBar;
    property Tree: TTreeView read FTree;
    property Details: TAtlasTestsExplorerDetails read FDetails;
  end;

implementation

uses
  Atlas.Vcl.Controls.SplitPane,
  Atlas.IDE.Tests.Testing.Hosting.Texts,
  Atlas.IDE.Tests.Testing.Hosting.ListText,
  Atlas.IDE.Tests.Testing.Hosting.SeriesMenu,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Plugin.Calls.Optional;

{$R *.dfm}

type
  /// <summary>Zugriff auf die geschützte Schrift des Frames (E2362).</summary>
  TControlAccess = class(TControl);

const
  cBarHeight = 30;
  cGap = 6;
  cLabelWidth = 80;
  cComboWidth = 240;
  cButtonWidth = 140;
  cCheckWidth = 110;
  /// <summary>Kästchen eines Häkchens samt Abstand zum Text, logische Pixel.</summary>
  cCheckBox = 24;

  cSearchWidth = 180;
  cDetailsHeight = 140;
  /// <summary>Mindesthöhen von Baum (etwa vier Zeilen und der Tastenhinweis) und Einzelheiten, logische Pixel.
  /// </summary>
  cMinTreeHeight = 100;
  cMinDetailsHeight = 60;
  cSplitterHeight = 4;
  cDotSize = 16;
  /// <summary>Abstand des Punkts zum Rand: ein Viertel der Bildgröße.</summary>
  cDotInsetDivisor = 4;
  cBasePpi = 96;
  /// <summary>Farben der Punkte in der Reihenfolge von TAtlasTestNodeState.</summary>
  cStateColors: array[TAtlasTestNodeState] of TColor = ($00909090, $004BA02E, $00493AD7, $0009ABDB, $00909090,
    $00AD448E);
  /// <summary>Hintergrund der Punktbilder, wird durchsichtig.</summary>
  cMaskColor = clFuchsia;

const
  /// <summary>Kennungen der Filter für „Leiste anpassen“ (#3546).</summary>
  cFilterIds: array[TAtlasTestFilter] of string = ('failed', 'notRun', 'stale', 'slow', 'flaky');

/// <summary>Ausgeblendeter Filter: nicht angekreuzt, filtert also nicht.</summary>
function UncheckProc(ACheck: TCheckBox): TProc;
begin
  Result :=
    procedure
    begin
      ACheck.Checked := False;
    end;
end;

/// <summary>Ausgeblendete Suche: leer.</summary>
function ClearProc(AEdit: TEdit): TProc;
begin
  Result :=
    procedure
    begin
      AEdit.Text := '';
    end;
end;

{ TAtlasTestsExplorerBar }

constructor TAtlasTestsExplorerBar.Create(AFrame: TCustomFrame);
var
  mStatusBar: TPanel;
  mTop: Integer;
begin
  inherited Create(AFrame);
  FFrame := AFrame;
  FProjectIndex := -1;
  BuildProjectRow;
  mTop := BuildButtonRow(FProjectBar.Top + FProjectBar.Height);
  mTop := BuildFilterRow(mTop);
  mStatusBar := NewPanel(mTop, Scaled96(cBarHeight - cGap));
  FStatusBar := mStatusBar;
  // Volle Breite und mit „…“ gekürzt: Bei schmalem Fenster lief die Zahlenzeile sonst unter den Rand.
  FStatus := TLabel.Create(FFrame);
  FStatus.AutoSize := False;
  FStatus.ShowAccelChar := False;
  FStatus.EllipsisPosition := epEndEllipsis;
  FStatus.ShowHint := True;
  FStatus.AlignWithMargins := True;
  FStatus.Margins.SetBounds(Scaled96(cGap), Scaled96(cGap) div 2, Scaled96(cGap), 0);
  FStatus.Align := alClient;
  FStatus.Parent := mStatusBar;
  CustomizeBar;
end;

procedure TAtlasTestsExplorerBar.CustomizeBar;
var
  mFilter: TAtlasTestFilter;
  mCheck: TCheckBox;
begin
  FBars := TAtlasBarCustomizer.Create(FFrame, 'atlas.tests');
  FBars.Add('project', TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ExplorerProject).TrimRight([':']),
    [FProjectBar]);
  // Die Projektzeile gibt es nur bei mehreren Testprojekten.
  FBars.SetAvailable('project',
    function: Boolean
    begin
      Result := Length(FProjects) > 1;
    end);
  FBars.AddControl('runAll', FRunAll);
  FBars.AddControl('runSelected', FRunSelected);
  FBars.AddControl('debugSelected', FDebugSelected);
  FBars.AddControl('refresh', FRefresh);
  FBars.EndGroup;
  for mFilter := Low(TAtlasTestFilter) to High(TAtlasTestFilter) do
  begin
    mCheck := FFilterChecks[mFilter];
    FBars.AddControl(cFilterIds[mFilter], mCheck);
    FBars.SetOnHide(cFilterIds[mFilter], UncheckProc(mCheck));
  end;
  FBars.Add('search', TAtlasBarCustomizer.Text(TAtlasBarTextId.SearchField), [FSearchBar]);
  FBars.SetOnHide('search', ClearProc(FSearch));
  FBars.EndGroup;
  FBars.Add('status', TAtlasBarCustomizer.Text(TAtlasBarTextId.StatusLine), [FStatusBar]);
  FBars.AddBars(FFlows);
  FBars.AttachMenu(FStatus);
end;

function TAtlasTestsExplorerBar.Scaled96(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, FFrame.CurrentPPI, cBasePpi);
end;

function TAtlasTestsExplorerBar.NewPanel(ATop, AHeight: Integer): TPanel;
begin
  // alTop: Top und Height vor Align und Parent, sonst vertauscht die VCL die Reihenfolge.
  Result := TPanel.Create(FFrame);
  Result.Top := ATop;
  Result.Height := AHeight;
  Result.BevelOuter := bvNone;
  Result.Align := alTop;
  Result.Parent := FFrame;
end;

/// <summary>Fließende Leiste (alTop, wächst mit Umbrüchen): Knöpfe, Filter und Suche brechen bei schmalem Fenster
/// in weitere Zeilen um, statt sich zu überdecken.</summary>
function TAtlasTestsExplorerBar.NewFlow(ATop: Integer): TFlowPanel;
begin
  Result := TFlowPanel.Create(FFrame);
  Result.Top := ATop;
  Result.BevelOuter := bvNone;
  Result.ShowCaption := False;
  Result.AutoWrap := True;
  Result.AutoSize := True;
  Result.Align := alTop;
  Result.Parent := FFrame;
  FFlows := FFlows + [Result];
end;

/// <summary>Breite von AText in der Schrift des Frames.</summary>
function TAtlasTestsExplorerBar.TextWidth(const AText: string): Integer;
var
  mBitmap: TBitmap;
begin
  mBitmap := TBitmap.Create;
  try
    mBitmap.Canvas.Font := TControlAccess(FFrame).Font;
    Result := mBitmap.Canvas.TextWidth(AText);
  finally
    mBitmap.Free;
  end;
end;

function TAtlasTestsExplorerBar.NewButton(AParent: TWinControl; ALeft: Integer; const ACaption: string): TButton;
begin
  Result := TButton.Create(FFrame);
  Result.Caption := ACaption;
  Result.AlignWithMargins := True;
  Result.SetBounds(ALeft, Scaled96(cGap) div 2, Scaled96(cButtonWidth), Scaled96(cBarHeight - cGap));
  Result.OnClick := ButtonClick;
  Result.Parent := AParent;
end;

procedure TAtlasTestsExplorerBar.BuildProjectRow;
var
  mLabel: TLabel;
begin
  FProjectBar := NewPanel(0, Scaled96(cBarHeight));
  mLabel := TLabel.Create(FFrame);
  mLabel.Caption := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ExplorerProject);
  mLabel.SetBounds(Scaled96(cGap), Scaled96(cGap) + Scaled96(cGap) div 2, Scaled96(cLabelWidth),
    Scaled96(cBarHeight - 2 * cGap));
  mLabel.Parent := FProjectBar;
  FProject := TComboBox.Create(FFrame);
  FProject.Style := csDropDownList;
  FProject.SetBounds(mLabel.Left + mLabel.Width, Scaled96(cGap) div 2, Scaled96(cComboWidth),
    Scaled96(cBarHeight - cGap));
  FProject.OnChange := ProjectChange;
  FProject.Parent := FProjectBar;
  // Sichtbar erst bei mehreren Testprojekten (SetProjects).
  FProjectBar.Visible := False;
end;

function TAtlasTestsExplorerBar.BuildButtonRow(ATop: Integer): Integer;
var
  mBar: TFlowPanel;
  mLeft: Integer;
begin
  mBar := NewFlow(ATop);
  mLeft := Scaled96(cGap);
  FRunAll := NewButton(mBar, mLeft, TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ExplorerRunAll));
  Inc(mLeft, FRunAll.Width + Scaled96(cGap));
  FRunSelected := NewButton(mBar, mLeft, TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ExplorerRunSelected));
  Inc(mLeft, FRunSelected.Width + Scaled96(cGap));
  FDebugSelected := NewButton(mBar, mLeft,
    TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ExplorerDebugSelected));
  Inc(mLeft, FDebugSelected.Width + Scaled96(cGap));
  FRefresh := NewButton(mBar, mLeft, TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ExplorerRefresh));
  Result := mBar.Top + mBar.Height;
end;

function TAtlasTestsExplorerBar.BuildFilterRow(ATop: Integer): Integer;
const
  cFilterTexts: array[TAtlasTestFilter] of TAtlasTestsHostingTextId = (TAtlasTestsHostingTextId.ExplorerFilterFailed,
    TAtlasTestsHostingTextId.ExplorerFilterNotRun, TAtlasTestsHostingTextId.ExplorerFilterStale,
    TAtlasTestsHostingTextId.ExplorerFilterSlow, TAtlasTestsHostingTextId.ExplorerFilterFlaky);
var
  mBar: TFlowPanel;
  mLeft: Integer;
  mFilter: TAtlasTestFilter;
begin
  mBar := NewFlow(ATop);
  mLeft := Scaled96(cGap);
  for mFilter := Low(TAtlasTestFilter) to High(TAtlasTestFilter) do
  begin
    FFilterChecks[mFilter] := TCheckBox.Create(FFrame);
    FFilterChecks[mFilter].Caption := TAtlasTestsHostingTexts.Text(cFilterTexts[mFilter]);
    // Breite nach dem Text, sonst läuft „Nicht gelaufen“ in den nächsten Filter.
    FFilterChecks[mFilter].AlignWithMargins := True;
    FFilterChecks[mFilter].SetBounds(mLeft, Scaled96(cGap) div 2,
      TextWidth(FFilterChecks[mFilter].Caption) + Scaled96(cCheckBox), Scaled96(cBarHeight - cGap));
    FFilterChecks[mFilter].OnClick := FilterChange;
    FFilterChecks[mFilter].Parent := mBar;
    Inc(mLeft, Scaled96(cCheckWidth));
  end;
  FSearchBar := TAtlasFilterBar.Create(FFrame);
  FSearchBar.SetBounds(mLeft, Scaled96(cGap) div 2, Scaled96(cSearchWidth), Scaled96(cBarHeight - cGap));
  FSearchBar.Delay := 0;
  FSearchBar.OnFilter := FilterChange;
  FSearchBar.Parent := mBar;
  FSearch := FSearchBar.Edit;
  FSearch.AlignWithMargins := False;
  FSearch.TextHint := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ExplorerSearchHint);
  Result := mBar.Top + mBar.Height;
end;

procedure TAtlasTestsExplorerBar.ButtonClick(Sender: TObject);
begin
  if Sender = FRunAll then
  begin
    TAtlasCalls.Call(FHandlers.OnRunAll);
  end
  else if Sender = FRunSelected then
  begin
    TAtlasCalls.Call(FHandlers.OnRunSelected);
  end
  else if Sender = FDebugSelected then
  begin
    TAtlasCalls.Call(FHandlers.OnDebugSelected);
  end
  else if Sender = FRefresh then
  begin
    TAtlasCalls.Call(FHandlers.OnRefresh);
  end;
end;

procedure TAtlasTestsExplorerBar.FilterChange(Sender: TObject);
begin
  TAtlasCalls.Call(FHandlers.OnFilter);
end;

procedure TAtlasTestsExplorerBar.ProjectChange(Sender: TObject);
begin
  FProjectIndex := FProject.ItemIndex;
  if Assigned(FHandlers.OnProject) then
  begin
    FHandlers.OnProject(FProjectIndex);
  end;
end;

procedure TAtlasTestsExplorerBar.SetProjects(const ANames: TArray<string>; AIndex: Integer);
begin
  FProjects := ANames;
  FProjectIndex := AIndex;
  // Sichtbar bei mehreren Testprojekten, wenn nicht ausgeblendet (SetAvailable in CustomizeBar).
  FBars.Apply;
  if FFrame.HandleAllocated then
  begin
    FillProjects;
  end;
end;

procedure TAtlasTestsExplorerBar.FillProjects;
var
  mName: string;
begin
  FProject.HandleNeeded;
  FProject.Items.BeginUpdate;
  try
    FProject.Items.Clear;
    for mName in FProjects do
    begin
      FProject.Items.Add(mName);
    end;
  finally
    FProject.Items.EndUpdate;
  end;
  FProject.ItemIndex := FProjectIndex;
end;

procedure TAtlasTestsExplorerBar.SetStatus(const AStatus: string);
begin
  FStatus.Caption := AStatus;
  FStatus.Hint := AStatus;
end;

procedure TAtlasTestsExplorerBar.SetBusy(ABusy: Boolean);
begin
  FRunAll.Enabled := not ABusy;
  FRunSelected.Enabled := not ABusy;
  FDebugSelected.Enabled := not ABusy;
end;

function TAtlasTestsExplorerBar.Filters: TAtlasTestFilters;
var
  mFilter: TAtlasTestFilter;
begin
  Result := [];
  for mFilter := Low(TAtlasTestFilter) to High(TAtlasTestFilter) do
  begin
    if FFilterChecks[mFilter].Checked then
    begin
      Include(Result, mFilter);
    end;
  end;
end;

procedure TAtlasTestsExplorerBar.SetFilters(AFilters: TAtlasTestFilters);
var
  mFilter: TAtlasTestFilter;
begin
  for mFilter := Low(TAtlasTestFilter) to High(TAtlasTestFilter) do
  begin
    // Ohne OnClick: Jedes Kästchen meldete sonst einzeln.
    FFilterChecks[mFilter].OnClick := nil;
    try
      FFilterChecks[mFilter].Checked := mFilter in AFilters;
    finally
      FFilterChecks[mFilter].OnClick := FilterChange;
    end;
  end;
  TAtlasCalls.Call(FHandlers.OnFilter);
end;

function TAtlasTestsExplorerBar.SearchText: string;
begin
  Result := Trim(FSearch.Text);
end;

/// <summary>AValue (logische Pixel) in Pixeln bei der DPI von AFrame.</summary>
function FramePixels(AFrame: TCustomFrame; AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, AFrame.CurrentPPI, cBasePpi);
end;

/// <summary>Punktbilder je Zustand in der Größe ASize (Pixel) in AImages zeichnen.</summary>
procedure FillDotImages(AImages: TImageList; ASize: Integer);
var
  mState: TAtlasTestNodeState;
  mBitmap: TBitmap;
  mSize, mInset: Integer;
begin
  mSize := ASize;
  mInset := mSize div cDotInsetDivisor;
  // Neue Größe leert die Liste; der Baum behält sie über Images.
  AImages.Clear;
  AImages.Width := mSize;
  AImages.Height := mSize;
  for mState := Low(TAtlasTestNodeState) to High(TAtlasTestNodeState) do
  begin
    mBitmap := TBitmap.Create;
    try
      mBitmap.SetSize(mSize, mSize);
      mBitmap.Canvas.Brush.Color := cMaskColor;
      mBitmap.Canvas.FillRect(TRect.Create(0, 0, mSize, mSize));
      mBitmap.Canvas.Brush.Color := cStateColors[mState];
      mBitmap.Canvas.Pen.Color := cStateColors[mState];
      if mState = TAtlasTestNodeState.Stale then
      begin
        // Veraltet: grauer Ring statt grauem Punkt.
        mBitmap.Canvas.Brush.Color := cMaskColor;
      end;
      mBitmap.Canvas.Ellipse(mInset, mInset, mSize - mInset, mSize - mInset);
      AImages.AddMasked(mBitmap, cMaskColor);
    finally
      mBitmap.Free;
    end;
  end;
end;

{ TAtlasTestsDetailsSplit }

constructor TAtlasTestsDetailsSplit.CreateIn(AFrame: TCustomFrame; ADetails: TPanel);
var
  mSplitter: TSplitter;
begin
  inherited Create(AFrame);
  FFrame := AFrame;
  FDetails := ADetails;
  FDetails.FreeNotification(Self);
  FWanted := ADetails.Height;
  // Über den Einzelheiten, nicht über dem Tastenhinweis (TAtlasSplitPane stellt ihn vor dem Ausrichten darüber; sonst
  // zog er die Höhe des Hinweises, großer leerer Bereich, der Baum schrumpfte).
  mSplitter := TAtlasSplitPane.Place(AFrame, AFrame, ADetails, alBottom, cMinDetailsHeight, cSplitterHeight);
  mSplitter.AutoSnap := False;
  mSplitter.ResizeStyle := rsUpdate;
  mSplitter.OnMoved := Moved;
end;

procedure TAtlasTestsDetailsSplit.SetTreeArea(AValue: TPanel);
begin
  if FTreeArea <> nil then
  begin
    FTreeArea.RemoveFreeNotification(Self);
  end;
  FTreeArea := AValue;
  if FTreeArea <> nil then
  begin
    FTreeArea.FreeNotification(Self);
  end;
end;

procedure TAtlasTestsDetailsSplit.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification(AComponent, Operation);
  if Operation = opRemove then
  begin
    if AComponent = FTreeArea then
    begin
      FTreeArea := nil;
    end;
    if AComponent = FDetails then
    begin
      FDetails := nil;
    end;
  end;
end;

procedure TAtlasTestsDetailsSplit.Fit;
var
  mHeight: Integer;
begin
  if (FTreeArea = nil) or (FDetails = nil) then
  begin
    Exit;
  end;
  mHeight := TAtlasTestExplorerLayout.DetailsHeight(FTreeArea.Height + FDetails.Height, FWanted,
    FramePixels(FFrame, cMinTreeHeight), FramePixels(FFrame, cMinDetailsHeight));
  if mHeight <> FDetails.Height then
  begin
    FDetails.Height := mHeight;
  end;
end;

procedure TAtlasTestsDetailsSplit.Scale(AM, AD: Integer);
begin
  FWanted := MulDiv(FWanted, AM, AD);
end;

procedure TAtlasTestsDetailsSplit.Moved(Sender: TObject);
begin
  if FDetails <> nil then
  begin
    FWanted := FDetails.Height;
  end;
  Fit;
end;

{ TAtlasTestsExplorerFrame }

constructor TAtlasTestsExplorerFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FImages := TImageList.Create(Self);
  FillDotImages(FImages, FramePixels(Self, cDotSize));
  FBar := TAtlasTestsExplorerBar.Create(Self);
  FDetails := TAtlasTestsExplorerDetails.Create(Self, cDetailsHeight);
  FSplit := TAtlasTestsDetailsSplit.CreateIn(Self, FDetails.Panel);
  BuildTree;
  FListBar := TAtlasTestsListBar.Create(Self, FTree);
  // „Leiste anpassen“ auch im Kontextmenü des Baums; ohne Testlisten hat der Baum nur dieses Menü.
  FBar.Bars.AddToMenu(FListBar.TreeMenu, -1);
  FListBar.FallbackMenu := FBar.Bars.BarMenu;
  if FTree.PopupMenu = nil then
  begin
    FTree.PopupMenu := FBar.Bars.BarMenu;
  end;
  FBar.Bars.Load;
end;

procedure TAtlasTestsExplorerFrame.BuildTree;
var
  mGap: Integer;
  mTreeArea: TPanel;
  mFooter: TLabel;
begin
  // Baum und Hinweis teilen sich eine Fläche: Der Hinweis gehört zum Baum, und der Teiler hat nur die
  // Einzelheiten als Nachbarn.
  mTreeArea := TPanel.Create(Self);
  mTreeArea.BevelOuter := bvNone;
  mTreeArea.ShowCaption := False;
  mTreeArea.Align := alClient;
  mTreeArea.Parent := Self;
  mFooter := TAtlasWrapLabel.Create(Self);
  mFooter.Caption := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ExplorerFooter);
  mFooter.AlignWithMargins := True;
  mGap := FramePixels(Self, cGap);
  mFooter.Margins.SetBounds(mGap, mGap div 2, mGap, mGap div 2);
  mFooter.Align := alBottom;
  mFooter.Parent := mTreeArea;
  FBar.Bars.Add('keys', TAtlasBarCustomizer.Text(TAtlasBarTextId.KeyLine), [mFooter]);
  FTree := TTreeView.Create(Self);
  FTree.Align := alClient;
  FTree.ReadOnly := True;
  FTree.HideSelection := False;
  FTree.RowSelect := True;
  FTree.MultiSelect := True;
  FTree.MultiSelectStyle := [msControlSelect, msShiftSelect];
  FTree.Images := FImages;
  FTree.OnDblClick := TreeDblClick;
  FTree.OnKeyDown := TreeKeyDown;
  FTree.OnChange := TreeChange;
  FTree.Parent := mTreeArea;
  FSplit.TreeArea := mTreeArea;
end;

procedure TAtlasTestsExplorerFrame.Resize;
begin
  inherited Resize;
  // Resize kommt schon beim Laden der DFM, vor den Steuerelementen.
  if FSplit <> nil then
  begin
    FSplit.Fit;
  end;
end;

procedure TAtlasTestsExplorerFrame.ChangeScale(AM, AD: Integer; AIsDpiChange: Boolean);
begin
  inherited ChangeScale(AM, AD, AIsDpiChange);
  // Läuft auch beim Laden der DFM, bevor die Steuerelemente bestehen.
  if FSplit <> nil then
  begin
    FSplit.Scale(AM, AD);
  end;
  if AIsDpiChange and (FImages <> nil) then
  begin
    FillDotImages(FImages, MulDiv(FImages.Width, AM, AD));
  end;
end;

procedure TAtlasTestsExplorerFrame.FillControls;
var
  mItems: TArray<TTreeNode>;
  mWasSelected: TArray<Integer>;
  mFocused: Integer;
  mFocusItem: TTreeNode;
begin
  FBar.FillProjects;
  FListBar.FillTabs;
  FTree.HandleNeeded;
  // Auswahl und Fokus über die Knoten des Modells behalten.
  mWasSelected := SelectedNodes;
  mFocused := FocusedNode;
  FTree.Items.BeginUpdate;
  try
    FTree.Items.Clear;
    AddItems(mFocused, mItems, mFocusItem);
    Restore(mItems, mWasSelected);
    if mFocusItem <> nil then
    begin
      mFocusItem.Focused := True;
    end;
  finally
    FTree.Items.EndUpdate;
  end;
  FDetails.Fill;
end;

procedure TAtlasTestsExplorerFrame.AddItems(AFocused: Integer; out AItems: TArray<TTreeNode>;
  out AFocusItem: TTreeNode);
var
  mIndex, mParentRow: Integer;
  mItem: TTreeNode;
begin
  AFocusItem := nil;
  SetLength(AItems, Length(FRows));
  for mIndex := 0 to High(FRows) do
  begin
    mParentRow := FRows[mIndex].Parent;
    if (mParentRow >= 0) and (mParentRow < mIndex) then
    begin
      mItem := FTree.Items.AddChildObject(AItems[mParentRow], FRows[mIndex].Text, Pointer(NativeInt(mIndex)));
    end
    else
    begin
      mItem := FTree.Items.AddObject(nil, FRows[mIndex].Text, Pointer(NativeInt(mIndex)));
    end;
    mItem.ImageIndex := Ord(FRows[mIndex].State);
    mItem.SelectedIndex := mItem.ImageIndex;
    AItems[mIndex] := mItem;
    if FRows[mIndex].Node = AFocused then
    begin
      AFocusItem := mItem;
    end;
  end;
end;

procedure TAtlasTestsExplorerFrame.Restore(const AItems: TArray<TTreeNode>; const AWasSelected: TArray<Integer>);
var
  mIndex, mParent, mChosen: Integer;
begin
  for mIndex := 0 to High(FRows) do
  begin
    // Testunits und Fixtures offen, Tests mit Fällen zu.
    mParent := FRows[mIndex].Parent;
    if (mParent < 0) or (FRows[mParent].Parent < 0) then
    begin
      AItems[mIndex].Expand(False);
    end;
    for mChosen in AWasSelected do
    begin
      if FRows[mIndex].Node = mChosen then
      begin
        AItems[mIndex].Selected := True;
      end;
    end;
  end;
end;

procedure TAtlasTestsExplorerFrame.TreeDblClick(Sender: TObject);
var
  mNode: Integer;
begin
  mNode := FocusedNode;
  if (mNode >= 0) and Assigned(FHandlers.OnOpenNode) then
  begin
    FHandlers.OnOpenNode(mNode);
  end;
end;

procedure TAtlasTestsExplorerFrame.TreeKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_RETURN) and (Shift = []) then
  begin
    Key := 0;
    TreeDblClick(Sender);
  end
  else if (Key = Ord('R')) and (Shift = [ssCtrl]) then
  begin
    Key := 0;
    TAtlasCalls.Call(FHandlers.OnRunSelected);
  end
  else if (Key = Ord('D')) and (Shift = [ssCtrl]) then
  begin
    Key := 0;
    TAtlasCalls.Call(FHandlers.OnDebugSelected);
  end;
end;

procedure TAtlasTestsExplorerFrame.TreeChange(Sender: TObject; Node: TTreeNode);
begin
  if Assigned(FHandlers.OnSelect) then
  begin
    FHandlers.OnSelect(FocusedNode);
  end;
end;

procedure TAtlasTestsExplorerFrame.SetHandlers(const AHandlers: TAtlasTestsExplorerHandlers);
begin
  FHandlers := AHandlers;
  FBar.Handlers := AHandlers;
  FDetails.OnOpenLine := AHandlers.OnOpenLine;
  FDetails.OnPin := AHandlers.OnPinCase;
end;

procedure TAtlasTestsExplorerFrame.SetProjects(const ANames: TArray<string>; AIndex: Integer);
begin
  FBar.SetProjects(ANames, AIndex);
end;

procedure TAtlasTestsExplorerFrame.SetRows(const ARows: TArray<TAtlasTestRow>; const AStatus: string);
begin
  FRows := ARows;
  FBar.SetStatus(AStatus);
  Refill;
end;

procedure TAtlasTestsExplorerFrame.SetStatus(const AStatus: string);
begin
  FBar.SetStatus(AStatus);
end;

procedure TAtlasTestsExplorerFrame.SetDetails(const ALines: TArray<TAtlasTestStackLine>);
begin
  FDetails.SetDetails(ALines);
end;

procedure TAtlasTestsExplorerFrame.SetLog(const ALines: TArray<TAtlasTestStackLine>; ACount: Integer;
  AEnabled: Boolean);
begin
  FDetails.SetLog(ALines, ACount, AEnabled);
end;

procedure TAtlasTestsExplorerFrame.SetPinCase(AOffered: Boolean);
begin
  FDetails.SetPinCase(AOffered);
end;

/// <summary>Zeile in ARows zu ANode (Data = Zeile); -1 ohne.</summary>
function RowOf(ANode: TTreeNode; const ARows: TArray<TAtlasTestRow>): Integer;
begin
  Result := -1;
  if ANode <> nil then
  begin
    Result := Integer(NativeInt(ANode.Data));
  end;
  if (Result < 0) or (Result > High(ARows)) then
  begin
    Result := -1;
  end;
end;

procedure TAtlasTestsExplorerFrame.SetBusy(ABusy: Boolean);
begin
  FBar.SetBusy(ABusy);
  FListBar.SetBusy(ABusy);
end;

function TAtlasTestsExplorerFrame.Filters: TAtlasTestFilters;
begin
  Result := FBar.Filters;
end;

function TAtlasTestsExplorerFrame.SearchText: string;
begin
  Result := FBar.SearchText;
end;

procedure TAtlasTestsExplorerFrame.SetFilters(AFilters: TAtlasTestFilters);
begin
  FBar.SetFilters(AFilters);
end;

procedure TAtlasTestsExplorerFrame.SetSeriesHandlers(const AHandlers: TAtlasTestsSeriesHandlers);
begin
  TAtlasTestsSeriesMenu.Detach(FTree);
  if Assigned(AHandlers.OnRepeat) or Assigned(AHandlers.OnShuffle) then
  begin
    TAtlasTestsSeriesMenu.Attach(FTree, AHandlers);
  end;
end;

procedure TAtlasTestsExplorerFrame.SetListHandlers(const AHandlers: TAtlasTestsListHandlers);
begin
  FListBar.Handlers := AHandlers;
end;

procedure TAtlasTestsExplorerFrame.SetListsActive(AActive: Boolean);
begin
  FListBar.SetActive(AActive);
end;

procedure TAtlasTestsExplorerFrame.SetLists(const ALists: TArray<TAtlasTestsListTab>; ACurrent: Integer);
begin
  FListBar.SetLists(ALists, ACurrent);
end;

procedure TAtlasTestsExplorerFrame.SetListHeader(const AList: TAtlasTestList; AInList, ATotal: Integer);
begin
  FListBar.SetHeader(TAtlasTestListText.Header(AList, AInList, ATotal));
end;

function TAtlasTestsExplorerFrame.SelectedNodes: TArray<Integer>;
var
  mIndex, mRow: Integer;
begin
  Result := nil;
  for mIndex := 0 to Integer(FTree.SelectionCount) - 1 do
  begin
    mRow := RowOf(FTree.Selections[mIndex], FRows);
    if mRow >= 0 then
    begin
      Result := Result + [FRows[mRow].Node];
    end;
  end;
end;

function TAtlasTestsExplorerFrame.FocusedNode: Integer;
var
  mRow: Integer;
begin
  Result := -1;
  mRow := RowOf(FTree.Selected, FRows);
  if mRow >= 0 then
  begin
    Result := FRows[mRow].Node;
  end;
end;

end.
