/// <summary>Komposition der Größe der exe nach Units: meldet atlas.server.exeSize an.</summary>
/// <remarks>
/// Komposition der Größe der exe nach Units (#559): meldet den Befehl atlas.server.exeSize an. Den Host der
/// Stückliste (Delphi-Installation, Dateizugriff) reicht TShellPlatformAdapters.SbomHost; die Einstellungen kommen vom Arbeitsbereich
/// zur Projektdatei.</remarks>
unit Shell.Composition.ExeSize;

interface

uses
  Atlas.Common.Logging.Contract,
  Lsp.Adapters.Commands,
  Shell.Composition.Workspaces;

type
  TShellExeSize = class
  public
    /// <summary>Meldet den Befehl an; ins Log nur Zahlen, keine Pfade.</summary>
    class procedure Attach(ACommands: TLspCommands; AWorkspaces: TShellWorkspaceRegistry; const ALogger: ILogger);
      static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Diagnostics,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Localization.Texts,
  Adapters.Lsp.ExeSize,
  Core.Sbom,
  Lsp.Contract,
  Lsp.ExeSize,
  Shell.Composition.RuntimeFiles,
  Shell.Composition.Platform;

{$SCOPEDENUMS ON}

type
  TExeSizeHostText = (Done);

const
  cTexts: array[TExeSizeHostText] of TAtlasText = (
    (De: 'Größe der exe ausgewertet: %d ms'; En: 'Exe size evaluated: %d ms'));

{$SCOPEDENUMS OFF}

/// <summary>Adapter des Befehls; in eigener Routine, damit der Rahmen der Methodenreferenzen nicht den Adapter
/// selbst festhält (Leck).</summary>
function SizesOf(AWorkspaces: TShellWorkspaceRegistry): ILspExeSize;
begin
  Result := TLspExeSizeAdapter.New(
    function(const AProject: string): TServerSettings
    begin
      Result := TShellRuntimeFiles.SettingsOf(AWorkspaces, AProject);
    end,
    function: TCoreSbomHost
    begin
      Result := TShellPlatformAdapters.SbomHost;
    end);
end;

{ TShellExeSize }

class procedure TShellExeSize.Attach(ACommands: TLspCommands; AWorkspaces: TShellWorkspaceRegistry;
  const ALogger: ILogger);
var
  mSizes: ILspExeSize;
  mLogger: ILogger;
begin
  mLogger := ALogger;
  // Erst in eine Interface-Variable: direkt an den Aufruf übergeben würde nie freigegeben.
  mSizes := SizesOf(AWorkspaces);
  ACommands.Register(TLspExeSize.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    var
      mWatch: TStopwatch;
    begin
      mWatch := TStopwatch.StartNew;
      Result := TLspExeSize.Execute(mSizes, AArguments);
      // Nur eine Zahl ins Log: keine Pfade, keine Unit-Namen.
      mLogger.Info(cTexts[TExeSizeHostText.Done].Fmt([mWatch.ElapsedMilliseconds]));
    end);
end;

end.
