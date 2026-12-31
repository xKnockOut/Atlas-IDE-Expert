/// <summary>Was die Kennungen im Editor und die Zeilenhistorie von „Meine Issues“ brauchen: Tracker, Erkennung,
/// Kurzabfragen, Aktionen und das Ergebnisfenster.</summary>
/// <remarks>Eigene Unit neben Atlas.IDE.Tracker.Issues.Hosting.CodeLinks, damit die Zeilenhistorie
/// (…Hosting.BlameLinks, …Hosting.BlameScope) und die Shell nicht den ganzen Editorteil einbinden. Die Shell füllt
/// den Record (Atlas.IDE.Tracker.Shell.CodeLinkHooks).</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.CodeLinkHooks;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Results.Model,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CodeLinks,
  Atlas.IDE.Tracker.Issues.Contract.CommitPulls,
  Atlas.IDE.Tracker.Issues.Contract.Blame,
  Atlas.IDE.Tracker.Issues.Contract.Mentions;

type
  /// <summary>Tracker des aktiven Projekts; False ohne.</summary>
  TAtlasCodeLinksTargetHook = reference to function(out ATarget: TAtlasTrackerTarget): Boolean;
  /// <summary>Handlung zum Issue AKey des Trackers ATarget.</summary>
  TAtlasCodeLinksIssueHook = reference to procedure(const ATarget: TAtlasTrackerTarget; const AKey: string);

  /// <summary>Zeile AId der Ergebnisliste AList angeklickt bzw. doppelt angeklickt.</summary>
  TAtlasCodeLinksListAction = reference to procedure(AList, AId: Integer);
  /// <summary>Liste AList mit Titel und Issues im Ergebnisfenster zeigen.</summary>
  TAtlasCodeLinksShowIssues = reference to procedure(const ATitle: string; AList: Integer;
    const AIssues: TArray<TAtlasResultIssue>);
  /// <summary>Text der Zeile AId in der Liste AList ersetzen.</summary>
  TAtlasCodeLinksIssueText = reference to procedure(AList, AId: Integer; const AText: string);
  /// <summary>Klick und Doppelklick der Issue-Liste anmelden; nil löst.</summary>
  TAtlasCodeLinksIssueActions = reference to procedure(const AOpen, ACommit: TAtlasCodeLinksListAction);

  /// <summary>Was die Kennungen von „Meine Issues“ brauchen; die Komposition setzt es (kein Zyklus
  /// Tracker ↔ Welcome).</summary>
  TAtlasCodeLinksHooks = record
    Target: TAtlasCodeLinksTargetHook;
    /// <summary>issues.commitPattern.</summary>
    CommitPattern: TFunc<string>;
    /// <summary>Erkennung der Kennungen; nil = keine Erkennung.</summary>
    Rules: IAtlasCodeLinkRules;
    /// <summary>Auswertung der Zeilenhistorie; nil = keine Issues in der Zeilenhistorie.</summary>
    BlameRules: IAtlasBlameRules;
    /// <summary>Kurzabfrage (Zwischenspeicher der Vorschau, Abfrage im Hintergrund); liefert nil ohne.</summary>
    Lookups: TFunc<IAtlasIssueLookups>;
    /// <summary>Pull Requests zu einem Commit (#2588); liefert nil mit issues.blame.pullRequests = aus.</summary>
    CommitPulls: TFunc<IAtlasCommitPulls>;
    /// <summary>issues.preview an: Strg+Klick öffnet die Vorschau (sonst den Browser).</summary>
    PreviewActive: TFunc<Boolean>;
    /// <summary>Vorschau bzw. Browser (issues.preview).</summary>
    Show: TAtlasCodeLinksIssueHook;
    Browse: TAtlasCodeLinksIssueHook;
    /// <summary>„Beginnen“ wie in „Meine Issues“.</summary>
    Start: TAtlasCodeLinksIssueHook;
    CanStart: TFunc<Boolean>;
    /// <summary>Änderungsmarken im Editor (Zeilenhistorie, #1905); liefert nil ohne.</summary>
    LineChanges: TFunc<IAtlasLineChanges>;
    /// <summary>Ergebnisfenster für „Issues zu dieser Methode“ (#1275); nil = ohne Fenster.</summary>
    ShowIssues: TAtlasCodeLinksShowIssues;
    SetIssueText: TAtlasCodeLinksIssueText;
    IssueActions: TAtlasCodeLinksIssueActions;
    /// <summary>Offene Issues, die eine Unit nennen (#2139); liefert nil, wenn die Funktion aus ist.</summary>
    Mentions: TFunc<IAtlasIssueMentions>;
  end;

implementation

end.
