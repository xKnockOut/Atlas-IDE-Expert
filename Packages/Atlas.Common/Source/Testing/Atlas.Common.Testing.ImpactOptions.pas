/// <summary>Optionen der Auswirkungsanalyse (#1120) aus den Einstellungen eines Projekts, für Läufe ohne
/// Sprachserver.</summary>
/// <remarks>Gemeinsame Grundlage der MCP-Werkzeuge und der Host-Adapter daneben (get_affected_tests,
/// find_breaking_commit). Die Einstellungen gelten beim Aufruf.</remarks>
unit Atlas.Common.Testing.ImpactOptions;

interface

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Semantics.Impact;

type
  /// <summary>Optionen der Auswirkungsanalyse aus Einstellungen.</summary>
  TTestImpactOptions = record
  public const
    /// <summary>Zeitlimit in ms. Kein Watchdog wie im Sprachserver, deshalb großzügig; die Antwort meldet das erreichte
    /// Limit.</summary>
    cTimeoutMs = 60000;
  public
    /// <summary>Tiefe aus navigation, Treffersicherheit aus references, Testunits aus testUnits und dem Testprogramm
    /// unter ARoot; je Datei mit den Einstellungen, die ASettings beim Aufruf liefert.</summary>
    class function Provider(const ASettings: TFunc<TServerSettings>; const ARoot: string): TImpactOptionsProvider;
      static;
  end;

implementation

uses
  Atlas.Common.Semantics.Navigation.Settings,
  Atlas.Common.Semantics.References.Settings,
  Atlas.Common.Testing.TestProjects,
  Atlas.Common.Testing.TestUnits.Settings;

{ TTestImpactOptions }

class function TTestImpactOptions.Provider(const ASettings: TFunc<TServerSettings>; const ARoot: string):
  TImpactOptionsProvider;
var
  mSettingsOf: TFunc<TServerSettings>;
  mRoot: string;
begin
  mSettingsOf := ASettings;
  mRoot := ARoot;
  Result :=
    function(const AUri: string): TImpactOptions
    var
      mSettings: TServerSettings;
      mTestUnits: TTestUnitSettings;
    begin
      mSettings := mSettingsOf();
      mTestUnits := TTestUnitSettings.From(mSettings);
      Result := TImpactOptions.Default;
      Result.Depth := TNavigationSettings.From(mSettings).ImpactDepth;
      Result.References := TReferenceSettings.From(mSettings);
      Result.TimeoutMs := cTimeoutMs;
      Result.Tests := TImpactTestScope.FromProgram(mTestUnits.Pattern,
        TTestProjects.ProgramText(mTestUnits.Project, mRoot));
    end;
end;

end.
