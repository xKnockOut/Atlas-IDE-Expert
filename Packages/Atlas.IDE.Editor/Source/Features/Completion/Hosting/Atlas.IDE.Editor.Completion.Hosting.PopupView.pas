/// <summary>Popup der Vervollständigung als Ansicht des Controllers.</summary>
/// <remarks>
/// Das Popup der Vervollständigung (TAtlasCompletionPopup) als Ansicht des Controllers (IAtlasCompletionView,
/// IAtlasCompletionSyntaxView, IAtlasCompletionHiddenView aus Atlas.IDE.Editor.Completion.Contract).
/// Reicht weiter und meldet den Stand der Liste für den Selbsttest (TAtlasCompletionProbe, #3638); der Controller hält
/// den Adapter.</remarks>
unit Atlas.IDE.Editor.Completion.Hosting.PopupView;

interface

uses
  System.Types,
  Atlas.Plugin.Completion.Contract,
  Atlas.IDE.Base.Foundation.SelfTest,
  Atlas.IDE.Editor.Completion.Contract,
  Atlas.IDE.Editor.Framework.CompletionList.Ranking,
  Atlas.IDE.Editor.Completion.Hosting.Popup;

type
  /// <summary>Adapter: das Popup als Ansicht des Controllers; meldet dem Selbsttest.</summary>
  TAtlasCompletionPopupView = class(TInterfacedObject, IAtlasCompletionView, IAtlasCompletionSyntaxView,
    IAtlasCompletionHiddenView)
  private
    FPopup: TAtlasCompletionPopup;
    FPublish: TAtlasSelfTestPublish;
  public
    /// <summary>APopup lebt so lange wie die Nutzer des Adapters (Controller); APublish meldet die
    /// gezeigten Einträge an den Selbsttest (nil: nicht melden).</summary>
    constructor Create(APopup: TAtlasCompletionPopup; const APublish: TAtlasSelfTestPublish);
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
  end;

implementation

uses
  Atlas.IDE.Editor.Completion.Hosting.ProbeValue;

{ TAtlasCompletionPopupView }

constructor TAtlasCompletionPopupView.Create(APopup: TAtlasCompletionPopup;
  const APublish: TAtlasSelfTestPublish);
begin
  inherited Create;
  FPopup := APopup;
  FPublish := APublish;
end;

procedure TAtlasCompletionPopupView.ShowList(const AItems: TAtlasCompletionItems; const AOrder: TArray<Integer>;
  ASelected: Integer; const APattern: string);
begin
  FPopup.ShowList(AItems, AOrder, ASelected, APattern);
  TAtlasCompletionProbe.Show(FPublish, AItems, AOrder);
end;

procedure TAtlasCompletionPopupView.HideList;
begin
  FPopup.HideList;
  TAtlasCompletionProbe.Hide(FPublish);
end;

procedure TAtlasCompletionPopupView.ShowEmpty(const APrefix: string; ATotal: Integer);
begin
  FPopup.ShowEmpty(APrefix, ATotal);
  TAtlasCompletionProbe.ShowEmpty(FPublish);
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

end.
