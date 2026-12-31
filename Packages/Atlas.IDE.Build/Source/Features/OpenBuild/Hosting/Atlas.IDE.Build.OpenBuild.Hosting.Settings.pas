/// <summary>Einstellungen für den Bau beim Öffnen (build.onOpen.*), die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Build.OpenBuild.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Bau beim Öffnen.</summary>
  TAtlasBuildOnOpenValues = record
    /// <summary>Beim Öffnen eines Projekts oder einer Projektgruppe einmal bauen (build.onOpen): sobald die IDE
    /// ruhig ist, über den Compiler der IDE (mit eingeschalteter Hintergrundcompilierung der IDE ohne zu
    /// blockieren). Aus = kein Bau beim Öffnen.</summary>
    BuildOnOpen: Boolean;
    /// <summary>Art des Baus beim Öffnen (build.onOpenKind): check (Syntaxprüfung), make (Compilieren) oder build
    /// (Erzeugen).</summary>
    BuildOnOpenKind: string;
    /// <summary>Bei einer Projektgruppe alle Projekte (all) oder nur das aktive (active) (build.onOpenScope).
    /// </summary>
    BuildOnOpenScope: string;
    /// <summary>Wartezeit nach dem Öffnen und nach der letzten Eingabe (build.onOpenDelayMs).</summary>
    BuildOnOpenDelayMs: Integer;
    /// <summary>Projekte, die beim Öffnen nicht gebaut werden (build.onOpenExclude), Namen ohne Endung, durch
    /// Komma getrennt, z. B. ein in der IDE installiertes Package.</summary>
    BuildOnOpenExclude: string;
    /// <summary>Konfiguration für den Lauf beim Öffnen (build.onOpenConfig, #1293), z. B. Debug; '' = wie im
    /// Projekt. Kennt ein Projekt sie nicht, gilt dort die Einstellung des Projekts.</summary>
    BuildOnOpenConfig: string;
    /// <summary>Zielplattform für den Lauf beim Öffnen (build.onOpenPlatform, #1293), z. B. Win64; '' = wie im
    /// Projekt. Ist sie in einem Projekt nicht aktiviert, gilt dort die Einstellung des Projekts.</summary>
    BuildOnOpenPlatform: string;
  end;

  /// <summary>Zugang zu TAtlasBuildOnOpenValues.</summary>
  TAtlasBuildOnOpenSettings = class(TAtlasModuleSettings<TAtlasBuildOnOpenValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasBuildOnOpenValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasBuildOnOpenValues); override;
  end;

implementation

uses
  System.Math,
  System.SysUtils,
  Atlas.IDE.Build.Framework.OpenBuild.Options;

{ TAtlasBuildOnOpenSettings }

class procedure TAtlasBuildOnOpenSettings.Exchange(var AValues: TAtlasBuildOnOpenValues;
  const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('BuildOnOpen', AValues.BuildOnOpen);
  AIo.Text('BuildOnOpenKind', AValues.BuildOnOpenKind);
  AIo.Text('BuildOnOpenScope', AValues.BuildOnOpenScope);
  AIo.Number('BuildOnOpenDelayMs', AValues.BuildOnOpenDelayMs);
  AIo.Text('BuildOnOpenExclude', AValues.BuildOnOpenExclude);
  AIo.Text('BuildOnOpenConfig', AValues.BuildOnOpenConfig);
  AIo.Text('BuildOnOpenPlatform', AValues.BuildOnOpenPlatform);
end;

class procedure TAtlasBuildOnOpenSettings.Normalize(var AValues: TAtlasBuildOnOpenValues);
begin
  AValues.BuildOnOpenKind := TAtlasOpenBuildSettings.KindName(TAtlasOpenBuildSettings.KindOf(AValues.BuildOnOpenKind));
  AValues.BuildOnOpenScope := TAtlasOpenBuildSettings.cScopeNames[TAtlasOpenBuildSettings.ScopeOf(
    AValues.BuildOnOpenScope)];
  AValues.BuildOnOpenDelayMs := EnsureRange(AValues.BuildOnOpenDelayMs, TAtlasOpenBuildSettings.cMinDelayMs,
    TAtlasOpenBuildSettings.cMaxDelayMs);
  AValues.BuildOnOpenExclude := TAtlasOpenBuildSettings.NormalizedExclude(AValues.BuildOnOpenExclude);
  AValues.BuildOnOpenConfig := Trim(AValues.BuildOnOpenConfig);
  AValues.BuildOnOpenPlatform := Trim(AValues.BuildOnOpenPlatform);
end;

end.
