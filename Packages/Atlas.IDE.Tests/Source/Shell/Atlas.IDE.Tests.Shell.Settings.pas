/// <summary>Einstellungen der Tests, gelesen in der Shell, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Tests.Shell.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Tests, gelesen in der Shell.</summary>
  TAtlasTestsShellValues = record
    /// <summary>Befehl „Leckprüfung einrichten …“ (#1880, tests.leakSetup).</summary>
    TestsLeakSetup: Boolean;
  end;

  /// <summary>Zugang zu TAtlasTestsShellValues.</summary>
  TAtlasTestsShellSettings = class(TAtlasModuleSettings<TAtlasTestsShellValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasTestsShellValues; const AIo: TAtlasSettingsExchange); override;
  end;

implementation

{ TAtlasTestsShellSettings }

class procedure TAtlasTestsShellSettings.Exchange(
  var AValues: TAtlasTestsShellValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('TestsLeakSetup', AValues.TestsLeakSetup);
end;

end.
