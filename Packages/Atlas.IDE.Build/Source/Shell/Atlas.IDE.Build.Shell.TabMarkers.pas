/// <summary>Marken an den Editor-Reitern in der IDE: setzt den Dienst aus Reitern, Zuordnung der Dateien und
/// Problemspeicher zusammen.</summary>
/// <remarks>
/// Marken an den Editor-Reitern (#563) in der IDE: setzt den Dienst (Atlas.IDE.Build.TabMarkers.Hosting.Service)
/// mit allem zusammen, was nur die IDE und Base wissen:
/// - Steuerelement der Reiter des obersten Editorfensters (Atlas.ToolsApi.Editor.Tabs).
/// - Zählung je Reiter: Die offenen Dateien ordnet TAtlasEditorTabOrder den Beschriftungen zu (gleich benannte
///   Dateien in verschiedenen Ordnern der Reihe nach); gezählt werden ihre Befunde im Problemspeicher von Base
///   (IAtlasProblemStore, gefunden über die Registry), nach build.tabMarkers
///   (Atlas.IDE.Build.TabMarkers.Hosting.Marks).
/// - Stand des Problemspeichers (wächst mit jeder Änderung) und Einstellung build.tabMarkers.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.TabMarkers;

interface

type
  TAtlasBuildShellTabMarkers = class
  public
    /// <summary>Dienste anmelden und den Dienst starten.</summary>
    class procedure Start; static;
    /// <summary>Dienst beenden (die IDE zeichnet ihre Reiter wieder wie vorher) und die Dienste zurücknehmen.</summary>
    class procedure Stop; static;
    /// <summary>Ist der Dienst gestartet?</summary>
    class function Started: Boolean; static;
    /// <summary>Soll es Marken geben (build.tabMarkers nicht „Keine“)?</summary>
    class function Wanted: Boolean; static;
    /// <summary>Einstellung build.tabMarkers geändert: sofort nachsehen.</summary>
    class procedure ApplySettings; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.IDE.Build.TabMarkers.Contract.Marks,
  Atlas.IDE.Build.TabMarkers.Hosting.Marks,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.ToolsApi.Files.DirtyExport,
  Atlas.ToolsApi.Editor.TabOrder,
  Atlas.ToolsApi.Editor.Tabs,
  Atlas.IDE.Build.Shell.Settings,
  Atlas.IDE.Build.TabMarkers.Contract,
  Atlas.IDE.Build.TabMarkers.Hosting.Service;

var
  /// <summary>Marken an den Reitern; nil, solange der Teil nicht läuft.</summary>
  GMarkers: TAtlasIdeTabMarkers;

/// <summary>Problemspeicher von Base; nil ohne (Server aus, Base ohne Controller).</summary>
function ProblemStore: IAtlasProblemStore;
var
  mStore: IAtlasProblemStore;
begin
  Result := nil;
  if TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasProblemStore, mStore) and mStore.Available then
  begin
    Result := mStore;
  end;
end;

function StoreVersion: Integer;
var
  mStore: IAtlasProblemStore;
begin
  Result := -1;
  mStore := ProblemStore;
  if mStore <> nil then
  begin
    Result := mStore.Version;
  end;
end;

function CountsFor(const ACaptions: TArray<string>; AMode: TAtlasTabMarkMode): TArray<TAtlasTabCounts>;
var
  mStore: IAtlasProblemStore;
  mFiles: TArray<string>;
  mIndex: Integer;
begin
  SetLength(Result, Length(ACaptions));
  mStore := ProblemStore;
  if mStore = nil then
  begin
    Exit;
  end;
  mFiles := TAtlasEditorTabOrder.Assign(TAtlasDirtyExport.OpenFiles, ACaptions);
  for mIndex := 0 to High(mFiles) do
  begin
    if mFiles[mIndex] <> '' then
    begin
      Result[mIndex] := TAtlasTabMarks.Count(mStore.ForFile(mFiles[mIndex]), AMode);
    end;
  end;
end;

function TabControl: TComponent;
begin
  Result := TAtlasEditorTabs.TabControl;
end;

function CurrentMode: TAtlasTabMarkMode;
begin
  Result := TAtlasTabMarks.ModeOf(TAtlasBuildShellSettings.Current.BuildTabMarkers);
end;

procedure WriteLog(AText: string);
begin
  TAtlasIdeHost.Log(AText);
end;

{ TAtlasBuildShellTabMarkers }

class procedure TAtlasBuildShellTabMarkers.Start;
var
  mServices: TAtlasTabMarkerServices;
begin
  mServices := Default(TAtlasTabMarkerServices);
  mServices.TabControl := TabControl;
  mServices.CountsFor := CountsFor;
  mServices.Version := StoreVersion;
  mServices.Mode := CurrentMode;
  mServices.Log := WriteLog;
  GMarkers := TAtlasIdeTabMarkers.Create(mServices);
end;

class procedure TAtlasBuildShellTabMarkers.Stop;
begin
  FreeAndNil(GMarkers);
end;

class function TAtlasBuildShellTabMarkers.Wanted: Boolean;
begin
  Result := TAtlasTabMarks.ModeOf(TAtlasBuildShellSettings.Current.BuildTabMarkers) <> TAtlasTabMarkMode.Off;
end;

class function TAtlasBuildShellTabMarkers.Started: Boolean;
begin
  Result := GMarkers <> nil;
end;

class procedure TAtlasBuildShellTabMarkers.ApplySettings;
begin
  if GMarkers <> nil then
  begin
    GMarkers.SettingsChanged;
  end;
end;

end.
