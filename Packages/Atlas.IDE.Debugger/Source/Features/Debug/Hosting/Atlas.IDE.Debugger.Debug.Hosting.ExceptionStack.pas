/// <summary>Aufrufstapel des gewählten Eintrags im Seitenfenster „Exception-Verlauf“.</summary>
/// <remarks>
/// Aufrufstapel des gewählten Eintrags im Seitenfenster „Exception-Verlauf“
/// (#517, #578), reine VCL: Liste mit Rahmen und Ort, darüber ein Teiler. Mit
/// JustMyCode sind Bibliotheksrahmen grau, zwei und mehr in Folge stehen als
/// „… n Bibliotheksrahmen“ (Doppelklick oder Enter klappt auf); Doppelklick
/// oder Enter auf einem Rahmen mit Quelltext springt (OnOpenFrame).
/// TAtlasDebugExceptionsFrame legt den Stapel an und zeigt ihn mit ShowFor.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ExceptionStack;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Hosting.Logic;

type
  TAtlasDebugExceptionStack = class(TComponent)
  private
    FDebug: TAtlasDebugLogic;
    FList: TListView;
    FSplitter: TSplitter;
    FFrames: TAtlasDebugFrames;
    FRows: TAtlasDebugStackRows;
    /// <summary>Aufgeklappte Gruppen (Startindex) des gezeigten Stapels; neu bei anderem Eintrag.</summary>
    FExpanded: TArray<Integer>;
    FKey: string;
    FJustMyCode: Boolean;
    FOnOpenFrame: TProc<TAtlasDebugFrame>;
    /// <summary>Füllt die Liste mit den Rahmen, Bibliotheksrahmen zusammengefasst.</summary>
    procedure Fill;
    /// <summary>Schaltet „nur eigener Code“ und füllt neu.</summary>
    procedure SetJustMyCode(AValue: Boolean);
    /// <summary>Ist die Zeile zu AItem ein Bibliotheksrahmen?</summary>
    function RowFaded(AItem: TListItem): Boolean;
    /// <summary>Doppelklick öffnet die Zeile.</summary>
    procedure ListDblClick(Sender: TObject);
    /// <summary>Passt die Breite der ersten Spalte an die Liste an.</summary>
    procedure ListResize(Sender: TObject);
    /// <summary>Enter öffnet die Zeile.</summary>
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Zeichnet eine Zeile, Bibliotheksrahmen grau.</summary>
    procedure ListCustomDrawItem(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState;
      var DefaultDraw: Boolean);
    /// <summary>Zeichnet eine Teilzelle, Bibliotheksrahmen grau.</summary>
    procedure ListCustomDrawSubItem(Sender: TCustomListView; Item: TListItem; SubItem: Integer;
      State: TCustomDrawState; var DefaultDraw: Boolean);
  public
    /// <summary>Liste und Teiler unten in AParent (nach der Summe, vor der Liste der Exceptions anlegen).</summary>
    constructor CreateIn(AParent: TWinControl);
    /// <summary>Stapel AFrames des Eintrags AKey zeigen ('' ohne Auswahl); anderer Eintrag: Gruppen zu.</summary>
    procedure ShowFor(const AKey: string; const AFrames: TAtlasDebugFrames);
    /// <summary>Liste und Teiler zeigen bzw. verstecken.</summary>
    procedure SetShown(AValue: Boolean);
    /// <summary>Stapelzeile ausführen: Gruppe aufklappen bzw. zum Rahmen springen (OnOpenFrame).</summary>
    procedure OpenRow(AIndex: Integer);
    /// <summary>Text einer Stapelzeile: Kopf bzw. „… n Bibliotheksrahmen“ und Ort.</summary>
    class function Cells(const AFrames: TAtlasDebugFrames; const ARow: TAtlasDebugStackRow): TArray<string>;
      static;
    /// <summary>Liste der Rahmen.</summary>
    property List: TListView read FList;
    /// <summary>Angezeigte Zeilen.</summary>
    property Rows: TAtlasDebugStackRows read FRows;
    /// <summary>Bibliotheksrahmen abgeschwächt und zusammengefasst (debug.justMyCode, #578).</summary>
    property JustMyCode: Boolean read FJustMyCode write SetJustMyCode;
    /// <summary>Rahmen mit Quelltext öffnen.</summary>
    property OnOpenFrame: TProc<TAtlasDebugFrame> read FOnOpenFrame write FOnOpenFrame;
    /// <summary>Dienste des Debuggers; der Frame setzt sie, sobald er sie hat.</summary>
    property Debug: TAtlasDebugLogic read FDebug write FDebug;
  end;

implementation

uses
  Atlas.Vcl.Controls.SplitPane,
  Winapi.Windows,
  Vcl.Themes,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionsTexts,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Theme.Service;

/// <summary>Farbe AColor im Stil von AList, nicht im globalen: Die IDE themt ihre Fenster je Formular.</summary>
{ TAtlasDebugExceptionStack }

constructor TAtlasDebugExceptionStack.CreateIn(AParent: TWinControl);
const
  // Spaltenbreiten, Höhe der Liste und kleinste Höhe am Teiler bei 96 dpi.
  cFrameWidth = 330;
  cLocationWidth = 170;
  cListHeight = 140;
  cSplitterMinSize = 40;
begin
  inherited Create(AParent);
  FList := TAtlasListView.Create(Self);
  FList.Parent := AParent;
  FList.Align := alBottom;
  FList.AlignWithMargins := True;
  FList.Height := MulDiv(cListHeight, AParent.CurrentPPI, 96);
  FList.ViewStyle := vsReport;
  FList.RowSelect := True;
  FList.HideSelection := False;
  FList.ReadOnly := True;
  FList.MultiSelect := False;
  FList.ColumnClick := False;
  TAtlasListView.AddColumnTo(FList,
    TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugExceptionsStackCaption), cFrameWidth);
  TAtlasListView.AddColumnTo(FList,
    TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugExceptionsColumnLocation), cLocationWidth);
  FList.OnDblClick := ListDblClick;
  FList.OnKeyDown := ListKeyDown;
  FList.OnCustomDrawItem := ListCustomDrawItem;
  FList.OnCustomDrawSubItem := ListCustomDrawSubItem;
  FList.OnResize := ListResize;

  FSplitter := TAtlasSplitPane.Place(Self, AParent, FList, alBottom, cSplitterMinSize);
end;

procedure TAtlasDebugExceptionStack.ListResize(Sender: TObject);
const
  cMinFrame = 120;
var
  mFree: Integer;
begin
  // Routinen-Spalte füllt die Breite: schmal keine waagrechte Leiste.
  if not FList.HandleAllocated or (FList.Columns.Count < 2) then
  begin
    Exit;
  end;
  mFree := FList.ClientWidth - FList.Columns[1].Width;
  if mFree < MulDiv(cMinFrame, FList.CurrentPPI, 96) then
  begin
    mFree := MulDiv(cMinFrame, FList.CurrentPPI, 96);
  end;
  FList.Columns[0].Width := mFree;
end;

procedure TAtlasDebugExceptionStack.SetJustMyCode(AValue: Boolean);
begin
  if FJustMyCode = AValue then
  begin
    Exit;
  end;
  FJustMyCode := AValue;
  FExpanded := nil;
  Fill;
end;

procedure TAtlasDebugExceptionStack.Fill;
var
  mRow: TAtlasDebugStackRow;
  mTexts: TArray<string>;
  mItem: TListItem;
begin
  // Der Frame füllt erneut, sobald er die Dienste hat.
  if FDebug = nil then
  begin
    Exit;
  end;
  FRows := FDebug.CallStackLogic.OwnRows(FFrames, FJustMyCode, FExpanded);
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mRow in FRows do
    begin
      mTexts := Cells(FFrames, mRow);
      mItem := FList.Items.Add;
      mItem.Caption := mTexts[0];
      mItem.SubItems.Add(mTexts[1]);
    end;
    if (FRows = nil) and (FKey <> '') then
    begin
      FList.Items.Add.Caption := TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugExceptionsStackEmpty);
    end;
  finally
    FList.Items.EndUpdate;
  end;
end;

function TAtlasDebugExceptionStack.RowFaded(AItem: TListItem): Boolean;
begin
  Result := (AItem <> nil) and (AItem.Index <= High(FRows)) and FRows[AItem.Index].Faded;
end;

procedure TAtlasDebugExceptionStack.ListDblClick(Sender: TObject);
begin
  if FList.Selected <> nil then
  begin
    OpenRow(FList.Selected.Index);
  end;
end;

procedure TAtlasDebugExceptionStack.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_RETURN) and (FList.Selected <> nil) then
  begin
    OpenRow(FList.Selected.Index);
    Key := 0;
  end;
end;

procedure TAtlasDebugExceptionStack.ListCustomDrawItem(Sender: TCustomListView; Item: TListItem;
  State: TCustomDrawState; var DefaultDraw: Boolean);
begin
  DefaultDraw := True;
  TAtlasUiTheme.RowColors(Sender.Canvas, FList, Item.Selected, RowFaded(Item));
end;

procedure TAtlasDebugExceptionStack.ListCustomDrawSubItem(Sender: TCustomListView; Item: TListItem;
  SubItem: Integer; State: TCustomDrawState; var DefaultDraw: Boolean);
begin
  DefaultDraw := True;
  TAtlasUiTheme.RowColors(Sender.Canvas, FList, Item.Selected, RowFaded(Item));
end;

procedure TAtlasDebugExceptionStack.ShowFor(const AKey: string; const AFrames: TAtlasDebugFrames);
begin
  if (AKey = '') or (AKey <> FKey) then
  begin
    FExpanded := nil;
  end;
  FKey := AKey;
  FFrames := AFrames;
  Fill;
end;

procedure TAtlasDebugExceptionStack.SetShown(AValue: Boolean);
begin
  FList.Visible := AValue;
  FSplitter.Visible := AValue;
end;

procedure TAtlasDebugExceptionStack.OpenRow(AIndex: Integer);
var
  mRow: TAtlasDebugStackRow;
begin
  if (AIndex < 0) or (AIndex > High(FRows)) then
  begin
    Exit;
  end;
  mRow := FRows[AIndex];
  if mRow.Kind = TAtlasDebugStackRowKind.LibraryGroup then
  begin
    FExpanded := FExpanded + [mRow.First];
    Fill;
    if AIndex < FList.Items.Count then
    begin
      FList.Items[AIndex].Selected := True;
    end;
    Exit;
  end;
  if FFrames[mRow.First].HasSource and Assigned(FOnOpenFrame) then
  begin
    FOnOpenFrame(FFrames[mRow.First]);
  end;
end;

class function TAtlasDebugExceptionStack.Cells(const AFrames: TAtlasDebugFrames;
  const ARow: TAtlasDebugStackRow): TArray<string>;
var
  mFrame: TAtlasDebugFrame;
  mWhere: string;
begin
  if ARow.Kind = TAtlasDebugStackRowKind.LibraryGroup then
  begin
    Result := TArray<string>.Create(TAtlasExceptionsStrings.Fmt(TAtlasExceptionsTextId.DebugExceptionsStackLibrary,
      [ARow.Count]), '');
    Exit;
  end;
  mFrame := AFrames[ARow.First];
  mWhere := '';
  if mFrame.HasSource then
  begin
    mWhere := ExtractFileName(mFrame.FileName) + ':' + IntToStr(mFrame.Line);
  end;
  Result := TArray<string>.Create(mFrame.Header, mWhere);
end;

end.
