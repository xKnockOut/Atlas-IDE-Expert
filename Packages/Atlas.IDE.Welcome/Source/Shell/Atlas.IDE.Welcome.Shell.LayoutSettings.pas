/// <summary>Layouts der Willkommensseite im Abgleich mit den Plugin-Einstellungen.</summary>
/// <remarks>
/// Benannte Layouts der Willkommensseite (#767) in den Einstellungen des Plugins, ohne VCL und Open Tools API.
/// - TAtlasWelcomeCustomizing: Katalog der Atlas-Bereiche mit dem Schlüssel
///   ihrer Einstellung. Sichtbar ist ein Bereich, wenn seine Einstellung an
///   ist (Auge, Schnellschalter #604 und Optionsseite #227 sind dasselbe).
///   Das aktive Layout liest seine Sichtbarkeit und Spaltenzahl aus den
///   Einstellungen; beim Wechsel des Layouts merkt sich das alte seine
///   Sichtbarkeit, das neue schreibt seine in die Einstellungen. Neue Bereiche
///   späterer Versionen kommen ans Ende der Spalte mit dem meisten Platz.
/// - Eigene Kacheln (#3807) stehen nicht im Katalog, verhalten sich aber wie
///   seine Bereiche: Auge und Layouts schalten ihren Eintrag in den
///   Einstellungen (TAtlasOwnTileSettings). Eine neue kommt ans Ende der Spalte
///   mit den wenigsten Plätzen, unabhängig von Höhen und Schaltern: Solange nur
///   die Vorgabe gilt, wird ihr Platz nicht gespeichert und darf nicht springen.</remarks>
unit Atlas.IDE.Welcome.Shell.LayoutSettings;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.Layouts;

type
  /// <summary>Ein Atlas-Bereich, der sich anordnen und ausblenden lässt.</summary>
  TAtlasWelcomeCatalogItem = record
    Id: string;
    /// <summary>Registry-Name der Einstellung, die den Bereich zeigt (z. B. WelcomePageStatusTile).</summary>
    Setting: string;
    /// <summary>Eintrag des Katalogs: Bereich AId mit dem Schlüssel ASetting seiner Einstellung.</summary>
    class function Create(const AId, ASetting: string): TAtlasWelcomeCatalogItem; static;
  end;

  TAtlasWelcomeCustomizing = class
  public
    /// <summary>Alle Atlas-Bereiche in der Reihenfolge des Atlas-Layouts (ohne Kopf, Suchfeld und „Atlas“).
    /// </summary>
    class function Catalog: TArray<TAtlasWelcomeCatalogItem>; static;
    /// <summary>Registry-Name der Einstellung von AId; '' für Bereiche außerhalb des Katalogs.</summary>
    class function SettingOf(const AId: string): string; static;
    /// <summary>Steht AId im Katalog der Atlas-Bereiche?</summary>
    class function InCatalog(const AId: string): Boolean; static;
    /// <summary>ALayout, in dem jeder Platz zählt, auch der ausgeblendeter Bereiche.</summary>
    class function EverySlotCounted(const ALayout: TAtlasWelcomeLayout): TAtlasWelcomeLayout; static;
    /// <summary>Ist die Einstellung des Bereichs an? Bereiche außerhalb des Katalogs gelten als an.</summary>
    class function IsOn(const ASettings: TAtlasPluginSettings; const AId: string): Boolean; static;
    /// <summary>Einstellung des Bereichs an- oder ausschalten. Text-Schalter (welcomePage.whatsNew) bekommen
    /// beim Einschalten ihren Vorgabewert, beim Ausschalten "off".</summary>
    class function WithSection(const ASettings: TAtlasPluginSettings; const AId: string;
      AOn: Boolean): TAtlasPluginSettings; static;
    /// <summary>Layouts aus den Einstellungen; das aktive mit Spalten und Sichtbarkeit aus den Einstellungen.
    /// </summary>
    class function Load(const ASettings: TAtlasPluginSettings): TAtlasWelcomeLayouts; static;
    /// <summary>ALayouts in die Einstellungen (Liste, aktives Layout, Spalten); die Sichtbarkeit des aktiven
    /// Layouts kommt aus den Einstellungen.</summary>
    class function Stored(const ASettings: TAtlasPluginSettings;
      const ALayouts: TAtlasWelcomeLayouts): TAtlasPluginSettings; static;
    /// <summary>Wie Stored, dazu die Sichtbarkeit des aktiven Layouts in die Einstellungen der Bereiche.
    /// </summary>
    class function Applied(const ASettings: TAtlasPluginSettings;
      const ALayouts: TAtlasWelcomeLayouts): TAtlasPluginSettings; static;
    /// <summary>Layout AName aktivieren: das bisherige merkt sich seine Sichtbarkeit, das neue setzt seine.
    /// Unverändert, wenn es AName nicht gibt.</summary>
    class function Switched(const ASettings: TAtlasPluginSettings; const AName: string): TAtlasPluginSettings;
      static;
    /// <summary>„Zurücksetzen“: aktives Layout mit Plätzen, Breiten und Spalten von Atlas (#753); Name und
    /// Sichtbarkeit bleiben.</summary>
    class function Reset(const ASettings: TAtlasPluginSettings): TAtlasPluginSettings; static;
    /// <summary>Katalogbereiche aus ARegistered, deren Einstellung aus ist (Leiste „Ausgeblendet“).</summary>
    class function Hidden(const ASettings: TAtlasPluginSettings; const ARegistered: TArray<string>): TArray<string>;
      static;
    /// <summary>Bereiche aus ARegistered, die das aktive Layout nicht kennt, ans Ende der Spalte mit dem
    /// meisten Platz. AAdded nennt sie; gespeichert wird nur, wenn schon eigene Layouts gespeichert sind
    /// (sonst gilt weiter die Vorgabe).</summary>
    class function Adopted(const ASettings: TAtlasPluginSettings; const ARegistered: TArray<string>;
      const AWeight: TAtlasWelcomeWeight; out AAdded: TArray<string>): TAtlasPluginSettings; static;
    /// <summary>ALayout mit Plätzen für alle Bereiche aus ARegistered: APlaced nennt die neu aufgenommenen eigenen
    /// Kacheln, AAdded die übrigen neuen Bereiche (für „Neu in Atlas“).</summary>
    class function Placed(const ALayout: TAtlasWelcomeLayout; const ARegistered: TArray<string>;
      const AWeight: TAtlasWelcomeWeight; out APlaced, AAdded: TArray<string>): TAtlasWelcomeLayout; static;
    /// <summary>ASettings ohne die Plätze der gelöschten Kacheln AIds in allen Layouts.</summary>
    class function Forgotten(const ASettings: TAtlasPluginSettings; const AIds: TArray<string>): TAtlasPluginSettings;
      static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Plugin.OwnTiles.Store,
  Atlas.Plugin.Settings.Memory,
  Atlas.IDE.Welcome.Foundation.Ids,
  Atlas.IDE.Welcome.Shell.OwnTileSettings,
  Atlas.IDE.Welcome.Shell.PageAccess,
  Atlas.IDE.Welcome.Shell.Settings,
  Atlas.IDE.Welcome.Foundation.Settings;

{ TAtlasWelcomeCatalogItem }

class function TAtlasWelcomeCatalogItem.Create(const AId, ASetting: string): TAtlasWelcomeCatalogItem;
begin
  Result.Id := AId;
  Result.Setting := ASetting;
end;

{ TAtlasWelcomeCustomizing }

class function TAtlasWelcomeCustomizing.Catalog: TArray<TAtlasWelcomeCatalogItem>;
begin
  Result := [
    TAtlasWelcomeCatalogItem.Create(TAtlasWelcomeIds.cContinue, 'WelcomePageContinue'),
    TAtlasWelcomeCatalogItem.Create(TAtlasWelcomeIds.cProjects, 'WelcomePageProjectStatus'),
    TAtlasWelcomeCatalogItem.Create(TAtlasWelcomeIds.cHistory, 'WelcomePageTrends'),
    TAtlasWelcomeCatalogItem.Create(TAtlasWelcomeIds.cTests, 'WelcomePageTests'),
    TAtlasWelcomeCatalogItem.Create(TAtlasWelcomeIds.cState, 'WelcomePageStatusTile'),
    TAtlasWelcomeCatalogItem.Create(TAtlasWelcomeIds.cUnsaved, 'WelcomePageUnsaved'),
    TAtlasWelcomeCatalogItem.Create(TAtlasWelcomeIds.cNews, 'WelcomePageWhatsNew'),
    TAtlasWelcomeCatalogItem.Create(TAtlasWelcomeIds.cDiscover, 'WelcomePageDiscover'),
    TAtlasWelcomeCatalogItem.Create(TAtlasWelcomeIds.cSetup, 'WelcomePageProjectSetup'),
    TAtlasWelcomeCatalogItem.Create(TAtlasWelcomeIds.cIssues, 'WelcomePageIssues'),
    TAtlasWelcomeCatalogItem.Create(TAtlasWelcomeIds.cSprint, 'WelcomePageSprint'),
    TAtlasWelcomeCatalogItem.Create(TAtlasWelcomeIds.cVersions, 'WelcomePageVersions'),
    TAtlasWelcomeCatalogItem.Create(TAtlasWelcomeIds.cHelp, 'WelcomePageHelp')];
end;

class function TAtlasWelcomeCustomizing.SettingOf(const AId: string): string;
var
  mItem: TAtlasWelcomeCatalogItem;
begin
  for mItem in Catalog do
  begin
    if SameText(mItem.Id, AId) then
    begin
      Exit(mItem.Setting);
    end;
  end;
  Result := '';
end;

class function TAtlasWelcomeCustomizing.InCatalog(const AId: string): Boolean;
begin
  Result := SettingOf(AId) <> '';
end;

class function TAtlasWelcomeCustomizing.IsOn(const ASettings: TAtlasPluginSettings; const AId: string): Boolean;
var
  mStore: TAtlasSettingsMemory;
  mKey: string;
begin
  if TAtlasOwnTiles.IsTileId(AId) then
  begin
    Exit(TAtlasOwnTileSettings.IsOn(ASettings, AId));
  end;
  mKey := SettingOf(AId);
  if mKey = '' then
  begin
    Exit(True);
  end;
  mStore := TAtlasSettingsMemory.FromSettings(ASettings);
  try
    if mStore.HasInteger(mKey) then
    begin
      Result := mStore.ReadInteger(mKey, 0) <> 0;
    end
    else
    begin
      Result := (mStore.Text(mKey) <> '') and not SameText(mStore.Text(mKey), 'off');
    end;
  finally
    mStore.Free;
  end;
end;

class function TAtlasWelcomeCustomizing.WithSection(const ASettings: TAtlasPluginSettings; const AId: string;
  AOn: Boolean): TAtlasPluginSettings;
var
  mStore, mDefaults: TAtlasSettingsMemory;
  mKey, mValue: string;
begin
  Result := ASettings;
  if TAtlasOwnTiles.IsTileId(AId) then
  begin
    Exit(TAtlasOwnTileSettings.WithShown(ASettings, AId, AOn));
  end;
  mKey := SettingOf(AId);
  if (mKey = '') or (IsOn(ASettings, AId) = AOn) then
  begin
    Exit;
  end;
  mStore := TAtlasSettingsMemory.FromSettings(ASettings);
  try
    if mStore.HasInteger(mKey) then
    begin
      if AOn then
      begin
        mStore.WriteInteger(mKey, 1);
      end
      else
      begin
        mStore.WriteInteger(mKey, 0);
      end;
    end
    else
    begin
      mValue := 'off';
      if AOn then
      begin
        mDefaults := TAtlasSettingsMemory.FromSettings(TAtlasPluginSettings.Defaults);
        try
          mValue := mDefaults.Text(mKey);
        finally
          mDefaults.Free;
        end;
        // Ist schon die Vorgabe "off", gilt der erste Wert, der zeigt (welcomePage.whatsNew: afterUpdate).
        if SameText(mValue, 'off') or (mValue = '') then
        begin
          mValue := 'afterUpdate';
        end;
      end;
      mStore.WriteString(mKey, mValue);
    end;
    Result.LoadFrom(mStore.Io);
  finally
    mStore.Free;
  end;
end;

/// <summary>Sichtbarkeit der Katalogbereiche und eigenen Kacheln in ALayout aus den Einstellungen.</summary>
function VisibleFromSettings(const ALayout: TAtlasWelcomeLayout;
  const ASettings: TAtlasPluginSettings): TAtlasWelcomeLayout;
var
  mIndex: Integer;
  mId: string;
begin
  Result := ALayout;
  Result.Slots := Copy(ALayout.Slots);
  for mIndex := 0 to High(Result.Slots) do
  begin
    mId := Result.Slots[mIndex].Id;
    if TAtlasWelcomeCustomizing.InCatalog(mId) or TAtlasOwnTiles.IsTileId(mId) then
    begin
      Result.Slots[mIndex].Visible := TAtlasWelcomeCustomizing.IsOn(ASettings, mId);
    end;
  end;
end;

class function TAtlasWelcomeCustomizing.Load(const ASettings: TAtlasPluginSettings): TAtlasWelcomeLayouts;
var
  mWelcome: TAtlasWelcomeValues;
  mLayout: TAtlasWelcomeLayout;
begin
  mWelcome := TAtlasWelcomeSettings.From(ASettings);
  Result := TAtlasPageRules.Layouts.FromJson(mWelcome.WelcomePageLayouts, mWelcome.WelcomePageActiveLayout);
  // Spalten und Sichtbarkeit des aktiven Layouts gelten aus den Einstellungen (Optionsseite, Schnellschalter).
  mLayout := VisibleFromSettings(Result.Current, ASettings);
  if mLayout.Columns <> mWelcome.WelcomePageColumns then
  begin
    mLayout := TAtlasPageRules.Board.WithColumns(mLayout, mWelcome.WelcomePageColumns);
  end;
  Result := Result.WithCurrent(mLayout);
end;

class function TAtlasWelcomeCustomizing.Stored(const ASettings: TAtlasPluginSettings;
  const ALayouts: TAtlasWelcomeLayouts): TAtlasPluginSettings;
var
  mWelcome: TAtlasWelcomeValues;
  mLayouts: TAtlasWelcomeLayouts;
begin
  mWelcome := TAtlasWelcomeSettings.From(ASettings);
  mLayouts := ALayouts.WithCurrent(VisibleFromSettings(ALayouts.Current, ASettings));
  mWelcome.WelcomePageLayouts := TAtlasPageRules.Layouts.ToJson(mLayouts);
  mWelcome.WelcomePageActiveLayout := mLayouts.ActiveName;
  mWelcome.WelcomePageColumns := mLayouts.Current.Columns;
  Result := ASettings;
  TAtlasWelcomeSettings.StoreIn(mWelcome, Result);
  Result.Normalize;
end;

class function TAtlasWelcomeCustomizing.Applied(const ASettings: TAtlasPluginSettings;
  const ALayouts: TAtlasWelcomeLayouts): TAtlasPluginSettings;
var
  mSlot: TAtlasWelcomeSlot;
begin
  Result := ASettings;
  for mSlot in ALayouts.Current.Slots do
  begin
    Result := WithSection(Result, mSlot.Id, mSlot.Visible);
  end;
  Result := Stored(Result, ALayouts);
end;

class function TAtlasWelcomeCustomizing.Switched(const ASettings: TAtlasPluginSettings;
  const AName: string): TAtlasPluginSettings;
var
  mLayouts, mTarget: TAtlasWelcomeLayouts;
begin
  Result := ASettings;
  mLayouts := Load(ASettings);
  if not mLayouts.Activated(AName, mTarget) or (mTarget.Active = mLayouts.Active) then
  begin
    Exit;
  end;
  // Das bisherige Layout behält Sichtbarkeit und Spalten aus den Einstellungen (Load).
  Result := Applied(ASettings, mTarget);
end;

class function TAtlasWelcomeCustomizing.Reset(const ASettings: TAtlasPluginSettings): TAtlasPluginSettings;
var
  mLayouts: TAtlasWelcomeLayouts;
  mLayout: TAtlasWelcomeLayout;
begin
  mLayouts := Load(ASettings);
  mLayout := TAtlasWelcomeLayout.Atlas;
  mLayout.Name := mLayouts.ActiveName;
  Result := Stored(ASettings, mLayouts.WithCurrent(mLayout));
end;

class function TAtlasWelcomeCustomizing.Hidden(const ASettings: TAtlasPluginSettings;
  const ARegistered: TArray<string>): TArray<string>;
var
  mItem: TAtlasWelcomeCatalogItem;
  mId: string;
begin
  Result := nil;
  for mItem in Catalog do
  begin
    for mId in ARegistered do
    begin
      if SameText(mId, mItem.Id) then
      begin
        if not IsOn(ASettings, mItem.Id) then
        begin
          Result := Result + [mItem.Id];
        end;
        Break;
      end;
    end;
  end;
end;

class function TAtlasWelcomeCustomizing.Adopted(const ASettings: TAtlasPluginSettings;
  const ARegistered: TArray<string>; const AWeight: TAtlasWelcomeWeight;
  out AAdded: TArray<string>): TAtlasPluginSettings;
var
  mLayouts: TAtlasWelcomeLayouts;
  mIds: TArray<string>;
  mId: string;
begin
  Result := ASettings;
  AAdded := nil;
  // Nur, wenn schon eigene Layouts gespeichert sind; die Vorgabe kennt alle Bereiche dieser Version.
  if Trim(TAtlasWelcomeSettings.From(ASettings).WelcomePageLayouts) = '' then
  begin
    Exit;
  end;
  mLayouts := Load(ASettings);
  mIds := nil;
  for mId in ARegistered do
  begin
    if not SameText(mId, TAtlasWelcomeIds.cHeader) and not SameText(mId, TAtlasWelcomeIds.cBoard) and
      not SameText(mId, TAtlasWelcomeIds.cSearch) then
    begin
      mIds := mIds + [mId];
    end;
  end;
  mLayouts := mLayouts.WithCurrent(TAtlasPageRules.Layouts.Adopted(mLayouts.Current, mIds, AWeight, AAdded));
  if Length(AAdded) > 0 then
  begin
    Result := Stored(ASettings, mLayouts);
  end;
end;

/// <summary>Eigene Kacheln aus ARegistered in ihrer Reihenfolge.</summary>
function OwnTilesOf(const ARegistered: TArray<string>): TArray<string>;
var
  mId: string;
begin
  Result := nil;
  for mId in ARegistered do
  begin
    if TAtlasOwnTiles.IsTileId(mId) then
    begin
      Result := Result + [mId];
    end;
  end;
end;

class function TAtlasWelcomeCustomizing.EverySlotCounted(const ALayout: TAtlasWelcomeLayout): TAtlasWelcomeLayout;
var
  mIndex: Integer;
begin
  Result := ALayout;
  Result.Slots := Copy(ALayout.Slots);
  for mIndex := 0 to High(Result.Slots) do
  begin
    Result.Slots[mIndex].Visible := True;
  end;
end;

class function TAtlasWelcomeCustomizing.Placed(const ALayout: TAtlasWelcomeLayout; const ARegistered: TArray<string>;
  const AWeight: TAtlasWelcomeWeight; out APlaced, AAdded: TArray<string>): TAtlasWelcomeLayout;
var
  mCounted: TAtlasWelcomeLayout;
  mPlaced: TArray<string>;
  mId: string;
begin
  mCounted := TAtlasPageRules.Layouts.Adopted(EverySlotCounted(ALayout), OwnTilesOf(ARegistered), nil, mPlaced);
  Result := ALayout;
  Result.Slots := Copy(ALayout.Slots);
  for mId in mPlaced do
  begin
    Result.Slots := Result.Slots + [mCounted.Slots[mCounted.IndexOf(mId)]];
  end;
  Result := TAtlasPageRules.Layouts.Adopted(Result, ARegistered, AWeight, AAdded);
  APlaced := mPlaced;
end;

class function TAtlasWelcomeCustomizing.Forgotten(const ASettings: TAtlasPluginSettings;
  const AIds: TArray<string>): TAtlasPluginSettings;
var
  mWelcome: TAtlasWelcomeValues;
  mLayouts: TAtlasWelcomeLayouts;
  mLayout, mSlot: Integer;
  mFound: Boolean;
begin
  mWelcome := TAtlasWelcomeSettings.From(ASettings);
  Result := ASettings;
  mFound := False;
  mLayouts := TAtlasPageRules.Layouts.FromJson(mWelcome.WelcomePageLayouts, mWelcome.WelcomePageActiveLayout);
  for mLayout := 0 to High(mLayouts.Items) do
  begin
    for mSlot := High(mLayouts.Items[mLayout].Slots) downto 0 do
    begin
      if MatchText(mLayouts.Items[mLayout].Slots[mSlot].Id, AIds) then
      begin
        Delete(mLayouts.Items[mLayout].Slots, mSlot, 1);
        mFound := True;
      end;
    end;
  end;
  if mFound then
  begin
    mWelcome.WelcomePageLayouts := TAtlasPageRules.Layouts.ToJson(mLayouts);
    TAtlasWelcomeSettings.StoreIn(mWelcome, Result);
  end;
end;

end.
