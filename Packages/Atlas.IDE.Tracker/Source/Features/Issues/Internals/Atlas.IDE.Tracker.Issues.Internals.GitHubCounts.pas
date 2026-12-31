/// <summary>Issues bei GitHub zählen, ohne sie zu laden (#2440).</summary>
/// <remarks>
/// Die Suche GET /search/issues liefert neben den Treffern total_count; eine
/// Seite mit einem Eintrag reicht für die Zahl. Nennungen einer Unit kommen
/// mit den Kennungen in derselben Antwort. GitHub erlaubt nur wenige
/// Suchanfragen je Minute; wie oft gezählt wird, begrenzt der Aufrufer.
/// </remarks>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubCounts;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Counts;

type
  /// <summary>Zählt Issues eines Repositorys.</summary>
  TAtlasGitHubCounts = class
  public
    /// <summary>Siehe IAtlasTrackerIssueCounts.MentionText.</summary>
    class function MentionText(const AText: string): string; static;
    /// <summary>Suche nach offenen Issues, die AText wörtlich enthalten, mit AMax Einträgen; '' ohne Text oder
    /// Repository.</summary>
    class function MentionUrl(const ATarget: TAtlasTrackerTarget; const AText: string; AMax: Integer): string; static;
    /// <summary>Siehe IAtlasTrackerIssueCounts.CountIssues.</summary>
    class function CountIssues(const ACall: TAtlasTrackerCall; out ACount: Integer;
      out AError: TAtlasCiFetchError): Boolean; static;
    /// <summary>Siehe IAtlasTrackerIssueCounts.CountMentions.</summary>
    class function CountMentions(const ACall: TAtlasTrackerCall; const AText: string; AMaxKeys: Integer;
      out ACount: TAtlasMentionCount; out AError: TAtlasCiFetchError): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Math,
  Atlas.Text.Json,
  Atlas.IDE.Tracker.Issues.Internals.GitHubApi;

const
  /// <summary>Suche nach offenen Issues mit genau diesem Text.</summary>
  cOpenWithText = 'state:open "%s"';

/// <summary>Zahl und Kennungen aus der Antwort AText; False ohne total_count.</summary>
function ReadAnswer(const AText: string; out ACount: TAtlasMentionCount): Boolean;
var
  mRoot, mItem: TJSONObject;
  mNumber: Integer;
begin
  ACount := TAtlasMentionCount.Create(cAtlasCountUnknown, nil);
  mRoot := TJsonRead.ParseObjectOrEmpty(AText);
  try
    ACount.Count := TJsonRead.IntOr(mRoot, 'total_count', cAtlasCountUnknown);
    Result := ACount.Count >= 0;
    for mItem in TJsonRead.Objects(mRoot, 'items') do
    begin
      mNumber := TJsonRead.Int(mItem, 'number');
      if mNumber > 0 then
      begin
        ACount.Keys := ACount.Keys + ['#' + IntToStr(mNumber)];
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

/// <summary>Fragt die Suche AUrl; False mit AError ohne Adresse, Anmeldung oder lesbare Antwort.</summary>
function Ask(const ACall: TAtlasTrackerCall; const AUrl: string; out ACount: TAtlasMentionCount;
  out AError: TAtlasCiFetchError): Boolean;
var
  mText: string;
begin
  ACount := TAtlasMentionCount.Create(cAtlasCountUnknown, nil);
  if (ACall.Transport = nil) or (AUrl = '') then
  begin
    AError := TAtlasCiFetchError.NotConfigured;
    Exit(False);
  end;
  Result := TAtlasGitHubApi.GetText(ACall.Transport, AUrl, ACall.TimeoutMs, mText, AError);
  if Result and not ReadAnswer(mText, ACount) then
  begin
    AError := TAtlasCiFetchError.Invalid;
    Result := False;
  end;
end;

{ TAtlasGitHubCounts }

class function TAtlasGitHubCounts.MentionText(const AText: string): string;
begin
  Result := Trim(AText.Replace('"', ' '));
  if Result <> '' then
  begin
    Result := Format(cOpenWithText, [Result]);
  end;
end;

class function TAtlasGitHubCounts.MentionUrl(const ATarget: TAtlasTrackerTarget; const AText: string;
  AMax: Integer): string;
var
  mText: string;
begin
  Result := '';
  mText := MentionText(AText);
  if mText <> '' then
  begin
    Result := TAtlasGitHubApi.TextSearchUrl(ATarget, mText, AMax);
  end;
end;

class function TAtlasGitHubCounts.CountIssues(const ACall: TAtlasTrackerCall; out ACount: Integer;
  out AError: TAtlasCiFetchError): Boolean;
var
  mAnswer: TAtlasMentionCount;
begin
  Result := Ask(ACall, TAtlasGitHubApi.SearchUrl(ACall.Target, 1), mAnswer, AError);
  ACount := mAnswer.Count;
end;

class function TAtlasGitHubCounts.CountMentions(const ACall: TAtlasTrackerCall; const AText: string;
  AMaxKeys: Integer; out ACount: TAtlasMentionCount; out AError: TAtlasCiFetchError): Boolean;
begin
  Result := Ask(ACall, MentionUrl(ACall.Target, AText, AMaxKeys), ACount, AError);
  SetLength(ACount.Keys, Min(Length(ACount.Keys), Max(0, AMaxKeys)));
end;

end.
