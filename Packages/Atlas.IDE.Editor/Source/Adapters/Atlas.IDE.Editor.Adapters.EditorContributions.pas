/// <summary>Beiträge der Editor-Funktionen zu Einstellungen, Thema und Befehlspalette von Base.</summary>
/// <remarks>
/// Beiträge der Editor-Funktionen zu den Abläufen von Base (#2935): nach geänderten Einstellungen
/// (IAtlasAppliesSettings), nach gewechseltem IDE-Thema (IAtlasFollowsTheme) und Befehle für Palette und Tasten
/// (IAtlasCommandSource). Mit #2929 übernimmt die Modulklasse des Editor-Moduls diese Rolle. Was zu tun ist,
/// reicht Composition.Editor als Methodenreferenzen herein; ein Adapter bindet keine Composition ein. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Editor.Adapters.EditorContributions;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Foundation.Modules;

type
  /// <summary>Befehle der Editor-Funktionen in der Reihenfolge, in der die Palette sie bei Gleichstand zeigt.
  /// </summary>
  TAtlasEditorCommandList = record
  private
    FItems: TArray<TAtlasModuleCommand>;
  public
    /// <summary>Befehl AId mit dem Text ATextId; immer sichtbar.</summary>
    procedure Add(const AId: string; ATextId: TAtlasTextId; const ARun: TProc); overload;
    /// <summary>Wie oben; nur sichtbar, solange AVisible True liefert (#520).</summary>
    procedure Add(const AId: string; ATextId: TAtlasTextId; const ARun: TProc; const AVisible: TFunc<Boolean>);
      overload;
    /// <summary>Befehl AId mit dem Text ACaption (Texte des Moduls); nur sichtbar, solange AVisible True liefert.
    /// </summary>
    procedure AddText(const AId, ACaption: string; const ARun: TProc; const AVisible: TFunc<Boolean>);
    /// <summary>Gesammelte Befehle in der Reihenfolge des Hinzufügens.</summary>
    function Items: TArray<TAtlasModuleCommand>;
  end;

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

{ TAtlasEditorCommandList }

procedure TAtlasEditorCommandList.Add(const AId: string; ATextId: TAtlasTextId; const ARun: TProc);
begin
  Add(AId, ATextId, ARun, nil);
end;

procedure TAtlasEditorCommandList.Add(const AId: string; ATextId: TAtlasTextId; const ARun: TProc;
  const AVisible: TFunc<Boolean>);
begin
  AddText(AId, TAtlasStrings.Text(ATextId), ARun, AVisible);
end;

procedure TAtlasEditorCommandList.AddText(const AId, ACaption: string; const ARun: TProc;
  const AVisible: TFunc<Boolean>);
var
  mCommand: TAtlasModuleCommand;
begin
  mCommand := Default(TAtlasModuleCommand);
  mCommand.Id := AId;
  mCommand.Caption := ACaption;
  mCommand.Run := ARun;
  mCommand.Visible := AVisible;
  SetLength(FItems, Length(FItems) + 1);
  FItems[High(FItems)] := mCommand;
end;

function TAtlasEditorCommandList.Items: TArray<TAtlasModuleCommand>;
begin
  Result := FItems;
end;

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
