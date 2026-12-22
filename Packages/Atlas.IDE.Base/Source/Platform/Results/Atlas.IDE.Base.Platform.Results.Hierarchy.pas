/// <summary>Hierarchien im Ergebnisfenster: Ebenen beim Aufklappen nachladen, Aufrufe auch als Diagramm.</summary>
/// <remarks>
/// Hierarchien im Ergebnisfenster (#400): Aufrufer, Aufrufe, Vorfahren und Nachfahren laden ihre nächste Ebene erst
/// beim Aufklappen über OnExpand. Erschlossene Aufrufer (#1119) tragen ≈ und ihren Grund.
/// Aufrufhierarchien (#1122) lassen sich als Diagramm zeigen: Umschalter „Diagramm“ in der Titelzeile (nur mit
/// DiagramAllowed, also callHierarchy.diagram), darunter eine Leiste mit Richtung (ausgehend oder eingehend, lädt mit
/// denselben Wurzeln neu), „Nur Projekt-Units“, „Einpassen“ und „Als HTML speichern …“; die Ansicht selbst ist
/// TAtlasCallDiagramView, ihre Ebenen kommen über OnExpand wie im Baum.
/// OnExpand antwortet aus dem Hintergrund: Der aufgeklappte Knoten zeigt „…“, bis die Ebene da ist; gibt es keine,
/// verschwindet das Aufklappzeichen.</remarks>
unit Atlas.IDE.Base.Platform.Results.Hierarchy;

interface

uses
  System.SysUtils,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Vcl.ExtCtrls,
  Atlas.Plugin.Lsp.Contract,
  Atlas.IDE.Base.Platform.Results.CallDiagram,
  Atlas.IDE.Base.Platform.Results.View;

type
  /// <summary>Nächste Ebene, gleich oder später über ADone; derselbe Typ wie beim Diagramm.</summary>
  TAtlasHierarchyExpand = TAtlasCallLoad;

  /// <summary>Steuerelemente des Aufrufdiagramms (#1122).</summary>
  TAtlasResultsDiagramControls = record
    Toggle: TCheckBox;
    Bar: TFlowPanel;
    Outgoing: TRadioButton;
    Incoming: TRadioButton;
    ProjectOnly: TCheckBox;
    Fit: TButton;
    Save: TButton;
    Diagram: TAtlasCallDiagramView;
  end;

  TAtlasResultsHierarchyPart = class(TAtlasResultsPart)
  private
    FControls: TAtlasResultsDiagramControls;
    FRoots: TArray<TAtlasHierarchyItem>;
    FDirection: TAtlasHierarchyDirection;
    FDiagramAllowed: Boolean;
    FUpdating: Boolean;
    FTitle: string;
    FOnExpand: TAtlasHierarchyExpand;
    /// <summary>Legt die Leiste des Diagramms an: Richtung, Filter, Einpassen und HTML.</summary>
    procedure CreateBar;
    /// <summary>Legt die Diagrammansicht an, anfangs verborgen.</summary>
    procedure CreateDiagram;
    /// <summary>Hängt die Einträge AItems unter AParent; jede Zeile lädt beim Aufklappen nach.</summary>
    procedure AddHierarchy(AParent: TTreeNode; const AItems: TArray<TAtlasHierarchyItem>);
    /// <summary>Lädt die nächste Ebene von AItem in Richtung ADirection über OnExpand; ohne Ereignis leer.</summary>
    procedure Load(ADirection: TAtlasHierarchyDirection; const AItem: TAtlasHierarchyItem;
      const ADone: TAtlasCallLoaded);
    /// <summary>Ebene zum Knoten mit der Ladekennung ALoadId ist da.</summary>
    procedure Loaded(ALoadId: Integer; const AChildren: TArray<TAtlasHierarchyItem>);
    /// <summary>True bei Aufrufern oder Aufrufen.</summary>
    function IsCallHierarchy: Boolean;
    /// <summary>Zeigt Umschalter und Leiste, wenn ein Diagramm möglich ist.</summary>
    procedure UpdateControls;
    /// <summary>Schreibzugriff: Diagramm erlaubt; ohne Erlaubnis wieder die Liste.</summary>
    procedure SetDiagramAllowed(AValue: Boolean);
    /// <summary>True, wenn das Diagramm zu sehen ist.</summary>
    function GetShowsDiagram: Boolean;
    /// <summary>Zeigt das Diagramm oder die Liste, das Diagramm nur, wenn es möglich ist.</summary>
    procedure SetShowsDiagram(AValue: Boolean);
    /// <summary>Schreibzugriff auf IsProjectFile.</summary>
    procedure SetIsProjectFile(const AValue: TFunc<string, Boolean>);
    /// <summary>Umschalter Liste oder Diagramm geklickt.</summary>
    procedure ToggleClick(Sender: TObject);
    /// <summary>Andere Richtung gewählt.</summary>
    procedure DirectionClick(Sender: TObject);
    /// <summary>Filter „nur Projekt“ umgeschaltet.</summary>
    procedure ProjectOnlyClick(Sender: TObject);
    /// <summary>Knopf: Diagramm einpassen.</summary>
    procedure FitClick(Sender: TObject);
    /// <summary>Knopf: Diagramm als HTML speichern.</summary>
    procedure SaveClick(Sender: TObject);
  protected
    procedure Reset; override;
    function Expand(ANode: TTreeNode; const AData: TAtlasResultsNode; var AAllowExpansion: Boolean): Boolean;
      override;
  public
    /// <summary>Teil der Ansicht AView mit Umschalter, Leiste und Diagramm.</summary>
    constructor Create(AView: TAtlasResultsView);
    /// <summary>Wurzeln einer Hierarchie; die erste Ebene wird gleich geladen.</summary>
    procedure Show(const ATitle: string; ADirection: TAtlasHierarchyDirection;
      const ARoots: TArray<TAtlasHierarchyItem>); overload;
    /// <summary>Wie oben; AAsDiagram: Aufrufhierarchie gleich als Diagramm (#1122, nur mit DiagramAllowed).</summary>
    procedure Show(const ATitle: string; ADirection: TAtlasHierarchyDirection;
      const ARoots: TArray<TAtlasHierarchyItem>; AAsDiagram: Boolean); overload;
    /// <summary>Aufrufhierarchie in Richtung ADirection mit denselben Wurzeln neu laden (Baum und Diagramm).</summary>
    procedure SwitchDirection(ADirection: TAtlasHierarchyDirection);
    /// <summary>Diagramm als eigenständige HTML-Datei (#1122) mit dem Titel des Fensters.</summary>
    function DiagramHtml: string;
    /// <summary>Diagramm erlaubt (callHierarchy.diagram, #1122); aus: Umschalter fehlt, nur der Baum.</summary>
    property DiagramAllowed: Boolean read FDiagramAllowed write SetDiagramAllowed;
    /// <summary>Zeigt gerade das Aufrufdiagramm statt des Baums.</summary>
    property ShowsDiagram: Boolean read GetShowsDiagram write SetShowsDiagram;
    /// <summary>Gehört die Datei zu einem Projekt der Gruppe („Nur Projekt-Units“)? nil: alle. Nur schreibbar, der
    /// Wert liegt im Diagramm.</summary>
    property IsProjectFile: TFunc<string, Boolean> write SetIsProjectFile; // lsp-ignore: write-only-property
    /// <summary>Gezeigte Richtung.</summary>
    property Direction: TAtlasHierarchyDirection read FDirection;
    /// <summary>Steuerelemente des Diagramms.</summary>
    property Controls: TAtlasResultsDiagramControls read FControls;
    /// <summary>Lädt die nächste Ebene eines Eintrags.</summary>
    property OnExpand: TAtlasHierarchyExpand read FOnExpand write FOnExpand;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  Vcl.Controls,
  Vcl.Dialogs,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Results.Strings,
  Atlas.Plugin.Results.Texts;

const
  /// <summary>Breite des Häkchens „nur Projekt“ bei 96 dpi.</summary>
  cProjectOnlyWidth = 140;
  /// <summary>Breite des Knopfs „Einpassen“ bei 96 dpi.</summary>
  cFitWidth = 90;
  /// <summary>Breite des Knopfs „Speichern“ bei 96 dpi.</summary>
  cSaveWidth = 150;
  /// <summary>Breiten bei 96 dpi: Umschalter Liste/Diagramm, Richtungen „ausgehend“ und „eingehend“.</summary>
  cToggleWidth = 90;
  cOutgoingWidth = 160;
  cIncomingWidth = 150;

{ TAtlasResultsHierarchyPart }

constructor TAtlasResultsHierarchyPart.Create(AView: TAtlasResultsView);
begin
  inherited Create(AView);
  // Umschalter Liste/Diagramm (#1122), nur bei Aufrufhierarchien.
  FControls.Toggle := TAtlasResultsControls.Check(AView.Host, AView.Header, alRight, cToggleWidth,
    TAtlasResultsStrings.Text(TAtlasResultsTextId.CallDiagramToggle), ToggleClick);
  FControls.Toggle.Visible := False;
  CreateBar;
  CreateDiagram;
end;

procedure TAtlasResultsHierarchyPart.SetDiagramAllowed(AValue: Boolean);
begin
  FDiagramAllowed := AValue;
  if not AValue then
  begin
    SetShowsDiagram(False);
  end
  else
  begin
    UpdateControls;
  end;
end;

function TAtlasResultsHierarchyPart.GetShowsDiagram: Boolean;
begin
  Result := FControls.Diagram.Visible;
end;

procedure TAtlasResultsHierarchyPart.SetShowsDiagram(AValue: Boolean);
var
  mShow: Boolean;
begin
  mShow := AValue and FDiagramAllowed and IsCallHierarchy;
  FUpdating := True;
  try
    FControls.Toggle.Checked := mShow;
  finally
    FUpdating := False;
  end;
  // Erst beim Umschalten laden; ein Wechsel zurück zum Baum behält die geladenen Ebenen nicht.
  if mShow then
  begin
    FControls.Diagram.ProjectOnly := FControls.ProjectOnly.Checked;
    FControls.Diagram.ShowRoots(FDirection, FRoots);
  end;
  UpdateControls;
  if mShow and FControls.Diagram.CanFocus and FControls.Diagram.Showing then
  begin
    FControls.Diagram.SetFocus;
  end;
end;

procedure TAtlasResultsHierarchyPart.SetIsProjectFile(const AValue: TFunc<string, Boolean>);
begin
  FControls.Diagram.IsProjectFile := AValue;
end;

procedure TAtlasResultsHierarchyPart.Reset;
begin
  // Andere Listen zeigen immer den Baum; der Umschalter behält seinen Stand für die nächste Aufrufhierarchie.
  FRoots := nil;
  UpdateControls;
end;

/// <summary>Antwort für den Knoten mit ALoadId an APart.Loaded.</summary>
function LoadedFor(APart: TAtlasResultsHierarchyPart; ALoadId: Integer): TAtlasCallLoaded;
begin
  Result :=
    procedure(const AChildren: TArray<TAtlasHierarchyItem>)
    begin
      APart.Loaded(ALoadId, AChildren);
    end;
end;

function TAtlasResultsHierarchyPart.Expand(ANode: TTreeNode; const AData: TAtlasResultsNode;
  var AAllowExpansion: Boolean): Boolean;
begin
  Result := AData.Kind = TAtlasResultsNodeKind.Hierarchy;
  if not Result then
  begin
    Exit;
  end;
  // Der Platzhalter „…“ bleibt stehen, bis die Ebene da ist; kommt sie gleich, ersetzt Loaded ihn schon hier.
  Load(FDirection, AData.Item, LoadedFor(Self, View.BeginLoad(ANode)));
  AAllowExpansion := ANode.HasChildren;
end;

procedure TAtlasResultsHierarchyPart.Loaded(ALoadId: Integer; const AChildren: TArray<TAtlasHierarchyItem>);
var
  mNode: TTreeNode;
begin
  mNode := View.NodeOfLoad(ALoadId);
  if mNode = nil then
  begin
    Exit;
  end;
  View.Tree.Items.BeginUpdate;
  try
    mNode.DeleteChildren;
    AddHierarchy(mNode, AChildren);
  finally
    View.Tree.Items.EndUpdate;
  end;
end;

procedure TAtlasResultsHierarchyPart.CreateBar;
var
  mOwner: TComponent;
begin
  // Leiste des Diagramms: Richtung, Filter, Einpassen, HTML.
  mOwner := View.Host;
  // Fließende Leiste: Reihenfolge = Erzeugungsreihenfolge, bei schmalem Fenster Umbruch.
  FControls.Bar := TAtlasResultsControls.Bar(mOwner, View);
  FControls.Outgoing := TAtlasResultsControls.Radio(mOwner, FControls.Bar, cOutgoingWidth,
    TAtlasResultsStrings.Text(TAtlasResultsTextId.CallDiagramOutgoing), DirectionClick);
  FControls.Incoming := TAtlasResultsControls.Radio(mOwner, FControls.Bar, cIncomingWidth,
    TAtlasResultsStrings.Text(TAtlasResultsTextId.CallDiagramIncoming), DirectionClick);
  FControls.ProjectOnly := TAtlasResultsControls.Check(mOwner, FControls.Bar, alNone, cProjectOnlyWidth,
    TAtlasResultsStrings.Text(TAtlasResultsTextId.CallDiagramProjectOnly), nil);
  FControls.ProjectOnly.Checked := True;
  FControls.ProjectOnly.OnClick := ProjectOnlyClick;
  FControls.Fit := TAtlasResultsControls.Button(mOwner, FControls.Bar, alNone, cFitWidth,
    TAtlasResultsStrings.Text(TAtlasResultsTextId.CallDiagramFit), FitClick);
  FControls.Save := TAtlasResultsControls.Button(mOwner, FControls.Bar, alNone, cSaveWidth,
    TAtlasResultsStrings.Text(TAtlasResultsTextId.CallDiagramSaveHtml), SaveClick);
end;

procedure TAtlasResultsHierarchyPart.CreateDiagram;
begin
  FControls.Diagram := TAtlasCallDiagramView.Create(View.Host);
  FControls.Diagram.Parent := View.Host;
  FControls.Diagram.Align := alClient;
  FControls.Diagram.Visible := False;
  FControls.Diagram.Hint := TAtlasResultsStrings.Text(TAtlasResultsTextId.CallDiagramHint);
  FControls.Diagram.OnLoad := Load;
  FControls.Diagram.OnOpen :=
    procedure(const AItem: TAtlasHierarchyItem)
    begin
      if AItem.FileName <> '' then
      begin
        View.Open(TAtlasResultsNode.Place(TAtlasResultsNodeKind.Hierarchy, AItem.FileName, AItem.Line,
          AItem.Character));
      end;
    end;
end;

procedure TAtlasResultsHierarchyPart.AddHierarchy(AParent: TTreeNode; const AItems: TArray<TAtlasHierarchyItem>);
var
  mItem: TAtlasHierarchyItem;
  mData: TAtlasResultsNode;
  mNode: TTreeNode;
begin
  for mItem in AItems do
  begin
    mData := TAtlasResultsNode.Place(TAtlasResultsNodeKind.Hierarchy, mItem.FileName, mItem.Line, mItem.Character);
    mData.Item := mItem;
    mData.Hint := mItem.Confidence.Explanation;
    mNode := View.AddNode(AParent, TAtlasResultsTexts.HierarchyText(mItem), mData);
    // Platzhalter, damit sich der Knoten aufklappen lässt; geladen wird erst dann.
    View.AddNode(mNode, '…', TAtlasResultsNode.Create(TAtlasResultsNodeKind.Placeholder));
  end;
end;

procedure TAtlasResultsHierarchyPart.Load(ADirection: TAtlasHierarchyDirection; const AItem: TAtlasHierarchyItem;
  const ADone: TAtlasCallLoaded);
begin
  if Assigned(FOnExpand) then
  begin
    FOnExpand(ADirection, AItem, ADone);
  end
  else
  begin
    ADone(nil);
  end;
end;

function TAtlasResultsHierarchyPart.IsCallHierarchy: Boolean;
begin
  Result := (Length(FRoots) > 0) and ((FDirection = TAtlasHierarchyDirection.Incoming) or
    (FDirection = TAtlasHierarchyDirection.Outgoing));
end;

procedure TAtlasResultsHierarchyPart.UpdateControls;
var
  mPossible, mShowing: Boolean;
begin
  mPossible := FDiagramAllowed and IsCallHierarchy;
  FControls.Toggle.Visible := mPossible;
  mShowing := mPossible and FControls.Toggle.Checked;
  FUpdating := True;
  try
    FControls.Outgoing.Checked := FDirection = TAtlasHierarchyDirection.Outgoing;
    FControls.Incoming.Checked := FDirection = TAtlasHierarchyDirection.Incoming;
  finally
    FUpdating := False;
  end;
  FControls.Bar.Visible := mShowing;
  FControls.Diagram.Visible := mShowing;
  View.Tree.Visible := not mShowing;
end;

procedure TAtlasResultsHierarchyPart.ToggleClick(Sender: TObject);
begin
  if not FUpdating then
  begin
    SetShowsDiagram(FControls.Toggle.Checked);
  end;
end;

procedure TAtlasResultsHierarchyPart.DirectionClick(Sender: TObject);
begin
  if FUpdating then
  begin
    Exit;
  end;
  if FControls.Outgoing.Checked then
  begin
    SwitchDirection(TAtlasHierarchyDirection.Outgoing);
  end
  else if FControls.Incoming.Checked then
  begin
    SwitchDirection(TAtlasHierarchyDirection.Incoming);
  end;
end;

procedure TAtlasResultsHierarchyPart.ProjectOnlyClick(Sender: TObject);
begin
  FControls.Diagram.ProjectOnly := FControls.ProjectOnly.Checked;
end;

procedure TAtlasResultsHierarchyPart.FitClick(Sender: TObject);
begin
  FControls.Diagram.FitView;
end;

procedure TAtlasResultsHierarchyPart.SaveClick(Sender: TObject);
var
  mDialog: TSaveDialog;
begin
  mDialog := TSaveDialog.Create(View.Host);
  try
    mDialog.Filter := TAtlasResultsStrings.Text(TAtlasResultsTextId.CallDiagramSaveFilter);
    mDialog.DefaultExt := 'html';
    mDialog.FileName := TAtlasStrings.Text(TAtlasTextId.CallDiagramCommand) + '.html';
    mDialog.Options := mDialog.Options + [ofOverwritePrompt, ofPathMustExist];
    if not mDialog.Execute then
    begin
      Exit;
    end;
    TFile.WriteAllText(mDialog.FileName, DiagramHtml, TEncoding.UTF8);
    View.Title.Caption := FTitle + ' · ' + TAtlasResultsStrings.Fmt(TAtlasResultsTextId.CallDiagramSaved,
      [mDialog.FileName]);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasResultsHierarchyPart.Show(const ATitle: string; ADirection: TAtlasHierarchyDirection;
  const ARoots: TArray<TAtlasHierarchyItem>);
begin
  Show(ATitle, ADirection, ARoots, False);
end;

procedure TAtlasResultsHierarchyPart.Show(const ATitle: string; ADirection: TAtlasHierarchyDirection;
  const ARoots: TArray<TAtlasHierarchyItem>; AAsDiagram: Boolean);
begin
  View.Clear(ATitle);
  FDirection := ADirection;
  FRoots := ARoots;
  View.Tree.Items.BeginUpdate;
  try
    AddHierarchy(nil, ARoots);
  finally
    View.Tree.Items.EndUpdate;
  end;
  if View.Tree.Items.Count > 0 then
  begin
    View.Tree.Selected := View.Tree.Items[0];
    View.Tree.Items[0].Expand(False);
  end;
  FTitle := ATitle;
  UpdateControls;
  if AAsDiagram or FControls.Toggle.Checked then
  begin
    SetShowsDiagram(True);
  end;
end;

procedure TAtlasResultsHierarchyPart.SwitchDirection(ADirection: TAtlasHierarchyDirection);
const
  cTitles: array[TAtlasHierarchyDirection] of TAtlasResultsTextId = (TAtlasResultsTextId.ResultsIncoming,
    TAtlasResultsTextId.ResultsOutgoing, TAtlasResultsTextId.ResultsSupertypes, TAtlasResultsTextId.ResultsSubtypes);
var
  mRoots: TArray<TAtlasHierarchyItem>;
begin
  if (Length(FRoots) = 0) or (ADirection = FDirection) then
  begin
    Exit;
  end;
  mRoots := FRoots;
  Show(TAtlasResultsStrings.Fmt(cTitles[ADirection], [mRoots[0].Name]), ADirection, mRoots, ShowsDiagram);
end;

function TAtlasResultsHierarchyPart.DiagramHtml: string;
begin
  Result := FControls.Diagram.Html(FTitle);
end;

end.
