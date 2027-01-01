/// <summary>Neuer Abschnitt „Willkommensseite“ für eine Optionsseite, verbunden mit Base und den Kacheln.</summary>
/// <remarks>
/// Abschnitt „Willkommensseite“ im Optionsdialog, IDE-Teil des Moduls Willkommensseite (#1456). Die Composition
/// meldet ihn an (TAtlasSettingsSectionAdapter); je Optionsseite entsteht hier ein Abschnitt mit Regeln und Haken:
/// - „Zählung zurücksetzen“ leert die Befehlsnutzung von Base (IAtlasCommandUsage, meldet das selbst an alle
///   Hörer),
/// - „Gesperrte Tipps wieder zeigen“ hebt die Sperren von „Atlas entdecken“ (#757) auf und speichert sie sofort (Haken
///   der Composition).
/// - Schalter der Kacheln anderer Module (#1903): aus dem Kachel-Vertrag (SwitchKey, SettingsKey), in Reihenfolge der
///   Kacheln; die Willkommensseite kennt die Schlüssel der Module nicht.
/// - Eigene Kacheln (#3807): Kacheln der .atlas und Dialog „Kachel bearbeiten“ aus TAtlasIdeOwnTileEditing.</remarks>
unit Atlas.IDE.Welcome.Shell.SettingsSection.Build;

interface

uses
  System.SysUtils,
  Atlas.IDE.Welcome.Page.Hosting.SettingsSection;

type
  /// <summary>Baut den Inhalt des Abschnitts mit allen Haken.</summary>
  TAtlasWelcomeSettingsBuild = class
  public
    /// <summary>Neuer Abschnitt für eine Optionsseite. AUnblockTips hebt die Sperren von „Atlas entdecken“
    /// auf.</summary>
    class function NewSection(const AUnblockTips: TProc): TAtlasWelcomeSettingsSection; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.Plugin.Settings.Catalog,
  Atlas.IDE.Base.Foundation.WelcomeTiles,
  Atlas.IDE.Base.Core.Modules.BaseServices,
  Atlas.IDE.Welcome.Shell.LayoutSettings,
  Atlas.IDE.Welcome.Shell.OwnTileEditing,
  Atlas.Plugin.OwnTiles.Contract;

/// <summary>Schalter der Kacheln anderer Module in Reihenfolge ihrer Kacheln.</summary>
function TileSwitches: TArray<TAtlasWelcomeTileSwitch>;
var
  mInfos: TArray<TAtlasWelcomeTileInfo>;
  mItem: IInterface;
  mTile: IAtlasWelcomeTile;
  mInfo: TAtlasWelcomeTileInfo;
  mSwitch: TAtlasWelcomeTileSwitch;
  mCatalog: TAtlasSettingsCatalog;
  mIndex: Integer;
begin
  Result := nil;
  mInfos := nil;
  for mItem in AtlasModuleRegistry.FindAll(IAtlasWelcomeTile) do
  begin
    if Supports(mItem, IAtlasWelcomeTile, mTile) and (mTile.Info.SwitchKey <> '') then
    begin
      mInfos := mInfos + [mTile.Info];
    end;
  end;
  if Length(mInfos) = 0 then
  begin
    Exit;
  end;
  TArray.Sort<TAtlasWelcomeTileInfo>(mInfos, TComparer<TAtlasWelcomeTileInfo>.Construct(
    function(const ALeft, ARight: TAtlasWelcomeTileInfo): Integer
    begin
      Result := ALeft.Order - ARight.Order;
      if Result = 0 then
      begin
        Result := CompareText(ALeft.Id, ARight.Id);
      end;
    end));
  mCatalog := TAtlasSettingsCatalog.CreateDefault;
  try
    for mInfo in mInfos do
    begin
      mSwitch := Default(TAtlasWelcomeTileSwitch);
      mSwitch.Key := mInfo.SwitchKey;
      mSwitch.SettingsKey := mInfo.SettingsKey;
      mIndex := mCatalog.IndexOfKey(mInfo.SwitchKey);
      if mIndex >= 0 then
      begin
        mSwitch.Setting := mCatalog[mIndex].Name;
      end;
      Result := Result + [mSwitch];
    end;
  finally
    mCatalog.Free;
  end;
end;

{ TAtlasWelcomeSettingsBuild }

class function TAtlasWelcomeSettingsBuild.NewSection(const AUnblockTips: TProc): TAtlasWelcomeSettingsSection;
var
  mUnblock: TProc;
begin
  Result := TAtlasWelcomeSettingsSection.Create(TAtlasWelcomeCustomizing.SettingsRules);
  mUnblock := AUnblockTips;
  Result.OwnTiles.OnReadTeam :=
    function: string
    begin
      Result := TAtlasIdeOwnTileEditing.TeamTiles;
    end;
  Result.OwnTiles.OnEdit :=
    function(var ATile: TAtlasOwnTile): Boolean
    begin
      Result := TAtlasIdeOwnTileEditing.Edit(ATile);
    end;
  Result.Hooks.TileSwitches := TileSwitches;
  Result.Hooks.OnResetUsage :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.Settings,
        procedure
        begin
          TAtlasBaseServices.CommandUsage.ResetCounts;
        end);
    end;
  Result.Hooks.OnUnblockTips :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.Settings,
        procedure
        begin
          if Assigned(mUnblock) then
          begin
            mUnblock();
          end;
        end);
    end;
end;

end.
