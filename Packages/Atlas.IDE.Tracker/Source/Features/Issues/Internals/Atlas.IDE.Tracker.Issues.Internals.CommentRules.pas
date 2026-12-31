/// <summary>Regeln der Kommentarfelder für das Feature.</summary>
/// <remarks>
/// Reicht an den Kommentar-Editor weiter (TAtlasCommentEditing, TAtlasCommentSnippets); die Dialoge kennen nur den
/// Vertrag. Für die Shell gibt es sie als Atlas.IDE.Tracker.Issues.Providers.CommentRules.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.CommentRules;

interface

uses
  System.Classes,
  Atlas.Plugin.Markdown.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist,
  Atlas.IDE.Tracker.Issues.Contract.CommentRules;

type
  /// <summary>Entscheidungen des Kommentarfelds (IAtlasCommentRules) über TAtlasCommentEditing,
  /// TAtlasCommentSnippets, das Markdown und die Tasten (TAtlasCommentKeyPlan).</summary>
  TAtlasCommentRules = class(TInterfacedObject, IAtlasCommentRules)
  public
    /// <inheritdoc/>
    function Trigger(const AText: string; ACaret: Integer; const ATarget: TAtlasTrackerTarget): TAtlasCommentTrigger;
    /// <inheritdoc/>
    function Replace(const AText: string; const ATrigger: TAtlasCommentTrigger; const AValue: string;
      out ACaret: Integer): string;
    /// <inheritdoc/>
    function Insert(const AText: string; ASelStart, ASelLength: Integer; const AValue: string;
      out ACaret: Integer): string;
    /// <inheritdoc/>
    function WithDraft(const AText, ADraft: string): string;
    /// <inheritdoc/>
    function ToggleInline(const AText: string; ASelStart, ASelLength: Integer; const AMarker: string;
      out AStart, ALength: Integer): string;
    /// <inheritdoc/>
    function CodeBlock(const AText: string; ASelStart, ASelLength: Integer; out AStart, ALength: Integer): string;
    /// <inheritdoc/>
    function MentionText(const AUser: TAtlasTrackerUser): string;
    /// <inheritdoc/>
    function UserRow(const AUser: TAtlasTrackerUser): string;
    /// <inheritdoc/>
    function IssueRow(const AIssue: TAtlasTrackerIssue): string;
    /// <inheritdoc/>
    function Expand(const AText: string; const AValues: TAtlasCommentValues): string;
    /// <inheritdoc/>
    function Segments(const AText: string): TArray<TAtlasMarkdownSegment>;
    /// <inheritdoc/>
    function KeyAction(AKey: Word; AShift: TShiftState; AEnhanced, AListShown: Boolean): TAtlasCommentKey;
    /// <inheritdoc/>
    function KeySwallows(AAction: TAtlasCommentKey): Boolean;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.CommentEditor,
  Atlas.Plugin.Markdown.Doc,
  Atlas.IDE.Tracker.Issues.Internals.HandoffPlan,
  Atlas.IDE.Tracker.Issues.Internals.CommentKeyPlan;

{ TAtlasCommentRules }

function TAtlasCommentRules.Trigger(const AText: string; ACaret: Integer;
  const ATarget: TAtlasTrackerTarget): TAtlasCommentTrigger;
begin
  Result := TAtlasCommentEditing.Trigger(AText, ACaret, ATarget);
end;

function TAtlasCommentRules.Replace(const AText: string; const ATrigger: TAtlasCommentTrigger; const AValue: string;
  out ACaret: Integer): string;
begin
  Result := TAtlasCommentEditing.Replace(AText, ATrigger, AValue, ACaret);
end;

function TAtlasCommentRules.Insert(const AText: string; ASelStart, ASelLength: Integer; const AValue: string;
  out ACaret: Integer): string;
begin
  Result := TAtlasCommentEditing.Insert(AText, ASelStart, ASelLength, AValue, ACaret);
end;

function TAtlasCommentRules.WithDraft(const AText, ADraft: string): string;
begin
  Result := TAtlasHandoffPlan.WithDraft(AText, ADraft);
end;

function TAtlasCommentRules.ToggleInline(const AText: string; ASelStart, ASelLength: Integer; const AMarker: string;
  out AStart, ALength: Integer): string;
begin
  Result := TAtlasCommentEditing.ToggleInline(AText, ASelStart, ASelLength, AMarker, AStart, ALength);
end;

function TAtlasCommentRules.CodeBlock(const AText: string; ASelStart, ASelLength: Integer;
  out AStart, ALength: Integer): string;
begin
  Result := TAtlasCommentEditing.CodeBlock(AText, ASelStart, ASelLength, AStart, ALength);
end;

function TAtlasCommentRules.MentionText(const AUser: TAtlasTrackerUser): string;
begin
  Result := TAtlasCommentEditing.MentionText(AUser);
end;

function TAtlasCommentRules.UserRow(const AUser: TAtlasTrackerUser): string;
begin
  Result := TAtlasCommentEditing.UserRow(AUser);
end;

function TAtlasCommentRules.IssueRow(const AIssue: TAtlasTrackerIssue): string;
begin
  Result := TAtlasCommentEditing.IssueRow(AIssue);
end;

function TAtlasCommentRules.Expand(const AText: string; const AValues: TAtlasCommentValues): string;
begin
  Result := TAtlasCommentSnippets.Expand(AText, AValues);
end;

function TAtlasCommentRules.Segments(const AText: string): TArray<TAtlasMarkdownSegment>;
begin
  Result := TAtlasMarkdown.Segments(AText);
end;

function TAtlasCommentRules.KeyAction(AKey: Word; AShift: TShiftState; AEnhanced, AListShown: Boolean):
  TAtlasCommentKey;
begin
  Result := TAtlasCommentKeyPlan.Action(AKey, AShift, AEnhanced, AListShown);
end;

function TAtlasCommentRules.KeySwallows(AAction: TAtlasCommentKey): Boolean;
begin
  Result := TAtlasCommentKeyPlan.Swallows(AAction);
end;

end.
