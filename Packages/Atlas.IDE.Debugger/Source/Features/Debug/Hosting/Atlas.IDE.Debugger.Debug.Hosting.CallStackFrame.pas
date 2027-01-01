/// <summary>Inhalt des Seitenfensters „Atlas-Aufrufstapel“: Suche, Vergleich, Kopieren, Liste der Rahmen und Stapel des
/// letzten Halts.</summary>
/// <remarks>
/// Inhalt des Seitenfensters „Atlas-Aufrufstapel“ (#843), reine VCL: oben Suche, „Mit letztem Halt vergleichen“,
/// „Kopieren“ (Menü: als Text, als Markdown, nur eigener Code) und die Statuszeile; darunter die Liste der Rahmen
/// (Routine mit Parametern, Unit:Zeile), rechts bei eingeschaltetem Vergleich der Stapel beim letzten Halt an
/// derselben Stelle; unten die Tastenhinweise.
///   - Bibliotheksrahmen in Folge stehen grau als eine Zeile „▸ 7 Aufrufe in VCL“ mit erster und letzter Routine;
///     Enter oder Doppelklick klappt auf (OnExpand), auf einem Rahmen springt es (OnOpenFrame).
///   - Treffer der Suche stehen fett in der Akzentfarbe, zugeklappte Gruppen nennen ihre Treffer.
///   - Mit Vergleich sind neue Rahmen und Rahmen mit geänderten Parametern mit „≠“ und in der Warnfarbe markiert.
/// Die Leiste oben ist ein eigenes Steuerelement (TAtlasCallStackBar). Die IDE-Schicht ruft nach jedem Halt SetStack
/// und nach jeder Auswertung UpdateStack. Die DFM ist leer; aufgebaut wird im Code, gefüllt erst mit Fenster
/// (CreateWnd).</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.CallStackFrame;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Menus,
  Vcl.Forms,
  Atlas.IDE.Debugger.Debug.Hosting.CallStackTexts,
  Atlas.Vcl.Forms.FillFrame,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Hosting.Logic;

type
  /// <summary>Leiste über der Liste: Suche, „Mit letztem Halt vergleichen“, „Kopieren“ mit Menü und Statuszeile.
  /// OnChange nach Eingabe in der Suche und Klick auf den Vergleich, OnCopy nach der Wahl im Menü
  /// (Markdown?).</summary>
  TAtlasCallStackBar = class(TPanel)
  private
    FSearch: TEdit;
    FCompare: TCheckBox;
    FCopy: TButton;
    FCopyMenu: TPopupMenu;
    FOwnOnly: TMenuItem;
    FStatus: TLabel;
    FOnChange: TNotifyEvent;
    FOnCopy: TProc<Boolean>;
    /// <summary>Suche oder Vergleich geändert: meldet OnChange.</summary>
    procedure Changed(Sender: TObject);
    /// <summary>Öffnet das Menü „Kopieren“ unter dem Knopf.</summary>
    procedure CopyClick(Sender: TObject);
    /// <summary>Kopiert den Stapel als Text.</summary>
    procedure CopyTextClick(Sender: TObject);
    /// <summary>Kopiert den Stapel als Markdown.</summary>
    procedure CopyMarkdownClick(Sender: TObject);
    /// <summary>Neuer Eintrag des Kopiermenüs mit Beschriftung ACaption und Klick AClick.</summary>
    function MenuItem(ACaption: TAtlasCallStackTextId; AClick: TNotifyEvent): TMenuItem;
  protected
    /// <summary>Fließend anordnen: Was nicht mehr in die Zeile passt, rückt in die nächste; die Leiste wächst mit
    /// (schmales Dockfenster).</summary>
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Auch ohne Fenster neu anordnen (Resize kommt erst mit WM_SIZE).</summary>
    procedure SetBounds(ALeft, ATop, AWidth, AHeight: Integer); override;
    /// <summary>Höhe für AWidth: Zahl der Zeilen der fließenden Anordnung mal Zeilenhöhe.</summary>
    function HeightFor(AWidth: Integer): Integer;
    /// <summary>Suchtext ohne Leerzeichen am Rand.</summary>
    function Query: string;
    /// <summary>Ist „Mit letztem Halt vergleichen“ eingeschaltet?</summary>
    function Comparing: Boolean;
    /// <summary>Suchfeld.</summary>
    property SearchEdit: TEdit read FSearch;
    /// <summary>„Mit letztem Halt vergleichen“.</summary>
    property CompareCheck: TCheckBox read FCompare;
    /// <summary>Menüeintrag „nur eigener Code“.</summary>
    property OwnOnlyItem: TMenuItem read FOwnOnly;
    /// <summary>Statuszeile.</summary>
    property StatusLabel: TLabel read FStatus;
    /// <summary>Suche oder Vergleich geändert.</summary>
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    /// <summary>Kopieren; der Wert sagt, ob als Markdown.</summary>
    property OnCopy: TProc<Boolean> read FOnCopy write FOnCopy;
  end;

  TAtlasDebugCallStackFrame = class(TAtlasFillFrame)
  private
    FDebug: TAtlasDebugLogic;
    FBar: TAtlasCallStackBar;
    FList: TListView;
    FSplitter: TSplitter;
    /// <summary>Stapel des letzten Halts.</summary>
    FLast: record
      /// <summary>Die Liste.</summary>
      List: TListView;
      /// <summary>Die Rahmen.</summary>
      Stack: TAtlasDebugStackView;
      /// <summary>Gibt es einen früheren Halt an dieser Stelle?</summary>
      Known: Boolean;
    end;
    FStack: TAtlasDebugStackView;
    FRows: TAtlasDebugStackRows;
    FExpanded: TArray<Integer>;
    FStatusText: string;
    FOnOpenFrame: TProc<Integer>;
    FOnExpand: TProc;
    FOnCopied: TProc<Integer>;
    /// <summary>Merkt die Dienste und füllt, was ohne sie leer blieb.</summary>
    procedure SetDebug(AValue: TAtlasDebugLogic);
    /// <summary>Legt die Listen, den Teiler und die Fußzeile an.</summary>
    procedure BuildLists;
    /// <summary>Zeigt oder verbirgt den Stapel des letzten Halts und füllt ihn.</summary>
    procedure FillPrevious;
    /// <summary>Index der Zeile zum Listeneintrag AItem; -1 ohne.</summary>
    function RowIndex(AItem: TListItem): Integer;
    /// <summary>Leiste geändert: füllt neu.</summary>
    procedure BarChange(Sender: TObject);
    /// <summary>Doppelklick: öffnet den gewählten Rahmen.</summary>
    procedure ListDblClick(Sender: TObject);
    /// <summary>Passt die Breite der ersten Spalte an die Liste an.</summary>
    procedure ListResize(Sender: TObject);
    /// <summary>Eingabetaste öffnet den Rahmen, Strg+C kopiert.</summary>
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Zeichnet eine Zeile der Liste in den Farben des Themas.</summary>
    procedure ListCustomDrawItem(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState;
      var DefaultDraw: Boolean);
    /// <summary>Zeichnet eine Teilzelle der Liste in den Farben des Themas.</summary>
    procedure ListCustomDrawSubItem(Sender: TCustomListView; Item: TListItem; SubItem: Integer;
      State: TCustomDrawState; var DefaultDraw: Boolean);
    /// <summary>Zeichnet eine Zeile des letzten Halts, geänderte Rahmen hervorgehoben.</summary>
    procedure PreviousCustomDrawItem(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState;
      var DefaultDraw: Boolean);
    /// <summary>Setzt Farben und Schrift der Zeile zu AItem auf ACanvas.</summary>
    procedure DrawRow(ACanvas: TCanvas; AItem: TListItem);
  protected
    procedure FillControls; override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Neuer Halt: Stapel zeigen, Gruppen zu. APrevious: Stapel beim letzten Halt an derselben Stelle
    /// (AHasPrevious); beide schon verglichen.</summary>
    procedure SetStack(const AStack, APrevious: TAtlasDebugStackView; AHasPrevious: Boolean);
    /// <summary>Namen oder Werte sind nachgekommen: neu zeichnen, Auswahl und Gruppen bleiben.</summary>
    procedure UpdateStack(const AStack, APrevious: TAtlasDebugStackView);
    /// <summary>Nur eine Zeile (Programm läuft); die Liste ist leer.</summary>
    procedure ShowStatus(const AText: string);
    /// <summary>Zeile AIndex ausführen: Gruppe aufklappen (OnExpand) bzw. Rahmen melden (OnOpenFrame).</summary>
    procedure OpenRow(AIndex: Integer);
    /// <summary>Text zum Kopieren nach der Wahl im Menü (nur eigener Code).</summary>
    function CopyText(AMarkdown: Boolean): string;
    /// <summary>In die Zwischenablage; meldet die Zahl der Rahmen (OnCopied).</summary>
    procedure CopyToClipboard(AMarkdown: Boolean);
    /// <summary>Leiste oben.</summary>
    property Bar: TAtlasCallStackBar read FBar;
    /// <summary>Liste der Rahmen.</summary>
    property List: TListView read FList;
    /// <summary>Liste des letzten Halts.</summary>
    property PreviousList: TListView read FLast.List;
    /// <summary>Angezeigte Zeilen.</summary>
    property Rows: TAtlasDebugStackRows read FRows;
    /// <summary>Rahmen öffnen; Index des Eintrags.</summary>
    property OnOpenFrame: TProc<Integer> read FOnOpenFrame write FOnOpenFrame;
    /// <summary>Gruppe aufklappen.</summary>
    property OnExpand: TProc read FOnExpand write FOnExpand;
    /// <summary>Kopiert; Anzahl der Rahmen.</summary>
    property OnCopied: TProc<Integer> read FOnCopied write FOnCopied;
    /// <summary>Dienste des Debuggers; das Fenster setzt sie, sobald die IDE den Frame angelegt hat.</summary>
    property Debug: TAtlasDebugLogic read FDebug write SetDebug;
  end;

  /// <summary>Texte der Zeilen, ohne Fenster prüfbar.</summary>
  TAtlasCallStackTexts = class
  public const
    cChangedMark = '≠ ';
  public
    /// <summary>Text des Rahmens AEntry, beim Vergleich (AComparing) geänderte markiert.</summary>
    class function FrameText(ADebug: TAtlasDebugLogic; const AEntry: TAtlasDebugStackEntry;
      AComparing: Boolean): string; static;
    /// <summary>Text einer zusammengefassten Gruppe ARow aus AStack, mit Bereich und Treffern der Suche.</summary>
    class function GroupText(ADebug: TAtlasDebugLogic; const AStack: TAtlasDebugStackView;
      const ARow: TAtlasDebugStackRow;
      const AQuery: string): string; static;
    /// <summary>Statuszeile: Anzahl der Rahmen und der eigenen, bei einer Suche AQuery mit der Zahl der
    /// Treffer.</summary>
    class function StatusText(ADebug: TAtlasDebugLogic; const AStack: TAtlasDebugStackView;
      const ARows: TAtlasDebugStackRows;
      const AQuery: string): string; static;
    /// <summary>Zellen einer Zeile: Rahmen bzw. Gruppe, dann Unit:Zeile bzw. erste und letzte Routine.</summary>
    class function RowCells(ADebug: TAtlasDebugLogic; const AStack: TAtlasDebugStackView;
      const ARow: TAtlasDebugStackRow;
      const AQuery: string; AComparing: Boolean): TArray<string>; static;
  end;

implementation

uses
  Atlas.Vcl.Controls.ListView,
  System.Types,
  System.Math,
  Winapi.Windows,
  Vcl.Clipbrd,
  Atlas.Vcl.Theme.Service;

{$R *.dfm}

const
  cBarHeight = 28;
  cGap = 6;
  cEditTop = 3;
  cSearchWidth = 200;
  cCompareWidth = 190;
  cButtonWidth = 90;
  cFrameColumn = 420;
  cLocationColumn = 150;
  cPreviousWidth = 300;
  cPreviousColumn = 280;
  cBasePpi = 96;
  cFooterHeight = 17;
  cMinFrameColumn = 120;
  cMinSearchWidth = 80;
  cChangedColor = TColor($0050A0E0);
  cHitColor = TColor($00D08020);

{ TAtlasCallStackTexts }

class function TAtlasCallStackTexts.FrameText(ADebug: TAtlasDebugLogic; const AEntry: TAtlasDebugStackEntry;
  AComparing: Boolean): string;
begin
  Result := ADebug.CallStackLogic.EntryText(AEntry);
  if AComparing and (AEntry.Changed or ADebug.CallStackLogic.EntryParamsChanged(AEntry)) then
  begin
    Result := cChangedMark + Result;
  end;
end;

class function TAtlasCallStackTexts.GroupText(ADebug: TAtlasDebugLogic; const AStack: TAtlasDebugStackView;
  const ARow: TAtlasDebugStackRow;
  const AQuery: string): string;
var
  mArea: string;
  mHits: Integer;
begin
  mArea := ADebug.CallStackLogic.StackArea(AStack, ARow);
  if mArea = '' then
  begin
    Result := TAtlasCallStackStrings.Fmt(TAtlasCallStackTextId.CallStackGroupMixed, [ARow.Count]);
  end
  else
  begin
    Result := TAtlasCallStackStrings.Fmt(TAtlasCallStackTextId.CallStackGroup, [ARow.Count, mArea]);
  end;
  mHits := ADebug.CallStackLogic.StackHits(AStack, ARow, AQuery);
  if mHits > 0 then
  begin
    Result := Result + TAtlasCallStackStrings.Fmt(TAtlasCallStackTextId.CallStackGroupHits, [mHits]);
  end;
end;

class function TAtlasCallStackTexts.StatusText(ADebug: TAtlasDebugLogic; const AStack: TAtlasDebugStackView;
  const ARows: TAtlasDebugStackRows;
  const AQuery: string): string;
var
  mOwn, mHits, mIndex: Integer;
  mRow: TAtlasDebugStackRow;
begin
  mOwn := 0;
  for mIndex := 0 to AStack.Count - 1 do
  begin
    if AStack.Entries[mIndex].Frame.Own then
    begin
      Inc(mOwn);
    end;
  end;
  Result := TAtlasCallStackStrings.Fmt(TAtlasCallStackTextId.CallStackStatus, [AStack.Count, mOwn]);
  if Trim(AQuery) = '' then
  begin
    Exit;
  end;
  mHits := 0;
  for mRow in ARows do
  begin
    Inc(mHits, ADebug.CallStackLogic.StackHits(AStack, mRow, AQuery));
  end;
  Result := Result + ' · ' + TAtlasCallStackStrings.Fmt(TAtlasCallStackTextId.CallStackHits, [mHits]);
end;

class function TAtlasCallStackTexts.RowCells(ADebug: TAtlasDebugLogic; const AStack: TAtlasDebugStackView;
  const ARow: TAtlasDebugStackRow;
  const AQuery: string; AComparing: Boolean): TArray<string>;
begin
  if ARow.Kind = TAtlasDebugStackRowKind.LibraryGroup then
  begin
    Result := [GroupText(ADebug, AStack, ARow, AQuery), ADebug.CallStackLogic.StackHint(AStack, ARow)];
  end
  else
  begin
    Result := [FrameText(ADebug, AStack.Entries[ARow.First], AComparing),
    ADebug.CallStackLogic.EntryLocation(AStack.Entries[ARow.First])];
  end;
end;

{ TAtlasCallStackBar }

constructor TAtlasCallStackBar.Create(AOwner: TComponent);
var
  mLeft: Integer;
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  mLeft := MulDiv(cGap, CurrentPPI, cBasePpi);
  FSearch := TEdit.Create(Self);
  FSearch.TextHint := TAtlasCallStackStrings.Text(TAtlasCallStackTextId.CallStackSearchHint);
  FSearch.SetBounds(mLeft, MulDiv(cEditTop, CurrentPPI, cBasePpi), MulDiv(cSearchWidth, CurrentPPI, cBasePpi),
    MulDiv(cBarHeight - cGap, CurrentPPI, cBasePpi));
  FSearch.OnChange := Changed;
  FSearch.Parent := Self;
  FCompare := TCheckBox.Create(Self);
  FCompare.Caption := TAtlasCallStackStrings.Text(TAtlasCallStackTextId.CallStackCompare);
  FCompare.SetBounds(FSearch.Left + FSearch.Width + mLeft, FSearch.Top, MulDiv(cCompareWidth, CurrentPPI, cBasePpi),
    FSearch.Height);
  FCompare.OnClick := Changed;
  FCompare.Parent := Self;
  FCopyMenu := TPopupMenu.Create(Self);
  FCopyMenu.Items.Add(MenuItem(TAtlasCallStackTextId.CallStackCopyText, CopyTextClick));
  FCopyMenu.Items.Add(MenuItem(TAtlasCallStackTextId.CallStackCopyMarkdown, CopyMarkdownClick));
  FCopyMenu.Items.Add(NewLine);
  FOwnOnly := MenuItem(TAtlasCallStackTextId.CallStackCopyOwnOnly, nil);
  FOwnOnly.AutoCheck := True;
  FCopyMenu.Items.Add(FOwnOnly);
  FCopy := TButton.Create(Self);
  FCopy.Caption := TAtlasCallStackStrings.Text(TAtlasCallStackTextId.CallStackCopy) + ' ▾';
  FCopy.SetBounds(FCompare.Left + FCompare.Width + mLeft, FSearch.Top, MulDiv(cButtonWidth, CurrentPPI, cBasePpi),
    FSearch.Height);
  FCopy.OnClick := CopyClick;
  FCopy.Parent := Self;
  FStatus := TLabel.Create(Self);
  FStatus.Left := FCopy.Left + FCopy.Width + mLeft;
  FStatus.Top := FSearch.Top + MulDiv(cGap, CurrentPPI, cBasePpi) div 2;
  FStatus.Parent := Self;
end;

procedure TAtlasCallStackBar.Changed(Sender: TObject);
begin
  if Assigned(FOnChange) then
  begin
    FOnChange(Self);
  end;
end;

procedure TAtlasCallStackBar.CopyClick(Sender: TObject);
var
  mPoint: TPoint;
begin
  mPoint := FCopy.ClientToScreen(TPoint.Create(0, FCopy.Height));
  FCopyMenu.Popup(mPoint.X, mPoint.Y);
end;

procedure TAtlasCallStackBar.CopyTextClick(Sender: TObject);
begin
  if Assigned(FOnCopy) then
  begin
    FOnCopy(False);
  end;
end;

procedure TAtlasCallStackBar.CopyMarkdownClick(Sender: TObject);
begin
  if Assigned(FOnCopy) then
  begin
    FOnCopy(True);
  end;
end;

function TAtlasCallStackBar.MenuItem(ACaption: TAtlasCallStackTextId; AClick: TNotifyEvent): TMenuItem;
begin
  Result := TMenuItem.Create(FCopyMenu);
  Result.Caption := TAtlasCallStackStrings.Text(ACaption);
  Result.OnClick := AClick;
end;

/// <summary>Fließende Anordnung von AControls in AWidth: setzt Left/Top (wenn APlace) und liefert die Zeilen.
/// Die Suche wird nie breiter als die Zeile.</summary>
function FlowControls(const AControls: array of TControl; AWidth, AGap, ARowHeight, ATop: Integer;
  APlace: Boolean): Integer;
var
  mControl: TControl;
  mLeft, mWidth: Integer;
begin
  Result := 1;
  mLeft := AGap;
  for mControl in AControls do
  begin
    mWidth := mControl.Width;
    if (mLeft > AGap) and (mLeft + mWidth + AGap > AWidth) then
    begin
      Inc(Result);
      mLeft := AGap;
    end;
    if APlace then
    begin
      mControl.SetBounds(mLeft, ATop + (Result - 1) * ARowHeight, mWidth, mControl.Height);
    end;
    Inc(mLeft, mWidth + AGap);
  end;
end;

{ TAtlasCallStackBar }

function TAtlasCallStackBar.HeightFor(AWidth: Integer): Integer;
begin
  Result := FlowControls([FSearch, FCompare, FCopy], AWidth, MulDiv(cGap, CurrentPPI, cBasePpi),
    MulDiv(cBarHeight, CurrentPPI, cBasePpi), 0, False) * MulDiv(cBarHeight, CurrentPPI, cBasePpi);
end;

procedure TAtlasCallStackBar.SetBounds(ALeft, ATop, AWidth, AHeight: Integer);
begin
  if (FSearch <> nil) and (AWidth > 0) and (Parent <> nil) then
  begin
    // Höhe gleich aus der Breite: Die Ausrichtung übernimmt sie in einem Zug, ohne zweiten Durchlauf.
    AHeight := HeightFor(AWidth);
  end;
  inherited SetBounds(ALeft, ATop, AWidth, AHeight);
  // Ohne Parent kein ClientWidth (braucht ein Fenster).
  if Parent <> nil then
  begin
    Resize;
  end;
end;

procedure TAtlasCallStackBar.Resize;
var
  mGap, mRowHeight, mRows: Integer;
begin
  inherited;
  if FSearch = nil then
  begin
    Exit;
  end;
  mGap := MulDiv(cGap, CurrentPPI, cBasePpi);
  mRowHeight := MulDiv(cBarHeight, CurrentPPI, cBasePpi);
  FSearch.Width := Max(MulDiv(cMinSearchWidth, CurrentPPI, cBasePpi), Min(MulDiv(cSearchWidth, CurrentPPI, cBasePpi),
    ClientWidth - 2 * mGap));
  mRows := FlowControls([FSearch, FCompare, FCopy], ClientWidth, mGap, mRowHeight,
    MulDiv(cEditTop, CurrentPPI, cBasePpi), True);
  // Statuszeile hinter „Kopieren“, sonst nicht sichtbar: Sie steht auch im Fenster unten nicht.
  FStatus.Left := FCopy.Left + FCopy.Width + mGap;
  FStatus.Top := FCopy.Top + mGap div 2;
  if Height <> mRows * mRowHeight then
  begin
    Height := mRows * mRowHeight;
  end;
end;

function TAtlasCallStackBar.Query: string;
begin
  Result := Trim(FSearch.Text);
end;

function TAtlasCallStackBar.Comparing: Boolean;
begin
  Result := FCompare.Checked;
end;

{ TAtlasDebugCallStackFrame }

constructor TAtlasDebugCallStackFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FBar := TAtlasCallStackBar.Create(Self);
  FBar.Top := 0;
  FBar.Height := MulDiv(cBarHeight, CurrentPPI, cBasePpi);
  FBar.Align := alTop;
  FBar.Parent := Self;
  FBar.OnChange := BarChange;
  FBar.OnCopy :=
    procedure(AMarkdown: Boolean)
    begin
      CopyToClipboard(AMarkdown);
    end;
  BuildLists;
end;

/// <summary>Spalte mit ACaption und AWidth (logische Pixel) an AList.</summary>
procedure AddColumn(AList: TListView; const ACaption: string; AWidth: Integer);
var
  mColumn: TListColumn;
begin
  mColumn := AList.Columns.Add;
  mColumn.Caption := ACaption;
  mColumn.Width := MulDiv(AWidth, AList.CurrentPPI, cBasePpi);
end;

/// <summary>Liste für Rahmen: Bericht, ganze Zeile, nur lesen.</summary>
function NewList(AOwner: TComponent; AParent: TWinControl): TListView;
begin
  Result := TAtlasListView.Create(AOwner);
  Result.ViewStyle := vsReport;
  Result.RowSelect := True;
  Result.HideSelection := False;
  Result.ReadOnly := True;
  Result.MultiSelect := False;
  Result.ColumnClick := False;
  Result.Parent := AParent;
end;

{ TAtlasDebugCallStackFrame }

procedure TAtlasDebugCallStackFrame.BuildLists;
var
  mFooter: TLabel;
begin
  mFooter := TLabel.Create(Self);
  mFooter.Caption := TAtlasCallStackStrings.Text(TAtlasCallStackTextId.CallStackFooter);
  // Schmales Fenster: mit „…“ kürzen, ganzer Text als Tooltip.
  mFooter.Hint := mFooter.Caption;
  mFooter.ShowHint := True;
  mFooter.AutoSize := False;
  mFooter.EllipsisPosition := epEndEllipsis;
  mFooter.Height := MulDiv(cFooterHeight, CurrentPPI, cBasePpi);
  mFooter.Align := alBottom;
  mFooter.Parent := Self;
  FLast.List := NewList(Self, Self);
  FLast.List.Width := MulDiv(cPreviousWidth, CurrentPPI, cBasePpi);
  FLast.List.Align := alRight;
  FLast.List.Visible := False;
  AddColumn(FLast.List, TAtlasCallStackStrings.Text(TAtlasCallStackTextId.CallStackPrevious), cPreviousColumn);
  FLast.List.OnCustomDrawItem := PreviousCustomDrawItem;
  FSplitter := TSplitter.Create(Self);
  FSplitter.Align := alRight;
  FSplitter.Visible := False;
  FSplitter.Parent := Self;
  FList := NewList(Self, Self);
  FList.Align := alClient;
  AddColumn(FList, TAtlasCallStackStrings.Text(TAtlasCallStackTextId.CallStackColumnFrame), cFrameColumn);
  AddColumn(FList, TAtlasCallStackStrings.Text(TAtlasCallStackTextId.CallStackColumnLocation), cLocationColumn);
  FList.OnDblClick := ListDblClick;
  FList.OnKeyDown := ListKeyDown;
  FList.OnCustomDrawItem := ListCustomDrawItem;
  FList.OnCustomDrawSubItem := ListCustomDrawSubItem;
  FList.OnResize := ListResize;
end;

procedure TAtlasDebugCallStackFrame.ListResize(Sender: TObject);
var
  mFree: Integer;
begin
  // Routinen-Spalte füllt die Breite (schmal: keine waagrechte Leiste); breit bleibt die feste Breite.
  if not FList.HandleAllocated or (FList.Columns.Count < 2) then
  begin
    Exit;
  end;
  mFree := FList.ClientWidth - FList.Columns[1].Width;
  FList.Columns[0].Width := Max(MulDiv(cMinFrameColumn, CurrentPPI, cBasePpi), mFree);
end;

procedure TAtlasDebugCallStackFrame.SetDebug(AValue: TAtlasDebugLogic);
begin
  FDebug := AValue;
  Refill;
end;

procedure TAtlasDebugCallStackFrame.FillControls;
var
  mRow: TAtlasDebugStackRow;
  mCells: TArray<string>;
  mItem: TListItem;
begin
  // Ohne Dienste (noch nicht verbunden) füllt SetDebug.
  if FDebug = nil then
  begin
    Exit;
  end;
  FRows := FDebug.CallStackLogic.StackRows(FStack, FExpanded);
  FList.HandleNeeded;
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mRow in FRows do
    begin
      mCells := TAtlasCallStackTexts.RowCells(FDebug, FStack, mRow, FBar.Query, FBar.Comparing);
      mItem := FList.Items.Add;
      mItem.Caption := mCells[0];
      mItem.SubItems.Add(mCells[1]);
    end;
  finally
    FList.Items.EndUpdate;
  end;
  if FStatusText = '' then
  begin
    FBar.StatusLabel.Caption := TAtlasCallStackTexts.StatusText(FDebug, FStack, FRows, FBar.Query);
  end;
  FillPrevious;
end;

procedure TAtlasDebugCallStackFrame.FillPrevious;
var
  mEntry: TAtlasDebugStackEntry;
  mItem: TListItem;
begin
  FLast.List.Visible := FBar.Comparing;
  FSplitter.Visible := FBar.Comparing;
  if FSplitter.Visible then
  begin
    FSplitter.Left := FLast.List.Left - 1;
  end;
  if not FBar.Comparing then
  begin
    Exit;
  end;
  FLast.List.HandleNeeded;
  FLast.List.Items.BeginUpdate;
  try
    FLast.List.Items.Clear;
    if not FLast.Known then
    begin
      FLast.List.Items.Add.Caption := TAtlasCallStackStrings.Text(TAtlasCallStackTextId.CallStackNoPrevious);
      Exit;
    end;
    for mEntry in FLast.Stack.Entries do
    begin
      mItem := FLast.List.Items.Add;
      mItem.Caption := TAtlasCallStackTexts.FrameText(FDebug, mEntry, True);
    end;
  finally
    FLast.List.Items.EndUpdate;
  end;
end;

function TAtlasDebugCallStackFrame.RowIndex(AItem: TListItem): Integer;
begin
  Result := -1;
  if (AItem <> nil) and (AItem.Index <= High(FRows)) then
  begin
    Result := AItem.Index;
  end;
end;

procedure TAtlasDebugCallStackFrame.BarChange(Sender: TObject);
begin
  if HandleAllocated then
  begin
    Fill;
  end;
end;

procedure TAtlasDebugCallStackFrame.ListDblClick(Sender: TObject);
begin
  OpenRow(RowIndex(FList.Selected));
end;

procedure TAtlasDebugCallStackFrame.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    Key := 0;
    OpenRow(RowIndex(FList.Selected));
  end
  else if (ssCtrl in Shift) and (Key = Ord('C')) then
  begin
    Key := 0;
    CopyToClipboard(False);
  end
  else if (ssCtrl in Shift) and (Key = Ord('F')) then
  begin
    Key := 0;
    if FBar.SearchEdit.CanFocus and Showing then
    begin
      FBar.SearchEdit.SetFocus;
    end;
  end;
end;

procedure TAtlasDebugCallStackFrame.ListCustomDrawItem(Sender: TCustomListView; Item: TListItem;
  State: TCustomDrawState; var DefaultDraw: Boolean);
begin
  DefaultDraw := True;
  DrawRow(Sender.Canvas, Item);
end;

procedure TAtlasDebugCallStackFrame.ListCustomDrawSubItem(Sender: TCustomListView; Item: TListItem;
  SubItem: Integer; State: TCustomDrawState; var DefaultDraw: Boolean);
begin
  DefaultDraw := True;
  DrawRow(Sender.Canvas, Item);
end;

procedure TAtlasDebugCallStackFrame.PreviousCustomDrawItem(Sender: TCustomListView; Item: TListItem;
  State: TCustomDrawState; var DefaultDraw: Boolean);
var
  mChanged: Boolean;
begin
  DefaultDraw := True;
  mChanged := FLast.Known and (Item.Index <= High(FLast.Stack.Entries)) and
    (FLast.Stack.Entries[Item.Index].Changed or
    FDebug.CallStackLogic.EntryParamsChanged(FLast.Stack.Entries[Item.Index]));
  TAtlasUiTheme.RowColors(Sender.Canvas, FLast.List, Item.Selected, not FLast.Known);
  if mChanged and not Item.Selected then
  begin
    Sender.Canvas.Font.Color := cChangedColor;
  end;
end;

procedure TAtlasDebugCallStackFrame.DrawRow(ACanvas: TCanvas; AItem: TListItem);
var
  mIndex: Integer;
  mRow: TAtlasDebugStackRow;
  mEntry: TAtlasDebugStackEntry;
begin
  mIndex := RowIndex(AItem);
  if mIndex < 0 then
  begin
    Exit;
  end;
  mRow := FRows[mIndex];
  TAtlasUiTheme.RowColors(ACanvas, FList, AItem.Selected, mRow.Faded);
  if FDebug.CallStackLogic.StackHits(FStack, mRow, FBar.Query) > 0 then
  begin
    ACanvas.Font.Style := [fsBold];
    if not AItem.Selected then
    begin
      ACanvas.Font.Color := cHitColor;
    end;
    Exit;
  end;
  if mRow.Kind <> TAtlasDebugStackRowKind.Frame then
  begin
    Exit;
  end;
  mEntry := FStack.Entries[mRow.First];
  // Herkunft einer eingereihten Methode (#859): kursiv, die Überschrift fett.
  if mEntry.Caption <> '' then
  begin
    ACanvas.Font.Style := [fsBold, fsItalic];
  end
  else if mEntry.Origin then
  begin
    ACanvas.Font.Style := [fsItalic];
  end;
  if FBar.Comparing and (mEntry.Changed or FDebug.CallStackLogic.EntryParamsChanged(mEntry))
    and not AItem.Selected then
  begin
    ACanvas.Font.Color := cChangedColor;
  end;
end;

procedure TAtlasDebugCallStackFrame.SetStack(const AStack, APrevious: TAtlasDebugStackView; AHasPrevious: Boolean);
begin
  FStack := AStack;
  FLast.Stack := APrevious;
  FLast.Known := AHasPrevious;
  FExpanded := nil;
  FStatusText := '';
  Refill;
end;

procedure TAtlasDebugCallStackFrame.UpdateStack(const AStack, APrevious: TAtlasDebugStackView);
var
  mSelected: Integer;
begin
  FStack := AStack;
  FLast.Stack := APrevious;
  if not HandleAllocated then
  begin
    FillLater;
    Exit;
  end;
  mSelected := -1;
  if FList.Selected <> nil then
  begin
    mSelected := FList.Selected.Index;
  end;
  Fill;
  if (mSelected >= 0) and (mSelected < FList.Items.Count) then
  begin
    FList.Items[mSelected].Selected := True;
  end;
end;

procedure TAtlasDebugCallStackFrame.ShowStatus(const AText: string);
begin
  SetStack(Default(TAtlasDebugStackView), Default(TAtlasDebugStackView), False);
  FStatusText := AText;
  FBar.StatusLabel.Caption := AText;
end;

procedure TAtlasDebugCallStackFrame.OpenRow(AIndex: Integer);
begin
  if (AIndex < 0) or (AIndex > High(FRows)) then
  begin
    Exit;
  end;
  if FRows[AIndex].Kind = TAtlasDebugStackRowKind.LibraryGroup then
  begin
    FExpanded := FExpanded + [FRows[AIndex].First];
    Fill;
    if AIndex < FList.Items.Count then
    begin
      FList.Items[AIndex].Selected := True;
    end;
    if Assigned(FOnExpand) then
    begin
      FOnExpand();
    end;
    Exit;
  end;
  if Assigned(FOnOpenFrame) then
  begin
    FOnOpenFrame(FRows[AIndex].First);
  end;
end;

function TAtlasDebugCallStackFrame.CopyText(AMarkdown: Boolean): string;
begin
  Result := FDebug.CallStackLogic.StackCopyText(FStack, AMarkdown, FBar.OwnOnlyItem.Checked);
end;

procedure TAtlasDebugCallStackFrame.CopyToClipboard(AMarkdown: Boolean);
var
  mText: string;
begin
  mText := CopyText(AMarkdown);
  if mText = '' then
  begin
    Exit;
  end;
  Clipboard.AsText := mText;
  if Assigned(FOnCopied) then
  begin
    FOnCopied(Length(mText.Split([sLineBreak])));
  end;
end;

end.
