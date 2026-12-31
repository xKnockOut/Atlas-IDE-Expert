/// <summary>Baumfläche des Fensters „Atlas-Selbsttest“: Baum Bereich → Szenario mit Punkt und Zeit, Leertext und
/// Tasten.</summary>
/// <remarks>
/// Baumfläche des Fensters „Atlas-Selbsttest“ (#3638): der Baum Bereich → Szenario mit einem Punkt je Zeile und der
/// Zeit rechtsbündig in einer zweiten Spalte, dazu der Leertext, der die leere Liste ersetzt. Tasten im Baum: Enter
/// geht zur Stelle (bei einem Bereich auf- und zuklappen), Strg+R führt die Auswahl aus, Strg+F die fehlgeschlagenen,
/// F4 öffnet die Szenariodatei. Die Steuerelemente gehören dem Frame; gefüllt wird erst mit Fenster.</remarks>
unit Atlas.IDE.SelfTest.Scenarios.Hosting.TreePane;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Dots,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Measure,
  Atlas.IDE.SelfTest.Scenarios.Hosting.TreeFill,
  Atlas.Vcl.Controls.WrapLabel;

type
{$SCOPEDENUMS ON}
  /// <summary>Befehle auf Tasten im Baum, die das Fenster ausführt (Enter geht die Fläche selbst an).</summary>
  TAtlasSelfTestTreeCommand = (OpenLocation, RunSelected, RunFailed, OpenFile);
{$SCOPEDENUMS OFF}

  TAtlasSelfTestTreePane = class(TComponent)
  private
    FFrame: TWinControl;
    FMeasure: TAtlasSelfTestMeasure;
    FArea: TPanel;
    FTree: TTreeView;
    FEmpty: TAtlasWrapLabel;
    FDots: TAtlasSelfTestDots;
    FFill: TAtlasSelfTestTreeFill;
    FOnSelect: TProc;
    FOnOpenLocation: TProc<Integer>;
    FOnCommand: TProc<TAtlasSelfTestTreeCommand>;
    /// <summary>Baut die Fläche, die Baum und Leertext teilen.</summary>
    procedure BuildArea;
    /// <summary>Baut den Baum (nur lesbar, Mehrfachauswahl, Punktbilder) und verdrahtet seine Ereignisse.</summary>
    procedure BuildTree;
    /// <summary>Baut den Leertext, der die leere Liste ersetzt.</summary>
    procedure BuildEmpty;
    /// <summary>Baum oder Leertext zeigen; der Leertext unterscheidet „keine Szenarien“ und „kein Treffer“.</summary>
    procedure UpdateEmpty;
    /// <summary>Enter oder Doppelklick: Bereich auf- oder zuklappen, bei einem Szenario OnOpenLocation
    /// melden.</summary>
    procedure OpenLocation;
    /// <summary>Doppelklick im Baum: wie Enter (OpenLocation).</summary>
    procedure TreeDblClick(Sender: TObject);
    /// <summary>Taste im Baum: Enter geht zur Stelle, andere Kürzel meldet OnCommand; die Taste ist dann
    /// verbraucht.</summary>
    procedure TreeKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Auswahl geändert: OnSelect melden, außer während des Füllens.</summary>
    procedure TreeChange(Sender: TObject; Node: TTreeNode);
    /// <summary>Bereich aufgeklappt: Zustand für den nächsten Neuaufbau merken.</summary>
    procedure TreeExpanded(Sender: TObject; Node: TTreeNode);
    /// <summary>Bereich zugeklappt: Zustand für den nächsten Neuaufbau merken.</summary>
    procedure TreeCollapsed(Sender: TObject; Node: TTreeNode);
    /// <summary>Zeichnet Zeilen in den Farben des Themas und die Zeit rechtsbündig in der zweiten Spalte.</summary>
    procedure TreeAdvancedCustomDrawItem(Sender: TCustomTreeView; Node: TTreeNode; State: TCustomDrawState;
      Stage: TCustomDrawStage; var PaintImages, DefaultDraw: Boolean);
    procedure DrawTime(ATree: TCustomTreeView; ANode: TTreeNode; const AText: string);
  public
    /// <summary>Baut die Fläche als Mitte von AFrame (nach den oberen Leisten, vor den unteren Teilen).</summary>
    constructor Create(AFrame: TWinControl; AMeasure: TAtlasSelfTestMeasure); reintroduce;
    /// <summary>Neuer Stand mit den Filtern „nur fehlgeschlagene“ und Suchtext; der Baum ändert sich erst mit Fill.
    /// </summary>
    procedure SetModel(const AScenarios: TArray<TAtlasScenario>; const AResults: TArray<TAtlasScenarioResult>;
      AOnlyFailed: Boolean; const ASearch: string);
    /// <summary>Baum neu füllen (braucht das Fenster); Auswahl, Fokus und Aufklappzustand bleiben.</summary>
    procedure Fill;
    /// <summary>Indizes der gewählten Szenarien (bei einem Bereich die gezeigten darunter), ohne doppelte.</summary>
    function SelectedScenarios: TArray<Integer>;
    /// <summary>Index des Szenarios mit dem Fokus; -1 bei einem Bereich oder ohne.</summary>
    function FocusedScenario: Integer;
    /// <summary>Punktbilder nach einem Themenwechsel neu zeichnen.</summary>
    procedure ThemeChanged;
    /// <summary>Punktbilder nach einem DPI-Wechsel (Faktor AM / AD) neu zeichnen.</summary>
    procedure ScaleChanged(AM, AD: Integer);
    /// <summary>Der Baum Bereich → Szenario.</summary>
    property Tree: TTreeView read FTree;
    /// <summary>Die Fläche aus Baum und Leertext (für die Rechnung der Höhen).</summary>
    property Area: TPanel read FArea;
    /// <summary>Die Auswahl im Baum hat sich geändert.</summary>
    property OnSelect: TProc read FOnSelect write FOnSelect;
    /// <summary>Enter oder Doppelklick auf ein Szenario: Index des Szenarios.</summary>
    property OnOpenLocation: TProc<Integer> read FOnOpenLocation write FOnOpenLocation;
    /// <summary>Kürzel im Baum, die das Fenster ausführt (Ausgewählte, Fehlgeschlagene, Szenariodatei
    /// öffnen).</summary>
    property OnCommand: TProc<TAtlasSelfTestTreeCommand> read FOnCommand write FOnCommand;
  end;

implementation

uses
  Winapi.Windows,
  System.Types,
  System.UITypes,
  Vcl.Graphics,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Layout,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Texts,
  Atlas.Vcl.Theme.Service;

type
  TId = TAtlasSelfTestHostingTextId;

/// <summary>Der Befehl zu einer Taste im Baum; False bei einer anderen Taste.</summary>
function KeyCommand(AKey: Word; AShift: TShiftState; out ACommand: TAtlasSelfTestTreeCommand): Boolean;
begin
  Result := True;
  if (AKey = VK_RETURN) and (AShift = []) then
  begin
    ACommand := TAtlasSelfTestTreeCommand.OpenLocation;
  end
  else if (AKey = Ord('R')) and (AShift = [ssCtrl]) then
  begin
    ACommand := TAtlasSelfTestTreeCommand.RunSelected;
  end
  else if (AKey = Ord('F')) and (AShift = [ssCtrl]) then
  begin
    ACommand := TAtlasSelfTestTreeCommand.RunFailed;
  end
  else if (AKey = VK_F4) and (AShift = []) then
  begin
    ACommand := TAtlasSelfTestTreeCommand.OpenFile;
  end
  else
  begin
    ACommand := TAtlasSelfTestTreeCommand.OpenLocation;
    Result := False;
  end;
end;

{ TAtlasSelfTestTreePane }

constructor TAtlasSelfTestTreePane.Create(AFrame: TWinControl; AMeasure: TAtlasSelfTestMeasure);
begin
  inherited Create(AFrame);
  FFrame := AFrame;
  FMeasure := AMeasure;
  FDots := TAtlasSelfTestDots.Create(AFrame);
  FDots.Rebuild(FMeasure.Scaled(TAtlasSelfTestLayout.cIconSize));
  BuildArea;
  BuildTree;
  BuildEmpty;
  FFill := TAtlasSelfTestTreeFill.Create(FTree);
end;

procedure TAtlasSelfTestTreePane.BuildArea;
begin
  // Baum und Leertext teilen sich eine Fläche; der Leertext ersetzt die leere Liste.
  FArea := TPanel.Create(FFrame);
  FArea.BevelOuter := bvNone;
  FArea.ShowCaption := False;
  FArea.Align := alClient;
  FArea.Parent := FFrame;
end;

procedure TAtlasSelfTestTreePane.BuildTree;
begin
  FTree := TTreeView.Create(FFrame);
  FTree.Align := alClient;
  FTree.ReadOnly := True;
  FTree.HideSelection := False;
  FTree.RowSelect := True;
  FTree.MultiSelect := True;
  FTree.MultiSelectStyle := [msControlSelect, msShiftSelect];
  FTree.Images := FDots.Images;
  FTree.OnDblClick := TreeDblClick;
  FTree.OnKeyDown := TreeKeyDown;
  FTree.OnChange := TreeChange;
  FTree.OnExpanded := TreeExpanded;
  FTree.OnCollapsed := TreeCollapsed;
  FTree.OnAdvancedCustomDrawItem := TreeAdvancedCustomDrawItem;
  FTree.Parent := FArea;
end;

procedure TAtlasSelfTestTreePane.BuildEmpty;
var
  mGap: Integer;
begin
  mGap := FMeasure.Scaled(TAtlasSelfTestLayout.cGap);
  FEmpty := TAtlasWrapLabel.Create(FFrame);
  FEmpty.AutoSize := False;
  FEmpty.AlignWithMargins := True;
  FEmpty.Margins.SetBounds(mGap, mGap, mGap, mGap);
  FEmpty.Align := alClient;
  FEmpty.Visible := False;
  TAtlasUiTheme.UseFontColor(FEmpty, clGrayText);
  FEmpty.Parent := FArea;
end;

procedure TAtlasSelfTestTreePane.SetModel(const AScenarios: TArray<TAtlasScenario>;
  const AResults: TArray<TAtlasScenarioResult>; AOnlyFailed: Boolean; const ASearch: string);
begin
  FFill.SetModel(AScenarios, AResults, AOnlyFailed, ASearch);
end;

procedure TAtlasSelfTestTreePane.UpdateEmpty;
begin
  FEmpty.Visible := not FFill.HasRows;
  FTree.Visible := FFill.HasRows;
  if FFill.ScenarioCount = 0 then
  begin
    FEmpty.Caption := TAtlasSelfTestHostingTexts.Text(TId.Empty);
  end
  else
  begin
    FEmpty.Caption := TAtlasSelfTestHostingTexts.Text(TId.NoMatch);
  end;
end;

procedure TAtlasSelfTestTreePane.Fill;
begin
  FFill.Fill;
  UpdateEmpty;
end;

function TAtlasSelfTestTreePane.SelectedScenarios: TArray<Integer>;
begin
  Result := FFill.SelectedScenarios;
end;

function TAtlasSelfTestTreePane.FocusedScenario: Integer;
begin
  Result := FFill.FocusedScenario;
end;

procedure TAtlasSelfTestTreePane.ThemeChanged;
begin
  FDots.Rebuild(FDots.Images.Width);
  FTree.Invalidate;
end;

procedure TAtlasSelfTestTreePane.ScaleChanged(AM, AD: Integer);
begin
  FDots.Rebuild(MulDiv(FDots.Images.Width, AM, AD));
end;

procedure TAtlasSelfTestTreePane.OpenLocation;
var
  mScenario: Integer;
begin
  if (not FTree.HandleAllocated) or (FTree.Selected = nil) then
  begin
    Exit;
  end;
  if FFill.IsArea(FTree.Selected) then
  begin
    FTree.Selected.Expanded := not FTree.Selected.Expanded;
    Exit;
  end;
  mScenario := FFill.ScenarioOf(FTree.Selected);
  if (mScenario >= 0) and Assigned(FOnOpenLocation) then
  begin
    FOnOpenLocation(mScenario);
  end;
end;

procedure TAtlasSelfTestTreePane.TreeDblClick(Sender: TObject);
begin
  OpenLocation;
end;

procedure TAtlasSelfTestTreePane.TreeKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  mCommand: TAtlasSelfTestTreeCommand;
begin
  if not KeyCommand(Key, Shift, mCommand) then
  begin
    Exit;
  end;
  Key := 0;
  if mCommand = TAtlasSelfTestTreeCommand.OpenLocation then
  begin
    OpenLocation;
  end
  else if Assigned(FOnCommand) then
  begin
    FOnCommand(mCommand);
  end;
end;

procedure TAtlasSelfTestTreePane.TreeChange(Sender: TObject; Node: TTreeNode);
begin
  if (not FFill.Filling) and Assigned(FOnSelect) then
  begin
    FOnSelect();
  end;
end;

procedure TAtlasSelfTestTreePane.TreeExpanded(Sender: TObject; Node: TTreeNode);
begin
  FFill.Remember(Node, True);
end;

procedure TAtlasSelfTestTreePane.TreeCollapsed(Sender: TObject; Node: TTreeNode);
begin
  FFill.Remember(Node, False);
end;

procedure TAtlasSelfTestTreePane.TreeAdvancedCustomDrawItem(Sender: TCustomTreeView; Node: TTreeNode;
  State: TCustomDrawState; Stage: TCustomDrawStage; var PaintImages, DefaultDraw: Boolean);
var
  mText: string;
begin
  PaintImages := True;
  DefaultDraw := True;
  // Fläche und Schrift über den Stil: Systemfarben auf der Canvas wären im dunklen IDE-Thema hell.
  TAtlasUiTheme.RowColors(Sender.Canvas, Sender, Node.Selected, False);
  if Stage <> cdPostPaint then
  begin
    Exit;
  end;
  mText := FFill.TimeText(Node);
  if mText <> '' then
  begin
    DrawTime(Sender, Node, mText);
  end;
end;

/// <summary>Zeit rechtsbündig in der zweiten Spalte am rechten Rand; die Spalte deckt den Rest der Zeile ab, der
/// Text davor gibt also nach.</summary>
procedure TAtlasSelfTestTreePane.DrawTime(ATree: TCustomTreeView; ANode: TTreeNode; const AText: string);
var
  mItem, mColumn, mTextRect: TRect;
  mWidth: Integer;
begin
  mItem := ANode.DisplayRect(False);
  mWidth := FMeasure.Scaled(TAtlasSelfTestLayout.TimeColumnWidth(FMeasure.Unscaled(ATree.Canvas.TextWidth(AText)),
    TAtlasSelfTestLayout.cGap));
  mColumn := TRect.Create(ATree.ClientWidth - mWidth, mItem.Top, ATree.ClientWidth, mItem.Bottom);
  TAtlasUiTheme.RowColors(ATree.Canvas, ATree, ANode.Selected, False);
  ATree.Canvas.FillRect(mColumn);
  TAtlasUiTheme.RowColors(ATree.Canvas, ATree, ANode.Selected, True);
  ATree.Canvas.Brush.Style := bsClear;
  mTextRect := mColumn;
  Dec(mTextRect.Right, FMeasure.Scaled(TAtlasSelfTestLayout.cGap));
  DrawText(ATree.Canvas.Handle, PChar(AText), Length(AText), mTextRect,
    DT_RIGHT or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX);
end;

end.
