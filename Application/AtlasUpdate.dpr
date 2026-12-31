program AtlasUpdate;

{$R *.res}
{$APPTYPE CONSOLE}

// Installer und Updater von Atlas (#1519): Erstinstallation aus dem
// entpackten Release-Paket (install) und Updates aus dem Plugin (prepare,
// apply). Ablauf und Prüfungen in Atlas.Common.Updates.*, Windows-Zugriffe in
// Atlas.Windows.Updates.Adapters.*.

uses
  Core.Bootstrap in 'Source\Core\Core.Bootstrap.pas',
  Shell.Update in 'Source\Shell\Shell.Update.pas',
  Shell.Update.System in 'Source\Shell\Shell.Update.System.pas',
  Update.Contract in 'Source\Features\Update\Update.Contract.pas',
  Adapters.Update.Console in 'Source\Adapters\Adapters.Update.Console.pas',
  Update.Providers.Installer in 'Source\Features\Update\Update.Providers.Installer.pas';

begin
  ExitCode := TShellUpdate.Run;
end.
