unit Atlas.IDE.Assistants.Access.Hosting.LogFrame;

// Inhalt des Fensters „Atlas-KI-Protokoll“ (#2049), reine VCL: oben die Kopfzeile („seit 10:38 · 3 Änderungen ·
// 1 Build · 1 abgelehnt“) und die Knöpfe „Unterschied“, „Zurücknehmen“, „Alle dieser Sitzung“, „Leeren“, darunter die
// virtuelle Liste mit Zeit, Art, Assistent, Datei · Stelle und Ergebnis, neueste unten. Hinter den Knöpfen wählt
// eine Auswahl „Alle Assistenten“ oder einen davon (#2616). Knöpfe und Auswahl stehen in einer Fließzeile, die bei
// schmalem Fenster in weitere Zeilen umbricht, statt sich zu überdecken; die Spalte Assistent trägt die Farbe
// seiner Sitzung (TAtlasAssistantColors.ColorOf), unbekannte Herkunft grau. Unten steht, warum sich der gewählte
// Eintrag nicht zurücknehmen lässt („Stelle wurde seither geändert“). Doppelklick oder Enter springt zur Stelle.
// Ob Zurücknehmen geht, fragt der Frame bei jeder Auswahl über OnSelect; die IDE-Schicht antwortet mit
// SetRevertState. Die DFM ist leer, weil TCustomFrame.Create für abgeleitete Frames eine Ressource verlangt;
// aufgebaut wird im Code.

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Forms,
  Atlas.Text.AssistantOrigin,
  Atlas.IDE.Assistants.Access.Contract.Log;

type
  TAtlasLogEntryProc = reference to procedure(const AEntry: TAtlasAssistantsLogEntry);

{$SCOPEDENUMS ON}
  /// <summary>Knöpfe über der Liste, in ihrer Reihenfolge.</summary>
  TAtlasLogButton = (Diff, Revert, Session, Clear);
{$SCOPEDENUMS OFF}

  /// <summary>Auswahl „Alle Assistenten“ oder einer davon über dem KI-Protokoll (#2616): hält alle Einträge und
  /// liefert die gezeigten. Fill braucht ein Fenster; Filtern geht auch ohne.</summary>
  TAtlasLogAssistantBox = class(TComboBox)
  private
    FAll: TArray<TAtlasAssistantsLogEntry>;
    /// <summary>Einträge der Auswahl nach „Alle Assistenten“.</summary>
    FAssistants: TArray<TAtlasAssistantOrigin>;
    FFilter: TAtlasAssistantOrigin;
    FFiltering: Boolean;
    FOnFilter: TProc;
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
    property All: TArray<TAtlasAssistantsLogEntry> read FAll;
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
    procedure CreateBar;
    procedure CreateList;
    function AddButton(AParent: TWinControl; const ACaption: string; AButton: TAtlasLogButton): TButton;
    function GetButton(AButton: TAtlasLogButton): TButton;
    procedure ListData(Sender: TObject; Item: TListItem);
    procedure ListCustomDrawSubItem(Sender: TCustomListView; Item: TListItem; SubItem: Integer;
      State: TCustomDrawState; var DefaultDraw: Boolean);
    procedure ListDblClick(Sender: TObject);
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ListSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure ButtonClick(Sender: TObject);
    procedure Run(const AProc: TAtlasLogEntryProc);
    procedure SelectionChanged;
  protected
    procedure CreateWnd; override;
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Einträge (älteste zuerst), Zahlen und Beginn zeigen; die Auswahl bleibt, ohne Auswahl rollt die
    /// Liste ans Ende.</summary>
    procedure SetEntries(const AEntries: TArray<TAtlasAssistantsLogEntry>; const ACounts: TAtlasAssistantsLogCounts;
      ASince: TDateTime);
    /// <summary>Liste neu füllen (braucht ein Fenster; CreateWnd ruft erneut).</summary>
    procedure Refill;
    /// <summary>„Zurücknehmen“ freigeben bzw. mit Grund sperren.</summary>
    procedure SetRevertState(ABlock: TAtlasLogRevertBlock);
    function TrySelected(out AEntry: TAtlasAssistantsLogEntry): Boolean;
    property List: TListView read FList;
    property Header: TLabel read FHeader;
    property Note: TLabel read FNote;
    property Buttons[AButton: TAtlasLogButton]: TButton read GetButton;
    /// <summary>Filter je Assistent (#2616).</summary>
    property AssistantBox: TAtlasLogAssistantBox read FAssistantBox;
    property OnOpen: TAtlasLogEntryProc read FEvents.Open write FEvents.Open;
    property OnDiff: TAtlasLogEntryProc read FEvents.Diff write FEvents.Diff;
    property OnRevert: TAtlasLogEntryProc read FEvents.Revert write FEvents.Revert;
    property OnSelect: TAtlasLogEntryProc read FEvents.Select write FEvents.Select;
    property OnSession: TProc read FEvents.Session write FEvents.Session;
    property OnClear: TProc read FEvents.Clear write FEvents.Clear;
  end;

implementation

uses
  Winapi.Windows,
  Vcl.Graphics,
  Vcl.Themes,
  Atlas.Vcl.Forms.Dialog,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.IDE.Assistants.Access.Hosting.Texts,
  Atlas.IDE.Assistants.Access.Hosting.LogModel,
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
  FAll := AEntries;
  FAssistants := TAtlasLogFilter.AssistantsIn(FAll);
  if FFiltering and (Length(TAtlasLogFilter.OfAssistant(FAll, FFilter)) = 0) then
  begin
    // Der gewählte Assistent hat keine Einträge mehr (Leeren): wieder alle.
    FFiltering := False;
  end;
end;

procedure TAtlasLogAssistantBox.ShowAssistant(const AOrigin: TAtlasAssistantOrigin; AOn: Boolean);
begin
  FFilter := AOrigin;
  FFiltering := AOn;
  if Assigned(FOnFilter) then
  begin
    FOnFilter();
  end;
end;

function TAtlasLogAssistantBox.Shown: TArray<TAtlasAssistantsLogEntry>;
begin
  Result := FAll;
  if FFiltering then
  begin
    Result := TAtlasLogFilter.OfAssistant(FAll, FFilter);
  end;
end;

procedure TAtlasLogAssistantBox.Fill;
var
  mOrigin: TAtlasAssistantOrigin;
  mIndex, mKeep: Integer;
begin
  mKeep := 0;
  Items.BeginUpdate;
  try
    Items.Clear;
    Items.Add(TAtlasAssistantsViewStrings.Text(TAtlasAssistantsViewTextId.LogFilterAll));
    for mIndex := 0 to High(FAssistants) do
    begin
      mOrigin := FAssistants[mIndex];
      Items.Add(TAtlasAssistantsViewStrings.Assistant(mOrigin));
      if FFiltering and mOrigin.SameAs(FFilter) then
      begin
        mKeep := mIndex + 1;
      end;
    end;
  finally
    Items.EndUpdate;
  end;
  ItemIndex := mKeep;
  // Mit einem Assistenten gibt es nichts zu wählen.
  Enabled := Length(FAssistants) > 1;
end;

procedure TAtlasLogAssistantBox.Change;
var
  mIndex: Integer;
begin
  inherited Change;
  mIndex := ItemIndex - 1;
  if (mIndex >= 0) and (mIndex <= High(FAssistants)) then
  begin
    ShowAssistant(FAssistants[mIndex], True);
  end
  else
  begin
    ShowAssistant(Default(TAtlasAssistantOrigin), False);
  end;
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
  FNote := TLabel.Create(Self);
  FNote.Parent := Self;
  FNote.Align := alBottom;
  FNote.AlignWithMargins := True;
  FNote.ShowAccelChar := False;
  FNote.EllipsisPosition := epEndEllipsis;
  FNote.ShowHint := True;
  TAtlasUiTheme.UseFontColor(FNote, clGrayText);
  FNote.Caption := '';
  CreateList;
  FEmpty := TAtlasWrapLabel.Create(Self);
  FEmpty.Parent := Self;
  FEmpty.Align := alClient;
  FEmpty.AlignWithMargins := True;
  FEmpty.ShowAccelChar := False;
  TAtlasUiTheme.UseFontColor(FEmpty, clGrayText);
  FEmpty.Caption := TAtlasAssistantsViewStrings.Text(TAtlasAssistantsViewTextId.LogEmpty);
  FEmpty.Visible := False;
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
begin
  FAssistantBox.SetEntries(AEntries);
  FEntries := FAssistantBox.Shown;
  FCounts := ACounts;
  FSince := ASince;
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
  FButtons[TAtlasLogButton.Session].Enabled := FCounts.Edits > 0;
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
  // Neue Einträge kommen ans Ende: Die Nummer einer Auswahl bleibt gültig, solange nichts vorn wegfällt.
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
  FButtons[TAtlasLogButton.Diff].Enabled := mEntry.HasChange and mEntry.Change.Kept;
  FButtons[TAtlasLogButton.Revert].Enabled := False;
  FNote.Caption := '';
  FNote.Hint := '';
  if (mEntry.Kind = TAtlasAssistantsLogKind.Edited) and Assigned(FEvents.Select) then
  begin
    FEvents.Select(mEntry);
  end;
end;

procedure TAtlasAssistantsLogFrame.SetRevertState(ABlock: TAtlasLogRevertBlock);
begin
  FButtons[TAtlasLogButton.Revert].Enabled := ABlock = TAtlasLogRevertBlock.None;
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
