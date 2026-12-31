/// <summary>Bedingungen der Erinnerungen an Notizen mit ihrem Text.</summary>
/// <remarks>
/// Erfüllt IAtlasNoteConditions (#2553): Atlas.IDE.Bookmarks.Shell.NoteChecks fragt Tracker und Versionsverwaltung und
/// übersetzt deren Antworten hier. Ohne Zustand, darf in jedem Thread laufen.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Providers.NoteConditions;

interface

uses
  Atlas.IDE.Base.Foundation.IssueWork,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Contract.Services;

type
  /// <summary>Bedingungen aus den Antworten von Tracker und Versionsverwaltung.</summary>
  TAtlasNoteConditions = class(TInterfacedObject, IAtlasNoteConditions)
  public
    /// <inheritdoc/>
    function NoTracker: TAtlasNoteCheckResult;
    /// <inheritdoc/>
    function Issue(AStatus: TAtlasIssueWorkStatus): TAtlasNoteCheckResult;
    /// <inheritdoc/>
    function Failed: TAtlasNoteCheckResult;
    /// <inheritdoc/>
    function Merged(const ABranch: string; AGit, AFound: Boolean; AAhead: Integer): TAtlasNoteCheckResult;
  end;

implementation

uses
  Atlas.IDE.Bookmarks.Marks.Internals.NoteRemind,
  Atlas.IDE.Bookmarks.Marks.Internals.Texts;

{ TAtlasNoteConditions }

function TAtlasNoteConditions.NoTracker: TAtlasNoteCheckResult;
begin
  Result := TAtlasNoteCheckResult.Make(TAtlasNoteCheck.Missing,
    TAtlasMarksTexts.Text(TAtlasMarksTextId.RemindNoTracker));
end;

function TAtlasNoteConditions.Issue(AStatus: TAtlasIssueWorkStatus): TAtlasNoteCheckResult;
begin
  Result := TAtlasNoteReminds.IssueCheck(AStatus);
end;

function TAtlasNoteConditions.Failed: TAtlasNoteCheckResult;
begin
  Result := TAtlasNoteCheckResult.Make(TAtlasNoteCheck.Unknown,
    TAtlasMarksTexts.Text(TAtlasMarksTextId.RemindFailed));
end;

function TAtlasNoteConditions.Merged(const ABranch: string; AGit, AFound: Boolean;
  AAhead: Integer): TAtlasNoteCheckResult;
begin
  Result := TAtlasNoteReminds.MergedCheck(ABranch, AGit, AFound, AAhead);
end;

end.
