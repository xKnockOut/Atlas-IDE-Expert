/// <summary>Baum links auf der Optionsseite „Atlas“ mit Bereichen, Unterpunkten und den Sperren durch
/// Hauptschalter.</summary>
/// <remarks>
/// Baum links auf der Optionsseite „Atlas“ (#890): Bereiche und Unterpunkte, gewählte Seite und
/// aufgeklappte Bereiche bis zum nächsten Öffnen. Dazu die Sperren durch Hauptschalter: Grund am Rahmen, Hinweis oben
/// auf der Seite, Spiegel in der Übersicht und graue Knoten.</remarks>
unit Atlas.IDE.Base.Settings.Hosting.Page.Tree;

interface

uses
  Vcl.Controls,
  Vcl.ComCtrls,
  Atlas.Text.TestSeam,
  Atlas.Plugin.Settings.Groups,
  Atlas.Plugin.Settings.NodeScope,
  Atlas.Vcl.Options.Group,
  Atlas.IDE.Base.Settings.Hosting.Page.Nodes,
  Atlas.IDE.Base.Settings.Hosting.Page.Search;

type
  TAtlasSettingsPageTree = class(TAtlasSettingsPageNodes)
  protected
    /// <summary>Bereiche und ihre Unterpunkte als Baum links (#890; vorher eine Liste).</summary>
    FTree: TTreeView;
    /// <summary>Suchfeld über dem Baum (#1884); mit Text ersetzt die Trefferliste den Baum.</summary>
    FSearch: TAtlasSettingsSearchBox;
    /// <summary>Baum links und rechts daneben die Reiter der Knoten.</summary>
    procedure AddNavigation;
    /// <summary>Füllt den Baum und wählt die zuletzt gezeigte Seite.</summary>
    procedure FillTree;
    /// <summary>Index der gezeigten Seite oder -1.</summary>
    function ActiveNode: Integer;
    /// <summary>Sperre der Einstellung AName.</summary>
    function LockOfName(const AName: string): TAtlasSettingsLock;
  private
    FFillingTree: Boolean;
    FScope: TAtlasSettingsNodeScope;
    /// <summary>Seiten ohne Element des Knotens (#1903), Index wie FNodePages.</summary>
    FScopeHidden: TArray<Boolean>;
    /// <summary>Modulschalter (x-module) der Einstellung AName: der eigene oder der eines Vorfahren; '' = Base.
    /// </summary>
    function ModuleOfName(const AName: string): string;
    /// <summary>True, wenn AControl zum Bereich des gewählten Knotens gehört.</summary>
    function InScope(AControl: TControl): Boolean;
    /// <summary>Zeigt in den Übersichten nur die Zeilen des gewählten Knotens.</summary>
    procedure ScopeOverviews;
    // Gewählte Seite und aufgeklappte Bereiche bis zum nächsten Öffnen; ohne verwaltete Typen, damit sie keinen
    // Speicher bis zum Entladen halten.
    class var FLastPage: Integer;
    class var FExpandedAreas: set of Byte;
    class var FStateKnown: Boolean;
    /// <summary>Knoten gewählt: zeigt seine Seite.</summary>
    procedure TreeChange(Sender: TObject; Node: TTreeNode);
    /// <summary>Knoten aufgeklappt: merkt sich das bis zum nächsten Öffnen.</summary>
    procedure TreeExpanded(Sender: TObject; Node: TTreeNode);
    /// <summary>Zeichnet abgeschaltete oder gesperrte Unterpunkte grau.</summary>
    procedure TreeCustomDrawItem(Sender: TCustomTreeView; Node: TTreeNode; State: TCustomDrawState;
      var DefaultDraw: Boolean);
    /// <summary>True, wenn die Seite AIndex im Baum steht.</summary>
    function PageShown(AIndex: Integer): Boolean;
    /// <summary>Vom Knoten ausgeblendete Seite AIndex: nur ein Bereich mit sichtbaren Unterpunkten bleibt.</summary>
    function ScopeShown(AIndex: Integer): Boolean;
    /// <summary>Hauptknoten AIndex: trifft der Filter einen Unterpunkt seines Bereichs?</summary>
    function AreaHasMatch(AIndex: Integer): Boolean;
    /// <summary>Frischt Text und Farbe der Knoten auf.</summary>
    procedure RefreshTree;
    /// <summary>Knoten der gezeigten Seiten; liefert den Knoten der Seite ASelected, sonst den ersten.</summary>
    function AddTreeNodes(ASelected: Integer): TTreeNode;
    /// <summary>Klappt die Bereiche wie beim letzten Mal auf.</summary>
    procedure ExpandAreas;
    /// <summary>Macht AWanted sichtbar und wählt ihn.</summary>
    procedure ShowWanted(AWanted: TTreeNode);
    /// <summary>True, wenn die Einstellung AName eingeschaltet ist.</summary>
    function IsOn(const AName: string): Boolean;
    /// <summary>Grund der Sperre ALock als Text.</summary>
    function LockText(const ALock: TAtlasSettingsLock): string;
    /// <summary>Sperrt die Elemente in AContainer oder gibt sie frei; sammelt Namen außerhalb in AOutside.</summary>
    procedure ApplyLocks(AContainer: TWinControl; ALocked: Boolean; var AOutside: TArray<string>);
    /// <summary>Sperrt den Rahmen AFrame samt Inhalt oder gibt ihn frei.</summary>
    procedure ApplyFrameLocks(AFrame: TAtlasSettingsGroup; ALocked: Boolean; var AOutside: TArray<string>);
    /// <summary>Gesperrt durch einen Hauptschalter, der nicht im selben Rahmen steht; dessen Grund nach AOutside.
    /// </summary>
    function RowLocked(AControl: TControl; var AOutside: TArray<string>): Boolean;
    /// <summary>True, wenn auf der Seite AIndex nichts wirkt.</summary>
    function PageGray(AIndex: Integer): Boolean;
    /// <summary>Beim Zeigen eines Reiters: die Seite Versionsverwaltung fragt einmal „Aktuelles Projekt“ ab.
    /// </summary>
    procedure SheetShown(ASheet: TTabSheet);
  public
    procedure SelectPage(AIndex: Integer); override;
    /// <summary>Knoten je Package (#1903): nur die Elemente zeigen, die AScope gehören; Seiten ohne solche fallen
    /// aus dem Baum. Nach dem Aufbau, vor dem Laden.</summary>
    procedure ApplyScope(const AScope: TAtlasSettingsNodeScope);
    /// <summary>Hat der Knoten etwas zu zeigen?</summary>
    function ScopeHasContent: Boolean;
    /// <summary>Gewählter Knoten.</summary>
    property Scope: TAtlasSettingsNodeScope read FScope;
    /// <summary>Sperren, Grund, Spiegel und graue Knoten nach den aktuellen Werten (#890).</summary>
    procedure UpdateLocks;
    /// <summary>True, wenn der Reiter ASheet grau gezeigt wird.</summary>
    function SheetGray(ASheet: TTabSheet): Boolean;
    /// <summary>Gemerkte Auswahl und aufgeklappte Bereiche vergessen (Tests).</summary>
    [TestSeam]
    class procedure ForgetTreeState; static;
    /// <summary>Baum der Bereiche und Unterpunkte links; schaltet Pages um (#890).</summary>
    property Navigation: TTreeView read FTree;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Math,
  Vcl.StdCtrls,
  Vcl.Forms,
  Vcl.Graphics,
  Vcl.ExtCtrls,
  Atlas.IDE.Base.Settings.Hosting.Texts,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.IDE.Base.Settings.Hosting.Marks,
  Atlas.IDE.Base.Settings.Hosting.Page.Host,
  Atlas.IDE.Base.Settings.Hosting.Page.General,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Vcl.Theme.Service;

const
  /// <summary>Breite der linken Spalte mit Suchfeld und Baum der Bereiche: Vorgabe und Obergrenze beim Anpassen an
  /// den längsten Knoten (#3554); breiter zieht der Teiler.</summary>
  cNavigationWidth = 176;
  cNavigationMaxWidth = 280;
  /// <summary>Kleinste Breite beim Ziehen am Teiler.</summary>
  cNavigationMinWidth = 120;
  /// <summary>Platz neben dem Text eines Knotens: Rand des Baums, Abstand vor dem Text, Rand des Panels.</summary>
  cNodeSpare = 24;

/// <summary>Breite, die der Baum ATree braucht, damit kein Knoten abgeschnitten wird: Einrückung je Stufe, Text,
/// Rand und senkrechte Bildlaufleiste. Braucht das Fenster des Baums (Items, Canvas).</summary>
function NeededTreeWidth(ATree: TTreeView): Integer;
var
  mIndex: Integer;
  mNode: TTreeNode;
begin
  Result := 0;
  ATree.Canvas.Font := ATree.Font;
  for mIndex := 0 to ATree.Items.Count - 1 do
  begin
    mNode := ATree.Items[mIndex];
    // Wurzelknoten haben mit ShowRoot den Platz des Knopfs vor sich: Stufe 0 rückt einmal ein.
    Result := Max(Result, (mNode.Level + 1) * ATree.Indent + ATree.Canvas.TextWidth(mNode.Text));
  end;
  Inc(Result, ATree.ScaleValue(cNodeSpare) + GetSystemMetrics(SM_CXVSCROLL));
end;

/// <summary>Spalte des Baums (Parent von ATree) so breit wie der längste Knoten, höchstens cNavigationMaxWidth;
/// nie schmaler als jetzt, damit eine am Teiler gezogene Breite bleibt (#3554).</summary>
procedure FitNavigationWidth(ATree: TTreeView);
var
  mColumn: TControl;
begin
  mColumn := ATree.Parent;
  mColumn.Width := Max(mColumn.Width, Min(NeededTreeWidth(ATree) + ATree.Margins.Left + ATree.Margins.Right,
    mColumn.ScaleValue(cNavigationMaxWidth)));
end;

procedure AddUnique(var AList: TArray<string>; const AText: string);
var
  mItem: string;
begin
  for mItem in AList do
  begin
    if mItem = AText then
    begin
      Exit;
    end;
  end;
  AList := AList + [AText];
end;

function PageIndexOf(ANode: TTreeNode): Integer;
begin
  Result := -1;
  if ANode <> nil then
  begin
    Result := Integer(NativeInt(ANode.Data));
  end;
end;

/// <summary>Liegt der Fokus auf dem gezeigten Reiter von APages, in den Baum ATree damit (#3298).</summary>
procedure FocusTreeOffPages(APages: TPageControl; ATree: TTreeView);
var
  mForm: TCustomForm;
begin
  mForm := GetParentForm(APages);
  if (mForm = nil) or (mForm.ActiveControl = nil) or (APages.ActivePage = nil) or
    not APages.ActivePage.ContainsControl(mForm.ActiveControl) then
  begin
    Exit;
  end;
  if ATree.Showing and ATree.CanFocus then
  begin
    ATree.SetFocus;
  end;
end;

/// <summary>Klasse des Elements mit dem Fokus im Formular von AControl, für das Protokoll; '-' ohne.</summary>
function FocusedName(AControl: TControl): string;
var
  mForm: TCustomForm;
begin
  Result := '-';
  mForm := GetParentForm(AControl);
  if (mForm <> nil) and (mForm.ActiveControl <> nil) then
  begin
    Result := mForm.ActiveControl.ClassName;
  end;
end;

{ TAtlasSettingsPageTree }

procedure TAtlasSettingsPageTree.SelectPage(AIndex: Integer);
var
  mIndex: Integer;
  mSheet: TTabSheet;
  mNode: TTreeNode;
begin
  if (AIndex < 0) or (AIndex > High(FNodePages)) then
  begin
    Exit;
  end;
  mSheet := FNodePages[AIndex].Sheet;
  // Wie ein Klick im Baum (#3298): Steht der Fokus auf dem alten Reiter, setzt TPageControl ihn beim Wechsel erst
  // auf den Reiter und wechselt nicht, wenn das misslingt. Darum zuerst der Fokus in den Baum, dann den Knoten wählen;
  // TreeChange zeigt die Seite.
  FocusTreeOffPages(FPages, FTree);
  mNode := nil;
  if ListReady(FTree) then
  begin
    for mIndex := 0 to FTree.Items.Count - 1 do
    begin
      if PageIndexOf(FTree.Items[mIndex]) = AIndex then
      begin
        mNode := FTree.Items[mIndex];
        Break;
      end;
    end;
  end;
  if mNode <> nil then
  begin
    FTree.Selected := mNode;
  end;
  if FPages.ActivePage <> mSheet then
  begin
    FPages.ActivePage := mSheet;
    SheetShown(mSheet);
  end;
  if FPages.ActivePage <> mSheet then
  begin
    TAtlasGuard.Log(Format('Optionen: Seite %s nicht gezeigt; Knoten im Baum: %s, Fokus: %s', // german-ok Protokoll
      [FNodePages[AIndex].Caption, BoolToStr(mNode <> nil, True), FocusedName(Self)]));
  end;
end;

procedure TAtlasSettingsPageTree.AddNavigation;
var
  mPanel: TPanel;
  mSplitter: TSplitter;
begin
  // Reiter je Bereich (#227); jeder stapelt seine Elemente neu von oben. Viele Reiter: in Zeilen.
  // Bereiche und Unterpunkte als Baum links (#890); die Reiter selbst bleiben unsichtbar, der Baum schaltet sie um.
  // Links: Suchfeld (#1884) über dem Baum; mit Suchtext ersetzt die Trefferliste den Baum.
  mPanel := TPanel.Create(Self);
  mPanel.Parent := Self;
  mPanel.Align := alLeft;
  mPanel.Width := mPanel.ScaleValue(cNavigationWidth);
  mPanel.BevelOuter := bvNone;
  mPanel.ParentBackground := True;
  // Teiler rechts neben dem Baum: lange Knotennamen lassen sich lesbar ziehen (#3554).
  mSplitter := TSplitter.Create(Self);
  mSplitter.Parent := Self;
  mSplitter.Align := alLeft;
  mSplitter.Left := mPanel.Left + mPanel.Width + 1;
  mSplitter.MinSize := mSplitter.ScaleValue(cNavigationMinWidth);
  mSplitter.ResizeStyle := rsUpdate;
  FSearch := TAtlasSettingsSearchBox.Create(Self, mPanel, Catalog,
    function: TAtlasSettingsGroups
    begin
      Result := FGroups;
    end);
  FSearch.OnSearching :=
    procedure(AShowing: Boolean)
    begin
      FTree.Visible := not AShowing;
    end;
  FTree := TTreeView.Create(Self);
  FTree.Parent := mPanel;
  FTree.Align := alClient;
  FTree.AlignWithMargins := True;
  FTree.ReadOnly := True;
  FTree.HideSelection := False;
  FTree.OnChange := TreeChange;
  FTree.OnExpanded := TreeExpanded;
  FTree.OnCollapsed := TreeExpanded;
  FTree.OnCustomDrawItem := TreeCustomDrawItem;
  AddPages;
end;

procedure TAtlasSettingsPageTree.FillTree;
var
  mSelected: Integer;
  mWanted: TTreeNode;
begin
  mSelected := ActiveNode;
  if (mSelected < 0) and FStateKnown then
  begin
    mSelected := FLastPage;
  end;
  FFillingTree := True;
  FTree.Items.BeginUpdate;
  try
    FTree.Items.Clear;
    mWanted := AddTreeNodes(mSelected);
    ExpandAreas;
    ShowWanted(mWanted);
  finally
    FTree.Items.EndUpdate;
    FFillingTree := False;
  end;
  RefreshTree;
  FitNavigationWidth(FTree);
end;

function TAtlasSettingsPageTree.ActiveNode: Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  if FPages.ActivePage = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to High(FNodePages) do
  begin
    if FNodePages[mIndex].Sheet = FPages.ActivePage then
    begin
      Exit(mIndex);
    end;
  end;
end;

function TAtlasSettingsPageTree.LockOfName(const AName: string): TAtlasSettingsLock;
begin
  Result := FGroups.LockOf(AName, IsOn, Part<TAtlasSettingsGeneralPart>.ExperimentalEnabled.Checked);
end;

function TAtlasSettingsPageTree.ModuleOfName(const AName: string): string;
begin
  Result := TAtlasSettingsNodeScope.ModuleOf(Catalog, FGroups, AName);
end;

function TAtlasSettingsPageTree.InScope(AControl: TControl): Boolean;
var
  mNames, mModules: TArray<string>;
  mName: string;
begin
  mNames := FMarks.NamesOf(AControl);
  if AControl is TWinControl then
  begin
    mNames := mNames + FMarks.NamesIn(TWinControl(AControl));
  end;
  mModules := nil;
  for mName in mNames do
  begin
    mModules := mModules + [ModuleOfName(mName)];
  end;
  Result := FScope.Includes(SectionOwnersIn(AControl), mModules);
end;

procedure TAtlasSettingsPageTree.ScopeOverviews;
var
  mIndex: Integer;
  mOverview: TAtlasSettingsGroup;
  mShown: Boolean;
  mChild: Integer;
begin
  // Übersicht „Funktionen in diesem Bereich“: nur Zeilen zu Rahmen, die der Knoten zeigt.
  for mIndex := 0 to High(FOverviewRows) do
  begin
    FOverviewRows[mIndex].Visible := FOverviewFrames[mIndex].Visible;
  end;
  for mOverview in FOverviews do
  begin
    mShown := False;
    for mIndex := 0 to High(FOverviewRows) do
    begin
      mShown := mShown or (FOverviewRows[mIndex].Visible and (FOverviewRows[mIndex].Parent <> nil) and
        ((FOverviewRows[mIndex].Parent = mOverview) or (FOverviewRows[mIndex].Parent.Parent = mOverview)));
    end;
    mOverview.Visible := mShown;
    if mShown then
    begin
      mOverview.AdjustHeight;
      // Hauptknoten mit Übersicht: zeigen, auch wenn er selbst nichts hat.
      for mChild := 0 to High(FNodePages) do
      begin
        if mOverview.Parent = FNodePages[mChild].Box then
        begin
          FScopeHidden[mChild] := False;
        end;
      end;
    end;
  end;
end;

procedure TAtlasSettingsPageTree.TreeChange(Sender: TObject; Node: TTreeNode);
var
  mIndex: Integer;
begin
  mIndex := PageIndexOf(Node);
  if (mIndex < 0) or (mIndex > High(FNodePages)) or (csDestroying in ComponentState) then
  begin
    Exit;
  end;
  FPages.ActivePage := FNodePages[mIndex].Sheet;
  SheetShown(FNodePages[mIndex].Sheet);
  // Beim Neuaufbau des Baums wählt er selbst; gemerkt wird nur die Wahl des Nutzers.
  if FFillingTree then
  begin
    Exit;
  end;
  FLastPage := mIndex;
  FStateKnown := True;
end;

procedure TAtlasSettingsPageTree.TreeExpanded(Sender: TObject; Node: TTreeNode);
var
  mIndex, mArea: Integer;
begin
  mIndex := PageIndexOf(Node);
  if FFillingTree or (csDestroying in ComponentState) or (mIndex < 0) or (mIndex > High(FNodePages)) then
  begin
    Exit;
  end;
  mArea := FNodePages[mIndex].Area;
  if (mArea < 0) or (mArea > High(Byte)) then
  begin
    Exit;
  end;
  if Node.Expanded then
  begin
    Include(FExpandedAreas, Byte(mArea));
  end
  else
  begin
    Exclude(FExpandedAreas, Byte(mArea));
  end;
  FStateKnown := True;
end;

procedure TAtlasSettingsPageTree.TreeCustomDrawItem(Sender: TCustomTreeView; Node: TTreeNode; State: TCustomDrawState;
  var DefaultDraw: Boolean);
var
  mIndex: Integer;
begin
  DefaultDraw := True;
  // Abgeschaltete oder gesperrte Unterpunkte grau.
  mIndex := PageIndexOf(Node);
  if (mIndex >= 0) and (mIndex <= High(FNodePages)) and FNodePages[mIndex].Gray and not Node.Selected then
  begin
    // Farben aus dem Stil, sonst zeichnet die Zeile weiß bzw. schwarz (clWindow, clWindowText ohne Stil).
    TAtlasUiTheme.RowColors(Sender.Canvas, Sender, False, True);
  end;
end;

function TAtlasSettingsPageTree.PageShown(AIndex: Integer): Boolean;
begin
  if (AIndex <= High(FScopeHidden)) and FScopeHidden[AIndex] then
  begin
    Result := ScopeShown(AIndex);
  end
  else
  begin
    // Der Filter blendet Unterpunkte ohne Treffer aus.
    Result := (FMarks.Filter = sfAll) or FMarks.HasMatch(FNodePages[AIndex].Box) or AreaHasMatch(AIndex);
  end;
end;

function TAtlasSettingsPageTree.ScopeShown(AIndex: Integer): Boolean;
var
  mIndex: Integer;
begin
  // Knoten je Package (#1903): Seiten ohne Element des Knotens fallen weg; ein Bereich bleibt für seine Punkte.
  Result := False;
  if FNodePages[AIndex].Node <> '' then
  begin
    Exit;
  end;
  for mIndex := 0 to High(FNodePages) do
  begin
    if (mIndex <> AIndex) and (FNodePages[mIndex].Area = FNodePages[AIndex].Area) and
      (mIndex <= High(FScopeHidden)) and not FScopeHidden[mIndex] then
    begin
      Exit(True);
    end;
  end;
end;

function TAtlasSettingsPageTree.AreaHasMatch(AIndex: Integer): Boolean;
var
  mIndex: Integer;
begin
  // Ein Bereich bleibt, solange einer seiner Punkte trifft.
  Result := False;
  if FNodePages[AIndex].Node <> '' then
  begin
    Exit;
  end;
  for mIndex := 0 to High(FNodePages) do
  begin
    if (mIndex <> AIndex) and (FNodePages[mIndex].Area = FNodePages[AIndex].Area) and
      FMarks.HasMatch(FNodePages[mIndex].Box) then
    begin
      Exit(True);
    end;
  end;
end;

procedure TAtlasSettingsPageTree.RefreshTree;
var
  mIndex, mPage: Integer;
  mNode: TTreeNode;
  mText: string;
begin
  if not ListReady(FTree) then
  begin
    Exit;
  end;
  for mIndex := 0 to FTree.Items.Count - 1 do
  begin
    mNode := FTree.Items[mIndex];
    mPage := PageIndexOf(mNode);
    if (mPage < 0) or (mPage > High(FNodePages)) then
    begin
      Continue;
    end;
    // Punkt wie an den Einstellungen: Auf dieser Seite ist etwas geändert.
    mText := FNodePages[mPage].Caption;
    if FMarks.HasMarked(FNodePages[mPage].Box) then
    begin
      mText := TAtlasSettingsMarks.cDot + mText;
    end;
    if mNode.Text <> mText then
    begin
      mNode.Text := mText;
    end;
  end;
  FTree.Invalidate;
end;

function TAtlasSettingsPageTree.AddTreeNodes(ASelected: Integer): TTreeNode;
var
  mIndex, mArea: Integer;
  mAreaNodes: TArray<TTreeNode>;
  mNode: TTreeNode;
begin
  Result := nil;
  SetLength(mAreaNodes, Length(Sheets));
  for mIndex := 0 to High(FNodePages) do
  begin
    if not PageShown(mIndex) then
    begin
      Continue;
    end;
    mArea := FNodePages[mIndex].Area;
    if FNodePages[mIndex].Node = '' then
    begin
      mNode := FTree.Items.AddObject(nil, FNodePages[mIndex].Caption, Pointer(NativeInt(mIndex)));
      mAreaNodes[mArea] := mNode;
    end
    else
    begin
      mNode := FTree.Items.AddChildObject(mAreaNodes[mArea], FNodePages[mIndex].Caption, Pointer(NativeInt(mIndex)));
    end;
    if mIndex = ASelected then
    begin
      Result := mNode;
    end;
  end;
  if (Result = nil) and (FTree.Items.Count > 0) then
  begin
    Result := FTree.Items[0];
  end;
end;

procedure TAtlasSettingsPageTree.ExpandAreas;
var
  mIndex, mArea: Integer;
  mNode: TTreeNode;
begin
  // Aufgeklappt wie beim letzten Mal; beim ersten Öffnen der Bereich der gewählten Seite.
  for mIndex := 0 to FTree.Items.Count - 1 do
  begin
    mNode := FTree.Items[mIndex];
    if (mNode.Level = 0) and mNode.HasChildren then
    begin
      mArea := FNodePages[PageIndexOf(mNode)].Area;
      mNode.Expanded := FStateKnown and (mArea <= High(Byte)) and (Byte(mArea) in FExpandedAreas);
    end;
  end;
end;

procedure TAtlasSettingsPageTree.ShowWanted(AWanted: TTreeNode);
begin
  if AWanted = nil then
  begin
    Exit;
  end;
  if AWanted.Parent <> nil then
  begin
    AWanted.Parent.Expanded := True;
  end
  else if not FStateKnown and AWanted.HasChildren then
  begin
    AWanted.Expanded := True;
  end;
  FTree.Selected := AWanted;
  FPages.ActivePage := FNodePages[PageIndexOf(AWanted)].Sheet;
end;

function TAtlasSettingsPageTree.IsOn(const AName: string): Boolean;
var
  mControl: TControl;
begin
  // Kontrollkästchen: angehakt; Auswahl (etwa „Beim Öffnen bauen“): ein Eintrag außer dem ersten („nicht …“).
  mControl := FMarks.ControlOfName(AName);
  if mControl is TCheckBox then
  begin
    Result := TCheckBox(mControl).Checked;
  end
  else if mControl is TAtlasChoiceBox then
  begin
    Result := TAtlasChoiceBox(mControl).Choice > 0;
  end
  else
  begin
    Result := True;
  end;
end;

function TAtlasSettingsPageTree.LockText(const ALock: TAtlasSettingsLock): string;
var
  mPage, mEntry: Integer;
  mWhere, mCaption: string;
begin
  Result := '';
  case ALock.Reason of
    lrExperimental:
      Result := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsLockedExperimental);
    lrMasterOff:
      begin
        mCaption := FMarks.TextOfName(ALock.Master);
        if mCaption = '' then
        begin
          mCaption := FGroups.KeyOf(ALock.Master);
        end;
        mWhere := '';
        mPage := PageOf(FMarks.ControlOfName(ALock.Master));
        if mPage >= 0 then
        begin
          mWhere := FSheets[FNodePages[mPage].Area].Caption;
          if FNodePages[mPage].Node <> '' then
          begin
            mWhere := mWhere + ' › ' + FNodePages[mPage].Caption;
          end;
        end
        else
        begin
          mEntry := Catalog.IndexOfName(ALock.Master);
          if mEntry >= 0 then
          begin
            mWhere := Catalog.Entries[mEntry].Page;
          end;
        end;
        Result := TAtlasSettingsStrings.Fmt(TAtlasSettingsTextId.SettingsLockedMaster, [mCaption, mWhere]);
      end;
  else
    // Übrige Werte bewusst ohne Wirkung.
  end;
end;

procedure TAtlasSettingsPageTree.ApplyLocks(AContainer: TWinControl; ALocked: Boolean; var AOutside: TArray<string>);
var
  mIndex: Integer;
  mControl: TControl;
  mFrame: TAtlasSettingsGroup;
begin
  for mIndex := 0 to AContainer.ControlCount - 1 do
  begin
    mControl := AContainer.Controls[mIndex];
    if (AContainer is TAtlasSettingsGroup) and ((mControl = TAtlasSettingsGroup(AContainer).Master) or
      (mControl = TAtlasSettingsGroup(AContainer).Reason)) then
    begin
      Continue;
    end;
    if mControl is TAtlasSettingsGroup then
    begin
      mFrame := TAtlasSettingsGroup(mControl);
      if not IsOverview(mFrame) and (mFrame.Master <> nil) then
      begin
        ApplyFrameLocks(mFrame, ALocked, AOutside);
      end;
    end
    else
    begin
      SetLocked(mControl, ALocked or RowLocked(mControl, AOutside));
    end;
  end;
end;

procedure TAtlasSettingsPageTree.ApplyFrameLocks(AFrame: TAtlasSettingsGroup; ALocked: Boolean;
  var AOutside: TArray<string>);
var
  mLock: TAtlasSettingsLock;
  mMasterLocked: Boolean;
begin
  // Der Hauptschalter selbst: gesperrt durch einen Rahmen darüber, einen Schalter woanders oder experimentell.
  mLock := LockOfName(AFrame.MasterName);
  mMasterLocked := ALocked or mLock.Locked;
  SetLocked(AFrame.Master, mMasterLocked);
  if mLock.Locked and not ALocked then
  begin
    AFrame.ShowReason(LockText(mLock));
  end
  else
  begin
    AFrame.ShowReason('');
  end;
  ApplyLocks(AFrame, mMasterLocked or not IsOn(AFrame.MasterName), AOutside);
end;

function TAtlasSettingsPageTree.RowLocked(AControl: TControl; var AOutside: TArray<string>): Boolean;
var
  mAnchor: TControl;
  mLock: TAtlasSettingsLock;
  mSetting: string;
  mNames: TArray<string>;
begin
  // Zeile ohne Rahmen: ihr Hauptschalter steht auf einer anderen Seite (Grund oben auf der Seite).
  Result := False;
  mNames := FMarks.NamesWithin(AControl);
  if (Length(mNames) = 0) and FAttached.TryGetValue(AControl, mAnchor) then
  begin
    mNames := FMarks.NamesWithin(mAnchor);
  end;
  for mSetting in mNames do
  begin
    mLock := LockOfName(mSetting);
    if not mLock.Locked then
    begin
      Continue;
    end;
    Result := True;
    if mLock.Reason = lrMasterOff then
    begin
      AddUnique(AOutside, LockText(mLock));
    end;
  end;
end;

function TAtlasSettingsPageTree.PageGray(AIndex: Integer): Boolean;
var
  mBox: TScrollBox;
  mIndex: Integer;
  mControl: TControl;
  mFrame: TAtlasSettingsGroup;
  mAny: Boolean;
begin
  // Grau, wenn nichts auf der Seite wirkt: jeder Rahmen aus oder gesperrt, jede übrige Einstellung gesperrt.
  mBox := FNodePages[AIndex].Box;
  mAny := False;
  for mIndex := 0 to mBox.ControlCount - 1 do
  begin
    mControl := mBox.Controls[mIndex];
    if mControl is TAtlasSettingsGroup then
    begin
      mFrame := TAtlasSettingsGroup(mControl);
      if IsOverview(mFrame) or (mFrame.Master = nil) then
      begin
        Continue;
      end;
      mAny := True;
      if mFrame.Master.Enabled and IsOn(mFrame.MasterName) then
      begin
        Exit(False);
      end;
    end
    else if Length(FMarks.NamesWithin(mControl)) > 0 then
    begin
      mAny := True;
      if mControl.Enabled then
      begin
        Exit(False);
      end;
    end;
  end;
  Result := mAny;
end;

procedure TAtlasSettingsPageTree.SheetShown(ASheet: TTabSheet);
var
  mPart: TAtlasSettingsPagePart;
begin
  for mPart in FParts do
  begin
    mPart.SheetShown(ASheet);
  end;
end;

procedure TAtlasSettingsPageTree.ApplyScope(const AScope: TAtlasSettingsNodeScope);
var
  mIndex, mChild: Integer;
  mBox: TScrollBox;
  mControl: TControl;
  mAny: Boolean;
begin
  FScope := AScope;
  FSearch.OwnModule := AScope.Switch;
  SetLength(FScopeHidden, Length(FNodePages));
  // InScope fragt je Element nach den Namen und Abschnitten darin: aus einem Stand, nicht je Element alle Bindungen.
  FSectionOwners.BeginQueries;
  try
    for mIndex := 0 to High(FNodePages) do
    begin
      mBox := FNodePages[mIndex].Box;
      mAny := False;
      for mChild := 0 to mBox.ControlCount - 1 do
      begin
        mControl := mBox.Controls[mChild];
        if (mControl = FNodePages[mIndex].Banner) or ((mControl is TAtlasSettingsGroup) and
          IsOverview(TAtlasSettingsGroup(mControl))) then
        begin
          Continue;
        end;
        if InScope(mControl) then
        begin
          mAny := mAny or mControl.Visible;
        end
        else
        begin
          mControl.Visible := False;
        end;
      end;
      FScopeHidden[mIndex] := not mAny;
    end;
  finally
    FSectionOwners.EndQueries;
  end;
  ScopeOverviews;
  if ListReady(FTree) then
  begin
    FillTree;
  end;
end;

function TAtlasSettingsPageTree.ScopeHasContent: Boolean;
var
  mHidden: Boolean;
begin
  for mHidden in FScopeHidden do
  begin
    if not mHidden then
    begin
      Exit(True);
    end;
  end;
  Result := Length(FScopeHidden) = 0;
end;

procedure TAtlasSettingsPageTree.UpdateLocks;
var
  mIndex: Integer;
  mOutside: TArray<string>;
begin
  if FGroups = nil then
  begin
    Exit;
  end;
  // Sperren fragen je Zeile nach den Namen darin (#2372): aus einem Stand.
  FSectionOwners.BeginQueries;
  try
    for mIndex := 0 to High(FNodePages) do
    begin
      mOutside := nil;
      ApplyLocks(FNodePages[mIndex].Box, False, mOutside);
      FNodePages[mIndex].Banner.Caption := string.Join(sLineBreak, mOutside);
      FNodePages[mIndex].Banner.Visible := Length(mOutside) > 0;
    end;
  finally
    FSectionOwners.EndQueries;
  end;
  // Spiegel in der Übersicht folgen ihrem Hauptschalter.
  FSyncing := True;
  try
    for mIndex := 0 to High(FMirrors) do
    begin
      FMirrors[mIndex].Checked := FMirrored[mIndex].Checked;
      FMirrors[mIndex].Enabled := FMirrored[mIndex].Enabled;
    end;
  finally
    FSyncing := False;
  end;
  for mIndex := 0 to High(FNodePages) do
  begin
    FNodePages[mIndex].Gray := PageGray(mIndex);
  end;
  RefreshTree;
end;

function TAtlasSettingsPageTree.SheetGray(ASheet: TTabSheet): Boolean;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FNodePages) do
  begin
    if FNodePages[mIndex].Sheet = ASheet then
    begin
      Exit(FNodePages[mIndex].Gray);
    end;
  end;
  Result := False;
end;

class procedure TAtlasSettingsPageTree.ForgetTreeState;
begin
  FStateKnown := False;
  FLastPage := 0;
  FExpandedAreas := [];
end;

end.
