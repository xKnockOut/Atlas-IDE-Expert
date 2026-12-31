/// <summary>Ähnliche Issues zu einem Entwurf: Suchbegriffe, Rangfolge der Treffer und die Entscheidung je Eingabe, ob
/// gesucht wird; ohne Netz, VCL und IDE.</summary>
/// <remarks>
/// Ähnliche Issues beim Anlegen (#3805, Fehler-Entwürfe #2643), ohne Netz, Uhr, VCL und Open Tools API:
/// - Begriffe: Die Tracker verknüpfen Wörter mit UND und suchen ganze Wörter. Deshalb gehen nur die stärksten Begriffe
///   des Titels hinaus (Bezeichner, dann lange Wörter), und für den Fall ohne Treffer steht mit Wider die stärkere
///   Hälfte bereit; das fängt auch das halbe Wort am Ende beim Tippen ab. Begriffe bestehen nur aus Buchstaben, Ziffern
///   und „_“ und sind klein geschrieben: Aus einem Titel wird nie ein Suchausdruck des Trackers. In Anführungszeichen
///   steht allein der Name einer Ausnahmeklasse.
/// - Ohne brauchbaren Titel gelten Ausnahmetext oder die erste Textzeile der Beschreibung. Was eine Issue-Vorlage
///   mitbringt (Titel-Präfix, Text, Vorbelegung), zählt nie. Ein Fehler-Entwurf bringt seinen Suchtext mit; er gilt,
///   solange der vorgeschlagene Titel steht.
/// - Rangfolge: offene vor erledigten, darin nach gemeinsamen Wortstämmen mit dem Titel des Treffers; seltene zählen
///   mehr. Ein Treffer nur in der Beschreibung bekommt keine Punkte und steht damit hinter Treffern im Titel.
/// - TAtlasNewIssueSimilarWatch sucht nur, wenn sich Begriffe oder Ziel ändern.
/// Gefragt wird über Atlas.IDE.Tracker.Issues.Internals.SearchRun.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.NewIssueSimilar;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue;

type
  /// <summary>Suchbegriffe zu einem Entwurf.</summary>
  TAtlasNewIssueSimilarTerms = record
    /// <summary>Erste Suche; '' = nicht suchen.</summary>
    Query: string;
    /// <summary>Zweite Suche mit weniger Begriffen; '' = keine.</summary>
    Wider: string;
    /// <summary>Wortstämme für die Rangfolge.</summary>
    Stems: TArray<string>;
    /// <summary>Nichts zu suchen.</summary>
    class function None: TAtlasNewIssueSimilarTerms; static;
    /// <summary>Gleiche Suchen; die Stämme zählen nicht.</summary>
    function SameAs(const AOther: TAtlasNewIssueSimilarTerms): Boolean;
  end;

  /// <summary>Begriffe, Rangfolge und Kommentarentwurf.</summary>
  TAtlasNewIssueSimilarity = class
  public const
    /// <summary>Höchstens so viele Treffer zeigt der Dialog.</summary>
    cMaxHits = 5;
    /// <summary>Höchstens so viele Begriffe je Suche.</summary>
    cMaxTerms = 4;
    /// <summary>Höchstens so viele Begriffe der Meldung hinter einer Ausnahmeklasse.</summary>
    cMaxMessageTerms = 3;
    cMinTermLength = 3;
    /// <summary>Ein einzelner Begriff muss länger sein, sonst trifft er zu viel.</summary>
    cMinSingleLength = 5;
    /// <summary>Längeres ist kein Wort (Base64, Hash).</summary>
    cMaxTermLength = 60;
  private
    /// <summary>Begriffe zur Ausnahmeklasse AClass mit der Meldung AMessage.</summary>
    class function TermsOfException(const AClass, AMessage: string): TAtlasNewIssueSimilarTerms; static;
  public
    /// <summary>Begriffe aus einem Titel.</summary>
    class function TermsOf(const ATitle: string): TAtlasNewIssueSimilarTerms; static;
    /// <summary>Begriffe aus der Beschreibung AText: Ausnahmeklasse mit Meldung (auch im Codeblock, nicht als Teil
    /// eines Namens mit Punkt wie ERechnung.pas), sonst die erste Zeile mit Begriffen außerhalb von Überschriften,
    /// Codeblöcken und Faktenzeilen („Methode: `TMain.Laden`“).</summary>
    class function TermsOfText(const AText: string): TAtlasNewIssueSimilarTerms; static;
    /// <summary>Begriffe zum fertigen Suchtext AQuery eines Fehler-Entwurfs (#2643); die Stämme kommen aus ATitle.
    /// </summary>
    class function TermsOfQuery(const AQuery, ATitle: string): TAtlasNewIssueSimilarTerms; static;
    /// <summary>Begriffe des Titels; ohne welche die der Beschreibung.</summary>
    class function TermsFor(const ATitle, ADescription: string): TAtlasNewIssueSimilarTerms; static;
    /// <summary>Rangfolge der Treffer AIssues zu den Stämmen AStems, höchstens cMaxHits, jede Kennung einmal, Erledigte
    /// hinten. Erledigt sagt der Tracker selbst; ohne diese Angabe gilt der Name des Zustands (AProvider,
    /// AEndStates).</summary>
    class function Rank(const AIssues: TArray<TAtlasTrackerIssue>; const AStems: TArray<string>;
      const AProvider: string; const AEndStates: TArray<string>): TArray<TAtlasNewIssueSimilar>; static;
    /// <summary>Kommentarentwurf: Titel, Leerzeile, Beschreibung; Leeres entfällt.</summary>
    class function CommentText(const ATitle, ADescription: string): string; static;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Was eine Eingabe auslöst: nichts, Liste leeren, neu suchen.</summary>
  TAtlasNewIssueSimilarStep = (Keep, Clear, Search);
{$SCOPEDENUMS OFF}

  /// <summary>Entscheidet je Eingabe, ob gesucht wird; ohne Uhr und Netz.</summary>
  TAtlasNewIssueSimilarWatch = class
  private
    FFixedTitle: string;
    FFixedQuery: string;
    /// <summary>Seit Start gab es eine Eingabe; vorher ist jedes Ziel neu.</summary>
    FHasTarget: Boolean;
    FTarget: TAtlasTrackerTarget;
    FTerms: TAtlasNewIssueSimilarTerms;
    /// <summary>Begriffe zu AInput; None ohne Tracker.</summary>
    function TermsOf(const AInput: TAtlasNewIssueSimilarInput): TAtlasNewIssueSimilarTerms;
  public
    /// <summary>Dialog geöffnet; AQuery gilt, solange ATitle im Titel steht ('' = ohne).</summary>
    procedure Start(const ATitle, AQuery: string);
    /// <summary>Eingabe AInput auswerten. ANewTarget: anderer Tracker oder anderes Projekt als bei der letzten Eingabe,
    /// auch bei der ersten; unabhängig vom Ergebnis.</summary>
    function Input(const AInput: TAtlasNewIssueSimilarInput; out ANewTarget: Boolean): TAtlasNewIssueSimilarStep;
    /// <summary>Begriffe der letzten Eingabe.</summary>
    property Terms: TAtlasNewIssueSimilarTerms read FTerms;
    /// <summary>Ziel der letzten Eingabe.</summary>
    property Target: TAtlasTrackerTarget read FTarget;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.Character,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Text.Lines,
  Atlas.Text.Words,
  Atlas.IDE.Tracker.Issues.Internals.IssueWork,
  Atlas.IDE.Tracker.Issues.Internals.KnownErrors,
  Atlas.IDE.Tracker.Issues.Internals.NewIssuePlan;

const
  /// <summary>Wörter, die in Issue-Titeln nichts aussagen, klein und umschrieben; dazu die Füllwörter aus
  /// Atlas.Text.Words. Dort stehen sie nicht, weil sie sonst dem Suchindex des Servers fehlten.</summary>
  cTrackerFillers: array[0..37] of string = (
    'wenn', 'als', 'auch', 'noch', 'nur', 'kein', 'keine', 'bitte', 'sollte', 'kann', 'muss', 'sehr', 'immer',
    'when', 'if', 'not', 'no', 'can', 'cannot', 'should', 'after', 'before', 'while', 'has', 'have', 'was', 'were',
    'into', 'bug', 'fehler', 'problem', 'issue', 'error', 'todo', 'fixme', 'feature', 'wunsch', 'idee');
  /// <summary>Bezeichner stehen vor jedem gewöhnlichen Wort.</summary>
  cIdentifierBonus = 100;
  /// <summary>Leeres Feld eines GitHub-Formulars.</summary>
  cNoResponse = '_No response_';
  cFenceLength = 3;

type
  /// <summary>Ein möglicher Suchbegriff.</summary>
  TCandidate = record
    Word: string;
    Strength: Integer;
    Position: Integer;
  end;

  /// <summary>Ein Treffer mit Punkten und seinem Platz in der Antwort des Trackers.</summary>
  TRated = record
    Issue: TAtlasNewIssueSimilar;
    Points: Integer;
    Position: Integer;
  end;

/// <summary>Füllwort? AFolded klein und umschrieben.</summary>
function IsFiller(const AFolded: string): Boolean;
begin
  Result := TTextWords.IsStopWord(AFolded) or MatchStr(AFolded, cTrackerFillers);
end;

/// <summary>Zeichen eines Bezeichners an der Stelle AIndex von AText; False außerhalb.</summary>
function IsNameChar(const AText: string; AIndex: Integer): Boolean;
begin
  Result := InRange(AIndex, 1, Length(AText)) and (AText[AIndex].IsLetterOrDigit or (AText[AIndex] = '_'));
end;

/// <summary>Stücke aus Buchstaben, Ziffern und „_“ in AText, unverändert. Anders als TTextWords.Words bleibt ein
/// Bezeichner ganz: Die Tracker suchen ganze Wörter.</summary>
function TokensOf(const AText: string): TArray<string>;
var
  mIndex, mStart: Integer;
begin
  Result := nil;
  mStart := 1;
  for mIndex := 1 to Length(AText) + 1 do
  begin
    if IsNameChar(AText, mIndex) then
    begin
      Continue;
    end;
    if mIndex > mStart then
    begin
      Result := Result + [Copy(AText, mStart, mIndex - mStart)];
    end;
    mStart := mIndex + 1;
  end;
end;

/// <summary>Taugt AToken als Suchbegriff: Länge, mindestens ein Buchstabe, kein Füllwort?</summary>
function IsTerm(const AToken: string): Boolean;
var
  mChar: Char;
  mLetter: Boolean;
begin
  mLetter := False;
  for mChar in AToken do
  begin
    mLetter := mLetter or mChar.IsLetter;
  end;
  Result := mLetter and InRange(Length(AToken), TAtlasNewIssueSimilarity.cMinTermLength,
    TAtlasNewIssueSimilarity.cMaxTermLength) and not IsFiller(TTextWords.Folded(AToken));
end;

/// <summary>Stärke eines Begriffs: Länge, für Bezeichner (Großbuchstabe oder „_“ nach dem ersten Zeichen) der Zuschlag.
/// Ziffern zählen nicht, sonst stünde Win64 vor dem eigentlichen Fehler.</summary>
function StrengthOf(const AToken: string): Integer;
var
  mIndex: Integer;
begin
  Result := Length(AToken);
  for mIndex := 2 to Length(AToken) do
  begin
    if AToken[mIndex].IsUpper or (AToken[mIndex] = '_') then
    begin
      Exit(Result + cIdentifierBonus);
    end;
  end;
end;

/// <summary>Begriffe in AText, jeder Wortstamm einmal, in der Reihenfolge des Textes.</summary>
function CandidatesOf(const AText: string): TArray<TCandidate>;
var
  mToken, mStem: string;
  mSeen: TArray<string>;
  mCandidate: TCandidate;
begin
  Result := nil;
  mSeen := nil;
  for mToken in TokensOf(AText) do
  begin
    mStem := TTextWords.Stem(TTextWords.Folded(mToken));
    if not IsTerm(mToken) or MatchStr(mStem, mSeen) then
    begin
      Continue;
    end;
    mSeen := mSeen + [mStem];
    mCandidate.Word := mToken.ToLowerInvariant;
    mCandidate.Strength := StrengthOf(mToken);
    mCandidate.Position := Length(Result);
    Result := Result + [mCandidate];
  end;
end;

/// <summary>Die höchstens AMax stärksten Begriffe in AText, stärkster zuerst, klein geschrieben (AND, OR und NOT wären
/// sonst Operatoren).</summary>
function StrongestOf(const AText: string; AMax: Integer): TArray<string>;
var
  mCandidates: TArray<TCandidate>;
  mIndex: Integer;
begin
  mCandidates := CandidatesOf(AText);
  // Gleich stark: der frühere (TArray.Sort ist nicht stabil).
  TArray.Sort<TCandidate>(mCandidates, TComparer<TCandidate>.Construct(
    function(const ALeft, ARight: TCandidate): Integer
    begin
      Result := CompareValue(ARight.Strength, ALeft.Strength);
      if Result = 0 then
      begin
        Result := CompareValue(ALeft.Position, ARight.Position);
      end;
    end));
  Result := nil;
  SetLength(Result, Min(AMax, Length(mCandidates)));
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := mCandidates[mIndex].Word;
  end;
end;

/// <summary>Wortstämme in AText für die Rangfolge, jeder einmal, ohne Füllwörter. Bezeichner sind zerlegt (TKunde
/// trifft Kunde); mit den Suchbegriffen lassen sie sich deshalb nicht vergleichen.</summary>
function StemsOf(const AText: string): TArray<string>;
var
  mWord, mStem: string;
begin
  Result := nil;
  for mWord in TTextWords.Words(AText) do
  begin
    mStem := TTextWords.Stem(mWord);
    if not IsFiller(mWord) and not MatchStr(mStem, Result) then
    begin
      Result := Result + [mStem];
    end;
  end;
end;

/// <summary>Name einer Ausnahmeklasse: „E“, Großbuchstabe und mindestens zwei weitere Zeichen, darunter ein
/// Kleinbuchstabe (EAccessViolation; nicht ERROR, nicht ENDE)?</summary>
function IsExceptionClass(const AToken: string): Boolean;
const
  cMinClassLength = 4;
var
  mChar: Char;
  mLower: Boolean;
begin
  Result := InRange(Length(AToken), cMinClassLength, TAtlasNewIssueSimilarity.cMaxTermLength) and
    (AToken[1] = 'E') and AToken[2].IsUpper;
  mLower := False;
  for mChar in AToken do
  begin
    mLower := mLower or mChar.IsLower;
    Result := Result and (mChar <> '_');
  end;
  Result := Result and mLower;
end;

/// <summary>Gehört AToken an der Stelle AStart von ALine zu einem Namen mit Punkt (ERechnung.pas, TKunde.EMailSenden)?
/// Der Aufruf eines Konstruktors (EFoo.Create, EFoo.CreateFmt) zählt nicht dazu, der Punkt am Satzende auch nicht.
/// </summary>
function IsPartOfDottedName(const ALine, AToken: string; AStart: Integer): Boolean;
const
  cConstructor = '.Create';
var
  mNext: Integer;
begin
  mNext := AStart + Length(AToken);
  Result := (Copy(ALine, AStart - 1, 1) = '.') and IsNameChar(ALine, AStart - 2);
  if Copy(ALine, mNext, 1) = '.' then
  begin
    Result := (Result or IsNameChar(ALine, mNext + 1)) and
      not SameText(Copy(ALine, mNext, Length(cConstructor)), cConstructor);
  end;
end;

/// <summary>Erste Ausnahmeklasse in ALine; '' ohne.</summary>
function ExceptionClassOf(const ALine: string): string;
var
  mToken: string;
  mStart: Integer;
begin
  mStart := 1;
  for mToken in TokensOf(ALine) do
  begin
    // Zwischen zwei Stücken steht kein Zeichen eines Bezeichners: Der nächste Fund ist dieses Stück.
    mStart := Pos(mToken, ALine, mStart);
    if IsExceptionClass(mToken) and not IsPartOfDottedName(ALine, mToken, mStart) then
    begin
      Exit(mToken);
    end;
    Inc(mStart, Length(mToken));
  end;
  Result := '';
end;

/// <summary>Meldung hinter der Ausnahmeklasse AClass in ALine. Im Text der IDE („… der Klasse EFoo mit der Meldung
/// '…' aufgetreten“) steht sie in Anführungszeichen; hinter einem Doppelpunkt ist es der ganze Rest.</summary>
function MessageAfter(const ALine, AClass: string): string;
const
  cApostrophe = '''';
var
  mOpen, mClose, mColon: Integer;
begin
  Result := Copy(ALine, Pos(AClass, ALine) + Length(AClass), MaxInt);
  mOpen := Pos(cApostrophe, Result);
  mClose := Result.LastIndexOf(cApostrophe) + 1;
  mColon := Pos(':', Result);
  if (mClose > mOpen) and ((mColon = 0) or (mColon > mOpen)) then
  begin
    Result := Copy(Result, mOpen + 1, mClose - mOpen - 1);
  end;
end;

/// <summary>Ist ALine (ohne Leerraum am Rand) Fließtext: keine Überschrift, keine Faktenzeile, kein leeres Feld eines
/// Formulars?</summary>
function IsProse(const ALine: string): Boolean;
begin
  Result := (ALine <> '') and not ALine.StartsWith('#') and not ALine.EndsWith(':') and (Pos(': `', ALine) = 0) and
    not SameText(ALine, cNoResponse);
end;

/// <summary>Führt Buch über den Codeblock, in dem ALine steht; True, wenn ALine dazu gehört. AFence: Zeichen des
/// offenen Blocks, '' außerhalb.</summary>
function InCodeBlock(const ALine: string; var AFence: string): Boolean;
begin
  Result := AFence <> '';
  if Result then
  begin
    if ALine.StartsWith(AFence) then
    begin
      AFence := '';
    end;
  end
  else if ALine.StartsWith('```') or ALine.StartsWith('~~~') then
  begin
    AFence := Copy(ALine, 1, cFenceLength);
    Result := True;
  end;
end;

{ TAtlasNewIssueSimilarTerms }

class function TAtlasNewIssueSimilarTerms.None: TAtlasNewIssueSimilarTerms;
begin
  Result := Default(TAtlasNewIssueSimilarTerms);
end;

function TAtlasNewIssueSimilarTerms.SameAs(const AOther: TAtlasNewIssueSimilarTerms): Boolean;
begin
  Result := (Query = AOther.Query) and (Wider = AOther.Wider);
end;

{ TAtlasNewIssueSimilarity }

class function TAtlasNewIssueSimilarity.TermsOf(const ATitle: string): TAtlasNewIssueSimilarTerms;
var
  mTerms: TArray<string>;
  mCount: Integer;
begin
  Result := TAtlasNewIssueSimilarTerms.None;
  mTerms := StrongestOf(ATitle, cMaxTerms);
  mCount := Length(mTerms);
  if (mCount = 0) or ((mCount = 1) and (Length(mTerms[0]) < cMinSingleLength)) then
  begin
    Exit;
  end;
  Result.Query := string.Join(' ', mTerms);
  Result.Stems := StemsOf(ATitle);
  if (mCount > 2) or ((mCount = 2) and (Length(mTerms[0]) >= cMinSingleLength)) then
  begin
    SetLength(mTerms, (mCount + 1) div 2);
    Result.Wider := string.Join(' ', mTerms);
  end;
end;

class function TAtlasNewIssueSimilarity.TermsOfException(const AClass, AMessage: string): TAtlasNewIssueSimilarTerms;
var
  mMessage: string;
  mTerms: TArray<string>;
begin
  mMessage := TAtlasKnownErrorSignature.CleanMessage(AMessage);
  mTerms := StrongestOf(mMessage, cMaxMessageTerms);
  Result := TAtlasNewIssueSimilarTerms.None;
  Result.Query := Trim('"' + AClass + '" ' + string.Join(' ', mTerms));
  // Mit einem Begriff wäre die zweite Suche dieselbe, nur mit der Klasse träfe sie zu viel.
  if Length(mTerms) > 1 then
  begin
    Result.Wider := '"' + AClass + '" ' + mTerms[0];
  end;
  Result.Stems := StemsOf(AClass + ' ' + mMessage);
end;

class function TAtlasNewIssueSimilarity.TermsOfText(const AText: string): TAtlasNewIssueSimilarTerms;
var
  mLines: TArray<string>;
  mLine, mClass, mFence: string;
begin
  mLines := TTextLines.SplitLines(AText);
  for mLine in mLines do
  begin
    mClass := ExceptionClassOf(mLine);
    if mClass <> '' then
    begin
      Exit(TermsOfException(mClass, MessageAfter(mLine, mClass)));
    end;
  end;
  Result := TAtlasNewIssueSimilarTerms.None;
  mFence := '';
  for mLine in mLines do
  begin
    if not InCodeBlock(mLine.TrimLeft, mFence) and IsProse(Trim(mLine)) then
    begin
      Result := TermsOf(mLine);
      if Result.Query <> '' then
      begin
        Exit;
      end;
    end;
  end;
end;

class function TAtlasNewIssueSimilarity.TermsOfQuery(const AQuery, ATitle: string): TAtlasNewIssueSimilarTerms;
begin
  Result := TAtlasNewIssueSimilarTerms.None;
  Result.Query := AQuery;
  Result.Stems := StemsOf(ATitle);
end;

class function TAtlasNewIssueSimilarity.TermsFor(const ATitle, ADescription: string): TAtlasNewIssueSimilarTerms;
begin
  Result := TermsOf(ATitle);
  if Result.Query = '' then
  begin
    Result := TermsOfText(ADescription);
  end;
end;

/// <summary>Treffer AIssue für den Dialog.</summary>
function SimilarOf(const AIssue: TAtlasTrackerIssue; const AProvider: string;
  const AEndStates: TArray<string>): TAtlasNewIssueSimilar;
begin
  Result := Default(TAtlasNewIssueSimilar);
  Result.Key := AIssue.Key;
  Result.Title := AIssue.Title;
  Result.State := AIssue.State;
  Result.Created := AIssue.Created;
  Result.Resolved := AIssue.Resolved or
    TAtlasTrackerIssueStates.IsResolvedState(AProvider, AIssue.State, AEndStates);
end;

/// <summary>Gewicht des Stamms AStem unter den Titeln ATitles (je Treffer seine Stämme): Je seltener er vorkommt, desto
/// mehr zählt er.</summary>
function WeightOf(const AStem: string; const ATitles: TArray<TArray<string>>): Integer;
var
  mTitle: TArray<string>;
  mFound: Integer;
begin
  mFound := 0;
  for mTitle in ATitles do
  begin
    Inc(mFound, Ord(MatchStr(AStem, mTitle)));
  end;
  Result := Round(100 * (Ln((Length(ATitles) + 1) / (mFound + 1)) + 1));
end;

class function TAtlasNewIssueSimilarity.Rank(const AIssues: TArray<TAtlasTrackerIssue>; const AStems: TArray<string>;
  const AProvider: string; const AEndStates: TArray<string>): TArray<TAtlasNewIssueSimilar>;
var
  mRated: TArray<TRated>;
  mTitles: TArray<TArray<string>>;
  mKeys: TArray<string>;
  mIssue: TAtlasTrackerIssue;
  mStem: string;
  mIndex, mCount, mWeight: Integer;
begin
  mKeys := nil;
  mCount := 0;
  SetLength(mRated, Length(AIssues));
  SetLength(mTitles, Length(AIssues));
  for mIssue in AIssues do
  begin
    if (mIssue.Key <> '') and not MatchText(mIssue.Key, mKeys) then
    begin
      mKeys := mKeys + [mIssue.Key];
      mRated[mCount].Issue := SimilarOf(mIssue, AProvider, AEndStates);
      mRated[mCount].Position := mCount;
      mTitles[mCount] := StemsOf(mIssue.Title);
      Inc(mCount);
    end;
  end;
  SetLength(mRated, mCount);
  SetLength(mTitles, mCount);
  for mStem in AStems do
  begin
    mWeight := WeightOf(mStem, mTitles);
    for mIndex := 0 to mCount - 1 do
    begin
      Inc(mRated[mIndex].Points, mWeight * Ord(MatchStr(mStem, mTitles[mIndex])));
    end;
  end;
  TArray.Sort<TRated>(mRated, TComparer<TRated>.Construct(
    function(const ALeft, ARight: TRated): Integer
    begin
      Result := Ord(ALeft.Issue.Resolved) - Ord(ARight.Issue.Resolved);
      if Result = 0 then
      begin
        Result := CompareValue(ARight.Points, ALeft.Points);
      end;
      if Result = 0 then
      begin
        Result := CompareValue(ALeft.Position, ARight.Position);
      end;
    end));
  Result := nil;
  SetLength(Result, Min(cMaxHits, mCount));
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := mRated[mIndex].Issue;
  end;
end;

class function TAtlasNewIssueSimilarity.CommentText(const ATitle, ADescription: string): string;
var
  mDescription: string;
begin
  Result := Trim(ATitle);
  mDescription := Trim(ADescription);
  if (Result <> '') and (mDescription <> '') then
  begin
    Result := Result + #10#10;
  end;
  Result := Result + mDescription;
end;

{ TAtlasNewIssueSimilarWatch }

procedure TAtlasNewIssueSimilarWatch.Start(const ATitle, AQuery: string);
begin
  FFixedTitle := Trim(ATitle);
  FFixedQuery := AQuery;
  FHasTarget := False;
  FTarget := Default(TAtlasTrackerTarget);
  FTerms := TAtlasNewIssueSimilarTerms.None;
end;

function TAtlasNewIssueSimilarWatch.TermsOf(const AInput: TAtlasNewIssueSimilarInput): TAtlasNewIssueSimilarTerms;
begin
  Result := TAtlasNewIssueSimilarTerms.None;
  if not AInput.Target.Configured then
  begin
    Exit;
  end;
  // Enthalten statt gleich: Die Vorlage setzt einen Vorsatz vor den vorgeschlagenen Titel.
  if (FFixedQuery <> '') and AInput.Title.Contains(FFixedTitle) then
  begin
    Result := TAtlasNewIssueSimilarity.TermsOfQuery(FFixedQuery, AInput.OwnTitle);
  end
  else
  begin
    Result := TAtlasNewIssueSimilarity.TermsFor(AInput.OwnTitle, AInput.OwnText);
  end;
end;

function TAtlasNewIssueSimilarWatch.Input(const AInput: TAtlasNewIssueSimilarInput;
  out ANewTarget: Boolean): TAtlasNewIssueSimilarStep;
var
  mTerms: TAtlasNewIssueSimilarTerms;
begin
  mTerms := TermsOf(AInput);
  ANewTarget := not FHasTarget or not TAtlasNewIssuePlan.SameTracker(AInput.Target, FTarget);
  if mTerms.Query = '' then
  begin
    Result := TAtlasNewIssueSimilarStep.Clear;
  end
  else if not ANewTarget and mTerms.SameAs(FTerms) then
  begin
    Result := TAtlasNewIssueSimilarStep.Keep;
  end
  else
  begin
    Result := TAtlasNewIssueSimilarStep.Search;
  end;
  FHasTarget := True;
  FTarget := AInput.Target;
  FTerms := mTerms;
end;

end.
