/// <summary>Inhalt des Reiters „Atlas“ unter dem Editor: je Abschnitt Überschrift, Zusammenfassung, Liste und
/// Knopf.</summary>
/// <remarks>
/// Inhalt des Reiters „Atlas“ unter dem Editor (#2654), reine VCL: oben eine Zeile mit „Aktualisieren“, darunter je
/// Abschnitt ein Block aus Überschrift, Zusammenfassung, Liste (Zeichen und Text, daneben Zeile bzw. Ergebnis) und
/// optional einem Knopf. Ab TAtlasUnitProfileLayout.cTwoColumnWidth stehen die Blöcke in zwei Spalten, sonst
/// untereinander. Doppelklick auf eine Zeile mit Ziel meldet OnJump, der Knopf OnAct.
/// Geladen wird erst mit ShowFile (Zeigen des Reiters): Jeder Abschnitt bekommt seinen Platz sofort („Lädt …“),
/// seine Antwort füllt ihn. Eine Antwort nach einem neuen ShowFile, nach Clear oder nach der Freigabe des Frames fällt
/// weg (Marke FAlive mit Laufnummer). Die IDE legt je Editorfenster einen Frame an; die Daten holt jeder selbst.
/// Die DFM ist leer, weil TCustomFrame.Create für abgeleitete Frames eine Ressource verlangt; aufgebaut wird im Code.
/// </remarks>
unit Atlas.IDE.Base.UnitProfile.Hosting.Frame;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.UITypes,
  Vcl.Graphics,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Forms,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.IDE.Base.Foundation.UnitProfile;

type
  /// <summary>Sprung an eine Stelle (Zeile und Spalte 0-basiert).</summary>
  TAtlasUnitProfileJump = reference to procedure(const AFileName: string; ALine, ACharacter: Integer);

  /// <summary>Lebt der Frame noch? Antworten der Abschnitte prüfen das vor dem Füllen.</summary>
  IAtlasUnitProfileAlive = interface
    /// <summary>True, solange der Frame lebt und AGeneration die aktuelle Füllung ist.</summary>
    ['{A3E95C1B-7D24-4F80-8B6A-2E1F0C9D5B47}']
    function Alive(AGeneration: Cardinal): Boolean;
  end;

  TAtlasUnitProfileFrame = class(TFrame)
  private type
    /// <summary>Ein Block im Frame.</summary>
    TBlockParts = record
      Section: IAtlasUnitProfileSection;
      Panel: TPanel;
      Title: TLabel;
      Summary: TAtlasWrapLabel;
      List: TListView;
      Button: TButton;
      Items: TAtlasUnitProfileItems;
    end;
  private
    FAlive: IAtlasUnitProfileAlive;
    FGeneration: Cardinal;
    FFileName: string;
    FTop: TPanel;
    FRefresh: TButton;
    FHeading: TLabel;
    FScroll: TScrollBox;
    FColumns: array[0..1] of TPanel;
    FColumnCount: Integer;
    FBlocks: TArray<TBlockParts>;
    FOnJump: TAtlasUnitProfileJump;
    FOnAct: TProc<IAtlasUnitProfileSection, string>;
    FOnRefresh: TNotifyEvent;
    /// <summary>AValue bei 96 dpi in Pixeln der Anzeige.</summary>
    function Scale(AValue: Integer): Integer;
    /// <summary>Legt die obere Zeile an.</summary>
    procedure BuildTop;
    /// <summary>Entfernt alle Blöcke.</summary>
    procedure ClearBlocks;
    /// <summary>Neuer Block für den Abschnitt ASection.</summary>
    function NewBlock(const ASection: IAtlasUnitProfileSection): TBlockParts;
    /// <summary>Füllt den Block AIndex mit ABlock.</summary>
    procedure Fill(AIndex: Integer; const ABlock: TAtlasUnitProfileBlock);
    /// <summary>Verteilt die Blöcke auf eine oder zwei Spalten.</summary>
    procedure PlaceBlocks;
    /// <summary>Setzt die Breite der Spalten.</summary>
    procedure PlaceColumns;
    /// <summary>Passt die Höhe der Spalten an ihren Inhalt an.</summary>
    procedure FitColumnHeights;
    /// <summary>Doppelklick in eine Liste: springt zur Stelle der Zeile.</summary>
    procedure ListDblClick(ASender: TObject);
    /// <summary>Knopf eines Blocks: ruft OnAct mit seinem Abschnitt.</summary>
    procedure ButtonClick(ASender: TObject);
    /// <summary>Knopf „Aktualisieren“: ruft OnRefresh.</summary>
    procedure RefreshClick(ASender: TObject);
    /// <summary>Größe geändert: neu verteilen, wenn sich die Zahl der Spalten ändert.</summary>
    procedure FrameResize(ASender: TObject);
    /// <summary>Index des Blocks mit Liste oder Knopf ASender; -1 ohne.</summary>
    function BlockOf(ASender: TObject): Integer;
    /// <summary>Rückruf, der Block AIndex füllt, wenn der Frame noch dieselbe Füllung zeigt.</summary>
    function Done(AIndex: Integer): TAtlasUnitProfileDone;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Abschnitte ASections zur Unit AFileName laden und zeigen (in dieser Reihenfolge).</summary>
    procedure ShowFile(const AFileName: string; const ASections: TArray<IAtlasUnitProfileSection>);
    /// <summary>Alle Blöcke weg; späte Antworten fallen weg, nichts mehr erreicht die Abschnitte.</summary>
    procedure Clear;
    /// <summary>Gezeigte Datei.</summary>
    property FileName: string read FFileName;
    /// <summary>Springt zu einer Stelle.</summary>
    property OnJump: TAtlasUnitProfileJump read FOnJump write FOnJump;
    /// <summary>Aktion eines Abschnitts zur Datei.</summary>
    property OnAct: TProc<IAtlasUnitProfileSection, string> read FOnAct write FOnAct;
    /// <summary>Neu laden.</summary>
    property OnRefresh: TNotifyEvent read FOnRefresh write FOnRefresh;
  end;

implementation

uses
  Atlas.Vcl.Controls.ListView,
  System.Math,
  Atlas.Plugin.UnitProfile.Layout,
  Atlas.IDE.Base.UnitProfile.Hosting.Texts;

{$R *.dfm}

type
  /// <summary>Marke mit Laufnummer; der Frame setzt sie in Destroy auf tot.</summary>
  TAlive = class(TInterfacedObject, IAtlasUnitProfileAlive)
  private
    FFrame: TAtlasUnitProfileFrame;
  public
    constructor Create(AFrame: TAtlasUnitProfileFrame);
    procedure Kill;
    function Alive(AGeneration: Cardinal): Boolean;
  end;

const
  /// <summary>Maße bei 96 dpi.</summary>
  cGap = 8;
  cTopHeight = 32;
  cButtonWidth = 110;
  cButtonHeight = 24;
  cRowHeight = 20;
  cMaxRows = 12;
  cDetailWidth = 90;
  /// <summary>Top eines alTop-Blocks, der unter allen anderen liegen soll.</summary>
  cBelowAll = 10000;
  /// <summary>Zeichen vor einer Zeile.</summary>
  cMarkTexts: array[TAtlasUnitProfileMark] of string = ('', '✖ ', '▲ ', '● ', 'ℹ ', '✓ ', '✖ ', '⟲ ');

{ TAlive }

constructor TAlive.Create(AFrame: TAtlasUnitProfileFrame);
begin
  inherited Create;
  FFrame := AFrame;
end;

procedure TAlive.Kill;
begin
  FFrame := nil;
end;

function TAlive.Alive(AGeneration: Cardinal): Boolean;
begin
  Result := (FFrame <> nil) and (FFrame.FGeneration = AGeneration);
end;

{ TAtlasUnitProfileFrame }

constructor TAtlasUnitProfileFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  // Der Name aus der DFM stört, wenn mehrere Frames denselben Besitzer haben.
  Name := '';
  FAlive := TAlive.Create(Self);
  FColumnCount := 1;
  BuildTop;
  FScroll := TScrollBox.Create(Self);
  FScroll.Align := alClient;
  FScroll.BorderStyle := bsNone;
  FScroll.VertScrollBar.Tracking := True;
  FScroll.Parent := Self;
  // Spalten ohne Align, damit die Scrollbox die Höhe des Inhalts kennt, aber ohne AutoSize: TWinControl.CanAutoSize
  // setzt ein Panel ohne Align und ohne sichtbares Kind auf Breite 0, die alTop-Blöcke erben sie und halten sie fest
  // (Reiter blieb leer). Breite und Höhe setzt PlaceColumns.
  FColumns[0] := TPanel.Create(Self);
  FColumns[0].BevelOuter := bvNone;
  FColumns[0].Parent := FScroll;
  FColumns[1] := TPanel.Create(Self);
  FColumns[1].BevelOuter := bvNone;
  FColumns[1].Parent := FScroll;
  OnResize := FrameResize;
end;

destructor TAtlasUnitProfileFrame.Destroy;
begin
  (FAlive as TAlive).Kill;
  FAlive := nil;
  FBlocks := nil;
  inherited Destroy;
end;

function TAtlasUnitProfileFrame.Scale(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, CurrentPPI, Screen.DefaultPixelsPerInch);
end;

procedure TAtlasUnitProfileFrame.BuildTop;
begin
  FTop := TPanel.Create(Self);
  FTop.BevelOuter := bvNone;
  FTop.Height := Scale(cTopHeight);
  FTop.Align := alTop;
  FTop.Parent := Self;
  FRefresh := TButton.Create(Self);
  FRefresh.Caption := TAtlasUnitProfileStrings.Text(TAtlasUnitProfileTextId.Refresh);
  FRefresh.SetBounds(Scale(cGap), Scale(cGap div 2), Scale(cButtonWidth), Scale(cButtonHeight));
  FRefresh.OnClick := RefreshClick;
  FRefresh.Parent := FTop;
  FHeading := TLabel.Create(Self);
  FHeading.Left := Scale(cButtonWidth + 2 * cGap);
  FHeading.Top := Scale(cGap);
  FHeading.Parent := FTop;
end;

procedure TAtlasUnitProfileFrame.ClearBlocks;
var
  mIndex: Integer;
begin
  for mIndex := High(FBlocks) downto 0 do
  begin
    FBlocks[mIndex].Section := nil;
    FBlocks[mIndex].Panel.Free;
  end;
  FBlocks := nil;
end;

procedure TAtlasUnitProfileFrame.Clear;
begin
  Inc(FGeneration);
  ClearBlocks;
end;

function TAtlasUnitProfileFrame.NewBlock(const ASection: IAtlasUnitProfileSection): TBlockParts;
var
  mColumn: TListColumn;
begin
  Result := Default(TBlockParts);
  Result.Section := ASection;
  Result.Panel := TPanel.Create(Self);
  Result.Panel.BevelOuter := bvNone;
  Result.Panel.AutoSize := True;
  Result.Panel.Padding.SetBounds(Scale(cGap), Scale(cGap), Scale(cGap), 0);
  Result.Panel.Top := cBelowAll;
  Result.Panel.Align := alTop;
  Result.Panel.Parent := FColumns[0];
  Result.Title := TLabel.Create(Self);
  Result.Title.Font.Style := [fsBold];
  Result.Title.Caption := TAtlasUnitProfileStrings.Text(TAtlasUnitProfileTextId.Loading);
  Result.Title.Align := alTop;
  Result.Title.Parent := Result.Panel;
  Result.Summary := TAtlasWrapLabel.Create(Self);
  Result.Summary.Top := Scale(cRowHeight);
  Result.Summary.Align := alTop;
  Result.Summary.Visible := False;
  Result.Summary.Parent := Result.Panel;
  Result.List := TAtlasListView.Create(Self);
  Result.List.ViewStyle := vsReport;
  Result.List.ReadOnly := True;
  Result.List.RowSelect := True;
  Result.List.ShowColumnHeaders := False;
  Result.List.BorderStyle := bsNone;
  Result.List.Top := Scale(2 * cRowHeight);
  Result.List.Height := 0;
  Result.List.Align := alTop;
  Result.List.Visible := False;
  Result.List.OnDblClick := ListDblClick;
  Result.List.Parent := Result.Panel;
  mColumn := Result.List.Columns.Add;
  mColumn.AutoSize := True;
  mColumn := Result.List.Columns.Add;
  mColumn.Width := Scale(cDetailWidth);
  mColumn.Alignment := taRightJustify;
  Result.Button := TButton.Create(Self);
  Result.Button.Height := Scale(cButtonHeight);
  Result.Button.Top := Result.List.Top + Scale((cMaxRows + 1) * cRowHeight);
  Result.Button.Align := alTop;
  Result.Button.Visible := False;
  Result.Button.OnClick := ButtonClick;
  Result.Button.Parent := Result.Panel;
end;

function TAtlasUnitProfileFrame.Done(AIndex: Integer): TAtlasUnitProfileDone;
var
  mAlive: IAtlasUnitProfileAlive;
  mGeneration: Cardinal;
  mFrame: TAtlasUnitProfileFrame;
begin
  mAlive := FAlive;
  mGeneration := FGeneration;
  mFrame := Self;
  Result :=
    procedure(const ABlock: TAtlasUnitProfileBlock)
    begin
      if mAlive.Alive(mGeneration) then
      begin
        mFrame.Fill(AIndex, ABlock);
      end;
    end;
end;

procedure TAtlasUnitProfileFrame.ShowFile(const AFileName: string;
  const ASections: TArray<IAtlasUnitProfileSection>);
var
  mIndex: Integer;
  mSection: IAtlasUnitProfileSection;
begin
  Clear;
  FFileName := AFileName;
  FHeading.Caption := ExtractFileName(AFileName);
  if ASections = nil then
  begin
    FHeading.Caption := TAtlasUnitProfileStrings.Text(TAtlasUnitProfileTextId.NoSections);
    Exit;
  end;
  SetLength(FBlocks, Length(ASections));
  for mIndex := 0 to High(ASections) do
  begin
    FBlocks[mIndex] := NewBlock(ASections[mIndex]);
  end;
  PlaceBlocks;
  // Erst alle Plätze, dann laden: Eine sofortige Antwort füllt ihren Platz, ohne die Reihenfolge zu stören.
  for mIndex := 0 to High(ASections) do
  begin
    mSection := ASections[mIndex];
    mSection.Load(AFileName, Done(mIndex));
  end;
end;

procedure TAtlasUnitProfileFrame.Fill(AIndex: Integer; const ABlock: TAtlasUnitProfileBlock);
var
  mParts: TBlockParts;
  mItem: TAtlasUnitProfileItem;
  mRow: TListItem;
begin
  if (AIndex < 0) or (AIndex > High(FBlocks)) then
  begin
    Exit;
  end;
  mParts := FBlocks[AIndex];
  if ABlock.Empty then
  begin
    mParts.Panel.Visible := False;
    FitColumnHeights;
    Exit;
  end;
  mParts.Title.Caption := ABlock.Title;
  mParts.Summary.Caption := ABlock.Summary;
  mParts.Summary.Visible := ABlock.Summary <> '';
  FBlocks[AIndex].Items := TAtlasUnitProfileLayout.Sorted(ABlock.Items);
  mParts.List.Visible := FBlocks[AIndex].Items <> nil;
  if mParts.List.Visible then
  begin
    mParts.List.HandleNeeded;
    mParts.List.Items.BeginUpdate;
    try
      mParts.List.Items.Clear;
      for mItem in FBlocks[AIndex].Items do
      begin
        mRow := mParts.List.Items.Add;
        mRow.Caption := cMarkTexts[mItem.Mark] + mItem.Text;
        mRow.SubItems.Add(mItem.Detail);
      end;
    finally
      mParts.List.Items.EndUpdate;
    end;
    mParts.List.Height := Scale(cRowHeight) * Min(Length(FBlocks[AIndex].Items), cMaxRows) + Scale(cGap div 2);
  end;
  mParts.Button.Caption := ABlock.ActionCaption;
  mParts.Button.Visible := ABlock.ActionCaption <> '';
  FitColumnHeights;
end;

procedure TAtlasUnitProfileFrame.PlaceBlocks;
var
  mIndex, mTop: Integer;
  mColumn: TPanel;
begin
  FColumnCount := TAtlasUnitProfileLayout.Columns(MulDiv(ClientWidth, Screen.DefaultPixelsPerInch, CurrentPPI));
  FColumns[1].Visible := FColumnCount = 2;
  PlaceColumns;
  mTop := 0;
  for mIndex := 0 to High(FBlocks) do
  begin
    // Abwechselnd links und rechts; untereinander in der Reihenfolge der Abschnitte.
    mColumn := FColumns[mIndex mod FColumnCount];
    FBlocks[mIndex].Panel.Parent := mColumn;
    FBlocks[mIndex].Panel.Top := mTop + mIndex;
    Inc(mTop, FBlocks[mIndex].Panel.Height);
  end;
end;

procedure TAtlasUnitProfileFrame.FrameResize(ASender: TObject);
begin
  if TAtlasUnitProfileLayout.Columns(MulDiv(ClientWidth, Screen.DefaultPixelsPerInch, CurrentPPI)) <>
    FColumnCount then
  begin
    PlaceBlocks;
  end
  else
  begin
    PlaceColumns;
  end;
end;

procedure TAtlasUnitProfileFrame.PlaceColumns;
var
  mWidth: Integer;
begin
  mWidth := FScroll.ClientWidth div FColumnCount;
  FColumns[0].SetBounds(0, 0, mWidth, FColumns[0].Height);
  FColumns[1].SetBounds(mWidth, 0, FScroll.ClientWidth - mWidth, FColumns[1].Height);
  // Erst die Breite: Umbrechende Texte der Blöcke ändern damit ihre Höhe.
  FitColumnHeights;
end;

procedure TAtlasUnitProfileFrame.FitColumnHeights;
var
  mColumn, mIndex, mBottom: Integer;
  mControl: TControl;
begin
  for mColumn := Low(FColumns) to High(FColumns) do
  begin
    mBottom := 0;
    for mIndex := 0 to FColumns[mColumn].ControlCount - 1 do
    begin
      mControl := FColumns[mColumn].Controls[mIndex];
      if mControl.Visible then
      begin
        mBottom := Max(mBottom, mControl.Top + mControl.Height);
      end;
    end;
    FColumns[mColumn].Height := mBottom;
  end;
end;

function TAtlasUnitProfileFrame.BlockOf(ASender: TObject): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(FBlocks) do
  begin
    if (FBlocks[mIndex].List = ASender) or (FBlocks[mIndex].Button = ASender) then
    begin
      Result := mIndex;
    end;
  end;
end;

procedure TAtlasUnitProfileFrame.ListDblClick(ASender: TObject);
var
  mBlock, mRow: Integer;
  mItem: TAtlasUnitProfileItem;
  mTarget: string;
begin
  mBlock := BlockOf(ASender);
  if (mBlock < 0) or (FBlocks[mBlock].List.Selected = nil) or not Assigned(FOnJump) then
  begin
    Exit;
  end;
  mRow := FBlocks[mBlock].List.Selected.Index;
  if (mRow < 0) or (mRow > High(FBlocks[mBlock].Items)) then
  begin
    Exit;
  end;
  mItem := FBlocks[mBlock].Items[mRow];
  if mItem.Line < 0 then
  begin
    Exit;
  end;
  mTarget := mItem.FileName;
  if mTarget = '' then
  begin
    mTarget := FFileName;
  end;
  FOnJump(mTarget, mItem.Line, mItem.Character);
end;

procedure TAtlasUnitProfileFrame.ButtonClick(ASender: TObject);
var
  mBlock: Integer;
begin
  mBlock := BlockOf(ASender);
  if (mBlock >= 0) and Assigned(FOnAct) then
  begin
    FOnAct(FBlocks[mBlock].Section, FFileName);
  end;
end;

procedure TAtlasUnitProfileFrame.RefreshClick(ASender: TObject);
begin
  if Assigned(FOnRefresh) then
  begin
    FOnRefresh(Self);
  end;
end;

end.
