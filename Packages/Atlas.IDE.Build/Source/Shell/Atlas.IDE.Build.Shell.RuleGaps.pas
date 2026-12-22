/// <summary>Regellücken in der IDE: setzt den Abgleich nach einem Bau und den Dialog „Atlas-Regellücken“ aus
/// Serverbefehl, Build-Meldungen und Einstellungen zusammen.</summary>
/// <remarks>
/// Regellücken (#3933) in der IDE: Nach jedem bewerteten Bau gehen die Compilermeldungen an den Server
/// (atlas.server.ruleGaps), der sie mit den Atlas-Befunden vergleicht und speichert, was übrig bleibt. Dafür startet
/// Atlas keinen Server; läuft er nicht, bleibt der Bau unverglichen. Der Dialog startet ihn bei Bedarf. Läuft nur,
/// solange build.ruleGaps an ist. Hörer und Antworten hängen am Scope des Moduls. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.RuleGaps;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasBuildShellRuleGaps = class
  public
    /// <summary>Dienste und Hörer anmelden; AScope bindet Antworten und Hörer an das Modul.</summary>
    class procedure Start(const AScope: IAtlasModuleScope); static;
    /// <summary>Hörer lösen, Abgleich beenden und Dienste zurücknehmen.</summary>
    class procedure Stop; static;
    /// <summary>Sind die Dienste angemeldet?</summary>
    class function Started: Boolean; static;
    /// <summary>Befehl „Regellücken …“.</summary>
    class procedure Show; static;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  System.Math,
  Vcl.Clipbrd,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Projects.Contract,
  Atlas.Plugin.Registration.Contract,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Settings,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Environment.Registry,
  Atlas.IDE.Build.RuleGaps.Contract,
  Atlas.IDE.Build.RuleGaps.View,
  Atlas.IDE.Build.RuleGaps.Compare,
  Atlas.IDE.Build.RuleGaps.Adapters.Listener,
  Atlas.IDE.Build.RuleGaps.Hosting.Layout,
  Atlas.IDE.Build.RuleGaps.Hosting.Service;

var
  GScope: IAtlasModuleScope;
  GRegistration: IAtlasRegistration;
  GCompare: IAtlasRuleGapCompare;

/// <summary>Befehl nach einem Bau: nur, wenn der Server schon läuft.</summary>
function RunInBackground(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
  const ADone: TProc<string>): Boolean;
begin
  Result := TAtlasIdeHost.RunServerCommandAsync(GScope, TAtlasFeature.Build, ACommand, AArgumentsJson, ATimeoutMs,
    ADone);
end;

/// <summary>Befehl des Dialogs; startet den Server bei Bedarf.</summary>
function RunForDialog(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
  const ADone: TProc<string>): Boolean;
begin
  Result := (TAtlasIdeHost.ActiveSession <> nil) and RunInBackground(ACommand, AArgumentsJson, ATimeoutMs, ADone);
end;

function IdeVersion: string;
begin
  Result := TAtlasProjectContext.VersionOfRegistryKey(TAtlasIdeRegistry.BaseKey);
end;

function CompareState: TAtlasRuleGapState;
begin
  Result := TAtlasRuleGapState.None;
  if GCompare <> nil then
  begin
    Result := GCompare.State;
  end;
end;

procedure HostMessage(AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

/// <summary>Zur Stelle (Zeile ab 1; der Editor zählt ab 0).</summary>
procedure JumpTo(AFileName: string; ALine: Integer);
begin
  TAtlasIdeNavigation.GoToLocation(AFileName, Max(0, ALine - 1), 0);
end;

procedure CopyToClipboard(AText: string);
begin
  Clipboard.AsText := AText;
end;

/// <summary>Der Minimalfall rechnet mit dem Text der Puffer: offene Dateien vorher abgleichen.</summary>
procedure SyncBuffers;
var
  mEdits: IAtlasCodeEdits;
begin
  if TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasCodeEdits, mEdits) then
  begin
    mEdits.SyncOpenBuffers;
  end;
end;

function DialogSize: TSize;
begin
  Result := TAtlasRuleGapLayout.SizeOf(TAtlasIdeSettings.Current.BuildRuleGapsSize);
end;

/// <summary>Merkt die Größe des Dialogs (Zustand, nicht in den Optionen sichtbar); unverändert schreibt sie nichts.
/// </summary>
procedure RememberSize(ASize: TSize);
var
  mSettings: TAtlasPluginSettings;
  mText: string;
begin
  mText := TAtlasRuleGapLayout.SizeText(ASize);
  mSettings := TAtlasSettings.Stored;
  if mSettings.BuildRuleGapsSize <> mText then
  begin
    mSettings.BuildRuleGapsSize := mText;
    TAtlasSettings.Update(mSettings);
  end;
end;

/// <summary>Dienste des Dialogs.</summary>
function DialogServices: TAtlasRuleGapServices;
begin
  Result := Default(TAtlasRuleGapServices);
  Result.Logic := TAtlasRuleGapView.Logic;
  Result.Run := RunForDialog;
  Result.State := CompareState;
  Result.Jump := JumpTo;
  Result.CopyText := CopyToClipboard;
  Result.Prepare := SyncBuffers;
  Result.Message := HostMessage;
  Result.Size := DialogSize;
  Result.SaveSize := RememberSize;
end;

/// <summary>Meldungen eines Baus an den Abgleich.</summary>
procedure PassBuild(const AMessages: TArray<TAtlasCompilerMessage>);
begin
  if GCompare <> nil then
  begin
    GCompare.BuildDone(AMessages);
  end;
end;

{ TAtlasBuildShellRuleGaps }

class procedure TAtlasBuildShellRuleGaps.Start(const AScope: IAtlasModuleScope);
var
  mServices: TAtlasRuleGapCompareServices;
  mSink: TAtlasRuleGapSink;
  mListener: IAtlasBuildVerdictListener;
begin
  GScope := AScope;
  TAtlasIdeRuleGaps.Install(DialogServices);
  mServices := Default(TAtlasRuleGapCompareServices);
  mServices.Run := RunInBackground;
  mServices.DelphiVersion := IdeVersion;
  mServices.Finished := TAtlasIdeRuleGaps.CompareFinished;
  GCompare := TAtlasRuleGapCompare.Create(mServices);
  // Erst in Variablen: direkt als Argument übergeben würde das Objekt nie freigegeben.
  mSink := PassBuild;
  mListener := TAtlasRuleGapBuildListener.Create(mSink);
  GRegistration := AScope.Provide(IAtlasBuildVerdictListener, mListener);
end;

class procedure TAtlasBuildShellRuleGaps.Stop;
begin
  if GRegistration <> nil then
  begin
    GRegistration.Revoke;
  end;
  GRegistration := nil;
  if GCompare <> nil then
  begin
    GCompare.Close;
  end;
  GCompare := nil;
  TAtlasIdeRuleGaps.Uninstall;
  GScope := nil;
end;

class function TAtlasBuildShellRuleGaps.Started: Boolean;
begin
  Result := TAtlasIdeRuleGaps.Installed;
end;

class procedure TAtlasBuildShellRuleGaps.Show;
begin
  TAtlasIdeRuleGaps.Execute;
end;

end.
