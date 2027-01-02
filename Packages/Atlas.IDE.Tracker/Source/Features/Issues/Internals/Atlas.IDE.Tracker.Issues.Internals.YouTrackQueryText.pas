/// <summary>Suchtexte für YouTrack zusammensetzen (Projekt, Filter) und prüfen, ob ein Text einen Teil schon verlangt
/// (Demands, auch für GitHub).</summary>
/// <remarks>
/// Vor jede Abfrage kommt "project: …", damit sie nur Issues des zugeordneten
/// Projekts findet. Zwei Fälle brauchen mehr als das Voranstellen:
/// - Eine Suche, die selbst ein Projekt nennt (in YouTrack gespeichert, #2439),
///   bleibt unverändert.
/// - „and“ bindet bei YouTrack stärker als „or“: "project: ATL for: me or
///   #Critical" fände auch kritische Issues anderer Projekte. Ein „or“ auf
///   oberster Ebene kommt deshalb in runde Klammern. Eine Sortierung am Ende
///   steht dann vor den Klammern, wo die Grammatik sie erlaubt.
/// Gleiche Felder verbindet YouTrack ohne Operator mit „oder“ (tag: a tag: b);
/// ein ergänzter Filter wird deshalb mit „and“ verbunden.
/// Schlüsselwörter gibt es je Oberflächensprache; erkannt werden Englisch und
/// Deutsch, wie bei den Vorlagen (Atlas.IDE.Tracker.Issues.Internals.Templates).</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackQueryText;

interface

type
  /// <summary>Setzt Suchtexte zusammen.</summary>
  TAtlasYouTrackQueryText = class
  public
    /// <summary>"project: AProject", mit Leerzeichen in geschweiften Klammern; '' ohne Projekt.</summary>
    class function ProjectPart(const AProject: string): string; static;
    /// <summary>AQuery nennt selbst ein Projekt (project:, Projekt:, in:), nicht nur in einem Zitat. Ein
    /// ausgeschlossenes („-project: X“) zählt nicht.</summary>
    class function NamesProject(const AQuery: string): Boolean; static;
    /// <summary>AQuery auf AProject eingegrenzt; unverändert ohne Projekt oder wenn sie selbst eines nennt.</summary>
    class function InProject(const AProject, AQuery: string): string; static;
    /// <summary>AQuery zusätzlich auf AFilter eingegrenzt; die Sortierung von AQuery bleibt.</summary>
    class function Narrowed(const AQuery, AFilter: string): string; static;
    /// <summary>AQuery ohne die Sortierung am Ende.</summary>
    class function WithoutSort(const AQuery: string): string; static;
    /// <summary>AQuery verlangt APart schon, ein Suchwort mit Zitat oder geschweiften Klammern (#3803): weder
    /// ausgeschlossen („-tag: {X}“) noch nur eine Möglichkeit von mehreren („or“, weitere Werte). ARepeatIsOr:
    /// Dasselbe Feld zweimal heißt „oder“ (YouTrack), sonst „und“ (GitHub).</summary>
    class function Demands(const AQuery, APart: string; ARepeatIsOr: Boolean): Boolean; static;
  end;

implementation

uses
  System.Math,
  System.StrUtils,
  System.SysUtils;

const
  /// <summary>Steht für Zeichen, die keine Schlüsselwörter sein können.</summary>
  cHidden = '_';
  /// <summary>Schlüsselwörter für das Projekt.</summary>
  cProjectKeys: array[0..1] of string = ('project:', 'projekt:');
  /// <summary>Kurzform für das Projekt; auch das Ende eigener Feldnamen wie „Gefunden in“.</summary>
  cInKey = 'in:';
  /// <summary>Wörter, nach denen ein neuer Suchbegriff beginnt.</summary>
  cLinkWords: array[0..5] of string = ('and', 'or', 'not', 'und', 'oder', 'nicht');
  /// <summary>Schlüsselwörter der Sortierung.</summary>
  cSortKeys: array[0..3] of string = ('sort by:', 'order by:',
    'sortieren nach:', 'sortiert nach:'); // german-ok: Suchsprache von YouTrack
  /// <summary>Verknüpfung mit „und“.</summary>
  cAnd = ' and ';
  /// <summary>Verknüpfung mit „oder“.</summary>
  cOrWords: array[0..1] of string = ('or', 'oder');

/// <summary>Nach dem Zeichen AChar: AClose ist das Zeichen, das ein offenes Zitat beendet (#0 ohne), ADepth die Tiefe
/// runder Klammern, gezählt nur mit AGroups.</summary>
procedure Advance(AChar: Char; AGroups: Boolean; var AClose: Char; var ADepth: Integer);
begin
  if AClose <> #0 then
  begin
    if AChar = AClose then
    begin
      AClose := #0;
    end;
    Exit;
  end;
  case AChar of
    '"':
      AClose := '"';
    '{':
      AClose := '}';
    '(':
      Inc(ADepth, Ord(AGroups));
    ')':
      ADepth := Max(0, ADepth - 1);
  end;
end;

/// <summary>AQuery klein geschrieben, Zitate und geschweifte Klammern samt Inhalt durch cHidden ersetzt; mit
/// AGroups auch runde Klammern. Die Stellen bleiben dieselben.</summary>
function Masked(const AQuery: string; AGroups: Boolean): string;
var
  mIndex, mDepth: Integer;
  mClose: Char;
  mInside: Boolean;
begin
  Result := AQuery.ToLower;
  mClose := #0;
  mDepth := 0;
  for mIndex := 1 to Length(Result) do
  begin
    // Das öffnende und das schließende Zeichen gehören dazu.
    mInside := (mClose <> #0) or (mDepth > 0);
    Advance(Result[mIndex], AGroups, mClose, mDepth);
    if mInside or (mClose <> #0) or (mDepth > 0) then
    begin
      Result[mIndex] := cHidden;
    end;
  end;
end;

/// <summary>Beginnt an AIndex ein Wort, d. h. steht davor nichts, Leerraum, eine Klammer oder ein Vorzeichen?
/// </summary>
function WordStarts(const AMask: string; AIndex: Integer): Boolean;
begin
  Result := (AIndex = 1) or CharInSet(AMask[AIndex - 1], [' ', #9, '(', '-']);
end;

/// <summary>Erste Stelle ab AFrom, an der das Schlüsselwort AKey in AMask beginnt; 0 ohne.</summary>
function KeyPos(const AMask, AKey: string; AFrom: Integer): Integer;
begin
  Result := Pos(AKey, AMask, AFrom);
  while (Result > 0) and not WordStarts(AMask, Result) do
  begin
    Result := Pos(AKey, AMask, Result + 1);
  end;
end;

/// <summary>Erste Stelle ab AFrom, an der AKey in AMask beginnt und kein Minus davorsteht; 0 ohne. „-project: X“
/// schließt ein Projekt aus und legt keines fest.</summary>
function DemandPos(const AMask, AKey: string; AFrom: Integer): Integer;
begin
  Result := KeyPos(AMask, AKey, AFrom);
  while (Result > 1) and (AMask[Result - 1] = '-') do
  begin
    Result := KeyPos(AMask, AKey, Result + 1);
  end;
end;

/// <summary>Ist vor AIndex in AMask ein Suchbegriff zu Ende (Wert, Gruppe, Verknüpfung oder nichts)? Sonst gehört das
/// Wort davor zum Feldnamen, wie in „Gefunden in: 3.2“.</summary>
function TermEnds(const AMask: string; AIndex: Integer): Boolean;
var
  mBefore, mWord: string;
  mPos: Integer;
begin
  mBefore := TrimRight(Copy(AMask, 1, AIndex - 1));
  if mBefore = '' then
  begin
    Exit(True);
  end;
  mPos := LastDelimiter(' '#9, mBefore);
  mWord := Copy(mBefore, mPos + 1, MaxInt);
  mBefore := TrimRight(Copy(mBefore, 1, mPos));
  Result := (mWord.IndexOfAny([':', '#']) >= 0) or MatchStr(mWord, cLinkWords) or
    CharInSet(mWord[Length(mWord)], ['(', ')', '-', cHidden]) or mBefore.EndsWith(':') or mBefore.EndsWith(',');
end;

/// <summary>Steht in AMask cInKey als Schlüsselwort für das Projekt?</summary>
function HasIn(const AMask: string): Boolean;
var
  mPos: Integer;
begin
  mPos := DemandPos(AMask, cInKey, 1);
  while (mPos > 0) and not TermEnds(AMask, mPos) do
  begin
    mPos := DemandPos(AMask, cInKey, mPos + 1);
  end;
  Result := mPos > 0;
end;

/// <summary>Steht in AQuery ein „or“ außerhalb von Zitaten und, mit AGroups, von runden Klammern?</summary>
function HasOr(const AQuery: string; AGroups: Boolean): Boolean;
var
  mMask, mWord: string;
begin
  Result := False;
  mMask := ' ' + Masked(AQuery, AGroups) + ' ';
  for mWord in cOrWords do
  begin
    Result := Result or (Pos(' ' + mWord + ' ', mMask) > 0);
  end;
end;

/// <summary>Trennt eine Sortierung am Ende von AQuery ab; folgt ihr noch ein Suchbegriff, bleibt sie im Text.
/// </summary>
procedure SplitSort(const AQuery: string; out ABody, ASort: string);
var
  mMask, mKey, mRest: string;
  mPos: Integer;
begin
  ABody := Trim(AQuery);
  ASort := '';
  mMask := Masked(ABody, True);
  for mKey in cSortKeys do
  begin
    mPos := KeyPos(mMask, mKey, 1);
    if mPos > 0 then
    begin
      mRest := Copy(mMask, mPos + Length(mKey), MaxInt);
      if (Pos(':', mRest) = 0) and (Pos('#', mRest) = 0) and not HasOr(mRest, True) then
      begin
        ASort := Trim(Copy(ABody, mPos, MaxInt));
        ABody := Trim(Copy(ABody, 1, mPos - 1));
        Exit;
      end;
    end;
  end;
end;

/// <summary>AParts ohne leere, mit ASeparator verbunden.</summary>
function Joined(const ASeparator: string; const AParts: array of string): string;
var
  mPart: string;
begin
  Result := '';
  for mPart in AParts do
  begin
    if (mPart <> '') and (Result <> '') then
    begin
      Result := Result + ASeparator;
    end;
    Result := Result + mPart;
  end;
end;

/// <summary>AText in runden Klammern; '' bleibt leer.</summary>
function Bracketed(const AText: string): string;
begin
  Result := AText;
  if Result <> '' then
  begin
    Result := '(' + Result + ')';
  end;
end;

/// <summary>Steht das Feld von APart („tag:“) in AQuery außerhalb von Zitaten mehr als einmal?</summary>
function RepeatsField(const AQuery, APart: string): Boolean;
var
  mMask, mField: string;
  mPos: Integer;
begin
  mField := Copy(APart, 1, Pos(':', APart));
  mMask := Masked(AQuery, False);
  mPos := KeyPos(mMask, mField, 1);
  Result := (mField <> '') and (mPos > 0) and (KeyPos(mMask, mField, mPos + 1) > 0);
end;

/// <summary>Steht APart in AQuery für sich (davor Leerraum oder „(“) und ohne weiteren Wert dahinter? Mit einer
/// ausgeschlossenen Gruppe („-(…)“) gilt es nicht als sicher.</summary>
function StandsAlone(const AQuery, APart: string): Boolean;
var
  mPos: Integer;
begin
  mPos := Pos(APart, AQuery);
  Result := (mPos > 1) and not AQuery.Contains('-(') and CharInSet(AQuery[mPos - 1], [' ', '(']) and
    not Copy(AQuery, mPos + Length(APart)).TrimLeft.StartsWith(',');
end;

{ TAtlasYouTrackQueryText }

class function TAtlasYouTrackQueryText.ProjectPart(const AProject: string): string;
begin
  Result := Trim(AProject);
  if Result = '' then
  begin
    Exit;
  end;
  // Kürzel mit Leerzeichen in geschweiften Klammern, wie in der Oberfläche.
  if Pos(' ', Result) > 0 then
  begin
    Result := '{' + Result + '}';
  end;
  Result := 'project: ' + Result;
end;

class function TAtlasYouTrackQueryText.NamesProject(const AQuery: string): Boolean;
var
  mMask, mKey: string;
begin
  mMask := Masked(AQuery, False);
  // Im Zweifel kein Projekt: Dann bleibt die Abfrage auf das zugeordnete begrenzt.
  Result := HasIn(mMask);
  for mKey in cProjectKeys do
  begin
    Result := Result or (DemandPos(mMask, mKey, 1) > 0);
  end;
end;

class function TAtlasYouTrackQueryText.InProject(const AProject, AQuery: string): string;
var
  mProject, mBody, mSort: string;
begin
  Result := AQuery;
  mProject := ProjectPart(AProject);
  if (mProject = '') or NamesProject(AQuery) then
  begin
    Exit;
  end;
  if HasOr(AQuery, True) then
  begin
    SplitSort(AQuery, mBody, mSort);
    Result := Joined(cAnd, [Joined(' ', [mProject, mSort]), Bracketed(mBody)]);
  end
  else if AQuery.StartsWith('(') then
  begin
    // Eine Gruppe ist ein eigener Teil und braucht das „and“.
    Result := mProject + cAnd + AQuery;
  end
  else
  begin
    Result := mProject + ' ' + AQuery;
  end;
end;

class function TAtlasYouTrackQueryText.Narrowed(const AQuery, AFilter: string): string;
var
  mBody, mSort, mFilter, mIgnored: string;
begin
  Result := AQuery;
  SplitSort(AFilter, mFilter, mIgnored);
  if mFilter <> '' then
  begin
    SplitSort(AQuery, mBody, mSort);
    Result := Joined(cAnd, [mSort, Bracketed(mBody), Bracketed(mFilter)]);
  end;
end;

class function TAtlasYouTrackQueryText.WithoutSort(const AQuery: string): string;
var
  mSort: string;
begin
  SplitSort(AQuery, Result, mSort);
end;

class function TAtlasYouTrackQueryText.Demands(const AQuery, APart: string; ARepeatIsOr: Boolean): Boolean;
var
  mQuery, mPart, mGroup: string;
begin
  mQuery := ' ' + AQuery.ToLower + ' ';
  mPart := APart.ToLower;
  mGroup := Bracketed(mPart);
  if (mPart = '') or HasOr(AQuery, True) then
  begin
    Exit(False);
  end;
  Result := (Pos(cAnd + mGroup, mQuery) > 0) or (Pos(' ' + mGroup + cAnd, mQuery) > 0);
  // Ohne „and (…)“ könnte ein „or“ in einer Klammer den Teil zur bloßen Möglichkeit machen.
  if not Result and not HasOr(AQuery, False) and not (ARepeatIsOr and RepeatsField(AQuery, mPart)) then
  begin
    Result := StandsAlone(mQuery, mPart);
  end;
end;

end.
