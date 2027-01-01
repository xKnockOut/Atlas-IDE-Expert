/// <summary>Inhalt des Seitenfensters „Atlas-Lecks“: Filter, Statuszeile und Baum der Lecks.</summary>
/// <remarks>
/// Inhalt des Seitenfensters „Atlas-Lecks“ (#1875), reine VCL: oben „Bekannte
/// ausblenden“, „Als bekannt markieren“ und die Statuszeile, darunter der Baum
/// (Name mit Anzahl und Vergleich, darunter Kandidaten bzw. Gruppen mit
/// Erzeugungsstelle), unten der Tastenhinweis. Neue Namen stehen fett, bekannte
/// grau. Enter oder Doppelklick meldet die Zeile (OnOpen), „Als bekannt
/// markieren“ den Namen (OnMarkKnown), der Filter sich über OnFilter. Die
/// IDE-Schicht ruft SetRows. Die DFM ist leer; aufgebaut wird im Code, gefüllt
/// erst mit Fenster (CreateWnd).</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.LeaksFrame;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Forms,
  Atlas.IDE.Debugger.Debug.Contract.Leaks,
  Atlas.Vcl.Forms.FillFrame,
  Atlas.IDE.Debugger.Debug.Hosting.Logic;

type
  TAtlasDebugLeaksFrame = class(TAtlasFillFrame)
  private
    FDebug: TAtlasDebugLogic;
    FHideKnown: TCheckBox;
    FMarkKnown: TButton;
    FStatus: TLabel;
    FTree: TTreeView;
    FFooter: TLabel;
    FRows: TArray<TAtlasLeakRow>;
    FOnOpen: TProc<TAtlasLeakRow>;
    FOnMarkKnown: TProc<string>;
    FOnFilter: TProc;
    /// <summary>„Bekannte ausblenden“ geändert.</summary>
    procedure FilterClick(Sender: TObject);
    /// <summary>Markiert den gewählten Namen als bekannt oder hebt das auf.</summary>
    procedure MarkKnownClick(Sender: TObject);
    /// <summary>Doppelklick öffnet die Zeile.</summary>
    procedure TreeDblClick(Sender: TObject);
    /// <summary>Enter öffnet die Zeile.</summary>
    procedure TreeKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Auswahl geändert: Beschriftung und Freigabe von „Als bekannt markieren“ anpassen.</summary>
    procedure TreeChange(Sender: TObject; Node: TTreeNode);
    /// <summary>Zeichnet eine Zeile: neue Namen fett, bekannte grau.</summary>
    procedure TreeCustomDrawItem(Sender: TCustomTreeView; Node: TTreeNode; State: TCustomDrawState;
      var DefaultDraw: Boolean);
  protected
    procedure FillControls; override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Zeilen und Statuszeile zeigen.</summary>
    procedure SetRows(const ARows: TArray<TAtlasLeakRow>; const AStatus: string);
    /// <summary>Index der gewählten Zeile in Rows; -1 ohne.</summary>
    function SelectedRow: Integer;
    /// <summary>Öffnet die gewählte Zeile, wenn sie ein Ziel hat.</summary>
    procedure OpenSelected;
    /// <summary>Sind bekannte Namen ausgeblendet?</summary>
    function HideKnown: Boolean;
    /// <summary>Baum der Lecks.</summary>
    property Tree: TTreeView read FTree;
    /// <summary>„Bekannte ausblenden“.</summary>
    property HideKnownCheck: TCheckBox read FHideKnown;
    /// <summary>Knopf „Als bekannt markieren“.</summary>
    property MarkKnownButton: TButton read FMarkKnown;
    /// <summary>Statuszeile.</summary>
    property StatusLabel: TLabel read FStatus;
    /// <summary>Angezeigte Zeilen.</summary>
    property Rows: TArray<TAtlasLeakRow> read FRows;
    /// <summary>Zeile öffnen.</summary>
    property OnOpen: TProc<TAtlasLeakRow> read FOnOpen write FOnOpen;
    /// <summary>Name als bekannt markieren oder nicht.</summary>
    property OnMarkKnown: TProc<string> read FOnMarkKnown write FOnMarkKnown;
    /// <summary>Filter geändert.</summary>
    property OnFilter: TProc read FOnFilter write FOnFilter;
    /// <summary>Dienste des Debuggers; das Fenster setzt sie, sobald die IDE den Frame angelegt hat.</summary>
    property Debug: TAtlasDebugLogic read FDebug write FDebug;
  end;

implementation

uses
  Winapi.Windows,
  Atlas.Plugin.Calls.Optional,
  Atlas.Vcl.Controls.Helpers,
  Atlas.IDE.Debugger.Debug.Hosting.LeaksTexts,
  Atlas.IDE.Debugger.Debug.Hosting.LeaksView,
  Atlas.Vcl.Theme.Service;

{$R *.dfm}

const
  cBarHeight = 30;
  cGap = 6;
  cCheckWidth = 150;
  cButtonWidth = 170;
  cBasePpi = 96;

{ TAtlasDebugLeaksFrame }

constructor TAtlasDebugLeaksFrame.Create(AOwner: TComponent);
var
  mBar: TPanel;
begin
  inherited Create(AOwner);
  mBar := TPanel.Create(Self);
  mBar.Height := MulDiv(cBarHeight, CurrentPPI, cBasePpi);
  mBar.BevelOuter := bvNone;
  mBar.Align := alTop;
  mBar.Parent := Self;
  FHideKnown := TCheckBox.Create(Self);
  FHideKnown.Caption := TAtlasLeaksStrings.Text(TAtlasLeaksTextId.LeaksHideKnown);
  FHideKnown.SetBounds(MulDiv(cGap, CurrentPPI, cBasePpi), MulDiv(cGap, CurrentPPI, cBasePpi) div 2,
    MulDiv(cCheckWidth, CurrentPPI, cBasePpi), MulDiv(cBarHeight - cGap, CurrentPPI, cBasePpi));
  FHideKnown.Checked := True;
  FHideKnown.OnClick := FilterClick;
  FHideKnown.Parent := mBar;
  FMarkKnown := TButton.Create(Self);
  FMarkKnown.Caption := TAtlasLeaksStrings.Text(TAtlasLeaksTextId.LeaksMarkKnown);
  FMarkKnown.SetBounds(FHideKnown.Left + FHideKnown.Width + MulDiv(cGap, CurrentPPI, cBasePpi), FHideKnown.Top,
    MulDiv(cButtonWidth, CurrentPPI, cBasePpi), FHideKnown.Height);
  FMarkKnown.Enabled := False;
  FMarkKnown.OnClick := MarkKnownClick;
  FMarkKnown.Parent := mBar;
  FStatus := TLabel.Create(Self);
  FStatus.Left := FMarkKnown.Left + FMarkKnown.Width + MulDiv(cGap, CurrentPPI, cBasePpi);
  FStatus.Top := FHideKnown.Top + MulDiv(cGap, CurrentPPI, cBasePpi) div 2;
  FStatus.Caption := TAtlasLeaksStrings.Text(TAtlasLeaksTextId.LeaksEmpty);
  FStatus.Parent := mBar;
  FFooter := TLabel.Create(Self);
  FFooter.Caption := TAtlasLeaksStrings.Text(TAtlasLeaksTextId.LeaksFooter);
  FFooter.Align := alBottom;
  FFooter.Parent := Self;
  FTree := TTreeView.Create(Self);
  FTree.Align := alClient;
  FTree.ReadOnly := True;
  FTree.HideSelection := False;
  FTree.RowSelect := True;
  FTree.OnDblClick := TreeDblClick;
  FTree.OnKeyDown := TreeKeyDown;
  FTree.OnChange := TreeChange;
  FTree.OnCustomDrawItem := TreeCustomDrawItem;
  FTree.Parent := Self;
end;

procedure TAtlasDebugLeaksFrame.FillControls;
var
  mIndex: Integer;
  mParent: TTreeNode;
begin
  FTree.HandleNeeded;
  FTree.Items.BeginUpdate;
  try
    FTree.Items.Clear;
    mParent := nil;
    for mIndex := 0 to High(FRows) do
    begin
      if FRows[mIndex].Kind = TAtlasLeakRowKind.Name then
      begin
        mParent := FTree.Items.AddObject(nil, TAtlasLeakTexts.RowText(FRows[mIndex]), Pointer(NativeInt(mIndex)));
      end
      else
      begin
        FTree.Items.AddChildObject(mParent, TAtlasLeakTexts.RowText(FRows[mIndex]), Pointer(NativeInt(mIndex)));
      end;
    end;
    FTree.FullExpand;
  finally
    FTree.Items.EndUpdate;
  end;
  FMarkKnown.Enabled := False;
end;

procedure TAtlasDebugLeaksFrame.FilterClick(Sender: TObject);
begin
  TAtlasCalls.Call(FOnFilter);
end;

procedure TAtlasDebugLeaksFrame.MarkKnownClick(Sender: TObject);
var
  mRow: Integer;
begin
  mRow := SelectedRow;
  if (mRow >= 0) and (mRow <= High(FRows)) and Assigned(FOnMarkKnown) then
  begin
    FOnMarkKnown(FRows[mRow].Entry.Name);
  end;
end;

procedure TAtlasDebugLeaksFrame.TreeDblClick(Sender: TObject);
begin
  OpenSelected;
end;

procedure TAtlasDebugLeaksFrame.TreeKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  TAtlasControls.ReturnKey(Key, OpenSelected);
end;

procedure TAtlasDebugLeaksFrame.TreeChange(Sender: TObject; Node: TTreeNode);
var
  mRow: Integer;
begin
  mRow := SelectedRow;
  FMarkKnown.Enabled := (mRow >= 0) and (mRow <= High(FRows));
  if FMarkKnown.Enabled and FRows[mRow].Entry.Known then
  begin
    FMarkKnown.Caption := TAtlasLeaksStrings.Text(TAtlasLeaksTextId.LeaksUnmarkKnown);
  end
  else
  begin
    FMarkKnown.Caption := TAtlasLeaksStrings.Text(TAtlasLeaksTextId.LeaksMarkKnown);
  end;
end;

procedure TAtlasDebugLeaksFrame.TreeCustomDrawItem(Sender: TCustomTreeView; Node: TTreeNode;
  State: TCustomDrawState; var DefaultDraw: Boolean);
var
  mRow: Integer;
begin
  DefaultDraw := True;
  // Fläche und Schrift über den Stil: Systemfarben auf der Canvas wären im dunklen IDE-Thema hell.
  TAtlasUiTheme.RowColors(Sender.Canvas, Sender, Node.Selected, False);
  mRow := Integer(NativeInt(Node.Data));
  if (mRow < 0) or (mRow > High(FRows)) or (FRows[mRow].Kind <> TAtlasLeakRowKind.Name) then
  begin
    Exit;
  end;
  if FRows[mRow].Entry.IsNew then
  begin
    Sender.Canvas.Font.Style := [fsBold];
  end;
  if FRows[mRow].Entry.Known and not Node.Selected then
  begin
    Sender.Canvas.Font.Color := TAtlasUiTheme.SystemColor(Sender, clGrayText);
  end;
end;

procedure TAtlasDebugLeaksFrame.SetRows(const ARows: TArray<TAtlasLeakRow>; const AStatus: string);
begin
  FRows := ARows;
  FStatus.Caption := AStatus;
  Refill;
end;

function TAtlasDebugLeaksFrame.SelectedRow: Integer;
begin
  Result := TAtlasControls.SelectedIndex(FTree);
end;

procedure TAtlasDebugLeaksFrame.OpenSelected;
var
  mRow: Integer;
begin
  mRow := SelectedRow;
  if (mRow >= 0) and (mRow <= High(FRows)) and FDebug.RunLogic.Leaks.CanOpen(FRows[mRow]) and Assigned(FOnOpen) then
  begin
    FOnOpen(FRows[mRow]);
  end;
end;

function TAtlasDebugLeaksFrame.HideKnown: Boolean;
begin
  Result := FHideKnown.Checked;
end;

end.
