/// <summary>Beiträge der Editor-Funktionen zu Einstellungen, Thema und Befehlspalette von Base.</summary>
/// <remarks>
/// Base fragt sie über drei Verträge ab (#2935): nach geänderten Einstellungen (IAtlasAppliesSettings), nach
/// gewechseltem IDE-Thema (IAtlasFollowsTheme) und für Palette und Tasten (IAtlasCommandSource). Was zu tun ist, reicht
/// Atlas.IDE.Editor.Shell.Composition.Start als Methodenreferenzen herein; ein Adapter bindet keine Composition ein.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Adapters.EditorContributions;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules;

type
  /// <summary>Was die Editor-Funktionen beitragen.</summary>
  TAtlasEditorContributionHooks = record
    /// <summary>Nach geänderten Einstellungen.</summary>
    ApplySettings: TProc;
    /// <summary>Nach gewechseltem Thema der IDE.</summary>
    ThemeChanged: TProc;
    /// <summary>Befehle; bei jedem Aufruf neu gebaut (Texte in der aktuellen Sprache).</summary>
    Commands: TFunc<TArray<TAtlasModuleCommand>>;
  end;

  TAtlasEditorContributionsAdapter = class(TInterfacedObject, IAtlasAppliesSettings, IAtlasFollowsTheme,
    IAtlasCommandSource)
  private
    FHooks: TAtlasEditorContributionHooks;
  public
    /// <summary>Adapter über die Rückrufe AHooks der Shell.</summary>
    constructor Create(const AHooks: TAtlasEditorContributionHooks);
    /// <inheritdoc/>
    procedure ApplySettings;
    /// <inheritdoc/>
    procedure ThemeChanged;
    /// <inheritdoc/>
    function Commands: TArray<TAtlasModuleCommand>;
  end;

implementation

{ TAtlasEditorContributionsAdapter }

constructor TAtlasEditorContributionsAdapter.Create(const AHooks: TAtlasEditorContributionHooks);
begin
  inherited Create;
  FHooks := AHooks;
end;

procedure TAtlasEditorContributionsAdapter.ApplySettings;
begin
  if Assigned(FHooks.ApplySettings) then
  begin
    FHooks.ApplySettings();
  end;
end;

procedure TAtlasEditorContributionsAdapter.ThemeChanged;
begin
  if Assigned(FHooks.ThemeChanged) then
  begin
    FHooks.ThemeChanged();
  end;
end;

function TAtlasEditorContributionsAdapter.Commands: TArray<TAtlasModuleCommand>;
begin
  Result := nil;
  if Assigned(FHooks.Commands) then
  begin
    Result := FHooks.Commands();
  end;
end;

end.
