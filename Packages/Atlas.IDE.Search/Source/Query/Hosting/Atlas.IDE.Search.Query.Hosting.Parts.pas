/// <summary>Teile des Fensters „Atlas-Abfrage“: Ereignisse, Werkzeugleiste, Eingabe und Ergebnisliste.</summary>
/// <remarks>
/// Teile des Fensters „Atlas-Abfrage“ (#1351), reine VCL; TAtlasCodeQueryFrame
/// setzt sie zusammen:
/// - TAtlasCodeQueryEvents: die Ereignisse, die die IDE-Schicht setzt.
/// - TAtlasQueryToolbar: gespeicherte Abfragen, „Ausführen“, „Abbrechen“,
///   „Als Regel speichern …“, „Als CSV kopieren“ und „Hilfe“.
/// - TAtlasQueryInput: Eingabezeile mit Vervollständigung (Katalog und
///   Symbolnamen über OnSymbols) und der Fehlerzeile darunter. Die Liste
///   erscheint beim Tippen und mit Strg+Leer; Pfeile wählen, Enter oder Tab
///   übernimmt, Esc schließt. Enter ohne Liste meldet OnSubmit.
/// - TAtlasQueryResults: virtuelle Ergebnisliste (OwnerData) mit einer Spalte
///   je Feld und „Datei“, Sortieren per Spaltenklick, Doppelklick oder Enter
///   öffnet die Zeile (OnOpenLocation).</remarks>
unit Atlas.IDE.Search.Query.Hosting.Parts;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Atlas.Vcl.Controls.ListView,
  Atlas.IDE.Search.Query.Contract;

type
  /// <summary>Symbolnamen für die Vervollständigung: APredicate (inherits, implements, uses, calls, attribute) und
  /// der getippte Anfang APrefix.</summary>
  TAtlasCodeQuerySymbols = reference to function(const APredicate, APrefix: string): TArray<string>;

  /// <summary>Ereignisse des Fensters; die IDE-Schicht setzt sie, die Teile rufen sie. Gehört dem Frame.</summary>
  TAtlasCodeQueryEvents = class(TComponent)
  private
    FOnRun: TProc<string>;
    FOnCancel: TProc;
    FOnSaveRule: TProc<string>;
    FOnCopied: TProc<Integer>;
    FOnOpenLocation: TProc<string, Integer, Integer>;
    FOnSymbols: TAtlasCodeQuerySymbols;
    FModel: IAtlasQueryModel;
  public
    /// <summary>Text der Eingabezeile.</summary>
    property OnRun: TProc<string> read FOnRun write FOnRun;
    /// <summary>Abbrechen der laufenden Abfrage.</summary>
    property OnCancel: TProc read FOnCancel write FOnCancel;
    /// <summary>„Als Regel speichern …“ mit dem Text der Eingabezeile.</summary>
    property OnSaveRule: TProc<string> read FOnSaveRule write FOnSaveRule;
    /// <summary>CSV liegt in der Zwischenablage; Anzahl der Zeilen.</summary>
    property OnCopied: TProc<Integer> read FOnCopied write FOnCopied;
    /// <summary>Absoluter Pfad, Zeile und Spalte ab 1.</summary>
    property OnOpenLocation: TProc<string, Integer, Integer> read FOnOpenLocation write FOnOpenLocation;
    /// <summary>Liefert Symbolnamen für die Vervollständigung hinter inherits, implements, uses, calls und has
    /// attribute.</summary>
    property OnSymbols: TAtlasCodeQuerySymbols read FOnSymbols write FOnSymbols;
    /// <summary>Logik der Abfrage (Vervollständigung, Sortieren, CSV); setzt die IDE-Schicht. Ohne sie bleiben
    /// Vorschläge leer und die Reihenfolge die des Servers.</summary>
    property Model: IAtlasQueryModel read FModel write FModel;
  end;

  /// <summary>Obere Leiste: Auswahl gespeicherter Abfragen und die Knöpfe; die Klicks setzt der Frame.</summary>
  TAtlasQueryToolbar = class(TFlowPanel)
  private
    FSaved: TComboBox;
    FRun: TButton;
    FCancel: TButton;
    FSaveRule: TButton;
    FCopyCsv: TButton;
    FHelpButton: TButton;
    /// <summary>Knopf der Leiste; AWidth in logischen Pixeln (96 dpi).</summary>
    function NewButton(const ACaption: string; AWidth: Integer): TButton;
  public
    /// <summary>Legt die Werkzeugleiste oben in AParent an.</summary>
    constructor Create(AParent: TWinControl); reintroduce;
    /// <summary>Gespeicherte Abfragen aus dem Katalog; vorn ein Hinweis. Nichts ohne Fenster.</summary>
    procedure FillSaved(const ACatalog: TAtlasQueryCatalog);
    /// <summary>Auswahl der gespeicherten Abfragen.</summary>
    property SavedCombo: TComboBox read FSaved;
    /// <summary>Knopf „Ausführen“.</summary>
    property RunButton: TButton read FRun;
    /// <summary>Knopf „Abbrechen“.</summary>
    property CancelButton: TButton read FCancel;
    /// <summary>Knopf „Als Regel speichern …“.</summary>
    property SaveRuleButton: TButton read FSaveRule;
    /// <summary>Knopf „Als CSV kopieren“.</summary>
    property CopyCsvButton: TButton read FCopyCsv;
    /// <summary>Knopf „Hilfe“.</summary>
    property HelpButton: TButton read FHelpButton;
  end;

  /// <summary>Eingabezeile mit Vervollständigung und Fehlerzeile.</summary>
  TAtlasQueryInput = class(TPanel)
  private
    FEdit: TEdit;
    FError: TLabel;
    /// <summary>Liegt im Frame (AHost), damit sie nicht von der Leiste abgeschnitten wird.</summary>
    FSuggest: TListBox;
    FEvents: TAtlasCodeQueryEvents;
    FCatalog: TAtlasQueryCatalog;
    /// <summary>Gezeigte Vorschläge und der Anfang des Worts, das sie ersetzen (0-basiert).</summary>
    FSuggestions: TArray<string>;
    FSuggestStart: Integer;
    FUpdating: Boolean;
    FOnSubmit: TNotifyEvent;
    FOnEdited: TNotifyEvent;
    /// <summary>Setzt die Vorschlagsliste unter das Eingabefeld, höchstens einige Zeilen hoch.</summary>
    procedure PlaceSuggest;
    /// <summary>Verschiebt die Auswahl in der Vorschlagsliste um ADelta, begrenzt auf die Liste.</summary>
    procedure MoveSuggestion(ADelta: Integer);
    /// <summary>Der Text hat sich geändert: meldet OnEdited und zeigt Vorschläge, solange das Feld den Fokus
    /// hat.</summary>
    procedure EditChange(Sender: TObject);
    /// <summary>Tasten im Eingabefeld: Strg+Leer, Pfeile, Enter, Tab und Esc für Liste und Absenden.</summary>
    procedure EditKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Schluckt Enter, Esc und Strg+Leer, damit weder Piepen noch Leerzeichen entstehen.</summary>
    procedure EditKeyPress(Sender: TObject; var Key: Char);
    /// <summary>Verlässt der Fokus das Feld, schließt die Vorschlagsliste, außer sie hat ihn.</summary>
    procedure EditExit(Sender: TObject);
    /// <summary>Klick auf einen Vorschlag: übernimmt ihn und gibt dem Feld den Fokus zurück.</summary>
    procedure SuggestClick(Sender: TObject);
  public
    /// <summary>Legt die Eingabezeile oben in AHost an; AEvents liefern Modell und Symbolnamen.</summary>
    constructor Create(AHost: TWinControl; AEvents: TAtlasCodeQueryEvents); reintroduce;
    /// <summary>Vorschläge an der Schreibmarke neu bestimmen und zeigen (wie Strg+Leer).</summary>
    procedure ShowSuggestions;
    /// <summary>Vorschlag AIndex übernehmen: ersetzt das Wort an der Schreibmarke, dahinter ein Leerzeichen.
    /// </summary>
    procedure AcceptSuggestion(AIndex: Integer);
    /// <summary>Blendet die Vorschlagsliste aus.</summary>
    procedure HideSuggest;
    /// <summary>Text setzen, ohne Vorschläge zu zeigen; Schreibmarke ans Ende.</summary>
    procedure ReplaceText(const AText: string);
    /// <summary>Fehler der Antwort mit Spalte und Vorschlag zeigen, Schreibmarke an die Spalte; sonst verbergen.
    /// </summary>
    procedure ShowError(const AAnswer: TAtlasQueryAnswer; AHasAnswer: Boolean);
    /// <summary>Eingabefeld.</summary>
    property Edit: TEdit read FEdit;
    /// <summary>Fehlerzeile unter dem Feld.</summary>
    property ErrorLabel: TLabel read FError;
    /// <summary>Vorschlagsliste.</summary>
    property SuggestList: TListBox read FSuggest;
    /// <summary>Aktuelle Vorschläge.</summary>
    property Suggestions: TArray<string> read FSuggestions;
    /// <summary>Katalog des Servers für die Vervollständigung.</summary>
    property Catalog: TAtlasQueryCatalog read FCatalog write FCatalog;
    /// <summary>Enter ohne Vorschlagsliste.</summary>
    property OnSubmit: TNotifyEvent read FOnSubmit write FOnSubmit;
    /// <summary>Der Text hat sich geändert.</summary>
    property OnEdited: TNotifyEvent read FOnEdited write FOnEdited;
  end;

  /// <summary>Ergebnisliste; hält die Antwort und ihre Sortierung.</summary>
  TAtlasQueryResults = class(TAtlasListView)
  private
    FEvents: TAtlasCodeQueryEvents;
    FAnswer: TAtlasQueryAnswer;
    FHasAnswer: Boolean;
    /// <summary>Spalte der Sortierung; -1 = Reihenfolge des Servers.</summary>
    FSortColumn: Integer;
    FSortDescending: Boolean;
    /// <summary>Füllt eine Zeile der virtuellen Liste mit den Werten und der Datei.</summary>
    procedure ListData(Sender: TObject; Item: TListItem);
    /// <summary>Antwort nach der gewählten Spalte sortieren (über das Modell der Ereignisse).</summary>
    procedure SortAnswer;
  protected
    procedure ColClick(Field: TListColumn); override;
    procedure DblClick; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    /// <summary>Legt die Ergebnisliste in AParent an; Sortierung zu Beginn die des Servers.</summary>
    constructor Create(AParent: TWinControl; AEvents: TAtlasCodeQueryEvents); reintroduce;
    /// <summary>Spalten je Feld der Antwort und „Datei“.</summary>
    procedure FillColumns;
    /// <summary>Zeilenzahl der virtuellen Liste; nichts ohne Fenster.</summary>
    procedure FillRows;
    /// <summary>Antwort zeigen; die gewählte Sortierung bleibt.</summary>
    procedure SetAnswer(const AAnswer: TAtlasQueryAnswer);
    /// <summary>Entfernt die Antwort und leert Spalten und Zeilen.</summary>
    procedure ClearAnswer;
    /// <summary>Nach Spalte AColumn sortieren (Spaltenklick); dieselbe Spalte nochmals kehrt um.</summary>
    procedure SortBy(AColumn: Integer);
    /// <summary>Zeile AIndex öffnen (OnOpenLocation).</summary>
    procedure OpenRow(AIndex: Integer);
    /// <summary>Treffer als CSV (wie der Server).</summary>
    function CsvText: string;
    /// <summary>Zeile für Zeile der Text der Liste, Zellen mit " | " (für Tests und Bildschirmleser).</summary>
    function RowText: TArray<string>;
    /// <summary>Die gezeigte Antwort.</summary>
    property Answer: TAtlasQueryAnswer read FAnswer;
    /// <summary>Gibt es eine Antwort?</summary>
    property HasAnswer: Boolean read FHasAnswer;
    /// <summary>Spalte der Sortierung; -1 = Reihenfolge des Servers.</summary>
    property SortColumn: Integer read FSortColumn;
    /// <summary>Absteigend sortiert?</summary>
    property SortDescending: Boolean read FSortDescending;
  end;

/// <summary>True, wenn AControl Einträge halten kann (Fenster da oder bald da).</summary>
function CanFill(AControl: TWinControl): Boolean;

implementation

uses
  Winapi.Windows,
  System.Types,
  System.Math,
  Vcl.Forms,
  Atlas.Vcl.Controls.ListBox,
  Atlas.IDE.Search.Query.Hosting.Texts,
  Atlas.Vcl.Theme.Scaling;

const
  /// <summary>So viele Zeilen hat die Vorschlagsliste höchstens sichtbar.</summary>
  cSuggestRows = 8;
  // Vorschlagsliste: höchste Breite und Rand unter der letzten Zeile (logische Pixel).
  cSuggestWidth = 320;
  cSuggestPad = 4;
  /// <summary>So viele Symbolnamen kommen höchstens in die Liste.</summary>
  cMaxSymbols = 30;
  /// <summary>Symbolsuche erst ab so vielen getippten Zeichen.</summary>
  cSymbolMinChars = 2;
  // Leiste: Breite der Liste gespeicherter Abfragen und der Knöpfe (logische Pixel).
  cSavedWidth = 220;
  cRunWidth = 90;
  cCancelWidth = 90;
  cSaveRuleWidth = 140;
  cCopyCsvWidth = 120;
  cHelpWidth = 70;
  // Ergebnisliste: Breite der ersten Spalte, der übrigen Spalten und der Spalte Datei (logische Pixel).
  cFirstColumnWidth = 220;
  cColumnWidth = 90;
  cFileColumnWidth = 320;

function CanFill(AControl: TWinControl): Boolean;
begin
  Result := AControl.HandleAllocated or (GetParentForm(AControl) <> nil);
end;

{ TAtlasQueryToolbar }

constructor TAtlasQueryToolbar.Create(AParent: TWinControl);
begin
  inherited Create(AParent);
  Parent := AParent;
  Align := alTop;
  BevelOuter := bvNone;
  ShowCaption := False;
  // Fließende Leiste: bei schmalem Fenster brechen die Knöpfe in weitere Zeilen um.
  AutoWrap := True;
  AutoSize := True;
  TAtlasControlScaling.SetPadding(Self, 2, 2, 2, 0);

  FSaved := TComboBox.Create(Self);
  FSaved.Parent := Self;
  FSaved.AlignWithMargins := True;
  FSaved.Style := csDropDownList;
  FSaved.Width := FSaved.ScaleValue(cSavedWidth);
  FSaved.Hint := TAtlasQueryStrings.Text(TAtlasQueryTextId.QuerySavedHint);
  FSaved.ShowHint := True;

  FRun := NewButton(TAtlasQueryStrings.Text(TAtlasQueryTextId.QueryRun), cRunWidth);
  FCancel := NewButton(TAtlasQueryStrings.Text(TAtlasQueryTextId.QueryCancel), cCancelWidth);
  FSaveRule := NewButton(TAtlasQueryStrings.Text(TAtlasQueryTextId.QuerySaveRule), cSaveRuleWidth);
  FCopyCsv := NewButton(TAtlasQueryStrings.Text(TAtlasQueryTextId.QueryCopyCsv), cCopyCsvWidth);
  FHelpButton := NewButton(TAtlasQueryStrings.Text(TAtlasQueryTextId.QueryHelp), cHelpWidth);
end;

function TAtlasQueryToolbar.NewButton(const ACaption: string; AWidth: Integer): TButton;
begin
  // TFlowPanel hängt in Erzeugungsreihenfolge an.
  Result := TButton.Create(Self);
  Result.Parent := Self;
  Result.AlignWithMargins := True;
  Result.Caption := ACaption;
  Result.Width := Result.ScaleValue(AWidth);
end;

function SavedCaption(const ASaved: TAtlasSavedQuery): string;
begin
  Result := ASaved.Name;
  if ASaved.Description <> '' then
  begin
    Result := Result + ' – ' + ASaved.Description;
  end;
end;

procedure TAtlasQueryToolbar.FillSaved(const ACatalog: TAtlasQueryCatalog);
var
  mSaved: TAtlasSavedQuery;
  mChange: TNotifyEvent;
begin
  if not CanFill(FSaved) then
  begin
    Exit;
  end;
  // Füllen wählt keine Abfrage.
  mChange := FSaved.OnChange;
  FSaved.OnChange := nil;
  try
    FSaved.Items.BeginUpdate;
    try
      FSaved.Items.Clear;
      // Erster Eintrag: Hinweis statt Wahl (eine Klappliste zeigt keinen TextHint).
      FSaved.Items.Add(TAtlasQueryStrings.Text(TAtlasQueryTextId.QuerySavedHint));
      for mSaved in ACatalog.Saved do
      begin
        FSaved.Items.Add(SavedCaption(mSaved));
      end;
    finally
      FSaved.Items.EndUpdate;
    end;
    FSaved.ItemIndex := 0;
    FSaved.Enabled := Length(ACatalog.Saved) > 0;
  finally
    FSaved.OnChange := mChange;
  end;
end;

{ TAtlasQueryInput }

constructor TAtlasQueryInput.Create(AHost: TWinControl; AEvents: TAtlasCodeQueryEvents);
begin
  inherited Create(AHost);
  FEvents := AEvents;
  Parent := AHost;
  Align := alTop;
  BevelOuter := bvNone;
  ShowCaption := False;
  AutoSize := True;
  TAtlasControlScaling.SetPadding(Self, 2, 0, 2, 2);

  FEdit := TEdit.Create(Self);
  FEdit.Parent := Self;
  FEdit.Align := alTop;
  FEdit.AlignWithMargins := True;
  FEdit.TextHint := TAtlasQueryStrings.Text(TAtlasQueryTextId.QueryInputHint);
  FEdit.OnChange := EditChange;
  FEdit.OnKeyDown := EditKeyDown;
  FEdit.OnKeyPress := EditKeyPress;
  FEdit.OnExit := EditExit;

  FError := TLabel.Create(Self);
  FError.Parent := Self;
  FError.Align := alTop;
  FError.Top := FEdit.Top + FEdit.Height + 1;
  FError.AlignWithMargins := True;
  FError.ShowAccelChar := False;
  FError.Visible := False;

  // Über der Liste, unter der Eingabezeile.
  FSuggest := TAtlasListBox.Create(Self);
  FSuggest.Parent := AHost;
  FSuggest.Visible := False;
  FSuggest.TabStop := False;
  FSuggest.OnClick := SuggestClick;
end;

/// <summary>AName in AList und ASeen aufnehmen, falls neu und nicht leer.</summary>
procedure AddUnique(var AList: TArray<string>; ASeen: TStringList; const AName: string);
begin
  if (AName <> '') and (ASeen.IndexOf(AName) < 0) then
  begin
    ASeen.Add(AName);
    AList := AList + [AName];
  end;
end;

/// <summary>Vorschläge aus dem Katalog an ACursor, dahinter Symbolnamen über AEvents.OnSymbols; doppelte Namen
/// (ohne Groß-/Kleinschreibung) nur einmal. AStart: Anfang des ersetzten Worts.</summary>
function CompletionNames(const ACatalog: TAtlasQueryCatalog; AEvents: TAtlasCodeQueryEvents; const AText: string;
  ACursor: Integer; out AStart: Integer): TArray<string>;
var
  mItem: TAtlasQuerySuggestion;
  mSymbolStart: Integer;
  mPrefix, mPredicate, mName: string;
  mSeen: TStringList;
begin
  Result := nil;
  AStart := ACursor;
  mSeen := TStringList.Create;
  try
    mSeen.CaseSensitive := False;
    mSeen.Sorted := True;
    mSeen.Duplicates := dupIgnore;
    if AEvents.Model = nil then
    begin
      Exit;
    end;
    for mItem in AEvents.Model.Suggest(ACatalog, AText, ACursor, AStart) do
    begin
      AddUnique(Result, mSeen, mItem.Text);
    end;
    if not AEvents.Model.SymbolPredicate(AText, ACursor, mSymbolStart, mPrefix, mPredicate) or
      (Length(mPrefix) < cSymbolMinChars) or not Assigned(AEvents.OnSymbols) then
    begin
      Exit;
    end;
    AStart := mSymbolStart;
    for mName in AEvents.OnSymbols(mPredicate, mPrefix) do
    begin
      if Length(Result) >= cMaxSymbols then
      begin
        Break;
      end;
      AddUnique(Result, mSeen, mName);
    end;
  finally
    mSeen.Free;
  end;
end;

procedure TAtlasQueryInput.PlaceSuggest;
var
  mPoint: TPoint;
  mRows: Integer;
begin
  mPoint := FSuggest.Parent.ScreenToClient(FEdit.ClientToScreen(Point(0, FEdit.Height)));
  mRows := Min(cSuggestRows, Max(1, FSuggest.Items.Count));
  FSuggest.SetBounds(mPoint.X, mPoint.Y, Min(FEdit.Width, ScaleValue(cSuggestWidth)),
    mRows * FSuggest.ItemHeight + ScaleValue(cSuggestPad));
end;

procedure TAtlasQueryInput.MoveSuggestion(ADelta: Integer);
begin
  FSuggest.ItemIndex := EnsureRange(FSuggest.ItemIndex + ADelta, 0, FSuggest.Items.Count - 1);
end;

procedure TAtlasQueryInput.EditChange(Sender: TObject);
begin
  if Assigned(FOnEdited) then
  begin
    FOnEdited(Self);
  end;
  if not FUpdating and FEdit.Focused then
  begin
    ShowSuggestions;
  end;
end;

procedure TAtlasQueryInput.EditKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_SPACE) and (ssCtrl in Shift) then
  begin
    ShowSuggestions;
    Key := 0;
  end
  else if not FSuggest.Visible then
  begin
    if (Key = VK_RETURN) and Assigned(FOnSubmit) then
    begin
      FOnSubmit(Self);
      Key := 0;
    end;
  end
  else
  begin
    case Key of
      VK_DOWN:
        MoveSuggestion(1);
      VK_UP:
        MoveSuggestion(-1);
      VK_RETURN, VK_TAB:
        AcceptSuggestion(FSuggest.ItemIndex);
      VK_ESCAPE:
        HideSuggest;
    else
      Exit;
    end;
    Key := 0;
  end;
end;

procedure TAtlasQueryInput.EditKeyPress(Sender: TObject; var Key: Char);
begin
  // Enter, Esc und Strg+Leer sind schon verarbeitet: kein Piepen, kein Leerzeichen.
  if (Key = #13) or (Key = #27) or ((Key = ' ') and (GetKeyState(VK_CONTROL) < 0)) then
  begin
    Key := #0;
  end;
end;

/// <summary>Fehlertext der Antwort: Meldung, Spalte und Vorschlag.</summary>
function ErrorText(const AAnswer: TAtlasQueryAnswer): string;
begin
  Result := AAnswer.Error;
  if AAnswer.ErrorColumn > 0 then
  begin
    Result := TAtlasQueryStrings.Fmt(TAtlasQueryTextId.QueryError, [AAnswer.ErrorColumn, AAnswer.Error]);
  end;
  if AAnswer.Suggestion <> '' then
  begin
    Result := Result + ' ' + TAtlasQueryStrings.Fmt(TAtlasQueryTextId.QuerySuggestion, [AAnswer.Suggestion]);
  end;
end;

procedure TAtlasQueryInput.EditExit(Sender: TObject);
begin
  // Ein Klick in die Vorschlagsliste nimmt den Fokus nicht (TabStop aus, OnClick übernimmt vorher).
  if not FSuggest.Focused then
  begin
    HideSuggest;
  end;
end;

procedure TAtlasQueryInput.SuggestClick(Sender: TObject);
begin
  AcceptSuggestion(FSuggest.ItemIndex);
  if FEdit.CanFocus and Showing then
  begin
    FEdit.SetFocus;
  end;
end;

procedure TAtlasQueryInput.ShowSuggestions;
var
  mName: string;
begin
  FSuggestions := CompletionNames(FCatalog, FEvents, FEdit.Text, FEdit.SelStart, FSuggestStart);
  if (Length(FSuggestions) = 0) or not CanFill(FSuggest) then
  begin
    HideSuggest;
    Exit;
  end;
  FSuggest.Items.BeginUpdate;
  try
    FSuggest.Items.Clear;
    for mName in FSuggestions do
    begin
      FSuggest.Items.Add(mName);
    end;
  finally
    FSuggest.Items.EndUpdate;
  end;
  FSuggest.ItemIndex := 0;
  PlaceSuggest;
  FSuggest.Visible := True;
  FSuggest.BringToFront;
end;

procedure TAtlasQueryInput.AcceptSuggestion(AIndex: Integer);
var
  mText, mWord: string;
  mCursor: Integer;
begin
  if (AIndex < 0) or (AIndex > High(FSuggestions)) then
  begin
    Exit;
  end;
  mWord := FSuggestions[AIndex];
  mText := FEdit.Text;
  mCursor := Min(FEdit.SelStart, Length(mText));
  FUpdating := True;
  try
    FEdit.Text := Copy(mText, 1, FSuggestStart) + mWord + ' ' + Copy(mText, mCursor + 1, MaxInt);
    FEdit.SelStart := FSuggestStart + Length(mWord) + 1;
    FEdit.SelLength := 0;
  finally
    FUpdating := False;
  end;
  HideSuggest;
end;

procedure TAtlasQueryInput.HideSuggest;
begin
  FSuggest.Visible := False;
end;

procedure TAtlasQueryInput.ReplaceText(const AText: string);
begin
  FUpdating := True;
  try
    FEdit.Text := AText;
    FEdit.SelStart := Length(FEdit.Text);
  finally
    FUpdating := False;
  end;
end;

procedure TAtlasQueryInput.ShowError(const AAnswer: TAtlasQueryAnswer; AHasAnswer: Boolean);
begin
  if not AHasAnswer or not AAnswer.Failed then
  begin
    FError.Visible := False;
    FError.Caption := '';
    Exit;
  end;
  FError.Caption := ErrorText(AAnswer);
  FError.Visible := True;
  // Schreibmarke an die Fehlerstelle, damit man gleich verbessern kann.
  if (AAnswer.ErrorColumn > 0) and (AAnswer.ErrorColumn <= Length(FEdit.Text) + 1) then
  begin
    FEdit.SelStart := AAnswer.ErrorColumn - 1;
    FEdit.SelLength := 0;
  end;
end;

{ TAtlasQueryResults }

constructor TAtlasQueryResults.Create(AParent: TWinControl; AEvents: TAtlasCodeQueryEvents);
begin
  inherited Create(AParent);
  FEvents := AEvents;
  FSortColumn := -1;
  Parent := AParent;
  Align := alClient;
  ViewStyle := vsReport;
  RowSelect := True;
  ReadOnly := True;
  HideSelection := False;
  OwnerData := True;
  ColumnClick := True;
  OnData := ListData;
end;

procedure TAtlasQueryResults.ColClick(Field: TListColumn);
begin
  inherited ColClick(Field);
  SortBy(Field.Index);
end;

procedure TAtlasQueryResults.DblClick;
begin
  inherited DblClick;
  OpenRow(ItemIndex);
end;

procedure TAtlasQueryResults.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  if Key = VK_RETURN then
  begin
    OpenRow(ItemIndex);
    Key := 0;
  end;
end;

procedure TAtlasQueryResults.FillColumns;
var
  mColumn: TListColumn;
  mIndex: Integer;
begin
  Columns.BeginUpdate;
  try
    Columns.Clear;
    if not FHasAnswer then
    begin
      Exit;
    end;
    for mIndex := 0 to High(FAnswer.Columns) do
    begin
      mColumn := Columns.Add;
      mColumn.Caption := FAnswer.Columns[mIndex];
      mColumn.Width := ScaleValue(cColumnWidth);
      if mIndex = 0 then
      begin
        mColumn.Width := ScaleValue(cFirstColumnWidth);
      end;
    end;
    mColumn := Columns.Add;
    mColumn.Caption := TAtlasQueryStrings.Text(TAtlasQueryTextId.QueryColumnFile);
    mColumn.Width := ScaleValue(cFileColumnWidth);
  finally
    Columns.EndUpdate;
  end;
end;

procedure TAtlasQueryResults.FillRows;
begin
  if not CanFill(Self) then
  begin
    Exit;
  end;
  Items.BeginUpdate;
  try
    Items.Count := 0;
    if FHasAnswer then
    begin
      Items.Count := Length(FAnswer.Rows);
    end;
  finally
    Items.EndUpdate;
  end;
  Invalidate;
end;

procedure TAtlasQueryResults.SetAnswer(const AAnswer: TAtlasQueryAnswer);
begin
  FAnswer := AAnswer;
  FHasAnswer := True;
  if (FSortColumn >= 0) and (FSortColumn <= High(FAnswer.Columns)) then
  begin
    SortAnswer;
  end
  else
  begin
    FSortColumn := -1;
  end;
  FillColumns;
  FillRows;
end;

procedure TAtlasQueryResults.ClearAnswer;
begin
  FAnswer := Default(TAtlasQueryAnswer);
  FHasAnswer := False;
  FillColumns;
  FillRows;
end;

function LocationText(const ARow: TAtlasQueryRow): string;
begin
  Result := ARow.Path;
  if Result = '' then
  begin
    Result := ARow.FileName;
  end;
  if ARow.Line > 0 then
  begin
    Result := Result + ':' + IntToStr(ARow.Line);
  end;
  if ARow.Inferred then
  begin
    Result := Result + ' · ' + TAtlasQueryStrings.Text(TAtlasQueryTextId.QueryInferred);
  end;
end;

procedure TAtlasQueryResults.ListData(Sender: TObject; Item: TListItem);
var
  mRow: TAtlasQueryRow;
  mIndex: Integer;
begin
  if not FHasAnswer or (Item.Index < 0) or (Item.Index > High(FAnswer.Rows)) then
  begin
    Exit;
  end;
  mRow := FAnswer.Rows[Item.Index];
  Item.Caption := '';
  if Length(mRow.Cells) > 0 then
  begin
    Item.Caption := mRow.Cells[0].Text;
  end;
  for mIndex := 1 to High(mRow.Cells) do
  begin
    Item.SubItems.Add(mRow.Cells[mIndex].Text);
  end;
  // Fehlen Zellen (kürzere Zeile), bleibt „Datei“ trotzdem in seiner Spalte.
  for mIndex := Max(1, Length(mRow.Cells)) to High(FAnswer.Columns) do
  begin
    Item.SubItems.Add('');
  end;
  Item.SubItems.Add(LocationText(mRow));
end;

procedure TAtlasQueryResults.SortBy(AColumn: Integer);
begin
  if not FHasAnswer then
  begin
    Exit;
  end;
  if (AColumn < 0) or (AColumn > High(FAnswer.Columns)) then
  begin
    // Spalte „Datei“: Reihenfolge nach Pfad, Zeile und Spalte.
    AColumn := -1;
  end;
  if AColumn = FSortColumn then
  begin
    FSortDescending := not FSortDescending;
  end
  else
  begin
    FSortColumn := AColumn;
    // Zahlen zuerst die größten, Text alphabetisch.
    FSortDescending := (AColumn >= 0) and (Length(FAnswer.Rows) > 0) and
      (AColumn <= High(FAnswer.Rows[0].Cells)) and FAnswer.Rows[0].Cells[AColumn].IsNumber;
  end;
  SortAnswer;
  FillRows;
  // Pfeil im Kopf wie bei den übrigen Listen (#3878); „Datei“ (-1) ist die Spalte hinter den Feldern.
  if FSortColumn >= 0 then
  begin
    MarkSorted(FSortColumn, FSortDescending);
  end
  else
  begin
    MarkSorted(Length(FAnswer.Columns), FSortDescending);
  end;
end;

procedure TAtlasQueryResults.OpenRow(AIndex: Integer);
var
  mRow: TAtlasQueryRow;
begin
  if not FHasAnswer or (AIndex < 0) or (AIndex > High(FAnswer.Rows)) then
  begin
    Exit;
  end;
  mRow := FAnswer.Rows[AIndex];
  if (mRow.FileName <> '') and Assigned(FEvents.OnOpenLocation) then
  begin
    FEvents.OnOpenLocation(mRow.FileName, Max(1, mRow.Line), Max(1, mRow.Character));
  end;
end;

procedure TAtlasQueryResults.SortAnswer;
begin
  if FEvents.Model <> nil then
  begin
    FEvents.Model.SortAnswer(FAnswer, FSortColumn, FSortDescending);
  end;
end;

function TAtlasQueryResults.CsvText: string;
begin
  Result := '';
  if FHasAnswer and (FEvents.Model <> nil) then
  begin
    Result := FEvents.Model.AnswerCsv(FAnswer);
  end;
end;

function TAtlasQueryResults.RowText: TArray<string>;
var
  mRow: TAtlasQueryRow;
  mCells: TArray<string>;
  mCell: TAtlasQueryCell;
begin
  Result := nil;
  if not FHasAnswer then
  begin
    Exit;
  end;
  for mRow in FAnswer.Rows do
  begin
    mCells := nil;
    for mCell in mRow.Cells do
    begin
      mCells := mCells + [mCell.Text];
    end;
    mCells := mCells + [LocationText(mRow)];
    Result := Result + [string.Join(' | ', mCells)];
  end;
end;

end.
