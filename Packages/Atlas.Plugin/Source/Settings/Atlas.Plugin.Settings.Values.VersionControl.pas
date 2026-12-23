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
  /// <summary>Vorgaben von vcs.branch.svn.* (#1290); wie TAtlasVcsSvnBranchOptions.Default.</summary>
  cDefaultVcsBranchSvnLocation = '{projektwurzel}/branches/{name}';
  cDefaultVcsBranchSvnCheckoutFolder = '..\{projekt}-{kennung}';
  cDefaultVcsBranchSvnMessage = '{kennung} Branch für {titel}';
  /// <summary>Vorgabe für vcs.branch.git.worktreeFolder (#1289); wie
  /// TAtlasVcsGitBranchOptions.cDefaultWorktreeFolder.</summary>
  cDefaultVcsWorktreeFolder = '..\{repo}-{kennung}';
  /// <summary>Grenzen und Vorgabe von vcs.localHistory.days (#4005).</summary>
  cMinVcsLocalHistoryDays = 1;
  cMaxVcsLocalHistoryDays = 365;
  cDefaultVcsLocalHistoryDays = 7;
  /// <summary>Grenzen und Vorgabe von vcs.localHistory.maxMB (#4005).</summary>
  cMinVcsLocalHistoryMaxMB = 10;
  cMaxVcsLocalHistoryMaxMB = 100000;
  cDefaultVcsLocalHistoryMaxMB = 500;

type
  /// <summary>Plugin-Einstellungen: Versionsverwaltung.</summary>
  TAtlasPluginVcsSettings = record
  private
    /// <summary>Tage, Platz und Masken des lokalen Verlaufs in ihre Grenzen bringen.</summary>
    procedure NormalizeLocalHistory;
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
    /// <summary>Betrachter „Atlas (Struktur)“ im Verlauf der IDE (#3954, vcs.structureView). Persönlich (Registry).
    /// </summary>
    VcsStructureView: Boolean;
    /// <summary>Offene Dateien je Branch merken (#513, vcs.sessionPerBranch): off, ask (nach einem Branch-Wechsel
    /// fragen) oder auto (ohne Frage wiederherstellen). Persönlich (Registry).</summary>
    VcsSessionPerBranch: string;
    /// <summary>Persönliche Art und Hauptbranch je Delphi-Projekt (#1286, vcs.projects) als JSON-Liste mit match,
    /// provider und mainBranch; liegt in settings.json, gelesen mit TAtlasVcsProjects. '[]' = keine.</summary>
    VcsProjects: string;
    /// <summary>SVN-Branches (#1290, vcs.branch.svn.*): Ort im Repository (Muster mit {projektwurzel} oder ^/,
    /// {name}, {kennung}), Quelle ("head", "workingCopy"), danach ("switch", "checkout", "none"), Ordner beim
    /// Auschecken (relativ zur Arbeitskopie, {projekt}, {name}, {kennung}) und Commit-Nachricht der Kopie
    /// ({kennung}, {titel}, {name}). Vorgaben in den Feldern des Dialogs „Branch anlegen“. Persönlich (Registry).
    /// </summary>
    VcsBranchSvnLocation: string;
    VcsBranchSvnSource: string;
    VcsBranchSvnAfter: string;
    VcsBranchSvnCheckoutFolder: string;
    VcsBranchSvnMessage: string;
    /// <summary>SVN-Externals beim Anlegen eines Branchs (#1291, vcs.externals.*): Externals ohne Revision
    /// ("pin" festschreiben, "keep" lassen, "ask" ohne Vorauswahl), wann „mitverzweigen“ vorgeschlagen wird
    /// ("modified", "never", "always") und feste Behandlung je Quelle als JSON-Liste mit source und onBranch
    /// (gelesen mit TAtlasVcsExternalRules.RulesOf; '[]' = keine). Persönlich (Registry).</summary>
    VcsExternalsOnBranch: string;
    VcsExternalsSuggestBranch: string;
    VcsExternalsRules: string;
    /// <summary>Arbeitskopien einer Gruppe (#1292, vcs.externals.show): Tabelle „Arbeitskopien“ mit Wurzel,
    /// svn:externals und Git-Submodulen samt Aufschlüsselung in „Nicht gesicherte Arbeit“; aus = Projektstand wie
    /// vor #1292. Persönlich (Registry).</summary>
    VcsExternalsShow: Boolean;
    /// <summary>Aktualisieren unter SVN (#1292, vcs.externals.update): "with" svn update samt Externals,
    /// "without" mit --ignore-externals, "ask" fragt (Untermenü „mit Externals“/„ohne Externals“). Persönlich
    /// (Registry).</summary>
    VcsExternalsUpdate: string;
    /// <summary>Leiste im Editor über erzeugten Dateien (#3855, vcs.generatedFiles). Persönlich (Registry).</summary>
    VcsGeneratedFiles: Boolean;
    /// <summary>Merge-Konflikte im Editor (#1892, vcs.conflicts.enabled): Farben je Fassung, Knöpfe über den
    /// Blöcken, Zahl der Konflikte in der Statusleiste, Formulare mit Konflikt als Text. Persönlich (Registry).
    /// </summary>
    VcsConflictsEnabled: Boolean;
    /// <summary>Build anhalten, solange im Projekt Merge-Konflikte stehen (#1892, vcs.conflicts.blockBuild); nur mit
    /// VcsConflictsEnabled. Persönlich (Registry).</summary>
    VcsConflictsBlockBuild: Boolean;
    /// <summary>Nach dem letzten Konflikt einer Datei (#1892, vcs.conflicts.markResolved): "ask" fragt, ob sie als
    /// gelöst markiert werden soll, "never" tut nichts, "always" markiert ohne Frage. Persönlich (Registry).
    /// </summary>
    VcsConflictsMarkResolved: string;
    /// <summary>Dialog „Branch anlegen“ vor dem Anlegen bei „Beginnen“ zeigen (#1288, vcs.branch.confirm); aus =
    /// mit den Vorgaben ohne Dialog. Der Befehl „Branch anlegen …“ zeigt ihn immer. Persönlich (Registry).
    /// </summary>
    VcsBranchConfirm: Boolean;
    /// <summary>Fenster „Atlas-Branches“ anbieten (#2586, vcs.branches.show): Stand je Branch, Umschalten und
    /// Aufräumen. Aus = kein Befehl, kein Menüeintrag, kein Fenster. Persönlich (Registry).</summary>
    VcsBranchesShow: Boolean;
    /// <summary>Commit-Dialog der IDE beim Öffnen mit dem Vorschlag der Commit-Nachricht füllen (#2587,
    /// vcs.commitMessage.fillDialog), solange sein Feld leer ist oder nur das Präfix des Issues enthält. Persönlich
    /// (Registry).</summary>
    VcsCommitMessageFillDialog: Boolean;
    /// <summary>Änderungen prüfen, sobald der Commit-Dialog der IDE aufgeht (#2585, vcs.checkChanges.beforeCommit); der
    /// Commit wartet nicht darauf. Persönlich (Registry).</summary>
    VcsCheckChangesBeforeCommit: Boolean;
    /// <summary>„Änderungen prüfen“ meldet nur Befunde in geänderten Zeilen (#2585,
    /// vcs.checkChanges.changedLinesOnly). Persönlich (Registry).</summary>
    VcsCheckChangesChangedLinesOnly: Boolean;
    /// <summary>Fenster „Atlas-Commits aufteilen“ (#2589, vcs.commitSplit, experimentell): nicht übertragene
    /// Änderungen auf mehrere Commits bzw. Änderungslisten verteilen. Persönlich (Registry).</summary>
    VcsCommitSplit: Boolean;
    /// <summary>Fenster „Atlas-Vergleich“ (#2055, vcs.structuredDiff): zwei Stände einer Unit nach Klassen und Methoden
    /// vergleichen. Aus = kein Befehl, kein Menüeintrag, kein Fenster. Persönlich (Registry).</summary>
    VcsStructuredDiff: Boolean;
    /// <summary>„Verschobene ausblenden“ im Fenster „Atlas-Vergleich“ ab Werk an (#2055,
    /// vcs.structuredDiff.hideMoved). Persönlich (Registry).</summary>
    VcsStructuredDiffHideMoved: Boolean;
    /// <summary>Git: wovon der Branch abzweigt (#1289, vcs.branch.git.base): remote (vorher fetch, dann
    /// &lt;Remote&gt;/&lt;Hauptbranch&gt;), local (lokaler Hauptbranch, sonst origin; Verhalten vor #1289) oder
    /// current (aktueller Branch). Persönlich (Registry).</summary>
    VcsBranchGitBase: string;
    /// <summary>Git: later (Upstream setzt der erste Push) oder now (gleich push --set-upstream) (#1289,
    /// vcs.branch.git.push).</summary>
    VcsBranchGitPush: string;
    /// <summary>Git: offene Änderungen carry (mitnehmen), stash (vorher beiseitelegen) oder ask (nachfragen)
    /// (#1289, vcs.branch.git.uncommitted).</summary>
    VcsBranchGitUncommitted: string;
    /// <summary>Git: Branch in eigenem Ordner über git worktree (#1289, vcs.branch.git.worktree).</summary>
    VcsBranchGitWorktree: Boolean;
    /// <summary>Ordner für den worktree mit {repo}, {name}, {kennung}, relativ zur Wurzel der Arbeitskopie
    /// (#1289, vcs.branch.git.worktreeFolder).</summary>
    VcsBranchGitWorktreeFolder: string;
    /// <summary>Git: Fehler suchen, die erst beim Zusammenführen mit dem Hauptbranch entstehen (#3637,
    /// vcs.mergeRisks): vor „Hauptbranch zusammenführen“ und nach dem Beenden eines Issues; aus = zusammenführen
    /// ohne Prüfung. Persönlich (Registry).</summary>
    VcsMergeRisks: Boolean;
    /// <summary>Lokaler Verlauf (#4005, vcs.localHistory): gespeicherte Stände und Marken bei Build, Tests, Umbau und
    /// Befehlen von Git und SVN, nur auf diesem Rechner. Aus = nichts wird festgehalten; der bisherige Verlauf bleibt
    /// liegen. Persönlich (Registry).</summary>
    VcsLocalHistory: Boolean;
    /// <summary>So viele Tage bleibt der lokale Verlauf (#4005, vcs.localHistory.days, 1–365).</summary>
    VcsLocalHistoryDays: Integer;
    /// <summary>So viele Megabyte belegt der Verlauf eines Ordners höchstens (#4005, vcs.localHistory.maxMB,
    /// 10–100000).</summary>
    VcsLocalHistoryMaxMB: Integer;
    /// <summary>Dateien und Ordner außerhalb des Verlaufs (#4005, vcs.localHistory.exclude): Masken mit * und ?, durch
    /// Semikolon getrennt; '' = keine.</summary>
    VcsLocalHistoryExclude: string;
    /// <summary>Vorgaben.</summary>
    class function Defaults: TAtlasPluginVcsSettings; static;
    /// <summary>Werte in ihre Grenzen bringen.</summary>
    procedure Normalize;
    /// <summary>Werte über AIo lesen bzw. schreiben, jeden unter seinem Namen.</summary>
    procedure Exchange(const AIo: TAtlasSettingsExchange);
  end;

implementation

uses
  System.StrUtils,
  System.SysUtils;

{ TAtlasPluginVcsSettings }

class function TAtlasPluginVcsSettings.Defaults: TAtlasPluginVcsSettings;
begin
  Result.VcsEnabled := True;
  Result.VcsProvider := 'auto';
  Result.VcsGitPath := '';
  Result.VcsSvnPath := '';
  Result.VcsTimeoutSeconds := cDefaultVcsTimeoutSeconds;
  Result.VcsStructureView := True;
  Result.VcsSessionPerBranch := 'ask';
  Result.VcsProjects := '[]';
  Result.VcsBranchSvnLocation := cDefaultVcsBranchSvnLocation;
  Result.VcsBranchSvnSource := 'head';
  Result.VcsBranchSvnAfter := 'switch';
  Result.VcsBranchSvnCheckoutFolder := cDefaultVcsBranchSvnCheckoutFolder;
  Result.VcsBranchSvnMessage := cDefaultVcsBranchSvnMessage;
  Result.VcsExternalsOnBranch := 'pin';
  Result.VcsExternalsSuggestBranch := 'modified';
  Result.VcsExternalsRules := '[]';
  Result.VcsExternalsShow := True;
  Result.VcsExternalsUpdate := 'with';
  Result.VcsGeneratedFiles := True;
  Result.VcsConflictsEnabled := True;
  Result.VcsConflictsBlockBuild := True;
  Result.VcsConflictsMarkResolved := 'ask';
  Result.VcsBranchConfirm := True;
  Result.VcsBranchesShow := True;
  Result.VcsCommitMessageFillDialog := False;
  Result.VcsCheckChangesBeforeCommit := False;
  Result.VcsCheckChangesChangedLinesOnly := False;
  Result.VcsCommitSplit := False;
  Result.VcsStructuredDiff := True;
  Result.VcsStructuredDiffHideMoved := True;
  Result.VcsBranchGitBase := 'remote';
  Result.VcsBranchGitPush := 'later';
  Result.VcsBranchGitUncommitted := 'carry';
  Result.VcsBranchGitWorktree := False;
  Result.VcsBranchGitWorktreeFolder := cDefaultVcsWorktreeFolder;
  Result.VcsMergeRisks := True;
  Result.VcsLocalHistory := True;
  Result.VcsLocalHistoryDays := cDefaultVcsLocalHistoryDays;
  Result.VcsLocalHistoryMaxMB := cDefaultVcsLocalHistoryMaxMB;
  Result.VcsLocalHistoryExclude := '';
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
  // Ort beginnt mit {projektwurzel} oder ^/ (#1290); sonst die Vorgabe.
  VcsBranchSvnLocation := Trim(VcsBranchSvnLocation);
  if not (StartsText('{projektwurzel}', VcsBranchSvnLocation) or StartsStr('^/', VcsBranchSvnLocation)) then
  begin
    VcsBranchSvnLocation := cDefaultVcsBranchSvnLocation;
  end;
  VcsBranchSvnSource := Choice(VcsBranchSvnSource, ['head', 'workingCopy']);
  VcsBranchSvnAfter := Choice(VcsBranchSvnAfter, ['switch', 'checkout', 'none']);
  VcsBranchSvnCheckoutFolder := Trim(VcsBranchSvnCheckoutFolder);
  if VcsBranchSvnCheckoutFolder = '' then
  begin
    VcsBranchSvnCheckoutFolder := cDefaultVcsBranchSvnCheckoutFolder;
  end;
  VcsBranchSvnMessage := NormalizedIssuesText(VcsBranchSvnMessage, True);
  if VcsBranchSvnMessage = '' then
  begin
    VcsBranchSvnMessage := cDefaultVcsBranchSvnMessage;
  end;
  VcsExternalsOnBranch := Choice(VcsExternalsOnBranch, ['pin', 'keep', 'ask']);
  VcsExternalsSuggestBranch := Choice(VcsExternalsSuggestBranch, ['modified', 'never', 'always']);
  VcsExternalsRules := Trim(VcsExternalsRules);
  if VcsExternalsRules = '' then
  begin
    VcsExternalsRules := '[]';
  end;
  VcsExternalsUpdate := Choice(VcsExternalsUpdate, ['with', 'without', 'ask']);
  VcsConflictsMarkResolved := Choice(VcsConflictsMarkResolved, ['ask', 'never', 'always']);
  VcsBranchGitBase := Choice(LowerCase(Trim(VcsBranchGitBase)), ['remote', 'local', 'current']);
  VcsBranchGitPush := Choice(LowerCase(Trim(VcsBranchGitPush)), ['later', 'now']);
  VcsBranchGitUncommitted := Choice(LowerCase(Trim(VcsBranchGitUncommitted)), ['carry', 'stash', 'ask']);
  VcsBranchGitWorktreeFolder := Trim(VcsBranchGitWorktreeFolder);
  if VcsBranchGitWorktreeFolder = '' then
  begin
    VcsBranchGitWorktreeFolder := cDefaultVcsWorktreeFolder;
  end;
  NormalizeLocalHistory;
end;

procedure TAtlasPluginVcsSettings.NormalizeLocalHistory;
begin
  if (VcsLocalHistoryDays < cMinVcsLocalHistoryDays) or (VcsLocalHistoryDays > cMaxVcsLocalHistoryDays) then
  begin
    VcsLocalHistoryDays := cDefaultVcsLocalHistoryDays;
  end;
  if (VcsLocalHistoryMaxMB < cMinVcsLocalHistoryMaxMB) or (VcsLocalHistoryMaxMB > cMaxVcsLocalHistoryMaxMB) then
  begin
    VcsLocalHistoryMaxMB := cDefaultVcsLocalHistoryMaxMB;
  end;
  VcsLocalHistoryExclude := Trim(VcsLocalHistoryExclude);
end;

procedure TAtlasPluginVcsSettings.Exchange(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('VcsEnabled', VcsEnabled);
  AIo.Text('VcsProvider', VcsProvider);
  AIo.Text('VcsGitPath', VcsGitPath);
  AIo.Text('VcsSvnPath', VcsSvnPath);
  AIo.Number('VcsTimeoutSeconds', VcsTimeoutSeconds);
  AIo.Flag('VcsStructureView', VcsStructureView);
  AIo.Text('VcsSessionPerBranch', VcsSessionPerBranch);
  AIo.Text('VcsProjects', VcsProjects);
  AIo.Text('VcsBranchSvnLocation', VcsBranchSvnLocation);
  AIo.Text('VcsBranchSvnSource', VcsBranchSvnSource);
  AIo.Text('VcsBranchSvnAfter', VcsBranchSvnAfter);
  AIo.Text('VcsBranchSvnCheckoutFolder', VcsBranchSvnCheckoutFolder);
  AIo.Text('VcsBranchSvnMessage', VcsBranchSvnMessage);
  AIo.Text('VcsExternalsOnBranch', VcsExternalsOnBranch);
  AIo.Text('VcsExternalsSuggestBranch', VcsExternalsSuggestBranch);
  AIo.Text('VcsExternalsRules', VcsExternalsRules);
  AIo.Flag('VcsExternalsShow', VcsExternalsShow);
  AIo.Text('VcsExternalsUpdate', VcsExternalsUpdate);
  AIo.Flag('VcsGeneratedFiles', VcsGeneratedFiles);
  AIo.Flag('VcsConflictsEnabled', VcsConflictsEnabled);
  AIo.Flag('VcsConflictsBlockBuild', VcsConflictsBlockBuild);
  AIo.Text('VcsConflictsMarkResolved', VcsConflictsMarkResolved);
  AIo.Flag('VcsBranchConfirm', VcsBranchConfirm);
  AIo.Flag('VcsBranchesShow', VcsBranchesShow);
  AIo.Flag('VcsCommitMessageFillDialog', VcsCommitMessageFillDialog);
  AIo.Flag('VcsCheckChangesBeforeCommit', VcsCheckChangesBeforeCommit);
  AIo.Flag('VcsCheckChangesChangedLinesOnly', VcsCheckChangesChangedLinesOnly);
  AIo.Flag('VcsCommitSplit', VcsCommitSplit);
  AIo.Flag('VcsStructuredDiff', VcsStructuredDiff);
  AIo.Flag('VcsStructuredDiffHideMoved', VcsStructuredDiffHideMoved);
  AIo.Text('VcsBranchGitBase', VcsBranchGitBase);
  AIo.Text('VcsBranchGitPush', VcsBranchGitPush);
  AIo.Text('VcsBranchGitUncommitted', VcsBranchGitUncommitted);
  AIo.Flag('VcsBranchGitWorktree', VcsBranchGitWorktree);
  AIo.Text('VcsBranchGitWorktreeFolder', VcsBranchGitWorktreeFolder);
  AIo.Flag('VcsMergeRisks', VcsMergeRisks);
  AIo.Flag('VcsLocalHistory', VcsLocalHistory);
  AIo.Number('VcsLocalHistoryDays', VcsLocalHistoryDays);
  AIo.Number('VcsLocalHistoryMaxMB', VcsLocalHistoryMaxMB);
  AIo.Text('VcsLocalHistoryExclude', VcsLocalHistoryExclude);
end;

end.
