/// <summary>Einstellungen zum Anlegen von Branches, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.VersionControl.Branching.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Anlegen von Branches.</summary>
  TAtlasBranchingValues = record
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
  end;

  /// <summary>Zugang zu TAtlasBranchingValues.</summary>
  TAtlasBranchingSettings = class(TAtlasModuleSettings<TAtlasBranchingValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasBranchingValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasBranchingValues); override;
  end;

implementation

uses
  System.StrUtils,
  System.SysUtils;

const
  /// <summary>Vorgaben von vcs.branch.svn.* (#1290); wie TAtlasVcsSvnBranchOptions.Default.</summary>
  cDefaultVcsBranchSvnLocation = '{projektwurzel}/branches/{name}';
  /// <summary>Vorgabe für vcs.branch.svn.checkoutFolder.</summary>
  cDefaultVcsBranchSvnCheckoutFolder = '..\{projekt}-{kennung}';
  /// <summary>Vorgabe für vcs.branch.svn.message.</summary>
  cDefaultVcsBranchSvnMessage = '{kennung} Branch für {titel}'; // german-ok: Vorgabe der Einstellung
  /// <summary>Vorgabe für vcs.branch.git.worktreeFolder (#1289); wie
  /// TAtlasVcsGitBranchOptions.cDefaultWorktreeFolder.</summary>
  cDefaultVcsWorktreeFolder = '..\{repo}-{kennung}';

{ TAtlasBranchingSettings }

class procedure TAtlasBranchingSettings.Exchange(var AValues: TAtlasBranchingValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Text('VcsBranchSvnLocation', AValues.VcsBranchSvnLocation);
  AIo.Text('VcsBranchSvnSource', AValues.VcsBranchSvnSource);
  AIo.Text('VcsBranchSvnAfter', AValues.VcsBranchSvnAfter);
  AIo.Text('VcsBranchSvnCheckoutFolder', AValues.VcsBranchSvnCheckoutFolder);
  AIo.Text('VcsBranchSvnMessage', AValues.VcsBranchSvnMessage);
  AIo.Text('VcsExternalsOnBranch', AValues.VcsExternalsOnBranch);
  AIo.Text('VcsExternalsSuggestBranch', AValues.VcsExternalsSuggestBranch);
  AIo.Text('VcsExternalsRules', AValues.VcsExternalsRules);
  AIo.Text('VcsBranchGitPush', AValues.VcsBranchGitPush);
  AIo.Text('VcsBranchGitUncommitted', AValues.VcsBranchGitUncommitted);
  AIo.Flag('VcsBranchGitWorktree', AValues.VcsBranchGitWorktree);
  AIo.Text('VcsBranchGitWorktreeFolder', AValues.VcsBranchGitWorktreeFolder);
end;

class procedure TAtlasBranchingSettings.Normalize(var AValues: TAtlasBranchingValues);
begin
  // Ort beginnt mit {projektwurzel} oder ^/ (#1290); sonst die Vorgabe.
  AValues.VcsBranchSvnLocation := Trim(AValues.VcsBranchSvnLocation);
  if not (StartsText('{projektwurzel}', AValues.VcsBranchSvnLocation) or
    StartsStr('^/', AValues.VcsBranchSvnLocation)) then
  begin
    AValues.VcsBranchSvnLocation := cDefaultVcsBranchSvnLocation;
  end;
  AValues.VcsBranchSvnSource := Choice(AValues.VcsBranchSvnSource, ['head', 'workingCopy']);
  AValues.VcsBranchSvnAfter := Choice(AValues.VcsBranchSvnAfter, ['switch', 'checkout', 'none']);
  AValues.VcsBranchSvnCheckoutFolder := Trim(AValues.VcsBranchSvnCheckoutFolder);
  if AValues.VcsBranchSvnCheckoutFolder = '' then
  begin
    AValues.VcsBranchSvnCheckoutFolder := cDefaultVcsBranchSvnCheckoutFolder;
  end;
  AValues.VcsBranchSvnMessage := NormalizedIssuesText(AValues.VcsBranchSvnMessage, True);
  if AValues.VcsBranchSvnMessage = '' then
  begin
    AValues.VcsBranchSvnMessage := cDefaultVcsBranchSvnMessage;
  end;
  AValues.VcsExternalsOnBranch := Choice(AValues.VcsExternalsOnBranch, ['pin', 'keep', 'ask']);
  AValues.VcsExternalsSuggestBranch := Choice(AValues.VcsExternalsSuggestBranch, ['modified', 'never', 'always']);
  AValues.VcsExternalsRules := Trim(AValues.VcsExternalsRules);
  if AValues.VcsExternalsRules = '' then
  begin
    AValues.VcsExternalsRules := '[]';
  end;
  AValues.VcsBranchGitPush := Choice(LowerCase(Trim(AValues.VcsBranchGitPush)), ['later', 'now']);
  AValues.VcsBranchGitUncommitted := Choice(LowerCase(Trim(AValues.VcsBranchGitUncommitted)), ['carry', 'stash',
    'ask']);
  AValues.VcsBranchGitWorktreeFolder := Trim(AValues.VcsBranchGitWorktreeFolder);
  if AValues.VcsBranchGitWorktreeFolder = '' then
  begin
    AValues.VcsBranchGitWorktreeFolder := cDefaultVcsWorktreeFolder;
  end;
end;

end.
