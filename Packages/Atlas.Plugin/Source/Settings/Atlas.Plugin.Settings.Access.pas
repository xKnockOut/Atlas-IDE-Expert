/// <summary>Zugang zu den Einstellungen des Plugins für Base und alle Module, ohne IDE-Teil von Base.</summary>
/// <remarks>
/// Zugang zu den Einstellungen des Plugins für jede Funktion (#3093): Base setzt die Quelle (TAtlasSettingsSource)
/// ab der Unit-Initialisierung über TAtlasSettings.Use (Atlas.IDE.Base.Shell.Composition.BaseContracts) und nimmt
/// sie beim Abbau zurück. Module lesen hier statt über TAtlasIdeSettings, das im IDE-Teil von Base liegt und für
/// Features eines Moduls nicht sichtbar ist. Ohne Quelle gelten die Vorgaben, Schreiben tut dann nichts.
/// CurrentRef behält eine Kopie der wirksamen Werte, bis die Revision der Quelle wächst; nur im Hauptthread.
/// </remarks>
unit Atlas.Plugin.Settings.Access;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Values;

type
  /// <summary>Sitzungswert eines Schnellschalters lesen: False, wenn die Sitzung keinen setzt.</summary>
  TAtlasSessionValueFunc = reference to function(const AKey: string; out AValue: Boolean): Boolean;

  /// <summary>Quelle der Einstellungen; setzt Base. Ein leerer Eintrag (nil) zählt wie keine Quelle.</summary>
  TAtlasSettingsSource = record
    /// <summary>Wirksame Werte: gespeichert, darüber die Sitzungswerte der Schnellschalter (#604).</summary>
    Current: TFunc<TAtlasPluginSettings>;
    /// <summary>Gespeicherte Werte ohne Sitzungswerte; Grundlage für Update.</summary>
    Stored: TFunc<TAtlasPluginSettings>;
    /// <summary>Übernimmt und speichert die gespeicherten Werte (ohne Sitzungswerte).</summary>
    Update: TProc<TAtlasPluginSettings>;
    /// <summary>Wächst mit jeder Änderung der wirksamen Werte; gleiche Revision heißt gleiches Current.</summary>
    Revision: TFunc<Cardinal>;
    /// <summary>Sitzungswert des Schnellschalters (#604).</summary>
    SessionValue: TAtlasSessionValueFunc;
    /// <summary>Setzt den Sitzungswert eines Schnellschalters.</summary>
    PutSessionValue: TProc<string, Boolean>;
    /// <summary>Nimmt den Sitzungswert eines Schnellschalters zurück.</summary>
    DropSessionValue: TProc<string>;
    /// <summary>Beschriftung eines Schnellschalters; '' ohne Schalter oder Beschriftung.</summary>
    ToggleCaption: TFunc<string, string>;
    /// <summary>Nach geänderten Schaltern: Strukturhervorhebung der IDE abgleichen.</summary>
    SyncIde: TProc;
  end;

  /// <summary>Einstellungen des Plugins über die Quelle, die Base setzt.</summary>
  TAtlasSettings = class
  private class var
    FSource: TAtlasSettingsSource;
    FCopy: TAtlasPluginSettings;
    FRevision: Cardinal;
    FCopied: Boolean;
    FGeneration: Cardinal;
  public
    /// <summary>Quelle der Einstellungen setzen; Default(TAtlasSettingsSource) nimmt sie zurück.</summary>
    class procedure Use(const ASource: TAtlasSettingsSource); static;
    /// <summary>Die gesetzte Quelle (Tests merken sie sich damit).</summary>
    class function Source: TAtlasSettingsSource; static;
    /// <summary>Wirksame Werte: gespeichert, darüber die Sitzungswerte der Schnellschalter (#604).</summary>
    class function Current: TAtlasPluginSettings; static;
    /// <summary>Gespeicherte Werte ohne Sitzungswerte; Grundlage für Update.</summary>
    class function Stored: TAtlasPluginSettings; static;
    /// <summary>Übernimmt und speichert ASettings (gespeicherte Werte, ohne Sitzungswerte); ohne Quelle nichts.
    /// </summary>
    class procedure Update(const ASettings: TAtlasPluginSettings); static;
    /// <summary>Revision der Quelle; 0 ohne Quelle.</summary>
    class function Revision: Cardinal; static;
    /// <summary>Wächst mit jedem Use: Wer Werte zu einer Revision behält, erkennt daran eine neue Quelle.</summary>
    class property Generation: Cardinal read FGeneration;
    /// <summary>Sitzungswert des Schnellschalters AKey (#604); ohne Quelle oder Sitzungswert False.</summary>
    class function SessionValue(const AKey: string; out AValue: Boolean): Boolean; static;
    /// <summary>Setzt den Sitzungswert des Schnellschalters AKey; ohne Quelle nichts.</summary>
    class procedure PutSessionValue(const AKey: string; AValue: Boolean); static;
    /// <summary>Nimmt den Sitzungswert des Schnellschalters AKey zurück; ohne Quelle nichts.</summary>
    class procedure DropSessionValue(const AKey: string); static;
    /// <summary>Beschriftung des Schnellschalters AKey; '' ohne Quelle, Schalter oder Beschriftung.</summary>
    class function ToggleCaption(const AKey: string): string; static;
    /// <summary>Nach geänderten Schaltern die Strukturhervorhebung der IDE abgleichen; ohne Quelle nichts.</summary>
    class procedure SyncIde; static;
    /// <summary>Wirksame Werte ohne erneute Kopie, solange sich die Revision der Quelle nicht ändert; nur lesen,
    /// nur im Hauptthread.</summary>
    class function CurrentRef: PAtlasPluginSettings; static;
  end;

implementation

{ TAtlasSettings }

class procedure TAtlasSettings.Use(const ASource: TAtlasSettingsSource);
begin
  FSource := ASource;
  FRevision := 0;
  Inc(FGeneration);
  // Ohne Quelle gelten die Vorgaben: gleich wieder anlegen statt beim nächsten CurrentRef. Wer die Quelle
  // vorübergehend tauscht und zurücksetzt (Tests), hinterlässt die Kopie so in derselben Größe wie vorher (#3878).
  if Assigned(ASource.Current) then
  begin
    FCopy := Default(TAtlasPluginSettings);
    FCopied := False;
  end
  else
  begin
    FCopy := TAtlasPluginSettings.Defaults;
    FCopied := True;
  end;
end;

class function TAtlasSettings.Source: TAtlasSettingsSource;
begin
  Result := FSource;
end;

class function TAtlasSettings.Current: TAtlasPluginSettings;
var
  mCurrent: TFunc<TAtlasPluginSettings>;
begin
  mCurrent := FSource.Current;
  if not Assigned(mCurrent) then
  begin
    Result := TAtlasPluginSettings.Defaults;
    Exit;
  end;
  Result := mCurrent();
end;

class function TAtlasSettings.Stored: TAtlasPluginSettings;
var
  mStored: TFunc<TAtlasPluginSettings>;
begin
  mStored := FSource.Stored;
  if not Assigned(mStored) then
  begin
    Result := TAtlasPluginSettings.Defaults;
    Exit;
  end;
  Result := mStored();
end;

class procedure TAtlasSettings.Update(const ASettings: TAtlasPluginSettings);
begin
  if Assigned(FSource.Update) then
  begin
    FSource.Update(ASettings);
  end;
end;

class function TAtlasSettings.Revision: Cardinal;
begin
  Result := 0;
  if Assigned(FSource.Revision) then
  begin
    Result := FSource.Revision();
  end;
end;

class function TAtlasSettings.SessionValue(const AKey: string; out AValue: Boolean): Boolean;
begin
  AValue := False;
  Result := Assigned(FSource.SessionValue) and FSource.SessionValue(AKey, AValue);
end;

class procedure TAtlasSettings.PutSessionValue(const AKey: string; AValue: Boolean);
begin
  if Assigned(FSource.PutSessionValue) then
  begin
    FSource.PutSessionValue(AKey, AValue);
  end;
end;

class procedure TAtlasSettings.DropSessionValue(const AKey: string);
begin
  if Assigned(FSource.DropSessionValue) then
  begin
    FSource.DropSessionValue(AKey);
  end;
end;

class function TAtlasSettings.ToggleCaption(const AKey: string): string;
begin
  Result := '';
  if Assigned(FSource.ToggleCaption) then
  begin
    Result := FSource.ToggleCaption(AKey);
  end;
end;

class procedure TAtlasSettings.SyncIde;
begin
  if Assigned(FSource.SyncIde) then
  begin
    FSource.SyncIde();
  end;
end;

class function TAtlasSettings.CurrentRef: PAtlasPluginSettings;
var
  mRevision: Cardinal;
begin
  if not Assigned(FSource.Current) then
  begin
    if not FCopied then
    begin
      FCopy := TAtlasPluginSettings.Defaults;
      FCopied := True;
    end;
    Result := @FCopy;
    Exit;
  end;
  mRevision := Revision;
  if not FCopied or (mRevision <> FRevision) then
  begin
    FCopy := FSource.Current();
    FRevision := mRevision;
    FCopied := True;
  end;
  Result := @FCopy;
end;

end.
