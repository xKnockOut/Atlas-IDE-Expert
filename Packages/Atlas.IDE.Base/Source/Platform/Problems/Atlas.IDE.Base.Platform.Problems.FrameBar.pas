/// <summary>Fenster „Atlas-Prüfung“: „Leiste anpassen“ über den gemeinsamen Baustein.</summary>
/// <remarks>
/// Fenster „Atlas-Prüfung“: Leiste anpassen (#3541) über den gemeinsamen Baustein TAtlasBarCustomizer (#3546).
/// Rechtsklick auf die Leiste oder die Statuszeile öffnet das Untermenü „Leiste anpassen“; dasselbe steht im
/// Kontextmenü der Liste neben „Spalten“, damit man auch ohne sichtbare Leiste zurückkommt. Je Element ein Häkchen
/// (Bereich, Nur neu, Error, Warnung, Info, Kategorien, Gruppierung, Offene zuerst, Filter, Quelle, Live-Anzeige,
/// Statuszeile), darunter „Alle zeigen“. „Quelle“ ist gesperrt, solange die IDE-Fehler aus sind (es gibt das Element
/// dann nicht).
/// Ein ausgeblendeter Filter wirkt neutral (TAtlasProblemsHiddenControls.Effective) und steht auf seiner Vorgabe,
/// damit er beim Einblenden zeigt, was gilt. Die Liste der ausgeblendeten Elemente ist die eigene Einstellung
/// problems.window.hiddenControls (TAtlasProblemsBar); eine Änderung im Menü meldet OnLayout zum Speichern.</remarks>
unit Atlas.IDE.Base.Platform.Problems.FrameBar;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Menus,
  Atlas.Plugin.Problems.Findings,
  Atlas.Vcl.Controls.BarCustomizer,
  Atlas.IDE.Base.Platform.Problems.NewCodeBar,
  Atlas.IDE.Base.Platform.Problems.FrameList;

type
  TAtlasProblemsFrameBar = class(TAtlasProblemsFrameList)
  private
    FBars: TAtlasBarCustomizer;
    /// <summary>Untermenü „Leiste anpassen“ im Kontextmenü der Liste.</summary>
    FListBarSubItem: TMenuItem;
    /// <summary>Zuletzt übernommene Einstellung; Quelle für TAtlasBarCustomizer.Load.</summary>
    FSettingText: string;
    /// <summary>Anzeigetext des Steuerelements AId der Leiste.</summary>
    class function BarCaption(const AId: string): string; static;
    /// <summary>Element AId melden; ein Filter bekommt AReset für seine Vorgabe.</summary>
    procedure AddBarItem(const AId: string; AControl: TControl; const AReset: TProc);
    /// <summary>Alle Elemente in der Reihenfolge der Leiste (TAtlasProblemsBar.All), Gruppen wie im Menü.</summary>
    procedure AddBarItems;
    /// <summary>Nach einer Änderung im Menü: Filter neu, Liste neu, OnLayout.</summary>
    procedure BarsChanged;
    /// <summary>Ausblendliste des Bausteins übernehmen und den Filter danach richten.</summary>
    procedure TakeHidden;
  protected
    /// <summary>Schalter „Nur neu“ mit Klappmenü der Basis (#2374).</summary>
    FNewCodeBar: TAtlasProblemsNewCodeBar;
    /// <summary>Ausgeblendete Elemente (problems.window.hiddenControls).</summary>
    FHidden: TArray<string>;
    /// <summary>AFilter ohne die Einschränkungen ausgeblendeter Filter.</summary>
    function WithoutHidden(const AFilter: TAtlasFindingFilter): TAtlasFindingFilter;
    /// <summary>Elemente beim Baustein melden, Menü an Leiste und Statuszeile, Untermenü im Kontextmenü der Liste.
    /// Nach Leiste, Statuszeile und Kontextmenü.</summary>
    procedure BuildBarMenu;
    /// <summary>True, wenn das Steuerelement AId ausgeblendet ist.</summary>
    function IsHidden(const AId: string): Boolean;
  public
    /// <summary>problems.window.hiddenControls übernehmen.</summary>
    procedure ApplyBarSettings(const AHidden: string);
    /// <summary>Ausblendliste für problems.window.hiddenControls.</summary>
    function HiddenControlsText: string;
    /// <summary>Untermenü „Leiste anpassen“.</summary>
    function BarMenu: TPopupMenu;
    /// <summary>Untermenü „Leiste anpassen“ im Kontextmenü der Liste.</summary>
    property ListBarItem: TMenuItem read FListBarSubItem;
  end;

implementation

uses
  Vcl.Buttons,
  Atlas.Plugin.Settings.ProblemsBar,
  Atlas.Plugin.Problems.HiddenControls,
  Atlas.IDE.Base.Platform.Problems.Texts;

const
  /// <summary>Beschriftungen der Elemente, die keine Art sind; ohne Treffer „Statuszeile“.</summary>
  cCaptionIds: array[0..7] of string = (TAtlasProblemsBar.cScope, TAtlasProblemsBar.cNewCode,
    TAtlasProblemsBar.cCategory, TAtlasProblemsBar.cGroupBy, TAtlasProblemsBar.cOpenFirst, TAtlasProblemsBar.cFilter,
    TAtlasProblemsBar.cSource, TAtlasProblemsBar.cLive);
  cCaptionTexts: array[0..7] of TAtlasProblemsTextId = (TAtlasProblemsTextId.ProblemsBarScope,
    TAtlasProblemsTextId.NewCodeSwitch, TAtlasProblemsTextId.ProblemsBarCategory,
    TAtlasProblemsTextId.ProblemsBarGrouping, TAtlasProblemsTextId.ProblemsOpenFirst,
    TAtlasProblemsTextId.ProblemsBarFilter,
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

class function TAtlasProblemsFrameBar.BarCaption(const AId: string): string;
var
  mIndex: Integer;
  mKind: TAtlasFindingKind;
begin
  for mKind := Low(TAtlasFindingKind) to High(TAtlasFindingKind) do
  begin
    if SameText(TAtlasProblemsHiddenControls.KindId(mKind), AId) then
    begin
      Exit(KindText(mKind));
    end;
  end;
  for mIndex := 0 to High(cCaptionIds) do
  begin
    if cCaptionIds[mIndex] = AId then
    begin
      Exit(TAtlasProblemsStrings.Text(cCaptionTexts[mIndex]));
    end;
  end;
  Result := TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsBarStatus);
end;

procedure TAtlasProblemsFrameBar.AddBarItem(const AId: string; AControl: TControl; const AReset: TProc);
var
  mReset: TProc;
begin
  FBars.Add(AId, BarCaption(AId), [AControl]);
  mReset := AReset;
  if Assigned(mReset) then
  begin
    // Vorgabe setzen, ohne ControlsChanged auszulösen.
    FBars.SetOnHide(AId,
      procedure
      begin
        FUpdating := True;
        try
          mReset();
        finally
          FUpdating := False;
        end;
      end);
  end;
end;

/// <summary>Vorgabe eines Umschalters je Art: gedrückt (die Art wird gezeigt).</summary>
function KindReset(AButton: TSpeedButton): TProc;
begin
  Result :=
    procedure
    begin
      AButton.Down := True;
    end;
end;

procedure TAtlasProblemsFrameBar.AddBarItems;
var
  mKind: TAtlasFindingKind;
begin
  AddBarItem(TAtlasProblemsBar.cScope, FScope, nil);
  AddBarItem(TAtlasProblemsBar.cNewCode, FNewCodeBar, nil);
  for mKind := Low(TAtlasFindingKind) to High(TAtlasFindingKind) do
  begin
    AddBarItem(TAtlasProblemsHiddenControls.KindId(mKind), FKinds[mKind], KindReset(FKinds[mKind]));
  end;
  FBars.EndGroup;
  AddBarItem(TAtlasProblemsBar.cCategory, FCategory,
    procedure
    begin
      if FCategory.Items.Count > 0 then
      begin
        FCategory.ItemIndex := 0;
      end;
    end);
  AddBarItem(TAtlasProblemsBar.cGroupBy, FGrouping, nil);
  AddBarItem(TAtlasProblemsBar.cOpenFirst, FOpenFirst, nil);
  FBars.EndGroup;
  // Die Filterleiste um das Feld ein- und ausblenden.
  AddBarItem(TAtlasProblemsBar.cFilter, FFilter.Parent,
    procedure
    begin
      FFilter.Text := '';
    end);
  AddBarItem(TAtlasProblemsBar.cSource, FOrigin,
    procedure
    begin
      if FOrigin.Items.Count > 0 then
      begin
        FOrigin.ItemIndex := 0;
      end;
    end);
  FBars.EndGroup;
  AddBarItem(TAtlasProblemsBar.cLive, FLive, nil);
  FBars.EndGroup;
  AddBarItem(TAtlasProblemsBar.cStatus, FStatus, nil);
end;

procedure TAtlasProblemsFrameBar.BuildBarMenu;
var
  mStore: TAtlasBarStore;
begin
  FBars := TAtlasBarCustomizer.Create(Self, 'atlas.problems');
  AddBarItems;
  // „Quelle“ gibt es nur mit IDE-Fehlern.
  FBars.SetAvailable(TAtlasProblemsBar.cSource,
    function: Boolean
    begin
      Result := FShowIdeErrors;
    end);
  FBars.AddBars([FBar]);
  FBars.AttachMenu(FStatus);
  mStore.Load :=
    function: string
    begin
      Result := FSettingText;
    end;
  mStore.Save :=
    procedure(AText: string)
    begin
      FSettingText := AText;
    end;
  FBars.SetStore(mStore);
  FBars.OnChanged := BarsChanged;
  // Im Kontextmenü der Liste direkt nach „Spalten“.
  FListBarSubItem := FBars.AddToMenu(FMenu, FMenu.Items.IndexOf(FColumnsItem) + 1);
end;

function TAtlasProblemsFrameBar.BarMenu: TPopupMenu;
begin
  Result := FBars.BarMenu;
end;

procedure TAtlasProblemsFrameBar.TakeHidden;
begin
  FHidden := TAtlasProblemsBar.Parse(TAtlasProblemsBar.Format(FBars.Hidden));
  FView.Filter := WithoutHidden(FView.Filter);
  Refill;
end;

procedure TAtlasProblemsFrameBar.BarsChanged;
begin
  TakeHidden;
  if Assigned(FOnLayout) then
  begin
    FOnLayout();
  end;
end;

procedure TAtlasProblemsFrameBar.ApplyBarSettings(const AHidden: string);
begin
  FSettingText := TAtlasProblemsBar.Normalize(AHidden);
  // Auch unverändert neu anwenden: ShowIdeErrors zeigt „Quelle“ ohne Blick auf die Liste.
  FBars.Load;
  TakeHidden;
end;

function TAtlasProblemsFrameBar.HiddenControlsText: string;
begin
  Result := TAtlasProblemsBar.Format(FHidden);
end;

end.
