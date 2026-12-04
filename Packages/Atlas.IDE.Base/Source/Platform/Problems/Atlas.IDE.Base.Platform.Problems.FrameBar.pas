unit Atlas.IDE.Base.Platform.Problems.FrameBar;

// Fenster „Atlas-Prüfung“: Leiste anpassen (#3541). Rechtsklick auf die Leiste oder die Statuszeile öffnet ein
// Menü mit dem Untermenü „Leiste anpassen“; dasselbe steht im Kontextmenü der Liste neben „Spalten“, damit man auch
// ohne sichtbare Leiste zurückkommt. Je Element ein Häkchen (Bereich, Error, Warnung, Info, Kategorien, Gruppierung,
// Offene zuerst, Filter, Quelle, Live-Anzeige, Statuszeile), darunter „Alle zeigen“. „Quelle“ ist gesperrt, solange
// die IDE-Fehler aus sind (es gibt das Element dann nicht).
// Ausgeblendet wird über Visible; die Fließzeile rückt zusammen, ist nichts mehr sichtbar, verschwindet die Leiste.
// Ein ausgeblendeter Filter wirkt neutral (TAtlasProblemsHiddenControls.Effective) und steht auf seiner Vorgabe,
// damit er beim Einblenden zeigt, was gilt. Die Liste der ausgeblendeten Elemente ist
// problems.window.hiddenControls (TAtlasProblemsBar); eine Änderung im Menü meldet OnLayout zum Speichern.

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Menus,
  Atlas.Plugin.Problems.Findings,
  Atlas.IDE.Base.Platform.Problems.FrameList;

type
  TAtlasProblemsFrameBar = class(TAtlasProblemsFrameList)
  private
    FBarMenu: TPopupMenu;
    /// <summary>TAtlasProblemsBar.All: Kennung je Stelle.</summary>
    FBarIds: TArray<string>;
    /// <summary>Untermenüs „Leiste anpassen“ in Leiste und Liste.</summary>
    FBarSubItem: TMenuItem;
    FListBarSubItem: TMenuItem;
    /// <summary>Einträge beider Untermenüs; Tag = Stelle in TAtlasProblemsBar.All.</summary>
    FBarItems: TArray<TMenuItem>;
    function BarCaption(AIndex: Integer): string;
    /// <summary>Einträge, Trennstriche und „Alle zeigen“ unter AParent; AOwner besitzt sie.</summary>
    procedure AddBarItems(AOwner: TComponent; AParent: TMenuItem);
    procedure BarMenuPopup(Sender: TObject);
    procedure BarToggleClick(Sender: TObject);
    procedure ShowAllClick(Sender: TObject);
    /// <summary>Ausgeblendete Filter auf ihre Vorgabe setzen, ohne ControlsChanged auszulösen.</summary>
    procedure ResetHiddenFilters;
    /// <summary>Neue Ausblendliste übernehmen; AFromMenu: zum Speichern melden.</summary>
    procedure SetHidden(const AHidden: TArray<string>; AFromMenu: Boolean);
  protected
    /// <summary>Ausgeblendete Elemente (problems.window.hiddenControls).</summary>
    FHidden: TArray<string>;
    /// <summary>AFilter ohne die Einschränkungen ausgeblendeter Filter.</summary>
    function WithoutHidden(const AFilter: TAtlasFindingFilter): TAtlasFindingFilter;
    /// <summary>Menü der Leiste und Untermenü im Kontextmenü der Liste anlegen; nach Leiste, Statuszeile und
    /// Kontextmenü.</summary>
    procedure BuildBarMenu;
    /// <summary>Häkchen und Sperre der Einträge nach dem Stand.</summary>
    procedure UpdateBarItems;
    /// <summary>Sichtbarkeit der Elemente nach der Ausblendliste.</summary>
    procedure ApplyHidden;
    function IsHidden(const AId: string): Boolean;
  public
    /// <summary>problems.window.hiddenControls übernehmen.</summary>
    procedure ApplyBarSettings(const AHidden: string);
    /// <summary>Ausblendliste für problems.window.hiddenControls.</summary>
    function HiddenControlsText: string;
    property BarMenu: TPopupMenu read FBarMenu;
    /// <summary>Untermenü „Leiste anpassen“ im Kontextmenü der Liste.</summary>
    property ListBarItem: TMenuItem read FListBarSubItem;
  end;

implementation

uses
  Atlas.Plugin.Settings.ProblemsBar,
  Atlas.Plugin.Problems.HiddenControls,
  Atlas.IDE.Base.Platform.Problems.Texts;

const
  /// <summary>Trennstrich nach diesen Stellen von TAtlasProblemsBar.All: Bereich und Arten, Kategorie bis „Offene
  /// zuerst“, Filter und Quelle, Live.</summary>
  cBreaksAfter = [3, 6, 8, 9];
  /// <summary>Stellen der Umschalter je Art in TAtlasProblemsBar.All (error, warning, info).</summary>
  cFirstKind = 1;
  cLastKind = 3;
  /// <summary>Beschriftungen der übrigen Einträge; ohne Treffer „Statuszeile“.</summary>
  cCaptionIds: array[0..6] of string = (TAtlasProblemsBar.cScope, TAtlasProblemsBar.cCategory,
    TAtlasProblemsBar.cGroupBy, TAtlasProblemsBar.cOpenFirst, TAtlasProblemsBar.cFilter, TAtlasProblemsBar.cSource,
    TAtlasProblemsBar.cLive);
  cCaptionTexts: array[0..6] of TAtlasProblemsTextId = (TAtlasProblemsTextId.ProblemsBarScope,
    TAtlasProblemsTextId.ProblemsBarCategory, TAtlasProblemsTextId.ProblemsBarGrouping,
    TAtlasProblemsTextId.ProblemsOpenFirst, TAtlasProblemsTextId.ProblemsBarFilter,
    TAtlasProblemsTextId.ProblemsBarSource, TAtlasProblemsTextId.ProblemsBarLive);

{ TAtlasProblemsFrameBar }

function TAtlasProblemsFrameBar.IsHidden(const AId: string): Boolean;
begin
  Result := TAtlasProblemsBar.IsHidden(FHidden, AId);
end;

function TAtlasProblemsFrameBar.WithoutHidden(const AFilter: TAtlasFindingFilter): TAtlasFindingFilter;
begin
  Result := TAtlasProblemsHiddenControls.Effective(AFilter, FHidden);
end;

function TAtlasProblemsFrameBar.BarCaption(AIndex: Integer): string;
var
  mIndex: Integer;
begin
  if (AIndex >= cFirstKind) and (AIndex <= cLastKind) then
  begin
    Exit(KindText(TAtlasFindingKind(AIndex - cFirstKind)));
  end;
  for mIndex := 0 to High(cCaptionIds) do
  begin
    if cCaptionIds[mIndex] = FBarIds[AIndex] then
    begin
      Exit(TAtlasProblemsStrings.Text(cCaptionTexts[mIndex]));
    end;
  end;
  Result := TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsBarStatus);
end;

procedure TAtlasProblemsFrameBar.AddBarItems(AOwner: TComponent; AParent: TMenuItem);
var
  mIndex: Integer;
  mItem: TMenuItem;
begin
  for mIndex := 0 to High(FBarIds) do
  begin
    mItem := TMenuItem.Create(AOwner);
    mItem.Caption := BarCaption(mIndex);
    mItem.Tag := mIndex;
    mItem.OnClick := BarToggleClick;
    AParent.Add(mItem);
    FBarItems := FBarItems + [mItem];
    if mIndex in cBreaksAfter then
    begin
      AParent.Add(NewLine);
    end;
  end;
  AParent.Add(NewLine);
  mItem := TMenuItem.Create(AOwner);
  mItem.Caption := TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsBarShowAll);
  mItem.OnClick := ShowAllClick;
  AParent.Add(mItem);
end;

procedure TAtlasProblemsFrameBar.BuildBarMenu;
begin
  FBarIds := TAtlasProblemsBar.All;
  FBarMenu := TPopupMenu.Create(Self);
  FBarMenu.OnPopup := BarMenuPopup;
  FBarSubItem := TMenuItem.Create(FBarMenu);
  FBarSubItem.Caption := TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsMenuCustomizeBar);
  FBarMenu.Items.Add(FBarSubItem);
  AddBarItems(FBarMenu, FBarSubItem);
  FBar.PopupMenu := FBarMenu;
  FStatus.PopupMenu := FBarMenu;
  // Im Kontextmenü der Liste direkt nach „Spalten“.
  FListBarSubItem := TMenuItem.Create(FMenu);
  FListBarSubItem.Caption := FBarSubItem.Caption;
  FMenu.Items.Insert(FMenu.Items.IndexOf(FColumnsItem) + 1, FListBarSubItem);
  AddBarItems(FMenu, FListBarSubItem);
end;

procedure TAtlasProblemsFrameBar.UpdateBarItems;
var
  mItem: TMenuItem;
  mId: string;
begin
  for mItem in FBarItems do
  begin
    mId := FBarIds[mItem.Tag];
    mItem.Checked := not IsHidden(mId);
    mItem.Enabled := (mId <> TAtlasProblemsBar.cSource) or FShowIdeErrors;
  end;
end;

procedure TAtlasProblemsFrameBar.BarMenuPopup(Sender: TObject);
begin
  UpdateBarItems;
end;

procedure TAtlasProblemsFrameBar.BarToggleClick(Sender: TObject);
begin
  SetHidden(TAtlasProblemsBar.Toggle(FHidden, FBarIds[(Sender as TMenuItem).Tag]), True);
end;

procedure TAtlasProblemsFrameBar.ShowAllClick(Sender: TObject);
begin
  SetHidden(nil, True);
end;

procedure TAtlasProblemsFrameBar.ResetHiddenFilters;
var
  mKind: TAtlasFindingKind;
begin
  FUpdating := True;
  try
    for mKind := Low(TAtlasFindingKind) to High(TAtlasFindingKind) do
    begin
      if IsHidden(TAtlasProblemsHiddenControls.KindId(mKind)) then
      begin
        FKinds[mKind].Down := True;
      end;
    end;
    if IsHidden(TAtlasProblemsBar.cCategory) and (FCategory.Items.Count > 0) then
    begin
      FCategory.ItemIndex := 0;
    end;
    if IsHidden(TAtlasProblemsBar.cFilter) then
    begin
      FFilter.Text := '';
    end;
    if IsHidden(TAtlasProblemsBar.cSource) and (FOrigin.Items.Count > 0) then
    begin
      FOrigin.ItemIndex := 0;
    end;
  finally
    FUpdating := False;
  end;
end;

procedure TAtlasProblemsFrameBar.ApplyHidden;
var
  mKind: TAtlasFindingKind;
  mIndex: Integer;
  mAny: Boolean;
begin
  FScope.Visible := not IsHidden(TAtlasProblemsBar.cScope);
  for mKind := Low(TAtlasFindingKind) to High(TAtlasFindingKind) do
  begin
    FKinds[mKind].Visible := not IsHidden(TAtlasProblemsHiddenControls.KindId(mKind));
  end;
  FCategory.Visible := not IsHidden(TAtlasProblemsBar.cCategory);
  FGrouping.Visible := not IsHidden(TAtlasProblemsBar.cGroupBy);
  FOpenFirst.Visible := not IsHidden(TAtlasProblemsBar.cOpenFirst);
  FFilter.Visible := not IsHidden(TAtlasProblemsBar.cFilter);
  FOrigin.Visible := FShowIdeErrors and not IsHidden(TAtlasProblemsBar.cSource);
  FLive.Visible := not IsHidden(TAtlasProblemsBar.cLive);
  mAny := False;
  for mIndex := 0 to FBar.ControlCount - 1 do
  begin
    mAny := mAny or FBar.Controls[mIndex].Visible;
  end;
  // alTop bzw. alBottom: Lage vor dem Einblenden setzen, damit die VCL die Reihenfolge nicht vertauscht.
  if mAny and not FBar.Visible then
  begin
    FBar.Top := 0;
  end;
  FBar.Visible := mAny;
  if IsHidden(TAtlasProblemsBar.cStatus) then
  begin
    FStatus.Visible := False;
  end
  else if not FStatus.Visible then
  begin
    FStatus.Top := ClientHeight;
    FStatus.Visible := True;
  end;
end;

procedure TAtlasProblemsFrameBar.SetHidden(const AHidden: TArray<string>; AFromMenu: Boolean);
begin
  FHidden := TAtlasProblemsBar.Parse(TAtlasProblemsBar.Format(AHidden));
  ResetHiddenFilters;
  FView.Filter := WithoutHidden(FView.Filter);
  ApplyHidden;
  Refill;
  if AFromMenu and Assigned(FOnLayout) then
  begin
    FOnLayout();
  end;
end;

procedure TAtlasProblemsFrameBar.ApplyBarSettings(const AHidden: string);
var
  mHidden: TArray<string>;
begin
  mHidden := TAtlasProblemsBar.Parse(AHidden);
  if TAtlasProblemsBar.Format(mHidden) = HiddenControlsText then
  begin
    // Unverändert: nur die Sichtbarkeit nachziehen; ShowIdeErrors zeigt „Quelle“ ohne Blick auf die Liste.
    ApplyHidden;
    Exit;
  end;
  SetHidden(mHidden, False);
end;

function TAtlasProblemsFrameBar.HiddenControlsText: string;
begin
  Result := TAtlasProblemsBar.Format(FHidden);
end;

end.
