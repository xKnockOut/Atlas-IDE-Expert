/// <summary>Felder je Art im Dialog „Kachel bearbeiten“ (VCL): Grundlage, Abfrage, Notiz und Zahlen.</summary>
/// <remarks>
/// Eigene Kacheln der Willkommensseite (#3807). Der Dialog zeigt unter Titel und Art genau eine dieser Seiten; die
/// Seite der Links steht in Atlas.IDE.Welcome.Page.Hosting.OwnTileLinksPage.
/// - Beschriftungen stehen links bei 0, Felder ab cFieldLeft, so auch in den Zeilen des Dialogs (TAtlasOwnTileFields).
/// - Activate kommt, wenn die Seite sichtbar wird und der Dialog ein Fenster hat: Erst dann füllen sich Listen und
///   fragt die Abfrage den Tracker. Solange eine andere Art gewählt ist, gibt es keinen Netzzugriff.
/// - Eine Seite meldet jede Eingabe über OnEdited; geprüft wird im Dialog.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.OwnTilePages;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.IDE.Welcome.Page.Contract.OwnTiles,
  Atlas.IDE.Welcome.Page.Hosting.OwnTileQuery,
  Atlas.Plugin.OwnTiles.Contract,
  Atlas.Vcl.Forms.Dialog,
  Atlas.Vcl.Options.ChoiceBox;

type
  /// <summary>Beschriftete Felder in den Zeilen des Dialogs, Maße in logischen Pixeln.</summary>
  TAtlasOwnTileFields = class
  public const
    /// <summary>Höhe einer Zeile.</summary>
    cRowHeight = 26;
    /// <summary>Linker Rand der Felder in ihrer Zeile.</summary>
    cFieldLeft = 126;
    /// <summary>Breite langer Felder (Titel, Abfrage).</summary>
    cWideField = 300;
    /// <summary>Breite der übrigen Auswahllisten.</summary>
    cField = 200;
  public
    /// <summary>Beschriftung ACaption und Textfeld in ARow.</summary>
    class function Edit(ADialog: TAtlasDialog; ARow: TWinControl; const ACaption: string;
      AWidth96: Integer): TEdit; static;
    /// <summary>Beschriftung ACaption und Auswahlliste mit AItems in ARow.</summary>
    class function Choice(ADialog: TAtlasDialog; ARow: TWinControl; const ACaption: string; AWidth96: Integer;
      const AItems: TArray<string>): TAtlasChoiceBox; static;
    /// <summary>Gedämpfter Text, der ARow ab AIndent96 füllt und umbricht.</summary>
    class function Hint(ADialog: TAtlasDialog; ARow: TWinControl; AIndent96: Integer; const AText: string): TLabel;
      static;
  end;

  /// <summary>Felder einer Art. Der Dialog besitzt die Seite und zeigt die der gewählten Art.</summary>
  TAtlasOwnTilePage = class(TPanel)
  private
    FDialog: TAtlasDialog;
    FPageHeight: Integer;
    FOnEdited: TNotifyEvent;
  protected
    /// <summary>Neue Zeile der Höhe AHeight96 unter den bisherigen Zeilen der Seite.</summary>
    function AddLine(AHeight96: Integer): TPanel;
    /// <summary>Hinweis AText am unteren Rand der Seite, bis zu zwei Zeilen.</summary>
    procedure AddFooter(const AText: string);
    /// <summary>Meldet eine Eingabe; passt auf OnChange jedes Felds.</summary>
    procedure FieldChange(Sender: TObject);
    /// <summary>Dialog, dem die Steuerelemente der Seite gehören.</summary>
    property Dialog: TAtlasDialog read FDialog;
  public
    /// <summary>Leere, unsichtbare Seite, die AHost füllt.</summary>
    constructor CreatePage(ADialog: TAtlasDialog; AHost: TWinControl);
    /// <summary>Die Seite ist sichtbar und hat ein Fenster: Listen füllen, Daten holen.</summary>
    procedure Activate; virtual;
    /// <summary>Kachel der .atlas: Felder nur lesbar machen.</summary>
    procedure Lock; virtual;
    /// <summary>Darf der Dialog mit dieser Seite höher werden?</summary>
    function Grows: Boolean; virtual;
    /// <summary>Angaben der Felder nach ATile schreiben, ungeprüft.</summary>
    procedure ApplyTo(var ATile: TAtlasOwnTile); virtual;
    /// <summary>Höhe der Seite in logischen Pixeln.</summary>
    property PageHeight: Integer read FPageHeight write FPageHeight;
    /// <summary>Eine Eingabe hat sich geändert.</summary>
    property OnEdited: TNotifyEvent read FOnEdited write FOnEdited;
  end;

  /// <summary>Abfrage: Verbindung, Abfrage, Zeilen, Takt, Ablage und Vorschau.</summary>
  TAtlasOwnTileQueryPage = class(TAtlasOwnTilePage)
  private
    FQuery: TAtlasOwnTileQueryChoice;
    FMinutes: TArray<Integer>;
    FStarted: Boolean;
    FConnection: TAtlasChoiceBox;
    FQueries: TAtlasChoiceBox;
    FHint: TLabel;
    FRows: TEdit;
    FRefresh: TAtlasChoiceBox;
    FSaveIn: TAtlasChoiceBox;
    FPreview: TLabel;
    /// <summary>Zeilen „Aktualisieren alle“ und „Speichern bei“ für ATile.</summary>
    procedure BuildStorage(const ATile: TAtlasOwnTile; const ARules: IAtlasOwnTileInputRules);
    /// <summary>Zeile „Vorschau“, einzeilig mit Auslassung.</summary>
    procedure BuildPreview;
    /// <summary>Listen, Hinweis und Vorschau aus FQuery zeigen und die Eingabe melden.</summary>
    procedure ShowQuery;
    /// <summary>Andere Verbindung gewählt.</summary>
    procedure ConnectionChange(Sender: TObject);
    /// <summary>Andere Abfrage gewählt.</summary>
    procedure QueryChange(Sender: TObject);
  public
    /// <summary>Felder mit den Angaben von ATile; Auswahl und Vorschau über AChoices, Takte nach ARules.
    /// </summary>
    constructor CreateQuery(ADialog: TAtlasDialog; AHost: TWinControl; const ATile: TAtlasOwnTile;
      const AChoices: IAtlasOwnTileChoices; const ARules: IAtlasOwnTileInputRules);
    destructor Destroy; override;
    procedure Activate; override;
    procedure Lock; override;
    procedure ApplyTo(var ATile: TAtlasOwnTile); override;
    /// <summary>Auswahlliste „Verbindung“.</summary>
    property ConnectionBox: TAtlasChoiceBox read FConnection;
    /// <summary>Auswahlliste „Abfrage“.</summary>
    property QueryBox: TAtlasChoiceBox read FQueries;
    /// <summary>Feld „Zeilen“.</summary>
    property RowsEdit: TEdit read FRows;
    /// <summary>Auswahlliste „Aktualisieren alle“.</summary>
    property RefreshBox: TAtlasChoiceBox read FRefresh;
    /// <summary>Feld „Speichern bei“, nur Anzeige.</summary>
    property SaveInBox: TAtlasChoiceBox read FSaveIn;
    /// <summary>Zeile „Vorschau“.</summary>
    property PreviewLabel: TLabel read FPreview;
  end;

  /// <summary>Notiz: mehrzeiliger Text in Markdown.</summary>
  TAtlasOwnTileNotePage = class(TAtlasOwnTilePage)
  private
    FMemo: TMemo;
  public
    /// <summary>Textfeld mit dem Text von ATile; AAccept läuft bei Strg+Enter.</summary>
    constructor CreateNote(ADialog: TAtlasDialog; AHost: TWinControl; const ATile: TAtlasOwnTile;
      const AAccept: TProc);
    procedure Lock; override;
    function Grows: Boolean; override;
    procedure ApplyTo(var ATile: TAtlasOwnTile); override;
    /// <summary>Textfeld.</summary>
    property Memo: TMemo read FMemo;
  end;

  /// <summary>Zahlen: keine Angaben außer dem Titel, nur ein Hinweis.</summary>
  TAtlasOwnTileNumbersPage = class(TAtlasOwnTilePage)
  public
    /// <summary>Seite mit dem Hinweis, welche Zahlen die Kachel zeigt.</summary>
    constructor CreateNumbers(ADialog: TAtlasDialog; AHost: TWinControl);
  end;

implementation

uses
  System.Math,
  System.UITypes,
  Vcl.Graphics,
  Atlas.IDE.Welcome.Page.Hosting.OwnTileTexts,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Vcl.Theme.Service;

const
  /// <summary>Abstand über jeder Zeile einer Seite wie bei TAtlasDialog.AddRow.</summary>
  cLineGap = TAtlasDialog.cRowGap div 2;
  /// <summary>Hinweis mit bis zu zwei Zeilen.</summary>
  cHintHeight = 32;
  cRowsWidth = 50;
  cRowsDigits = 2;
  cRefreshWidth = 90;
  /// <summary>Oberkante eines Felds in seiner Zeile.</summary>
  cFieldTop = 1;
  cNoteHeight = 190;

{ TAtlasOwnTileFields }

class function TAtlasOwnTileFields.Edit(ADialog: TAtlasDialog; ARow: TWinControl; const ACaption: string;
  AWidth96: Integer): TEdit;
begin
  ADialog.AddLabel(ARow, ACaption);
  Result := TEdit.Create(ADialog);
  Result.Parent := ARow;
  Result.Left := ADialog.ScaleValue(cFieldLeft);
  Result.Top := cFieldTop;
  Result.Width := ADialog.ScaleValue(AWidth96);
end;

class function TAtlasOwnTileFields.Choice(ADialog: TAtlasDialog; ARow: TWinControl; const ACaption: string;
  AWidth96: Integer; const AItems: TArray<string>): TAtlasChoiceBox;
begin
  ADialog.AddLabel(ARow, ACaption);
  Result := TAtlasChoiceBox.Create(ADialog);
  Result.Parent := ARow;
  Result.Left := ADialog.ScaleValue(cFieldLeft);
  Result.Top := cFieldTop;
  Result.Width := ADialog.ScaleValue(AWidth96);
  Result.SetChoices(AItems);
end;

class function TAtlasOwnTileFields.Hint(ADialog: TAtlasDialog; ARow: TWinControl; AIndent96: Integer;
  const AText: string): TLabel;
begin
  Result := TAtlasWrapLabel.Create(ADialog);
  Result.AutoSize := False;
  Result.Caption := AText;
  Result.AlignWithMargins := True;
  Result.Margins.SetBounds(ADialog.ScaleValue(AIndent96), 0, 0, 0);
  Result.Align := alClient;
  Result.Parent := ARow;
  TAtlasUiTheme.UseFontColor(Result, clGrayText);
end;

{ TAtlasOwnTilePage }

constructor TAtlasOwnTilePage.CreatePage(ADialog: TAtlasDialog; AHost: TWinControl);
begin
  inherited Create(ADialog);
  FDialog := ADialog;
  Visible := False;
  BevelOuter := bvNone;
  Caption := '';
  Align := alClient;
  Parent := AHost;
end;

function TAtlasOwnTilePage.AddLine(AHeight96: Integer): TPanel;
begin
  Result := TPanel.Create(FDialog);
  // Lage vor Align und Parent wie bei TAtlasDialog.AddRow.
  Result.Top := FDialog.ScaleValue(FPageHeight) + 1;
  Result.Height := FDialog.ScaleValue(AHeight96);
  Result.AlignWithMargins := True;
  Result.Margins.SetBounds(0, FDialog.ScaleValue(cLineGap), 0, 0);
  Result.BevelOuter := bvNone;
  Result.Caption := '';
  Result.Align := alTop;
  Result.Parent := Self;
  Inc(FPageHeight, AHeight96 + cLineGap);
end;

procedure TAtlasOwnTilePage.AddFooter(const AText: string);
var
  mRow: TPanel;
begin
  mRow := TPanel.Create(FDialog);
  mRow.Height := FDialog.ScaleValue(cHintHeight);
  mRow.AlignWithMargins := True;
  mRow.Margins.SetBounds(0, FDialog.ScaleValue(cLineGap), 0, 0);
  mRow.BevelOuter := bvNone;
  mRow.Caption := '';
  mRow.Align := alBottom;
  mRow.Parent := Self;
  TAtlasOwnTileFields.Hint(FDialog, mRow, 0, AText);
end;

procedure TAtlasOwnTilePage.FieldChange(Sender: TObject);
begin
  if Assigned(FOnEdited) then
  begin
    FOnEdited(Self);
  end;
end;

procedure TAtlasOwnTilePage.Activate;
begin
end;

procedure TAtlasOwnTilePage.Lock;
begin
end;

function TAtlasOwnTilePage.Grows: Boolean;
begin
  Result := False;
end;

procedure TAtlasOwnTilePage.ApplyTo(var ATile: TAtlasOwnTile);
begin
end;

{ TAtlasOwnTileQueryPage }

constructor TAtlasOwnTileQueryPage.CreateQuery(ADialog: TAtlasDialog; AHost: TWinControl; const ATile: TAtlasOwnTile;
  const AChoices: IAtlasOwnTileChoices; const ARules: IAtlasOwnTileInputRules);
begin
  inherited CreatePage(ADialog, AHost);
  FQuery := TAtlasOwnTileQueryChoice.Create(AChoices, ATile);
  FConnection := TAtlasOwnTileFields.Choice(ADialog, AddLine(TAtlasOwnTileFields.cRowHeight),
    TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.LabelConnection), TAtlasOwnTileFields.cField,
    FQuery.ConnectionCaptions);
  FConnection.Choice := FQuery.ConnectionIndex;
  FConnection.OnChange := ConnectionChange;
  FQueries := TAtlasOwnTileFields.Choice(ADialog, AddLine(TAtlasOwnTileFields.cRowHeight),
    TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.LabelQuery), TAtlasOwnTileFields.cWideField,
    FQuery.QueryCaptions);
  FQueries.Choice := FQuery.QueryIndex;
  FQueries.OnChange := QueryChange;
  FHint := TAtlasOwnTileFields.Hint(ADialog, AddLine(cHintHeight), TAtlasOwnTileFields.cFieldLeft, FQuery.Hint);
  FRows := TAtlasOwnTileFields.Edit(ADialog, AddLine(TAtlasOwnTileFields.cRowHeight),
    TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.LabelRows), cRowsWidth);
  FRows.NumbersOnly := True;
  FRows.MaxLength := cRowsDigits;
  FRows.Text := IntToStr(ATile.Rows);
  FRows.OnChange := FieldChange;
  BuildStorage(ATile, ARules);
  BuildPreview;
  FQuery.OnChange :=
    procedure
    begin
      ShowQuery;
    end;
end;

destructor TAtlasOwnTileQueryPage.Destroy;
begin
  FreeAndNil(FQuery);
  inherited Destroy;
end;

procedure TAtlasOwnTileQueryPage.BuildStorage(const ATile: TAtlasOwnTile; const ARules: IAtlasOwnTileInputRules);
var
  mCaptions: TArray<string>;
  mIndex, mChoice: Integer;
begin
  FMinutes := ARules.RefreshMinutes(ATile.RefreshMinutes);
  mCaptions := nil;
  SetLength(mCaptions, Length(FMinutes));
  mChoice := 0;
  for mIndex := 0 to High(FMinutes) do
  begin
    mCaptions[mIndex] := TAtlasOwnTileEditTexts.Fmt(TAtlasOwnTileEditTextId.RefreshMinutes, [FMinutes[mIndex]]);
    if FMinutes[mIndex] = ATile.RefreshMinutes then
    begin
      mChoice := mIndex;
    end;
  end;
  FRefresh := TAtlasOwnTileFields.Choice(Dialog, AddLine(TAtlasOwnTileFields.cRowHeight),
    TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.LabelRefresh), cRefreshWidth, mCaptions);
  FRefresh.Choice := mChoice;
  FRefresh.OnChange := FieldChange;
  FSaveIn := TAtlasOwnTileFields.Choice(Dialog, AddLine(TAtlasOwnTileFields.cRowHeight),
    TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.LabelSaveIn), TAtlasOwnTileFields.cField,
    TArray<string>.Create(TAtlasOwnTileEditTexts.SaveIn(ATile.Source)));
  FSaveIn.Choice := 0;
  FSaveIn.Enabled := False;
end;

procedure TAtlasOwnTileQueryPage.BuildPreview;
var
  mRow: TPanel;
begin
  mRow := AddLine(TAtlasOwnTileFields.cRowHeight);
  Dialog.AddLabel(mRow, TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.LabelPreview));
  FPreview := TAtlasOwnTileFields.Hint(Dialog, mRow, TAtlasOwnTileFields.cFieldLeft, '');
  FPreview.WordWrap := False;
  FPreview.EllipsisPosition := epEndEllipsis;
  FPreview.Layout := tlTop;
  FPreview.Margins.Top := Dialog.ScaleValue(TAtlasDialog.cRowLabelTop);
  FPreview.ShowHint := True;
end;

procedure TAtlasOwnTileQueryPage.Activate;
begin
  if not FStarted then
  begin
    FStarted := True;
    FQuery.Start;
  end;
  ShowQuery;
end;

procedure TAtlasOwnTileQueryPage.ShowQuery;
begin
  FConnection.SetChoices(FQuery.ConnectionCaptions);
  FConnection.Choice := FQuery.ConnectionIndex;
  FQueries.SetChoices(FQuery.QueryCaptions);
  FQueries.Choice := FQuery.QueryIndex;
  FHint.Caption := FQuery.Hint;
  FPreview.Caption := FQuery.PreviewText;
  FPreview.Hint := FQuery.PreviewText;
  FieldChange(Self);
end;

procedure TAtlasOwnTileQueryPage.ConnectionChange(Sender: TObject);
begin
  FQuery.SelectConnection(FConnection.Choice);
  ShowQuery;
end;

procedure TAtlasOwnTileQueryPage.QueryChange(Sender: TObject);
begin
  FQuery.SelectQuery(FQueries.Choice);
  ShowQuery;
end;

procedure TAtlasOwnTileQueryPage.Lock;
begin
  FConnection.Enabled := False;
  FQueries.Enabled := False;
  FRows.ReadOnly := True;
  FRefresh.Enabled := False;
end;

procedure TAtlasOwnTileQueryPage.ApplyTo(var ATile: TAtlasOwnTile);
begin
  FQuery.ApplyTo(ATile);
  ATile.Rows := StrToIntDef(Trim(FRows.Text), 0);
  if InRange(FRefresh.Choice, 0, Integer(High(FMinutes))) then
  begin
    ATile.RefreshMinutes := FMinutes[FRefresh.Choice];
  end;
end;

{ TAtlasOwnTileNotePage }

constructor TAtlasOwnTileNotePage.CreateNote(ADialog: TAtlasDialog; AHost: TWinControl; const ATile: TAtlasOwnTile;
  const AAccept: TProc);
var
  mLabel: TLabel;
begin
  inherited CreatePage(ADialog, AHost);
  PageHeight := cNoteHeight;
  AddFooter(TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.NoteHint));
  mLabel := ADialog.AddLabel(Self, TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.LabelText));
  mLabel.Top := ADialog.ScaleValue(cLineGap + TAtlasDialog.cRowLabelTop);
  FMemo := TMemo.Create(ADialog);
  FMemo.AlignWithMargins := True;
  FMemo.Margins.SetBounds(ADialog.ScaleValue(TAtlasOwnTileFields.cFieldLeft), ADialog.ScaleValue(cLineGap), 0, 0);
  FMemo.Align := alClient;
  FMemo.Parent := Self;
  FMemo.ScrollBars := ssVertical;
  FMemo.Text := AdjustLineBreaks(ATile.Text, tlbsCRLF);
  FMemo.OnChange := FieldChange;
  TAtlasDialog.AcceptOnCtrlEnter(FMemo, AAccept);
end;

procedure TAtlasOwnTileNotePage.Lock;
begin
  FMemo.ReadOnly := True;
end;

function TAtlasOwnTileNotePage.Grows: Boolean;
begin
  Result := True;
end;

procedure TAtlasOwnTileNotePage.ApplyTo(var ATile: TAtlasOwnTile);
begin
  ATile.Text := FMemo.Text;
end;

{ TAtlasOwnTileNumbersPage }

constructor TAtlasOwnTileNumbersPage.CreateNumbers(ADialog: TAtlasDialog; AHost: TWinControl);
begin
  inherited CreatePage(ADialog, AHost);
  TAtlasOwnTileFields.Hint(ADialog, AddLine(cHintHeight), TAtlasOwnTileFields.cFieldLeft,
    TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.NumbersHint));
end;

end.
