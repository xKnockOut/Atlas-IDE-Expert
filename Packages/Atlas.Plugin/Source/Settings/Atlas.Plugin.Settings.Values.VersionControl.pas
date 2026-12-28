/// <summary>Einstellungen des Plugins, Bereich Versionsverwaltung (vcs.*).</summary>
/// <remarks>
/// Einstellungen des IDE-Plugins, Bereich Versionsverwaltung (vcs.*) (#227):
/// Felder, Vorgaben, Grenzen, Lesen und Schreiben. TAtlasPluginSettings (Atlas.Plugin.Settings.StoreIo)
/// fasst die Bereiche zusammen und reicht die Felder als Eigenschaften durch.
/// </remarks>
unit Atlas.Plugin.Settings.Values.VersionControl;

interface

uses
  Atlas.Plugin.Settings.Exchange;

const
  /// <summary>Grenzen und Vorgabe von vcs.timeoutSeconds (#1285).</summary>
  cMinVcsTimeoutSeconds = 1;
  cMaxVcsTimeoutSeconds = 300;
  cDefaultVcsTimeoutSeconds = 15;

type
  /// <summary>Plugin-Einstellungen: Versionsverwaltung.</summary>
  TAtlasPluginVcsSettings = record
  private
  public
    /// <summary>Modul-Schalter vcs.enabled (#1891): Versionsverwaltung; aus = keine Arbeitskopie, kein
    /// Branch beim Beginnen, keine Zeilenhistorie. Die Einzelschalter behalten ihre Werte.</summary>
    VcsEnabled: Boolean;
    /// <summary>Art der Versionsverwaltung (#571, vcs.provider, seit #1285 auf der Seite Versionsverwaltung):
    /// auto, git, svn oder off; liegt in settings.json, damit Plugin und Server denselben Wert lesen.</summary>
    VcsProvider: string;
    /// <summary>Eigener Pfad zu git.exe bzw. svn.exe (#1285, vcs.git.path, vcs.svn.path); '' = in PATH und den
    /// üblichen Ordnern suchen. Liegen in settings.json, damit auch atlas --changed dasselbe Programm verwendet.
    /// </summary>
    VcsGitPath: string;
    VcsSvnPath: string;
    /// <summary>Zeitlimit je Aufruf von git bzw. svn in Sekunden (#1285, vcs.timeoutSeconds, 1–300).</summary>
    VcsTimeoutSeconds: Integer;
    /// <summary>Offene Dateien je Branch merken (#513, vcs.sessionPerBranch): off, ask (nach einem Branch-Wechsel
    /// fragen) oder auto (ohne Frage wiederherstellen). Persönlich (Registry).</summary>
    VcsSessionPerBranch: string;
    /// <summary>Persönliche Art und Hauptbranch je Delphi-Projekt (#1286, vcs.projects) als JSON-Liste mit match,
    /// provider und mainBranch; liegt in settings.json, gelesen mit TAtlasVcsProjects. '[]' = keine.</summary>
    VcsProjects: string;
    /// <summary>Arbeitskopien einer Gruppe (#1292, vcs.externals.show): Tabelle „Arbeitskopien“ mit Wurzel,
    /// svn:externals und Git-Submodulen samt Aufschlüsselung in „Nicht gesicherte Arbeit“; aus = Projektstand wie
    /// vor #1292. Persönlich (Registry).</summary>
    VcsExternalsShow: Boolean;
    /// <summary>Aktualisieren unter SVN (#1292, vcs.externals.update): "with" svn update samt Externals,
    /// "without" mit --ignore-externals, "ask" fragt (Untermenü „mit Externals“/„ohne Externals“). Persönlich
    /// (Registry).</summary>
    VcsExternalsUpdate: string;
    /// <summary>Dialog „Branch anlegen“ vor dem Anlegen bei „Beginnen“ zeigen (#1288, vcs.branch.confirm); aus =
    /// mit den Vorgaben ohne Dialog. Der Befehl „Branch anlegen …“ zeigt ihn immer. Persönlich (Registry).
    /// </summary>
    VcsBranchConfirm: Boolean;
    /// <summary>Git: wovon der Branch abzweigt (#1289, vcs.branch.git.base): remote (vorher fetch, dann
    /// &lt;Remote&gt;/&lt;Hauptbranch&gt;), local (lokaler Hauptbranch, sonst origin; Verhalten vor #1289) oder
    /// current (aktueller Branch). Persönlich (Registry).</summary>
    VcsBranchGitBase: string;
    /// <summary>Vorgaben.</summary>
    class function Defaults: TAtlasPluginVcsSettings; static;
    /// <summary>Werte in ihre Grenzen bringen.</summary>
    procedure Normalize;
    /// <summary>Werte über AIo lesen bzw. schreiben, jeden unter seinem Namen.</summary>
    procedure Exchange(const AIo: TAtlasSettingsExchange);
  end;

implementation

uses
  System.SysUtils;

{ TAtlasPluginVcsSettings }

class function TAtlasPluginVcsSettings.Defaults: TAtlasPluginVcsSettings;
begin
  Result.VcsEnabled := True;
  Result.VcsProvider := 'auto';
  Result.VcsGitPath := '';
  Result.VcsSvnPath := '';
  Result.VcsTimeoutSeconds := cDefaultVcsTimeoutSeconds;
  Result.VcsSessionPerBranch := 'ask';
  Result.VcsProjects := '[]';
  Result.VcsExternalsShow := True;
  Result.VcsExternalsUpdate := 'with';
  Result.VcsBranchConfirm := True;
  Result.VcsBranchGitBase := 'remote';
end;

procedure TAtlasPluginVcsSettings.Normalize;
begin
  VcsProvider := Choice(LowerCase(Trim(VcsProvider)), ['auto', 'git', 'svn', 'off']);
  VcsGitPath := Trim(VcsGitPath);
  VcsSvnPath := Trim(VcsSvnPath);
  // Außerhalb der Grenzen gilt die Vorgabe wie im Server (vcs.timeoutSeconds).
  if (VcsTimeoutSeconds < cMinVcsTimeoutSeconds) or (VcsTimeoutSeconds > cMaxVcsTimeoutSeconds) then
  begin
    VcsTimeoutSeconds := cDefaultVcsTimeoutSeconds;
  end;
  // Vorgabe zuerst: Unbekanntes fragt nach.
  VcsSessionPerBranch := Choice(VcsSessionPerBranch, ['ask', 'off', 'auto']);
  VcsProjects := Trim(VcsProjects);
  if VcsProjects = '' then
  begin
    VcsProjects := '[]';
  end;
  VcsExternalsUpdate := Choice(VcsExternalsUpdate, ['with', 'without', 'ask']);
  VcsBranchGitBase := Choice(LowerCase(Trim(VcsBranchGitBase)), ['remote', 'local', 'current']);
end;

procedure TAtlasPluginVcsSettings.Exchange(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('VcsEnabled', VcsEnabled);
  AIo.Text('VcsProvider', VcsProvider);
  AIo.Text('VcsGitPath', VcsGitPath);
  AIo.Text('VcsSvnPath', VcsSvnPath);
  AIo.Number('VcsTimeoutSeconds', VcsTimeoutSeconds);
  AIo.Text('VcsSessionPerBranch', VcsSessionPerBranch);
  AIo.Text('VcsProjects', VcsProjects);
  AIo.Flag('VcsExternalsShow', VcsExternalsShow);
  AIo.Text('VcsExternalsUpdate', VcsExternalsUpdate);
  AIo.Flag('VcsBranchConfirm', VcsBranchConfirm);
  AIo.Text('VcsBranchGitBase', VcsBranchGitBase);
end;

end.
