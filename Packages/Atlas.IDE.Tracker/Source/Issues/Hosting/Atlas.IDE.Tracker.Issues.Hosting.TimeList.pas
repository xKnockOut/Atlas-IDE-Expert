/// <summary>Dialog „Offene Zeitbuchungen“, ohne Open Tools API.</summary>
/// <remarks>
/// Dialog „Offene Zeitbuchungen“ (#1267), ohne Open Tools API: noch nicht
/// gebuchte Zeit je Issue („ATL-123 · 1 h 25 min · 27.10.2026 – 28.10.2026“),
/// zuletzt bearbeitete zuerst. „Buchen …“ bzw. „Verwerfen …“ gelten für die
/// gewählte Zeile; der Aufrufer zeigt danach den Buchungsdialog bzw. fragt
/// vor dem Verwerfen. Die Liste wird erst mit Fenster gefüllt (TListBox).</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.TimeList;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Tracker.Issues.Contract.Time;

type
{$SCOPEDENUMS ON}
{$SCOPEDENUMS OFF}

  TAtlasTrackerTimeListDialog = class(TAtlasDialog)
  public const
    cDialogWidth = 460;
    cListHeight = 200;
  private
    FItems: TArray<TAtlasTimeOpen>;
    FList: TListBox;
    FEmpty: TLabel;
    FBook: TButton;
    FDiscard: TButton;
    FClose: TButton;
    FAction: TAtlasTimeListAction;
    FChosen: Integer;
    /// <summary>Gewählte Zeit buchen.</summary>
    procedure BookClick(Sender: TObject);
    /// <summary>Gewählte Zeit verwerfen.</summary>
    procedure DiscardClick(Sender: TObject);
    /// <summary>Klick in die Liste: Schalter nachführen.</summary>
    procedure ListClick(Sender: TObject);
    /// <summary>Schalter nur mit Auswahl freigeben.</summary>
    procedure UpdateButtons;
  protected
    procedure DoShow; override;
  public
    /// <summary>Dialog mit den offenen Buchungen AItems.</summary>
    constructor CreateDialog(AOwner: TComponent; const AItems: TArray<TAtlasTimeOpen>);
    /// <summary>Gewählte Zeile; -1 ohne.</summary>
    function Selected: Integer;
    /// <summary>Zeile der Liste: Kennung, Dauer und Tage.</summary>
    class function RowText(const AItem: TAtlasTimeOpen): string; static;
    /// <summary>Modal zeigen; Book bzw. Discard mit der gewählten Zeile in AIndex.</summary>
    class function Execute(const AItems: TArray<TAtlasTimeOpen>; out AIndex: Integer): TAtlasTimeListAction; static;
    /// <summary>Gewählte Aktion.</summary>
    property Action: TAtlasTimeListAction read FAction;
    /// <summary>Zeile, für die Buchen bzw. Verwerfen gewählt wurde; -1 ohne.</summary>
    property Chosen: Integer read FChosen;
    /// <summary>Liste.</summary>
    property List: TListBox read FList;
    /// <summary>Hinweis ohne Einträge.</summary>
    property EmptyLabel: TLabel read FEmpty;
    /// <summary>Schalter Buchen.</summary>
    property BookButton: TButton read FBook;
    /// <summary>Schalter Verwerfen.</summary>
    property DiscardButton: TButton read FDiscard;
    /// <summary>Schalter Schließen.</summary>
    property CloseButton: TButton read FClose;
  end;

implementation

uses
  Atlas.Vcl.Controls.ListBox,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.Vcl.Theme.Scaling;

const
  cGap = 8;
  // Platz links und rechts neben dem Text eines Knopfs.
  cButtonPadding = 32;

{ TAtlasTrackerTimeListDialog }

constructor TAtlasTrackerTimeListDialog.CreateDialog(AOwner: TComponent; const AItems: TArray<TAtlasTimeOpen>);
var
  mButtons: TFlowPanel;
begin
  inherited CreateDialog(AOwner, '', cDialogWidth);
  FItems := Copy(AItems);
  FAction := TAtlasTimeListAction.Close;
  FChosen := -1;
  Caption := TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeOpenCaption);

  FEmpty := TLabel.Create(Self);
  FEmpty.Parent := Self;
  FEmpty.Align := alTop;
  FEmpty.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FEmpty, cGap, cGap, cGap, 0);
  FEmpty.Caption := TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeOpenEmpty);
  FEmpty.Visible := Length(FItems) = 0;

  FList := TAtlasListBox.Create(Self);
  FList.Parent := Self;
  FList.Align := alTop;
  FList.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FList, cGap, cGap, cGap, 0);
  FList.Top := FEmpty.Top + FEmpty.Height + 1;
  FList.Height := ScaleValue(cListHeight);
  FList.OnClick := ListClick;
  FList.OnDblClick := BookClick;

  mButtons := TFlowPanel.Create(Self);
  mButtons.Parent := Self;
  mButtons.Align := alTop;
  mButtons.AutoSize := True;
  mButtons.BevelOuter := bvNone;
  mButtons.AlignWithMargins := True;
  TAtlasControlScaling.SetMarginsAll(mButtons, cGap);
  mButtons.Top := FList.Top + FList.Height + 1;
  FBook := NewTextButton(mButtons, TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeOpenBook), cButtonPadding, cGap);
  FBook.OnClick := BookClick;
  FBook.Default := True;
  FDiscard := NewTextButton(mButtons, TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeOpenDiscard), cButtonPadding, cGap);
  FDiscard.OnClick := DiscardClick;
  FClose := NewTextButton(mButtons, TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeOpenClose), cButtonPadding, cGap);
  FClose.ModalResult := mrCancel;
  FClose.Cancel := True;
  ClientHeight := mButtons.Top + mButtons.Height + ScaleValue(cGap);
  // Größer ziehen: Die Liste nimmt die Höhe auf.
  AllowResize(FList);
  UpdateButtons;
end;

procedure TAtlasTrackerTimeListDialog.DoShow;
var
  mItem: TAtlasTimeOpen;
begin
  // TListBox.Items braucht das Fenster: erst beim Zeigen füllen.
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mItem in FItems do
    begin
      FList.Items.Add(RowText(mItem));
    end;
  finally
    FList.Items.EndUpdate;
  end;
  if FList.Items.Count > 0 then
  begin
    FList.ItemIndex := 0;
  end;
  UpdateButtons;
  inherited;
end;

procedure TAtlasTrackerTimeListDialog.BookClick(Sender: TObject);
begin
  if Selected < 0 then
  begin
    Exit;
  end;
  FAction := TAtlasTimeListAction.Book;
  FChosen := Selected;
  ModalResult := mrOk;
end;

procedure TAtlasTrackerTimeListDialog.DiscardClick(Sender: TObject);
begin
  if Selected < 0 then
  begin
    Exit;
  end;
  FAction := TAtlasTimeListAction.Discard;
  FChosen := Selected;
  ModalResult := mrOk;
end;

procedure TAtlasTrackerTimeListDialog.ListClick(Sender: TObject);
begin
  UpdateButtons;
end;

procedure TAtlasTrackerTimeListDialog.UpdateButtons;
begin
  FBook.Enabled := Selected >= 0;
  FDiscard.Enabled := Selected >= 0;
end;

function TAtlasTrackerTimeListDialog.Selected: Integer;
begin
  Result := -1;
  if FList.HandleAllocated and (FList.ItemIndex >= 0) and (FList.ItemIndex <= High(FItems)) then
  begin
    Result := FList.ItemIndex;
  end;
end;

class function TAtlasTrackerTimeListDialog.RowText(const AItem: TAtlasTimeOpen): string;
var
  mDays: string;
begin
  mDays := DateToStr(AItem.FirstDay, FormatSettings);
  if AItem.LastDay <> AItem.FirstDay then
  begin
    mDays := mDays + ' – ' + DateToStr(AItem.LastDay, FormatSettings);
  end;
  Result := TAtlasTimeStrings.Fmt(TAtlasTimeTextId.TimeOpenRow, [AItem.Issue.Key,
    TAtlasTimeRounding.DurationText(TAtlasTimeRounding.Minutes(AItem.Seconds, 1)), mDays]);
end;

class function TAtlasTrackerTimeListDialog.Execute(const AItems: TArray<TAtlasTimeOpen>;
  out AIndex: Integer): TAtlasTimeListAction;
var
  mDialog: TAtlasTrackerTimeListDialog;
begin
  mDialog := TAtlasTrackerTimeListDialog.CreateDialog(nil, AItems);
  try
    mDialog.ShowModal;
    Result := mDialog.Action;
    AIndex := mDialog.Chosen;
    if AIndex < 0 then
    begin
      Result := TAtlasTimeListAction.Close;
    end;
  finally
    mDialog.Free;
  end;
end;

end.
