/// <summary>Dialog „Offene Zeitbuchungen“, ohne Open Tools API.</summary>
/// <remarks>
/// Noch nicht gebuchte Zeit je Issue („ATL-123 · 1 h 25 min · 27.10.2026 – 28.10.2026“), zuletzt bearbeitete zuerst.
/// „Buchen …“ bzw. „Verwerfen …“ gelten für die gewählte Zeile; der Aufrufer zeigt danach den Buchungsdialog bzw. fragt
/// vor dem Verwerfen. Die Liste wird erst mit Fenster gefüllt (TListBox).
/// Kann der Tracker gebuchte Zeit lesen, steht die Liste im Reiter „Offen“, daneben „Diese Woche“
/// (TAtlasTimeWeekPanel) mit dem, was schon gebucht ist. Die Woche lädt erst, wenn ihr Reiter erscheint; ohne offene
/// Zeit steht er gleich vorn. Gebucht und verworfen wird nur auf „Offen“.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.TimeList;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Tracker.Issues.Contract.Time,
  Atlas.IDE.Tracker.Issues.Contract.TimeWeek,
  Atlas.IDE.Tracker.Issues.Hosting.TimeWeek;

type
  TAtlasTrackerTimeListDialog = class(TAtlasDialog)
  public const
    cDialogWidth = 460;
    cListHeight = 200;
    /// <summary>Breite mit der Tabelle der Woche.</summary>
    cWeekDialogWidth = 680;
    /// <summary>Höhe der Reiter.</summary>
    cPagesHeight = 300;
  private
    FItems: TArray<TAtlasTimeOpen>;
    FList: TListBox;
    FEmpty: TLabel;
    FBook: TButton;
    FDiscard: TButton;
    FClose: TButton;
    FAction: TAtlasTimeListAction;
    FChosen: Integer;
    /// <summary>Lädt die Woche; nil = keine Reiter.</summary>
    FWeek: TAtlasTimeWeekOpen;
    FPages: TPageControl;
    FOpenSheet: TTabSheet;
    FWeekSheet: TTabSheet;
    FWeekPanel: TAtlasTimeWeekPanel;
    /// <summary>Reiter „Offen“ und „Diese Woche“, noch ohne sie zu zeigen.</summary>
    procedure BuildPages;
    /// <summary>Hinweis und Liste in AHost.</summary>
    procedure BuildList(AHost: TWinControl);
    /// <summary>Schalter unter AAbove.</summary>
    procedure BuildButtons(AAbove: TControl);
    /// <summary>Reiter zeigen, „Diese Woche“ zuerst, wenn nichts offen ist.</summary>
    procedure ShowPages;
    /// <summary>Anderer Reiter: beim ersten Mal die Woche laden, Schalter nachführen.</summary>
    procedure PagesChange(Sender: TObject);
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
    /// <summary>Dialog mit den offenen Buchungen AItems; AWeek (darf nil sein) lädt den Reiter „Diese Woche“, ohne
    /// gibt es keine Reiter.</summary>
    constructor CreateDialog(AOwner: TComponent; const AItems: TArray<TAtlasTimeOpen>;
      const AWeek: TAtlasTimeWeekOpen);
    /// <summary>Gewählte Zeile; -1 ohne und auf dem Reiter „Diese Woche“.</summary>
    function Selected: Integer;
    /// <summary>Zeile der Liste: Kennung, Dauer und Tage.</summary>
    class function RowText(const AItem: TAtlasTimeOpen): string; static;
    /// <summary>Modal zeigen; Book bzw. Discard mit der gewählten Zeile in AIndex.</summary>
    class function Execute(const AItems: TArray<TAtlasTimeOpen>; const AWeek: TAtlasTimeWeekOpen;
      out AIndex: Integer): TAtlasTimeListAction; static;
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
    /// <summary>Reiter „Offen“ und „Diese Woche“; nil ohne Woche.</summary>
    property Pages: TPageControl read FPages;
    /// <summary>Inhalt des Reiters „Diese Woche“; nil ohne Woche.</summary>
    property WeekPanel: TAtlasTimeWeekPanel read FWeekPanel;
  end;

implementation

uses
  Atlas.Vcl.Controls.ListBox,
  Atlas.Vcl.Controls.Helpers,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.Text.Durations,
  Atlas.Vcl.Theme.Scaling;

const
  cGap = 8;
  // Platz links und rechts neben dem Text eines Knopfs.
  cButtonPadding = 32;

{ TAtlasTrackerTimeListDialog }

constructor TAtlasTrackerTimeListDialog.CreateDialog(AOwner: TComponent; const AItems: TArray<TAtlasTimeOpen>;
  const AWeek: TAtlasTimeWeekOpen);
var
  mWidth: Integer;
  mMain: TControl;
begin
  mWidth := cDialogWidth;
  if Assigned(AWeek) then
  begin
    mWidth := cWeekDialogWidth;
  end;
  inherited CreateDialog(AOwner, '', mWidth);
  FItems := Copy(AItems);
  FAction := TAtlasTimeListAction.Close;
  FChosen := -1;
  FWeek := AWeek;
  Caption := TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeOpenCaption);
  if Assigned(FWeek) then
  begin
    BuildPages;
    mMain := FPages;
  end
  else
  begin
    BuildList(Self);
    mMain := FList;
  end;
  BuildButtons(mMain);
  // Größer ziehen: Die Liste bzw. die Reiter nehmen die Höhe auf.
  AllowResize(mMain);
  UpdateButtons;
end;

procedure TAtlasTrackerTimeListDialog.BuildPages;
begin
  FPages := TPageControl.Create(Self);
  FPages.Parent := Self;
  FPages.Align := alTop;
  FPages.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FPages, cGap, cGap, cGap, 0);
  FPages.Height := ScaleValue(cPagesHeight);
  FPages.OnChange := PagesChange;
  // Reiter ohne sichtbares Fenster lehnt die VCL ab: Sie erscheinen in DoShow.
  FOpenSheet := TAtlasControls.NewHiddenSheet(Self, FPages, TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeOpenTab));
  FWeekSheet := TAtlasControls.NewHiddenSheet(Self, FPages, TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeWeekTab));
  BuildList(FOpenSheet);
  FWeekPanel := TAtlasTimeWeekPanel.Create(Self);
  FWeekPanel.Parent := FWeekSheet;
  FWeekPanel.Align := alClient;
end;

procedure TAtlasTrackerTimeListDialog.BuildList(AHost: TWinControl);
begin
  FEmpty := TLabel.Create(Self);
  FEmpty.Parent := AHost;
  FEmpty.Align := alTop;
  FEmpty.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FEmpty, cGap, cGap, cGap, 0);
  FEmpty.Caption := TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeOpenEmpty);
  FEmpty.Visible := Length(FItems) = 0;

  FList := TAtlasListBox.Create(Self);
  FList.Parent := AHost;
  FList.Align := alTop;
  FList.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FList, cGap, cGap, cGap, 0);
  FList.Top := FEmpty.Top + FEmpty.Height + 1;
  FList.Height := ScaleValue(cListHeight);
  FList.OnClick := ListClick;
  FList.OnDblClick := BookClick;
  if AHost <> Self then
  begin
    // Im Reiter füllt die Liste den Rest; wachsen lässt der Dialog die Reiter.
    TAtlasControlScaling.SetMarginsAll(FList, cGap);
    FList.Align := alClient;
  end;
end;

procedure TAtlasTrackerTimeListDialog.BuildButtons(AAbove: TControl);
var
  mButtons: TFlowPanel;
begin
  mButtons := TFlowPanel.Create(Self);
  mButtons.Parent := Self;
  mButtons.Align := alTop;
  mButtons.AutoSize := True;
  mButtons.BevelOuter := bvNone;
  mButtons.AlignWithMargins := True;
  TAtlasControlScaling.SetMarginsAll(mButtons, cGap);
  mButtons.Top := AAbove.Top + AAbove.Height + 1;
  FBook := NewTextButton(mButtons, TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeOpenBook), cButtonPadding, cGap);
  FBook.OnClick := BookClick;
  FBook.Default := True;
  FDiscard := NewTextButton(mButtons, TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeOpenDiscard), cButtonPadding, cGap);
  FDiscard.OnClick := DiscardClick;
  FClose := NewTextButton(mButtons, TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeOpenClose), cButtonPadding, cGap);
  FClose.ModalResult := mrCancel;
  FClose.Cancel := True;
  ClientHeight := mButtons.Top + mButtons.Height + ScaleValue(cGap);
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
  ShowPages;
  UpdateButtons;
  inherited;
end;

procedure TAtlasTrackerTimeListDialog.ShowPages;
begin
  if FPages = nil then
  begin
    Exit;
  end;
  FOpenSheet.TabVisible := True;
  FWeekSheet.TabVisible := True;
  FPages.ActivePage := FOpenSheet;
  if Length(FItems) = 0 then
  begin
    FPages.ActivePage := FWeekSheet;
  end;
  // ActivePage aus dem Code löst OnChange nicht aus.
  PagesChange(FPages);
end;

procedure TAtlasTrackerTimeListDialog.PagesChange(Sender: TObject);
begin
  if FPages.ActivePage = FWeekSheet then
  begin
    FWeekPanel.Open(FWeek);
  end;
  UpdateButtons;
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
  if (FPages <> nil) and (FPages.ActivePage = FWeekSheet) then
  begin
    Exit;
  end;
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
    TTextDurations.DurationText(TTextDurations.Minutes(AItem.Seconds, 1)), mDays]);
end;

class function TAtlasTrackerTimeListDialog.Execute(const AItems: TArray<TAtlasTimeOpen>;
  const AWeek: TAtlasTimeWeekOpen; out AIndex: Integer): TAtlasTimeListAction;
var
  mDialog: TAtlasTrackerTimeListDialog;
begin
  mDialog := TAtlasTrackerTimeListDialog.CreateDialog(nil, AItems, AWeek);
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
