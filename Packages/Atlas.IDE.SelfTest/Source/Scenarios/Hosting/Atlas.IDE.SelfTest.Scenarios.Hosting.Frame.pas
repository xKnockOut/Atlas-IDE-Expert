unit Atlas.IDE.SelfTest.Scenarios.Hosting.Frame;

// Inhalt des Fensters „Atlas-Selbsttest“ (#3638), reine VCL, aufgebaut wie das Fenster Atlas-Tests:
// - oben die Meldungszeile (nur wenn Atlas nicht bereit ist), die Befehlszeile („Alle ausführen“, „Fehlgeschlagene
//   ausführen“, „Ausgewählte ausführen“, „Bericht speichern …“, während eines Laufs „Anhalten“) und die Filterzeile
//   (Szenariensatz, „Nur fehlgeschlagene“, Suche); beide Zeilen brechen bei schmalem Fenster um,
// - der Baum Bereich → Szenario mit einem Punkt je Zeile (grün bestanden, rot fehlgeschlagen oder ungültig, gelb
//   läuft, grau nicht gelaufen, hohl von Hand) und der Zeit rechtsbündig in einer zweiten Spalte,
// - darunter der Teiler und die Einzelheiten zum gewählten Szenario (Datei, Schritt, erwartet, erhalten, Auszug aus
//   atlas.log), dann die Statuszeile (kürzt mit „…“) und die Tastenzeile (bricht um).
// Größen: Der Baum nimmt den freien Platz. Die Einzelheiten behalten die gezogene Höhe, geben bei kleinem Fenster
// aber nach, bis der Baum seine Mindesthöhe hat (TAtlasSelfTestLayout); darunter rollt das Fenster. Bei einem
// DPI-Wechsel und einem Themenwechsel werden die Punktbilder neu gezeichnet.
// Tasten im Baum: Enter geht zur Stelle (bei einem Bereich auf- und zuklappen), Strg+R führt die Auswahl aus,
// Strg+F die fehlgeschlagenen, F4 öffnet die Szenariodatei. Die Sitzung (Atlas.IDE.SelfTest.Shell.Session) setzt
// Szenarien, Ergebnisse, Status und die Ereignisse (SetHandlers). Die DFM ist leer; aufgebaut wird im Code, gefüllt
// erst mit Fenster (CreateWnd).

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.ImgList,
  Vcl.Forms,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Texts,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Tree,
  Atlas.IDE.SelfTest.Scenarios.Hosting.View,
  Atlas.Vcl.Controls.BarCustomizer,
  Atlas.Vcl.Controls.FilterBar,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Vcl.Forms.FillFrame;

type
  TAtlasSelfTestFrame = class(TAtlasFillFrame, IAtlasSelfTestView)
  private
    FMessage: TAtlasWrapLabel;
    FFlows: TArray<TWinControl>;
    FRunAll: TButton;
    FRunFailed: TButton;
    FRunSelected: TButton;
    FSaveReport: TButton;
    FStop: TButton;
    FSet: TComboBox;
    FOnlyFailed: TCheckBox;
    FSearchBar: TAtlasFilterBar;
    FSearch: TEdit;
    FTreeArea: TPanel;
    FTree: TTreeView;
    FEmpty: TAtlasWrapLabel;
    FKeys: TAtlasWrapLabel;
    FStatusBar: TPanel;
    FStatus: TLabel;
    FDetails: TMemo;
    FSplitter: TSplitter;
    FImages: TImageList;
    FBars: TAtlasBarCustomizer;
    FAreaState: TDictionary<string, Boolean>;
    /// <summary>Höhe der Einzelheiten, die zuletzt gezogen wurde (Pixel bei CurrentPPI).</summary>
    FWantedDetails: Integer;
    FScenarios: TArray<TAtlasScenario>;
    FResults: TArray<TAtlasScenarioResult>;
    /// <summary>Zeilen nach den Filtern und Zeilen, die der Baum gerade zeigt (Data der Knoten indiziert sie).
    /// </summary>
    FRows: TArray<TAtlasSelfTestRow>;
    FTreeRows: TArray<TAtlasSelfTestRow>;
    FSetCaptions: TArray<string>;
    FSetIndex: Integer;
    FRunning: Boolean;
    /// <summary>Der Baum wird gerade neu gefüllt: Ereignisse der Knoten übergehen.</summary>
    FFilling: Boolean;
    FHandlers: TAtlasSelfTestHandlers;
    function Scaled96(AValue: Integer): Integer;
    function Unscaled96(AValue: Integer): Integer;
    function TextWidth(const AText: string): Integer;
    function NewFlow(ATop: Integer): TFlowPanel;
    function NewButton(AParent: TWinControl; AId: TAtlasSelfTestHostingTextId): TButton;
    procedure BuildMessage;
    function BuildCommandRow(ATop: Integer): Integer;
    function BuildFilterRow(ATop: Integer): Integer;
    procedure BuildTree;
    procedure BuildBottom;
    procedure BuildDetails;
    procedure CustomizeBars;
    procedure FillDotImages(ASize: Integer);
    function DotColor(AOutcome: TAtlasScenarioOutcome): TColor;
    procedure RebuildRows;
    procedure FillSets;
    procedure AddItems(out AItems: TArray<TTreeNode>);
    procedure Restore(const AItems: TArray<TTreeNode>; const ASelected: TArray<Integer>; AFocused: Integer);
    function AreaExpanded(const ARow: TAtlasSelfTestRow): Boolean;
    function RowOf(ANode: TTreeNode): Integer;
    procedure UpdateEmpty;
    procedure UpdateButtons;
    procedure ShowDetails;
    function ResultAt(AIndex: Integer): TAtlasScenarioResult;
    procedure FitDetails;
    procedure OpenLocation;
    procedure OpenFile;
    procedure ButtonClick(Sender: TObject);
    procedure SetChange(Sender: TObject);
    procedure FilterChange(Sender: TObject);
    procedure SplitterMoved(Sender: TObject);
    procedure TreeDblClick(Sender: TObject);
    procedure TreeKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure TreeChange(Sender: TObject; Node: TTreeNode);
    procedure TreeExpanded(Sender: TObject; Node: TTreeNode);
    procedure TreeCollapsed(Sender: TObject; Node: TTreeNode);
    procedure TreeAdvancedCustomDrawItem(Sender: TCustomTreeView; Node: TTreeNode; State: TCustomDrawState;
      Stage: TCustomDrawStage; var PaintImages, DefaultDraw: Boolean);
    procedure DrawTime(ATree: TCustomTreeView; ANode: TTreeNode; const AText: string);
  protected
    procedure FillControls; override;
    procedure Resize; override;
    procedure ChangeScale(AM, AD: Integer; AIsDpiChange: Boolean); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure SetHandlers(const AHandlers: TAtlasSelfTestHandlers);
    /// <summary>Szenariensätze zur Wahl (Beschriftung mit Anzahl) und der gewählte.</summary>
    procedure SetSets(const ACaptions: TArray<string>; AIndex: Integer);
    /// <summary>Szenarien und ihre Ergebnisse (gleicher Index; fehlende gelten als nicht gelaufen) zeigen; Auswahl,
    /// Aufklappzustand und Bildlauf bleiben erhalten.</summary>
    procedure SetScenarios(const AScenarios: TArray<TAtlasScenario>; const AResults: TArray<TAtlasScenarioResult>);
    procedure SetStatus(const AStatus: string);
    /// <summary>Meldungszeile oben; leerer Text blendet sie aus.</summary>
    procedure SetMessage(const AText: string);
    /// <summary>Während eines Laufs: Ausführen-Knöpfe gesperrt, „Anhalten“ sichtbar.</summary>
    procedure SetRunning(ABusy: Boolean);
    /// <summary>Indizes der gewählten Szenarien (bei einem Bereich die gezeigten darunter), ohne doppelte.</summary>
    function SelectedScenarios: TArray<Integer>;
    /// <summary>Index des Szenarios mit dem Fokus; -1 bei einem Bereich oder ohne.</summary>
    function FocusedScenario: Integer;
    function OnlyFailed: Boolean;
    function SearchText: string;
    /// <summary>Punktbilder und Meldungsfarbe nach einem Themenwechsel neu setzen.</summary>
    procedure ThemeChanged;
    property Tree: TTreeView read FTree;
    property Bars: TAtlasBarCustomizer read FBars;
    property RunAllButton: TButton read FRunAll;
    property RunFailedButton: TButton read FRunFailed;
    property RunSelectedButton: TButton read FRunSelected;
    property SaveReportButton: TButton read FSaveReport;
    property StopButton: TButton read FStop;
  end;

implementation

uses
  Winapi.Windows,
  System.Types,
  System.UITypes,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Details,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Layout,
  Atlas.Plugin.Calls.Optional,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Controls.SplitPane,
  Atlas.Vcl.Theme.Service;

{$R *.dfm}

type
  /// <summary>Zugriff auf die geschützte Schrift des Frames (E2362).</summary>
  TControlAccess = class(TControl);

  TId = TAtlasSelfTestHostingTextId;

const
  cBasePpi = 96;
  /// <summary>Höhe der Statuszeile samt Rand, logische Pixel.</summary>
  cStatusHeight = 24;
  /// <summary>Abstand des Punkts zum Rand: ein Viertel der Bildgröße.</summary>
  cDotInsetDivisor = 4;
  /// <summary>Hintergrund der Punktbilder, wird durchsichtig.</summary>
  cMaskColor = clFuchsia;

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

function ContainsIndex(const AList: TArray<Integer>; AIndex: Integer): Boolean;
var
  mItem: Integer;
begin
  Result := False;
  for mItem in AList do
  begin
    if mItem = AIndex then
    begin
      Result := True;
      Exit;
    end;
  end;
end;

{ TAtlasSelfTestFrame }

constructor TAtlasSelfTestFrame.Create(AOwner: TComponent);
var
  mTop: Integer;
begin
  inherited Create(AOwner);
  FSetIndex := -1;
  FAreaState := TDictionary<string, Boolean>.Create;
  // Darunter rollt das Fenster (der Gastgeber der IDE rollt, wenn der Inhalt nicht mehr hineinpasst).
  Constraints.MinWidth := Scaled96(TAtlasSelfTestLayout.cMinWidth);
  Constraints.MinHeight := Scaled96(TAtlasSelfTestLayout.cMinHeight);
  FWantedDetails := Scaled96(TAtlasSelfTestLayout.cDetailsHeight);
  FImages := TImageList.Create(Self);
  FillDotImages(Scaled96(TAtlasSelfTestLayout.cIconSize));
  BuildMessage;
  mTop := BuildCommandRow(0);
  BuildFilterRow(mTop);
  BuildTree;
  BuildBottom;
  BuildDetails;
  FSearchBar.ListTarget := FTree;
  CustomizeBars;
end;

destructor TAtlasSelfTestFrame.Destroy;
begin
  FreeAndNil(FAreaState);
  inherited Destroy;
end;

function TAtlasSelfTestFrame.Scaled96(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, CurrentPPI, cBasePpi);
end;

function TAtlasSelfTestFrame.Unscaled96(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, cBasePpi, CurrentPPI);
end;

/// <summary>Breite von AText in der Schrift des Frames.</summary>
function TAtlasSelfTestFrame.TextWidth(const AText: string): Integer;
var
  mBitmap: TBitmap;
begin
  mBitmap := TBitmap.Create;
  try
    mBitmap.Canvas.Font := TControlAccess(Self).Font;
    Result := mBitmap.Canvas.TextWidth(AText);
  finally
    mBitmap.Free;
  end;
end;

/// <summary>Fließende Leiste (alTop, wächst mit Umbrüchen): Knöpfe und Filter brechen bei schmalem Fenster in weitere
/// Zeilen um, statt sich zu überdecken.</summary>
function TAtlasSelfTestFrame.NewFlow(ATop: Integer): TFlowPanel;
begin
  // alTop: Top vor Align und Parent, sonst vertauscht die VCL die Reihenfolge.
  Result := TFlowPanel.Create(Self);
  Result.Top := ATop;
  Result.BevelOuter := bvNone;
  Result.ShowCaption := False;
  Result.AutoWrap := True;
  Result.AutoSize := True;
  Result.Align := alTop;
  Result.Parent := Self;
  FFlows := FFlows + [Result];
end;

/// <summary>Knopf mit dem Text AId; die Breite folgt dem längeren der beiden Sprachen, damit er beim Umschalten
/// der Sprache nicht abschneidet.</summary>
function TAtlasSelfTestFrame.NewButton(AParent: TWinControl; AId: TAtlasSelfTestHostingTextId): TButton;
var
  mLanguage: TAtlasLanguage;
  mWidths: TArray<Integer>;
begin
  mWidths := nil;
  for mLanguage := Low(TAtlasLanguage) to High(TAtlasLanguage) do
  begin
    SetLength(mWidths, Length(mWidths) + 1);
    mWidths[High(mWidths)] := Unscaled96(TextWidth(TAtlasSelfTestHostingTexts.TextIn(mLanguage, AId)));
  end;
  Result := TButton.Create(Self);
  Result.Caption := TAtlasSelfTestHostingTexts.Text(AId);
  Result.AlignWithMargins := True;
  Result.SetBounds(0, 0, Scaled96(TAtlasSelfTestLayout.ButtonWidth(mWidths)),
    Scaled96(TAtlasSelfTestLayout.cButtonHeight));
  Result.OnClick := ButtonClick;
  Result.Parent := AParent;
end;

procedure TAtlasSelfTestFrame.BuildMessage;
var
  mGap: Integer;
begin
  mGap := Scaled96(TAtlasSelfTestLayout.cGap);
  FMessage := TAtlasWrapLabel.Create(Self);
  FMessage.AlignWithMargins := True;
  FMessage.Margins.SetBounds(mGap, mGap div 2, mGap, mGap div 2);
  FMessage.Align := alTop;
  FMessage.Visible := False;
  FMessage.Parent := Self;
end;

function TAtlasSelfTestFrame.BuildCommandRow(ATop: Integer): Integer;
var
  mBar: TFlowPanel;
begin
  mBar := NewFlow(ATop);
  FRunAll := NewButton(mBar, TId.RunAll);
  FRunFailed := NewButton(mBar, TId.RunFailed);
  FRunSelected := NewButton(mBar, TId.RunSelected);
  FSaveReport := NewButton(mBar, TId.SaveReport);
  FStop := NewButton(mBar, TId.Stop);
  // Nur während eines Laufs.
  FStop.Visible := False;
  Result := mBar.Top + mBar.Height;
end;

function TAtlasSelfTestFrame.BuildFilterRow(ATop: Integer): Integer;
var
  mBar: TFlowPanel;
begin
  mBar := NewFlow(ATop);
  FSet := TComboBox.Create(Self);
  FSet.Style := csDropDownList;
  FSet.AlignWithMargins := True;
  FSet.Width := Scaled96(TAtlasSelfTestLayout.cSetWidth);
  FSet.OnChange := SetChange;
  FSet.Parent := mBar;
  FOnlyFailed := TCheckBox.Create(Self);
  FOnlyFailed.Caption := TAtlasSelfTestHostingTexts.Text(TId.OnlyFailed);
  FOnlyFailed.AlignWithMargins := True;
  // Breite nach dem Text, sonst läuft die Beschriftung in das Suchfeld.
  FOnlyFailed.SetBounds(0, 0, TextWidth(FOnlyFailed.Caption) + Scaled96(TAtlasSelfTestLayout.cCheckPadding),
    Scaled96(TAtlasSelfTestLayout.cButtonHeight));
  FOnlyFailed.OnClick := FilterChange;
  FOnlyFailed.Parent := mBar;
  FSearchBar := TAtlasFilterBar.Create(Self);
  FSearchBar.SetBounds(0, 0, Scaled96(TAtlasSelfTestLayout.cSearchWidth), Scaled96(TAtlasSelfTestLayout.cButtonHeight));
  FSearchBar.Delay := 0;
  FSearchBar.OnFilter := FilterChange;
  FSearchBar.Parent := mBar;
  FSearch := FSearchBar.Edit;
  FSearch.AlignWithMargins := False;
  FSearch.TextHint := TAtlasSelfTestHostingTexts.Text(TId.SearchHint);
  Result := mBar.Top + mBar.Height;
end;

procedure TAtlasSelfTestFrame.BuildTree;
begin
  // Baum und Leertext teilen sich eine Fläche; der Leertext ersetzt die leere Liste.
  FTreeArea := TPanel.Create(Self);
  FTreeArea.BevelOuter := bvNone;
  FTreeArea.ShowCaption := False;
  FTreeArea.Align := alClient;
  FTreeArea.Parent := Self;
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
  FTree.OnExpanded := TreeExpanded;
  FTree.OnCollapsed := TreeCollapsed;
  FTree.OnAdvancedCustomDrawItem := TreeAdvancedCustomDrawItem;
  FTree.Parent := FTreeArea;
  FEmpty := TAtlasWrapLabel.Create(Self);
  FEmpty.AutoSize := False;
  FEmpty.AlignWithMargins := True;
  FEmpty.Margins.SetBounds(Scaled96(TAtlasSelfTestLayout.cGap), Scaled96(TAtlasSelfTestLayout.cGap),
    Scaled96(TAtlasSelfTestLayout.cGap), Scaled96(TAtlasSelfTestLayout.cGap));
  FEmpty.Align := alClient;
  FEmpty.Visible := False;
  TAtlasUiTheme.UseFontColor(FEmpty, clGrayText);
  FEmpty.Parent := FTreeArea;
end;

procedure TAtlasSelfTestFrame.BuildBottom;
var
  mGap: Integer;
begin
  mGap := Scaled96(TAtlasSelfTestLayout.cGap);
  // alBottom von unten nach oben: Tastenzeile, Statuszeile (danach die Einzelheiten und ihr Teiler).
  FKeys := TAtlasWrapLabel.Create(Self);
  FKeys.Caption := TAtlasSelfTestHostingTexts.Text(TId.KeyLine);
  FKeys.AlignWithMargins := True;
  FKeys.Margins.SetBounds(mGap, mGap div 2, mGap, mGap div 2);
  FKeys.Align := alBottom;
  FKeys.Parent := Self;
  FStatusBar := TPanel.Create(Self);
  FStatusBar.Height := Scaled96(cStatusHeight);
  FStatusBar.BevelOuter := bvNone;
  FStatusBar.ShowCaption := False;
  FStatusBar.Align := alBottom;
  FStatusBar.Parent := Self;
  // Volle Breite und mit „…“ gekürzt: Bei schmalem Fenster lief die Zeile sonst unter den Rand.
  FStatus := TLabel.Create(Self);
  FStatus.AutoSize := False;
  FStatus.ShowAccelChar := False;
  FStatus.EllipsisPosition := epEndEllipsis;
  FStatus.ShowHint := True;
  FStatus.AlignWithMargins := True;
  FStatus.Margins.SetBounds(mGap, mGap div 2, mGap, 0);
  FStatus.Align := alClient;
  FStatus.Parent := FStatusBar;
end;

procedure TAtlasSelfTestFrame.BuildDetails;
begin
  FDetails := TMemo.Create(Self);
  FDetails.Height := FWantedDetails;
  FDetails.ReadOnly := True;
  FDetails.ScrollBars := TScrollStyle.ssVertical;
  FDetails.WordWrap := True;
  FDetails.HideSelection := False;
  FDetails.Align := alBottom;
  FDetails.Parent := Self;
  // Über den Einzelheiten, nicht über der Statuszeile (TAtlasSplitPane stellt ihn vor dem Ausrichten darüber).
  FSplitter := TAtlasSplitPane.Place(Self, Self, FDetails, alBottom, TAtlasSelfTestLayout.cMinDetailsHeight,
    TAtlasSelfTestLayout.cSplitterHeight);
  FSplitter.AutoSnap := False;
  FSplitter.ResizeStyle := rsUpdate;
  FSplitter.OnMoved := SplitterMoved;
end;

procedure TAtlasSelfTestFrame.CustomizeBars;
begin
  FBars := TAtlasBarCustomizer.Create(Self, 'atlas.selftest');
  FBars.AddControl('runAll', FRunAll);
  FBars.AddControl('runFailed', FRunFailed);
  FBars.AddControl('runSelected', FRunSelected);
  FBars.AddControl('saveReport', FSaveReport);
  FBars.EndGroup;
  FBars.Add('set', TAtlasSelfTestHostingTexts.Text(TId.SetField), [FSet]);
  FBars.AddControl('onlyFailed', FOnlyFailed);
  FBars.SetOnHide('onlyFailed', UncheckProc(FOnlyFailed));
  FBars.Add('search', TAtlasBarCustomizer.Text(TAtlasBarTextId.SearchField), [FSearchBar]);
  FBars.SetOnHide('search', ClearProc(FSearch));
  FBars.EndGroup;
  FBars.Add('status', TAtlasBarCustomizer.Text(TAtlasBarTextId.StatusLine), [FStatusBar]);
  FBars.Add('keys', TAtlasBarCustomizer.Text(TAtlasBarTextId.KeyLine), [FKeys]);
  FBars.AddBars(FFlows);
  FBars.AttachMenu(FStatus);
  FTree.PopupMenu := FBars.BarMenu;
  FBars.Load;
end;

function TAtlasSelfTestFrame.DotColor(AOutcome: TAtlasScenarioOutcome): TColor;
begin
  case AOutcome of
    TAtlasScenarioOutcome.Passed:
      Result := TAtlasUiTheme.TextColor(TAtlasSignalKind.Ok);
    TAtlasScenarioOutcome.Failed, TAtlasScenarioOutcome.Invalid:
      Result := TAtlasUiTheme.TextColor(TAtlasSignalKind.Error);
    TAtlasScenarioOutcome.Running:
      Result := TAtlasUiTheme.TextColor(TAtlasSignalKind.Warn);
  else
    Result := TAtlasUiTheme.SystemColor(Self, clGrayText);
  end;
end;

/// <summary>Punktbilder je Ergebnis in der Größe ASize (Pixel) zeichnen; hohl für „von Hand“ und „ungültig“.</summary>
procedure TAtlasSelfTestFrame.FillDotImages(ASize: Integer);
var
  mOutcome: TAtlasScenarioOutcome;
  mBitmap: TBitmap;
  mInset, mPen: Integer;
  mHollow: Boolean;
begin
  mInset := ASize div cDotInsetDivisor;
  mPen := ASize div 8;
  if mPen < 1 then
  begin
    mPen := 1;
  end;
  // Neue Größe leert die Liste; der Baum behält sie über Images.
  FImages.Clear;
  FImages.Width := ASize;
  FImages.Height := ASize;
  for mOutcome := Low(TAtlasScenarioOutcome) to High(TAtlasScenarioOutcome) do
  begin
    mHollow := (mOutcome = TAtlasScenarioOutcome.Manual) or (mOutcome = TAtlasScenarioOutcome.Invalid);
    mBitmap := TBitmap.Create;
    try
      mBitmap.SetSize(ASize, ASize);
      mBitmap.Canvas.Brush.Color := cMaskColor;
      mBitmap.Canvas.FillRect(TRect.Create(0, 0, ASize, ASize));
      mBitmap.Canvas.Pen.Color := DotColor(mOutcome);
      if mHollow then
      begin
        mBitmap.Canvas.Pen.Width := mPen;
      end
      else
      begin
        mBitmap.Canvas.Brush.Color := DotColor(mOutcome);
      end;
      mBitmap.Canvas.Ellipse(mInset, mInset, ASize - mInset, ASize - mInset);
      FImages.AddMasked(mBitmap, cMaskColor);
    finally
      mBitmap.Free;
    end;
  end;
end;

procedure TAtlasSelfTestFrame.RebuildRows;
begin
  FRows := TAtlasSelfTestTree.Build(FScenarios, FResults, OnlyFailed, SearchText);
end;

procedure TAtlasSelfTestFrame.FillSets;
var
  mCaption: string;
begin
  FSet.HandleNeeded;
  FSet.Items.BeginUpdate;
  try
    FSet.Items.Clear;
    for mCaption in FSetCaptions do
    begin
      FSet.Items.Add(mCaption);
    end;
  finally
    FSet.Items.EndUpdate;
  end;
  FSet.ItemIndex := FSetIndex;
  FSet.Enabled := Length(FSetCaptions) > 0;
end;

/// <summary>Knoten zu FRows anlegen; Data eines Knotens ist der Index seiner Zeile.</summary>
procedure TAtlasSelfTestFrame.AddItems(out AItems: TArray<TTreeNode>);
var
  mIndex, mParentRow: Integer;
  mItem: TTreeNode;
  mText: string;
begin
  AItems := nil;
  SetLength(AItems, Length(FRows));
  for mIndex := 0 to High(FRows) do
  begin
    mParentRow := FRows[mIndex].Parent;
    mText := TAtlasSelfTestTree.RowText(FRows[mIndex], FScenarios);
    if (mParentRow >= 0) and (mParentRow < mIndex) then
    begin
      mItem := FTree.Items.AddChildObject(AItems[mParentRow], mText, Pointer(NativeInt(mIndex)));
    end
    else
    begin
      mItem := FTree.Items.AddObject(nil, mText, Pointer(NativeInt(mIndex)));
    end;
    mItem.ImageIndex := Ord(FRows[mIndex].Outcome);
    mItem.SelectedIndex := mItem.ImageIndex;
    AItems[mIndex] := mItem;
  end;
end;

/// <summary>Bereich mit Fehlschlag oder Lauf offen, sonst wie zuletzt vom Benutzer gewählt, sonst nach der
/// Vorgabe der Zeile (bei sehr vielen Szenarien nur Bereiche mit Fehlschlag oder Lauf).</summary>
function TAtlasSelfTestFrame.AreaExpanded(const ARow: TAtlasSelfTestRow): Boolean;
var
  mState: Boolean;
begin
  if TAtlasSelfTestTree.IsFailure(ARow.Outcome) or (ARow.Outcome = TAtlasScenarioOutcome.Running) then
  begin
    Result := True;
  end
  else if FAreaState.TryGetValue(ARow.Area, mState) then
  begin
    Result := mState;
  end
  else
  begin
    Result := ARow.Expanded;
  end;
end;

procedure TAtlasSelfTestFrame.Restore(const AItems: TArray<TTreeNode>; const ASelected: TArray<Integer>;
  AFocused: Integer);
var
  mIndex, mRow: Integer;
  mScenario: Integer;
begin
  for mIndex := 0 to High(FRows) do
  begin
    if (FRows[mIndex].Kind = TAtlasSelfTestRowKind.Area) and AreaExpanded(FRows[mIndex]) then
    begin
      AItems[mIndex].Expand(False);
    end;
  end;
  for mScenario in ASelected do
  begin
    mRow := TAtlasSelfTestTree.RowOf(FRows, mScenario);
    if mRow >= 0 then
    begin
      AItems[mRow].Selected := True;
    end;
  end;
  mRow := TAtlasSelfTestTree.RowOf(FRows, AFocused);
  if mRow >= 0 then
  begin
    AItems[mRow].Focused := True;
  end;
end;

procedure TAtlasSelfTestFrame.FillControls;
var
  mItems: TArray<TTreeNode>;
  mSelected: TArray<Integer>;
  mFocused: Integer;
begin
  FillSets;
  FTree.HandleNeeded;
  // Auswahl über die Szenarien des Modells behalten (die Knoten zeigen noch auf die alten Zeilen).
  mSelected := SelectedScenarios;
  mFocused := FocusedScenario;
  FFilling := True;
  FTree.Items.BeginUpdate;
  try
    FTree.Items.Clear;
    AddItems(mItems);
    FTreeRows := FRows;
    Restore(mItems, mSelected, mFocused);
  finally
    FTree.Items.EndUpdate;
    FFilling := False;
  end;
  UpdateEmpty;
  ShowDetails;
  UpdateButtons;
end;

function TAtlasSelfTestFrame.RowOf(ANode: TTreeNode): Integer;
begin
  Result := -1;
  if ANode <> nil then
  begin
    Result := Integer(NativeInt(ANode.Data));
  end;
  if (Result < 0) or (Result > High(FTreeRows)) then
  begin
    Result := -1;
  end;
end;

procedure TAtlasSelfTestFrame.UpdateEmpty;
begin
  FEmpty.Visible := Length(FRows) = 0;
  FTree.Visible := Length(FRows) > 0;
  if Length(FScenarios) = 0 then
  begin
    FEmpty.Caption := TAtlasSelfTestHostingTexts.Text(TId.Empty);
  end
  else
  begin
    FEmpty.Caption := TAtlasSelfTestHostingTexts.Text(TId.NoMatch);
  end;
end;

procedure TAtlasSelfTestFrame.UpdateButtons;
var
  mIndex: Integer;
  mHasResult: Boolean;
begin
  mHasResult := False;
  for mIndex := 0 to High(FResults) do
  begin
    if FResults[mIndex].Outcome <> TAtlasScenarioOutcome.NotRun then
    begin
      mHasResult := True;
    end;
  end;
  FRunAll.Enabled := not FRunning and (Length(FScenarios) > 0);
  FRunFailed.Enabled := not FRunning and (Length(TAtlasSelfTestTree.FailedOf(FResults)) > 0);
  FRunSelected.Enabled := not FRunning and (Length(SelectedScenarios) > 0);
  FSaveReport.Enabled := not FRunning and mHasResult;
  FStop.Visible := FRunning;
end;

function TAtlasSelfTestFrame.ResultAt(AIndex: Integer): TAtlasScenarioResult;
begin
  Result := Default(TAtlasScenarioResult);
  if (AIndex >= 0) and (AIndex <= High(FResults)) then
  begin
    Result := FResults[AIndex];
  end;
end;

procedure TAtlasSelfTestFrame.ShowDetails;
var
  mIndex: Integer;
  mLines: TArray<string>;
  mLine: string;
  mText: string;
begin
  mIndex := FocusedScenario;
  if (mIndex >= 0) and (mIndex <= High(FScenarios)) then
  begin
    mLines := TAtlasSelfTestDetails.Lines(FScenarios[mIndex], ResultAt(mIndex));
  end
  else
  begin
    mLines := TArray<string>.Create(TAtlasSelfTestHostingTexts.Text(TId.DetailNone));
  end;
  mText := '';
  for mLine in mLines do
  begin
    if mText <> '' then
    begin
      mText := mText + sLineBreak;
    end;
    mText := mText + mLine;
  end;
  FDetails.Text := mText;
end;

procedure TAtlasSelfTestFrame.FitDetails;
var
  mHeight: Integer;
begin
  if (FTreeArea = nil) or (FDetails = nil) then
  begin
    Exit;
  end;
  mHeight := TAtlasSelfTestLayout.DetailsHeight(FTreeArea.Height + FDetails.Height, FWantedDetails,
    Scaled96(TAtlasSelfTestLayout.cMinTreeHeight), Scaled96(TAtlasSelfTestLayout.cMinDetailsHeight));
  if mHeight <> FDetails.Height then
  begin
    FDetails.Height := mHeight;
  end;
end;

procedure TAtlasSelfTestFrame.Resize;
begin
  inherited Resize;
  // Resize kommt schon beim Laden der DFM, vor den Steuerelementen.
  FitDetails;
end;

procedure TAtlasSelfTestFrame.ChangeScale(AM, AD: Integer; AIsDpiChange: Boolean);
begin
  inherited ChangeScale(AM, AD, AIsDpiChange);
  // Läuft auch beim Laden der DFM, bevor die Steuerelemente bestehen.
  FWantedDetails := MulDiv(FWantedDetails, AM, AD);
  if AIsDpiChange and (FImages <> nil) then
  begin
    FillDotImages(MulDiv(FImages.Width, AM, AD));
  end;
end;

procedure TAtlasSelfTestFrame.SplitterMoved(Sender: TObject);
begin
  if FDetails <> nil then
  begin
    FWantedDetails := FDetails.Height;
  end;
  FitDetails;
end;

procedure TAtlasSelfTestFrame.OpenLocation;
var
  mRow: Integer;
begin
  if not FTree.HandleAllocated then
  begin
    Exit;
  end;
  mRow := RowOf(FTree.Selected);
  if mRow < 0 then
  begin
    Exit;
  end;
  if FTreeRows[mRow].Kind = TAtlasSelfTestRowKind.Area then
  begin
    FTree.Selected.Expanded := not FTree.Selected.Expanded;
  end
  else if Assigned(FHandlers.OnOpenLocation) then
  begin
    FHandlers.OnOpenLocation(FTreeRows[mRow].Index);
  end;
end;

procedure TAtlasSelfTestFrame.OpenFile;
var
  mIndex: Integer;
begin
  mIndex := FocusedScenario;
  if (mIndex >= 0) and Assigned(FHandlers.OnOpenFile) then
  begin
    FHandlers.OnOpenFile(mIndex);
  end;
end;

procedure TAtlasSelfTestFrame.ButtonClick(Sender: TObject);
begin
  if Sender = FRunAll then
  begin
    TAtlasCalls.Call(FHandlers.OnRunAll);
  end
  else if Sender = FRunFailed then
  begin
    TAtlasCalls.Call(FHandlers.OnRunFailed);
  end
  else if Sender = FRunSelected then
  begin
    TAtlasCalls.Call(FHandlers.OnRunSelected);
  end
  else if Sender = FSaveReport then
  begin
    TAtlasCalls.Call(FHandlers.OnSaveReport);
  end
  else if Sender = FStop then
  begin
    TAtlasCalls.Call(FHandlers.OnStop);
  end;
end;

procedure TAtlasSelfTestFrame.SetChange(Sender: TObject);
begin
  FSetIndex := FSet.ItemIndex;
  if Assigned(FHandlers.OnSet) then
  begin
    FHandlers.OnSet(FSetIndex);
  end;
end;

procedure TAtlasSelfTestFrame.FilterChange(Sender: TObject);
begin
  RebuildRows;
  Refill;
end;

procedure TAtlasSelfTestFrame.TreeDblClick(Sender: TObject);
begin
  OpenLocation;
end;

procedure TAtlasSelfTestFrame.TreeKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_RETURN) and (Shift = []) then
  begin
    Key := 0;
    OpenLocation;
  end
  else if (Key = Ord('R')) and (Shift = [ssCtrl]) then
  begin
    Key := 0;
    if FRunSelected.Enabled then
    begin
      TAtlasCalls.Call(FHandlers.OnRunSelected);
    end;
  end
  else if (Key = Ord('F')) and (Shift = [ssCtrl]) then
  begin
    Key := 0;
    if FRunFailed.Enabled then
    begin
      TAtlasCalls.Call(FHandlers.OnRunFailed);
    end;
  end
  else if (Key = VK_F4) and (Shift = []) then
  begin
    Key := 0;
    OpenFile;
  end;
end;

procedure TAtlasSelfTestFrame.TreeChange(Sender: TObject; Node: TTreeNode);
begin
  if FFilling then
  begin
    Exit;
  end;
  ShowDetails;
  UpdateButtons;
end;

procedure TAtlasSelfTestFrame.TreeExpanded(Sender: TObject; Node: TTreeNode);
var
  mRow: Integer;
begin
  mRow := RowOf(Node);
  if (not FFilling) and (mRow >= 0) and (FTreeRows[mRow].Kind = TAtlasSelfTestRowKind.Area) then
  begin
    FAreaState.AddOrSetValue(FTreeRows[mRow].Area, True);
  end;
end;

procedure TAtlasSelfTestFrame.TreeCollapsed(Sender: TObject; Node: TTreeNode);
var
  mRow: Integer;
begin
  mRow := RowOf(Node);
  if (not FFilling) and (mRow >= 0) and (FTreeRows[mRow].Kind = TAtlasSelfTestRowKind.Area) then
  begin
    FAreaState.AddOrSetValue(FTreeRows[mRow].Area, False);
  end;
end;

procedure TAtlasSelfTestFrame.TreeAdvancedCustomDrawItem(Sender: TCustomTreeView; Node: TTreeNode;
  State: TCustomDrawState; Stage: TCustomDrawStage; var PaintImages, DefaultDraw: Boolean);
var
  mRow: Integer;
  mText: string;
begin
  PaintImages := True;
  DefaultDraw := True;
  // Fläche und Schrift über den Stil: Systemfarben auf der Canvas wären im dunklen IDE-Thema hell.
  TAtlasUiTheme.RowColors(Sender.Canvas, Sender, Node.Selected, False);
  if Stage <> cdPostPaint then
  begin
    Exit;
  end;
  mRow := RowOf(Node);
  if mRow < 0 then
  begin
    Exit;
  end;
  mText := TAtlasSelfTestTree.TimeText(FTreeRows[mRow]);
  if mText <> '' then
  begin
    DrawTime(Sender, Node, mText);
  end;
end;

/// <summary>Zeit rechtsbündig in der zweiten Spalte am rechten Rand; die Spalte deckt den Rest der Zeile ab, der
/// Text davor gibt also nach.</summary>
procedure TAtlasSelfTestFrame.DrawTime(ATree: TCustomTreeView; ANode: TTreeNode; const AText: string);
var
  mItem, mColumn, mTextRect: TRect;
  mWidth: Integer;
begin
  mItem := ANode.DisplayRect(False);
  mWidth := Scaled96(TAtlasSelfTestLayout.TimeColumnWidth(Unscaled96(ATree.Canvas.TextWidth(AText)),
    TAtlasSelfTestLayout.cGap));
  mColumn := TRect.Create(ATree.ClientWidth - mWidth, mItem.Top, ATree.ClientWidth, mItem.Bottom);
  TAtlasUiTheme.RowColors(ATree.Canvas, ATree, ANode.Selected, False);
  ATree.Canvas.FillRect(mColumn);
  TAtlasUiTheme.RowColors(ATree.Canvas, ATree, ANode.Selected, True);
  ATree.Canvas.Brush.Style := bsClear;
  mTextRect := mColumn;
  Dec(mTextRect.Right, Scaled96(TAtlasSelfTestLayout.cGap));
  DrawText(ATree.Canvas.Handle, PChar(AText), Length(AText), mTextRect,
    DT_RIGHT or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX);
end;

procedure TAtlasSelfTestFrame.SetHandlers(const AHandlers: TAtlasSelfTestHandlers);
begin
  FHandlers := AHandlers;
end;

procedure TAtlasSelfTestFrame.SetSets(const ACaptions: TArray<string>; AIndex: Integer);
begin
  FSetCaptions := ACaptions;
  FSetIndex := AIndex;
  Refill;
end;

procedure TAtlasSelfTestFrame.SetScenarios(const AScenarios: TArray<TAtlasScenario>;
  const AResults: TArray<TAtlasScenarioResult>);
begin
  FScenarios := AScenarios;
  FResults := AResults;
  RebuildRows;
  Refill;
end;

procedure TAtlasSelfTestFrame.SetStatus(const AStatus: string);
begin
  FStatus.Caption := AStatus;
  FStatus.Hint := AStatus;
end;

procedure TAtlasSelfTestFrame.SetMessage(const AText: string);
begin
  FMessage.Caption := AText;
  FMessage.StyleElements := FMessage.StyleElements - [seFont];
  FMessage.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Warn);
  FMessage.Visible := AText <> '';
end;

procedure TAtlasSelfTestFrame.SetRunning(ABusy: Boolean);
begin
  FRunning := ABusy;
  UpdateButtons;
end;

function TAtlasSelfTestFrame.SelectedScenarios: TArray<Integer>;
var
  mIndex, mScenario: Integer;
begin
  Result := nil;
  if not FTree.HandleAllocated then
  begin
    Exit;
  end;
  for mIndex := 0 to Integer(FTree.SelectionCount) - 1 do
  begin
    for mScenario in TAtlasSelfTestTree.ScenariosOf(FTreeRows, RowOf(FTree.Selections[mIndex])) do
    begin
      if not ContainsIndex(Result, mScenario) then
      begin
        Result := Result + [mScenario];
      end;
    end;
  end;
end;

function TAtlasSelfTestFrame.FocusedScenario: Integer;
var
  mRow: Integer;
begin
  Result := -1;
  if not FTree.HandleAllocated then
  begin
    Exit;
  end;
  mRow := RowOf(FTree.Selected);
  if (mRow >= 0) and (FTreeRows[mRow].Kind = TAtlasSelfTestRowKind.Scenario) then
  begin
    Result := FTreeRows[mRow].Index;
  end;
end;

function TAtlasSelfTestFrame.OnlyFailed: Boolean;
begin
  Result := FOnlyFailed.Checked;
end;

function TAtlasSelfTestFrame.SearchText: string;
begin
  Result := Trim(FSearch.Text);
end;

procedure TAtlasSelfTestFrame.ThemeChanged;
begin
  FillDotImages(FImages.Width);
  if FMessage.Visible then
  begin
    FMessage.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Warn);
  end;
  FTree.Invalidate;
end;

end.
