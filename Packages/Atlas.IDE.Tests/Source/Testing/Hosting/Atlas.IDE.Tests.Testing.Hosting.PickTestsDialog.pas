/// <summary>Fenster „Tests wählen“: Tests nach Namen suchen und mehrere ankreuzen.</summary>
/// <remarks>
/// Fenster „Tests wählen“ (#2644), ohne Open Tools API:
///   Tests wählen
///   Beim Laden ohne Datei erscheint eine Meldung
///   [Test suchen (Unit, Klasse, Methode)                    ]
///   Test                          | Letzter Stand  | Unit
///   [x] TLadenTests.OhneDatei     | bestanden      | Laden.Tests
///   [ ] TLadenTests.MitDatei      | fehlgeschlagen | Laden.Tests
///   1 gewählt · 214 Tests                       [Übernehmen] [Abbrechen]
/// Die Liste zeigt höchstens cMaxRows Zeilen; der Hinweis nennt dann die Zahl aller Treffer. Suche und Auswahl rechnet
/// Atlas.IDE.Tests.Testing.Contract.PickTests: Wer weitersucht, behält seine Kreuze. Fehlen die Zeilen noch, holt
/// sie ein Zeitgeber, bis dahin sagt es der Hinweis; Suchen und Abbrechen gehen schon.</remarks>
unit Atlas.IDE.Tests.Testing.Hosting.PickTestsDialog;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Atlas.Text.TestSeam,
  Atlas.IDE.Tests.Testing.Contract.PickTests,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Forms.Dialog;

type
  /// <summary>Auswahl mehrerer Tests nach Namen.</summary>
  TAtlasTestsPickDialog = class(TAtlasDialog)
  public const
    /// <summary>Innenbreite des Dialogs, logische Pixel.</summary>
    cDialogWidth = 680;
    /// <summary>Höhe der Liste, logische Pixel.</summary>
    cListHeight = 320;
    /// <summary>Höhe der Zeile mit dem Zweck der Auswahl, logische Pixel.</summary>
    cCaptionHeight = 20;
    /// <summary>Höhe der Zeile mit dem Suchfeld, logische Pixel.</summary>
    cSearchHeight = 24;
    /// <summary>Höhe des Hinweises unter der Liste, logische Pixel.</summary>
    cNoteHeight = 20;
    /// <summary>Mindestbreite der Spalte „Test“, logische Pixel.</summary>
    cTestWidth = 300;
    /// <summary>Breite der Spalte „Letzter Stand“, logische Pixel.</summary>
    cStateWidth = 110;
    /// <summary>Breite der Spalte „Unit“, logische Pixel.</summary>
    cUnitWidth = 220;
    /// <summary>So viele Zeilen zeigt die Liste höchstens.</summary>
    cMaxRows = 500;
    /// <summary>Abstand, in dem das Fenster nach fehlenden Zeilen fragt, Millisekunden.</summary>
    cLoadMs = 100;
  private
    FPick: TAtlasTestPickList;
    /// <summary>Indizes in FPick.Rows der gezeigten Zeilen.</summary>
    FShown: TArray<Integer>;
    /// <summary>Zahl der Tests zum Suchtext, auch der nicht gezeigten.</summary>
    FTotal: Integer;
    FSearch: TEdit;
    FList: TAtlasListView;
    FNote: TAtlasNoteLabel;
    /// <summary>Die Liste wird gerade gefüllt: Kreuze sind keine Wahl des Benutzers.</summary>
    FFilling: Boolean;
    /// <summary>Fragt nach fehlenden Zeilen; nil, wenn von Anfang an alle da sind.</summary>
    FLoadTimer: TTimer;
    /// <summary>Takt von FLoadTimer: Poll unter der Sicherung.</summary>
    procedure LoadTick(Sender: TObject);
    /// <summary>Zeile mit dem Zweck ACaption und Suchfeld anlegen.</summary>
    procedure BuildSearch(const ACaption: string);
    /// <summary>Liste mit ihren Spalten anlegen.</summary>
    procedure BuildList;
    /// <summary>Hinweis unter der Liste nach Auswahl und Treffern setzen.</summary>
    procedure ShowCount;
    /// <summary>Suchtext geändert: Liste neu füllen.</summary>
    procedure SearchChange(Sender: TObject);
    /// <summary>Pfeil nach unten im Suchfeld geht in die Liste.</summary>
    procedure SearchKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Kreuz gesetzt oder entfernt.</summary>
    procedure ListItemChecked(Sender: TObject; AItem: TListItem);
  protected
    /// <summary>Liste füllen, sobald sie ein Fenster hat.</summary>
    procedure DoShow; override;
  public
    /// <summary>Dialog für die Auswahl APick.</summary>
    constructor CreateDialog(AOwner: TComponent; const APick: TAtlasTestPickList);
    /// <summary>Zeilen zum Suchtext eintragen (auch für Tests).</summary>
    procedure Fill;
    /// <summary>Fehlende Zeilen holen (auch für Tests): sind sie da, eintragen; gibt es keine, schließen; sonst fragt
    /// der Zeitgeber wieder.</summary>
    procedure Poll;
    /// <summary>Modal zeigen; True mit „Übernehmen“, APick.Chosen ist dann die Wahl. APick.Rows und Load sind danach
    /// der Stand des Fensters.</summary>
    class function Execute(var APick: TAtlasTestPickList): Boolean; static;
    /// <summary>Suchfeld (für Tests).</summary>
    [TestSeam]
    property Search: TEdit read FSearch;
    /// <summary>Liste der Tests (für Tests).</summary>
    [TestSeam]
    property List: TAtlasListView read FList;
    /// <summary>Hinweis unter der Liste (für Tests).</summary>
    [TestSeam]
    property Note: TAtlasNoteLabel read FNote;
    /// <summary>Stand der Auswahl.</summary>
    property Pick: TAtlasTestPickList read FPick;
  end;

implementation

uses
  Winapi.Windows,
  System.UITypes,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Style.Signal,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Tests.Testing.Hosting.Texts;

{ TAtlasTestsPickDialog }

constructor TAtlasTestsPickDialog.CreateDialog(AOwner: TComponent; const APick: TAtlasTestPickList);
var
  mButtons: TAtlasButtonRow;
begin
  inherited CreateDialog(AOwner, TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsPickTitle), cDialogWidth);
  FPick := APick;
  BuildSearch(APick.Caption);
  BuildList;
  FNote := AddNote(cNoteHeight);
  mButtons := AddButtonRow;
  mButtons.AddButton(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsCaseTableApply),
    TAtlasButtonKind.Default).ModalResult := mrOk;
  mButtons.AddButton(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ListDialogCancel),
    TAtlasButtonKind.Cancel);
  ActiveControl := FSearch;
  FitHeight;
  AllowResize(FList.Parent);
  if Assigned(FPick.Load) then
  begin
    FLoadTimer := TTimer.Create(Self);
    FLoadTimer.Interval := cLoadMs;
    FLoadTimer.OnTimer := LoadTick;
    FLoadTimer.Enabled := True;
  end;
end;

procedure TAtlasTestsPickDialog.LoadTick(Sender: TObject);
begin
  // Erst aus, dann fragen: Dauert die Antwort, stauen sich keine Takte, und ein Fehler wiederholt sich nicht.
  FLoadTimer.Enabled := False;
  TAtlasGuard.Run(TAtlasFeature.Build, Poll);
end;

procedure TAtlasTestsPickDialog.Poll;
var
  mRows: TArray<TAtlasTestPickRow>;
begin
  if not Assigned(FPick.Load) then
  begin
    Exit;
  end;
  if not FPick.Load(mRows) then
  begin
    FLoadTimer.Enabled := True;
    Exit;
  end;
  FLoadTimer.Enabled := False;
  FPick.Load := nil;
  FPick.Rows := mRows;
  Fill;
  if FPick.Rows = nil then
  begin
    ModalResult := mrCancel;
  end;
end;

procedure TAtlasTestsPickDialog.BuildSearch(const ACaption: string);
var
  mLabel: TLabel;
begin
  if ACaption <> '' then
  begin
    mLabel := AddLabel(AddRow(cCaptionHeight), ACaption);
    mLabel.AutoSize := False;
    mLabel.ShowAccelChar := False;
    mLabel.EllipsisPosition := epEndEllipsis;
    mLabel.Align := alClient;
    mLabel.Hint := ACaption;
    mLabel.ShowHint := True;
  end;
  FSearch := TEdit.Create(Self);
  FSearch.Parent := AddRow(cSearchHeight);
  FSearch.Align := alClient;
  FSearch.TextHint := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsPickSearchHint);
  FSearch.OnChange := SearchChange;
  FSearch.OnKeyDown := SearchKeyDown;
end;

procedure TAtlasTestsPickDialog.BuildList;
begin
  FList := TAtlasListView.Create(Self);
  FList.Sortable := True;
  FList.Parent := AddRow(cListHeight);
  FList.Align := alClient;
  FList.Checkboxes := True;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.AddColumn(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsSlowestTest), cTestWidth);
  FList.AddColumn(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsPickState), cStateWidth);
  FList.AddColumn(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TestsPickUnit), cUnitWidth);
  FList.FillColumn(0, cTestWidth);
  FList.OnItemChecked := ListItemChecked;
end;

procedure TAtlasTestsPickDialog.DoShow;
begin
  inherited DoShow;
  Fill;
end;

procedure TAtlasTestsPickDialog.Fill;
const
  cStates: array[TAtlasNamedTestState] of TAtlasTestsHostingTextId = (TAtlasTestsHostingTextId.ListsStateNotRun,
    TAtlasTestsHostingTextId.TestsPickPassed, TAtlasTestsHostingTextId.TestsPickFailed);
var
  mIndex: Integer;
  mItem: TListItem;
begin
  FShown := FPick.Shown(FSearch.Text, cMaxRows, FTotal);
  FFilling := True;
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mIndex in FShown do
    begin
      mItem := FList.Items.Add;
      mItem.Caption := FPick.Rows[mIndex].Test;
      mItem.SubItems.Add(TAtlasTestsHostingTexts.Text(cStates[FPick.Rows[mIndex].State]));
      mItem.SubItems.Add(FPick.Rows[mIndex].UnitName);
      mItem.Checked := FPick.IsChosen(FPick.Rows[mIndex].FullName);
    end;
  finally
    FList.Items.EndUpdate;
    FFilling := False;
    FList.Resort;
  end;
  FList.FitColumns;
  ShowCount;
end;

procedure TAtlasTestsPickDialog.ShowCount;
begin
  if Assigned(FPick.Load) then
  begin
    FNote.ShowNote(TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.TestsPickLoading,
      [Integer(Length(FPick.Chosen))]), TAtlasSignalKind.Info);
  end
  else if FTotal > Length(FShown) then
  begin
    FNote.ShowNote(TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.TestsPickMore,
      [Integer(Length(FPick.Chosen)), Integer(Length(FShown)), FTotal]), TAtlasSignalKind.Info);
  end
  else
  begin
    FNote.ShowNote(TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.TestsPickCount,
      [Integer(Length(FPick.Chosen)), FTotal]), TAtlasSignalKind.Info);
  end;
end;

procedure TAtlasTestsPickDialog.SearchChange(Sender: TObject);
begin
  Fill;
end;

procedure TAtlasTestsPickDialog.SearchKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_DOWN) and (FList.Items.Count > 0) then
  begin
    Key := 0;
    FList.SetFocus;
    FList.SelectRow(0);
  end;
end;

procedure TAtlasTestsPickDialog.ListItemChecked(Sender: TObject; AItem: TListItem);
var
  mRow: Integer;
begin
  mRow := FList.RowOf(AItem);
  if FFilling or (mRow < 0) or (mRow > High(FShown)) then
  begin
    Exit;
  end;
  FPick.Choose(FPick.Rows[FShown[mRow]].FullName, AItem.Checked);
  ShowCount;
end;

class function TAtlasTestsPickDialog.Execute(var APick: TAtlasTestPickList): Boolean;
var
  mDialog: TAtlasTestsPickDialog;
begin
  mDialog := TAtlasTestsPickDialog.CreateDialog(nil, APick);
  try
    Result := mDialog.ShowModal = mrOk;
    APick.Rows := mDialog.Pick.Rows;
    APick.Load := mDialog.Pick.Load;
    if Result then
    begin
      APick.Chosen := mDialog.Pick.Chosen;
    end;
  finally
    mDialog.Free;
  end;
end;

end.
