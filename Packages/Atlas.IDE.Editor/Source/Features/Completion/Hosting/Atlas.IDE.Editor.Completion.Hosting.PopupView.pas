/// <summary>Popup der Vervollständigung als Ansicht des Controllers und als Quelle der Einträge für UI
/// Automation.</summary>
/// <remarks>
/// Das Popup der Vervollständigung (TAtlasCompletionPopup) als Ansicht des Controllers (IAtlasCompletionView,
/// IAtlasCompletionSyntaxView, IAtlasCompletionHiddenView aus Atlas.IDE.Editor.Completion.Contract) und als Quelle
/// der Einträge für UI Automation (IAtlasAccessibleItems, #447). Reicht weiter und meldet den Stand der Liste für den
/// Selbsttest (TAtlasCompletionProbe, #3638); Controller und UI-Automation-Liste halten den Adapter, die
/// Kompositionswurzel setzt ihn über TAtlasCompletionViews.Factory ein.</remarks>
unit Atlas.IDE.Editor.Completion.Hosting.PopupView;

interface

uses
  System.Types,
  Atlas.Plugin.Completion.Contract,
  Atlas.IDE.Editor.Completion.Contract,
  Atlas.IDE.Editor.Framework.CompletionList.Ranking,
  Atlas.IDE.Editor.Completion.Hosting.Popup,
  Atlas.Vcl.Popup.Contract;

type
  /// <summary>Adapter: das Popup als Ansicht des Controllers und Liste für UI Automation; meldet dem
  /// Selbsttest.</summary>
  TAtlasCompletionPopupView = class(TInterfacedObject, IAtlasCompletionView, IAtlasCompletionSyntaxView,
    IAtlasCompletionHiddenView, IAtlasAccessibleItems)
  private
    FPopup: TAtlasCompletionPopup;
  public
    /// <summary>APopup lebt so lange wie die Nutzer des Adapters (Controller, UI Automation).</summary>
    constructor Create(APopup: TAtlasCompletionPopup);
    { IAtlasCompletionView }
    /// <inheritdoc/>
    procedure ShowList(const AItems: TAtlasCompletionItems; const AOrder: TArray<Integer>; ASelected: Integer;
      const APattern: string);
    /// <inheritdoc/>
    procedure HideList;
    /// <inheritdoc/>
    procedure ShowEmpty(const APrefix: string; ATotal: Integer);
    /// <inheritdoc/>
    function PageSize: Integer;
    /// <inheritdoc/>
    procedure ShowChips(const ACounts: TAtlasChipCounts; AActive: TAtlasChip; AVisible: Boolean);
    { IAtlasCompletionSyntaxView }
    /// <inheritdoc/>
    procedure ShowSyntax(const ANotice: TAtlasSyntaxNotice);
    { IAtlasCompletionHiddenView }
    /// <inheritdoc/>
    procedure ShowInaccessible(const AItems: TAtlasCompletionItems);
    { IAtlasAccessibleItems }
    /// <inheritdoc/>
    function AccessibleCount: Integer;
    /// <inheritdoc/>
    function AccessibleSelected: Integer;
    /// <inheritdoc/>
    function AccessibleId(APosition: Integer): Integer;
    /// <inheritdoc/>
    function AccessibleName(APosition: Integer): string;
    /// <inheritdoc/>
    function AccessibleStatus(APosition: Integer): string;
    /// <inheritdoc/>
    function AccessibleHelp(APosition: Integer): string;
    /// <inheritdoc/>
    function AccessibleIsHeader(APosition: Integer): Boolean;
    /// <inheritdoc/>
    function AccessibleBounds(APosition: Integer; out ARect: TRect): Boolean;
    /// <inheritdoc/>
    procedure AccessibleSelect(APosition: Integer);
  end;

implementation

uses
  Atlas.IDE.Editor.Completion.Hosting.ProbeValue;

{ TAtlasCompletionPopupView }

constructor TAtlasCompletionPopupView.Create(APopup: TAtlasCompletionPopup);
begin
  inherited Create;
  FPopup := APopup;
end;

procedure TAtlasCompletionPopupView.ShowList(const AItems: TAtlasCompletionItems; const AOrder: TArray<Integer>;
  ASelected: Integer; const APattern: string);
begin
  FPopup.ShowList(AItems, AOrder, ASelected, APattern);
  TAtlasCompletionProbe.Show(AItems, AOrder);
end;

procedure TAtlasCompletionPopupView.HideList;
begin
  FPopup.HideList;
  TAtlasCompletionProbe.Hide;
end;

procedure TAtlasCompletionPopupView.ShowEmpty(const APrefix: string; ATotal: Integer);
begin
  FPopup.ShowEmpty(APrefix, ATotal);
  TAtlasCompletionProbe.ShowEmpty;
end;

function TAtlasCompletionPopupView.PageSize: Integer;
begin
  Result := FPopup.PageSize;
end;

procedure TAtlasCompletionPopupView.ShowChips(const ACounts: TAtlasChipCounts; AActive: TAtlasChip;
  AVisible: Boolean);
begin
  FPopup.ShowChips(ACounts, AActive, AVisible);
end;

procedure TAtlasCompletionPopupView.ShowSyntax(const ANotice: TAtlasSyntaxNotice);
begin
  FPopup.ShowSyntax(ANotice);
end;

procedure TAtlasCompletionPopupView.ShowInaccessible(const AItems: TAtlasCompletionItems);
begin
  FPopup.ShowInaccessible(AItems);
end;

function TAtlasCompletionPopupView.AccessibleCount: Integer;
begin
  Result := FPopup.AccessibleCount;
end;

function TAtlasCompletionPopupView.AccessibleSelected: Integer;
begin
  Result := FPopup.AccessibleSelected;
end;

function TAtlasCompletionPopupView.AccessibleId(APosition: Integer): Integer;
begin
  Result := FPopup.AccessibleId(APosition);
end;

function TAtlasCompletionPopupView.AccessibleName(APosition: Integer): string;
begin
  Result := FPopup.AccessibleName(APosition);
end;

function TAtlasCompletionPopupView.AccessibleStatus(APosition: Integer): string;
begin
  Result := FPopup.AccessibleStatus(APosition);
end;

function TAtlasCompletionPopupView.AccessibleHelp(APosition: Integer): string;
begin
  Result := FPopup.AccessibleHelp(APosition);
end;

function TAtlasCompletionPopupView.AccessibleIsHeader(APosition: Integer): Boolean;
begin
  Result := FPopup.AccessibleIsHeader(APosition);
end;

function TAtlasCompletionPopupView.AccessibleBounds(APosition: Integer; out ARect: TRect): Boolean;
begin
  Result := FPopup.AccessibleBounds(APosition, ARect);
end;

procedure TAtlasCompletionPopupView.AccessibleSelect(APosition: Integer);
begin
  FPopup.AccessibleSelect(APosition);
end;

end.
