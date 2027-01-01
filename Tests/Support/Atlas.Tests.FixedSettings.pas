unit Atlas.Tests.FixedSettings;

// Testhilfe: Quelle der Einstellungen mit festen Werten (TAtlasSettings.Use), damit ein Test Schalter setzt, ohne die
// Einstellungen des Benutzers zu lesen oder zu schreiben. Der Test merkt sich vorher TAtlasSettings.Source und setzt
// sie im TearDown zurück.

interface

uses
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Values;

type
  TTestSettings = record
  public
    /// <summary>Quelle, die ASettings als wirksame und gespeicherte Werte liefert; Update merkt sich den neuen
    /// Stand (nur für die Dauer der Quelle).</summary>
    class function Fixed(const ASettings: TAtlasPluginSettings): TAtlasSettingsSource; static;
    /// <summary>Setzt die Vorgaben als Quelle und liefert die bisherige für das TearDown.</summary>
    class function UseDefaults: TAtlasSettingsSource; static;
  end;

implementation

uses
  System.SysUtils;

{ TTestSettings }

class function TTestSettings.Fixed(const ASettings: TAtlasPluginSettings): TAtlasSettingsSource;
var
  mValues: TAtlasPluginSettings;
  mRevision: Cardinal;
  mSource: TAtlasSettingsSource;
begin
  // Eigene Routine: Eingefangen werden nur die Werte, nicht die Quelle (ein Rahmen, der sich selbst festhält).
  mValues := ASettings;
  mRevision := 1;
  mSource := Default(TAtlasSettingsSource);
  mSource.Current :=
    function: TAtlasPluginSettings
    begin
      Result := mValues;
    end;
  mSource.Stored := mSource.Current;
  mSource.Update :=
    procedure(ANext: TAtlasPluginSettings)
    begin
      mValues := ANext;
      Inc(mRevision);
    end;
  mSource.Revision :=
    function: Cardinal
    begin
      Result := mRevision;
    end;
  Result := mSource;
end;

class function TTestSettings.UseDefaults: TAtlasSettingsSource;
begin
  Result := TAtlasSettings.Source;
  TAtlasSettings.Use(Fixed(TAtlasPluginSettings.Defaults));
end;

end.
