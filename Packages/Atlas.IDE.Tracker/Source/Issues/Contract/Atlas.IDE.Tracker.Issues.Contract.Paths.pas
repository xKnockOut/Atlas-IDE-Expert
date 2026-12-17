/// <summary>Vorschläge für die Ordner einer Projektzuordnung als Daten zwischen Steuerung und Dialog, ohne
/// VCL.</summary>
/// <remarks>
/// Vorschläge für die Ordner einer Projektzuordnung (#1926) als Daten zwischen Steuerung und Dialog, ohne VCL.
/// </remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Paths;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Warum ein Ordner vorgeschlagen wird.</summary>
  TAtlasTrackerPathReason = (Project, External, Submodule, Group, Remote, Worktree);
{$SCOPEDENUMS OFF}

  /// <summary>Ein Fund für die Liste im Dialog.</summary>
  TAtlasTrackerPathSuggestion = record
    /// <summary>Wurzel der Arbeitskopie, ohne „\“ am Ende.</summary>
    Folder: string;
    /// <summary>"git" bzw. "svn".</summary>
    Kind: string;
    Reason: TAtlasTrackerPathReason;
    /// <summary>Was den Fund belegt: Name der .groupproj, Ordner mit svn:externals bzw. die origin-Adresse.
    /// </summary>
    Detail: string;
    /// <summary>Vorbelegung des Hakens: sicher zugehörig (Projekt, External, Submodul, origin) ja, sonst nein.
    /// </summary>
    Checked: Boolean;
  end;

implementation

end.
