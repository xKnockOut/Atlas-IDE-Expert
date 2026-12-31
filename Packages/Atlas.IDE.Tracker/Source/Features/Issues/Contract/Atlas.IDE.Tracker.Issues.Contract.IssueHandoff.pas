/// <summary>Was der Vertrag „Notiz an ein Issue weitergeben“ (Base) vom Tracker braucht.</summary>
/// <remarks>
/// Notiz an ein Issue weitergeben (#3336): was der Vertrag Atlas.IDE.Base.Foundation.IssueHandoff vom Tracker braucht.
/// Umgesetzt in Atlas.IDE.Tracker.Issues.Internals.IssueHandoff, für Base erfüllt von
/// Atlas.IDE.Tracker.Adapters.IssueHandoff.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.IssueHandoff;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.IssueHandoff;

type
  /// <summary>Übergabe von Notizen, wie das Feature Issues sie anbietet.</summary>
  IAtlasTrackerIssueHandoff = interface
    ['{872F0532-8B27-4D4D-8418-14934851AABD}']
    /// <summary>Ein neues Issue ist für AProject möglich.</summary>
    function CanCreate(const AProject: string): Boolean;
    /// <summary>Ein Kommentar im Issue-Fenster ist für AProject möglich.</summary>
    function CanComment(const AProject: string): Boolean;
    /// <summary>Dialog „Issue anlegen“ mit ANote; ACreated nach dem Anlegen.</summary>
    procedure CreateIssue(const ANote: TAtlasIssueHandoffNote; const ACreated: TProc);
    /// <summary>Bekannte Issues des Trackers von AProject, ohne Netz.</summary>
    function KnownIssues(const AProject: string): TArray<TAtlasIssueHandoffIssue>;
    /// <summary>Issue AKey (leer: fragen) mit ANote als Kommentarentwurf zeigen; ASent nach dem Senden.</summary>
    procedure CommentIssue(const AKey: string; const ANote: TAtlasIssueHandoffNote; const ASent: TProc);
    /// <summary>Rückmeldungen vergessen.</summary>
    procedure Forget;
  end;

implementation

end.
