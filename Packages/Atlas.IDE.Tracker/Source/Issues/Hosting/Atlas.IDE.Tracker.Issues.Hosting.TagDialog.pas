/// <summary>Dialog „Tag setzen“: Filter, Liste mit Farbe und Besitzer, reine VCL (#3803).</summary>
/// <remarks>
///   Tag setzen: ATL-812
///   [Tags filtern                    ]
///   ■ Altlast                    meins
///   ■ Needs review          Team Atlas
///   Gesetzte Tags stehen nicht in der Liste.
///                   [Setzen] [Abbrechen]
/// Tippen grenzt sofort ein, Pfeil runter geht in die Liste, Enter setzt, Esc bricht ab. Bis die Tags da sind und
/// wenn keines passt, steht der Grund statt der Liste. Geladen und gesetzt wird in der Steuerung.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.TagDialog;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.StdCtrls,
  Atlas.Vcl.Forms.Dialog,
  Atlas.Vcl.Controls.FilterBar,
  Atlas.Vcl.Controls.ListBox,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.IDE.Tracker.Issues.Contract.Tags,
  Atlas.IDE.Tracker.Issues.Contract.TagDialog;

type
  /// <summary>Dialog „Tag setzen“.</summary>
  TAtlasTagDialog = class(TAtlasDialog)
  private
    FFilter: TAtlasFilterBar;
    FList: TAtlasListBox;
    FEmpty: TAtlasWrapLabel;
    FOk: TButton;
    /// <summary>Zeile unter der Liste.</summary>
    FNote: TLabel;
    /// <summary>Am Issue gesetzte Tags.</summary>
    FPresent: TArray<TAtlasIssueTag>;
    /// <summary>Auswahl des Trackers und was davon in der Liste steht.</summary>
    FAll: TArray<TAtlasIssueTag>;
    FShown: TArray<TAtlasIssueTag>;
    /// <summary>Warum es noch keine Auswahl gibt; '' sobald sie da ist.</summary>
    FReason: string;
    /// <summary>Filterfeld und Liste anlegen.</summary>
    procedure BuildList;
    /// <summary>Liste nach dem Filter füllen; das gewählte Tag bleibt gewählt, solange es passt.</summary>
    procedure Refill;
    /// <summary>Liste oder Grund zeigen, „Setzen“ freigeben.</summary>
    procedure ShowState;
    /// <summary>Filter geändert.</summary>
    procedure FilterChange(Sender: TObject);
    /// <summary>Auswahl geändert.</summary>
    procedure ListClick(Sender: TObject);
    /// <summary>Doppelklick setzt.</summary>
    procedure ListDblClick(Sender: TObject);
    /// <summary>Zeile AIndex: Farbe, Name, Besitzer.</summary>
    procedure ListDrawItem(AControl: TWinControl; AIndex: Integer; ARect: TRect; AState: TOwnerDrawState);
  public
    /// <summary>Dialog zum Issue AKey mit den gesetzten Tags APresent; er wartet auf ShowTags.</summary>
    constructor CreateDialog(AOwner: TComponent; const AKey: string; const APresent: TArray<TAtlasIssueTag>);
    /// <summary>Auswahl ATags zeigen.</summary>
    procedure ShowTags(const ATags: TArray<TAtlasIssueTag>);
    /// <summary>Grund AText statt der Liste zeigen.</summary>
    procedure ShowError(const AText: string);
    /// <summary>Gewähltes Tag; False ohne.</summary>
    function Chosen(out ATag: TAtlasIssueTag): Boolean;
    /// <summary>Was rechts in der Zeile steht: „meins“, der Besitzer bzw. die Beschreibung des Labels.</summary>
    class function OwnerText(const ATag: TAtlasIssueTag): string; static;
    /// <summary>Text statt der Liste; '' wenn sie zu sehen ist.</summary>
    function EmptyText: string;
    /// <summary>Filterfeld.</summary>
    property FilterBar: TAtlasFilterBar read FFilter;
    /// <summary>Liste der Tags.</summary>
    property List: TAtlasListBox read FList;
    /// <summary>Zeile unter der Liste.</summary>
    property Note: TLabel read FNote;
    /// <summary>Knopf „Setzen“.</summary>
    property OkButton: TButton read FOk;
  end;

  /// <summary>Der Dialog als IAtlasTagDialog: nach Forget wirkungslos.</summary>
  TAtlasTagDialogView = class(TInterfacedObject, IAtlasTagDialog)
  private
    FDialog: TAtlasTagDialog;
  public
    /// <summary>Ansicht des Dialogs ADialog.</summary>
    constructor Create(ADialog: TAtlasTagDialog);
    /// <inheritdoc/>
    procedure ShowTags(const ATags: TArray<TAtlasIssueTag>);
    /// <inheritdoc/>
    procedure ShowError(const AText: string);
    /// <summary>Den Dialog vergessen, bevor er freigegeben wird: Die Tags können danach noch kommen.</summary>
    procedure Forget;
  end;

  /// <summary>IAtlasTagDialogs der IDE (die Shell setzt ihn in die Views).</summary>
  TAtlasTagDialogs = class(TInterfacedObject, IAtlasTagDialogs)
  public
    /// <inheritdoc/>
    function Choose(const AAsk: TAtlasTagAsk; out ATag: TAtlasIssueTag): Boolean;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  System.UITypes,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.Graphics,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Tracker.Issues.Hosting.TagChips,
  Atlas.IDE.Tracker.Issues.Hosting.TagTexts;

const
  // Maße in logischen Pixeln (96 dpi).
  /// <summary>Innenbreite des Dialogs.</summary>
  cDialogWidth = 360;
  /// <summary>Höhe der Liste, einer Zeile und des Hinweises darunter.</summary>
  cListHeight = 170;
  cRowHeight = 20;
  cNoteHeight = 18;
  /// <summary>Farbfeld einer Zeile und Abstände.</summary>
  cSwatchSize = 12;
  cPadding = 6;

{ TAtlasTagDialog }

constructor TAtlasTagDialog.CreateDialog(AOwner: TComponent; const AKey: string;
  const APresent: TArray<TAtlasIssueTag>);
var
  mButtons: TAtlasButtonRow;
begin
  inherited CreateDialog(AOwner, TAtlasTagStrings.Fmt(TAtlasTagTextId.DialogTitle, [AKey]), cDialogWidth);
  FPresent := APresent;
  FReason := TAtlasTagStrings.Text(TAtlasTagTextId.DialogLoading);
  BuildList;
  FNote := AddLabel(AddRow(cNoteHeight), TAtlasTagStrings.Text(TAtlasTagTextId.DialogNote));
  TAtlasUiTheme.UseFontColor(FNote, clGrayText);
  mButtons := AddButtonRow;
  FOk := mButtons.AddButton(TAtlasTagStrings.Text(TAtlasTagTextId.DialogOk), TAtlasButtonKind.Default);
  FOk.ModalResult := mrOk;
  mButtons.AddButton(TAtlasTagStrings.Text(TAtlasTagTextId.DialogCancel), TAtlasButtonKind.Cancel);
  FitHeight;
  // Größer ziehen: Die Liste nimmt die Höhe auf.
  AllowResize(FList.Parent);
  ActiveControl := FFilter.Edit;
  ShowState;
end;

procedure TAtlasTagDialog.BuildList;
var
  mArea: TPanel;
begin
  FFilter := TAtlasFilterBar.Create(Self);
  FFilter.Top := NextTop;
  FFilter.FitToEdit;
  FFilter.Align := alTop;
  FFilter.Parent := Self;
  FFilter.Edit.TextHint := TAtlasTagStrings.Text(TAtlasTagTextId.DialogFilter);
  FFilter.Delay := 0;
  // Enter und Esc gehören den Knöpfen.
  FFilter.PassEnter := True;
  FFilter.EscMode := TAtlasFilterEsc.PassThrough;

  mArea := AddRow(cListHeight);
  FList := TAtlasListBox.Create(Self);
  FList.Parent := mArea;
  FList.Align := alClient;
  FList.Style := lbOwnerDrawFixed;
  FList.ItemHeight := ScaleValue(cRowHeight);
  FList.OnClick := ListClick;
  FList.OnDblClick := ListDblClick;
  FList.OnDrawItem := ListDrawItem;
  FEmpty := TAtlasWrapLabel.Create(Self);
  FEmpty.Parent := mArea;
  FEmpty.Align := alClient;
  FEmpty.ShowAccelChar := False;
  TAtlasUiTheme.UseFontColor(FEmpty, clGrayText);
  FFilter.ListTarget := FList;
  FFilter.OnFilter := FilterChange;
end;

class function TAtlasTagDialog.OwnerText(const ATag: TAtlasIssueTag): string;
begin
  Result := ATag.Note;
  if ATag.Mine then
  begin
    Result := TAtlasTagStrings.Text(TAtlasTagTextId.DialogMine);
  end;
end;

function TAtlasTagDialog.EmptyText: string;
begin
  Result := '';
  if FShown <> nil then
  begin
    Exit;
  end;
  Result := FReason;
  if (Result = '') and (FFilter.FilterText <> '') then
  begin
    Result := TAtlasTagStrings.Fmt(TAtlasTagTextId.DialogNone, [FFilter.FilterText]);
  end
  else if Result = '' then
  begin
    Result := TAtlasTagStrings.Text(TAtlasTagTextId.DialogEmpty);
  end;
end;

procedure TAtlasTagDialog.ShowState;
var
  mTag: TAtlasIssueTag;
begin
  FEmpty.Caption := EmptyText;
  FEmpty.Visible := FEmpty.Caption <> '';
  FList.Visible := not FEmpty.Visible;
  FOk.Enabled := Chosen(mTag);
end;

procedure TAtlasTagDialog.Refill;
var
  mBefore, mTag: TAtlasIssueTag;
  mIndex: Integer;
begin
  mIndex := -1;
  if Chosen(mBefore) then
  begin
    mIndex := 0;
  end;
  FShown := TAtlasIssueTag.Choices(FAll, FPresent, FFilter.FilterText);
  if mIndex = 0 then
  begin
    mIndex := TAtlasIssueTag.IndexOf(FShown, mBefore.Id);
  end;
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mTag in FShown do
    begin
      FList.Items.Add(mTag.Name);
    end;
  finally
    FList.Items.EndUpdate;
  end;
  if FShown <> nil then
  begin
    FList.ItemIndex := Max(mIndex, 0);
  end;
  ShowState;
end;

procedure TAtlasTagDialog.ShowTags(const ATags: TArray<TAtlasIssueTag>);
begin
  FReason := '';
  FAll := ATags;
  FNote.Caption := TAtlasTagStrings.Text(TAtlasTagTextId.DialogNote);
  if Length(ATags) >= TAtlasIssueTag.cMaxChoices then
  begin
    FNote.Caption := TAtlasTagStrings.Fmt(TAtlasTagTextId.DialogCut, [TAtlasIssueTag.cMaxChoices]);
  end;
  Refill;
end;

procedure TAtlasTagDialog.ShowError(const AText: string);
begin
  FReason := AText;
  FAll := nil;
  Refill;
end;

function TAtlasTagDialog.Chosen(out ATag: TAtlasIssueTag): Boolean;
begin
  ATag := Default(TAtlasIssueTag);
  Result := (FList.ItemIndex >= 0) and (FList.ItemIndex <= High(FShown));
  if Result then
  begin
    ATag := FShown[FList.ItemIndex];
  end;
end;

procedure TAtlasTagDialog.FilterChange(Sender: TObject);
begin
  Refill;
end;

procedure TAtlasTagDialog.ListClick(Sender: TObject);
begin
  ShowState;
end;

procedure TAtlasTagDialog.ListDblClick(Sender: TObject);
var
  mTag: TAtlasIssueTag;
begin
  if Chosen(mTag) then
  begin
    ModalResult := mrOk;
  end;
end;

procedure TAtlasTagDialog.ListDrawItem(AControl: TWinControl; AIndex: Integer; ARect: TRect;
  AState: TOwnerDrawState);
var
  mCanvas: TCanvas;
  mRect, mSwatch: TRect;
  mWindow: TAtlasTagChipColors;
  mOwner: string;
  mPadding, mSize: Integer;
begin
  mCanvas := FList.Canvas;
  TAtlasUiTheme.RowColors(mCanvas, FList, odSelected in AState, False);
  mCanvas.FillRect(ARect);
  if (AIndex < 0) or (AIndex > High(FShown)) then
  begin
    Exit;
  end;
  mWindow.Back := ColorToRGB(mCanvas.Brush.Color);
  mWindow.Text := ColorToRGB(mCanvas.Font.Color);
  mPadding := ScaleValue(cPadding);
  mSize := ScaleValue(cSwatchSize);
  mOwner := OwnerText(FShown[AIndex]);
  mRect := ARect;
  Dec(mRect.Right, mPadding);
  // Höchstens die Hälfte für Besitzer bzw. Beschreibung: Der Name geht vor.
  mRect.Left := Max(mRect.Right - mCanvas.TextWidth(mOwner), ARect.CenterPoint.X);
  TAtlasTagChip.DrawName(mCanvas, mRect, mOwner, mWindow.Text);
  mRect.Right := mRect.Left - mPadding;
  mRect.Left := ARect.Left + 2 * mPadding + mSize;
  TAtlasTagChip.DrawName(mCanvas, mRect, FShown[AIndex].Name, mWindow.Text);
  mSwatch := TRect.Create(TPoint.Create(ARect.Left + mPadding, ARect.Top + (ARect.Height - mSize) div 2), mSize,
    mSize);
  TAtlasTagChip.Fill(mCanvas, mSwatch, TAtlasTagChipColors.ForTag(FShown[AIndex], mWindow));
end;

{ TAtlasTagDialogView }

constructor TAtlasTagDialogView.Create(ADialog: TAtlasTagDialog);
begin
  inherited Create;
  FDialog := ADialog;
end;

procedure TAtlasTagDialogView.Forget;
begin
  FDialog := nil;
end;

procedure TAtlasTagDialogView.ShowTags(const ATags: TArray<TAtlasIssueTag>);
begin
  if FDialog <> nil then
  begin
    FDialog.ShowTags(ATags);
  end;
end;

procedure TAtlasTagDialogView.ShowError(const AText: string);
begin
  if FDialog <> nil then
  begin
    FDialog.ShowError(AText);
  end;
end;

{ TAtlasTagDialogs }

function TAtlasTagDialogs.Choose(const AAsk: TAtlasTagAsk; out ATag: TAtlasIssueTag): Boolean;
var
  mDialog: TAtlasTagDialog;
  mView: TAtlasTagDialogView;
  mHold: IAtlasTagDialog;
begin
  mDialog := TAtlasTagDialog.CreateDialog(nil, AAsk.Key, AAsk.Present);
  try
    mView := TAtlasTagDialogView.Create(mDialog);
    mHold := mView;
    try
      if Assigned(AAsk.Load) then
      begin
        AAsk.Load(mHold);
      end;
      Result := (mDialog.ShowModal = mrOk) and mDialog.Chosen(ATag);
    finally
      mView.Forget;
    end;
  finally
    mDialog.Free;
  end;
end;

end.
