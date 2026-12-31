program AtlasUpdate;

{$R *.res}
{$APPTYPE CONSOLE}

// Installer und Updater von Atlas (#1519): Erstinstallation aus dem
// entpackten Release-Paket (install) und Updates aus dem Plugin (prepare,
// apply). Ablauf und Prüfungen in Update.Internals.*, Windows-Zugriffe in
// Atlas.Windows.Updates.Adapters.*.

uses
  Core.Bootstrap in 'Source\Core\Core.Bootstrap.pas',
  Shell.Update in 'Source\Shell\Shell.Update.pas',
  Shell.Update.System in 'Source\Shell\Shell.Update.System.pas',
  Update.Contract in 'Source\Features\Update\Update.Contract.pas',
  Adapters.Update.Console in 'Source\Adapters\Adapters.Update.Console.pas',
  Update.Providers.Installer in 'Source\Features\Update\Update.Providers.Installer.pas',
  Update.Providers.Runs in 'Source\Features\Update\Update.Providers.Runs.pas',
  Update.Internals.Apply in 'Source\Features\Update\Internals\Update.Internals.Apply.pas',
  Update.Internals.Prepare in 'Source\Features\Update\Internals\Update.Internals.Prepare.pas',
  Update.Internals.KnownPackages in 'Source\Features\Update\Internals\Update.Internals.KnownPackages.pas',
  Update.Internals.Archive in 'Source\Features\Update\Internals\Update.Internals.Archive.pas',
  Update.Internals.FileSwap in 'Source\Features\Update\Internals\Update.Internals.FileSwap.pas',
  Update.Internals.Selection in 'Source\Features\Update\Internals\Update.Internals.Selection.pas',
  Update.Internals.SourceBuild in 'Source\Features\Update\Internals\Update.Internals.SourceBuild.pas';

begin
  ExitCode := TShellUpdate.Run;
end.
