unit Atlas.IDE.Tracker.Issues.Workflow;

// Tracker-Zustand und Kommentar beim Beginnen und Beenden (#1266), ohne VCL
// und Open Tools API.
// - TAtlasTrackerSyncOptions: Einstellungen issues.syncState, .stateField,
//   .assigneeField, .startState, .assignOnStart, .startComment, .endStates
//   und .endComment; ForConnection setzt die Werte der Verbindung mit
//   demselben Server darüber (Liste issues.connections, #1260).
// - Platzhalter der Kommentarvorlagen: {branch}, {commits} (Kurz-Hash und
//   Betreff der Commits mit der Kennung, älteste zuerst), {pr} (Adresse des
//   Pull Requests), {time} (erfasste Zeit, #1267), {closes} („Closes #n“,
//   #2136) und {kennung}; "\n" in
//   der Vorlage wird ein Zeilenumbruch (die Einstellung ist einzeilig).
// - StartChange bzw. EndChange bauen die Änderung (TAtlasTrackerWrite), die
//   der Anbieter (IAtlasTrackerWriter) schreibt. Geschrieben wird nur nach
//   „Beginnen“ bzw. dem Klick auf „Senden“ im Beenden-Dialog.
// - Unter einer Zustandsmaschine (#2122) gilt der Zustand als Wunschziel:
//   FitStart ersetzt issues.startState durch den Übergang dorthin (oder
//   lässt den Zustand, wenn keiner hinführt); EndTransition baut die
//   Änderung beim Beenden mit dem gewählten Übergang.
// - Schließgrund beim Beenden (#2135, nur GitHub): WithClose setzt
//   Abschluss, Original eines Duplikats und den Kommentar für den Ersatzweg;
//   DefaultClose belegt nach dem Endzustand vor; Abandons heißt „nicht
//   geplant“ oder „Duplikat“ (keine Zeitbuchung, Arbeitsstand vergessen).
// - LoadValues holt Zustände und Felder für die Klapplisten (bricht beim
//   ersten Fehler ab); CommitsFor sucht die Commits mit der Kennung gegen
//   issues.branchBase, sonst main bzw. master.

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Connections,
  Atlas.VersionControl.Repository.Contract;

type
  TAtlasTrackerSyncOptions = record
    /// <summary>issues.syncState: Zustand, Zuweisung und Kommentar beim Beginnen und Beenden anbieten.</summary>
    SyncState: Boolean;
    /// <summary>Zustandsfeld (YouTrack); nie leer.</summary>
    StateField: string;
    /// <summary>Benutzerfeld für die Zuständigkeit (YouTrack); nie leer.</summary>
    AssigneeField: string;
    /// <summary>Zustand beim Beginnen; '' = nicht ändern.</summary>
    StartState: string;
    AssignOnStart: Boolean;
    /// <summary>Kommentarvorlage beim Beginnen; '' = kein Kommentar.</summary>
    StartComment: string;
    /// <summary>Zielzustände im Beenden-Dialog.</summary>
    EndStates: TArray<string>;
    /// <summary>Kommentarvorlage beim Beenden.</summary>
    EndComment: string;
    /// <summary>Felder im Beenden-Dialog (#2123, issues.endFields).</summary>
    EndFields: TArray<string>;
    /// <summary>Erfasste Zeit im Beenden-Dialog buchen (#2123, issues.endTime).</summary>
    EndTime: Boolean;
    /// <summary>Prüfzustände (#2126, #2127, issues.reviewStates).</summary>
    ReviewStates: TArray<string>;
    /// <summary>Wo GitHub den Zustand führt (#2134, issues.github.*).</summary>
    GitHub: TAtlasTrackerGitHubState;
    /// <summary>Aus den Einstellungen; leere Feldnamen werden zu den Vorgaben. Beginnen und Beenden setzen
    /// WithStart und WithEnd.</summary>
    class function Create(ASyncState: Boolean; const AStateField, AAssigneeField: string): TAtlasTrackerSyncOptions;
      static;
    /// <summary>Kopie mit den Werten beim Beginnen.</summary>
    function WithStart(const AStartState: string; AAssignOnStart: Boolean;
      const AStartComment: string): TAtlasTrackerSyncOptions;
    /// <summary>Kopie mit den Werten beim Beenden; AEndStates ist eine Liste mit Komma, Semikolon oder
    /// Zeilenumbruch.</summary>
    function WithEnd(const AEndStates, AEndComment: string): TAtlasTrackerSyncOptions;
    /// <summary>Kopie mit Feldern und Zeit im Beenden-Dialog (#2123); AEndFields wie bei WithEnd.</summary>
    function WithEndSteps(const AEndFields: string; AEndTime: Boolean): TAtlasTrackerSyncOptions;
    /// <summary>Kopie mit den Prüfzuständen; AReviewStates wie bei WithEnd.</summary>
    function WithReview(const AReviewStates: string): TAtlasTrackerSyncOptions;
    /// <summary>Kopie mit dem Ziel des Zustands bei GitHub (#2134): AStateTarget "label" = Label, sonst Projektfeld.
    /// </summary>
    function WithGitHub(const AStateTarget, AProject: string; AAddToProject: Boolean): TAtlasTrackerSyncOptions;
    /// <summary>Mit issues.github.linkBranch (#2138).</summary>
    function WithLinkBranch(ALinkBranch: Boolean): TAtlasTrackerSyncOptions;
    /// <summary>Mit issues.github.createPr, prBase, prBody und prDraft (#2136).</summary>
    function WithPullRequest(ACreatePr: Boolean; const APrBase, APrBody: string;
      APrDraft: Boolean): TAtlasTrackerSyncOptions;
    /// <summary>Beim Beginnen gibt es etwas zu schreiben.</summary>
    function HasStartWork: Boolean;
  end;

  /// <summary>Werte der Platzhalter.</summary>
  TAtlasTrackerPlaceholders = record
    Key: string;
    Branch: string;
    /// <summary>Zeilen „abc1234 Betreff“; '' ohne.</summary>
    Commits: string;
    /// <summary>Adresse des Pull Requests; '' ohne.</summary>
    PullRequest: string;
    /// <summary>Erfasste Zeit („1 h 25 min“, #1267); '' ohne.</summary>
    Time: string;
    class function Create(const AKey, ABranch: string): TAtlasTrackerPlaceholders; static;
  end;

  /// <summary>Werte vom Tracker für die Klapplisten der Seite Issue-Tracker.</summary>
  TAtlasTrackerValueSet = record
    /// <summary>Felder für den Zustand (YouTrack: Typ state); GitHub leer.</summary>
    StateFields: TArray<string>;
    /// <summary>Felder für die Zuständigkeit (YouTrack: Typ user); GitHub leer.</summary>
    UserFields: TArray<string>;
    /// <summary>Werte des Zustandsfeldes (GitHub: Labels).</summary>
    States: TArray<string>;
    /// <summary>GitHub (#2134): Projekte des Repositorys („owner/nummer“) und Optionen des Statusfeldes.
    /// </summary>
    Projects: TArray<string>;
    ProjectStates: TArray<string>;
    /// <summary>Ergebnis der ersten fehlgeschlagenen Abfrage, sonst Ok.</summary>
    Outcome: TAtlasTrackerWriteResult;
  end;

  TAtlasTrackerWorkflow = class
  public const
    cDefaultStateField = 'State';
    cDefaultAssigneeField = 'Assignee';
    /// <summary>Vorgabe von issues.endComment (wie im Schema) und ihre englische Fassung (#1458).</summary>
    cDefaultEndComment = 'Erledigt in {branch}.\n{commits}';
    cDefaultEndCommentEn = 'Done in {branch}.\n{commits}';
    /// <summary>Vorgabe von issues.github.prBody (#2136) und das Schlüsselwort von {closes}.</summary>
    cDefaultPrBody = '{closes}\n\n{commits}';
    cClosesWord = 'Closes';
    /// <summary>Werte von issues.github.stateTarget (#2134), wie im Schema.</summary>
    cStateTargetProject = 'project';
    cStateTargetLabel = 'label';
    /// <summary>Zeitgrenze eines Schreibzugriffs und der Klapplisten.</summary>
    cWriteTimeoutMs = 10000;
    /// <summary>Höchstens so viele Commits in {commits}.</summary>
    cMaxCommits = 20;
    /// <summary>Höchstens so viele Commits werden je Branch gelesen.</summary>
    cMaxLog = 200;
  public
    /// <summary>Liste aus Text (Komma, Semikolon oder Zeilenumbruch); leere und doppelte Einträge entfallen.
    /// </summary>
    class function ParseList(const AText: string): TArray<string>; static;
    /// <summary>Umkehrung von ParseList mit ", ".</summary>
    class function ListText(const AItems: TArray<string>): string; static;
    /// <summary>Der Anbieter führt Zustand und Zuständigkeit in benannten Feldern (YouTrack), so dass Zustandsfeld
    /// und Benutzerfeld etwas bedeuten. GitHub hat keine: Zustände sind Labels, zuständig sind Benutzer.</summary>
    class function UsesFields(const AProvider: string): Boolean; static;
    /// <summary>issues.endComment für die Oberfläche in AEnglish: Die unveränderte Vorgabe einer Sprache folgt der
    /// Sprache der IDE, jeder andere Text bleibt, wie er ist.</summary>
    class function EndCommentFor(const AStored: string; AEnglish: Boolean): string; static;
    /// <summary>AOptions mit den Werten der Verbindung zum Server von ATarget (persönliche zuerst); leere Werte der
    /// Verbindung lassen die globalen.</summary>
    class function ForConnection(const AOptions: TAtlasTrackerSyncOptions;
      const AConnections: TArray<TAtlasTrackerConnection>;
        const ATarget: TAtlasTrackerTarget): TAtlasTrackerSyncOptions;
      static;
    /// <summary>Platzhalter in ATemplate ersetzen, "\n" wird #10; Leerzeilen am Ende entfallen.</summary>
    class function Fill(const ATemplate: string; const AValues: TAtlasTrackerPlaceholders): string; static;
    /// <summary>Betreff nennt AKey als eigenes Wort („ATL-123:“, „[#753]“), ohne Groß-/Kleinschreibung.</summary>
    class function MentionsKey(const ASummary, AKey: string): Boolean; static;
    /// <summary>{commits}: Commits (neueste zuerst, wie git log) mit AKey im Betreff, älteste zuerst, höchstens
    /// MaxCommits.</summary>
    class function CommitLines(const ACommits: TArray<TAtlasVcsCommit>; const AKey: string): string; static;
    /// <summary>Basen für {commits}: issues.branchBase, sonst main, dann master.</summary>
    class function CommitBases(const ABranchBase: string): TArray<string>; static;
    /// <summary>{commits} für ABranch: Commits, die nicht in der ersten vorhandenen Basis liegen, mit AKey im
    /// Betreff; '' ohne Branch oder wenn keine Basis passt. Ruft die Versionsverwaltung (Hintergrund).</summary>
    class function CommitsFor(const AWork: IAtlasVcsLocalWork; const ABranch, ABranchBase, AKey: string): string;
      static;
    /// <summary>Änderung beim Beginnen; leer ohne issues.syncState.</summary>
    class function StartChange(const AOptions: TAtlasTrackerSyncOptions;
      const AValues: TAtlasTrackerPlaceholders): TAtlasTrackerWrite; static;
    /// <summary>Änderung beim Beenden: AState '' = Zustand nicht ändern; AHandOver mit AAssignee übergibt die
    /// Zuständigkeit.</summary>
    class function EndChange(const AOptions: TAtlasTrackerSyncOptions; const AState, AComment: string;
      AHandOver: Boolean; const AAssignee: string): TAtlasTrackerWrite; static;
    /// <summary>AChange (von StartChange) unter den Regeln ARules (#2122): Steht das Feld unter einer
    /// Zustandsmaschine, wird der Zustand zum Übergang, der dorthin führt; steht das Issue schon dort, entfällt er.
    /// Führt keiner hin, entfällt der Zustand und ABlocked ist True (Zuweisung und Kommentar bleiben). Ohne
    /// Zustandsmaschine unverändert.</summary>
    class function FitStart(const AChange: TAtlasTrackerWrite; const ARules: TAtlasTrackerStateRules;
      out ABlocked: Boolean): TAtlasTrackerWrite; static;
    /// <summary>Änderung beim Beenden mit Übergang AIndex von ARules (#2122); AIndex &lt; 0 = Zustand nicht ändern.
    /// Kommentar und Übergabe wie EndChange.</summary>
    class function EndTransition(const AOptions: TAtlasTrackerSyncOptions; const ARules: TAtlasTrackerStateRules;
      AIndex: Integer; const AComment: string; AHandOver: Boolean; const AAssignee: string): TAtlasTrackerWrite;
      static;
    /// <summary>issues.github.stateTarget (#2134): alles außer "label" führt den Zustand im Projektfeld.</summary>
    class function StateInProject(const AStateTarget: string): Boolean; static;
    /// <summary>Der Anbieter kennt Schließgründe (#2135): GitHub.</summary>
    class function ClosesWithReason(const AProvider: string): Boolean; static;
    /// <summary>Vorbelegung des Abschlusses (#2135): ein Erledigt-Zustand schließt als erledigt, sonst offen lassen.
    /// </summary>
    class function DefaultClose(const AState: string): TAtlasTrackerClose; static;
    /// <summary>AChange mit Abschluss AClose (#2135); bei Duplicate mit dem Original ADuplicateOf und ANote als
    /// Kommentar für den Ersatzweg, der entfällt, wenn der Kommentar von AChange das Original schon nennt.</summary>
    class function WithClose(const AChange: TAtlasTrackerWrite; AClose: TAtlasTrackerClose;
      const ADuplicateOf, ANote: string): TAtlasTrackerWrite; static;
    /// <summary>„Nicht geplant“ oder „Duplikat“ (#2135): keine Zeitbuchung, Arbeitsstand vergessen.</summary>
    class function Abandons(const AChange: TAtlasTrackerWrite): Boolean; static;
    /// <summary>Eingabe „Duplikat von“ (#2135) als Kennung („123“ → „#123“); False, wenn sie keine Nummer nennt oder
    /// das Issue AKey selbst meint.</summary>
    class function DuplicateKey(const AKey, AText: string; out ADuplicate: string): Boolean; static;
    /// <summary>Betreffe aus {commits} ohne Kurz-Hash, eine Zeile je Commit (Vorlage der Beschreibung einer
    /// Zeitbuchung, #1267).</summary>
    class function CommitSubjects(const ACommits: string): string; static;
    /// <summary>Dauer für {time}: „1 h 25 min“, „25 min“; '' für 0.</summary>
    class function DurationText(AMinutes: Integer): string; static;
    /// <summary>Zustände von AStateField, Zustands- und Benutzerfelder; bricht beim ersten Fehler ab. Dazu bei GitHub
    /// (#2134) die Projekte und die Optionen des Statusfeldes von AProject ('' = erstes); deren Fehler (z. B. Token
    /// ohne Berechtigung „project“) lassen sie nur leer. Im Hintergrund (Netz).</summary>
    class function LoadValues(const AWriter: IAtlasTrackerWriter; const ATarget: TAtlasTrackerTarget;
      const ATransport: IAtlasCiTransport; const AStateField, AProject: string): TAtlasTrackerValueSet; static;
  end;

implementation

uses
  Atlas.Plugin.CiBuild.Contract,
  System.StrUtils,
  Atlas.IDE.Tracker.Issues.Internals.GitHubApi,
  Atlas.IDE.Tracker.Issues.Transitions,
  Atlas.VersionControl.Repository.BranchNames,
  Atlas.Text.Lines;

{ TAtlasTrackerSyncOptions }

class function TAtlasTrackerSyncOptions.Create(ASyncState: Boolean; const AStateField,
  AAssigneeField: string): TAtlasTrackerSyncOptions;
begin
  Result := Default(TAtlasTrackerSyncOptions);
  Result.SyncState := ASyncState;
  Result.StateField := Trim(AStateField);
  if Result.StateField = '' then
  begin
    Result.StateField := TAtlasTrackerWorkflow.cDefaultStateField;
  end;
  Result.AssigneeField := Trim(AAssigneeField);
  if Result.AssigneeField = '' then
  begin
    Result.AssigneeField := TAtlasTrackerWorkflow.cDefaultAssigneeField;
  end;
end;

function TAtlasTrackerSyncOptions.WithStart(const AStartState: string; AAssignOnStart: Boolean;
  const AStartComment: string): TAtlasTrackerSyncOptions;
begin
  Result := Self;
  Result.StartState := Trim(AStartState);
  Result.AssignOnStart := AAssignOnStart;
  Result.StartComment := AStartComment;
end;

function TAtlasTrackerSyncOptions.WithEnd(const AEndStates, AEndComment: string): TAtlasTrackerSyncOptions;
begin
  Result := Self;
  Result.EndStates := TAtlasTrackerWorkflow.ParseList(AEndStates);
  Result.EndComment := AEndComment;
end;

function TAtlasTrackerSyncOptions.WithEndSteps(const AEndFields: string; AEndTime: Boolean): TAtlasTrackerSyncOptions;
begin
  Result := Self;
  Result.EndFields := TAtlasTrackerWorkflow.ParseList(AEndFields);
  Result.EndTime := AEndTime;
end;

function TAtlasTrackerSyncOptions.WithReview(const AReviewStates: string): TAtlasTrackerSyncOptions;
begin
  Result := Self;
  Result.ReviewStates := TAtlasTrackerWorkflow.ParseList(AReviewStates);
end;

function TAtlasTrackerSyncOptions.WithGitHub(const AStateTarget, AProject: string;
  AAddToProject: Boolean): TAtlasTrackerSyncOptions;
begin
  Result := Self;
  Result.GitHub.ToProject := TAtlasTrackerWorkflow.StateInProject(AStateTarget);
  Result.GitHub.Project := Trim(AProject);
  Result.GitHub.AddToProject := AAddToProject;
end;

function TAtlasTrackerSyncOptions.WithLinkBranch(ALinkBranch: Boolean): TAtlasTrackerSyncOptions;
begin
  Result := Self;
  Result.GitHub.LinkBranch := ALinkBranch;
end;

function TAtlasTrackerSyncOptions.WithPullRequest(ACreatePr: Boolean; const APrBase, APrBody: string;
  APrDraft: Boolean): TAtlasTrackerSyncOptions;
begin
  Result := Self;
  Result.GitHub.CreatePr := ACreatePr;
  Result.GitHub.PrBase := Trim(APrBase);
  Result.GitHub.PrBody := APrBody;
  Result.GitHub.PrDraft := APrDraft;
end;

function TAtlasTrackerSyncOptions.HasStartWork: Boolean;
begin
  Result := SyncState and ((StartState <> '') or AssignOnStart or (Trim(StartComment) <> ''));
end;

{ TAtlasTrackerPlaceholders }

class function TAtlasTrackerPlaceholders.Create(const AKey, ABranch: string): TAtlasTrackerPlaceholders;
begin
  Result.Key := AKey;
  Result.Branch := ABranch;
  Result.Commits := '';
  Result.PullRequest := '';
  Result.Time := '';
end;

{ TAtlasTrackerWorkflow }

class function TAtlasTrackerWorkflow.ParseList(const AText: string): TArray<string>;
var
  mPart, mItem: string;
  mFound: Boolean;
begin
  Result := nil;
  for mPart in TTextLines.NormalizeLineBreaks(StringReplace(AText, ';', ',', [rfReplaceAll]), ',').Split([',']) do
  begin
    if Trim(mPart) = '' then
    begin
      Continue;
    end;
    mFound := False;
    for mItem in Result do
    begin
      if SameText(mItem, Trim(mPart)) then
      begin
        mFound := True;
      end;
    end;
    if not mFound then
    begin
      Result := Result + [Trim(mPart)];
    end;
  end;
end;

class function TAtlasTrackerWorkflow.ListText(const AItems: TArray<string>): string;
begin
  Result := string.Join(', ', AItems);
end;

class function TAtlasTrackerWorkflow.UsesFields(const AProvider: string): Boolean;
begin
  Result := not SameText(Trim(AProvider), TAtlasTrackerTarget.cGitHub);
end;

class function TAtlasTrackerWorkflow.EndCommentFor(const AStored: string; AEnglish: Boolean): string;
begin
  Result := AStored;
  if (AStored = cDefaultEndComment) and AEnglish then
  begin
    Result := cDefaultEndCommentEn;
  end
  else if (AStored = cDefaultEndCommentEn) and not AEnglish then
  begin
    Result := cDefaultEndComment;
  end;
end;

/// <summary>AOwn, wenn gesetzt, sonst AFallback.</summary>
function TextOr(const AOwn, AFallback: string): string;
begin
  Result := AFallback;
  if AOwn <> '' then
  begin
    Result := AOwn;
  end;
end;

/// <summary>Kopie von AOwn, wenn nicht leer, sonst AFallback.</summary>
function ListOr(const AOwn, AFallback: TArray<string>): TArray<string>;
begin
  Result := AFallback;
  if Length(AOwn) > 0 then
  begin
    Result := Copy(AOwn);
  end;
end;

class function TAtlasTrackerWorkflow.ForConnection(const AOptions: TAtlasTrackerSyncOptions;
  const AConnections: TArray<TAtlasTrackerConnection>; const ATarget: TAtlasTrackerTarget): TAtlasTrackerSyncOptions;
var
  mConnection: TAtlasTrackerConnection;
  mServer: string;
begin
  Result := AOptions;
  mServer := ATarget.Server;
  if mServer = '' then
  begin
    Exit;
  end;
  for mConnection in AConnections do
  begin
    if SameText(mConnection.Provider, ATarget.Provider) and SameText(mConnection.Target.Server, mServer) then
    begin
      Result.StateField := TextOr(mConnection.StateField, Result.StateField);
      Result.AssigneeField := TextOr(mConnection.AssigneeField, Result.AssigneeField);
      Result.StartState := TextOr(mConnection.StartState, Result.StartState);
      Result.EndStates := ListOr(mConnection.EndStates, Result.EndStates);
      Result.EndFields := ListOr(mConnection.EndFields, Result.EndFields);
      Result.ReviewStates := ListOr(mConnection.ReviewStates, Result.ReviewStates);
      if mConnection.GitHubStateTarget <> '' then
      begin
        Result.GitHub.ToProject := StateInProject(mConnection.GitHubStateTarget);
      end;
      Result.GitHub.Project := TextOr(mConnection.GitHubProject, Result.GitHub.Project);
      if mConnection.GitHubLinkBranch <> '' then
      begin
        Result.GitHub.LinkBranch := mConnection.GitHubLinkBranch = TAtlasTrackerConnection.cOn;
      end;
      Result.GitHub.PrBase := TextOr(mConnection.GitHubPrBase, Result.GitHub.PrBase);
      Exit;
    end;
  end;
end;

class function TAtlasTrackerWorkflow.Fill(const ATemplate: string; const AValues: TAtlasTrackerPlaceholders): string;
var
  mCommits: string;
begin
  mCommits := StringReplace(AValues.Commits, #13#10, #10, [rfReplaceAll]);
  Result := StringReplace(ATemplate, '\n', #10, [rfReplaceAll]);
  Result := StringReplace(Result, #13#10, #10, [rfReplaceAll]);
  Result := StringReplace(Result, '{branch}', AValues.Branch, [rfReplaceAll, rfIgnoreCase]);
  Result := StringReplace(Result, '{commits}', mCommits, [rfReplaceAll, rfIgnoreCase]);
  Result := StringReplace(Result, '{pr}', AValues.PullRequest, [rfReplaceAll, rfIgnoreCase]);
  Result := StringReplace(Result, '{time}', AValues.Time, [rfReplaceAll, rfIgnoreCase]);
  Result := StringReplace(Result, '{kennung}', AValues.Key, [rfReplaceAll, rfIgnoreCase]);
  Result := StringReplace(Result, '{key}', AValues.Key, [rfReplaceAll, rfIgnoreCase]);
  // „Closes #n“ schließt das Issue beim Merge des Pull Requests (#2136).
  Result := StringReplace(Result, '{closes}', cClosesWord + ' ' + AValues.Key, [rfReplaceAll, rfIgnoreCase]);
  // Leere Platzhalter am Ende lassen keine Leerzeilen zurück.
  while (Result <> '') and CharInSet(Result[Length(Result)], [#10, ' ', #9]) do
  begin
    Delete(Result, Length(Result), 1);
  end;
end;

function IsKeyChar(AChar: Char): Boolean;
begin
  Result := CharInSet(AChar, ['A'..'Z', 'a'..'z', '0'..'9', '_', '-']);
end;

class function TAtlasTrackerWorkflow.MentionsKey(const ASummary, AKey: string): Boolean;
var
  mKey, mText: string;
  mPos, mEnd: Integer;
begin
  Result := False;
  mKey := UpperCase(Trim(AKey));
  if mKey = '' then
  begin
    Exit;
  end;
  mText := UpperCase(ASummary);
  mPos := Pos(mKey, mText);
  while mPos > 0 do
  begin
    mEnd := mPos + Length(mKey);
    // Eigenes Wort: davor und danach kein Buchstabe, keine Ziffer ("ATL-12" nicht in "ATL-123").
    if ((mPos = 1) or not IsKeyChar(mText[mPos - 1]) or (mKey[1] = '#')) and
      ((mEnd > Length(mText)) or not IsKeyChar(mText[mEnd])) then
    begin
      Exit(True);
    end;
    mPos := PosEx(mKey, mText, mPos + 1);
  end;
end;

class function TAtlasTrackerWorkflow.CommitLines(const ACommits: TArray<TAtlasVcsCommit>; const AKey: string): string;
var
  mIndex, mCount: Integer;
  mLines: TArray<string>;
begin
  mLines := nil;
  mCount := 0;
  for mIndex := High(ACommits) downto 0 do
  begin
    if not MentionsKey(ACommits[mIndex].Summary, AKey) then
    begin
      Continue;
    end;
    mLines := mLines + [ACommits[mIndex].ShortHash + ' ' + Trim(ACommits[mIndex].Summary)];
    Inc(mCount);
    if mCount >= cMaxCommits then
    begin
      Break;
    end;
  end;
  Result := string.Join(#10, mLines);
end;

class function TAtlasTrackerWorkflow.CommitBases(const ABranchBase: string): TArray<string>;
begin
  if Trim(ABranchBase) <> '' then
  begin
    Result := TArray<string>.Create(Trim(ABranchBase));
  end
  else
  begin
    Result := TArray<string>.Create(TAtlasVcsBranchNames.cGitBase, TAtlasVcsBranchNames.cGitBaseFallback);
  end;
end;

class function TAtlasTrackerWorkflow.CommitsFor(const AWork: IAtlasVcsLocalWork; const ABranch, ABranchBase,
  AKey: string): string;
var
  mBase: string;
  mCommits: TArray<TAtlasVcsCommit>;
begin
  Result := '';
  if (AWork = nil) or (Trim(ABranch) = '') then
  begin
    Exit;
  end;
  for mBase in CommitBases(ABranchBase) do
  begin
    if SameText(mBase, ABranch) then
    begin
      Exit;
    end
    else if AWork.Outgoing(ABranch, mBase, cMaxLog, mCommits) = TAtlasVcsOutcome.Ok then
    begin
      Exit(CommitLines(mCommits, AKey));
    end;
  end;
end;

class function TAtlasTrackerWorkflow.StartChange(const AOptions: TAtlasTrackerSyncOptions;
  const AValues: TAtlasTrackerPlaceholders): TAtlasTrackerWrite;
begin
  Result := TAtlasTrackerWrite.Empty;
  if not AOptions.SyncState then
  begin
    Exit;
  end;
  Result.StateField := AOptions.StateField;
  Result.AssigneeField := AOptions.AssigneeField;
  Result.State := AOptions.StartState;
  Result.GitHub := AOptions.GitHub;
  if AOptions.AssignOnStart then
  begin
    Result.Assign := TAtlasTrackerAssign.Me;
  end;
  if Trim(AOptions.StartComment) <> '' then
  begin
    Result.Comment := Fill(AOptions.StartComment, AValues);
  end;
end;

class function TAtlasTrackerWorkflow.EndChange(const AOptions: TAtlasTrackerSyncOptions; const AState,
  AComment: string; AHandOver: Boolean; const AAssignee: string): TAtlasTrackerWrite;
begin
  Result := TAtlasTrackerWrite.Empty;
  Result.StateField := AOptions.StateField;
  Result.AssigneeField := AOptions.AssigneeField;
  Result.State := Trim(AState);
  Result.PreviousState := AOptions.StartState;
  Result.GitHub := AOptions.GitHub;
  // Aufnehmen ins Projekt nur beim Beginnen (#2134).
  Result.GitHub.AddToProject := False;
  Result.Comment := Trim(AComment);
  if AHandOver and (Trim(AAssignee) <> '') then
  begin
    Result.Assign := TAtlasTrackerAssign.User;
    Result.Assignee := Trim(AAssignee);
  end;
end;

class function TAtlasTrackerWorkflow.FitStart(const AChange: TAtlasTrackerWrite;
  const ARules: TAtlasTrackerStateRules; out ABlocked: Boolean): TAtlasTrackerWrite;
var
  mIndex: Integer;
begin
  Result := AChange;
  ABlocked := False;
  if not ARules.StateMachine or (ARules.FieldId = '') or (Trim(AChange.State) = '') then
  begin
    Exit;
  end;
  Result.State := '';
  if TAtlasTrackerTransitions.IsAt(ARules, AChange.State) then
  begin
    Exit;
  end;
  mIndex := TAtlasTrackerTransitions.Preferred(ARules, TArray<string>.Create(Trim(AChange.State)));
  if mIndex < 0 then
  begin
    ABlocked := True;
    Exit;
  end;
  Result.Transition := ARules.Transitions[mIndex];
  Result.FieldId := ARules.FieldId;
end;

class function TAtlasTrackerWorkflow.EndTransition(const AOptions: TAtlasTrackerSyncOptions;
  const ARules: TAtlasTrackerStateRules; AIndex: Integer; const AComment: string; AHandOver: Boolean;
  const AAssignee: string): TAtlasTrackerWrite;
begin
  Result := EndChange(AOptions, '', AComment, AHandOver, AAssignee);
  if (AIndex >= 0) and (AIndex <= High(ARules.Transitions)) then
  begin
    Result.Transition := ARules.Transitions[AIndex];
    Result.FieldId := ARules.FieldId;
  end;
end;

class function TAtlasTrackerWorkflow.StateInProject(const AStateTarget: string): Boolean;
begin
  Result := not SameText(Trim(AStateTarget), cStateTargetLabel);
end;

class function TAtlasTrackerWorkflow.ClosesWithReason(const AProvider: string): Boolean;
begin
  Result := SameText(Trim(AProvider), TAtlasTrackerTarget.cGitHub);
end;

class function TAtlasTrackerWorkflow.DefaultClose(const AState: string): TAtlasTrackerClose;
begin
  Result := TAtlasTrackerClose.KeepOpen;
  if (Trim(AState) <> '') and TAtlasGitHubApi.ClosesIssue(AState) then
  begin
    Result := TAtlasTrackerClose.Completed;
  end;
end;

class function TAtlasTrackerWorkflow.WithClose(const AChange: TAtlasTrackerWrite; AClose: TAtlasTrackerClose;
  const ADuplicateOf, ANote: string): TAtlasTrackerWrite;
begin
  Result := AChange;
  Result.Close := AClose;
  Result.DuplicateOf := '';
  Result.DuplicateNote := '';
  // Offen lassen geht vor einem Erledigt-Zustand: der würde das Issue schließen.
  if (AClose = TAtlasTrackerClose.KeepOpen) and (Trim(Result.State) <> '') and
    TAtlasGitHubApi.ClosesIssue(Result.State) then
  begin
    Result.State := '';
  end;
  if AClose <> TAtlasTrackerClose.Duplicate then
  begin
    Exit;
  end;
  Result.DuplicateOf := Trim(ADuplicateOf);
  if not MentionsKey(AChange.Comment, Result.DuplicateOf) then
  begin
    Result.DuplicateNote := ANote;
  end;
end;

class function TAtlasTrackerWorkflow.Abandons(const AChange: TAtlasTrackerWrite): Boolean;
begin
  Result := AChange.Close in [TAtlasTrackerClose.NotPlanned, TAtlasTrackerClose.Duplicate];
end;

class function TAtlasTrackerWorkflow.DuplicateKey(const AKey, AText: string; out ADuplicate: string): Boolean;
var
  mNumber: Integer;
begin
  ADuplicate := Trim(AText);
  mNumber := TAtlasGitHubApi.NumberOfKey(ADuplicate);
  Result := (mNumber > 0) and (mNumber <> TAtlasGitHubApi.NumberOfKey(AKey));
  if Result and (IntToStr(mNumber) = ADuplicate) then
  begin
    ADuplicate := '#' + ADuplicate;
  end;
end;

class function TAtlasTrackerWorkflow.CommitSubjects(const ACommits: string): string;
var
  mLine: string;
  mLines: TArray<string>;
  mSpace: Integer;
begin
  mLines := nil;
  for mLine in ACommits.Split([#10]) do
  begin
    mSpace := Pos(' ', Trim(mLine));
    if mSpace > 0 then
    begin
      mLines := mLines + [Trim(Copy(Trim(mLine), mSpace + 1, MaxInt))];
    end
    else if Trim(mLine) <> '' then
    begin
      mLines := mLines + [Trim(mLine)];
    end;
  end;
  Result := string.Join(#10, mLines);
end;

class function TAtlasTrackerWorkflow.DurationText(AMinutes: Integer): string;
const
  // Einheiten in beiden Sprachen gleich.
  cMinutes = '%d min';
  cHours = '%d h';
  cHoursMinutes = '%d h %d min';
  cMinutesPerHour = 60;
begin
  Result := '';
  if AMinutes <= 0 then
  begin
    Exit;
  end;
  if AMinutes < cMinutesPerHour then
  begin
    Exit(Format(cMinutes, [AMinutes]));
  end;
  if AMinutes mod cMinutesPerHour = 0 then
  begin
    Exit(Format(cHours, [AMinutes div cMinutesPerHour]));
  end;
  Result := Format(cHoursMinutes, [AMinutes div cMinutesPerHour, AMinutes mod cMinutesPerHour]);
end;

class function TAtlasTrackerWorkflow.LoadValues(const AWriter: IAtlasTrackerWriter;
  const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  const AStateField, AProject: string): TAtlasTrackerValueSet;
var
  mField: string;
begin
  Result := Default(TAtlasTrackerValueSet);
  Result.Outcome := TAtlasTrackerWriteResult.Ok;
  if AWriter = nil then
  begin
    Result.Outcome := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.UnknownProvider, 0, '');
    Exit;
  end;
  mField := Trim(AStateField);
  if mField = '' then
  begin
    mField := cDefaultStateField;
  end;
  Result.Outcome := AWriter.Values(ATarget, ATransport, TAtlasTrackerValueKind.States, mField, cWriteTimeoutMs,
    Result.States);
  if Result.Outcome.Succeeded then
  begin
    Result.Outcome := AWriter.Values(ATarget, ATransport, TAtlasTrackerValueKind.StateFields, '', cWriteTimeoutMs,
      Result.StateFields);
  end;
  if Result.Outcome.Succeeded then
  begin
    Result.Outcome := AWriter.Values(ATarget, ATransport, TAtlasTrackerValueKind.UserFields, '', cWriteTimeoutMs,
      Result.UserFields);
  end;
  if Result.Outcome.Succeeded then
  begin
    AWriter.Values(ATarget, ATransport, TAtlasTrackerValueKind.Projects, '', cWriteTimeoutMs, Result.Projects);
    AWriter.Values(ATarget, ATransport, TAtlasTrackerValueKind.ProjectStates, Trim(AProject), cWriteTimeoutMs,
      Result.ProjectStates);
  end;
end;

end.
