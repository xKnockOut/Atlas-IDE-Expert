/// <summary>Issue-Kennungen in Beschreibung und Kommentaren als Links mit Zustand (#2645), ohne VCL und Netz.</summary>
/// <remarks>
/// Issue-Kennungen im Text des Fensters „Atlas-Issue“ (#2645), ohne VCL, Open Tools API und Netz:
/// - dieselbe Erkennung wie im Code (TAtlasCodeLinks, #1265): „#42“, „owner/repo#42“, „ATL-12“; nur im Fließtext,
///   nie in Codeblöcken, Code im Fließtext und vorhandenen Links;
/// - Zuordnung zum Tracker (TAtlasIssueTextScope): „#42“ gilt immer dem Repository des gezeigten Issues;
///   „owner/repo#42“ dem eigenen Repository, sonst dem Tracker-Projekt mit diesem Repository, sonst demselben
///   GitHub-Server; „ATL-12“ dem YouTrack, dessen Projekt das Kürzel trägt (eigenes zuerst). Ein Kürzel ohne
///   Tracker-Projekt bleibt Text, sonst träfe es „UTF-8“;
/// - Linked teilt die Läufe der Doku: Kennung als Link mit dem Ziel „atlas-issue:Kennung“, dahinter der Zustand in
///   Klammern, wenn er bekannt ist. Resolve findet zum Ziel wieder Tracker und Kennung;
/// - MovedTo findet nach einem Projektwechsel (#2434) den Tracker zur neuen Kennung.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.TextLinks;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.Plugin.Markdown.Contract;

type
  /// <summary>Kennung im Text mit ihrem Tracker.</summary>
  TAtlasIssueTextLink = record
    /// <summary>Kennung in Target: „#42“ bzw. „ATL-12“.</summary>
    Key: string;
    /// <summary>Tracker der Kennung.</summary>
    Target: TAtlasTrackerTarget;
  end;

  /// <summary>Zustand zum Zeigen hinter ALink; '' = unbekannt.</summary>
  TAtlasIssueTextState = reference to function(const ALink: TAtlasIssueTextLink): string;

  /// <summary>Tracker, zu denen eine Kennung gehören kann.</summary>
  TAtlasIssueTextScope = record
    /// <summary>Tracker des gezeigten Issues.</summary>
    Home: TAtlasTrackerTarget;
    /// <summary>YouTrack: Kürzel in Home, auch das des gezeigten Issues (Home.Project darf dort fehlen); sonst ''.
    /// </summary>
    HomeProjects: string;
    /// <summary>Tracker-Projekte und Verbindungen aus den Einstellungen.</summary>
    Others: TArray<TAtlasTrackerTarget>;
    /// <summary>Gezeigtes Issue AKey in AHome mit den übrigen Trackern AOthers.</summary>
    class function Create(const AHome: TAtlasTrackerTarget; const AKey: string;
      const AOthers: TArray<TAtlasTrackerTarget>): TAtlasIssueTextScope; static;
  end;

  /// <summary>Kennungen im Text finden, verlinken und wieder auflösen.</summary>
  TAtlasIssueTextLinks = class
  public const
    /// <summary>Ziel eines Links auf eine Kennung, gefolgt von ihr wie im Text.</summary>
    cPrefix = 'atlas-issue:';
  public
    /// <summary>ASegments mit verlinkten Kennungen; AState liefert den Zustand dahinter (nil = ohne).</summary>
    class function Linked(const ASegments: TArray<TAtlasMarkdownSegment>; const AScope: TAtlasIssueTextScope;
      const AState: TAtlasIssueTextState): TArray<TAtlasMarkdownSegment>; static;
    /// <summary>Kennung und Tracker zum Ziel AUrl eines Links; False bei anderen Adressen und ohne Tracker.</summary>
    class function Resolve(const AUrl: string; const AScope: TAtlasIssueTextScope; out ALink: TAtlasIssueTextLink):
      Boolean; static;
    /// <summary>Ist AUrl das Ziel einer Kennung?</summary>
    class function IsIssue(const AUrl: string): Boolean; static;
    /// <summary>Verlinkte Kennungen in ASegments (aus Linked), jede einmal, in der Reihenfolge des Texts.</summary>
    class function LinksIn(const ASegments: TArray<TAtlasMarkdownSegment>; const AScope: TAtlasIssueTextScope):
      TArray<TAtlasIssueTextLink>; static;
    /// <summary>Tracker des Issues, das in AHome lag und nach einem Projektwechsel AKey heißt: AHome, wenn sein
    /// Projekt das Kürzel trägt (oder keins nennt), sonst das Tracker-Projekt aus AOthers dazu auf demselben Server,
    /// sonst AHome mit dem neuen Kürzel. Andere Anbieter als YouTrack behalten AHome.</summary>
    class function MovedTo(const AHome: TAtlasTrackerTarget; const AKey: string;
      const AOthers: TArray<TAtlasTrackerTarget>): TAtlasTrackerTarget; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Documentation.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CodeLinks,
  Atlas.IDE.Tracker.Issues.Internals.CodeLinks;

const
  cStateText = ' (%s)';

type
  /// <summary>Kennung im Text: Stelle und Ziel.</summary>
  TTextMatch = record
    /// <summary>Erstes Zeichen ab 0 und Länge.</summary>
    Start: Integer;
    Length: Integer;
    Link: TAtlasIssueTextLink;
  end;

function IsProvider(const ATarget: TAtlasTrackerTarget; const AProvider: string): Boolean;
begin
  Result := SameText(ATarget.Provider, AProvider);
end;

{ TAtlasIssueTextScope }

class function TAtlasIssueTextScope.Create(const AHome: TAtlasTrackerTarget; const AKey: string;
  const AOthers: TArray<TAtlasTrackerTarget>): TAtlasIssueTextScope;
var
  mDash: Integer;
begin
  Result.Home := AHome;
  Result.HomeProjects := '';
  Result.Others := AOthers;
  mDash := LastDelimiter('-', AKey);
  if IsProvider(AHome, TAtlasTrackerTarget.cYouTrack) and (mDash > 1) then
  begin
    Result.HomeProjects := AHome.Project + ' ' + Copy(AKey, 1, mDash - 1);
  end;
end;

/// <summary>Muster für GitHub: eigenes Repository, falls das gezeigte Issue dort liegt; Empty ohne GitHub.</summary>
function GitHubPattern(const AScope: TAtlasIssueTextScope): TAtlasIssueKeyPattern;
var
  mTarget: TAtlasTrackerTarget;
begin
  Result := TAtlasIssueKeyPattern.Empty;
  if IsProvider(AScope.Home, TAtlasTrackerTarget.cGitHub) then
  begin
    Exit(TAtlasCodeLinks.PatternFor(AScope.Home));
  end;
  for mTarget in AScope.Others do
  begin
    if IsProvider(mTarget, TAtlasTrackerTarget.cGitHub) then
    begin
      Result.Provider := TAtlasTrackerTarget.cGitHub;
    end;
  end;
end;

/// <summary>Kürzel in AProjects (Großbuchstaben).</summary>
function KeysOf(const AProjects: string): TArray<string>;
begin
  Result := TAtlasCodeLinks.PatternFor(TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cYouTrack, '', AProjects,
    '')).Projects;
end;

/// <summary>Muster für YouTrack: die Kürzel aller Tracker-Projekte; Empty ohne.</summary>
function YouTrackPattern(const AScope: TAtlasIssueTextScope): TAtlasIssueKeyPattern;
var
  mTarget: TAtlasTrackerTarget;
begin
  Result := TAtlasIssueKeyPattern.Empty;
  Result.Projects := KeysOf(AScope.HomeProjects);
  for mTarget in AScope.Others do
  begin
    if IsProvider(mTarget, TAtlasTrackerTarget.cYouTrack) then
    begin
      Result.Projects := Result.Projects + KeysOf(mTarget.Project);
    end;
  end;
  if Length(Result.Projects) > 0 then
  begin
    Result.Provider := TAtlasTrackerTarget.cYouTrack;
  end;
end;

/// <summary>Tracker zum Repository ARepository (klein) einer fremden GitHub-Kennung: das Tracker-Projekt dazu, sonst
/// derselbe bzw. der erste GitHub-Server mit diesem Repository.</summary>
function GitHubTarget(const AScope: TAtlasIssueTextScope; const ARepository: string): TAtlasTrackerTarget;
var
  mTarget: TAtlasTrackerTarget;
  mFound: Boolean;
begin
  Result := AScope.Home;
  mFound := IsProvider(AScope.Home, TAtlasTrackerTarget.cGitHub);
  for mTarget in AScope.Others do
  begin
    if IsProvider(mTarget, TAtlasTrackerTarget.cGitHub) then
    begin
      if SameText(Trim(mTarget.Project), ARepository) then
      begin
        Exit(mTarget);
      end;
      if not mFound then
      begin
        Result := mTarget;
        mFound := True;
      end;
    end;
  end;
  Result.Project := ARepository;
end;

/// <summary>Enthält AProjects das Kürzel der Kennung AKey?</summary>
function HasProject(const AProjects, AKey: string): Boolean;
var
  mProject, mWanted: string;
begin
  Result := False;
  mWanted := Copy(AKey, 1, LastDelimiter('-', AKey) - 1);
  for mProject in KeysOf(AProjects) do
  begin
    Result := Result or (mProject = mWanted);
  end;
end;

/// <summary>YouTrack-Tracker, dessen Projekte das Kürzel von AKey enthalten; das gezeigte Issue zuerst.</summary>
function YouTrackTarget(const AScope: TAtlasIssueTextScope; const AKey: string): TAtlasTrackerTarget;
var
  mTarget: TAtlasTrackerTarget;
begin
  Result := AScope.Home;
  if HasProject(AScope.HomeProjects, AKey) then
  begin
    Exit;
  end;
  for mTarget in AScope.Others do
  begin
    if IsProvider(mTarget, TAtlasTrackerTarget.cYouTrack) and HasProject(mTarget.Project, AKey) then
    begin
      Exit(mTarget);
    end;
  end;
end;

/// <summary>Treffer AMatch der Erkennung mit seinem Tracker.</summary>
function MatchOf(const AScope: TAtlasIssueTextScope; const AMatch: TAtlasIssueKeyMatch; AYouTrack: Boolean):
  TTextMatch;
begin
  Result.Start := AMatch.Character;
  Result.Length := AMatch.Length;
  Result.Link.Key := AMatch.IssueKey;
  Result.Link.Target := AScope.Home;
  if AYouTrack then
  begin
    Result.Link.Target := YouTrackTarget(AScope, AMatch.Key);
  end
  else if AMatch.Repository <> '' then
  begin
    Result.Link.Target := GitHubTarget(AScope, AMatch.Repository);
  end;
end;

/// <summary>AMatch nach Stelle in AMatches einordnen.</summary>
procedure InsertMatch(var AMatches: TArray<TTextMatch>; const AMatch: TTextMatch);
var
  mIndex: Integer;
begin
  mIndex := Length(AMatches);
  while (mIndex > 0) and (AMatches[mIndex - 1].Start > AMatch.Start) do
  begin
    Dec(mIndex);
  end;
  Insert(AMatch, AMatches, mIndex);
end;

/// <summary>Kennungen in AText mit ihrem Tracker, in der Reihenfolge des Texts. „#42“ zählt nur, wenn das gezeigte
/// Issue bei GitHub liegt.</summary>
function MatchesIn(const AText: string; const AScope: TAtlasIssueTextScope): TArray<TTextMatch>;
var
  mMatch: TAtlasIssueKeyMatch;
  mHomeIsGitHub: Boolean;
begin
  Result := nil;
  mHomeIsGitHub := IsProvider(AScope.Home, TAtlasTrackerTarget.cGitHub);
  for mMatch in TAtlasCodeLinks.FindKeys(GitHubPattern(AScope), AText) do
  begin
    if mHomeIsGitHub or (mMatch.Repository <> '') then
    begin
      InsertMatch(Result, MatchOf(AScope, mMatch, False));
    end;
  end;
  for mMatch in TAtlasCodeLinks.FindKeys(YouTrackPattern(AScope), AText) do
  begin
    InsertMatch(Result, MatchOf(AScope, mMatch, True));
  end;
end;

/// <summary>Lauf wie ARun mit anderem Text; leere fallen weg.</summary>
procedure AddText(var ARuns: TAtlasDocRuns; const ARun: TAtlasDocRun; const AText: string);
var
  mRun: TAtlasDocRun;
begin
  if AText <> '' then
  begin
    mRun := ARun;
    mRun.Text := AText;
    ARuns := ARuns + [mRun];
  end;
end;

/// <summary>Textlauf ARun, geteilt an seinen Kennungen: Text, Link, Zustand, Text …</summary>
function SplitRun(const ARun: TAtlasDocRun; const AScope: TAtlasIssueTextScope; const AState: TAtlasIssueTextState):
  TAtlasDocRuns;
var
  mMatch: TTextMatch;
  mLink: TAtlasDocRun;
  mNext: Integer;
  mState: string;
begin
  Result := nil;
  mNext := 0;
  for mMatch in MatchesIn(ARun.Text, AScope) do
  begin
    if mMatch.Start < mNext then
    begin
      Continue;
    end;
    AddText(Result, ARun, Copy(ARun.Text, mNext + 1, mMatch.Start - mNext));
    mLink := ARun;
    mLink.Kind := TAtlasDocRunKind.Link;
    mLink.Text := Copy(ARun.Text, mMatch.Start + 1, mMatch.Length);
    mLink.Target := TAtlasIssueTextLinks.cPrefix + mLink.Text;
    Result := Result + [mLink];
    mState := '';
    if Assigned(AState) then
    begin
      mState := AState(mMatch.Link);
    end;
    if mState <> '' then
    begin
      AddText(Result, ARun, Format(cStateText, [mState]));
    end;
    mNext := mMatch.Start + mMatch.Length;
  end;
  AddText(Result, ARun, Copy(ARun.Text, mNext + 1, MaxInt));
end;

/// <summary>Läufe ARuns mit verlinkten Kennungen; nur Fließtext wird geteilt.</summary>
function LinkedRuns(const ARuns: TAtlasDocRuns; const AScope: TAtlasIssueTextScope; const AState: TAtlasIssueTextState):
  TAtlasDocRuns;
var
  mRun: TAtlasDocRun;
begin
  Result := nil;
  for mRun in ARuns do
  begin
    if mRun.Kind = TAtlasDocRunKind.Text then
    begin
      Result := Result + SplitRun(mRun, AScope, AState);
    end
    else
    begin
      Result := Result + [mRun];
    end;
  end;
end;

{ TAtlasIssueTextLinks }

class function TAtlasIssueTextLinks.Linked(const ASegments: TArray<TAtlasMarkdownSegment>;
  const AScope: TAtlasIssueTextScope; const AState: TAtlasIssueTextState): TArray<TAtlasMarkdownSegment>;
var
  mIndex, mSection: Integer;
begin
  // Eigene Kopien: Die Abschnitte des Aufrufers bleiben, wie sie sind.
  Result := Copy(ASegments);
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex].Doc.Sections := Copy(Result[mIndex].Doc.Sections);
    for mSection := 0 to High(Result[mIndex].Doc.Sections) do
    begin
      Result[mIndex].Doc.Sections[mSection].Runs := LinkedRuns(Result[mIndex].Doc.Sections[mSection].Runs, AScope,
        AState);
    end;
  end;
end;

class function TAtlasIssueTextLinks.IsIssue(const AUrl: string): Boolean;
begin
  Result := AUrl.StartsWith(cPrefix);
end;

class function TAtlasIssueTextLinks.Resolve(const AUrl: string; const AScope: TAtlasIssueTextScope;
  out ALink: TAtlasIssueTextLink): Boolean;
var
  mText: string;
  mMatches: TArray<TTextMatch>;
begin
  ALink := Default(TAtlasIssueTextLink);
  Result := False;
  if not IsIssue(AUrl) then
  begin
    Exit;
  end;
  mText := Copy(AUrl, Length(cPrefix) + 1, MaxInt);
  mMatches := MatchesIn(mText, AScope);
  // Genau eine Kennung und sonst nichts: Das Ziel kann auch aus einem Link im Text stammen.
  Result := (Length(mMatches) = 1) and (mMatches[0].Start = 0) and (mMatches[0].Length = Length(mText));
  if Result then
  begin
    ALink := mMatches[0].Link;
  end;
end;

/// <summary>Steht ALink schon in ALinks (gleicher Tracker, gleiche Kennung)?</summary>
function HasLink(const ALinks: TArray<TAtlasIssueTextLink>; const ALink: TAtlasIssueTextLink): Boolean;
var
  mLink: TAtlasIssueTextLink;
begin
  Result := False;
  for mLink in ALinks do
  begin
    Result := Result or (SameText(mLink.Key, ALink.Key) and SameText(mLink.Target.Provider, ALink.Target.Provider) and
      (mLink.Target.Server = ALink.Target.Server) and SameText(mLink.Target.Project, ALink.Target.Project));
  end;
end;

class function TAtlasIssueTextLinks.LinksIn(const ASegments: TArray<TAtlasMarkdownSegment>;
  const AScope: TAtlasIssueTextScope): TArray<TAtlasIssueTextLink>;
var
  mSegment: TAtlasMarkdownSegment;
  mSection: TAtlasDocSection;
  mRun: TAtlasDocRun;
  mLink: TAtlasIssueTextLink;
begin
  Result := nil;
  for mSegment in ASegments do
  begin
    for mSection in mSegment.Doc.Sections do
    begin
      for mRun in mSection.Runs do
      begin
        if (mRun.Kind = TAtlasDocRunKind.Link) and Resolve(mRun.Target, AScope, mLink) and not HasLink(Result, mLink)
        then
        begin
          Result := Result + [mLink];
        end;
      end;
    end;
  end;
end;

class function TAtlasIssueTextLinks.MovedTo(const AHome: TAtlasTrackerTarget; const AKey: string;
  const AOthers: TArray<TAtlasTrackerTarget>): TAtlasTrackerTarget;
var
  mTarget: TAtlasTrackerTarget;
  mKey: string;
begin
  Result := AHome;
  // Die Muster führen Kürzel in Großbuchstaben.
  mKey := UpperCase(AKey);
  if not IsProvider(AHome, TAtlasTrackerTarget.cYouTrack) or (AHome.Project = '') or HasProject(AHome.Project, mKey)
  then
  begin
    Exit;
  end;
  for mTarget in AOthers do
  begin
    if IsProvider(mTarget, TAtlasTrackerTarget.cYouTrack) and SameText(mTarget.Server, AHome.Server) and
      HasProject(mTarget.Project, mKey) then
    begin
      Exit(mTarget);
    end;
  end;
  Result.Project := Copy(AKey, 1, LastDelimiter('-', AKey) - 1);
end;

end.
