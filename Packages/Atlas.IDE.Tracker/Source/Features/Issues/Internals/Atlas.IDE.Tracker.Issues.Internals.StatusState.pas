/// <summary>Zustand des aktuellen Issues im Statusfeld, ohne VCL und Open Tools API.</summary>
/// <remarks>
/// Zustand des aktuellen Issues im Statusfeld (#2124, issues.statusState),
/// ohne VCL und Open Tools API:
/// - Feldtext „ATL-2052 · In Bearbeitung · 1:25“ (Text): Teile ohne Wert
///   entfallen; lange Zustände kürzt Short auf cMaxState Zeichen mit „…“, der
///   volle Name steht im Hinweis.
/// - Einträge des Menüs (Entries): unter einer Zustandsmaschine die erlaubten
///   Übergänge („Zur Prüfung geben → Zur Prüfung“, wenn das Ziel unter den
///   Werten des Feldes bekannt ist), sonst die Werte des Zustandsfeldes außer
///   dem aktuellen.
/// - Einträge der Befehlspalette (Matching, RowCaption): „ATL-2052: Zur
///   Prüfung geben“, sobald jedes Wort der Eingabe im Eintrag vorkommt;
///   Kennung „atlas.issueState:&lt;n&gt;“ (RowId, IndexOf). Leere Eingabe zeigt
///   nichts, damit die Befehle vorn bleiben.
/// - Änderung zu einem Eintrag (Change) mit optionalem Kommentar und der
///   danach bekannte Zustand (After).
/// - Rechte im Tracker (#2437, TAtlasIssueStateLocks): Ohne „Issue
///   bearbeiten“ ist im Menü (MenuRows) alles außer „Beenden …“ grau, ohne
///   „Kommentar schreiben“ nur „Mit Kommentar …“; der Grund steht einmal als
///   graue Zeile darüber.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.StatusState;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Contract.Transitions,
  Atlas.IDE.Tracker.Issues.Contract.Workflow;

type
{$SCOPEDENUMS ON}
  /// <summary>Zeile über den Einträgen des Menüs: keine, Lesen gescheitert, keine Übergänge.</summary>
  TAtlasIssueStateMenuNote = (None, Failed, Empty);
  /// <summary>Was ein neuer Stand aus „Meine Issues“ bewirkt: anderes Issue (neu lesen), neuerer Zustand aus der
  /// Liste, einmal nachlesen (erst später eingeschaltet), nichts.</summary>
  TAtlasIssueStateUpdate = (NewIssue, NewState, ReadLate, Keep);
  /// <summary>Zeile des Menüs: Hinweis (grau), Übergang bzw. Wert, Trennlinie, „Mit Kommentar …“, „Beenden …“.
  /// </summary>
  TAtlasIssueStateMenuKind = (Note, Entry, Line, Comment, Finish);
{$SCOPEDENUMS OFF}

  /// <summary>Eintrag des Menüs: ein Übergang (Transition.Id gesetzt) oder ein Wert des Zustandsfeldes (State).
  /// </summary>
  TAtlasIssueStateEntry = record
    Caption: string;
    Transition: TAtlasTrackerTransition;
    State: string;
    /// <summary>Eintrag für den Übergang ATransition.</summary>
    class function ForTransition(const ATransition: TAtlasTrackerTransition;
      const AStates: TArray<string>): TAtlasIssueStateEntry; static;
    /// <summary>Eintrag für den Zustand AState ohne Übergang.</summary>
    class function ForState(const AState: string): TAtlasIssueStateEntry; static;
  end;

  /// <summary>Warum der Zustand des Issues gesperrt ist (#2437, Rechte im Tracker); '' = frei.</summary>
  TAtlasIssueStateLocks = record
    /// <summary>Grund für jeden Wechsel.</summary>
    Change: string;
    /// <summary>Grund für einen Wechsel mit Kommentar; er braucht beide Rechte.</summary>
    Comment: string;
    /// <summary>Sperren am Issue aus AAsk nach ARights; nil = alles frei. Bei GitHub ist der Zustand ein Label, oder er
    /// steht nach AOptions im Projekt (#2134): Dort gelten eigene Rechte.</summary>
    class function Create(const ARights: IAtlasTrackerRights; const AAsk: TAtlasTrackerRightAsk;
      const AOptions: TAtlasTrackerSyncOptions): TAtlasIssueStateLocks; static;
    /// <summary>Grund für einen Wechsel mit dem Kommentar AComment (leer = ohne).</summary>
    function ReasonFor(const AComment: string): string;
  end;

  /// <summary>Zeile des Menüs am Statusfeld.</summary>
  TAtlasIssueStateMenuRow = record
    /// <summary>Art der Zeile.</summary>
    Kind: TAtlasIssueStateMenuKind;
    /// <summary>Text; '' bei der Trennlinie.</summary>
    Caption: string;
    /// <summary>Nummer des Eintrags bei Entry, sonst -1.</summary>
    Index: Integer;
    /// <summary>Bedienbar; sonst grau.</summary>
    Enabled: Boolean;
    /// <summary>Zeile der Art AKind mit Text ACaption, ohne Nummer.</summary>
    class function Create(AKind: TAtlasIssueStateMenuKind; const ACaption: string;
      AEnabled: Boolean): TAtlasIssueStateMenuRow; static;
  end;

  TAtlasIssueStatus = class
  public const
    /// <summary>Längere Zustände kürzt das Statusfeld.</summary>
    cMaxState = 24;
    cSeparator = ' · ';
    /// <summary>Anfang der Kennung eines Eintrags in der Befehlspalette.</summary>
    cRowPrefix = 'atlas.issueState:';
  public
    /// <summary>AState höchstens cMaxState Zeichen, sonst gekürzt mit „…“.</summary>
    class function Short(const AState: string): string; static;
    /// <summary>„Kennung · Zustand · Zeit“; leere Teile entfallen, der Zustand gekürzt.</summary>
    class function Text(const AKey, AState, AClock: string): string; static;
    /// <summary>Unter einer Zustandsmaschine die Übergänge von ARules, sonst die Werte AStates außer ACurrent.
    /// </summary>
    class function Entries(const ARules: TAtlasTrackerStateRules; const AStates: TArray<string>;
      const ACurrent: string): TArray<TAtlasIssueStateEntry>; static;
    /// <summary>Text der Zeile in der Befehlspalette: „Kennung: Eintrag“.</summary>
    class function RowCaption(const AKey: string; const AEntry: TAtlasIssueStateEntry): string; static;
    /// <summary>Kennung der Zeile zum Eintrag AIndex.</summary>
    class function RowId(AIndex: Integer): string; static;
    /// <summary>Nummern der Einträge, deren Zeile für AKey alle Wörter von APattern enthält; nil bei leerer Eingabe
    /// oder ohne Issue.</summary>
    class function Matching(const AKey: string; const AEntries: TArray<TAtlasIssueStateEntry>;
      const APattern: string): TArray<Integer>; static;
    /// <summary>Nummer des Eintrags zur Kennung einer Zeile; -1, wenn sie nicht von RowId stammt.</summary>
    class function IndexOf(const AId: string): Integer; static;
    /// <summary>Änderung für AEntry: Übergang (mit AFieldId) bzw. Wert im Zustandsfeld aus AOptions (GitHub: Label oder
    /// Projekt), dazu der Kommentar AComment mit seiner Sichtbarkeit.</summary>
    class function Change(const AEntry: TAtlasIssueStateEntry; const AOptions: TAtlasTrackerSyncOptions;
      const AFieldId: string; const AComment: TAtlasTrackerWrite): TAtlasTrackerWrite; static;
    /// <summary>Zustand nach AEntry: der Wert bzw. das bekannte Ziel des Übergangs unter AStates; '' unbekannt.
    /// </summary>
    class function After(const AEntry: TAtlasIssueStateEntry; const AStates: TArray<string>): string; static;
    /// <summary>Kennung im Feld: das Issue AIssueKey, sonst das der Zeiterfassung ATimeKey.</summary>
    class function FieldKey(const AIssueKey, ATimeKey: string): string; static;
    /// <summary>Bleibt das Feld leer? Ohne Kennung AKey oder ohne Zustand AState und ohne Zeiterfassung ATimeKey.
    /// </summary>
    class function Hidden(const AKey, AState, ATimeKey: string): Boolean; static;
    /// <summary>Zeile über den Einträgen: Lesen gescheitert (ASucceeded False) oder keine Einträge (ACount 0).
    /// </summary>
    class function MenuNote(ASucceeded: Boolean; ACount: Integer): TAtlasIssueStateMenuNote; static;
    /// <summary>Zeilen des Menüs zu AEntries: ein Hinweis, wenn das Lesen scheiterte (ASucceeded False) oder kein
    /// Übergang erlaubt ist, die Einträge, „Mit Kommentar …“ und „Beenden …“; was ALocks sperrt, ist grau.</summary>
    class function MenuRows(ASucceeded: Boolean; const AEntries: TArray<TAtlasIssueStateEntry>;
      const ALocks: TAtlasIssueStateLocks): TArray<TAtlasIssueStateMenuRow>; static;
    /// <summary>Eintrag AIndex aus AEntries; außerhalb (auch -1: keiner gewählt) ein leerer Eintrag.</summary>
    class function EntryAt(const AEntries: TArray<TAtlasIssueStateEntry>; AIndex: Integer): TAtlasIssueStateEntry;
      static;
    /// <summary>Texte der Einträge für die Auswahl im Dialog.</summary>
    class function Captions(const AEntries: TArray<TAtlasIssueStateEntry>): TArray<string>; static;
    /// <summary>Neuer Stand aus „Meine Issues“: ASame dasselbe Issue, AListState/AState gemerkter und neuer
    /// Zustand der Liste (ohne Groß-/Kleinschreibung), ANeverRead noch nie gelesen, APending laufende Lesevorgänge,
    /// AShows Zustand eingeschaltet.</summary>
    class function Update(ASame: Boolean; const AListState, AState: string; ANeverRead: Boolean; APending: Integer;
      AShows: Boolean): TAtlasIssueStateUpdate; static;
    /// <summary>Melder des Issues für die Rechte (#2437): AAuthor aus „Meine Issues“; steht dasselbe Issue (ASame)
    /// dort nicht mehr, bleibt AKnown. '' unbekannt.</summary>
    class function AuthorOf(ASame: Boolean; const AKnown, AAuthor: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Internals.Rights,
  Atlas.IDE.Tracker.Issues.Internals.SyncPlan,
  Atlas.IDE.Tracker.Issues.Internals.Texts;

{ TAtlasIssueStateEntry }

class function TAtlasIssueStateEntry.ForTransition(const ATransition: TAtlasTrackerTransition;
  const AStates: TArray<string>): TAtlasIssueStateEntry;
begin
  Result := Default(TAtlasIssueStateEntry);
  Result.Transition := ATransition;
  Result.Caption := ATransition.ChoiceText(AStates);
end;

class function TAtlasIssueStateEntry.ForState(const AState: string): TAtlasIssueStateEntry;
begin
  Result := Default(TAtlasIssueStateEntry);
  Result.State := AState;
  Result.Caption := AState;
end;

{ TAtlasIssueStateLocks }

class function TAtlasIssueStateLocks.Create(const ARights: IAtlasTrackerRights;
  const AAsk: TAtlasTrackerRightAsk; const AOptions: TAtlasTrackerSyncOptions): TAtlasIssueStateLocks;
var
  mLocks: TAtlasTrackerWriteLocks;
begin
  mLocks := TAtlasTrackerSyncPlan.WriteLocks(ARights, AAsk, AOptions, nil);
  Result.Change := mLocks.State;
  Result.Comment := mLocks.State;
  if Result.Comment = '' then
  begin
    Result.Comment := mLocks.Comment;
  end;
end;

function TAtlasIssueStateLocks.ReasonFor(const AComment: string): string;
begin
  Result := Change;
  if Trim(AComment) <> '' then
  begin
    Result := Comment;
  end;
end;

{ TAtlasIssueStateMenuRow }

class function TAtlasIssueStateMenuRow.Create(AKind: TAtlasIssueStateMenuKind; const ACaption: string;
  AEnabled: Boolean): TAtlasIssueStateMenuRow;
begin
  Result.Kind := AKind;
  Result.Caption := ACaption;
  Result.Index := -1;
  Result.Enabled := AEnabled;
end;

{ TAtlasIssueStatus }

class function TAtlasIssueStatus.Short(const AState: string): string;
begin
  Result := Trim(AState);
  if Length(Result) > cMaxState then
  begin
    Result := TrimRight(Copy(Result, 1, cMaxState - 1)) + '…';
  end;
end;

class function TAtlasIssueStatus.Text(const AKey, AState, AClock: string): string;
var
  mParts: TArray<string>;
begin
  mParts := nil;
  if Trim(AKey) <> '' then
  begin
    mParts := mParts + [Trim(AKey)];
  end;
  if Short(AState) <> '' then
  begin
    mParts := mParts + [Short(AState)];
  end;
  if Trim(AClock) <> '' then
  begin
    mParts := mParts + [Trim(AClock)];
  end;
  Result := string.Join(cSeparator, mParts);
end;

class function TAtlasIssueStatus.Entries(const ARules: TAtlasTrackerStateRules; const AStates: TArray<string>;
  const ACurrent: string): TArray<TAtlasIssueStateEntry>;
var
  mTransition: TAtlasTrackerTransition;
  mState: string;
begin
  Result := nil;
  if ARules.StateMachine then
  begin
    for mTransition in ARules.Transitions do
    begin
      Result := Result + [TAtlasIssueStateEntry.ForTransition(mTransition, AStates)];
    end;
    Exit;
  end;
  for mState in AStates do
  begin
    if (Trim(mState) <> '') and not SameText(Trim(mState), Trim(ACurrent)) then
    begin
      Result := Result + [TAtlasIssueStateEntry.ForState(Trim(mState))];
    end;
  end;
end;

/// <summary>Jedes Wort von APattern kommt in AText vor (ohne Groß- und Kleinschreibung); False bei leerem Muster.
/// </summary>
function MatchesAll(const AText, APattern: string): Boolean;
var
  mWord, mText: string;
  mAny: Boolean;
begin
  mText := LowerCase(AText);
  mAny := False;
  for mWord in LowerCase(APattern).Split([' '], TStringSplitOptions.ExcludeEmpty) do
  begin
    if Pos(mWord, mText) = 0 then
    begin
      Exit(False);
    end;
    mAny := True;
  end;
  Result := mAny;
end;

class function TAtlasIssueStatus.RowCaption(const AKey: string; const AEntry: TAtlasIssueStateEntry): string;
begin
  Result := Trim(AKey) + ': ' + AEntry.Caption;
end;

class function TAtlasIssueStatus.RowId(AIndex: Integer): string;
begin
  Result := cRowPrefix + IntToStr(AIndex);
end;

class function TAtlasIssueStatus.Matching(const AKey: string; const AEntries: TArray<TAtlasIssueStateEntry>;
  const APattern: string): TArray<Integer>;
var
  mIndex: Integer;
begin
  Result := nil;
  if Trim(AKey) = '' then
  begin
    Exit;
  end;
  for mIndex := 0 to High(AEntries) do
  begin
    if MatchesAll(RowCaption(AKey, AEntries[mIndex]), APattern) then
    begin
      Result := Result + [mIndex];
    end;
  end;
end;

class function TAtlasIssueStatus.IndexOf(const AId: string): Integer;
begin
  Result := -1;
  if AId.StartsWith(cRowPrefix) then
  begin
    Result := StrToIntDef(Copy(AId, Length(cRowPrefix) + 1, MaxInt), -1);
  end;
end;

class function TAtlasIssueStatus.Change(const AEntry: TAtlasIssueStateEntry; const AOptions: TAtlasTrackerSyncOptions;
  const AFieldId: string; const AComment: TAtlasTrackerWrite): TAtlasTrackerWrite;
begin
  Result := AComment;
  Result.Comment := Trim(AComment.Comment);
  Result.StateField := AOptions.StateField;
  Result.GitHub := AOptions.GitHub;
  // In ein Projekt aufgenommen wird nur beim Beginnen.
  Result.GitHub.AddToProject := False;
  if AEntry.Transition.Id <> '' then
  begin
    Result.Transition := AEntry.Transition;
    Result.FieldId := AFieldId;
  end
  else
  begin
    Result.State := AEntry.State;
  end;
end;

class function TAtlasIssueStatus.After(const AEntry: TAtlasIssueStateEntry; const AStates: TArray<string>): string;
begin
  Result := AEntry.State;
  if AEntry.Transition.Id <> '' then
  begin
    Result := AEntry.Transition.TargetOf(AStates);
  end;
end;

class function TAtlasIssueStatus.FieldKey(const AIssueKey, ATimeKey: string): string;
begin
  Result := AIssueKey;
  if Result = '' then
  begin
    Result := ATimeKey;
  end;
end;

class function TAtlasIssueStatus.Hidden(const AKey, AState, ATimeKey: string): Boolean;
begin
  Result := (AKey = '') or ((AState = '') and (ATimeKey = ''));
end;

class function TAtlasIssueStatus.MenuNote(ASucceeded: Boolean; ACount: Integer): TAtlasIssueStateMenuNote;
begin
  if not ASucceeded then
  begin
    Result := TAtlasIssueStateMenuNote.Failed;
  end
  else if ACount = 0 then
  begin
    Result := TAtlasIssueStateMenuNote.Empty;
  end
  else
  begin
    Result := TAtlasIssueStateMenuNote.None;
  end;
end;

/// <summary>Graue Zeile AText; ein &amp; darin ist keine Zugriffstaste.</summary>
function NoteRow(const AText: string): TAtlasIssueStateMenuRow;
begin
  Result := TAtlasIssueStateMenuRow.Create(TAtlasIssueStateMenuKind.Note, AText.Replace('&', '&&'), False);
end;

/// <summary>Zeile über den Einträgen: der Grund der Sperre, sonst der Hinweis zum Lesen; leer = keine.</summary>
function HeadRows(ANote: TAtlasIssueStateMenuNote; const AReason: string): TArray<TAtlasIssueStateMenuRow>;
begin
  Result := nil;
  if AReason <> '' then
  begin
    Result := [NoteRow(AReason)];
  end
  else if ANote = TAtlasIssueStateMenuNote.Failed then
  begin
    Result := [NoteRow(TAtlasWorkflowMessages.Text(TAtlasWorkflowMessageId.StatusMenuFailed))];
  end
  else if ANote = TAtlasIssueStateMenuNote.Empty then
  begin
    Result := [NoteRow(TAtlasWorkflowMessages.Text(TAtlasWorkflowMessageId.StatusMenuNone))];
  end;
end;

/// <summary>Zeilen nach der Trennlinie: „Mit Kommentar …“, darüber der Grund, wenn nur der Kommentar gesperrt ist,
/// und „Beenden …“.</summary>
function CommandRows(const ALocks: TAtlasIssueStateLocks): TArray<TAtlasIssueStateMenuRow>;
begin
  Result := nil;
  if (ALocks.Change = '') and (ALocks.Comment <> '') then
  begin
    Result := [NoteRow(ALocks.Comment)];
  end;
  Result := Result + [TAtlasIssueStateMenuRow.Create(TAtlasIssueStateMenuKind.Comment,
    TAtlasWorkflowMessages.Text(TAtlasWorkflowMessageId.StatusMenuComment), ALocks.Comment = ''),
    TAtlasIssueStateMenuRow.Create(TAtlasIssueStateMenuKind.Finish,
    TAtlasWorkflowMessages.Text(TAtlasWorkflowMessageId.StatusMenuEnd), True)];
end;

class function TAtlasIssueStatus.MenuRows(ASucceeded: Boolean; const AEntries: TArray<TAtlasIssueStateEntry>;
  const ALocks: TAtlasIssueStateLocks): TArray<TAtlasIssueStateMenuRow>;
var
  mRow: TAtlasIssueStateMenuRow;
  mIndex: Integer;
begin
  Result := HeadRows(MenuNote(ASucceeded, Length(AEntries)), ALocks.Change);
  for mIndex := 0 to High(AEntries) do
  begin
    mRow := TAtlasIssueStateMenuRow.Create(TAtlasIssueStateMenuKind.Entry, AEntries[mIndex].Caption,
      ALocks.Change = '');
    mRow.Index := mIndex;
    Result := Result + [mRow];
  end;
  Result := Result + [TAtlasIssueStateMenuRow.Create(TAtlasIssueStateMenuKind.Line, '', False)] +
    CommandRows(ALocks);
end;

class function TAtlasIssueStatus.EntryAt(const AEntries: TArray<TAtlasIssueStateEntry>;
  AIndex: Integer): TAtlasIssueStateEntry;
begin
  Result := Default(TAtlasIssueStateEntry);
  if (AIndex >= 0) and (AIndex <= High(AEntries)) then
  begin
    Result := AEntries[AIndex];
  end;
end;

class function TAtlasIssueStatus.Captions(const AEntries: TArray<TAtlasIssueStateEntry>): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AEntries));
  for mIndex := 0 to High(AEntries) do
  begin
    Result[mIndex] := AEntries[mIndex].Caption;
  end;
end;

class function TAtlasIssueStatus.Update(ASame: Boolean; const AListState, AState: string; ANeverRead: Boolean;
  APending: Integer; AShows: Boolean): TAtlasIssueStateUpdate;
begin
  if not ASame then
  begin
    Result := TAtlasIssueStateUpdate.NewIssue;
  end
  else if not SameText(AListState, AState) then
  begin
    Result := TAtlasIssueStateUpdate.NewState;
  end
  else if ANeverRead and (APending = 0) and AShows then
  begin
    Result := TAtlasIssueStateUpdate.ReadLate;
  end
  else
  begin
    Result := TAtlasIssueStateUpdate.Keep;
  end;
end;

class function TAtlasIssueStatus.AuthorOf(ASame: Boolean; const AKnown, AAuthor: string): string;
begin
  Result := AAuthor;
  if ASame and (AAuthor = '') then
  begin
    Result := AKnown;
  end;
end;

end.
