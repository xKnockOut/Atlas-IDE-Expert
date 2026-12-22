/// <summary>Fälschung für den Entwurf eines Kommentarfelds (IAtlasCommentAssist).</summary>
/// <remarks>Merkt sich nur Entwurf und Löschungen; Vorschläge gibt es keine. Für Dialoge mit Kommentarfeld, bei denen
/// zählt, ob der Entwurf nach dem Schließen noch da ist (#2437).</remarks>
unit Atlas.Tests.CommentDraftFake;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist;

type
  /// <summary>Hilfen eines Kommentarfelds, die nur den Entwurf führen.</summary>
  TAtlasCommentDraftFake = class(TInterfacedObject, IAtlasCommentAssist)
  strict private
    /// <summary>Gespeicherter Entwurf; '' = keiner.</summary>
    FDraft: string;
    /// <summary>So oft wurde der Entwurf gelöscht.</summary>
    FDeleted: Integer;
  public
    /// <inheritdoc/>
    function Target: TAtlasTrackerTarget;
    /// <inheritdoc/>
    function Snippets: TArray<TAtlasCommentSnippet>;
    /// <inheritdoc/>
    procedure FindUsers(const AText: string; const ADone: TAtlasCommentUsersDone);
    /// <inheritdoc/>
    procedure FindIssues(const AQuery: TAtlasIssueSearchQuery; const ADone: TAtlasCommentIssuesDone);
    /// <inheritdoc/>
    procedure Values(const ADone: TAtlasCommentValuesDone);
    /// <inheritdoc/>
    procedure Cancel;
    /// <inheritdoc/>
    function LoadDraft(out AText: string; out ASaved: TDateTime): Boolean;
    /// <inheritdoc/>
    procedure SaveDraft(const AText: string);
    /// <inheritdoc/>
    procedure DeleteDraft;
    /// <summary>Gespeicherter Entwurf; '' = keiner.</summary>
    property Draft: string read FDraft;
    /// <summary>So oft wurde der Entwurf gelöscht.</summary>
    property Deleted: Integer read FDeleted;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasCommentDraftFake }

function TAtlasCommentDraftFake.Target: TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create('youtrack', 'https://yt.firma.de', 'ATL', '');
end;

function TAtlasCommentDraftFake.Snippets: TArray<TAtlasCommentSnippet>;
begin
  Result := nil;
end;

procedure TAtlasCommentDraftFake.FindUsers(const AText: string; const ADone: TAtlasCommentUsersDone);
begin
end;

procedure TAtlasCommentDraftFake.FindIssues(const AQuery: TAtlasIssueSearchQuery;
  const ADone: TAtlasCommentIssuesDone);
begin
end;

procedure TAtlasCommentDraftFake.Values(const ADone: TAtlasCommentValuesDone);
begin
end;

procedure TAtlasCommentDraftFake.Cancel;
begin
end;

function TAtlasCommentDraftFake.LoadDraft(out AText: string; out ASaved: TDateTime): Boolean;
begin
  AText := FDraft;
  ASaved := EncodeDate(2026, 10, 28);
  Result := FDraft <> '';
end;

procedure TAtlasCommentDraftFake.SaveDraft(const AText: string);
begin
  FDraft := AText;
end;

procedure TAtlasCommentDraftFake.DeleteDraft;
begin
  FDraft := '';
  Inc(FDeleted);
end;

end.
