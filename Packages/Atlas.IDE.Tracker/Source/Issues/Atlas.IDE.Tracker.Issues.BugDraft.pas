/// <summary>Fehler-Issue aus einer Exception, einem Absturz- oder einem Leckbericht: was der Tracker zum Entwurf
/// ergänzt.</summary>
/// <remarks>
/// Fehler-Issue aus einer Exception, einem Absturz- oder einem Leckbericht (#2643), Teil des Trackers ohne VCL und
/// Open Tools API. Der Debugger liefert über IAtlasIssueDrafts nur, was er weiß (TAtlasIssueDraftSource); Titel und
/// Text baut Atlas.Text.IssueDraft. Hier steht, was dazwischen gehört:
/// - Umgebung: Version von Atlas und Delphi, Plattform, Branch und Commit; der Stand des Programms (build.sourceInfo)
///   geht vor dem der Arbeitskopie. Er gilt für den letzten lokalen Build, und so nennt ihn der Entwurf.
/// - Verweise ins Repository nur bei GitHub, nur wenn der Tracker zum Repository der Arbeitskopie gehört (Remote
///   origin, kein eigenes Issue-Repository) und nur, wenn der Commit auf dem Server liegt: HEAD ohne ungepushte
///   Commits, derselbe Commit wie im Programm und dieses ohne Änderungen gebaut. Sonst bleibt Datei:Zeile Text.
/// - Vorwahl „Fehler“: Typ bzw. Vorlage nach Name, Typ oder Label (TBugChecks.IsBug). Als Fehler (Hinweise im
///   Dialog) gilt auch eine Vorlage, deren Name das Wort enthält („Bug report“).
/// - Ähnliche Issues: eine Suche nach Exception-Klasse (bzw. Leck) und oberster eigener Routine, höchstens
///   cMaxSimilar; im Hintergrund aufrufen.</remarks>
unit Atlas.IDE.Tracker.Issues.BugDraft;

interface

uses
  Atlas.Text.IssueDraft,
  Atlas.Plugin.IssueDrafts.Contract,
  Atlas.Plugin.KnownErrors.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.IssueForms,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue;

type
  /// <summary>Stand der Arbeitskopie.</summary>
  TAtlasBugDraftHead = record
    /// <summary>Wurzel der Arbeitskopie; '' ohne.</summary>
    Root: string;
    Branch: string;
    /// <summary>Voller Hash von HEAD; '' ohne.</summary>
    Commit: string;
    /// <summary>HEAD liegt auf dem Server (verfolgter Branch, keine ungepushten Commits).</summary>
    Pushed: Boolean;
    /// <summary>URL des Remote origin; '' = Fill liest sie aus der Arbeitskopie Root.</summary>
    Origin: string;
  end;

  /// <summary>Was der Tracker zu den Angaben des Debuggers ergänzt.</summary>
  TAtlasBugDraftFacts = record
    AtlasVersion: string;
    /// <summary>„Delphi 13 (64-Bit-IDE)“ wie in TAtlasIssueFormFacts; in den Entwurf kommt der Teil vor der Klammer.
    /// </summary>
    Ide: string;
    /// <summary>Texte des Entwurfs englisch statt deutsch.</summary>
    English: Boolean;
    /// <summary>Benutzer- und Rechnernamen, die nicht im Entwurf stehen dürfen.</summary>
    Identity: TArray<string>;
    Head: TAtlasBugDraftHead;
  end;

  TAtlasBugDrafts = class
  public const
    /// <summary>Höchstens so viele ähnliche Issues zeigt der Dialog.</summary>
    cMaxSimilar = 3;
  public
    /// <summary>Angaben aus einem Exception-Halt; ohne Stapel der gezeigte Ort als einziger eigener Rahmen.</summary>
    class function SourceOf(const AReport: TAtlasDebugExceptionReport): TAtlasIssueDraftSource; static;
    /// <summary>Eingabe für TIssueDrafts zum Tracker ATarget.</summary>
    class function InputOf(const ASource: TAtlasIssueDraftSource; const AFacts: TAtlasBugDraftFacts;
      const ATarget: TAtlasTrackerTarget): TIssueDraftInput; static;
    /// <summary>ASetup mit dem Entwurf zu ASource vorbelegen: Titel, Beschreibung, Befund und Stapel für Vorlagen,
    /// Vorwahl „Fehler“. Version und IDE kommen aus ASetup.Facts, Verweise zeigen in den vorgewählten Tracker.
    /// </summary>
    class procedure Fill(var ASetup: TAtlasNewIssueSetup; const ASource: TAtlasIssueDraftSource;
      const AFacts: TAtlasBugDraftFacts); static;
    /// <summary>Ist ein Issue mit Typ bzw. Label AIssueType und Vorlage AForm ein Fehler? Typ und Labels zählen nur
    /// ganz, im Namen der Vorlage genügt das Wort („Bug report“).</summary>
    class function IsBug(const AIssueType: string; const AForm: TAtlasIssueForm): Boolean; static;
    /// <summary>Der Typ für Fehler aus ATypes; '' ohne.</summary>
    class function BugTypeOf(const ATypes: TArray<string>): string; static;
    /// <summary>Index der Vorlage, die ganz so heißt wie ein Fehler (Typ, Label oder Name); -1 ohne.</summary>
    class function BugFormOf(const AForms: TArray<TAtlasIssueForm>): Integer; static;
    /// <summary>Suchtext für ähnliche Issues: Klasse bzw. Leck und oberste eigene Routine; ohne Routine Klasse und
    /// Wörter der Meldung; '' wenn die Suche zu viel träfe.</summary>
    class function SimilarQuery(const ASource: TAtlasIssueDraftSource): string; static;
    /// <summary>Höchstens cMaxSimilar Issues zu AQuery über ACall; leer ohne Suchtext, ohne Transport und bei
    /// Fehlern. Im Hintergrund.</summary>
    class function Similar(const AProvider: IAtlasTrackerProvider; const ACall: TAtlasTrackerCall;
      const AQuery: string): TArray<TAtlasNewIssueSimilar>; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Chars,
  Atlas.Text.CrashReport,
  Atlas.Text.IssueDraft.BugCheck,
  Atlas.Text.Uris,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Internals.GitHubLinkedBranches,
  Atlas.IDE.Tracker.Issues.KnownErrors,
  Atlas.IDE.Tracker.Issues.NewIssueGitHub,
  Atlas.IDE.Tracker.Issues.PathSuggestions;

/// <summary>Namen, unter denen Tracker Fehler führen (Typ, Label, Vorlage).</summary>
function BugNames: TArray<string>;
begin
  Result := TArray<string>.Create('bug', 'fehler', 'defect', 'defekt');
end;

/// <summary>Rahmen für Atlas.Text.IssueDraft; ohne Unit die aus dem Dateinamen, damit sie nicht doppelt vor der
/// Routine steht.</summary>
function CrashFrameOf(const AFrame: TAtlasIssueDraftFrame): TCrashFrame;
begin
  Result := Default(TCrashFrame);
  Result.Address := AFrame.Address;
  Result.Module := AFrame.Module;
  Result.FileName := AFrame.FileName;
  Result.UnitName := AFrame.UnitName;
  Result.Routine := AFrame.Routine;
  Result.Line := AFrame.Line;
  if Result.UnitName = '' then
  begin
    Result.UnitName := TTextUris.BaseName(AFrame.FileName);
  end;
end;

/// <summary>„Delphi 13“ aus „Delphi 13 (64-Bit-IDE)“; '' ohne.</summary>
function DelphiOf(const AIde: string): string;
begin
  Result := Trim(Copy(AIde, 1, Pos('(', AIde + '(') - 1));
end;

/// <summary>Adresse der Wurzel im Repository zu HEAD; '' ohne GitHub, ohne Push, bei einem Tracker zu einem anderen
/// Repository oder wenn das Programm aus einem anderen Commit oder mit Änderungen gebaut ist.</summary>
function LinkBaseOf(const ASource: TAtlasIssueDraftSource; const AHead: TAtlasBugDraftHead;
  const ATarget: TAtlasTrackerTarget): string;
var
  mPage: string;
begin
  Result := '';
  if not SameText(ATarget.Provider, TAtlasTrackerTarget.cGitHub) or not AHead.Pushed or ASource.Dirty then
  begin
    Exit;
  end;
  mPage := TAtlasGitHubNewIssue.RepositoryPage(ATarget);
  if (mPage <> '') and (AHead.Commit <> '') and AHead.Commit.StartsWith(ASource.Commit, True) and
    TAtlasGitHubLinkedBranches.SameRepository(ATarget, AHead.Origin) then
  begin
    Result := mPage + '/blob/' + AHead.Commit + '/';
  end;
end;

{ TAtlasBugDrafts }

class function TAtlasBugDrafts.SourceOf(const AReport: TAtlasDebugExceptionReport): TAtlasIssueDraftSource;
var
  mFrame: TAtlasIssueDraftFrame;
begin
  Result := Default(TAtlasIssueDraftSource);
  Result.Project := AReport.Project;
  Result.ExceptionClass := AReport.ExceptionClass;
  Result.ExceptionMessage := AReport.ExceptionMessage;
  Result.Frames := AReport.Frames;
  if (Length(Result.Frames) = 0) and (Length(AReport.OwnMethods) > 0) then
  begin
    mFrame := Default(TAtlasIssueDraftFrame);
    mFrame.Routine := AReport.OwnMethods[0];
    mFrame.FileName := AReport.FileName;
    mFrame.Line := AReport.Line;
    mFrame.Own := True;
    Result.Frames := [mFrame];
  end;
end;

class function TAtlasBugDrafts.InputOf(const ASource: TAtlasIssueDraftSource; const AFacts: TAtlasBugDraftFacts;
  const ATarget: TAtlasTrackerTarget): TIssueDraftInput;
var
  mIndex: Integer;
begin
  Result := Default(TIssueDraftInput);
  Result.ExceptionClass := ASource.ExceptionClass;
  Result.ExceptionMessage := ASource.ExceptionMessage;
  Result.LeakName := ASource.LeakName;
  Result.LeakCount := ASource.LeakCount;
  SetLength(Result.Frames, Length(ASource.Frames));
  SetLength(Result.Own, Length(ASource.Frames));
  for mIndex := 0 to High(ASource.Frames) do
  begin
    Result.Frames[mIndex] := CrashFrameOf(ASource.Frames[mIndex]);
    Result.Own[mIndex] := ASource.Frames[mIndex].Own;
  end;
  Result.AtlasVersion := AFacts.AtlasVersion;
  Result.DelphiVersion := DelphiOf(AFacts.Ide);
  Result.Platform := ASource.Platform;
  Result.Branch := ASource.Branch;
  Result.Commit := ASource.Commit;
  Result.LastBuild := ASource.Commit <> '';
  Result.Dirty := Result.LastBuild and ASource.Dirty;
  if Result.Commit = '' then
  begin
    Result.Branch := AFacts.Head.Branch;
    Result.Commit := AFacts.Head.Commit;
  end;
  Result.Roots := [AFacts.Head.Root, ExtractFileDir(ASource.Project)];
  Result.Identity := AFacts.Identity;
  Result.English := AFacts.English;
  Result.LinkRoot := AFacts.Head.Root;
  Result.LinkBase := LinkBaseOf(ASource, AFacts.Head, ATarget);
end;

/// <summary>Vorgewählter Tracker von ASetup; leer ohne.</summary>
function ChosenTarget(const ASetup: TAtlasNewIssueSetup): TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create('', '', '', '');
  if (ASetup.TrackerIndex >= 0) and (ASetup.TrackerIndex <= High(ASetup.Trackers)) then
  begin
    Result := ASetup.Trackers[ASetup.TrackerIndex].Target;
  end;
end;

class procedure TAtlasBugDrafts.Fill(var ASetup: TAtlasNewIssueSetup; const ASource: TAtlasIssueDraftSource;
  const AFacts: TAtlasBugDraftFacts);
var
  mFacts: TAtlasBugDraftFacts;
  mInput: TIssueDraftInput;
  mDraft: TIssueDraft;
begin
  mFacts := AFacts;
  mFacts.AtlasVersion := ASetup.Facts.Version;
  mFacts.Ide := ASetup.Facts.Ide;
  if (mFacts.Head.Origin = '') and (mFacts.Head.Root <> '') then
  begin
    mFacts.Head.Origin := TAtlasTrackerPathSuggestions.OriginOfFolder(mFacts.Head.Root);
  end;
  mInput := InputOf(ASource, mFacts, ChosenTarget(ASetup));
  mDraft := TIssueDrafts.Build(mInput);
  ASetup.Bug := True;
  ASetup.Title := mDraft.Title;
  ASetup.Description := mDraft.Markdown;
  ASetup.Facts.Finding := TIssueDrafts.Details(mInput);
  ASetup.Facts.Stack := TIssueDrafts.StackText(mInput);
end;

/// <summary>Die Wörter von AText.</summary>
function WordsOf(const AText: string): TArray<string>;
var
  mIndex, mEnd: Integer;
begin
  Result := nil;
  mIndex := 1;
  while mIndex <= Length(AText) do
  begin
    mEnd := TTextChars.IdentEnd(AText, mIndex);
    if mEnd > mIndex then
    begin
      Result := Result + [Copy(AText, mIndex, mEnd - mIndex)];
      mIndex := mEnd;
    end;
    Inc(mIndex);
  end;
end;

/// <summary>Heißt AForm ganz wie ein Fehler: Name, Typ oder ein Label?</summary>
function IsBugForm(const AForm: TAtlasIssueForm): Boolean;
begin
  Result := TBugChecks.IsBug(AForm.Name, AForm.Labels + [AForm.IssueType], BugNames);
end;

class function TAtlasBugDrafts.IsBug(const AIssueType: string; const AForm: TAtlasIssueForm): Boolean;
begin
  Result := IsBugForm(AForm) or TBugChecks.IsBug(AIssueType, WordsOf(AForm.Name), BugNames);
end;

class function TAtlasBugDrafts.BugTypeOf(const ATypes: TArray<string>): string;
var
  mType: string;
begin
  Result := '';
  for mType in ATypes do
  begin
    if TBugChecks.IsBug(mType, nil, BugNames) then
    begin
      Exit(mType);
    end;
  end;
end;

class function TAtlasBugDrafts.BugFormOf(const AForms: TArray<TAtlasIssueForm>): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  // Nicht IsBug: Die Vorwahl ersetzt den Text im Dialog, dafür muss die Vorlage eindeutig sein.
  for mIndex := 0 to High(AForms) do
  begin
    if IsBugForm(AForms[mIndex]) then
    begin
      Exit(mIndex);
    end;
  end;
end;

/// <summary>Signatur wie bei den bekannten Fehlern (#2460): Klasse bzw. Leck, bereinigte Meldung, oberste eigene
/// Routine.</summary>
function SignatureOf(const ASource: TAtlasIssueDraftSource): TAtlasKnownErrorSignature;
var
  mFrame: TAtlasIssueDraftFrame;
begin
  Result := Default(TAtlasKnownErrorSignature);
  Result.ExceptionClass := Trim(ASource.ExceptionClass);
  if ASource.LeakName <> '' then
  begin
    Result.ExceptionClass := ASource.LeakName;
  end;
  Result.Message := TAtlasKnownErrorSignature.CleanMessage(ASource.ExceptionMessage);
  for mFrame in ASource.Frames do
  begin
    if mFrame.Own and (mFrame.Routine <> '') then
    begin
      Result.Method := TAtlasKnownErrorSignature.ShortMethod(mFrame.Routine);
      Break;
    end;
  end;
end;

class function TAtlasBugDrafts.SimilarQuery(const ASource: TAtlasIssueDraftSource): string;
var
  mQueries: TArray<string>;
begin
  Result := '';
  // Die erste Suche nennt Klasse und Routine, ohne Routine Klasse und Meldung; die weiteren träfen zu viel.
  mQueries := TAtlasKnownErrorSearch.Queries(SignatureOf(ASource));
  if Length(mQueries) > 0 then
  begin
    Result := mQueries[0];
  end;
end;

class function TAtlasBugDrafts.Similar(const AProvider: IAtlasTrackerProvider; const ACall: TAtlasTrackerCall;
  const AQuery: string): TArray<TAtlasNewIssueSimilar>;
var
  mIssues: TArray<TAtlasTrackerIssue>;
  mError: TAtlasCiFetchError;
  mIndex: Integer;
begin
  Result := nil;
  if (AQuery = '') or (AProvider = nil) or (ACall.Transport = nil) or
    not AProvider.Search(ACall, AQuery, cMaxSimilar, mIssues, mError) then
  begin
    Exit;
  end;
  SetLength(Result, Length(mIssues));
  for mIndex := 0 to High(mIssues) do
  begin
    Result[mIndex].Key := mIssues[mIndex].Key;
    Result[mIndex].Title := mIssues[mIndex].Title;
    Result[mIndex].State := mIssues[mIndex].State;
    Result[mIndex].Page := AProvider.IssuePage(ACall.Target, mIssues[mIndex].Key);
  end;
end;

end.
