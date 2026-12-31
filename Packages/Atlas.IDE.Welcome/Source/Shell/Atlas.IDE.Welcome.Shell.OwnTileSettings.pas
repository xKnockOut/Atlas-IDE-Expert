/// <summary>Eigene Kacheln der Willkommensseite in den Einstellungen: Auswahl, Ein- und Ausblenden, Ersetzen.</summary>
/// <remarks>
/// Eigene Kacheln der Willkommensseite (#3807) in den Einstellungen des Plugins, ohne VCL und Open Tools API.
/// Welche Kacheln es gibt, sagt Entries: persönliche und die der .atlas, auch ausgeblendete, damit „Bereich
/// hinzufügen“ und die Leiste „Ausgeblendet“ sie anbieten. Eine Kachel der .atlas, die auch eingeblendet nicht
/// erschiene (dort ausgeschaltet oder Höchstzahl erreicht), fehlt: Der Benutzer könnte sie nicht einschalten.
/// Persönliche bleiben auch jenseits der Höchstzahl. Ausblenden heißt bei einer persönlichen Kachel "enabled"
/// aus, bei einer aus der .atlas ein Eintrag in welcomePage.widgets.hidden: Die .atlas gehört dem Team und wird hier
/// nie geschrieben. Jede Änderung geht über TAtlasOwnTiles.Rewrite: Was diese Version an den gespeicherten Kacheln
/// nicht versteht, bleibt stehen.</remarks>
unit Atlas.IDE.Welcome.Shell.OwnTileSettings;

interface

uses
  Atlas.Plugin.OwnTiles.Contract,
  Atlas.Plugin.Settings.Values;

type
  /// <summary>Eine eigene Kachel und ob die Seite sie zeigt.</summary>
  TAtlasOwnTileEntry = record
    /// <summary>Die Kachel.</summary>
    Tile: TAtlasOwnTile;
    /// <summary>Zeigt die Seite sie (angeschaltet, nicht ausgeblendet, innerhalb der Höchstzahl)?</summary>
    Shown: Boolean;
  end;

  /// <summary>Eigene Kacheln in den Einstellungen nachschlagen und ändern.</summary>
  TAtlasOwnTileSettings = class
  public
    /// <summary>Alle eigenen Kacheln aus ASettings und dem Text ATeam der .atlas, die der Benutzer einblenden kann;
    /// leer, wenn eigene Kacheln ausgeschaltet sind.</summary>
    class function Entries(const ASettings: TAtlasPluginSettings; const ATeam: string): TArray<TAtlasOwnTileEntry>;
      static;
    /// <summary>Ist die Kachel AId (Kennung auf der Seite) eingeblendet? True auch für unbekannte.</summary>
    class function IsOn(const ASettings: TAtlasPluginSettings; const AId: string): Boolean; static;
    /// <summary>ASettings mit ein- (AShown) bzw. ausgeblendeter Kachel AId; unverändert für unbekannte.</summary>
    class function WithShown(const ASettings: TAtlasPluginSettings; const AId: string;
      AShown: Boolean): TAtlasPluginSettings; static;
    /// <summary>ASettings mit ATile anstelle der persönlichen Kachel gleicher Kennung. Unverändert, wenn es sie nicht
    /// mehr gibt oder ATile aus der .atlas stammt.</summary>
    class function WithTile(const ASettings: TAtlasPluginSettings; const ATile: TAtlasOwnTile): TAtlasPluginSettings;
      static;
    /// <summary>ASettings mit umgeschaltetem Kästchen ATask (ab 0) der persönlichen Notiz AId. Unverändert, wenn ihr
    /// Text nicht mehr AText ist (inzwischen geändert) oder es das Kästchen nicht gibt.</summary>
    class function WithTask(const ASettings: TAtlasPluginSettings; const AId: string; ATask: Integer;
      const AText: string): TAtlasPluginSettings; static;
  end;

implementation

uses
  System.StrUtils,
  System.SysUtils,
  Atlas.Plugin.Markdown.Checklist,
  Atlas.Plugin.Markdown.Contract,
  Atlas.Plugin.OwnTiles.Store,
  Atlas.IDE.Welcome.Shell.Settings,
  Atlas.IDE.Welcome.Foundation.Settings;

/// <summary>Persönliche Kacheln aus ASettings.</summary>
function PersonalOf(const ASettings: TAtlasPluginSettings): TArray<TAtlasOwnTile>;
begin
  Result := TAtlasOwnTiles.Read(TAtlasWelcomeSettings.From(ASettings).WelcomePageWidgetsItems,
    TAtlasOwnTileSource.Personal);
end;

/// <summary>Stelle der Kachel mit der Kennung AId auf der Seite in ATiles; -1 ohne.</summary>
function IndexOfTile(const ATiles: TArray<TAtlasOwnTile>; const AId: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(ATiles) do
  begin
    if SameText(TAtlasOwnTiles.TileId(ATiles[mIndex]), AId) then
    begin
      Result := mIndex;
    end;
  end;
end;

/// <summary>Gehört die Kennung AId zu einer Kachel der .atlas?</summary>
function IsTeamId(const AId: string): Boolean;
begin
  Result := StartsText(TAtlasOwnTiles.cTeamPrefix, AId);
end;

/// <summary>Zeigte die Seite die Kachel AId aus ATiles, wenn sie nicht in AHidden stünde?</summary>
function CouldShow(const ATiles: TArray<TAtlasOwnTile>; const AHidden, AId: string): Boolean;
begin
  Result := IndexOfTile(TAtlasOwnTiles.Shown(ATiles, TAtlasOwnTiles.WithHidden(AHidden, AId, False)), AId) >= 0;
end;

{ TAtlasOwnTileSettings }

class function TAtlasOwnTileSettings.Entries(const ASettings: TAtlasPluginSettings;
  const ATeam: string): TArray<TAtlasOwnTileEntry>;
var
  mWelcome: TAtlasWelcomeValues;
  mTiles, mShown: TArray<TAtlasOwnTile>;
  mTile: TAtlasOwnTile;
  mEntry: TAtlasOwnTileEntry;
  mId: string;
begin
  mWelcome := TAtlasWelcomeSettings.From(ASettings);
  Result := nil;
  if not mWelcome.WelcomePageWidgets then
  begin
    Exit;
  end;
  mTiles := TAtlasOwnTiles.Merge(mWelcome.WelcomePageWidgetsItems, ATeam);
  mShown := TAtlasOwnTiles.Shown(mTiles, mWelcome.WelcomePageWidgetsHidden);
  for mTile in mTiles do
  begin
    mId := TAtlasOwnTiles.TileId(mTile);
    mEntry.Tile := mTile;
    mEntry.Shown := IndexOfTile(mShown, mId) >= 0;
    if mEntry.Shown or (not IsTeamId(mId)) or CouldShow(mTiles, mWelcome.WelcomePageWidgetsHidden, mId) then
    begin
      Result := Result + [mEntry];
    end;
  end;
end;

class function TAtlasOwnTileSettings.IsOn(const ASettings: TAtlasPluginSettings; const AId: string): Boolean;
var
  mTiles: TArray<TAtlasOwnTile>;
  mIndex: Integer;
begin
  if IsTeamId(AId) then
  begin
    Exit(not TAtlasOwnTiles.IsHidden(TAtlasWelcomeSettings.From(ASettings).WelcomePageWidgetsHidden, AId));
  end;
  mTiles := PersonalOf(ASettings);
  mIndex := IndexOfTile(mTiles, AId);
  Result := (mIndex < 0) or mTiles[mIndex].Enabled;
end;

class function TAtlasOwnTileSettings.WithShown(const ASettings: TAtlasPluginSettings; const AId: string;
  AShown: Boolean): TAtlasPluginSettings;
var
  mWelcome: TAtlasWelcomeValues;
  mTiles: TArray<TAtlasOwnTile>;
  mIndex: Integer;
begin
  mWelcome := TAtlasWelcomeSettings.From(ASettings);
  Result := ASettings;
  if IsTeamId(AId) then
  begin
    mWelcome.WelcomePageWidgetsHidden := TAtlasOwnTiles.WithHidden(mWelcome.WelcomePageWidgetsHidden, AId, not AShown);
    TAtlasWelcomeSettings.StoreIn(mWelcome, Result);
    Exit;
  end;
  mTiles := PersonalOf(ASettings);
  mIndex := IndexOfTile(mTiles, AId);
  if (mIndex >= 0) and (mTiles[mIndex].Enabled <> AShown) then
  begin
    mTiles[mIndex].Enabled := AShown;
    mWelcome.WelcomePageWidgetsItems := TAtlasOwnTiles.Rewrite(mWelcome.WelcomePageWidgetsItems, mTiles);
    TAtlasWelcomeSettings.StoreIn(mWelcome, Result);
  end;
end;

class function TAtlasOwnTileSettings.WithTile(const ASettings: TAtlasPluginSettings;
  const ATile: TAtlasOwnTile): TAtlasPluginSettings;
var
  mWelcome: TAtlasWelcomeValues;
  mTiles: TArray<TAtlasOwnTile>;
  mIndex: Integer;
begin
  mWelcome := TAtlasWelcomeSettings.From(ASettings);
  Result := ASettings;
  if ATile.Source = TAtlasOwnTileSource.Team then
  begin
    Exit;
  end;
  mTiles := PersonalOf(ASettings);
  mIndex := IndexOfTile(mTiles, TAtlasOwnTiles.TileId(ATile));
  if (mIndex >= 0) and (not mTiles[mIndex].SameAs(ATile)) then
  begin
    mTiles[mIndex] := ATile;
    mWelcome.WelcomePageWidgetsItems := TAtlasOwnTiles.Rewrite(mWelcome.WelcomePageWidgetsItems, mTiles);
    TAtlasWelcomeSettings.StoreIn(mWelcome, Result);
  end;
end;

class function TAtlasOwnTileSettings.WithTask(const ASettings: TAtlasPluginSettings; const AId: string;
  ATask: Integer; const AText: string): TAtlasPluginSettings;
var
  mWelcome: TAtlasWelcomeValues;
  mTiles: TArray<TAtlasOwnTile>;
  mIndex: Integer;
  mItem: TAtlasChecklistItem;
  mText: string;
begin
  mWelcome := TAtlasWelcomeSettings.From(ASettings);
  Result := ASettings;
  mTiles := PersonalOf(ASettings);
  mIndex := IndexOfTile(mTiles, AId);
  // AText ist der gezeigte Text: Nach einer Änderung in den Einstellungen meint die Nummer ein anderes Kästchen.
  if (mIndex >= 0) and (mTiles[mIndex].Text = AText) and TAtlasChecklist.Find(AText, ATask, mItem) and
    TAtlasChecklist.Toggle(AText, mItem, mText) then
  begin
    mTiles[mIndex].Text := mText;
    mWelcome.WelcomePageWidgetsItems := TAtlasOwnTiles.Rewrite(mWelcome.WelcomePageWidgetsItems, mTiles);
    TAtlasWelcomeSettings.StoreIn(mWelcome, Result);
  end;
end;

end.
