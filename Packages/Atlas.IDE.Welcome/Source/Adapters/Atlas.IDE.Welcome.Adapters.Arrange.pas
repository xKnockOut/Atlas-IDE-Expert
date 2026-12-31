/// <summary>„Seite anpassen“ für die Tafeln: reicht die Quelle an die Layouts der Seite weiter.</summary>
/// <remarks>
/// „Seite anpassen“ (#767) für die Tafeln: reicht IAtlasWelcomeArrangeSource an die Layouts der Seite
/// (TAtlasWelcomeArrangeTarget, Umsetzung in Atlas.IDE.Welcome.Shell.Layouts) weiter. Die Composition legt ihn an und
/// gibt ihn der Steuerung mit.
/// Das Kontextmenü der Tafel fragt dieselbe Quelle nach den Befehlen eigener Kacheln (IAtlasOwnTileMenu, #3807); sie
/// kommen aus TAtlasWelcomeArrangeTarget.OwnTiles.</remarks>
unit Atlas.IDE.Welcome.Adapters.Arrange;

interface

uses
  System.Types,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.OwnTileStates,
  Atlas.IDE.Welcome.Page.Contract.Sources;

type
  /// <summary>Was „Seite anpassen“ von den Layouts der Seite braucht; die Shell leitet ab.</summary>
  TAtlasWelcomeArrangeTarget = class(TInterfacedObject)
  private
    FOwnTiles: IAtlasOwnTileMenu;
  public
    /// <summary>Willkommensseite an und eigenes Layout erlaubt?</summary>
    function CanCustomize: Boolean; virtual; abstract;
    /// <summary>Bearbeitungsmodus an?</summary>
    function Editing: Boolean; virtual; abstract;
    /// <summary>Schaltet den Bearbeitungsmodus ein oder aus und lässt die Tafeln neu füllen.</summary>
    procedure SetEditing(AOn: Boolean); virtual; abstract;
    /// <summary>Namen aller gespeicherten Layouts.</summary>
    function LayoutNames: TArray<string>; virtual; abstract;
    /// <summary>Name des aktiven Layouts.</summary>
    function ActiveLayout: string; virtual; abstract;
    /// <summary>Angemeldete Bereiche des Katalogs und eigene Kacheln mit Titel, Beschreibung und Einstellung.</summary>
    function Catalog: TArray<TAtlasWelcomeCatalogEntry>; virtual; abstract;
    /// <summary>Speichert Plätze, Breiten oder Spalten des aktiven Layouts, wenn sie sich geändert haben.</summary>
    procedure Arrange(const ALayout: TAtlasWelcomeLayout); virtual; abstract;
    /// <summary>Schaltet den Bereich AId ein und setzt ihn in Spalte AColumn vor ABefore. Eine eigene Kachel über der
    /// Höchstzahl bleibt aus, OnNotice sagt es.</summary>
    procedure ShowSection(const AId: string; AColumn: Integer; const ABefore: string); virtual; abstract;
    /// <summary>Schaltet den Bereich AId aus.</summary>
    procedure HideSection(const AId: string); virtual; abstract;
    /// <summary>Blendet AId wie am Element aus (mit „Rückgängig“ an APoint), sonst und bei eigenen Kacheln wie das
    /// Auge.</summary>
    procedure HideSectionAt(const AId: string; const APoint: TPoint); virtual; abstract;
    /// <summary>Öffnet die Optionsseite mit der Einstellung des Bereichs AId, bei eigenen Kacheln mit deren Liste.
    /// </summary>
    procedure ShowSectionSettings(const AId: string); virtual; abstract;
    /// <summary>Macht das Layout AName zum aktiven.</summary>
    procedure SwitchLayout(const AName: string); virtual; abstract;
    /// <summary>Legt eine Kopie des aktiven Layouts unter AName an; False bei leerem oder vergebenem Namen.</summary>
    function AddLayout(const AName: string): Boolean; virtual; abstract;
    /// <summary>Benennt das aktive Layout in AName um; False bei leerem oder vergebenem Namen.</summary>
    function RenameLayout(const AName: string): Boolean; virtual; abstract;
    /// <summary>Löscht das aktive Layout; False beim letzten.</summary>
    function DeleteLayout: Boolean; virtual; abstract;
    /// <summary>Setzt die Layouts auf die Vorgabe zurück.</summary>
    procedure ResetLayout; virtual; abstract;
    /// <summary>„Bearbeiten …“ und „Aktualisieren“ eigener Kacheln (#3807); nil, solange es keine Verwaltung gibt.
    /// </summary>
    property OwnTiles: IAtlasOwnTileMenu read FOwnTiles write FOwnTiles;
  end;

  TAtlasIdeWelcomeArrange = class(TInterfacedObject, IAtlasWelcomeArrangeSource, IAtlasOwnTileMenu)
  private
    FLayouts: TAtlasWelcomeArrangeTarget;
    // Hält die Layouts am Leben, solange eine Tafel diese Quelle hält.
    FLayoutsRef: IInterface;
  public
    /// <summary>Quelle über den Layouts ALayouts; hält sie per Referenz.</summary>
    constructor Create(ALayouts: TAtlasWelcomeArrangeTarget);
    { IAtlasWelcomeArrangeSource }
    /// <inheritdoc/>
    function CanCustomize: Boolean;
    /// <inheritdoc/>
    function Editing: Boolean;
    /// <inheritdoc/>
    procedure SetEditing(AOn: Boolean);
    /// <inheritdoc/>
    function LayoutNames: TArray<string>;
    /// <inheritdoc/>
    function ActiveLayout: string;
    /// <inheritdoc/>
    function Catalog: TArray<TAtlasWelcomeCatalogEntry>;
    /// <inheritdoc/>
    procedure Arrange(const ALayout: TAtlasWelcomeLayout);
    /// <inheritdoc/>
    procedure ShowSection(const AId: string; AColumn: Integer; const ABefore: string);
    /// <inheritdoc/>
    procedure HideSection(const AId: string);
    /// <inheritdoc/>
    procedure HideSectionAt(const AId: string; const APoint: TPoint);
    /// <inheritdoc/>
    procedure ShowSectionSettings(const AId: string);
    /// <inheritdoc/>
    procedure SwitchLayout(const AName: string);
    /// <inheritdoc/>
    function AddLayout(const AName: string): Boolean;
    /// <inheritdoc/>
    function RenameLayout(const AName: string): Boolean;
    /// <inheritdoc/>
    function DeleteLayout: Boolean;
    /// <inheritdoc/>
    procedure ResetLayout;
    { IAtlasOwnTileMenu }
    /// <inheritdoc/>
    function ActionsOf(const AId: string): TAtlasOwnTileActions;
    /// <inheritdoc/>
    procedure EditTile(const AId: string);
    /// <inheritdoc/>
    procedure RefreshTile(const AId: string);
  end;

implementation

{ TAtlasIdeWelcomeArrange }

constructor TAtlasIdeWelcomeArrange.Create(ALayouts: TAtlasWelcomeArrangeTarget);
begin
  inherited Create;
  FLayouts := ALayouts;
  FLayoutsRef := ALayouts;
end;

function TAtlasIdeWelcomeArrange.CanCustomize: Boolean;
begin
  Result := FLayouts.CanCustomize;
end;

function TAtlasIdeWelcomeArrange.Editing: Boolean;
begin
  Result := FLayouts.Editing;
end;

procedure TAtlasIdeWelcomeArrange.SetEditing(AOn: Boolean);
begin
  FLayouts.SetEditing(AOn);
end;

function TAtlasIdeWelcomeArrange.LayoutNames: TArray<string>;
begin
  Result := FLayouts.LayoutNames;
end;

function TAtlasIdeWelcomeArrange.ActiveLayout: string;
begin
  Result := FLayouts.ActiveLayout;
end;

function TAtlasIdeWelcomeArrange.Catalog: TArray<TAtlasWelcomeCatalogEntry>;
begin
  Result := FLayouts.Catalog;
end;

procedure TAtlasIdeWelcomeArrange.Arrange(const ALayout: TAtlasWelcomeLayout);
begin
  FLayouts.Arrange(ALayout);
end;

procedure TAtlasIdeWelcomeArrange.ShowSection(const AId: string; AColumn: Integer; const ABefore: string);
begin
  FLayouts.ShowSection(AId, AColumn, ABefore);
end;

procedure TAtlasIdeWelcomeArrange.HideSection(const AId: string);
begin
  FLayouts.HideSection(AId);
end;

procedure TAtlasIdeWelcomeArrange.HideSectionAt(const AId: string; const APoint: TPoint);
begin
  FLayouts.HideSectionAt(AId, APoint);
end;

procedure TAtlasIdeWelcomeArrange.ShowSectionSettings(const AId: string);
begin
  FLayouts.ShowSectionSettings(AId);
end;

procedure TAtlasIdeWelcomeArrange.SwitchLayout(const AName: string);
begin
  FLayouts.SwitchLayout(AName);
end;

function TAtlasIdeWelcomeArrange.AddLayout(const AName: string): Boolean;
begin
  Result := FLayouts.AddLayout(AName);
end;

function TAtlasIdeWelcomeArrange.RenameLayout(const AName: string): Boolean;
begin
  Result := FLayouts.RenameLayout(AName);
end;

function TAtlasIdeWelcomeArrange.DeleteLayout: Boolean;
begin
  Result := FLayouts.DeleteLayout;
end;

procedure TAtlasIdeWelcomeArrange.ResetLayout;
begin
  FLayouts.ResetLayout;
end;

function TAtlasIdeWelcomeArrange.ActionsOf(const AId: string): TAtlasOwnTileActions;
begin
  Result := [];
  if FLayouts.OwnTiles <> nil then
  begin
    Result := FLayouts.OwnTiles.ActionsOf(AId);
  end;
end;

procedure TAtlasIdeWelcomeArrange.EditTile(const AId: string);
begin
  if FLayouts.OwnTiles <> nil then
  begin
    FLayouts.OwnTiles.EditTile(AId);
  end;
end;

procedure TAtlasIdeWelcomeArrange.RefreshTile(const AId: string);
begin
  if FLayouts.OwnTiles <> nil then
  begin
    FLayouts.OwnTiles.RefreshTile(AId);
  end;
end;

end.
