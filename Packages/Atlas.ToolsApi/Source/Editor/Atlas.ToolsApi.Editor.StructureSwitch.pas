/// <summary>Schaltet Anzeigen der IDE ab, die Atlas selbst übernimmt, und stellt sie wieder her.</summary>
/// <remarks>
/// Vier Schalter der IDE; die ersten drei gibt Atlas zurück, wenn seine eigene
/// Anzeige aus ist:
///   - Strukturhervorhebung, solange Atlas eigene Blocklinien zeichnet (#514):
///     &lt;Basisschlüssel&gt;\Editor\Highlight\Structural Highlighting, Enabled;
///     Merker IdeStructureDisabled.
///   - Help Insight, solange der Atlas-Tooltip an ist (#442): Wert Help Insight
///     unter &lt;Basisschlüssel&gt;\Code Insight\&lt;Ort&gt;; Ort je Version und alle Orte,
///     die den Wert schon tragen (TAtlasCodeInsightKeys, #1246: Delphi 12 und
///     13 haben verschiedene Orte). Merker IdeHelpInsightDisabled je Version
///     und Ort.
///   - ToolTip Watches, solange der Atlas-Hover beim Debuggen die Werte zeigt
///     (ApplyTooltipWatches).
///   - Error Insight auf Knopfdruck aus der Einrichtung (#625), nie von selbst:
///     Wert Error Insight an denselben Orten; gelesen am Ort der Version.
///     Merker IdeErrorInsightDisabled. ErrorInsightChanged hält fest, dass die
///     IDE den neuen Wert erst nach dem nächsten Start liest.
/// Es gibt dafür keine Open Tools API: Die Schalter stehen in der Registry und
/// werden von der IDE beim Start gelesen. Die Merker unter
/// HKCU\Software\Atlas\IdePlugin halten fest, was Atlas abgeschaltet hat; nur
/// das wird zurückgedreht. Sie gelten je Version (#1246), sonst drehte eine
/// zweite installierte IDE zurück, was Atlas in der anderen abgeschaltet hat;
/// nur IdeErrorInsightDisabled hat einen Namen für alle.
/// Beim Entladen, während die IDE weiterläuft (Packages entfernt), gibt Release die ersten drei Schalter zurück
/// (#3379), Error Insight nie; beim Beenden der IDE nicht, denn die IDE liest sie beim nächsten Start, und Atlas lädt
/// dann wieder.
/// </remarks>
unit Atlas.ToolsApi.Editor.StructureSwitch;

interface

type
  TAtlasIdeStructureSwitch = class
  private
    /// <summary>Ein Schalter an einem Ort; AMarker ist der volle Name des Merkers, ALegacyMarker ein älterer, der
    /// gilt, solange der neue fehlt ('' ohne).</summary>
    class function ApplySwitch(const ASubKey, AValueName, AMarker, ALegacyMarker: string;
      AOwn: Boolean): Boolean; static;
    /// <summary>AValueName an allen Orten unter Code Insight schalten (#1246).</summary>
    class function ApplyCodeInsight(const AValueName, AMarker: string; AOwn: Boolean): Boolean; static;
  public
    /// <summary>Strukturhervorhebung angleichen; True, wenn geändert (wirkt nach dem nächsten Start der IDE).</summary>
    class function Apply(AOwnGuides: Boolean): Boolean; static;
    /// <summary>Help Insight angleichen; True, wenn geändert (wirkt nach dem nächsten Start der IDE).</summary>
    class function ApplyHelpInsight(AOwnTooltip: Boolean): Boolean; static;
    /// <summary>Wert-Tooltip der IDE beim Debuggen angleichen (aus, solange der Atlas-Hover die Werte zeigt);
    /// True, wenn geändert (wirkt nach dem nächsten Start der IDE).</summary>
    class function ApplyTooltipWatches(AOwnValues: Boolean): Boolean; static;
    /// <summary>Strukturhervorhebung, Help Insight und ToolTip Watches nach den aktuellen Einstellungen; meldet
    /// Änderungen im Meldungsfenster.</summary>
    class procedure Sync; static;
    /// <summary>Beim Entladen von Atlas (#3379): Strukturhervorhebung, Help Insight und ToolTip Watches zurückgeben,
    /// soweit Atlas sie abgeschaltet hat, aber nur wenn die IDE weiterläuft (TAtlasGuides.ReleaseOnUnload). Beim
    /// nächsten Start mit Atlas gleicht Sync wieder ab. Ohne Meldung: Das Meldungsfenster gehört dann nicht mehr
    /// Atlas.</summary>
    class procedure Release(AIdeClosing: Boolean); static;
    /// <summary>Error Insight der IDE an (#625)? Ohne Wert gilt die Vorgabe der IDE: an.</summary>
    class function ErrorInsight: Boolean; static;
    /// <summary>Error Insight schalten (#625); True, wenn geschrieben. Wirkt nach dem nächsten Start der IDE.</summary>
    class function SetErrorInsight(AEnabled: Boolean): Boolean; static;
    /// <summary>In dieser Sitzung umgeschaltet: Die IDE zeigt noch den alten Stand.</summary>
    class function ErrorInsightChanged: Boolean; static;
  end;

implementation

uses
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Guard,
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Win.Registry,
  ToolsAPI,
  Atlas.ToolsApi.Environment.Registry,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Editor.Guides,
  Atlas.Plugin.Editor.CodeInsightKeys,
  Atlas.Plugin.Localization.FoundationTexts,
  Atlas.Plugin.Settings.Access;

const
  cStructureKey = '\Editor\Highlight\Structural Highlighting';
  cStructureMarker = 'IdeStructureDisabled';
  cHelpInsightValue = 'Help Insight';
  cHelpInsightMarker = 'IdeHelpInsightDisabled';
  // Delphi: „Ausdrucksauswertung im Kurzhinweis“ – eigener Wert-Tooltip über dem Atlas-Hover.
  cTooltipWatchesValue = 'ToolTip Watches';
  cTooltipWatchesMarker = 'IdeTooltipWatchesDisabled';
  cErrorInsightValue = 'Error Insight';
  cErrorInsightMarker = 'IdeErrorInsightDisabled';

var
  // Wert von Error Insight beim ersten Lesen in dieser Sitzung; so liest ihn die IDE bis zum Neustart.
  ErrorInsightAtStart: Integer = -1;

/// <summary>Schalter der IDE unter AKey als Text, wie die IDE ihn schreibt.</summary>
function SwitchText(AEnabled: Boolean): string;
begin
  Result := 'False';
  if AEnabled then
  begin
    Result := 'True';
  end;
end;

/// <summary>AValueName unter AKey schreiben; True, wenn der Schlüssel offen war.</summary>
function WriteSwitch(ARegistry: TRegistry; const AKey, AValueName: string; AEnabled: Boolean): Boolean;
begin
  Result := ARegistry.OpenKey(AKey, True);
  if Result then
  begin
    ARegistry.WriteString(AValueName, SwitchText(AEnabled));
  end;
  ARegistry.CloseKey;
end;

/// <summary>Merker im offenen Schlüssel gesetzt: neuer Name, solange er fehlt der alte.</summary>
function MarkerSet(ARegistry: TRegistry; const AMarker, ALegacyMarker: string): Boolean;
begin
  Result := False;
  if ARegistry.ValueExists(AMarker) then
  begin
    Result := ARegistry.ReadInteger(AMarker) <> 0;
  end
  else if (ALegacyMarker <> '') and ARegistry.ValueExists(ALegacyMarker) then
  begin
    Result := ARegistry.ReadInteger(ALegacyMarker) <> 0;
  end;
end;

/// <summary>Stand des Schalters unter AKey und des Merkers (neuer Name, sonst ALegacyMarker).</summary>
function ReadSwitch(ARegistry: TRegistry; const AKey, AValueName, AMarker, ALegacyMarker: string):
  TAtlasIdeStructure;
begin
  // Ohne Wert gilt die Vorgabe der IDE: eingeschaltet.
  Result.Enabled := True;
  if ARegistry.OpenKey(AKey, True) and ARegistry.ValueExists(AValueName) then
  begin
    Result.Enabled := SameText(ARegistry.ReadString(AValueName), 'True');
  end;
  ARegistry.CloseKey;
  Result.DisabledByAtlas := ARegistry.OpenKey(cAtlasRegistryKey, True) and MarkerSet(ARegistry, AMarker, ALegacyMarker);
  ARegistry.CloseKey;
end;

/// <summary>Den Merker immer unter seinem neuen Namen festhalten; der alte entfällt dann.</summary>
procedure WriteMarker(ARegistry: TRegistry; const AMarker, ALegacyMarker: string; AChanged, ADisabled: Boolean);
begin
  if not ARegistry.OpenKey(cAtlasRegistryKey, True) then
  begin
    Exit;
  end;
  if AChanged or not ARegistry.ValueExists(AMarker) then
  begin
    ARegistry.WriteInteger(AMarker, Ord(ADisabled));
  end;
  if (ALegacyMarker <> '') and ARegistry.ValueExists(ALegacyMarker) then
  begin
    ARegistry.DeleteValue(ALegacyMarker);
  end;
  ARegistry.CloseKey;
end;

{ TAtlasIdeStructureSwitch }

class function TAtlasIdeStructureSwitch.ApplySwitch(const ASubKey, AValueName, AMarker, ALegacyMarker: string;
  AOwn: Boolean): Boolean;
var
  mServices: IOTAServices;
  mRegistry: TRegistry;
  mKey: string;
  mState, mNext: TAtlasIdeStructure;
begin
  Result := False;
  if not Supports(BorlandIDEServices, IOTAServices, mServices) then
  begin
    Exit;
  end;
  mKey := mServices.GetBaseRegistryKey + ASubKey;
  mRegistry := TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    mRegistry.RootKey := HKEY_CURRENT_USER;
    try
      mState := ReadSwitch(mRegistry, mKey, AValueName, AMarker, ALegacyMarker);
      mNext := TAtlasGuides.Switch(mState, AOwn);
      if mNext.Enabled <> mState.Enabled then
      begin
        Result := WriteSwitch(mRegistry, mKey, AValueName, mNext.Enabled);
      end;
      WriteMarker(mRegistry, AMarker, ALegacyMarker, mNext.DisabledByAtlas <> mState.DisabledByAtlas,
        mNext.DisabledByAtlas);
    except
      // Ohne Schreibrecht bleibt die IDE, wie sie ist.
      on ERegistryException do
        Result := False;
    end;
  finally
    mRegistry.Free;
  end;
end;

/// <summary>Registrierungsschlüssel der IDE; '' ohne IDE.</summary>
function BaseKey: string;
begin
  Result := TAtlasIdeRegistry.BaseKey;
end;

/// <summary>Unterschlüssel von Code Insight, die AValueName schon tragen (#1246).</summary>
function KeysWithValue(const AValueName: string): TArray<string>;
var
  mRegistry: TRegistry;
  mNames: TStringList;
  mName: string;
begin
  Result := nil;
  if BaseKey = '' then
  begin
    Exit;
  end;
  mRegistry := TRegistry.Create(KEY_READ);
  mNames := TStringList.Create;
  try
    mRegistry.RootKey := HKEY_CURRENT_USER;
    try
      if not mRegistry.OpenKeyReadOnly(BaseKey + TAtlasCodeInsightKeys.cRoot) then
      begin
        Exit;
      end;
      mRegistry.GetKeyNames(mNames);
      mRegistry.CloseKey;
      for mName in mNames do
      begin
        if mRegistry.OpenKeyReadOnly(BaseKey + TAtlasCodeInsightKeys.cRoot + '\' + mName) and
          mRegistry.ValueExists(AValueName) then
        begin
          Result := Result + [mName];
        end;
        mRegistry.CloseKey;
      end;
    except
      // Ohne Leserecht bleibt es beim Ort der Version.
      on ERegistryException do
        Result := nil;
    end;
  finally
    mNames.Free;
    mRegistry.Free;
  end;
end;

/// <summary>Merker vor #1246: ein Name für alle Versionen, nur am Ort von Delphi 13.</summary>
function LegacyMarker(const AMarker, ASubKey: string): string;
begin
  Result := '';
  if TAtlasCodeInsightKeys.UsesLegacyMarker(BaseKey, ASubKey) then
  begin
    Result := AMarker;
  end;
end;

class function TAtlasIdeStructureSwitch.ApplyCodeInsight(const AValueName, AMarker: string; AOwn: Boolean): Boolean;
var
  mSubKey: string;
begin
  Result := False;
  for mSubKey in TAtlasCodeInsightKeys.Targets(BaseKey, KeysWithValue(AValueName)) do
  begin
    if ApplySwitch(TAtlasCodeInsightKeys.cRoot + '\' + mSubKey, AValueName,
      TAtlasCodeInsightKeys.Marker(AMarker, BaseKey, mSubKey), LegacyMarker(AMarker, mSubKey), AOwn) then
    begin
      Result := True;
    end;
  end;
end;

class function TAtlasIdeStructureSwitch.Apply(AOwnGuides: Boolean): Boolean;
begin
  // Der alte Merker galt für alle Versionen; ab #1246 je Version.
  Result := ApplySwitch(cStructureKey, 'Enabled', TAtlasCodeInsightKeys.Marker(cStructureMarker, BaseKey, 'Editor'),
    cStructureMarker, AOwnGuides);
end;

class function TAtlasIdeStructureSwitch.ApplyHelpInsight(AOwnTooltip: Boolean): Boolean;
begin
  Result := ApplyCodeInsight(cHelpInsightValue, cHelpInsightMarker, AOwnTooltip);
end;

class function TAtlasIdeStructureSwitch.ApplyTooltipWatches(AOwnValues: Boolean): Boolean;
begin
  Result := ApplyCodeInsight(cTooltipWatchesValue, cTooltipWatchesMarker, AOwnValues);
end;

function ReadErrorInsight: Boolean;
var
  mRegistry: TRegistry;
begin
  // Ohne Wert gilt die Vorgabe der IDE: eingeschaltet.
  Result := True;
  if BaseKey = '' then
  begin
    Exit;
  end;
  mRegistry := TRegistry.Create(KEY_READ);
  try
    mRegistry.RootKey := HKEY_CURRENT_USER;
    // Die IDE liest nur den Ort ihrer Version (#1246); bei unbekannter Version der erste bekannte.
    if mRegistry.OpenKeyReadOnly(BaseKey + TAtlasCodeInsightKeys.cRoot + '\' +
      TAtlasCodeInsightKeys.Targets(BaseKey, nil)[0]) and mRegistry.ValueExists(cErrorInsightValue) then
    begin
      Result := not SameText(mRegistry.ReadString(cErrorInsightValue), 'False');
    end;
  finally
    mRegistry.Free;
  end;
end;

class function TAtlasIdeStructureSwitch.ErrorInsight: Boolean;
begin
  Result := ReadErrorInsight;
  if ErrorInsightAtStart < 0 then
  begin
    ErrorInsightAtStart := Ord(Result);
  end;
end;

class function TAtlasIdeStructureSwitch.SetErrorInsight(AEnabled: Boolean): Boolean;
var
  mRegistry: TRegistry;
  mSubKey: string;
begin
  Result := False;
  if BaseKey = '' then
  begin
    Exit;
  end;
  // Stand vor der Änderung merken, falls noch nicht gelesen.
  ErrorInsight;
  mRegistry := TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    mRegistry.RootKey := HKEY_CURRENT_USER;
    try
      // An allen Orten wie Help Insight (#1246): dem der Version und jedem, der den Wert schon trägt.
      for mSubKey in TAtlasCodeInsightKeys.Targets(BaseKey, KeysWithValue(cErrorInsightValue)) do
      begin
        if WriteSwitch(mRegistry, BaseKey + TAtlasCodeInsightKeys.cRoot + '\' + mSubKey, cErrorInsightValue,
          AEnabled) then
        begin
          Result := True;
        end;
      end;
      if Result and mRegistry.OpenKey(cAtlasRegistryKey, True) then
      begin
        mRegistry.WriteInteger(cErrorInsightMarker, Ord(not AEnabled));
      end;
      mRegistry.CloseKey;
    except
      // Ohne Schreibrecht bleibt die IDE, wie sie ist.
      on ERegistryException do
        Result := False;
    end;
  finally
    mRegistry.Free;
  end;
end;

class function TAtlasIdeStructureSwitch.ErrorInsightChanged: Boolean;
begin
  Result := (ErrorInsightAtStart >= 0) and (Ord(ReadErrorInsight) <> ErrorInsightAtStart);
end;

/// <summary>Meldung zu einem geänderten Schalter: AOffId, wenn Atlas übernimmt, sonst AOnId.</summary>
procedure AddSwitchText(var ATexts: TArray<string>; AChanged, AOwn: Boolean; AOffId, AOnId: TAtlasFoundationTextId);
begin
  if not AChanged then
  begin
    Exit;
  end;
  if AOwn then
  begin
    ATexts := ATexts + [TAtlasFoundationStrings.Text(AOffId)];
  end
  else
  begin
    ATexts := ATexts + [TAtlasFoundationStrings.Text(AOnId)];
  end;
end;

/// <summary>Meldungen ins Meldungsfenster; beim Laden des Plugins ist es noch nicht bereit.</summary>
procedure ShowSwitchTexts(const ATexts: TArray<string>);
begin
  TAtlasMainThread.ForceQueue(TAtlasFeature.EditorCommands,
    procedure
    var
      mMessages: IOTAMessageServices;
      mText: string;
    begin
      if Supports(BorlandIDEServices, IOTAMessageServices, mMessages) then
      begin
        for mText in ATexts do
        begin
          mMessages.AddTitleMessage(mText);
        end;
      end;
    end);
end;

class procedure TAtlasIdeStructureSwitch.Sync;
var
  mSettings: TAtlasPluginSettings;
  mOwn, mOwnTooltip, mOwnValues: Boolean;
  mTexts: TArray<string>;
begin
  mSettings := TAtlasSettings.Current;
  mOwn := mSettings.PairColors and mSettings.PairGuides;
  mOwnTooltip := mSettings.Enabled and mSettings.HoverTooltip;
  mOwnValues := mOwnTooltip and mSettings.DebugHoverValues;
  mTexts := nil;
  AddSwitchText(mTexts, Apply(mOwn), mOwn, TAtlasFoundationTextId.PairGuidesIdeOff,
    TAtlasFoundationTextId.PairGuidesIdeOn);
  AddSwitchText(mTexts, ApplyHelpInsight(mOwnTooltip), mOwnTooltip, TAtlasFoundationTextId.HelpInsightIdeOff,
    TAtlasFoundationTextId.HelpInsightIdeOn);
  AddSwitchText(mTexts, ApplyTooltipWatches(mOwnValues), mOwnValues, TAtlasFoundationTextId.TooltipWatchesIdeOff,
    TAtlasFoundationTextId.TooltipWatchesIdeOn);
  if Length(mTexts) > 0 then
  begin
    ShowSwitchTexts(mTexts);
  end;
end;

class procedure TAtlasIdeStructureSwitch.Release(AIdeClosing: Boolean);
begin
  if not TAtlasGuides.ReleaseOnUnload(AIdeClosing) then
  begin
    Exit;
  end;
  Apply(False);
  ApplyHelpInsight(False);
  ApplyTooltipWatches(False);
end;

end.
