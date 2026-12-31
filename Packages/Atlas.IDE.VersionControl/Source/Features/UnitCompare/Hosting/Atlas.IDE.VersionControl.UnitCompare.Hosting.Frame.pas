/// <summary>Inhalt des Fensters „Atlas-Vergleich“ (#2055), reine VCL: Stand und Filter, Überschrift, Baum der Klassen
/// und Methoden, daneben die Zeilen des gewählten Eintrags, Status- und Tastenzeile.</summary>
/// <remarks>
/// Was verglichen wird, entscheidet der Ablauf (Hosting.Session) über die Rückrufe und zeigt den neuen Stand mit
/// ShowView. Lässt sich eine Unit nicht zerlegen, steht statt des Baums der Zeilenvergleich der ganzen Unit. F5, F7 und
/// F8 stehen als Kürzel in den Kontextmenüs, weil die IDE sonst ihre eigenen vorzieht. Die DFM ist leer, weil
/// TCustomFrame.Create für abgeleitete Frames eine Ressource verlangt. Der Baum hält seine Knoten im Fenster: gefüllt
/// wird erst mit Fenster (CreateWnd).</remarks>
unit Atlas.IDE.VersionControl.UnitCompare.Hosting.Frame;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Forms,
  Vcl.Menus,
  Atlas.Vcl.Controls.DiffList,
  Atlas.Vcl.Controls.EmptyNote,
  Atlas.Vcl.Controls.StatusLine,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.IDE.VersionControl.UnitCompare.Contract,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Arrange,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Cells,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Tree;

type
  /// <summary>Was das Fenster auslöst und wissen muss; setzt der Ablauf.</summary>
  TAtlasUnitCompareHandlers = record
    /// <summary>Anderer Stand gewählt; Index in TAtlasUnitCompareCells.Bases.</summary>
    Base: TProc<Integer>;
    /// <summary>Filter geändert.</summary>
    Filter: TProc<TAtlasCompareFilter>;
    /// <summary>„Aktualisieren“.</summary>
    Refresh: TProc;
    /// <summary>Unit (Index) an einer Zeile (ab 0) im Editor öffnen.</summary>
    Open: TProc<Integer, Integer>;
    /// <summary>Zeile (ab 0) im neuen Stand zu einer Zeile des Baums; -1 ohne.</summary>
    Place: TFunc<TAtlasCompareRow, Integer>;
    /// <summary>Zeilenvergleich zu einer Zeile des Baums.</summary>
    Lines: TFunc<TAtlasCompareRow, TArray<TAtlasCompareLine>>;
  end;

  /// <summary>Frame des Fensters „Atlas-Vergleich“.</summary>
  TAtlasUnitCompareFrame = class(TFrame)
  private type
    /// <summary>Steuerelemente des Frames.</summary>
    TParts = record
      Commands: TFlowPanel;
      Base: TComboBox;
      OnlyChanges: TCheckBox;
      HideMoved: TCheckBox;
      Open: TButton;
      Refresh: TButton;
      Title: TAtlasStatusLabel;
      Note: TAtlasWrapLabel;
      /// <summary>Baum und Zeilenvergleich.</summary>
      Body: TPanel;
      Tree: TTreeView;
      Rows: TAtlasUnitCompareTree;
      Side: TPanel;
      Caption: TAtlasStatusLabel;
      Lines: TAtlasDiffList;
      Arrange: TAtlasUnitCompareArrange;
      Empty: TAtlasEmptyNote;
      Status: TAtlasStatusLabel;
      Keys: TAtlasWrapLabel;
      TreeMenu: TPopupMenu;
      TreeOpen: TMenuItem;
      LinesMenu: TPopupMenu;
      LinesOpen: TMenuItem;
    end;

    /// <summary>Ereignisse der Steuerelemente; gehört dem Frame.</summary>
    TEvents = class(TComponent)
    private
      FFrame: TAtlasUnitCompareFrame;
    public
      /// <summary>Erzeugt die Ereignisse des Frames AFrame; der Frame ist Besitzer.</summary>
      constructor Create(AFrame: TAtlasUnitCompareFrame); reintroduce;
      /// <summary>Anderer Stand gewählt.</summary>
      procedure BaseChange(Sender: TObject);
      /// <summary>„Nur Änderungen“ oder „Verschobene ausblenden“ umgeschaltet.</summary>
      procedure FilterClick(Sender: TObject);
      /// <summary>„Zur Stelle“.</summary>
      procedure OpenClick(Sender: TObject);
      /// <summary>„Aktualisieren“ und F5.</summary>
      procedure RefreshClick(Sender: TObject);
      /// <summary>„Vorige“ und „Nächste Änderung“; Tag des Eintrags ist die Richtung.</summary>
      procedure StepClick(Sender: TObject);
      /// <summary>„Kopieren“ im Zeilenvergleich.</summary>
      procedure CopyClick(Sender: TObject);
    end;
  private
    FParts: TParts;
    FView: TAtlasUnitCompareView;
    FHandlers: TAtlasUnitCompareHandlers;
  protected
    /// <summary>Füllt den Baum, der seine Knoten im Fenster hält.</summary>
    procedure CreateWnd; override;
    /// <summary>Baum und Zeilenvergleich nach der Breite anordnen.</summary>
    procedure Resize; override;
    /// <summary>Gezogene Größen mitskalieren.</summary>
    procedure ChangeScale(AM, AD: Integer; AIsDpiChange: Boolean); override;
  public
    /// <summary>Baut die Steuerelemente; ohne Bind bleibt das Fenster leer.</summary>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Rückrufe des Ablaufs einsetzen.</summary>
    procedure Bind(const AHandlers: TAtlasUnitCompareHandlers);
    /// <summary>Rückrufe lösen (beim Anhalten des Moduls); danach bewirkt kein Klick mehr etwas.</summary>
    procedure Unbind;
    /// <summary>AView zeigen; Auswahl und aufgeklappte Klassen bleiben, solange der Vergleich derselbe ist.</summary>
    procedure ShowView(const AView: TAtlasUnitCompareView);
    /// <summary>Zeilenvergleich und Hinweis zur Auswahl neu holen: Der Text ihrer Unit ist gelesen.</summary>
    procedure ShowSelection;
    /// <summary>Fokus in den Baum bzw. den Zeilenvergleich, wenn möglich.</summary>
    procedure FocusContent;
    /// <summary>Auswahl „Stand“.</summary>
    property BaseBox: TComboBox read FParts.Base;
    /// <summary>„Nur Änderungen“.</summary>
    property OnlyChangesBox: TCheckBox read FParts.OnlyChanges;
    /// <summary>„Verschobene ausblenden“.</summary>
    property HideMovedBox: TCheckBox read FParts.HideMoved;
    /// <summary>Knopf „Zur Stelle“.</summary>
    property OpenButton: TButton read FParts.Open;
    /// <summary>Knopf „Aktualisieren“.</summary>
    property RefreshButton: TButton read FParts.Refresh;
    /// <summary>Überschrift mit Unit und Ständen.</summary>
    property TitleLabel: TAtlasStatusLabel read FParts.Title;
    /// <summary>Hinweis, warum nur nach Zeilen verglichen ist.</summary>
    property NoteLabel: TAtlasWrapLabel read FParts.Note;
    /// <summary>Baum.</summary>
    property Tree: TTreeView read FParts.Tree;
    /// <summary>Überschrift über dem Zeilenvergleich.</summary>
    property LinesCaption: TAtlasStatusLabel read FParts.Caption;
    /// <summary>Zeilenvergleich.</summary>
    property Lines: TAtlasDiffList read FParts.Lines;
    /// <summary>Text statt des Vergleichs.</summary>
    property EmptyNote: TAtlasEmptyNote read FParts.Empty;
    /// <summary>Statuszeile.</summary>
    property StatusLabel: TAtlasStatusLabel read FParts.Status;
    /// <summary>Kontextmenü des Baums.</summary>
    property TreeMenu: TPopupMenu read FParts.TreeMenu;
    /// <summary>Kontextmenü des Zeilenvergleichs.</summary>
    property LinesMenu: TPopupMenu read FParts.LinesMenu;
  end;

implementation

uses
  Winapi.Windows,
  Vcl.Graphics,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Theme.Service,
  Atlas.Vcl.Controls.BarCustomizer,
  Atlas.Vcl.Controls.Helpers,
  Atlas.Vcl.Controls.Menus,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Texts;

{$R *.dfm}

const
  /// <summary>Breiten bei 96 dpi: längster Text beider Sprachen plus Rand; die Auswahl „Stand“ kürzt.</summary>
  cBaseWidth = 170;
  cOnlyChangesWidth = 115;
  cHideMovedWidth = 160;
  cOpenWidth = 90;
  cRefreshWidth = 105;
  /// <summary>Lage der Zeilen: alTop und alBottom ordnen nach Top.</summary>
  cTitleTop = 100;
  cNoteTop = 200;
  cStatusTop = 2000;
  cKeysTop = 3000;
  /// <summary>Richtung von F7 und F8.</summary>
  cPrevious = -1;
  cNext = 1;

type
  TCompareFrame = TAtlasUnitCompareFrame;

/// <summary>Kurzform für den Text AId.</summary>
function T(AId: TAtlasUnitCompareTextId): string;
begin
  Result := TAtlasUnitCompareTexts.Text(AId);
end;

{ Zustand }

/// <summary>Gibt es etwas zu sehen, statt eines Leertextes?</summary>
function HasContent(AFrame: TCompareFrame): Boolean;
begin
  Result := AFrame.FParts.Body.Visible;
end;

/// <summary>Gibt es ein Fenster für Baum und Auswahl, die ihre Einträge dort halten? Im Konstruktor noch
/// nicht.</summary>
function CanFill(AFrame: TCompareFrame): Boolean;
begin
  Result := AFrame.HandleAllocated or (GetParentForm(AFrame) <> nil);
end;

/// <summary>Zeile, deren Zeilenvergleich gilt: die gewählte im Baum, ohne Baum die ganze Unit.</summary>
function CurrentRow(AFrame: TCompareFrame; out ARow: TAtlasCompareRow): Boolean;
begin
  ARow := Default(TAtlasCompareRow);
  ARow.Entry := -1;
  Result := HasContent(AFrame) and (AFrame.FView.LinesOnly or AFrame.FParts.Rows.Current(ARow));
end;

/// <summary>Zeile (ab 0), an der der Editor zur Auswahl aufgehen kann; -1 ohne. AUnit: Index ihrer Unit.</summary>
function PlaceOfCurrent(AFrame: TCompareFrame; out AUnit: Integer): Integer;
var
  mRow: TAtlasCompareRow;
begin
  Result := -1;
  AUnit := 0;
  if AFrame.FView.InEditor and CurrentRow(AFrame, mRow) and Assigned(AFrame.FHandlers.Place) then
  begin
    AUnit := mRow.UnitIndex;
    Result := AFrame.FHandlers.Place(mRow);
  end;
end;

{ Anzeige }

/// <summary>Zeilen des Vertrags für die Liste.</summary>
function DiffLines(const ALines: TArray<TAtlasCompareLine>): TArray<TAtlasDiffLine>;
const
  cMarks: array[TAtlasCompareLineKind] of TAtlasDiffMark = (TAtlasDiffMark.Same, TAtlasDiffMark.Removed,
    TAtlasDiffMark.Added, TAtlasDiffMark.Gap);
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ALines));
  for mIndex := 0 to High(ALines) do
  begin
    Result[mIndex] := TAtlasDiffLine.Create(cMarks[ALines[mIndex].Kind], ALines[mIndex].OldNumber,
      ALines[mIndex].NewNumber, ALines[mIndex].Text);
  end;
end;

/// <summary>Zeilenvergleich, Hinweis und „Zur Stelle“ zur Auswahl.</summary>
procedure UpdateSelection(AFrame: TCompareFrame);
var
  mRow: TAtlasCompareRow;
  mLines: TArray<TAtlasDiffLine>;
  mUnit: Integer;
begin
  mLines := nil;
  AFrame.FParts.Caption.Caption := '';
  AFrame.FParts.Note.Caption := '';
  if CurrentRow(AFrame, mRow) then
  begin
    // Zuerst die Zeilen: Der Ablauf sagt danach in der Unit, ob er ihren Text noch liest.
    if Assigned(AFrame.FHandlers.Lines) then
    begin
      mLines := DiffLines(AFrame.FHandlers.Lines(mRow));
    end;
    AFrame.FParts.Caption.Caption := TAtlasUnitCompareCells.LinesTitle(AFrame.FView, mRow);
    AFrame.FParts.Note.Caption := TAtlasUnitCompareCells.Note(AFrame.FView.Reading.Units[mRow.UnitIndex]);
  end;
  AFrame.FParts.Lines.ShowLines(mLines);
  AFrame.FParts.Note.Visible := AFrame.FParts.Note.Caption <> '';
  AFrame.FParts.Open.Enabled := PlaceOfCurrent(AFrame, mUnit) >= 0;
  AFrame.FParts.TreeOpen.Enabled := AFrame.FParts.Open.Enabled;
  AFrame.FParts.LinesOpen.Enabled := AFrame.FView.InEditor;
end;

/// <summary>Auswahl „Stand“; ihre Einträge nur, wenn sie sich geändert haben.</summary>
procedure UpdateBase(AFrame: TCompareFrame);
var
  mBases: string;
begin
  mBases := string.Join(sLineBreak, TAtlasUnitCompareCells.Bases(AFrame.FView));
  if AFrame.FParts.Base.Items.Text.Trim <> mBases then
  begin
    AFrame.FParts.Base.Items.Text := mBases;
  end;
  AFrame.FParts.Base.ItemIndex := TAtlasUnitCompareCells.BaseIndex(AFrame.FView);
end;

/// <summary>Filter nach FView; der Zeilenvergleich allein kennt keine.</summary>
procedure UpdateFilter(AFrame: TCompareFrame);
begin
  AFrame.FParts.OnlyChanges.Checked := AFrame.FView.Filter.OnlyChanges;
  AFrame.FParts.HideMoved.Checked := AFrame.FView.Filter.HideMoved;
  AFrame.FParts.OnlyChanges.Enabled := not AFrame.FView.LinesOnly;
  AFrame.FParts.HideMoved.Enabled := not AFrame.FView.LinesOnly;
end;

/// <summary>Alles nach FView.</summary>
procedure ShowAll(AFrame: TCompareFrame);
var
  mText: string;
begin
  mText := TAtlasUnitCompareCells.EmptyText(AFrame.FView);
  AFrame.FParts.Empty.Caption := mText;
  AFrame.FParts.Empty.ShowIf(mText <> '');
  AFrame.FParts.Title.Caption := TAtlasUnitCompareCells.Title(AFrame.FView);
  AFrame.FParts.Status.Caption := TAtlasUnitCompareCells.Status(AFrame.FView);
  UpdateFilter(AFrame);
  AFrame.FParts.Arrange.Fit(AFrame.FView.LinesOnly);
  if CanFill(AFrame) then
  begin
    UpdateBase(AFrame);
    if (mText = '') and not AFrame.FView.LinesOnly then
    begin
      AFrame.FParts.Rows.Fill(AFrame.FView);
    end;
  end;
  UpdateSelection(AFrame);
end;

/// <summary>Auswahl im Editor zeigen.</summary>
procedure OpenCurrent(AFrame: TCompareFrame);
var
  mUnit, mLine: Integer;
begin
  mLine := PlaceOfCurrent(AFrame, mUnit);
  if (mLine >= 0) and Assigned(AFrame.FHandlers.Open) then
  begin
    AFrame.FHandlers.Open(mUnit, mLine);
  end;
end;

/// <summary>Zeile ALine (ab 1) des Zeilenvergleichs im Editor zeigen.</summary>
procedure OpenLine(AFrame: TCompareFrame; ALine: Integer);
var
  mRow: TAtlasCompareRow;
begin
  if AFrame.FView.InEditor and CurrentRow(AFrame, mRow) and Assigned(AFrame.FHandlers.Open) then
  begin
    AFrame.FHandlers.Open(mRow.UnitIndex, ALine - 1);
  end;
end;

{ Aufbau }

/// <summary>AControl mit Rand und AWidth96 logischen Pixeln Breite in die Befehlszeile.</summary>
procedure AddToBar(AFrame: TCompareFrame; AControl: TWinControl; AWidth96: Integer);
begin
  AControl.AlignWithMargins := True;
  AControl.Width := AControl.ScaleValue(AWidth96);
  AControl.Parent := AFrame.FParts.Commands;
end;

/// <summary>Knopf AText in der Befehlszeile.</summary>
function NewButton(AFrame: TCompareFrame; const AText: string; AWidth96: Integer;
  const AClick: TNotifyEvent): TButton;
begin
  Result := TButton.Create(AFrame);
  Result.Caption := AText;
  Result.OnClick := AClick;
  AddToBar(AFrame, Result, AWidth96);
end;

/// <summary>Kontrollkästchen AText in der Befehlszeile.</summary>
function NewCheckBox(AFrame: TCompareFrame; const AText: string; AWidth96: Integer;
  const AClick: TNotifyEvent): TCheckBox;
begin
  Result := TCheckBox.Create(AFrame);
  Result.Caption := AText;
  Result.OnClick := AClick;
  AddToBar(AFrame, Result, AWidth96);
end;

/// <summary>Stand, Filter und Befehle; die Zeile bricht bei schmalem Fenster um.</summary>
procedure BuildBar(AFrame: TCompareFrame; AEvents: TCompareFrame.TEvents);
var
  mRow: TFlowPanel;
begin
  mRow := TFlowPanel.Create(AFrame);
  AFrame.FParts.Commands := mRow;
  mRow.Align := alTop;
  mRow.Parent := AFrame;
  mRow.BevelOuter := bvNone;
  mRow.ShowCaption := False;
  mRow.AutoWrap := True;
  mRow.AutoSize := True;
  AFrame.FParts.Base := TComboBox.Create(AFrame);
  AFrame.FParts.Base.Style := csDropDownList;
  AFrame.FParts.Base.Hint := T(TAtlasUnitCompareTextId.Base);
  AFrame.FParts.Base.ShowHint := True;
  AFrame.FParts.Base.OnChange := AEvents.BaseChange;
  AddToBar(AFrame, AFrame.FParts.Base, cBaseWidth);
  AFrame.FParts.OnlyChanges := NewCheckBox(AFrame, T(TAtlasUnitCompareTextId.OnlyChanges), cOnlyChangesWidth,
    AEvents.FilterClick);
  AFrame.FParts.HideMoved := NewCheckBox(AFrame, T(TAtlasUnitCompareTextId.HideMoved), cHideMovedWidth,
    AEvents.FilterClick);
  AFrame.FParts.Open := NewButton(AFrame, T(TAtlasUnitCompareTextId.GoToCode), cOpenWidth, AEvents.OpenClick);
  AFrame.FParts.Refresh := NewButton(AFrame, T(TAtlasUnitCompareTextId.Refresh), cRefreshWidth,
    AEvents.RefreshClick);
end;

/// <summary>Einzeilige Beschriftung oben in AParent; gekürzt zeigt sie der Tooltipp ganz.</summary>
function NewTitle(AFrame: TCompareFrame; AParent: TWinControl; ATop: Integer): TAtlasStatusLabel;
begin
  Result := TAtlasStatusLabel.Create(AFrame);
  Result.ShowFull := True;
  Result.Top := ATop;
  Result.Align := alTop;
  Result.Parent := AParent;
end;

/// <summary>Überschrift und Hinweis oben, Status- und Tastenzeile unten.</summary>
procedure BuildTexts(AFrame: TCompareFrame);
begin
  AFrame.FParts.Title := NewTitle(AFrame, AFrame, cTitleTop);
  AFrame.FParts.Note := TAtlasWrapLabel.Create(AFrame);
  AFrame.FParts.Note.AutoSize := True;
  AFrame.FParts.Note.AlignWithMargins := True;
  AFrame.FParts.Note.ShowAccelChar := False;
  AFrame.FParts.Note.Visible := False;
  AFrame.FParts.Note.Top := cNoteTop;
  AFrame.FParts.Note.Align := alTop;
  AFrame.FParts.Note.Parent := AFrame;
  TAtlasUiTheme.UseFontColor(AFrame.FParts.Note, TAtlasUiTheme.TextColor(TAtlasSignalKind.Warn));
  AFrame.FParts.Keys := TAtlasWrapLabel.Create(AFrame);
  AFrame.FParts.Keys.AutoSize := True;
  AFrame.FParts.Keys.AlignWithMargins := True;
  AFrame.FParts.Keys.Caption := T(TAtlasUnitCompareTextId.Keys);
  AFrame.FParts.Keys.Top := cKeysTop;
  AFrame.FParts.Keys.Align := alBottom;
  AFrame.FParts.Keys.Parent := AFrame;
  TAtlasUiTheme.UseFontColor(AFrame.FParts.Keys, clGrayText);
  AFrame.FParts.Status := TAtlasStatusLabel.Create(AFrame);
  AFrame.FParts.Status.ShowFull := True;
  AFrame.FParts.Status.Top := cStatusTop;
  AFrame.FParts.Status.Align := alBottom;
  AFrame.FParts.Status.Parent := AFrame;
end;

/// <summary>Kontextmenü mit dem Eintrag AOpen für „Zur Stelle“; seine Kürzel gelten im Steuerelement vor denen der IDE.
/// </summary>
function NewMenu(AFrame: TCompareFrame; AEvents: TCompareFrame.TEvents; out AOpen: TMenuItem): TPopupMenu;
var
  mItem: TMenuItem;
begin
  Result := TPopupMenu.Create(AFrame);
  AOpen := TAtlasMenus.Add(Result, T(TAtlasUnitCompareTextId.GoToCode), AEvents.OpenClick);
  AOpen.Default := True;
  TAtlasMenus.Add(Result, '-', nil);
  mItem := TAtlasMenus.Add(Result, T(TAtlasUnitCompareTextId.PrevChange), cPrevious, AEvents.StepClick);
  mItem.ShortCut := ShortCut(VK_F7, []);
  mItem := TAtlasMenus.Add(Result, T(TAtlasUnitCompareTextId.NextChange), cNext, AEvents.StepClick);
  mItem.ShortCut := ShortCut(VK_F8, []);
  mItem := TAtlasMenus.Add(Result, T(TAtlasUnitCompareTextId.Refresh), AEvents.RefreshClick);
  mItem.ShortCut := ShortCut(VK_F5, []);
end;

/// <summary>Fläche ohne Rand in AParent.</summary>
function NewPanel(AFrame: TCompareFrame; AParent: TWinControl): TPanel;
begin
  Result := TPanel.Create(AFrame);
  Result.BevelOuter := bvNone;
  Result.ShowCaption := False;
  Result.Parent := AParent;
end;

/// <summary>Baum und Zeilenvergleich mit dem Text, der sie vertritt.</summary>
procedure BuildBody(AFrame: TCompareFrame; AEvents: TCompareFrame.TEvents);
var
  mTreeEvents: TAtlasUnitCompareTreeEvents;
  mCopy: TMenuItem;
begin
  AFrame.FParts.Body := NewPanel(AFrame, AFrame);
  AFrame.FParts.Body.Align := alClient;
  AFrame.FParts.TreeMenu := NewMenu(AFrame, AEvents, AFrame.FParts.TreeOpen);
  AFrame.FParts.Tree := TTreeView.Create(AFrame);
  AFrame.FParts.Tree.PopupMenu := AFrame.FParts.TreeMenu;
  AFrame.FParts.Tree.Parent := AFrame.FParts.Body;
  mTreeEvents.Changed :=
    procedure
    begin
      UpdateSelection(AFrame);
    end;
  mTreeEvents.Opened :=
    procedure
    begin
      OpenCurrent(AFrame);
    end;
  AFrame.FParts.Rows := TAtlasUnitCompareTree.Create(AFrame.FParts.Tree, mTreeEvents);
  AFrame.FParts.Side := NewPanel(AFrame, AFrame.FParts.Body);
  AFrame.FParts.Caption := NewTitle(AFrame, AFrame.FParts.Side, 0);
  AFrame.FParts.LinesMenu := NewMenu(AFrame, AEvents, AFrame.FParts.LinesOpen);
  mCopy := TAtlasMenus.Add(AFrame.FParts.LinesMenu, T(TAtlasUnitCompareTextId.Copy), AEvents.CopyClick);
  mCopy.ShortCut := ShortCut(Ord('C'), [ssCtrl]);
  AFrame.FParts.Lines := TAtlasDiffList.Create(AFrame);
  AFrame.FParts.Lines.Align := alClient;
  AFrame.FParts.Lines.PopupMenu := AFrame.FParts.LinesMenu;
  AFrame.FParts.Lines.Parent := AFrame.FParts.Side;
  AFrame.FParts.Lines.OnOpen :=
    procedure(ALine: Integer)
    begin
      OpenLine(AFrame, ALine);
    end;
  AFrame.FParts.Arrange := TAtlasUnitCompareArrange.Create(AFrame.FParts.Body, AFrame.FParts.Tree,
    AFrame.FParts.Side);
  AFrame.FParts.Empty := TAtlasEmptyNote.Create(AFrame);
  AFrame.FParts.Empty.Parent := AFrame;
  AFrame.FParts.Empty.List := AFrame.FParts.Body;
end;

/// <summary>Leiste anpassen (#3546): jedes Element oben und die beiden unteren Zeilen lassen sich ausblenden.</summary>
procedure CustomizeBar(AFrame: TCompareFrame);
var
  mBars: TAtlasBarCustomizer;
begin
  mBars := TAtlasBarCustomizer.Create(AFrame, 'vcs.structuredDiff');
  mBars.Add('base', T(TAtlasUnitCompareTextId.Base), [AFrame.FParts.Base]);
  mBars.AddControl('onlyChanges', AFrame.FParts.OnlyChanges);
  mBars.AddControl('hideMoved', AFrame.FParts.HideMoved);
  mBars.AddControl('open', AFrame.FParts.Open);
  mBars.AddControl('refresh', AFrame.FParts.Refresh);
  mBars.EndGroup;
  mBars.Add('status', TAtlasBarCustomizer.Text(TAtlasBarTextId.StatusLine), [AFrame.FParts.Status]);
  mBars.Add('keys', TAtlasBarCustomizer.Text(TAtlasBarTextId.KeyLine), [AFrame.FParts.Keys]);
  mBars.AddBars([AFrame.FParts.Commands]);
  mBars.AttachMenu(AFrame.FParts.Status);
  mBars.AddToMenu(AFrame.FParts.TreeMenu, -1);
  mBars.Load;
end;

{ TAtlasUnitCompareFrame.TEvents }

constructor TAtlasUnitCompareFrame.TEvents.Create(AFrame: TAtlasUnitCompareFrame);
begin
  inherited Create(AFrame);
  FFrame := AFrame;
end;

procedure TAtlasUnitCompareFrame.TEvents.BaseChange(Sender: TObject);
begin
  if (FFrame.FParts.Base.ItemIndex <> TAtlasUnitCompareCells.BaseIndex(FFrame.FView)) and
    Assigned(FFrame.FHandlers.Base) then
  begin
    FFrame.FHandlers.Base(FFrame.FParts.Base.ItemIndex);
  end;
end;

procedure TAtlasUnitCompareFrame.TEvents.FilterClick(Sender: TObject);
var
  mFilter: TAtlasCompareFilter;
begin
  // Auch das Setzen von Checked beim Anzeigen kommt hier an.
  mFilter := FFrame.FView.Filter;
  if Sender = FFrame.FParts.OnlyChanges then
  begin
    mFilter.OnlyChanges := FFrame.FParts.OnlyChanges.Checked;
  end
  else
  begin
    mFilter.HideMoved := FFrame.FParts.HideMoved.Checked;
  end;
  if ((mFilter.OnlyChanges <> FFrame.FView.Filter.OnlyChanges) or
    (mFilter.HideMoved <> FFrame.FView.Filter.HideMoved)) and Assigned(FFrame.FHandlers.Filter) then
  begin
    FFrame.FHandlers.Filter(mFilter);
  end;
end;

procedure TAtlasUnitCompareFrame.TEvents.OpenClick(Sender: TObject);
begin
  if FFrame.FParts.Lines.Focused and (FFrame.FParts.Lines.NewLine > 0) then
  begin
    OpenLine(FFrame, FFrame.FParts.Lines.NewLine);
  end
  else
  begin
    OpenCurrent(FFrame);
  end;
end;

procedure TAtlasUnitCompareFrame.TEvents.RefreshClick(Sender: TObject);
begin
  TAtlasControls.Call(FFrame.FHandlers.Refresh);
end;

procedure TAtlasUnitCompareFrame.TEvents.StepClick(Sender: TObject);
begin
  if FFrame.FView.LinesOnly then
  begin
    FFrame.FParts.Lines.Step((Sender as TMenuItem).Tag);
  end
  else if HasContent(FFrame) then
  begin
    FFrame.FParts.Rows.Step((Sender as TMenuItem).Tag);
  end;
end;

procedure TAtlasUnitCompareFrame.TEvents.CopyClick(Sender: TObject);
begin
  FFrame.FParts.Lines.CopySelectedLines;
end;

{ TAtlasUnitCompareFrame }

constructor TAtlasUnitCompareFrame.Create(AOwner: TComponent);
var
  mEvents: TEvents;
begin
  inherited Create(AOwner);
  Name := '';
  mEvents := TEvents.Create(Self);
  BuildBar(Self, mEvents);
  BuildTexts(Self);
  BuildBody(Self, mEvents);
  CustomizeBar(Self);
  ShowAll(Self);
end;

procedure TAtlasUnitCompareFrame.CreateWnd;
begin
  inherited CreateWnd;
  if FParts.Empty <> nil then
  begin
    ShowAll(Self);
  end;
end;

procedure TAtlasUnitCompareFrame.Resize;
begin
  inherited Resize;
  // Resize kommt schon beim Laden der DFM, vor den Steuerelementen.
  if FParts.Arrange <> nil then
  begin
    FParts.Arrange.Fit(FView.LinesOnly);
  end;
end;

procedure TAtlasUnitCompareFrame.ChangeScale(AM, AD: Integer; AIsDpiChange: Boolean);
begin
  if FParts.Arrange <> nil then
  begin
    FParts.Arrange.Scale(AM, AD);
  end;
  inherited ChangeScale(AM, AD, AIsDpiChange);
end;

procedure TAtlasUnitCompareFrame.Bind(const AHandlers: TAtlasUnitCompareHandlers);
begin
  FHandlers := AHandlers;
end;

procedure TAtlasUnitCompareFrame.Unbind;
begin
  FHandlers := Default(TAtlasUnitCompareHandlers);
end;

procedure TAtlasUnitCompareFrame.ShowView(const AView: TAtlasUnitCompareView);
begin
  FView := AView;
  ShowAll(Self);
end;

procedure TAtlasUnitCompareFrame.ShowSelection;
begin
  UpdateSelection(Self);
end;

procedure TAtlasUnitCompareFrame.FocusContent;
var
  mControl: TWinControl;
begin
  mControl := FParts.Tree;
  if not HasContent(Self) then
  begin
    mControl := FParts.Base;
  end
  else if FView.LinesOnly then
  begin
    mControl := FParts.Lines;
  end;
  if TAtlasControls.CanFocusNow(mControl) then
  begin
    mControl.SetFocus;
  end;
end;

end.
