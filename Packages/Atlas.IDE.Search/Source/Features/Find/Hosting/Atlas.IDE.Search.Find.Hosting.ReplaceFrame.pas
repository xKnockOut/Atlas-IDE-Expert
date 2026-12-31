/// <summary>Inhalt des Fensters „Atlas-Suche: Ersetzen“: Treffer über Dateien mit Häkchen.</summary>
/// <remarks>
/// Inhalt des Fensters „Atlas-Suche: Ersetzen“ (#893), reine VCL: die Treffer
/// einer Suche über Dateien mit Häkchen zum Ersetzen. Oben Kopfzeile (Suche,
/// Ersatz, Anzahl), darunter eine Zeile mit Hinweis (etwa „12 Ersetzungen in
/// 3 Dateien“ oder übersprungene Dateien) und rechts dem Knopf „Ausgewählte
/// ersetzen“. Knopf und Hinweis stehen in einer eigenen Zeile, deren Höhe aus
/// dem Knopf folgt: Die VCL richtet alTop vor alRight aus, neben zwei
/// Beschriftungen mit alTop blieben dem Knopf sonst nur wenige Pixel. Darunter die
/// Liste aus IAtlasReplaceList.Rows: je Datei eine Kopfzeile, darunter ihre
/// Treffer mit Zeile, Zeilentext und der Vorschau „vorher → nachher“
/// (ohne Regex ist „nachher“ der Ersatz selbst). Die erste Spalte ist das Häkchen (☑/☐): Klick darauf oder
/// Leertaste schaltet um, das Häkchen einer Datei gilt für alle ihre Treffer.
/// Doppelklick bzw. Enter auf einem Treffer meldet OnOpen (Sprung in den
/// Editor). Die Liste ist virtuell (OwnerData) und braucht kein Fenster zum
/// Füllen. Das Modell gehört dem Aufrufer (Atlas.IDE.Search.Find.Hosting.ReplaceWindow).
/// Die DFM ist leer, weil TCustomFrame.Create für abgeleitete Frames eine
/// Ressource verlangt; aufgebaut wird im Code.</remarks>
unit Atlas.IDE.Search.Find.Hosting.ReplaceFrame;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Forms,
  Atlas.Text.TestSeam,
  Atlas.IDE.Search.Find.Contract;

type
  TAtlasReplaceOpen = reference to procedure(const AFileName: string; ALine, ACharacter: Integer);

  TAtlasSearchReplaceFrame = class(TFrame)
  private
    FTitle: TLabel;
    FBar: TPanel;
    FReplace: TButton;
    FNotice: TLabel;
    FList: TListView;
    FModel: IAtlasReplaceList;
    FRows: TArray<TAtlasReplaceRow>;
    FOnReplace: TProc;
    FOnOpen: TAtlasReplaceOpen;
    /// <summary>Füllt eine Zeile der virtuellen Liste: Häkchen, Datei bzw. Zeile und Text.</summary>
    procedure ListData(Sender: TObject; Item: TListItem);
    /// <summary>Klick in die Häkchen-Spalte schaltet die Zeile um.</summary>
    procedure ListMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    /// <summary>Doppelklick öffnet die gewählte Zeile im Editor.</summary>
    procedure ListDblClick(Sender: TObject);
    /// <summary>Leertaste schaltet die gewählte Zeile um, Enter öffnet sie.</summary>
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Klick auf „Ausgewählte ersetzen“: meldet OnReplace.</summary>
    procedure ReplaceClick(Sender: TObject);
    /// <summary>Schaltet das Häkchen der Zeile AIndex um; bei einer Datei alle ihre Treffer.</summary>
    procedure Toggle(AIndex: Integer);
    /// <summary>Öffnet die Zeile AIndex über OnOpen; eine Datei mit ihrem ersten Treffer.</summary>
    procedure Open(AIndex: Integer);
    /// <summary>Setzt die Kopfzeile aus Suche, Ersatz und Anzahl und gibt den Knopf frei.</summary>
    procedure UpdateTitle;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Modell zeigen (nil = leer); nach jeder Änderung am Modell erneut aufrufen.</summary>
    procedure SetModel(AModel: IAtlasReplaceList);
    /// <summary>Zeigt AText als Hinweis über der Liste.</summary>
    procedure SetNotice(const AText: string);
    /// <summary>Zeile umschalten wie ein Klick auf das Häkchen (für Tests).</summary>
    [TestSeam]
    procedure ToggleRow(AIndex: Integer);
    /// <summary>Zeilen der Liste: Dateien und ihre Treffer.</summary>
    property Rows: TArray<TAtlasReplaceRow> read FRows;
    /// <summary>Liste der Treffer.</summary>
    property List: TListView read FList;
    /// <summary>Knopf „Ausgewählte ersetzen“.</summary>
    property ReplaceButton: TButton read FReplace;
    /// <summary>Kopfzeile mit Suche, Ersatz und Anzahl.</summary>
    property Title: TLabel read FTitle;
    /// <summary>Hinweiszeile.</summary>
    property Notice: TLabel read FNotice;
    /// <summary>„Ausgewählte ersetzen“.</summary>
    property OnReplace: TProc read FOnReplace write FOnReplace;
    /// <summary>Wird ausgelöst, wenn eine Zeile geöffnet werden soll.</summary>
    property OnOpen: TAtlasReplaceOpen read FOnOpen write FOnOpen;
  end;

implementation

uses
  Atlas.Vcl.Controls.ListView,
  Winapi.Windows,
  Vcl.Graphics,
  Atlas.IDE.Search.Find.Hosting.Texts;

{$R *.dfm}

const
  cCheckOn = '☑';
  cCheckOff = '☐';
  cCheckWidth = 32;
  cReplaceWidth = 170;
  // Spalten Stelle, Text und Vorschau (logische Pixel).
  cPlaceWidth = 220;
  cTextWidth = 360;
  cPreviewWidth = 300;

{ TAtlasSearchReplaceFrame }

constructor TAtlasSearchReplaceFrame.Create(AOwner: TComponent);
var
  mColumn: TListColumn;
begin
  inherited Create(AOwner);
  FTitle := TLabel.Create(Self);
  FTitle.Parent := Self;
  FTitle.Align := alTop;
  FTitle.AlignWithMargins := True;
  FTitle.ShowAccelChar := False;
  FTitle.Font.Style := [fsBold];

  // Eigene Zeile für Hinweis und Knopf, unter der Kopfzeile.
  FBar := TPanel.Create(Self);
  FBar.Parent := Self;
  FBar.Align := alTop;
  FBar.Top := FTitle.Top + FTitle.Height + 1;
  FBar.BevelOuter := bvNone;
  FBar.ShowCaption := False;

  FReplace := TButton.Create(Self);
  FReplace.Parent := FBar;
  FReplace.Align := alRight;
  FReplace.AlignWithMargins := True;
  FReplace.Width := FReplace.ScaleValue(cReplaceWidth);
  FReplace.Caption := TAtlasFindStrings.Text(TAtlasFindTextId.SearchReplaceSelectedButton);
  FReplace.OnClick := ReplaceClick;
  // Höhe aus dem Knopf: ChangeScale skaliert beide gleich.
  FBar.Height := FReplace.Height + FReplace.Margins.Top + FReplace.Margins.Bottom;

  FNotice := TLabel.Create(Self);
  FNotice.Parent := FBar;
  FNotice.Align := alClient;
  FNotice.AlignWithMargins := True;
  FNotice.Layout := tlCenter;
  FNotice.ShowAccelChar := False;

  FList := TAtlasListView.Create(Self);
  FList.Parent := Self;
  FList.Align := alClient;
  FList.AlignWithMargins := True;
  FList.ViewStyle := vsReport;
  FList.OwnerData := True;
  FList.RowSelect := True;
  FList.HideSelection := False;
  FList.ReadOnly := True;
  FList.OnData := ListData;
  FList.OnMouseDown := ListMouseDown;
  FList.OnDblClick := ListDblClick;
  FList.OnKeyDown := ListKeyDown;
  mColumn := FList.Columns.Add;
  mColumn.Caption := '';
  mColumn.Width := FList.ScaleValue(cCheckWidth);
  mColumn := FList.Columns.Add;
  mColumn.Caption := TAtlasFindStrings.Text(TAtlasFindTextId.SearchReplaceColumnPlace);
  mColumn.Width := FList.ScaleValue(cPlaceWidth);
  mColumn := FList.Columns.Add;
  mColumn.Caption := TAtlasFindStrings.Text(TAtlasFindTextId.SearchReplaceColumnText);
  mColumn.Width := FList.ScaleValue(cTextWidth);
  mColumn := FList.Columns.Add;
  mColumn.Caption := TAtlasFindStrings.Text(TAtlasFindTextId.SearchReplaceColumnPreview);
  mColumn.Width := FList.ScaleValue(cPreviewWidth);
  UpdateTitle;
end;

procedure TAtlasSearchReplaceFrame.ListData(Sender: TObject; Item: TListItem);
var
  mRow: TAtlasReplaceRow;
  mCheck: string;
begin
  if (Item.Index < 0) or (Item.Index > High(FRows)) then
  begin
    Exit;
  end;
  mRow := FRows[Item.Index];
  mCheck := cCheckOff;
  if mRow.Checked then
  begin
    mCheck := cCheckOn;
  end;
  if mRow.Kind = TAtlasReplaceRowKind.FileRow then
  begin
    Item.Caption := mCheck;
    Item.SubItems.Add(mRow.Text);
    Item.SubItems.Add(ExtractFileDir(mRow.FileName));
    Item.SubItems.Add('');
  end
  else
  begin
    // Treffer eingerückt unter ihrer Datei.
    Item.Caption := '   ' + mCheck;
    Item.SubItems.Add('   ' + TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchReplaceLine, [mRow.Line]));
    Item.SubItems.Add(mRow.Text);
    Item.SubItems.Add(mRow.Preview);
  end;
end;

procedure TAtlasSearchReplaceFrame.ListMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
var
  mItem: TListItem;
begin
  if (Button <> mbLeft) or (X >= FList.Columns[0].Width) or (ssDouble in Shift) then
  begin
    Exit;
  end;
  mItem := FList.GetItemAt(X, Y);
  if mItem <> nil then
  begin
    Toggle(mItem.Index);
  end;
end;

procedure TAtlasSearchReplaceFrame.ListDblClick(Sender: TObject);
begin
  if FList.Selected <> nil then
  begin
    Open(FList.Selected.Index);
  end;
end;

procedure TAtlasSearchReplaceFrame.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if FList.Selected = nil then
  begin
    Exit;
  end;
  case Key of
    VK_SPACE:
      begin
        Key := 0;
        Toggle(FList.Selected.Index);
      end;
    VK_RETURN:
      begin
        Key := 0;
        Open(FList.Selected.Index);
      end;
  end;
end;

procedure TAtlasSearchReplaceFrame.ReplaceClick(Sender: TObject);
begin
  if Assigned(FOnReplace) then
  begin
    FOnReplace();
  end;
end;

procedure TAtlasSearchReplaceFrame.Toggle(AIndex: Integer);
var
  mRow: TAtlasReplaceRow;
begin
  if (FModel = nil) or (AIndex < 0) or (AIndex > High(FRows)) then
  begin
    Exit;
  end;
  mRow := FRows[AIndex];
  if mRow.Kind = TAtlasReplaceRowKind.FileRow then
  begin
    FModel.SetFileChecked(mRow.FileIndex, not mRow.Checked);
  end
  else
  begin
    FModel.SetHitChecked(mRow.FileIndex, mRow.HitIndex, not mRow.Checked);
  end;
  // Zeilen neu aus dem Modell: Die Kopfzeile folgt ihren Treffern und umgekehrt.
  FRows := FModel.Rows;
  FList.Invalidate;
  UpdateTitle;
end;

procedure TAtlasSearchReplaceFrame.Open(AIndex: Integer);
var
  mRow: TAtlasReplaceRow;
  mHit: Integer;
begin
  if (FModel = nil) or (AIndex < 0) or (AIndex > High(FRows)) or not Assigned(FOnOpen) then
  begin
    Exit;
  end;
  mRow := FRows[AIndex];
  mHit := mRow.HitIndex;
  if mHit < 0 then
  begin
    mHit := 0;
  end;
  if (mRow.FileIndex > High(FModel.Results)) or (mHit > High(FModel.Results[mRow.FileIndex].Hits)) then
  begin
    Exit;
  end;
  FOnOpen(mRow.FileName, FModel.Results[mRow.FileIndex].Hits[mHit].Line,
    FModel.Results[mRow.FileIndex].Hits[mHit].Character);
end;

procedure TAtlasSearchReplaceFrame.UpdateTitle;
var
  mFiles: Integer;
begin
  if FModel = nil then
  begin
    FTitle.Caption := TAtlasFindStrings.Text(TAtlasFindTextId.SearchReplaceEmpty);
    FReplace.Enabled := False;
    Exit;
  end;
  mFiles := Length(FModel.Results);
  FTitle.Caption := TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchReplaceListTitle,
    [FModel.Query.Text, FModel.Replace,
    FModel.CheckedCount, FModel.HitCount, mFiles]);
  FReplace.Enabled := FModel.CheckedCount > 0;
end;

procedure TAtlasSearchReplaceFrame.SetModel(AModel: IAtlasReplaceList);
begin
  FModel := AModel;
  FRows := nil;
  if FModel <> nil then
  begin
    FRows := FModel.Rows;
  end;
  FList.Items.Count := Length(FRows);
  FList.Invalidate;
  UpdateTitle;
end;

procedure TAtlasSearchReplaceFrame.SetNotice(const AText: string);
begin
  FNotice.Caption := AText;
end;

procedure TAtlasSearchReplaceFrame.ToggleRow(AIndex: Integer);
begin
  Toggle(AIndex);
end;

end.
