/// <summary>Inhalt des Fensters „Atlas-KI-Protokoll“, reine VCL: Kopfzeile, Knöpfe, Auswahl des Assistenten und
/// Liste.</summary>
/// <remarks>
/// Inhalt des Fensters „Atlas-KI-Protokoll“ (#2049), reine VCL: oben die Kopfzeile („seit 10:38 · 3 Änderungen ·
/// 1 Build · 1 abgelehnt“) und die Knöpfe „Unterschied“, „Zurücknehmen“, „Alle dieser Sitzung“, „Leeren“, darunter die
/// virtuelle Liste mit Zeit, Art, Assistent, Datei · Stelle und Ergebnis, neueste unten. Hinter den Knöpfen wählt
/// eine Auswahl „Alle Assistenten“ oder einen davon (#2616). Knöpfe und Auswahl stehen in einer Fließzeile, die bei
/// schmalem Fenster in weitere Zeilen umbricht, statt sich zu überdecken; die Spalte Assistent trägt die Farbe
/// seiner Sitzung (TAtlasAssistantColors.ColorOf), unbekannte Herkunft grau. Unten steht, warum sich der gewählte
/// Eintrag nicht zurücknehmen lässt („Stelle wurde seither geändert“). Doppelklick oder Enter springt zur Stelle.
/// Ob Zurücknehmen geht, fragt der Frame bei jeder Auswahl über OnSelect; die IDE-Schicht antwortet mit
/// SetRevertState. Die DFM ist leer, weil TCustomFrame.Create für abgeleitete Frames eine Ressource verlangt;
/// aufgebaut wird im Code.</remarks>
unit Atlas.IDE.Assistants.Access.Hosting.LogFrame;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Forms,
  Atlas.Text.AssistantOrigin.Contract,
  Atlas.IDE.Assistants.Access.Contract.Log,
  Atlas.IDE.Assistants.Access.Hosting.LogModel,
  Atlas.Text.TestSeam;

type
  TAtlasLogEntryProc = reference to procedure(const AEntry: TAtlasAssistantsLogEntry);

{$SCOPEDENUMS ON}
  /// <summary>Knöpfe über der Liste, in ihrer Reihenfolge.</summary>
  TAtlasLogButton = (Diff, Revert, Session, Clear);
{$SCOPEDENUMS OFF}

  /// <summary>Auswahl „Alle Assistenten“ oder einer davon über dem KI-Protokoll (#2616): hält alle Einträge und
  /// liefert die gezeigten (TAtlasLogAssistantChoice). Fill braucht ein Fenster; Filtern geht auch ohne.</summary>
  TAtlasLogAssistantBox = class(TComboBox)
  private
    FChoice: TAtlasLogAssistantChoice;
    FOnFilter: TProc;
    /// <summary>Alle Einträge vor dem Filter.</summary>
    function GetAll: TArray<TAtlasAssistantsLogEntry>;
    /// <summary>Filter geändert: an OnFilter melden.</summary>
    procedure Filtered;
  protected
    procedure Change; override;
  public
    /// <summary>Alle Einträge; der gewählte Assistent bleibt, solange er Einträge hat.</summary>
    procedure SetEntries(const AEntries: TArray<TAtlasAssistantsLogEntry>);
    /// <summary>Nur Einträge von AOrigin zeigen; mit AOn = False wieder alle. Meldet OnFilter.</summary>
    procedure ShowAssistant(const AOrigin: TAtlasAssistantOrigin; AOn: Boolean);
    /// <summary>Gezeigte Einträge (nach dem Filter).</summary>
    function Shown: TArray<TAtlasAssistantsLogEntry>;
    /// <summary>Auswahl füllen; braucht ein Fenster.</summary>
    procedure Fill;
    /// <summary>Alle Einträge vor dem Filter.</summary>
    property All: TArray<TAtlasAssistantsLogEntry> read GetAll;
    /// <summary>Filter geändert.</summary>
    property OnFilter: TProc read FOnFilter write FOnFilter;
  end;

  TAtlasAssistantsLogFrame = class(TFrame)
  private type
    TEvents = record
      Open: TAtlasLogEntryProc;
      Diff: TAtlasLogEntryProc;
      Revert: TAtlasLogEntryProc;
      Select: TAtlasLogEntryProc;
      Session: TProc;
      Clear: TProc;
    end;
  private
    FHeader: TLabel;
    FButtons: array[TAtlasLogButton] of TButton;
    FList: TListView;
    FEmpty: TLabel;
    FNote: TLabel;
    /// <summary>Gezeigte Einträge (nach dem Filter der Auswahl).</summary>
    FEntries: TArray<TAtlasAssistantsLogEntry>;
    FAssistantBox: TAtlasLogAssistantBox;
    FCounts: TAtlasAssistantsLogCounts;
    FSince: TDateTime;
    FEvents: TEvents;
    /// <summary>Kopfzeile, Knopfzeile und Hinweis anlegen.</summary>
    procedure CreateBar;
    /// <summary>Virtuelle Liste mit ihren Spalten anlegen.</summary>
    procedure CreateList;
    /// <summary>Knopf mit ACaption in AParent anlegen, Breite nach dem Text.</summary>
    function AddButton(AParent: TWinControl; const ACaption: string; AButton: TAtlasLogButton): TButton;
    /// <summary>Knopf AButton.</summary>
    function GetButton(AButton: TAtlasLogButton): TButton;
    /// <summary>Zellen der Zeile Item aus dem Eintrag füllen.</summary>
    procedure ListData(Sender: TObject; Item: TListItem);
    /// <summary>Zelle der Liste in den Farben des Stils zeichnen.</summary>
    procedure ListCustomDrawSubItem(Sender: TCustomListView; Item: TListItem; SubItem: Integer;
      State: TCustomDrawState; var DefaultDraw: Boolean);
    /// <summary>Doppelklick: Eintrag öffnen.</summary>
    procedure ListDblClick(Sender: TObject);
    /// <summary>Eingabetaste: Eintrag öffnen.</summary>
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Auswahl in der Liste geändert.</summary>
    procedure ListSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
    /// <summary>Knopf über der Liste gedrückt: passende Aktion auslösen.</summary>
    procedure ButtonClick(Sender: TObject);
    /// <summary>AProc mit dem gewählten Eintrag aufrufen; ohne Auswahl nichts.</summary>
    procedure Run(const AProc: TAtlasLogEntryProc);
    /// <summary>Knöpfe und Hinweis nach dem gewählten Eintrag nachführen.</summary>
    procedure SelectionChanged;
  protected
    procedure CreateWnd; override;
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Einträge (älteste zuerst), Zahlen und Beginn zeigen; der gewählte Eintrag bleibt gewählt, solange es
    /// ihn gibt, ohne Auswahl rollt die Liste ans Ende.</summary>
    procedure SetEntries(const AEntries: TArray<TAtlasAssistantsLogEntry>; const ACounts: TAtlasAssistantsLogCounts;
      ASince: TDateTime);
    /// <summary>Liste neu füllen (braucht ein Fenster; CreateWnd ruft erneut).</summary>
    procedure Refill;
    /// <summary>„Zurücknehmen“ freigeben bzw. mit Grund sperren.</summary>
    procedure SetRevertState(ABlock: TAtlasLogRevertBlock);
    /// <summary>Gewählter Eintrag; False ohne Auswahl.</summary>
    function TrySelected(out AEntry: TAtlasAssistantsLogEntry): Boolean;
    /// <summary>Liste der Einträge (für Tests).</summary>
    [TestSeam]
    property List: TListView read FList;
    /// <summary>Kopfzeile (für Tests).</summary>
    [TestSeam]
    property Header: TLabel read FHeader;
    /// <summary>Hinweis unter den Knöpfen.</summary>
    property Note: TLabel read FNote;
    /// <summary>Knopf AButton.</summary>
    property Buttons[AButton: TAtlasLogButton]: TButton read GetButton;
    /// <summary>Filter je Assistent (#2616; für Tests).</summary>
    [TestSeam]
    property AssistantBox: TAtlasLogAssistantBox read FAssistantBox;
    /// <summary>Eintrag öffnen (Doppelklick, Eingabetaste).</summary>
    property OnOpen: TAtlasLogEntryProc read FEvents.Open write FEvents.Open;
    /// <summary>Unterschied des Eintrags zeigen.</summary>
    property OnDiff: TAtlasLogEntryProc read FEvents.Diff write FEvents.Diff;
    /// <summary>Eintrag zurücknehmen.</summary>
    property OnRevert: TAtlasLogEntryProc read FEvents.Revert write FEvents.Revert;
    /// <summary>Eintrag gewählt.</summary>
    property OnSelect: TAtlasLogEntryProc read FEvents.Select write FEvents.Select;
    /// <summary>Unterschied der ganzen Sitzung zeigen.</summary>
    property OnSession: TProc read FEvents.Session write FEvents.Session;
    /// <summary>Protokoll leeren.</summary>
    property OnClear: TProc read FEvents.Clear write FEvents.Clear;
  end;

implementation

uses
  Winapi.Windows,
  Vcl.Graphics,
  Vcl.Themes,
  Atlas.Vcl.Forms.Dialog,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Controls.EmptyNote,
  Atlas.Vcl.Controls.StatusLine,
  Atlas.IDE.Assistants.Access.Hosting.Texts,
  Atlas.Vcl.Theme.Service,
  Atlas.Vcl.Controls.BarCustomizer;

{$R *.dfm}

const
  // Maße in logischen Pixeln (96 dpi).
  cBarHeight = 30;
  cButtonHeight = 24;
  /// <summary>Knopfbreite: Textbreite plus Zugabe, mindestens cButtonMinWidth.</summary>
  cButtonPadding = 32;
  cButtonMinWidth = 75;
  cTimeWidth = 70;
  cKindWidth = 110;
  cAssistantWidth = 150;
  cAssistantBoxWidth = 200;
  /// <summary>Spalte des Assistenten (0 = Zeit).</summary>
  cAssistantColumn = 2;
  cPlaceWidth = 360;
  cResultWidth = 260;
  cButtonTexts: array[TAtlasLogButton] of TAtlasAssistantsViewTextId = (TAtlasAssistantsViewTextId.LogDiff,
    TAtlasAssistantsViewTextId.LogRevert, TAtlasAssistantsViewTextId.LogSession, TAtlasAssistantsViewTextId.LogClear);

{ TAtlasLogAssistantBox }

procedure TAtlasLogAssistantBox.SetEntries(const AEntries: TArray<TAtlasAssistantsLogEntry>);
begin
  FChoice.SetEntries(AEntries);
end;

function TAtlasLogAssistantBox.GetAll: TArray<TAtlasAssistantsLogEntry>;
begin
  Result := FChoice.All;
end;

procedure TAtlasLogAssistantBox.Filtered;
begin
  if Assigned(FOnFilter) then
  begin
    FOnFilter();
  end;
end;

procedure TAtlasLogAssistantBox.ShowAssistant(const AOrigin: TAtlasAssistantOrigin; AOn: Boolean);
begin
  FChoice.ShowAssistant(AOrigin, AOn);
  Filtered;
end;

function TAtlasLogAssistantBox.Shown: TArray<TAtlasAssistantsLogEntry>;
begin
  Result := FChoice.Shown;
end;

procedure TAtlasLogAssistantBox.Fill;
var
  mCaption: string;
begin
  Items.BeginUpdate;
  try
    Items.Clear;
    for mCaption in FChoice.Captions do
    begin
      Items.Add(mCaption);
    end;
  finally
    Items.EndUpdate;
  end;
  ItemIndex := FChoice.ItemIndex;
  Enabled := FChoice.CanChoose;
end;

procedure TAtlasLogAssistantBox.Change;
begin
  inherited Change;
  FChoice.Pick(ItemIndex);
  Filtered;
end;

{ TAtlasAssistantsLogFrame }

const
  cLogButtonIds: array[TAtlasLogButton] of string = ('diff', 'revert', 'session', 'clear');

/// <summary>Leiste anpassen (#3546): Knöpfe, Auswahl des Assistenten (ausgeblendet wieder alle) und Hinweiszeile;
/// der Weg zurück auf der Liste. Freie Routine: Der Frame hat keinen Platz für weitere Mitglieder.</summary>
procedure CustomizeLogBar(AFrame: TAtlasAssistantsLogFrame; ABox: TAtlasLogAssistantBox;
  const AMenuControls: array of TControl);
var
  mBars: TAtlasBarCustomizer;
  mButton: TAtlasLogButton;
  mBox: TAtlasLogAssistantBox;
  mControl: TControl;
begin
  mBars := TAtlasBarCustomizer.Create(AFrame, 'assistants.log');
  for mButton := Low(TAtlasLogButton) to High(TAtlasLogButton) do
  begin
    mBars.AddControl(cLogButtonIds[mButton], AFrame.Buttons[mButton]);
  end;
  mBars.EndGroup;
  mBox := ABox;
  mBars.Add('assistant', TAtlasAssistantsViewStrings.Text(TAtlasAssistantsViewTextId.LogColumnAssistant), [mBox]);
  mBars.SetOnHide('assistant',
    procedure
    begin
      if mBox.ItemIndex > 0 then
      begin
        mBox.ItemIndex := 0;
        mBox.ShowAssistant(Default(TAtlasAssistantOrigin), False);
      end;
    end);
  mBars.EndGroup;
  mBars.Add('status', TAtlasBarCustomizer.Text(TAtlasBarTextId.StatusLine), [AFrame.Note]);
  mBars.AddBars([mBox.Parent]);
  for mControl in AMenuControls do
  begin
    mBars.AttachMenu(mControl);
  end;
  mBars.Load;
end;

constructor TAtlasAssistantsLogFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  // Der Name aus der DFM stört, wenn mehrere Frames denselben Besitzer haben.
  Name := '';
  CreateBar;
  FNote := TAtlasStatusLabel.Create(Self);
  FNote.Parent := Self;
  FNote.ShowHint := True;
  CreateList;
  FEmpty := TAtlasEmptyNote.Create(Self);
  FEmpty.Parent := Self;
  FEmpty.Caption := TAtlasAssistantsViewStrings.Text(TAtlasAssistantsViewTextId.LogEmpty);
  CustomizeLogBar(Self, FAssistantBox, [FList, FEmpty, FHeader]);
end;

procedure TAtlasAssistantsLogFrame.CreateWnd;
begin
  inherited CreateWnd;
  // Items.Count der virtuellen Liste braucht ein Fenster.
  Refill;
end;

procedure TAtlasAssistantsLogFrame.Resize;
var
  mWidth: Integer;
begin
  inherited Resize;
  if FAssistantBox = nil then
  begin
    // Resize kommt schon aus dem geerbten Konstruktor.
    Exit;
  end;
  // Schmaler als die Auswahl: Sie wird schmaler, statt rechts abgeschnitten zu werden.
  mWidth := ClientWidth - FAssistantBox.Margins.Left - FAssistantBox.Margins.Right;
  if mWidth > MulDiv(cAssistantBoxWidth, CurrentPPI, 96) then
  begin
    mWidth := MulDiv(cAssistantBoxWidth, CurrentPPI, 96);
  end;
  if (mWidth > 0) and (FAssistantBox.Width <> mWidth) then
  begin
    FAssistantBox.Width := mWidth;
  end;
end;

function TAtlasAssistantsLogFrame.AddButton(AParent: TWinControl; const ACaption: string;
  AButton: TAtlasLogButton): TButton;
begin
  Result := TButton.Create(Self);
  // Die Fließzeile ordnet nach der Reihenfolge des Anlegens.
  Result.AlignWithMargins := True;
  Result.Caption := ACaption;
  // Breite nach dem Text, Rand links und rechts.
  Result.Width := TAtlasDialog.TextWidth(Font, ACaption) + MulDiv(cButtonPadding, CurrentPPI, 96);
  if Result.Width < MulDiv(cButtonMinWidth, CurrentPPI, 96) then
  begin
    Result.Width := MulDiv(cButtonMinWidth, CurrentPPI, 96);
  end;
  Result.Height := MulDiv(cButtonHeight, CurrentPPI, 96);
  Result.Parent := AParent;
  Result.Tag := Ord(AButton);
  Result.OnClick := ButtonClick;
  FButtons[AButton] := Result;
end;

function TAtlasAssistantsLogFrame.GetButton(AButton: TAtlasLogButton): TButton;
begin
  Result := FButtons[AButton];
end;

procedure TAtlasAssistantsLogFrame.CreateBar;
var
  mBar: TFlowPanel;
  mButton: TAtlasLogButton;
begin
  FHeader := TLabel.Create(Self);
  FHeader.Top := 0;
  FHeader.Align := alTop;
  FHeader.AlignWithMargins := True;
  FHeader.ShowAccelChar := False;
  // Einzeilig: bei schmalem Fenster mit „…“ gekürzt, ganz im Hinweis.
  FHeader.EllipsisPosition := epEndEllipsis;
  FHeader.ShowHint := True;
  FHeader.Caption := '';
  FHeader.Parent := Self;

  // Knöpfe und Auswahl brechen bei schmalem Fenster in weitere Zeilen um; die Höhe folgt den Zeilen.
  mBar := TFlowPanel.Create(Self);
  // Top und Height vor Align und Parent: alTop ordnet nach Top.
  mBar.Top := FHeader.Top + FHeader.Height + 1;
  mBar.Height := MulDiv(cBarHeight, CurrentPPI, 96);
  mBar.Align := alTop;
  mBar.Parent := Self;
  mBar.BevelOuter := bvNone;
  mBar.ShowCaption := False;
  mBar.ParentBackground := True;
  mBar.AutoWrap := True;
  mBar.AutoSize := True;
  for mButton := Low(TAtlasLogButton) to High(TAtlasLogButton) do
  begin
    AddButton(mBar, TAtlasAssistantsViewStrings.Text(cButtonTexts[mButton]), mButton);
  end;
  // Filter je Assistent am Ende der Zeile; gefüllt erst mit Fenster (Fill).
  FAssistantBox := TAtlasLogAssistantBox.Create(Self);
  FAssistantBox.Width := MulDiv(cAssistantBoxWidth, CurrentPPI, 96);
  FAssistantBox.AlignWithMargins := True;
  FAssistantBox.Parent := mBar;
  FAssistantBox.Style := csDropDownList;
  FAssistantBox.Hint := TAtlasAssistantsViewStrings.Text(TAtlasAssistantsViewTextId.LogFilterHint);
  FAssistantBox.ShowHint := True;
  FAssistantBox.OnFilter :=
    procedure
    begin
      // Die Nummer einer Auswahl gilt nach dem Filtern nicht mehr.
      if FList.HandleAllocated then
      begin
        FList.Selected := nil;
      end;
      FEntries := FAssistantBox.Shown;
      Refill;
    end;
end;

procedure TAtlasAssistantsLogFrame.CreateList;
begin
  FList := TAtlasListView.Create(Self);
  FList.Parent := Self;
  FList.Align := alClient;
  FList.AlignWithMargins := True;
  FList.ViewStyle := vsReport;
  FList.OwnerData := True;
  FList.RowSelect := True;
  FList.HideSelection := False;
  FList.ReadOnly := True;
  FList.MultiSelect := False;
  FList.ColumnClick := False;
  TAtlasListView.AddColumnTo(FList, TAtlasAssistantsViewStrings.Text(TAtlasAssistantsViewTextId.LogColumnTime),
    cTimeWidth);
  TAtlasListView.AddColumnTo(FList, TAtlasAssistantsViewStrings.Text(TAtlasAssistantsViewTextId.LogColumnKind),
    cKindWidth);
  TAtlasListView.AddColumnTo(FList, TAtlasAssistantsViewStrings.Text(TAtlasAssistantsViewTextId.LogColumnAssistant),
    cAssistantWidth);
  TAtlasListView.AddColumnTo(FList, TAtlasAssistantsViewStrings.Text(TAtlasAssistantsViewTextId.LogColumnPlace),
    cPlaceWidth);
  TAtlasListView.AddColumnTo(FList, TAtlasAssistantsViewStrings.Text(TAtlasAssistantsViewTextId.LogColumnResult),
    cResultWidth);
  FList.OnData := ListData;
  FList.OnCustomDrawSubItem := ListCustomDrawSubItem;
  FList.OnDblClick := ListDblClick;
  FList.OnKeyDown := ListKeyDown;
  FList.OnSelectItem := ListSelect;
end;

procedure TAtlasAssistantsLogFrame.SetEntries(const AEntries: TArray<TAtlasAssistantsLogEntry>;
  const ACounts: TAtlasAssistantsLogCounts; ASince: TDateTime);
var
  mSelected: TAtlasAssistantsLogEntry;
  mHadSelection: Boolean;
  mRow: Integer;
begin
  mHadSelection := TrySelected(mSelected);
  FAssistantBox.SetEntries(AEntries);
  FEntries := FAssistantBox.Shown;
  FCounts := ACounts;
  FSince := ASince;
  if mHadSelection then
  begin
    // Ein volles Protokoll verliert vorn Einträge: Die Auswahl folgt dem Eintrag, nicht seiner Zeile.
    mRow := TAtlasLogFilter.RowOf(FEntries, mSelected.Id);
    FList.Items.Count := Length(FEntries);
    if mRow < 0 then
    begin
      FList.Selected := nil;
    end
    else if (FList.Selected = nil) or (FList.Selected.Index <> mRow) then
    begin
      FList.Selected := FList.Items[mRow];
      FList.Selected.Focused := True;
    end;
  end;
  Refill;
end;

procedure TAtlasAssistantsLogFrame.ListCustomDrawSubItem(Sender: TCustomListView; Item: TListItem; SubItem: Integer;
  State: TCustomDrawState; var DefaultDraw: Boolean);
begin
  DefaultDraw := True;
  if Item = nil then
  begin
    Exit;
  end;
  // Fläche und Schrift über den Stil: Systemfarben auf der Canvas wären im dunklen IDE-Thema hell.
  TAtlasUiTheme.RowColors(Sender.Canvas, FList, Item.Selected, False);
  if Item.Selected or (Item.Index > High(FEntries)) then
  begin
    Exit;
  end;
  if SubItem = cAssistantColumn then
  begin
    Sender.Canvas.Font.Color := TColor(TAtlasAssistantColors.ColorOf(FEntries[Item.Index].Assistant,
      TAtlasUiTheme.WindowColors(FList)));
  end;
end;

procedure TAtlasAssistantsLogFrame.Refill;
var
  mHadSelection: Boolean;
begin
  FHeader.Caption := TAtlasAssistantsLogTexts.HeaderText(FCounts, FSince);
  FHeader.Hint := FHeader.Caption;
  FEmpty.Visible := FAssistantBox.All = nil;
  FList.Visible := FAssistantBox.All <> nil;
  FButtons[TAtlasLogButton.Session].Enabled := TAtlasLogButtonStates.SessionEnabled(FCounts);
  FButtons[TAtlasLogButton.Clear].Enabled := FAssistantBox.All <> nil;
  if HandleAllocated then
  begin
    FAssistantBox.Fill;
  end;
  if not FList.HandleAllocated then
  begin
    SelectionChanged;
    Exit;
  end;
  mHadSelection := FList.Selected <> nil;
  FList.Items.Count := Length(FEntries);
  if not mHadSelection and (FEntries <> nil) then
  begin
    // Ohne Auswahl rollt die Liste mit.
    FList.Items[High(FEntries)].MakeVisible(False);
  end;
  FList.Invalidate;
  SelectionChanged;
end;

procedure TAtlasAssistantsLogFrame.ListData(Sender: TObject; Item: TListItem);
var
  mTexts: TArray<string>;
  mPart: Integer;
begin
  if Item.Index > High(FEntries) then
  begin
    Exit;
  end;
  mTexts := TAtlasAssistantsLogTexts.Cells(FEntries[Item.Index]);
  Item.Caption := mTexts[0];
  for mPart := 1 to High(mTexts) do
  begin
    Item.SubItems.Add(mTexts[mPart]);
  end;
end;

function TAtlasAssistantsLogFrame.TrySelected(out AEntry: TAtlasAssistantsLogEntry): Boolean;
begin
  AEntry := Default(TAtlasAssistantsLogEntry);
  Result := FList.HandleAllocated and (FList.Selected <> nil) and (FList.Selected.Index <= High(FEntries));
  if Result then
  begin
    AEntry := FEntries[FList.Selected.Index];
  end;
end;

procedure TAtlasAssistantsLogFrame.SelectionChanged;
var
  mEntry: TAtlasAssistantsLogEntry;
begin
  if not TrySelected(mEntry) then
  begin
    FButtons[TAtlasLogButton.Diff].Enabled := False;
    FButtons[TAtlasLogButton.Revert].Enabled := False;
    FNote.Caption := '';
    FNote.Hint := '';
    Exit;
  end;
  FButtons[TAtlasLogButton.Diff].Enabled := TAtlasLogButtonStates.DiffEnabled(mEntry);
  FButtons[TAtlasLogButton.Revert].Enabled := False;
  FNote.Caption := '';
  FNote.Hint := '';
  if TAtlasLogButtonStates.AsksRevert(mEntry) and Assigned(FEvents.Select) then
  begin
    FEvents.Select(mEntry);
  end;
end;

procedure TAtlasAssistantsLogFrame.SetRevertState(ABlock: TAtlasLogRevertBlock);
begin
  FButtons[TAtlasLogButton.Revert].Enabled := TAtlasLogButtonStates.RevertEnabled(ABlock);
  FNote.Caption := TAtlasAssistantsLogTexts.BlockText(ABlock);
  FNote.Hint := FNote.Caption;
end;

procedure TAtlasAssistantsLogFrame.ListSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  SelectionChanged;
end;

procedure TAtlasAssistantsLogFrame.Run(const AProc: TAtlasLogEntryProc);
var
  mEntry: TAtlasAssistantsLogEntry;
begin
  if Assigned(AProc) and TrySelected(mEntry) then
  begin
    AProc(mEntry);
  end;
end;

procedure TAtlasAssistantsLogFrame.ListDblClick(Sender: TObject);
begin
  Run(FEvents.Open);
end;

procedure TAtlasAssistantsLogFrame.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    Run(FEvents.Open);
    Key := 0;
  end;
end;

procedure TAtlasAssistantsLogFrame.ButtonClick(Sender: TObject);
begin
  case TAtlasLogButton((Sender as TButton).Tag) of
    TAtlasLogButton.Diff:
      Run(FEvents.Diff);
    TAtlasLogButton.Revert:
      Run(FEvents.Revert);
    TAtlasLogButton.Session:
      if Assigned(FEvents.Session) then
      begin
        FEvents.Session();
      end;
    TAtlasLogButton.Clear:
      if Assigned(FEvents.Clear) then
      begin
        FEvents.Clear();
      end;
  end;
end;

end.
