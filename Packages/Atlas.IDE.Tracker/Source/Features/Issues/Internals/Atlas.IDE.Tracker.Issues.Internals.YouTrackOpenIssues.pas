/// <summary>Offene Issues eines YouTrack-Projekts samt Beschreibung und Kommentaren.</summary>
/// <remarks>
/// Abruf für die Issue-Nennungen im Code (#2139): GET &lt;url&gt;/api/issues?query=
/// project: &lt;Kürzel&gt; #Unresolved&amp;fields=idReadable,summary,description, auf
/// Wunsch mit comments(text,deleted), seitenweise über $skip und $top.
/// Rechte: Leserecht auf die Issues; verborgene fehlen ohne Meldung.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackOpenIssues;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Mentions;

type
  /// <summary>Liest die offenen Issues von YouTrack.</summary>
  TAtlasYouTrackOpenIssues = class
  public
    /// <summary>Adresse der Seite ab ASkip, mit AComments samt Kommentaren; '' ohne Server oder Projekt.</summary>
    class function PageUrl(const ATarget: TAtlasTrackerTarget; ASkip: Integer; AComments: Boolean): string; static;
    /// <summary>Siehe IAtlasTrackerOpenIssues.OpenIssues.</summary>
    class function Load(const ACall: TAtlasTrackerCall; AMax: Integer; AComments: Boolean;
      out AIssues: TArray<TAtlasIssueText>; out AError: TAtlasCiFetchError): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Diagnostics,
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Text.Uris,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackFlow,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackJson,
  Atlas.IDE.Tracker.Issues.Internals.IssuePages;

const
  /// <summary>Felder je Issue.</summary>
  cFields = 'idReadable,summary,description';
  /// <summary>Zusatz für Kommentare.</summary>
  cCommentFields = ',comments(text,deleted)';
  /// <summary>Suchzusatz „nicht erledigt“ (Abfragesprache, in jeder Oberflächensprache gültig).</summary>
  cUnresolved = ' #Unresolved';

/// <summary>Texte der nicht gelöschten Kommentare von AItem.</summary>
function CommentsOf(AItem: TJSONObject): TArray<string>;
var
  mComment: TJSONObject;
begin
  Result := nil;
  for mComment in TJsonRead.Objects(AItem, 'comments') do
  begin
    if not TJsonRead.Flag(mComment, 'deleted') then
    begin
      Result := Result + [TJsonRead.Text(mComment, 'text')];
    end;
  end;
end;

/// <summary>Nimmt die Issues einer Seite in AIssues auf; False bei erreichter Höchstzahl AMax.</summary>
function TakeIssues(AItems: TJSONArray; AIssues: TList<TAtlasIssueText>; AMax: Integer): Boolean;
var
  mValue: TJSONValue;
  mItem: TJSONObject;
  mIssue: TAtlasIssueText;
begin
  for mValue in AItems do
  begin
    mItem := TJsonRead.AsObject(mValue);
    if (mItem = nil) or (AIssues.Count >= AMax) or
      not TAtlasYouTrackJson.ValidKey(TJsonRead.TrimmedText(mItem, 'idReadable')) then
    begin
      Continue;
    end;
    mIssue := TAtlasIssueText.Create(TJsonRead.TrimmedText(mItem, 'idReadable'), TJsonRead.Text(mItem, 'summary'),
      TJsonRead.Text(mItem, 'description'));
    mIssue.Comments := CommentsOf(mItem);
    AIssues.Add(mIssue);
  end;
  Result := AIssues.Count < AMax;
end;

{ TAtlasYouTrackOpenIssues }

class function TAtlasYouTrackOpenIssues.PageUrl(const ATarget: TAtlasTrackerTarget; ASkip: Integer;
  AComments: Boolean): string;
var
  mQuery, mFields: string;
begin
  Result := '';
  mQuery := TAtlasYouTrackFlow.ProjectQuery(ATarget);
  if (ATarget.Server = '') or (mQuery = '') then
  begin
    Exit;
  end;
  mFields := cFields;
  if AComments then
  begin
    mFields := mFields + cCommentFields;
  end;
  Result := ATarget.Url + '/api/issues?query=' + TTextUris.PercentEncode(mQuery + cUnresolved) + '&fields=' +
    TTextUris.PercentEncode(mFields) + '&$skip=' + IntToStr(ASkip) + '&$top=' + IntToStr(TAtlasIssuePages.cPageSize);
end;

class function TAtlasYouTrackOpenIssues.Load(const ACall: TAtlasTrackerCall; AMax: Integer; AComments: Boolean;
  out AIssues: TArray<TAtlasIssueText>; out AError: TAtlasCiFetchError): Boolean;
var
  mTarget: TAtlasTrackerTarget;
  mIssues: TList<TAtlasIssueText>;
begin
  AIssues := nil;
  mTarget := ACall.Target;
  if (ACall.Transport = nil) or (PageUrl(mTarget, 0, AComments) = '') then
  begin
    AError := TAtlasCiFetchError.NotConfigured;
    Exit(False);
  end;
  mIssues := TList<TAtlasIssueText>.Create;
  try
    Result := TAtlasIssuePages.Read(ACall, TStopwatch.StartNew, MaxInt,
      function(APage: Integer): string
      begin
        Result := PageUrl(mTarget, APage * TAtlasIssuePages.cPageSize, AComments);
      end,
      function(AItems: TJSONArray): Boolean
      begin
        Result := TakeIssues(AItems, mIssues, AMax);
      end, AError);
    if Result then
    begin
      AIssues := mIssues.ToArray;
    end;
  finally
    mIssues.Free;
  end;
end;

end.
