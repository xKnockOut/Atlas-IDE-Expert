/// <summary>Inhalt des Seitenfensters „Gliederung“: Suchfeld, Knöpfe für Sichtbarkeit, Art und Ordnung, die
/// Gliederung.</summary>
/// <remarks>
/// Inhalt des Seitenfensters „Gliederung“ (#537), reine VCL: oben das
/// Suchfeld (unscharf wie die Vervollständigung) und die Knöpfe
/// „Sichtbarkeit“, „Art“ (Menüs zum Ankreuzen) und Ordnung (Menü:
/// Quelltextreihenfolge, alphabetisch oder Aufrufe #2580), darunter die Gliederung als
/// selbst gezeichnete Liste mit Einrückung und Pfeil zum Auf- und Zuklappen.
/// Je Zeile: Zeichen der Sichtbarkeit (− # + ◆), Name, gedämpft die Art des
/// Typs bzw. „class“, „override“, „virtual“, „abstract“, und in Warnfarbe
/// „nicht implementiert“ (Name und Marke kursiv). Eltern, die nur als Rahmen
/// eines Treffers stehen, sind gedämpft.
/// Fehlende Rümpfe (#2577): Kontextmenü „Rumpf anlegen“ an einem Mitglied ohne
/// Rumpf, „Alle fehlenden Rümpfe anlegen (n)“ am Typ bzw. an seinen
/// Mitgliedern; unter der Liste der Knopf „Alle fehlenden anlegen (n)“ für den
/// Typ am Cursor (CursorAt). Beides meldet OnCreateBodies mit der Anfrage aus
/// TAtlasOutlineBodyPlan; ohne CanCreateBodies fehlen Einträge und Knopf.
/// Ordnung „Aufrufe“ (#2580): Zeilen aus TAtlasOutlineCallPlan mit den Aufrufen
/// aus SetCalls; Verweise „↗ Name (oben)“ wählen bei Klick den Eintrag, auf den
/// sie zeigen; die Kopfzeile „Daten“ lässt sich zuklappen.
/// Mehrfachauswahl (#2578): Strg+Klick, Umschalt+Klick und Umschalt+↑/↓ wählen
/// mehrere Mitglieder derselben Klasse (TAtlasOutlineMemberPlan.Restrict); das
/// Kontextmenü zeigt dann „n Mitglieder ausgewählt“ und die Umbauten, die der
/// Server für sie anbietet (OnMemberActions), ein Klick meldet OnRefactor. Neu
/// aufgebaute Zeilen (Filter, Zuklappen, neuer Stand) beginnen mit einer Auswahl.
/// Geänderte Mitglieder (#2576): Mit einem Vergleichsstand aus der
/// Versionsverwaltung steht vor neuen und geänderten Einträgen ein Punkt in der
/// Farbe der Änderungsmarke am Rand, hinter Mitgliedern „neu“ bzw. „geändert“;
/// „Zeilen gelöscht (n)“ steht am Ende eines Typs, wo sonst nichts darauf
/// hinweist. „Nur geänderte“ im Menü „Art“ blendet den Rest aus; der Wunsch
/// bleibt über den Dateiwechsel, gilt aber nur mit Vergleichsstand.
/// Umordnen (#2373): Ein Mitglied einer Klasse lässt sich ziehen; eine Linie
/// zeigt die Einfügestelle, ein Hinweis, was geschieht (TAtlasOutlineReorderPlan).
/// Loslassen meldet OnReorder (mit Strg: nur die Deklaration), Strg+Alt+↑/↓
/// ebenso, Esc bricht ab. Nur mit CanDragMembers, in Quelltextreihenfolge und
/// ohne Suchtext; sonst nennt der Hinweis den Grund.
/// Bedienung: Klick oder Enter springt zur Deklaration, Doppelklick oder
/// Strg+Enter zur Implementierung (OnOpen); Klick auf den Pfeil, ← und →
/// klappen. Im Suchfeld führt ↓ in die Liste, Enter springt zum ersten
/// Treffer, Esc leert die Suche. Kontextmenü: Zur Deklaration, Zur
/// Implementierung, Cursor folgen. HighlightAt wählt den Eintrag am Cursor,
/// ohne zu springen. Mit Suchtext ist alles aufgeklappt.
/// Die IDE-Schicht bettet den Frame in ein andockbares Fenster ein und ruft
/// SetNodes bzw. SetMessage. Die DFM ist leer, weil TCustomFrame.Create für
/// abgeleitete Frames eine Ressource verlangt; aufgebaut wird im Code.
/// Die Kette der Vorfahren liegt je Stufe in eigenen Units (#3096):
/// Frame.Parts (Steuerelemente), Frame.Rows (Zeilen und Zeichnen),
/// Frame.Plans (Aufrufe, Geerbtes, Änderungen), Frame.Bodies (RÃ¼mpfe), Frame.Members
/// (Mehrfachauswahl, Umordnen); hier Aufbau und Bedienung.</remarks>
unit Atlas.IDE.Editor.Outline.Hosting.Frame;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Menus,
  Atlas.Plugin.Outline.Model,
  Atlas.IDE.Editor.Outline.Hosting.BodyPlan,
  Atlas.IDE.Editor.Outline.Hosting.Frame.Members;

type
  TAtlasOutlineFrame = class(TAtlasOutlineFrameMembers)
  private
    FFollowCursor: Boolean;
    /// <summary>Der letzte Mausklick traf den Pfeil, nicht den Namen.</summary>
    FExpanderClick: Boolean;
    /// <summary>Linksklick auf einen Namen: der folgende OnClick springt (Pfeiltasten melden auch OnClick).</summary>
    FMouseOpen: Boolean;
    FOnOpen: TProc<Integer, Boolean>;
    FOnCreateBodies: TProc<TAtlasOutlineBodyRequest>;
    FOnSortChanged: TProc<TAtlasOutlineSort>;
    FOnFollowChanged: TProc<Boolean>;
    procedure BuildBar;
    procedure BuildMenus;
    procedure BuildList;
    /// <summary>Suchtext geändert: Liste neu filtern.</summary>
    procedure SearchChange(Sender: TObject);
    /// <summary>Tasten im Suchfeld: ↓ in die Liste, Enter springt zum ersten Treffer, Esc leert.</summary>
    procedure SearchKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Menü „Sichtbarkeit“ unter dem Knopf öffnen.</summary>
    procedure VisibilityClick(Sender: TObject);
    /// <summary>Menü „Art“ unter dem Knopf öffnen.</summary>
    procedure KindClick(Sender: TObject);
    /// <summary>Menü der Ordnung unter dem Knopf öffnen.</summary>
    procedure SortClick(Sender: TObject);
    /// <summary>Ordnung gewählt: übernehmen und melden.</summary>
    procedure SortItemClick(Sender: TObject);
    /// <summary>Sichtbarkeit an- oder abgewählt; „Alle“ hebt die Auswahl auf.</summary>
    procedure VisibilityItemClick(Sender: TObject);
    /// <summary>Art an- oder abgewählt; „Alle“ hebt die Auswahl auf.</summary>
    procedure KindItemClick(Sender: TObject);
    /// <summary>Maus gedrückt: Knopf klappt auf oder zu, ein Klick auf den Namen bereitet Springen und Ziehen
    /// vor.</summary>
    procedure ListMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    /// <summary>Klick in die Liste: Auswahl begrenzen; nach einem Mausklick auf einen Namen zur Deklaration
    /// springen.</summary>
    procedure ListClick(Sender: TObject);
    /// <summary>Doppelklick: zur Implementierung springen.</summary>
    procedure ListDblClick(Sender: TObject);
    /// <summary>Tasten der Liste: Enter springt, ←/→ klappen zu und auf, Strg+Alt+↑/↓ ordnet Mitglieder um.</summary>
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>← in der Liste: Zeile AIndex zuklappen oder zum Elternknoten.</summary>
    procedure KeyLeft(AIndex: Integer);
    /// <summary>Kontextmenü öffnen: Einträge je nach gewählter Zeile freigeben.</summary>
    procedure ListMenuPopup(Sender: TObject);
    /// <summary>„Zur Deklaration“.</summary>
    procedure DeclarationClick(Sender: TObject);
    /// <summary>„Zur Implementierung“.</summary>
    procedure ImplementationClick(Sender: TObject);
    /// <summary>„Cursor folgen“ umschalten und melden.</summary>
    procedure FollowClick(Sender: TObject);
    /// <summary>Rumpf des gewählten Mitglieds anlegen.</summary>
    procedure BodyClick(Sender: TObject);
    /// <summary>Alle fehlenden Rümpfe des gewählten Typs anlegen.</summary>
    procedure AllBodiesClick(Sender: TObject);
    /// <summary>Knopf: fehlende Rümpfe an der Schreibmarke anlegen.</summary>
    procedure BodiesButtonClick(Sender: TObject);
    /// <summary>Folgt die Auswahl dem Cursor im Editor? Setzt das Häkchen im Menü.</summary>
    procedure SetFollowCursor(AValue: Boolean);
    /// <summary>ARequest an OnCreateBodies melden, wenn es etwas anzulegen gibt.</summary>
    procedure FireCreateBodies(const ARequest: TAtlasOutlineBodyRequest);
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>OnOpen für die gewählte Zeile: Deklaration oder Implementierung.</summary>
    procedure OpenSelected(AImplementation: Boolean);
    /// <summary>Folgt die Auswahl dem Cursor im Editor?</summary>
    property FollowCursor: Boolean read FFollowCursor write SetFollowCursor;
    /// <summary>Knoten und ob zur Implementierung.</summary>
    property OnOpen: TProc<Integer, Boolean> read FOnOpen write FOnOpen;
    /// <summary>Fehlende Rümpfe anlegen (#2577): Knoten und Bereich für den Server.</summary>
    property OnCreateBodies: TProc<TAtlasOutlineBodyRequest> read FOnCreateBodies write FOnCreateBodies;
    /// <summary>Ordnung im Menü gewählt: neuer Wert von Sort.</summary>
    property OnSortChanged: TProc<TAtlasOutlineSort> read FOnSortChanged write FOnSortChanged;
    /// <summary>„Cursor folgen“ im Kontextmenü umgeschaltet.</summary>
    property OnFollowChanged: TProc<Boolean> read FOnFollowChanged write FOnFollowChanged;
  end;

implementation

uses
  Atlas.Vcl.Controls.FilterBar,
  Winapi.Windows,
  Atlas.IDE.Editor.Outline.Hosting.Texts,
  Atlas.Vcl.Controls.ListBox,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Editor.Outline.Hosting.Bar,
  Atlas.Vcl.Controls.Menus,
  Atlas.IDE.Editor.Outline.Hosting.InheritedPlan;

{$R *.dfm}

const
  /// <summary>Feste Breite des Suchfelds bei 96 dpi; in der fließenden Leiste bricht es um.</summary>
  cButtonWidth = 92;
  cSortButtonWidth = 150;
  cRowPx = 20;
  /// <summary>Tag der Menüeinträge „Alle zeigen“.</summary>
  cTagAll = -1;
  /// <summary>Tags der Einträge „Rumpf anlegen“ und „Alle fehlenden Rümpfe anlegen“ im Kontextmenü.</summary>
  cTagBody = 3;
  cTagAllBodies = 4;
  /// <summary>Tag des Eintrags „Überschreiben“ (#2581).</summary>
  cTagOverride = 5;
  /// <summary>Top eines alBottom-Steuerelements, das unter allen anderen liegen soll.</summary>
  cBelowAll = 10000;
  cKindTexts: array[0..7] of TAtlasOutlineWindowTextId = (TAtlasOutlineWindowTextId.OutlineKindTypes,
    TAtlasOutlineWindowTextId.OutlineKindFields, TAtlasOutlineWindowTextId.OutlineKindMethods,
    TAtlasOutlineWindowTextId.OutlineKindProperties, TAtlasOutlineWindowTextId.OutlineKindConstants,
    TAtlasOutlineWindowTextId.OutlineKindVariables, TAtlasOutlineWindowTextId.OutlineKindRoutines,
    TAtlasOutlineWindowTextId.OutlineKindEnumMembers);
  cVisibilityTexts: array[0..3] of TAtlasOutlineWindowTextId = (TAtlasOutlineWindowTextId.OutlineVisPrivate,
    TAtlasOutlineWindowTextId.OutlineVisProtected, TAtlasOutlineWindowTextId.OutlineVisPublic,
    TAtlasOutlineWindowTextId.OutlineVisPublished);

constructor TAtlasOutlineFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  // Der Name aus der DFM stört, wenn mehrere Frames denselben Besitzer haben.
  Name := '';
  FFilter := TAtlasOutlineFilter.All;
  FFollowCursor := True;
  FShowConditions := True;
  ShowChanges := True;
  FCollapsed := TStringList.Create;
  FCollapsed.Sorted := True;
  FCollapsed.Duplicates := dupIgnore;
  FCollapsed.CaseSensitive := False;
  BuildBar;
  BuildMenus;
  BuildList;
  TAtlasOutlineBar.Customize(Self, FSearch, FVisibilityButton, FKindButton, FSortButton, FListMenu);
  FMessageText := TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineEmpty);
  UpdateButtons;
  UpdateMessage;
end;

procedure TAtlasOutlineFrame.SetFollowCursor(AValue: Boolean);
begin
  FFollowCursor := AValue;
  FFollowItem.Checked := AValue;
end;

/// <summary>Obere Leiste: Suchfeld und die Knöpfe Sichtbarkeit, Art, Sortierung (fließend).</summary>
procedure TAtlasOutlineFrame.BuildBar;
var
  mSearchBar: TAtlasFilterBar;
begin
  // Suchfeld oben über die ganze Breite, darunter die Knöpfe in einer fließenden Leiste (brechen bei schmalem
  // Fenster um). Mit fester Breite in der Leiste schnitte das Suchfeld den Sortierknopf ab.
  mSearchBar := TAtlasFilterBar.Create(Self);
  mSearchBar.Top := 0;
  mSearchBar.FitToEdit;
  mSearchBar.Align := alTop;
  mSearchBar.Parent := Self;
  mSearchBar.Delay := 0;
  mSearchBar.OnFilter := SearchChange;
  // Pfeil runter, Enter (erster Treffer) und Esc (immer leeren) bleiben beim Fenster.
  mSearchBar.OnEditKeyDown := SearchKeyDown;
  FSearch := mSearchBar.Edit;
  FSearch.TextHint := TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineSearchHint);

  FTop := TFlowPanel.Create(Self);
  FTop.Top := mSearchBar.Top + mSearchBar.Height + 1;
  FTop.Align := alTop;
  FTop.Parent := Self;
  FTop.BevelOuter := bvNone;
  FTop.ShowCaption := False;
  FTop.ParentBackground := True;
  FTop.AutoWrap := True;
  FTop.AutoSize := True;

  FVisibilityButton := NewButton(cButtonWidth);
  FVisibilityButton.Caption :=
    TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineVisibilityButton) + ' ▾';
  FVisibilityButton.OnClick := VisibilityClick;
  FKindButton := NewButton(cButtonWidth);
  FKindButton.Caption := TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineKindButton) + ' ▾';
  FKindButton.OnClick := KindClick;
  // Breiter: „Quelltextreihenfolge“ passte in 92 px nicht.
  FSortButton := NewButton(cSortButtonWidth);
  FSortButton.OnClick := SortClick;
end;

/// <summary>Menüs der Knöpfe Sichtbarkeit und Art und das Kontextmenü der Liste.</summary>
procedure TAtlasOutlineFrame.BuildMenus;
var
  mIndex: Integer;
  mSort: TAtlasOutlineSort;
begin
  FSortMenu := TPopupMenu.Create(Self);
  for mSort := Low(TAtlasOutlineSort) to High(TAtlasOutlineSort) do
  begin
    TAtlasMenus.Add(FSortMenu, SortCaption(mSort), Ord(mSort),
      SortItemClick).RadioItem := True;
  end;
  FVisibilityMenu := TPopupMenu.Create(Self);
  TAtlasMenus.Add(FVisibilityMenu, TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineShowAll), cTagAll,
    VisibilityItemClick);
  FVisibilityMenu.Items.Add(NewLine);
  for mIndex := 0 to High(cVisibilityTexts) do
  begin
    TAtlasMenus.Add(FVisibilityMenu, TAtlasOutlineWindowStrings.Text(cVisibilityTexts[mIndex]), mIndex,
      VisibilityItemClick).Checked := True;
  end;

  FKindMenu := TPopupMenu.Create(Self);
  TAtlasMenus.Add(FKindMenu, TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineShowAll), cTagAll,
    KindItemClick);
  FKindMenu.Items.Add(NewLine);
  for mIndex := 0 to High(cKindTexts) do
  begin
    TAtlasMenus.Add(FKindMenu, TAtlasOutlineWindowStrings.Text(cKindTexts[mIndex]), mIndex,
      KindItemClick).Checked := True;
  end;
  FKindMenu.Items.Add(NewLine);
  FInheritedItem := TAtlasMenus.Add(FKindMenu,
    TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineShowInherited), cTagAll, InheritedItemClick);
  // Erst mit Änderungen aus der Versionsverwaltung zu sehen (#2576).
  FOnlyChangedItem := TAtlasMenus.Add(FKindMenu,
    TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineOnlyChanged), cTagAll, OnlyChangedItemClick);
  FOnlyChangedItem.Visible := False;

  FListMenu := TPopupMenu.Create(Self);
  FListMenu.OnPopup := ListMenuPopup;
  TAtlasMenus.Add(FListMenu, TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineGoToDeclaration), 0,
    DeclarationClick).Default :=
    True;
  TAtlasMenus.Add(FListMenu, TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineGoToImplementation), 1,
    ImplementationClick);
  FBodyItem := TAtlasMenus.Add(FListMenu, TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineCreateBody),
    cTagBody, BodyClick);
  FAllBodiesItem := TAtlasMenus.Add(FListMenu,
    TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineCreateAllBodies, [0]), cTagAllBodies,
    AllBodiesClick);
  FOverrideItem := TAtlasMenus.Add(FListMenu,
    TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineOverride), cTagOverride, OverrideItemClick);
  FListMenu.Items.Add(NewLine);
  FFollowItem := TAtlasMenus.Add(FListMenu,
    TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineFollowCursor), 2,
    FollowClick);
  FFollowItem.Checked := FFollowCursor;
end;

/// <summary>Liste der Gliederung und der Hinweis an ihrer Stelle.</summary>
procedure TAtlasOutlineFrame.BuildList;
begin
  // Löscht nur die Fläche ohne Zeilen: Unter dem Thema der IDE blitzte die Liste beim Klick und nach der Auswahl
  // leer auf.
  FList := TAtlasListBox.Create(Self);
  FList.Parent := Self;
  FList.Align := alClient;
  FList.AlignWithMargins := True;
  // Style := lbVirtualOwnerDraw erst in CreateWnd: SetStyle leert die Einträge per
  // LB_RESETCONTENT und braucht dafür das Fenster, das ohne Parent fehlt.
  FList.ItemHeight := Scale(cRowPx);
  // Zeilen und Fläche darunter malt die Gliederung selbst in ihrer Farbe (ListDrawItem), nicht der Stil.
  FList.StyleElements := FList.StyleElements - [seClient];
  FList.PopupMenu := FListMenu;
  // Mehrere Mitglieder einer Klasse wählen (#2578): Strg und Umschalt wie im Explorer.
  FList.MultiSelect := True;
  FList.ExtendedSelect := True;
  FList.OnDrawItem := ListDrawItem;
  FList.OnMouseDown := ListMouseDown;
  FList.OnClick := ListClick;
  FList.OnDblClick := ListDblClick;
  FList.OnKeyDown := ListKeyDown;
  WireDrag;

  // Fehlende Rümpfe des Typs am Cursor (#2577); erst mit CanCreateBodies und einem solchen Typ sichtbar. Top unter
  // allem, damit es unten bleibt.
  FBodiesButton := TButton.Create(Self);
  FBodiesButton.Top := cBelowAll;
  FBodiesButton.Height := Scale(cButtonHeight);
  FBodiesButton.Align := alBottom;
  FBodiesButton.AlignWithMargins := True;
  FBodiesButton.Visible := False;
  FBodiesButton.Parent := Self;
  FBodiesButton.OnClick := BodiesButtonClick;

  // Ohne Gliederung oder ohne Treffer: Hinweis statt leerer Liste.
  FMessage := TAtlasWrapLabel.Create(Self);
  FMessage.Parent := Self;
  FMessage.Align := alClient;
  FMessage.AlignWithMargins := True;
  FMessage.ShowAccelChar := False;
  TAtlasUiTheme.UseFontColor(FMessage, clGrayText);
  FMessage.Visible := False;
end;

procedure TAtlasOutlineFrame.SearchChange(Sender: TObject);
begin
  FFilter.Text := Trim(FSearch.Text);
  Refill;
end;

procedure TAtlasOutlineFrame.SearchKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  mIndex: Integer;
begin
  case Key of
    VK_DOWN:
      if Length(FRows) > 0 then
      begin
        FList.SetFocus;
        if FList.ItemIndex < 0 then
        begin
          SelectRow(0);
        end;
        Key := 0;
      end;
    VK_RETURN:
      begin
        // Erster Treffer, nicht der erste Rahmen.
        for mIndex := 0 to High(FRows) do
        begin
          if FRows[mIndex].Matched then
          begin
            SelectRow(mIndex);
            OpenSelected(ssCtrl in Shift);
            Break;
          end;
        end;
        Key := 0;
      end;
    VK_ESCAPE:
      begin
        FSearch.Text := '';
        Key := 0;
      end;
  end;
end;

procedure TAtlasOutlineFrame.VisibilityClick(Sender: TObject);
var
  mOrigin: TPoint;
begin
  mOrigin := FVisibilityButton.ClientToScreen(Point(0, FVisibilityButton.Height));
  FVisibilityMenu.Popup(mOrigin.X, mOrigin.Y);
end;

procedure TAtlasOutlineFrame.KindClick(Sender: TObject);
var
  mOrigin: TPoint;
begin
  mOrigin := FKindButton.ClientToScreen(Point(0, FKindButton.Height));
  FKindMenu.Popup(mOrigin.X, mOrigin.Y);
end;

procedure TAtlasOutlineFrame.SortClick(Sender: TObject);
var
  mOrigin: TPoint;
begin
  mOrigin := FSortButton.ClientToScreen(Point(0, FSortButton.Height));
  FSortMenu.Popup(mOrigin.X, mOrigin.Y);
end;

procedure TAtlasOutlineFrame.SortItemClick(Sender: TObject);
begin
  Sort := TAtlasOutlineSort((Sender as TMenuItem).Tag);
  if Assigned(FOnSortChanged) then
  begin
    FOnSortChanged(FSort);
  end;
end;

procedure TAtlasOutlineFrame.VisibilityItemClick(Sender: TObject);
var
  mItem: TMenuItem;
  mVisibility: TAtlasOutlineVisibility;
  mNext: TAtlasOutlineVisibilities;
begin
  mItem := TMenuItem(Sender);
  if mItem.Tag = cTagAll then
  begin
    SetVisibilities([]);
    Exit;
  end;
  mVisibility := TAtlasOutline.cFilterVisibilities[mItem.Tag];
  // Aus „alle“ heraus wählt ein Klick genau diese Sichtbarkeit, sonst schaltet er sie um.
  if FFilter.AllVisibilities then
  begin
    mNext := [mVisibility];
  end
  else
  begin
    mNext := FFilter.Visibilities * [TAtlasOutlineVisibility.Private, TAtlasOutlineVisibility.Protected,
      TAtlasOutlineVisibility.Public, TAtlasOutlineVisibility.Published];
    if mVisibility in mNext then
    begin
      Exclude(mNext, mVisibility);
    end
    else
    begin
      Include(mNext, mVisibility);
    end;
  end;
  SetVisibilities(mNext);
end;

procedure TAtlasOutlineFrame.KindItemClick(Sender: TObject);
var
  mItem: TMenuItem;
  mCategory: TAtlasOutlineCategory;
  mNext: TAtlasOutlineCategories;
begin
  mItem := TMenuItem(Sender);
  if mItem.Tag = cTagAll then
  begin
    SetCategories([]);
    Exit;
  end;
  mCategory := KindCategory(mItem.Tag);
  if FFilter.AllCategories then
  begin
    mNext := [mCategory];
  end
  else
  begin
    mNext := FFilter.Categories - [TAtlasOutlineCategory.Section];
    if mCategory in mNext then
    begin
      Exclude(mNext, mCategory);
    end
    else
    begin
      Include(mNext, mCategory);
    end;
  end;
  SetCategories(mNext);
end;

procedure TAtlasOutlineFrame.ListMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X,
  Y: Integer);
var
  mIndex: Integer;
begin
  FExpanderClick := False;
  FMouseOpen := False;
  mIndex := FList.ItemAtPos(Point(X, Y), True);
  if (mIndex < 0) or (Button <> mbLeft) then
  begin
    Exit;
  end;
  if RowHasChildren(mIndex) and (X < ExpanderRect(mIndex, FList.ItemRect(mIndex)).Right) then
  begin
    FExpanderClick := True;
    ToggleRow(mIndex);
    Exit;
  end;
  // Strg und Umschalt wählen nur (#2578), ohne zu springen.
  FMouseOpen := Shift * [ssCtrl, ssShift] = [];
  if FMouseOpen then
  begin
    StartDragAt(mIndex, X, Y);
  end;
end;

procedure TAtlasOutlineFrame.ListClick(Sender: TObject);
begin
  RestrictSelection;
  // Auch Pfeiltasten melden OnClick; springen nur nach einem Mausklick auf einen Namen.
  if not FMouseOpen then
  begin
    Exit;
  end;
  FMouseOpen := False;
  // Verweis „↗ Name (oben)“: den Eintrag wählen, auf den er zeigt (#2580).
  if SelectReferenced(FList.ItemIndex) then
  begin
    Exit;
  end;
  OpenSelected(False);
end;

procedure TAtlasOutlineFrame.ListDblClick(Sender: TObject);
begin
  if FExpanderClick then
  begin
    Exit;
  end;
  OpenSelected(True);
end;

procedure TAtlasOutlineFrame.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  mIndex: Integer;
begin
  if ReorderKey(Key, Shift) then
  begin
    Key := 0;
    Exit;
  end;
  mIndex := FList.ItemIndex;
  case Key of
    VK_RETURN:
      begin
        OpenSelected(ssCtrl in Shift);
        Key := 0;
      end;
    VK_LEFT:
      begin
        KeyLeft(mIndex);
        Key := 0;
      end;
    VK_RIGHT:
      begin
        if (mIndex >= 0) and IsCollapsed(mIndex) then
        begin
          ToggleRow(mIndex);
        end;
        Key := 0;
      end;
  end;
end;

procedure TAtlasOutlineFrame.KeyLeft(AIndex: Integer);
var
  mIndex: Integer;
begin
  if AIndex < 0 then
  begin
    Exit;
  end;
  if RowHasChildren(AIndex) and not IsCollapsed(AIndex) then
  begin
    ToggleRow(AIndex);
    Exit;
  end;
  if FNodes[FRows[AIndex].Node].Parent < 0 then
  begin
    Exit;
  end;
  for mIndex := AIndex - 1 downto 0 do
  begin
    if FRows[mIndex].Depth < FRows[AIndex].Depth then
    begin
      SelectRow(mIndex);
      Exit;
    end;
  end;
end;

procedure TAtlasOutlineFrame.ListMenuPopup(Sender: TObject);
var
  mNode: Integer;
  mExtra: TAtlasOutlineExtraRow;
begin
  mNode := SelectedNode;
  // Geerbte Zeilen springen mit „Zur Deklaration“ in den Vorfahr (#2581), „Zeilen gelöscht“ nirgendwohin.
  FListMenu.Items[0].Enabled := (mNode >= 0) or (SelectedExtra(mExtra) and (mExtra.FileName <> ''));
  FListMenu.Items[1].Enabled := (mNode >= 0) and (FNodes[mNode].Body >= 0);
  UpdateBodyItems(mNode);
  UpdateOverrideItem;
  UpdateRefactorItems;
  FFollowItem.Checked := FFollowCursor;
end;

procedure TAtlasOutlineFrame.FireCreateBodies(const ARequest: TAtlasOutlineBodyRequest);
begin
  if not ARequest.IsEmpty and Assigned(FOnCreateBodies) then
  begin
    FOnCreateBodies(ARequest);
  end;
end;

procedure TAtlasOutlineFrame.BodyClick(Sender: TObject);
begin
  FireCreateBodies(TAtlasOutlineBodyPlan.ForMember(FNodes, SelectedNode));
end;

procedure TAtlasOutlineFrame.AllBodiesClick(Sender: TObject);
begin
  FireCreateBodies(TAtlasOutlineBodyPlan.ForType(FNodes, SelectedNode));
end;

procedure TAtlasOutlineFrame.BodiesButtonClick(Sender: TObject);
begin
  FireCreateBodies(CursorBodies);
end;

procedure TAtlasOutlineFrame.DeclarationClick(Sender: TObject);
begin
  OpenSelected(False);
end;

procedure TAtlasOutlineFrame.ImplementationClick(Sender: TObject);
begin
  OpenSelected(True);
end;

procedure TAtlasOutlineFrame.FollowClick(Sender: TObject);
begin
  FollowCursor := not FFollowCursor;
  if Assigned(FOnFollowChanged) then
  begin
    FOnFollowChanged(FFollowCursor);
  end;
end;

procedure TAtlasOutlineFrame.OpenSelected(AImplementation: Boolean);
var
  mNode: Integer;
begin
  // Geerbte Zeile: Deklaration im Vorfahr (#2581).
  if OpenExtra then
  begin
    Exit;
  end;
  mNode := SelectedNode;
  if (mNode >= 0) and Assigned(FOnOpen) then
  begin
    FOnOpen(mNode, AImplementation);
  end;
end;

end.
