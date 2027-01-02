/// <summary>Einstieg von AtlasUpdate: Befehlszeile lesen, Update-System zusammensetzen und den Befehl
/// ausführen.</summary>
/// <remarks>
/// Host-Rolle Shell von AtlasUpdate.exe (#1519): Befehlszeile lesen, das
/// Update-System aus den Windows-Adaptern zusammensetzen und den Befehl
/// ausführen.
/// - prepare und apply: Update aus dem Plugin (Update.Providers.Runs).
/// - install: Erstinstallation aus dem entpackten Paket (Update.Providers.Installer).
/// Die Adapter setzt Shell.Update.System zusammen.</remarks>
unit Shell.Update;

interface

type
  TShellUpdate = class
  public
    /// <summary>Exit-Code: 0 Erfolg oder Hilfe, 1 Fehler, 2 falscher Aufruf.</summary>
    class function Run: Integer; static;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  Atlas.Text.UpdateRun,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Updates.Contract,
  Core.Bootstrap,
  Update.Contract,
  Update.Providers.Installer,
  Update.Providers.Runs,
  Adapters.Update.Console,
  Shell.Update.System;

type
{$SCOPEDENUMS ON}
  TShellUpdateText = (Usage);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TShellUpdateText] of TAtlasText = (
    (De: 'Aufruf: AtlasUpdate install | prepare | apply --name Wert …'#13#10 +
    '  install  Atlas aus diesem Ordner in eine Delphi-IDE installieren'#13#10 +
    '  prepare  Update laden und prüfen (startet das Plugin)'#13#10 +
    '  apply    Update nach dem Schließen der IDE einspielen (startet das Plugin)'#13#10 +
    '  --help   diese Hilfe zeigen; ohne Befehl gilt install';
    En: 'Usage: AtlasUpdate install | prepare | apply --name value …'#13#10 +
    '  install  install Atlas from this folder into a Delphi IDE'#13#10 +
    '  prepare  download and verify an update (started by the plugin)'#13#10 +
    '  apply    apply an update after the IDE has closed (started by the plugin)'#13#10 +
    '  --help   show this help; without a command, install is assumed'));

/// <summary>Update-System mit den Windows-Adaptern.</summary>
function NewUpdateSystem(const ALogFile: string): TUpdateSystem;
begin
  Result := TShellUpdateSystem.NewSystem(ALogFile);
end;

/// <summary>Zeile AText auf die Konsole.</summary>
procedure Say(const AText: string);
var
  mConsole: IUpdateConsole;
begin
  mConsole := TUpdateConsole.Create;
  mConsole.Say(AText);
end;

/// <summary>Update-System, Konsole und Programmpfad dieses Rechners für TUpdateInstaller und TUpdateRuns.</summary>
function HostAccess: TUpdateHostAccess;
begin
  Result.NewSystem := NewUpdateSystem;
  Result.Console := TUpdateConsole.Create;
  Result.ProgramFile := ParamStr(0);
end;

/// <summary>Erstinstallation im Dialog auf der Konsole.</summary>
function InstallPackage(const AArgs: TUpdateArguments): Integer;
var
  mInstaller: IUpdateInstaller;
begin
  mInstaller := TUpdateInstaller.Create(AArgs, HostAccess);
  Result := mInstaller.Run;
end;

function CommandArgs: TArray<string>;
var
  mIndex: Integer;
begin
  SetLength(Result, ParamCount);
  for mIndex := 1 to ParamCount do
  begin
    Result[mIndex - 1] := ParamStr(mIndex);
  end;
end;

/// <summary>Befehle prepare und apply mit dem Update-System dieses Rechners.</summary>
function NewRuns(const AArgs: TUpdateArguments): IUpdateRuns;
begin
  Result := TUpdateRuns.Create(AArgs, HostAccess);
end;

{ TShellUpdate }

class function TShellUpdate.Run: Integer;
var
  mArgs: TUpdateArguments;
begin
  SetConsoleOutputCP(CP_UTF8);
  SetTextCodePage(ErrOutput, CP_UTF8);
  TCoreBootstrap.UseTextLanguage('');
  mArgs := TUpdateArguments.Parse(CommandArgs);
  if mArgs.Help then
  begin
    // Vor allen Befehlen: --help ohne Befehl begänne sonst die Installation.
    Say(cTexts[TShellUpdateText.Usage].Text);
    Result := 0;
  end
  else if SameText(mArgs.Command, 'prepare') and (mArgs.Staging <> '') and (mArgs.ManifestUrl <> '') then
  begin
    Result := NewRuns(mArgs).Prepare;
  end
  else if SameText(mArgs.Command, 'apply') and (mArgs.Staging <> '') and (mArgs.Target <> '') then
  begin
    Result := NewRuns(mArgs).Apply;
  end
  else if SameText(mArgs.Command, 'install') or (mArgs.Command = '') then
  begin
    Result := InstallPackage(mArgs);
  end
  else
  begin
    Say(cTexts[TShellUpdateText.Usage].Text);
    Result := 2;
  end;
end;

initialization
  TAtlasTextTables.Add('Shell.Update', cTexts);

end.
