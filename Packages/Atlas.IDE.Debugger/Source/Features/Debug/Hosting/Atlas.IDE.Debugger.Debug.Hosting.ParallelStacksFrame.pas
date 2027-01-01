/// <summary>Inhalt des Seitenfensters „Parallele Aufrufstapel“ (#837), reine VCL: Filter und Statuszeile oben, darunter
/// der Baum der Stapel.</summary>
/// <remarks>
/// Inhalt des Seitenfensters „Parallele Aufrufstapel“ (#837), reine VCL: oben die Filter „Nur eigener Code“ und
/// „Wartend“ und die Statuszeile, darunter der Baum (Wurzeln = Thread-Start, aufgeklappt bis zum obersten Rahmen),
/// unten die Threads des gewählten Knotens und die Tastenhinweise. Knoten des aktuellen Threads stehen fett, Knoten,
/// in denen alle Threads warten, in der Warnfarbe. Enter oder Doppelklick meldet den Knoten (OnOpen); die Filter
/// melden sich über OnFilter. Die IDE-Schicht ruft nach jedem Halt SetTree. Die DFM ist leer; aufgebaut wird im
/// Code, gefüllt erst mit Fenster (CreateWnd).</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ParallelStacksFrame;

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
  Atlas.Vcl.Forms.FillFrame,
  Atlas.IDE.Debugger.Debug.Contract.Threads,
  Atlas.IDE.Debugger.Debug.Hosting.Logic;

type
  TAtlasDebugParallelStacksFrame = class(TAtlasFillFrame)
  private
    FDebug: TAtlasDebugLogic;
    FOwnOnly: TCheckBox;
    FWaitingOnly: TCheckBox;
    FStatus: TLabel;
    FTree: TTreeView;
    FThreads: TLabel;
    FFooter: TLabel;
    FStacks: TAtlasDebugThreadStacks;
    FData: TAtlasDebugStackTree;
    FOnOpen: TProc<Integer>;
    FOnFilter: TProc;
    /// <summary>Hängt die Knoten AIndexes mit ihren Kindern unter AParent.</summary>
    procedure AddNodes(AParent: TTreeNode; const AIndexes: TArray<Integer>);
    /// <summary>Filter geändert: ruft OnFilter.</summary>
    procedure FilterClick(Sender: TObject);
    /// <summary>Doppelklick: gewählten Knoten öffnen.</summary>
    procedure TreeDblClick(Sender: TObject);
    /// <summary>Eingabetaste: gewählten Knoten öffnen.</summary>
    procedure TreeKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Auswahl geändert: Threads des Knotens in der Zeile darunter.</summary>
    procedure TreeChange(Sender: TObject; Node: TTreeNode);
    /// <summary>Zeichnet einen Knoten in den Farben des Themas.</summary>
    procedure TreeCustomDrawItem(Sender: TCustomTreeView; Node: TTreeNode; State: TCustomDrawState;
      var DefaultDraw: Boolean);
  protected
    procedure FillControls; override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Stapel und Baum zeigen; AStatus ersetzt die Statuszeile ('' = Zahl der Threads).</summary>
    procedure SetTree(const AStacks: TAtlasDebugThreadStacks; const ATree: TAtlasDebugStackTree;
      const AStatus: string);
    /// <summary>Nur eine Zeile (Programm läuft, Stapel werden gelesen); der Baum ist leer.</summary>
    procedure ShowStatus(const AText: string);
    /// <summary>Gewählte Filter.</summary>
    function Filter: TAtlasDebugStackFilter;
    /// <summary>Index des gewählten Knotens; -1 ohne.</summary>
    function SelectedNode: Integer;
    /// <summary>Ruft OnOpen mit dem gewählten Knoten.</summary>
    procedure OpenSelected;
    /// <summary>Baum der Stapel.</summary>
    property Tree: TTreeView read FTree;
    /// <summary>Filter „Nur eigener Code“.</summary>
    property OwnOnlyCheck: TCheckBox read FOwnOnly;
    /// <summary>Filter „Wartend“.</summary>
    property WaitingOnlyCheck: TCheckBox read FWaitingOnly;
    /// <summary>Statuszeile.</summary>
    property StatusLabel: TLabel read FStatus;
    /// <summary>Zeile mit den Threads des gewählten Knotens.</summary>
    property ThreadsLabel: TLabel read FThreads;
    /// <summary>Gezeigter Baum.</summary>
    property Data: TAtlasDebugStackTree read FData;
    /// <summary>Gezeigte Stapel der Threads.</summary>
    property Stacks: TAtlasDebugThreadStacks read FStacks;
    /// <summary>Wird mit dem Index des Knotens zum Öffnen gerufen.</summary>
    property OnOpen: TProc<Integer> read FOnOpen write FOnOpen;
    /// <summary>Wird bei geändertem Filter gerufen.</summary>
    property OnFilter: TProc read FOnFilter write FOnFilter;
    /// <summary>Dienste des Debuggers; das Fenster setzt sie, sobald die IDE den Frame angelegt hat.</summary>
    property Debug: TAtlasDebugLogic read FDebug write FDebug;
  end;

implementation

uses
  Winapi.Windows,
  Atlas.Plugin.Calls.Optional,
  Atlas.Vcl.Controls.Helpers,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Debugger.Debug.Hosting.ThreadsTexts,
  Atlas.IDE.Debugger.Debug.Hosting.ParallelStacksView;

{$R *.dfm}

const
  cBarHeight = 26;
  cGap = 6;
  cCheckWidth = 140;
  cBasePpi = 96;
  cWaitingColor = TColor($0050A0E0);

{ TAtlasDebugParallelStacksFrame }

constructor TAtlasDebugParallelStacksFrame.Create(AOwner: TComponent);
var
  mBar: TPanel;
begin
  inherited Create(AOwner);
  mBar := TPanel.Create(Self);
  mBar.Height := MulDiv(cBarHeight, CurrentPPI, cBasePpi);
  mBar.BevelOuter := bvNone;
  mBar.Align := alTop;
  mBar.Parent := Self;
  FOwnOnly := TCheckBox.Create(Self);
  FOwnOnly.Caption := TAtlasThreadsStrings.Text(TAtlasThreadsTextId.ParallelStacksOwnOnly);
  FOwnOnly.SetBounds(MulDiv(cGap, CurrentPPI, cBasePpi), MulDiv(cGap, CurrentPPI, cBasePpi) div 2,
    MulDiv(cCheckWidth, CurrentPPI, cBasePpi), MulDiv(cBarHeight - cGap, CurrentPPI, cBasePpi));
  FOwnOnly.OnClick := FilterClick;
  FOwnOnly.Parent := mBar;
  FWaitingOnly := TCheckBox.Create(Self);
  FWaitingOnly.Caption := TAtlasThreadsStrings.Text(TAtlasThreadsTextId.ParallelStacksWaitingOnly);
  FWaitingOnly.SetBounds(FOwnOnly.Left + FOwnOnly.Width + MulDiv(cGap, CurrentPPI, cBasePpi), FOwnOnly.Top,
    MulDiv(cCheckWidth, CurrentPPI, cBasePpi), FOwnOnly.Height);
  FWaitingOnly.OnClick := FilterClick;
  FWaitingOnly.Parent := mBar;
  FStatus := TLabel.Create(Self);
  FStatus.Left := FWaitingOnly.Left + FWaitingOnly.Width + MulDiv(cGap, CurrentPPI, cBasePpi);
  FStatus.Top := FOwnOnly.Top + MulDiv(cGap, CurrentPPI, cBasePpi) div 2;
  FStatus.Parent := mBar;
  FFooter := TLabel.Create(Self);
  FFooter.Caption := TAtlasThreadsStrings.Text(TAtlasThreadsTextId.ParallelStacksFooter);
  FFooter.Align := alBottom;
  FFooter.Parent := Self;
  FThreads := TLabel.Create(Self);
  FThreads.Align := alBottom;
  FThreads.Parent := Self;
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

procedure TAtlasDebugParallelStacksFrame.FillControls;
begin
  FThreads.Caption := '';
  FTree.HandleNeeded;
  FTree.Items.BeginUpdate;
  try
    FTree.Items.Clear;
    AddNodes(nil, FData.Roots);
    FTree.FullExpand;
  finally
    FTree.Items.EndUpdate;
  end;
end;

procedure TAtlasDebugParallelStacksFrame.AddNodes(AParent: TTreeNode; const AIndexes: TArray<Integer>);
var
  mIndex: Integer;
  mNode: TTreeNode;
begin
  for mIndex in AIndexes do
  begin
    mNode := FTree.Items.AddChildObject(AParent, TAtlasParallelStacksTexts.NodeText(FDebug, FData.Nodes[mIndex]),
      Pointer(NativeInt(mIndex)));
    AddNodes(mNode, FData.Nodes[mIndex].Children);
  end;
end;

procedure TAtlasDebugParallelStacksFrame.FilterClick(Sender: TObject);
begin
  TAtlasCalls.Call(FOnFilter);
end;

procedure TAtlasDebugParallelStacksFrame.TreeDblClick(Sender: TObject);
begin
  OpenSelected;
end;

procedure TAtlasDebugParallelStacksFrame.TreeKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  TAtlasControls.ReturnKey(Key, OpenSelected);
end;

procedure TAtlasDebugParallelStacksFrame.TreeChange(Sender: TObject; Node: TTreeNode);
begin
  if (Node = nil) or (SelectedNode < 0) then
  begin
    FThreads.Caption := '';
    Exit;
  end;
  FThreads.Caption := TAtlasParallelStacksTexts.ThreadsText(FData.Nodes[SelectedNode], FStacks);
end;

procedure TAtlasDebugParallelStacksFrame.TreeCustomDrawItem(Sender: TCustomTreeView; Node: TTreeNode;
  State: TCustomDrawState; var DefaultDraw: Boolean);
var
  mIndex: Integer;
begin
  DefaultDraw := True;
  // Fläche und Schrift über den Stil: Systemfarben auf der Canvas wären im dunklen IDE-Thema hell.
  TAtlasUiTheme.RowColors(Sender.Canvas, Sender, Node.Selected, False);
  mIndex := Integer(NativeInt(Node.Data));
  if (mIndex < 0) or (mIndex > High(FData.Nodes)) then
  begin
    Exit;
  end;
  if FData.Nodes[mIndex].Current then
  begin
    Sender.Canvas.Font.Style := [fsBold];
  end;
  if FData.Nodes[mIndex].AllWaiting and not Node.Selected then
  begin
    Sender.Canvas.Font.Color := cWaitingColor;
  end;
end;

procedure TAtlasDebugParallelStacksFrame.SetTree(const AStacks: TAtlasDebugThreadStacks;
  const ATree: TAtlasDebugStackTree; const AStatus: string);
begin
  FStacks := AStacks;
  FData := ATree;
  FStatus.Caption := AStatus;
  if AStatus = '' then
  begin
    FStatus.Caption := TAtlasParallelStacksTexts.StatusText(ATree);
  end;
  Refill;
end;

procedure TAtlasDebugParallelStacksFrame.ShowStatus(const AText: string);
begin
  SetTree(nil, Default(TAtlasDebugStackTree), AText);
end;

function TAtlasDebugParallelStacksFrame.Filter: TAtlasDebugStackFilter;
begin
  Result := Default(TAtlasDebugStackFilter);
  Result.OwnCodeOnly := FOwnOnly.Checked;
  Result.WaitingOnly := FWaitingOnly.Checked;
end;

function TAtlasDebugParallelStacksFrame.SelectedNode: Integer;
begin
  Result := TAtlasControls.SelectedIndex(FTree);
end;

procedure TAtlasDebugParallelStacksFrame.OpenSelected;
begin
  if (SelectedNode >= 0) and Assigned(FOnOpen) then
  begin
    FOnOpen(SelectedNode);
  end;
end;

end.
