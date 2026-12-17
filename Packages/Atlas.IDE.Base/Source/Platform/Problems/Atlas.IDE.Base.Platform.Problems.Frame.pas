/// <summary>Inhalt des Fensters „Atlas-Prüfung“: Werkzeugleiste, Liste der Befunde und Statuszeile.</summary>
/// <remarks>
/// Inhalt des Fensters „Atlas-Prüfung“ (#909), reine VCL. Oben die
/// Werkzeugleiste: Bereich (aktuelle Datei, aktuelles Projekt, Projektgruppe,
/// bei offener Gruppe darunter die einzelnen Projekte, #1843), je Art ein
/// Umschalter mit Anzahl, Kategorie, Gruppierung, Textfilter und rechts die
/// Anzeige „Live“ bzw. „Angehalten“. Darunter die Liste (virtuell, ohne
/// Flackern) mit den Spalten aus TAtlasFindingColumn: Icon (rotes Kreuz,
/// gelb-oranges Dreieck, blauer Kreis), Art, Kategorie, Meldung, Zeile (gekürzt,
/// Tooltip mit ganzer Zeile), Stelle, Regel und Compiler (#1024: Code, bei
/// bestätigten Befunden „Atlas + dcc“). Reihenfolge (Spaltenkopf ziehen),
/// Breite und Sichtbarkeit (Kontextmenü „Spalten“, nur Meldung, Regel und
/// Compiler) liefert ColumnsText für problems.window.columns. Mit
/// ShowCompilerCode aus (problems.showCompilerCode) fehlt die Spalte Compiler,
/// und die Meldungen stehen ohne „(wie E2035)“. Klick auf den
/// Spaltenkopf sortiert, ein zweiter kehrt um. Gruppenzeilen (▾/▸ Name, Anzahl)
/// klappen per Klick, Leertaste oder ←/→. Unten die Statuszeile.
/// Bedienung: Doppelklick oder Enter springt (OnOpen), Alt+Enter wendet die
/// Schnellkorrektur an (OnFix), Strg+C kopiert die Auswahl. Kontextmenü:
/// Gehe zu, Schnellkorrektur, „Alle sicheren Treffer von &lt;Regel&gt; korrigieren …“
/// (#1352, OnFixAll; nur mit CanFixAll, fix.bulk), „Für diese Zeile
/// unterdrücken“, „Regel einstellen…“, „Regel abschalten“, „Regel erklären“, Kopieren, „Als Auftrag für
/// KI-Assistenten kopieren“ (#2570, OnCopyPrompt, auch mehrere; Text vom Server in die Zwischenablage), Spalten,
/// Sortierung zurücksetzen. Neue Einträge werden kurz hervorgehoben.
/// Den Inhalt (SetFindings) und die Statuszeile setzt die IDE-Schicht; Auswahl,
/// Aufklappzustand und Bildlauf bleiben dabei erhalten (TAtlasFindingsView).
/// Offene Units zuerst (#1108): Umschaltknopf „Offene zuerst“ (Nadel) neben
/// der Gruppierung; die Gruppe bzw. die Zeilen der aktiven Unit hinterlegt in
/// Akzentfarbe mit Nadel und „aktiver Editor“, Trennzeilen „Geöffnet“ und
/// „Nicht geöffnet“ über die ganze Zeile, nicht geöffnete Units ausgegraut
/// (Text mit mindestens 4,5 : 1, Symbole aufgehellt in gleicher Form) und
/// voll bedienbar. Trennzeilen lassen sich nicht wählen; ↑/↓ springen über sie.
/// Wechselt die aktive Unit, bleibt die Auswahl sichtbar, ohne Auswahl steht
/// die oberste Zeile oben.
/// Fehler der IDE (#1819, problems.ideErrors): Mit ShowIdeErrors gibt es die
/// Spalte „Quelle“ (Atlas, Atlas + IDE, IDE) und rechts neben dem Textfilter
/// die Auswahl „Atlas und IDE“, „nur Atlas“, „nur IDE“; ohne fehlen beide.
/// Ereignisse, Steuerelemente und die virtuelle Liste mit Spalten und Zellen stehen in
/// Atlas.IDE.Base.Platform.Problems.FrameList, das Kontextmenü in Atlas.IDE.Base.Platform.Problems.FrameMenu; hier
/// Aufbau, Leiste und Tasten.
/// Leiste anpassen (#3541, problems.window.hiddenControls): Rechtsklick auf Leiste, Statuszeile oder Liste blendet
/// einzelne Elemente aus; Menü und Wirkung in Atlas.IDE.Base.Platform.Problems.FrameBar.
/// Nur neuer Code (#2374): Rechts neben dem Bereich der Schalter „Nur neu“ mit Klappmenü der Basis
/// (Atlas.IDE.Base.Platform.Problems.NewCodeBar); die geänderten Zeilen setzt TAtlasIdeNewCode in den Filter.
/// Die DFM ist leer, weil TCustomFrame.Create für abgeleitete Frames eine
/// Ressource verlangt; aufgebaut wird im Code.</remarks>
unit Atlas.IDE.Base.Platform.Problems.Frame;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Winapi.Windows,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Vcl.ExtCtrls,
  Vcl.Buttons,
  Vcl.ImgList,
  Vcl.Forms,
  Atlas.Plugin.Problems.Findings,
  Atlas.Plugin.Problems.ScopeProjects,
  Atlas.Plugin.Settings.ProblemsUpdate,
  Atlas.Vcl.Problems.ScopeBox,
  Atlas.IDE.Base.Platform.Problems.NewCodeBar,
  Atlas.IDE.Base.Platform.Problems.FrameMenu;

type
  TAtlasProblemsFrame = class(TAtlasProblemsFrameMenu)
  private
    /// <summary>Schalter „Nur neu“ mit Klappmenü der Basis (#2374).</summary>
    FNewCodeBar: TAtlasProblemsNewCodeBar;
    /// <summary>Leiste mit Bereich, Arten, Kategorie, Gruppierung, „Offene zuerst“ und Filter.</summary>
    procedure BuildBar;
    /// <summary>Rechter Teil der Leiste: „Offene zuerst“, Filter und „Live“.</summary>
    procedure BuildTools;
    /// <summary>Statuszeile, Symbole, Kontextmenü, Liste und Hinweis ohne Befunde.</summary>
    procedure BuildList;
    /// <summary>Filter aus dem Stand der Steuerelemente der Leiste.</summary>
    function FilterFromControls: TAtlasFindingFilter;
    /// <summary>Nach neuen Befunden: Hervorhebung neu starten, Liste neu füllen.</summary>
    procedure FindingsChanged;
    /// <summary>Hat die aktive Unit seit ABefore gewechselt: Auswahl bzw. oberste Zeile sichtbar halten.</summary>
    procedure KeepInView(const ABefore: string);
    /// <summary>Ein Steuerelement der Leiste wurde geändert: Filter übernehmen.</summary>
    procedure ControlsChanged(Sender: TObject);
    /// <summary>Anderer Bereich gewählt: Filter übernehmen und den Bereich melden.</summary>
    procedure ScopeChange(Sender: TObject);
    /// <summary>Andere Gruppierung gewählt.</summary>
    procedure GroupingChange(Sender: TObject);
    /// <summary>Umschalter geklickt, ob der erste Befund gleich geöffnet wird.</summary>
    procedure OpenFirstClick(Sender: TObject);
    /// <summary>Pfeil nach unten im Textfilter: Fokus in die Liste.</summary>
    procedure FilterKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Zeile gewählt: Befund in der Ansicht auswählen; Trennzeilen nicht.</summary>
    procedure ListSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    /// <summary>Klick in die Liste: wählt die Zeile in der Ansicht.</summary>
    procedure ListClick(Sender: TObject);
    /// <summary>Doppelklick: öffnet den Befund; Gruppen-, Trenn- und Unterzeilen nicht.</summary>
    procedure ListDblClick(Sender: TObject);
    /// <summary>Tasten in der Liste: bewegen oder eine Aktion auslösen.</summary>
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>↑/↓ über Trennzeilen hinweg; True, wenn die Taste verarbeitet ist.</summary>
    function MoveKey(AKey: Word; AShift: TShiftState): Boolean;
    /// <summary>Enter und Leertaste auf der Zeile ARow: Gruppe klappen, weitere Stellen klappen, springen, beheben.
    /// </summary>
    function EnterSpaceKey(const ARow: TAtlasFindingRow; AKey: Word; AShift: TShiftState): Boolean;
    /// <summary>← und → auf der Zeile ARow: Gruppe bzw. weitere Stellen eines Befunds auf- oder zuklappen.</summary>
    function ArrowKey(const ARow: TAtlasFindingRow; AKey: Word): Boolean;
    /// <summary>Enter, Leertaste, Links/Rechts und Strg+C; True, wenn die Taste verarbeitet ist.</summary>
    function ActionKey(AKey: Word; AShift: TShiftState): Boolean;
    /// <summary>Klick auf einen Spaltenkopf: nach dieser Spalte sortieren.</summary>
    procedure ListColumnClick(Sender: TObject; Column: TListColumn);
    /// <summary>Maustaste losgelassen: klappt Gruppen und weitere Stellen oder springt zu einer weiteren
    /// Stelle.</summary>
    procedure ListMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    /// <summary>Zeitgeber abgelaufen: Befunde gelten nicht mehr als neu.</summary>
    procedure NewTimerTick(Sender: TObject);
  protected
    procedure CreateWnd; override;
    procedure ShowSortMark; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Einstellungen übernehmen: Bereich, Gruppierung, Spalten (problems.window.columns) und
    /// Compilermeldungen.</summary>
    procedure ApplySettings(AScope: TAtlasFindingScope; AGrouping: TAtlasFindingGrouping; const AColumns: string;
      ACompiler: Boolean);
    /// <summary>Einzelprojekte in der Bereichsliste (#1843): problems.window.scopeProjects und das gespeicherte
    /// Projekt (problems.window.scopeProject; gilt nur bei Bereich „Projekt“).</summary>
    procedure ApplyScopeSettings(AShowProjects: Boolean; const AProject: string);
    /// <summary>Nur die Befunde der Art AKind im Bereich AScope zeigen (#2571, Klick auf eine Zahl der Leiste oben im
    /// Editor): Bereich wählen, nur den Knopf dieser Art drücken. Ausgeblendete Filter bleiben wirkungslos.</summary>
    procedure ShowOnly(AScope: TAtlasFindingScope; AKind: TAtlasFindingKind);
    /// <summary>Projekte der offenen Gruppe (#1843). Fehlt das gewählte Einzelprojekt, gilt das aktive Projekt und
    /// OnLayout speichert das.</summary>
    procedure SetScopeProjects(const AProjects: TArray<TAtlasScopeProject>);
    /// <summary>Offene Units zuerst (#1108): problems.window.openFirst, .closedUnits, .showCleanActive.</summary>
    procedure ApplyTierSettings(AOpenFirst: Boolean; AClosedUnits: TAtlasClosedUnits; AShowCleanActive: Boolean);
    /// <summary>Aktive und geöffnete Dateien (#1108); AActiveChecked: der Server hat die aktive Datei geliefert.
    /// Hält die Auswahl sichtbar bzw. ohne Auswahl die oberste Zeile oben, wenn die aktive Unit wechselt.</summary>
    procedure SetOpenFiles(const AActive: string; const AOpen: TArray<string>; AActiveChecked: Boolean);
    /// <summary>Neuer Stand; ACurrentFile und AFiles bestimmen den Bereich (siehe TAtlasFindingFilter).</summary>
    procedure SetFindings(const AFindings: TArray<TAtlasFinding>; const ACurrentFile: string;
      const AFiles: TArray<string>); overload;
    /// <summary>Neuer Stand samt aktiver und geöffneter Dateien in einem Schritt: ein Neuaufbau der Liste statt
    /// drei. Wirkt wie SetFindings und danach SetOpenFiles(ACurrentFile, AOpen, AActiveChecked).</summary>
    procedure SetFindings(const AFindings: TArray<TAtlasFinding>; const ACurrentFile: string;
      const AFiles, AOpen: TArray<string>; AActiveChecked: Boolean); overload;
    /// <summary>Text der Statuszeile.</summary>
    procedure SetStatus(const AText: string);
    /// <summary>Anzeige nach problems.update: „Live“, „Beim Speichern“ oder „Manuell“; ohne Live-Prüfung mit dem
    /// Knopf „Datei jetzt prüfen“.</summary>
    procedure SetUpdate(AMode: TAtlasProblemsUpdate);
    /// <summary>Markierung folgt dem Cursor (problems.window.followCursor).</summary>
    procedure FollowCursor(const AFileName: string; ALine: Integer);
    /// <summary>F8/Umschalt+F8 aus dem Editor: nächster bzw. vorheriger Befund der gefilterten Liste.</summary>
    function Step(AForward: Boolean; out AFinding: TAtlasFinding): Boolean;
    /// <summary>Schalter „Nur neu“ mit Klappmenü der Basis.</summary>
    property NewCodeBar: TAtlasProblemsNewCodeBar read FNewCodeBar;
  end;

implementation

uses
  Atlas.Vcl.Controls.FilterBar,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Controls.EmptyNote,
  Atlas.Vcl.Controls.StatusLine,
  Atlas.Plugin.Problems.FindingsView,
  System.Math,
  Winapi.CommCtrl,
  Vcl.Themes,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Platform.Problems.Texts,
  Atlas.Vcl.Theme.Service;

{$R *.dfm}

const
  /// <summary>Breite der Bereichsliste bei 96 dpi; die Klappliste wird so breit wie der längste Eintrag (#1843).
  /// </summary>
  cScopeWidth = 130;
  /// <summary>Filter „Quelle“ (#1819): Breite und Abstand zum Textfilter bei 96 dpi.</summary>
  cOriginWidth = 110;
  cOriginGap = 4;
  /// <summary>Abstand oben der Live-Anzeige in der Leiste bei 96 dpi.</summary>
  cLiveTop = 6;
  /// <summary>Hervorhebung neuer Einträge.</summary>
  cNewMs = 1500;
  cIconSize = 16;
  /// <summary>Leiste bei 96 dpi: Abstand nach der Bereichsliste und zwischen Steuerelementen, Höhe der Knöpfe,
  /// Breiten der Umschalter je Art, der Klapplisten Kategorie und Gruppierung, des Knopfs „Offene zuerst“ und des
  /// Textfilters.</summary>
  cScopeGap = 6;
  cControlGap = 4;
  cButtonHeight = 22;
  cKindWidth = 78;
  cCategoryWidth = 130;
  cGroupingWidth = 120;
  cOpenFirstWidth = 110;
  cFilterWidth = 200;
  /// <summary>Gruppe des Schalters „Nur neu“ (#2374) hinter den Arten (Ord + 1) und „Offene zuerst“ (+ 2).</summary>
  cNewCodeGroupOffset = 3;
  /// <summary>Grün der Live-Anzeige, wenn die Prüfung beim Tippen läuft.</summary>
  cLiveColor = $0050A030;

{ TAtlasProblemsFrame }

constructor TAtlasProblemsFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  // Der Name aus der DFM stört, wenn mehrere Frames denselben Besitzer haben.
  Name := '';
  FView := TAtlasFindingsView.Create;
  BuildBar;
  BuildTools;
  // Statuszeile, Symbole, Kontextmenü, Liste: in dieser Reihenfolge, die Ausrichtung hängt daran.
  BuildList;
  BuildBarMenu;
  FColumns := TAtlasFindings.ParseColumns('');
  FShowCompilerCode := True;
  BuildImages;
  BuildColumns;
  UpdateKindCaptions;
end;

destructor TAtlasProblemsFrame.Destroy;
begin
  FreeAndNil(FView);
  FreeAndNil(FScopeBox);
  inherited Destroy;
end;

procedure TAtlasProblemsFrame.ShowSortMark;
var
  mIndex, mColumn: Integer;
begin
  // Pfeil im Kopf wie bei den übrigen Listen (#3878); sortiert wird in FView.
  mColumn := -1;
  if FView.SortCustom then
  begin
    for mIndex := 0 to High(FShown) do
    begin
      if FShown[mIndex] = FView.SortColumn then
      begin
        mColumn := mIndex;
      end;
    end;
  end;
  if FList is TAtlasListView then
  begin
    TAtlasListView(FList).MarkSorted(mColumn, FView.SortDescending);
  end;
end;

procedure TAtlasProblemsFrame.CreateWnd;
var
  mCategory: Integer;
begin
  inherited CreateWnd;
  // Die Einträge der Auswahllisten brauchen ein Fenster: erst jetzt füllen, Auswahl aus dem Modell.
  mCategory := 0;
  if FView.Filter.OneCategory then
  begin
    mCategory := Ord(FView.Filter.Category) + 1;
  end;
  FUpdating := True;
  try
    FScopeBox.Fill;
    FillCombo(FCategory, FCategoryTexts, mCategory);
    FillCombo(FGrouping, FGroupingTexts, Ord(FView.Grouping));
    FillCombo(FOrigin, FOriginTexts, Ord(FView.Filter.Origin));
  finally
    FUpdating := False;
  end;
end;

procedure TAtlasProblemsFrame.BuildBar;
var
  mKind: TAtlasFindingKind;
  mButton: TSpeedButton;
  mLeft: Integer;
begin
  // Fließende Leiste: Ist das Fenster schmal, brechen die Bedienelemente in weitere Zeilen um, statt
  // abgeschnitten zu werden (vorher feste Left-Positionen in einem Panel fester Höhe).
  FBar := TFlowPanel.Create(Self);
  FBar.Parent := Self;
  FBar.Align := alTop;
  FBar.BevelOuter := bvNone;
  FBar.ShowCaption := False;
  FBar.AutoWrap := True;
  FBar.AutoSize := True;
  FBar.ParentBackground := True;

  FScope := AddCombo(cScopeWidth);
  FScope.OnChange := ScopeChange;
  FScopeBox := TAtlasProblemsScopeBox.Create(Self, FScope, TArray<string>.Create(
    TAtlasStrings.Text(TAtlasTextId.ProblemsScopeFile), TAtlasStrings.Text(TAtlasTextId.ProblemsScopeProject),
    TAtlasStrings.Text(TAtlasTextId.ProblemsScopeGroup)));
  mLeft := FScope.Left + FScope.Width + MulDiv(cScopeGap, CurrentPPI, 96);
  // Nur neu (#2374): eigene Gruppe hinter den Arten und „Offene zuerst“.
  FNewCodeBar := TAtlasProblemsNewCodeBar.CreateIn(Self, FBar, Ord(High(TAtlasFindingKind)) + cNewCodeGroupOffset,
    cButtonHeight);
  FNewCodeBar.Left := mLeft;
  Inc(mLeft, FNewCodeBar.Width + MulDiv(cControlGap, CurrentPPI, 96));
  for mKind := Low(TAtlasFindingKind) to High(TAtlasFindingKind) do
  begin
    mButton := TSpeedButton.Create(Self);
    mButton.Parent := FBar;
    mButton.AlignWithMargins := True;
    mButton.Top := MulDiv(2, CurrentPPI, 96);
    mButton.Height := MulDiv(cButtonHeight, CurrentPPI, 96);
    mButton.Width := MulDiv(cKindWidth, CurrentPPI, 96);
    mButton.Left := mLeft;
    mButton.Flat := True;
    // Je Umschalter eine eigene Gruppe: unabhängig an und aus.
    mButton.GroupIndex := Ord(mKind) + 1;
    mButton.AllowAllUp := True;
    mButton.Down := True;
    mButton.OnClick := ControlsChanged;
    FKinds[mKind] := mButton;
    Inc(mLeft, mButton.Width + MulDiv(2, CurrentPPI, 96));
  end;
  FCategoryTexts := [TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsCategoryAll),
    CategoryText(TAtlasFindingCategory.Bug), CategoryText(TAtlasFindingCategory.Vulnerability),
    CategoryText(TAtlasFindingCategory.CodeSmell), CategoryText(TAtlasFindingCategory.SecurityHotspot),
    CategoryText(TAtlasFindingCategory.Compiler), CategoryText(TAtlasFindingCategory.Other)];
  FCategory := AddCombo(cCategoryWidth);
  FCategory.Left := mLeft + MulDiv(cControlGap, CurrentPPI, 96);
  FCategory.OnChange := ControlsChanged;
  FGroupingTexts := [TAtlasStrings.Text(TAtlasTextId.ProblemsGroupNone),
    TAtlasStrings.Text(TAtlasTextId.ProblemsGroupFile), TAtlasStrings.Text(TAtlasTextId.ProblemsGroupRule),
    TAtlasStrings.Text(TAtlasTextId.ProblemsGroupCategory)];
  FGrouping := AddCombo(cGroupingWidth);
  FGrouping.Left := FCategory.Left + FCategory.Width + MulDiv(cControlGap, CurrentPPI, 96);
  FGrouping.OnChange := GroupingChange;
end;

procedure TAtlasProblemsFrame.BuildTools;
var
  mFilterBar: TAtlasFilterBar;
begin
  // Offene Units zuerst (#1108): gedrückt = an; eigene Gruppe, damit er allein an und aus geht.
  FOpenFirst := TSpeedButton.Create(Self);
  FOpenFirst.Parent := FBar;
  FOpenFirst.AlignWithMargins := True;
  FOpenFirst.Top := MulDiv(2, CurrentPPI, 96);
  FOpenFirst.Height := MulDiv(cButtonHeight, CurrentPPI, 96);
  FOpenFirst.Width := MulDiv(cOpenFirstWidth, CurrentPPI, 96);
  FOpenFirst.Left := FGrouping.Left + FGrouping.Width + MulDiv(cControlGap, CurrentPPI, 96);
  FOpenFirst.Flat := True;
  FOpenFirst.GroupIndex := Ord(High(TAtlasFindingKind)) + 2;
  FOpenFirst.AllowAllUp := True;
  FOpenFirst.Caption := cPinMark + ' ' + TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsOpenFirst);
  FOpenFirst.Hint := TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsOpenFirstHint);
  FOpenFirst.ShowHint := True;
  FOpenFirst.OnClick := OpenFirstClick;
  mFilterBar := TAtlasFilterBar.Create(Self);
  mFilterBar.Parent := FBar;
  mFilterBar.Delay := 0;
  mFilterBar.OnFilter := ControlsChanged;
  // Pfeil runter in die Liste samt erster Zeile bleibt beim Fenster.
  mFilterBar.OnEditKeyDown := FilterKeyDown;
  FFilter := mFilterBar.Edit;
  // Rand an der Leiste statt am Feld: In der fließenden Leiste zählt nur AlignWithMargins (Top wird übergangen);
  // ohne Rand saß die Filterleiste oben an der Kante und dicht am Nachbarn, höher als Auswahllisten und Knöpfe.
  FFilter.AlignWithMargins := False;
  mFilterBar.AlignWithMargins := True;
  FFilter.TextHint := TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsFilterHint);
  mFilterBar.FitToEdit;
  mFilterBar.Left := FOpenFirst.Left + FOpenFirst.Width + MulDiv(cControlGap, CurrentPPI, 96);
  mFilterBar.Width := MulDiv(cFilterWidth, CurrentPPI, 96);
  // Filter „Quelle“ (#1819): erst mit ShowIdeErrors sichtbar.
  FOriginTexts := [TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsOriginAll),
    TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsOriginAtlas),
    TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsOriginIde)];
  FOrigin := AddCombo(cOriginWidth);
  FOrigin.Left := mFilterBar.Left + mFilterBar.Width + MulDiv(cOriginGap, CurrentPPI, 96);
  FOrigin.Visible := False;
  FOrigin.OnChange := ControlsChanged;
  FLive := TLabel.Create(Self);
  FLive.Parent := FBar;
  FLive.AlignWithMargins := True;
  // Breite nach dem Text (live, beim Speichern, manuell): AutoSize, in der Leiste vertikal etwas abgesetzt.
  FLive.AutoSize := True;
  FLive.Margins.Top := MulDiv(cLiveTop, CurrentPPI, 96);
  FLive.ShowAccelChar := False;
  FLive.Caption := TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsLive);
end;

procedure TAtlasProblemsFrame.BuildList;
begin
  FStatus := TAtlasStatusLabel.Create(Self);
  FStatus.Parent := Self;

  FImages := TImageList.Create(Self);
  FImages.Width := MulDiv(cIconSize, CurrentPPI, 96);
  FImages.Height := FImages.Width;

  BuildMenu;

  FList := TAtlasListView.Create(Self);
  FList.Parent := Self;
  FList.Align := alClient;
  FList.AlignWithMargins := True;
  FList.ViewStyle := vsReport;
  FList.OwnerData := True;
  FList.RowSelect := True;
  FList.HideSelection := False;
  FList.ReadOnly := True;
  FList.MultiSelect := True;
  FList.ColumnClick := True;
  // Spaltenköpfe lassen sich ziehen (Reihenfolge).
  FList.FullDrag := True;
  FList.ShowHint := True;
  FList.SmallImages := FImages;
  FList.PopupMenu := FMenu;
  FList.OnData := ListData;
  FList.OnSelectItem := ListSelectItem;
  FList.OnClick := ListClick;
  FList.OnDblClick := ListDblClick;
  FList.OnKeyDown := ListKeyDown;
  FList.OnColumnClick := ListColumnClick;
  FList.OnInfoTip := ListInfoTip;
  FList.OnCustomDrawItem := ListCustomDrawItem;
  FList.OnMouseUp := ListMouseUp;

  FEmpty := TAtlasEmptyNote.Create(Self);
  FEmpty.Parent := Self;
  FEmpty.Caption := TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsEmpty);

  FNewTimer := TTimer.Create(Self);
  FNewTimer.Enabled := False;
  FNewTimer.Interval := cNewMs;
  FNewTimer.OnTimer := NewTimerTick;
end;

function TAtlasProblemsFrame.FilterFromControls: TAtlasFindingFilter;
var
  mKind: TAtlasFindingKind;
begin
  Result := FView.Filter;
  Result.Kinds := [];
  for mKind := Low(TAtlasFindingKind) to High(TAtlasFindingKind) do
  begin
    if FKinds[mKind].Down then
    begin
      Include(Result.Kinds, mKind);
    end;
  end;
  Result.OneCategory := FCategory.ItemIndex > 0;
  if Result.OneCategory then
  begin
    Result.Category := TAtlasFindingCategory(FCategory.ItemIndex - 1);
  end;
  Result.Text := Trim(FFilter.Text);
  Result.Origin := TAtlasFindingOrigin.All;
  if FShowIdeErrors and (FOrigin.ItemIndex > 0) then
  begin
    Result.Origin := TAtlasFindingOrigin(FOrigin.ItemIndex);
  end;
  Result := WithoutHidden(Result);
end;

procedure TAtlasProblemsFrame.FindingsChanged;
var
  mRow: TAtlasFindingRow;
  mHasNew: Boolean;
begin
  mHasNew := False;
  for mRow in FView.Rows do
  begin
    if mRow.IsNew then
    begin
      mHasNew := True;
    end;
  end;
  if mHasNew then
  begin
    // Neu starten: die Hervorhebung dauert ab dem letzten Zugang.
    FNewTimer.Enabled := False;
    FNewTimer.Enabled := True;
  end;
  Refill;
end;

procedure TAtlasProblemsFrame.KeepInView(const ABefore: string);
var
  mSelected: Integer;
begin
  if SameText(ABefore, FView.ActiveFile) or (FList.Items.Count = 0) then
  begin
    Exit;
  end;
  // Editorwechsel: Die ausgewählte Zeile bleibt sichtbar; ohne Auswahl steht die angepinnte Unit oben.
  mSelected := FView.SelectedRow;
  if (mSelected >= 0) and (FList.Items[mSelected] <> nil) then
  begin
    FList.Items[mSelected].MakeVisible(False);
  end
  else if FList.Items[0] <> nil then
  begin
    FList.Items[0].MakeVisible(False);
  end;
end;

procedure TAtlasProblemsFrame.ControlsChanged(Sender: TObject);
begin
  if FUpdating then
  begin
    Exit;
  end;
  FView.Filter := FilterFromControls;
  Refill;
end;

procedure TAtlasProblemsFrame.ScopeChange(Sender: TObject);
var
  mFilter: TAtlasFindingFilter;
begin
  if FUpdating or not FScopeBox.Pick then
  begin
    Exit;
  end;
  mFilter := FilterFromControls;
  mFilter.Scope := FScopeBox.Choice.Scope;
  FView.Filter := mFilter;
  if Assigned(FOnScope) then
  begin
    FOnScope(mFilter.Scope);
  end;
  Refill;
  if Assigned(FOnLayout) then
  begin
    FOnLayout();
  end;
end;

procedure TAtlasProblemsFrame.GroupingChange(Sender: TObject);
begin
  if FUpdating or (FGrouping.ItemIndex < 0) then
  begin
    Exit;
  end;
  FView.Grouping := TAtlasFindingGrouping(FGrouping.ItemIndex);
  Refill;
  if Assigned(FOnLayout) then
  begin
    FOnLayout();
  end;
end;

procedure TAtlasProblemsFrame.OpenFirstClick(Sender: TObject);
begin
  if FUpdating then
  begin
    Exit;
  end;
  FView.OpenFirst := FOpenFirst.Down;
  Refill;
  if Assigned(FOnLayout) then
  begin
    FOnLayout();
  end;
end;

procedure TAtlasProblemsFrame.FilterKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_DOWN) and FList.Visible and FList.CanFocus then
  begin
    Key := 0;
    FList.SetFocus;
    if (FList.ItemIndex < 0) and (FList.Items.Count > 0) then
    begin
      FList.ItemIndex := 0;
    end;
  end;
end;

procedure TAtlasProblemsFrame.ListSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
var
  mRow: TAtlasFindingRow;
begin
  if FUpdating or not Selected or (Item = nil) then
  begin
    Exit;
  end;
  // Trennzeilen (#1108) sind nicht wählbar.
  if RowAt(Item.Index, mRow) and mRow.IsSection then
  begin
    FUpdating := True;
    try
      Item.Selected := False;
    finally
      FUpdating := False;
    end;
    Exit;
  end;
  FView.Select(Item.Index);
end;

procedure TAtlasProblemsFrame.ListClick(Sender: TObject);
begin
  if FList.ItemIndex >= 0 then
  begin
    FView.Select(FList.ItemIndex);
  end;
end;

procedure TAtlasProblemsFrame.ListDblClick(Sender: TObject);
var
  mRow: TAtlasFindingRow;
begin
  // Eine Unterzeile (#2569) ist schon mit dem Klick gesprungen.
  if RowAt(FList.ItemIndex, mRow) and not mRow.IsGroup and not mRow.IsSection and not mRow.IsRelated then
  begin
    FireOpen;
  end;
end;

procedure TAtlasProblemsFrame.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if MoveKey(Key, Shift) or ActionKey(Key, Shift) then
  begin
    Key := 0;
  end;
end;

function TAtlasProblemsFrame.MoveKey(AKey: Word; AShift: TShiftState): Boolean;
var
  mNext: TAtlasFindingRow;
  mTarget, mStep: Integer;
begin
  // ↑/↓ springen über Trennzeilen (#1108); am Rand bleibt die Auswahl.
  Result := False;
  if (AKey <> VK_UP) and (AKey <> VK_DOWN) then
  begin
    Exit;
  end;
  mStep := 1;
  if AKey = VK_UP then
  begin
    mStep := -1;
  end;
  mTarget := FList.ItemIndex + mStep;
  while RowAt(mTarget, mNext) and mNext.IsSection do
  begin
    Inc(mTarget, mStep);
  end;
  Result := (mTarget <> FList.ItemIndex + mStep) and (AShift * [ssShift, ssCtrl] = []);
  if Result and RowAt(mTarget, mNext) then
  begin
    ClearListSelection;
    FList.ItemIndex := mTarget;
    FList.Items[mTarget].Focused := True;
    FList.Items[mTarget].MakeVisible(False);
    FView.Select(mTarget);
  end;
end;

function TAtlasProblemsFrame.EnterSpaceKey(const ARow: TAtlasFindingRow; AKey: Word; AShift: TShiftState): Boolean;
begin
  // Enter und Leertaste klappen Gruppen, die Leertaste auch die weiteren Stellen eines Befunds (#2569); Enter
  // öffnet bzw. behebt (Alt) einen Befund und springt in einer Unterzeile an ihre Stelle.
  Result := ARow.IsGroup or (AKey = VK_RETURN) or (ARow.RelatedCount > 0);
  if ARow.IsGroup then
  begin
    FView.Toggle(FList.ItemIndex);
    Refill;
  end
  else if (AKey = VK_SPACE) and (ARow.RelatedCount > 0) then
  begin
    FView.ToggleRelated(FList.ItemIndex);
    Refill;
  end
  else if (AKey = VK_RETURN) and (ssAlt in AShift) then
  begin
    Fire(FOnFix);
  end
  else if AKey = VK_RETURN then
  begin
    FireOpen;
  end;
end;

function TAtlasProblemsFrame.ArrowKey(const ARow: TAtlasFindingRow; AKey: Word): Boolean;
begin
  Result := ARow.IsGroup and ((AKey = VK_RIGHT) <> ARow.Expanded);
  if Result then
  begin
    FView.SetExpanded(ARow.GroupKey, AKey = VK_RIGHT);
    Refill;
  end
  else if (ARow.RelatedCount > 0) and ((AKey = VK_RIGHT) <> ARow.RelatedOpen) then
  begin
    // Weitere Stellen eines Befunds (#2569): → klappt auf, ← klappt zu.
    Result := True;
    FView.SetRelatedExpanded(FView.Finding(ARow.Finding).Key, AKey = VK_RIGHT);
    Refill;
  end
  else if ARow.IsRelated and (AKey = VK_LEFT) then
  begin
    // ← in einer Unterzeile klappt zu und wählt den Befund.
    Result := True;
    FView.ToggleRelated(FList.ItemIndex);
    Refill;
  end;
end;

function TAtlasProblemsFrame.ActionKey(AKey: Word; AShift: TShiftState): Boolean;
var
  mRow: TAtlasFindingRow;
begin
  Result := False;
  if not RowAt(FList.ItemIndex, mRow) or mRow.IsSection then
  begin
    Exit;
  end;
  case AKey of
    VK_RETURN, VK_SPACE:
      Result := EnterSpaceKey(mRow, AKey, AShift);
    VK_LEFT, VK_RIGHT:
      Result := ArrowKey(mRow, AKey);
    Ord('C'):
      begin
        Result := ssCtrl in AShift;
        if Result then
        begin
          CopySelection;
        end;
      end;
  end;
end;

procedure TAtlasProblemsFrame.ListColumnClick(Sender: TObject; Column: TListColumn);
begin
  if (Column = nil) or (Column.Index > High(FShown)) then
  begin
    Exit;
  end;
  FView.SortBy(FShown[Column.Index]);
  Refill;
end;

procedure TAtlasProblemsFrame.ListMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  mHit: TListItem;
  mRow: TAtlasFindingRow;
begin
  // Klick auf eine Gruppe klappt sie, Klick auf den Pfeil eines Befunds seine weiteren Stellen (#2569), Klick auf
  // eine weitere Stelle springt dorthin; Mehrfachauswahl mit Strg/Umschalt bleibt.
  if (Button <> mbLeft) or (Shift * [ssCtrl, ssShift] <> []) then
  begin
    Exit;
  end;
  mHit := FList.GetItemAt(X, Y);
  if (mHit = nil) or not RowAt(mHit.Index, mRow) then
  begin
    Exit;
  end;
  if mRow.IsGroup and not mRow.IsSection then
  begin
    FView.Toggle(mHit.Index);
    Refill;
  end
  else if RelatedArrowAt(X, Y) then
  begin
    FView.ToggleRelated(mHit.Index);
    Refill;
  end
  else if mRow.IsRelated then
  begin
    FView.Select(mHit.Index);
    OpenRow(mHit.Index);
  end;
end;

procedure TAtlasProblemsFrame.NewTimerTick(Sender: TObject);
begin
  FNewTimer.Enabled := False;
  FView.ClearNew;
  FList.Invalidate;
end;

procedure TAtlasProblemsFrame.ApplySettings(AScope: TAtlasFindingScope; AGrouping: TAtlasFindingGrouping;
  const AColumns: string; ACompiler: Boolean);
var
  mFilter: TAtlasFindingFilter;
begin
  FUpdating := True;
  try
    FScopeBox.Select(TAtlasScopeChoice.Create(AScope, FScopeBox.Choice.Project));
    if FGrouping.Items.Count > Ord(AGrouping) then
    begin
      FGrouping.ItemIndex := Ord(AGrouping);
    end;
  finally
    FUpdating := False;
  end;
  mFilter := FView.Filter;
  mFilter.Scope := AScope;
  mFilter.Compiler := ACompiler;
  FView.Filter := mFilter;
  FView.Grouping := AGrouping;
  FColumns := TAtlasFindings.ParseColumns(AColumns);
  BuildColumns;
  Refill;
end;

procedure TAtlasProblemsFrame.ShowOnly(AScope: TAtlasFindingScope; AKind: TAtlasFindingKind);
var
  mKind: TAtlasFindingKind;
  mFilter: TAtlasFindingFilter;
begin
  FUpdating := True;
  try
    FScopeBox.Select(TAtlasScopeChoice.Create(AScope, FScopeBox.Choice.Project));
    for mKind := Low(TAtlasFindingKind) to High(TAtlasFindingKind) do
    begin
      FKinds[mKind].Down := mKind = AKind;
    end;
  finally
    FUpdating := False;
  end;
  mFilter := FilterFromControls;
  mFilter.Scope := AScope;
  FView.Filter := mFilter;
  if Assigned(FOnScope) then
  begin
    FOnScope(AScope);
  end;
  Refill;
  if Assigned(FOnLayout) then
  begin
    FOnLayout();
  end;
end;

procedure TAtlasProblemsFrame.ApplyScopeSettings(AShowProjects: Boolean; const AProject: string);
begin
  FUpdating := True;
  try
    FScopeBox.SetShowProjects(AShowProjects);
    FScopeBox.Select(TAtlasScopeChoice.Create(FScopeBox.Choice.Scope, AProject));
  finally
    FUpdating := False;
  end;
end;

procedure TAtlasProblemsFrame.SetScopeProjects(const AProjects: TArray<TAtlasScopeProject>);
var
  mFellBack: Boolean;
begin
  FUpdating := True;
  try
    mFellBack := FScopeBox.SetProjects(AProjects);
  finally
    FUpdating := False;
  end;
  if mFellBack and Assigned(FOnLayout) then
  begin
    FOnLayout();
  end;
end;

procedure TAtlasProblemsFrame.ApplyTierSettings(AOpenFirst: Boolean; AClosedUnits: TAtlasClosedUnits;
  AShowCleanActive: Boolean);
begin
  FOpenFirst.Down := AOpenFirst;
  FView.ClosedUnits := AClosedUnits;
  FView.ShowCleanActive := AShowCleanActive;
  FView.OpenFirst := AOpenFirst;
  Refill;
end;

procedure TAtlasProblemsFrame.SetOpenFiles(const AActive: string; const AOpen: TArray<string>;
  AActiveChecked: Boolean);
var
  mBefore: string;
begin
  mBefore := FView.ActiveFile;
  FView.SetOpenFiles(AActive, AOpen, AActiveChecked);
  Refill;
  KeepInView(mBefore);
end;

procedure TAtlasProblemsFrame.SetFindings(const AFindings: TArray<TAtlasFinding>; const ACurrentFile: string;
  const AFiles: TArray<string>);
var
  mFilter: TAtlasFindingFilter;
begin
  FView.BeginUpdate;
  try
    mFilter := FView.Filter;
    mFilter.CurrentFile := ACurrentFile;
    mFilter.Files := AFiles;
    FView.Filter := mFilter;
    FView.SetFindings(AFindings);
  finally
    FView.EndUpdate;
  end;
  FindingsChanged;
end;

procedure TAtlasProblemsFrame.SetFindings(const AFindings: TArray<TAtlasFinding>; const ACurrentFile: string;
  const AFiles, AOpen: TArray<string>; AActiveChecked: Boolean);
var
  mFilter: TAtlasFindingFilter;
  mBefore: string;
begin
  mBefore := FView.ActiveFile;
  FView.BeginUpdate;
  try
    mFilter := FView.Filter;
    mFilter.CurrentFile := ACurrentFile;
    mFilter.Files := AFiles;
    FView.Filter := mFilter;
    FView.SetFindings(AFindings);
    FView.SetOpenFiles(ACurrentFile, AOpen, AActiveChecked);
  finally
    FView.EndUpdate;
  end;
  FindingsChanged;
  KeepInView(mBefore);
end;

procedure TAtlasProblemsFrame.SetStatus(const AText: string);
begin
  FStatus.Caption := AText;
end;

procedure TAtlasProblemsFrame.SetUpdate(AMode: TAtlasProblemsUpdate);
begin
  case AMode of
    TAtlasProblemsUpdate.Save:
      FLive.Caption := TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsOnSave);
    TAtlasProblemsUpdate.Manual:
      FLive.Caption := TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsManual);
  else
    FLive.Caption := TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsLive);
  end;
  if AMode = TAtlasProblemsUpdate.Live then
  begin
    FLive.Font.Color := cLiveColor;
  end
  else
  begin
    TAtlasUiTheme.UseFontColor(FLive, clGrayText);
  end;
end;

procedure TAtlasProblemsFrame.FollowCursor(const AFileName: string; ALine: Integer);
var
  mBefore: string;
begin
  mBefore := FView.SelectedKey;
  if FView.SelectAt(AFileName, ALine) and (FView.SelectedKey <> mBefore) then
  begin
    Refill;
    if (FView.SelectedRow >= 0) and (FList.Items[FView.SelectedRow] <> nil) then
    begin
      FList.Items[FView.SelectedRow].MakeVisible(False);
    end;
  end;
end;

function TAtlasProblemsFrame.Step(AForward: Boolean; out AFinding: TAtlasFinding): Boolean;
begin
  Result := FView.Step(AForward, AFinding);
  if not Result then
  begin
    Exit;
  end;
  Refill;
  if (FView.SelectedRow >= 0) and (FList.Items[FView.SelectedRow] <> nil) then
  begin
    FList.Items[FView.SelectedRow].MakeVisible(False);
  end;
end;

end.
