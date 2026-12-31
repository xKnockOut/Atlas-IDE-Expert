/// <summary>Ablauf der offenen Liste als IAtlasCompletionController für Editor und Eingabefelder.</summary>
/// <remarks>
/// Der Ablauf der offenen Liste (TAtlasCompletionController) als IAtlasCompletionController für Editor und
/// Eingabefelder. Hält den Controller und gibt ihn mit der letzten Referenz frei; Lerngewichtung (#418) und Favoriten
/// (#458) schaltet er über die Ablagen, die der Konstruktor bekommt. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Completion.Providers.Controller;

interface

uses
  Atlas.Plugin.Completion.Contract,
  Atlas.Plugin.Completion.History,
  Atlas.Plugin.Completion.SavedFavorites,
  Atlas.IDE.Editor.Completion.Contract,
  Atlas.IDE.Editor.Completion.Internals.Controller;

type
  TAtlasCompletionControllerProvider = class(TInterfacedObject, IAtlasCompletionController)
  private
    FController: TAtlasCompletionController;
    FHistory: IAtlasIdeHistory;
    FFavorites: IAtlasIdeFavorites;
  public
    /// <summary>Liste über AProvider, gezeigt in AView; AHistory und AFavorites sind die Ablagen für Gewichtung und
    /// Favoriten, nil = die Liste kennt sie nicht.</summary>
    constructor Create(const AProvider: IAtlasCompletionProvider; const AView: IAtlasCompletionView;
      const AHistory: IAtlasIdeHistory; const AFavorites: IAtlasIdeFavorites);
    destructor Destroy; override;
    /// <inheritdoc/>
    function GetActive: Boolean;
    /// <inheritdoc/>
    function GetVisible: Boolean;
    /// <inheritdoc/>
    function GetEmpty: Boolean;
    /// <inheritdoc/>
    function GetPassive: Boolean;
    /// <inheritdoc/>
    function GetPrefix: string;
    /// <inheritdoc/>
    function GetOptions: TAtlasCompletionListOptions;
    /// <inheritdoc/>
    procedure SetOptions(const AValue: TAtlasCompletionListOptions);
    /// <inheritdoc/>
    function GetOnCommit: TAtlasCommitEvent;
    /// <inheritdoc/>
    procedure SetOnCommit(const AValue: TAtlasCommitEvent);
    /// <inheritdoc/>
    function GetOnInaccessible: TAtlasCommitEvent;
    /// <inheritdoc/>
    procedure SetOnInaccessible(const AValue: TAtlasCommitEvent);
    /// <inheritdoc/>
    procedure Start(const AContext: TAtlasContext);
    /// <inheritdoc/>
    function Dismissed(const AContext: TAtlasContext): Boolean;
    /// <inheritdoc/>
    procedure UpdatePrefix(const APrefix: string);
    /// <inheritdoc/>
    procedure Requery(const AContext: TAtlasContext);
    /// <inheritdoc/>
    procedure Close;
    /// <inheritdoc/>
    function HandleKey(AKey: TAtlasNavigationKey): Boolean;
    /// <inheritdoc/>
    procedure Select(APosition: Integer);
    /// <inheritdoc/>
    procedure CommitSelected;
    /// <inheritdoc/>
    procedure SelectChip(AChip: TAtlasChip);
    /// <inheritdoc/>
    procedure SelectChipAt(AIndex: Integer);
    /// <inheritdoc/>
    function ToggleFavorite(APosition: Integer; out AItem: TAtlasCompletionItem): TAtlasFavoriteToggle;
    /// <inheritdoc/>
    function ToggleSelectedFavorite(out AItem: TAtlasCompletionItem): TAtlasFavoriteToggle;
    /// <inheritdoc/>
    function CanRevealInaccessible: Boolean;
    /// <inheritdoc/>
    function RevealInaccessible: Boolean;
    /// <inheritdoc/>
    function SelectedItem(out AItem: TAtlasCompletionItem): Boolean;
    /// <inheritdoc/>
    function CanCommitOnCharacter: Boolean;
    /// <inheritdoc/>
    function NeedsQuery(const APrefix: string): Boolean;
    /// <inheritdoc/>
    function SetMode: Boolean;
  end;

implementation

{ TAtlasCompletionControllerProvider }

constructor TAtlasCompletionControllerProvider.Create(const AProvider: IAtlasCompletionProvider;
  const AView: IAtlasCompletionView; const AHistory: IAtlasIdeHistory; const AFavorites: IAtlasIdeFavorites);
begin
  inherited Create;
  FHistory := AHistory;
  FFavorites := AFavorites;
  FController := TAtlasCompletionController.Create(AProvider, AView);
end;

destructor TAtlasCompletionControllerProvider.Destroy;
begin
  FController.Free;
  inherited;
end;

function TAtlasCompletionControllerProvider.GetActive: Boolean;
begin
  Result := FController.Active;
end;

function TAtlasCompletionControllerProvider.GetVisible: Boolean;
begin
  Result := FController.Visible;
end;

function TAtlasCompletionControllerProvider.GetEmpty: Boolean;
begin
  Result := FController.Empty;
end;

function TAtlasCompletionControllerProvider.GetPassive: Boolean;
begin
  Result := FController.Passive;
end;

function TAtlasCompletionControllerProvider.GetPrefix: string;
begin
  Result := FController.Prefix;
end;

function TAtlasCompletionControllerProvider.GetOptions: TAtlasCompletionListOptions;
begin
  Result.GroupInherited := FController.GroupInherited;
  Result.ExpectedTypeGroups := FController.ExpectedTypeGroups;
  Result.ChipsEnabled := FController.ChipsEnabled;
  Result.ListMode := FController.ListMode;
  Result.ListScope := FController.ListScope;
  Result.Learning := FController.Usage <> nil;
  Result.Favorites := FController.Favorites <> nil;
end;

procedure TAtlasCompletionControllerProvider.SetOptions(const AValue: TAtlasCompletionListOptions);
begin
  FController.GroupInherited := AValue.GroupInherited;
  FController.ExpectedTypeGroups := AValue.ExpectedTypeGroups;
  FController.ChipsEnabled := AValue.ChipsEnabled;
  FController.ListMode := AValue.ListMode;
  FController.ListScope := AValue.ListScope;
  // Lernende Gewichtung (#418) und Favoriten (#458) aus ihren Ablagen.
  FController.Usage := nil;
  if AValue.Learning and (FHistory <> nil) then
  begin
    FController.Usage := FHistory.Usage;
  end;
  FController.Favorites := nil;
  if AValue.Favorites and (FFavorites <> nil) then
  begin
    FController.Favorites := FFavorites.Favorites;
  end;
end;

function TAtlasCompletionControllerProvider.GetOnCommit: TAtlasCommitEvent;
begin
  Result := FController.OnCommit;
end;

procedure TAtlasCompletionControllerProvider.SetOnCommit(const AValue: TAtlasCommitEvent);
begin
  FController.OnCommit := AValue;
end;

function TAtlasCompletionControllerProvider.GetOnInaccessible: TAtlasCommitEvent;
begin
  Result := FController.OnInaccessible;
end;

procedure TAtlasCompletionControllerProvider.SetOnInaccessible(const AValue: TAtlasCommitEvent);
begin
  FController.OnInaccessible := AValue;
end;

procedure TAtlasCompletionControllerProvider.Start(const AContext: TAtlasContext);
begin
  FController.Start(AContext);
end;

function TAtlasCompletionControllerProvider.Dismissed(const AContext: TAtlasContext): Boolean;
begin
  Result := FController.Dismissed(AContext);
end;

procedure TAtlasCompletionControllerProvider.UpdatePrefix(const APrefix: string);
begin
  FController.UpdatePrefix(APrefix);
end;

procedure TAtlasCompletionControllerProvider.Requery(const AContext: TAtlasContext);
begin
  FController.Requery(AContext);
end;

procedure TAtlasCompletionControllerProvider.Close;
begin
  FController.Close;
end;

function TAtlasCompletionControllerProvider.HandleKey(AKey: TAtlasNavigationKey): Boolean;
begin
  Result := FController.HandleKey(AKey);
end;

procedure TAtlasCompletionControllerProvider.Select(APosition: Integer);
begin
  FController.Select(APosition);
end;

procedure TAtlasCompletionControllerProvider.CommitSelected;
begin
  FController.CommitSelected;
end;

procedure TAtlasCompletionControllerProvider.SelectChip(AChip: TAtlasChip);
begin
  FController.SelectChip(AChip);
end;

procedure TAtlasCompletionControllerProvider.SelectChipAt(AIndex: Integer);
begin
  FController.SelectChipAt(AIndex);
end;

function TAtlasCompletionControllerProvider.ToggleFavorite(APosition: Integer;
  out AItem: TAtlasCompletionItem): TAtlasFavoriteToggle;
begin
  Result := FController.ToggleFavorite(APosition, AItem);
end;

function TAtlasCompletionControllerProvider.ToggleSelectedFavorite(out AItem: TAtlasCompletionItem):
  TAtlasFavoriteToggle;
begin
  Result := FController.ToggleSelectedFavorite(AItem);
end;

function TAtlasCompletionControllerProvider.CanRevealInaccessible: Boolean;
begin
  Result := FController.CanRevealInaccessible;
end;

function TAtlasCompletionControllerProvider.RevealInaccessible: Boolean;
begin
  Result := FController.RevealInaccessible;
end;

function TAtlasCompletionControllerProvider.SelectedItem(out AItem: TAtlasCompletionItem): Boolean;
begin
  Result := FController.SelectedItem(AItem);
end;

function TAtlasCompletionControllerProvider.CanCommitOnCharacter: Boolean;
begin
  Result := FController.CanCommitOnCharacter;
end;

function TAtlasCompletionControllerProvider.NeedsQuery(const APrefix: string): Boolean;
begin
  Result := FController.NeedsQuery(APrefix);
end;

function TAtlasCompletionControllerProvider.SetMode: Boolean;
begin
  Result := FController.SetMode;
end;

end.
