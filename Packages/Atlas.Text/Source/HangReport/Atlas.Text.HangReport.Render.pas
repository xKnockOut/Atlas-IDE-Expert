/// <summary>Schreibt die Auswertung der Hänger eines Diagnosepakets (#3636) als Markdown, deutsch oder
/// englisch.</summary>
/// <remarks>
/// Text der Auswertung des Diagnosepakets (#3636) als Markdown, deutsch oder englisch: Kopf mit Version, Sitzungen
/// und Zeit, die Ursachen in Atlas nach Gesamtzeit mit Urteil (neu, bekannt, behoben in Version x), der Abschnitt
/// „Nicht in Atlas lösbar“ und Hinweise (kein Atlas-Rahmen im Protokoll, fehlende Symbole, nicht nutzbare
/// known-hangs.json). Issue-Nummern sind Links. Der Text nennt nur, was im Paket steht (Aktionen, Zeiten, Rahmen,
/// Modulnamen), nie Fenstertitel, Pfade oder Namen (#1478, #3373).</remarks>
unit Atlas.Text.HangReport.Render;

interface

uses
  Atlas.Text.HangReport.Contract;

type
  THangRender = class
  public const
    /// <summary>Adresse der Issues; die Nummer wird angehängt.</summary>
    cIssueUrl = 'https://github.com/xKnockOut/Atlas-IDE-Expert/issues/';
  public
    /// <summary>Die Auswertung als Markdown; AEnglish wählt die Sprache.</summary>
    class function Text(const AAnalysis: THangAnalysis; AEnglish: Boolean): string; static;
    /// <summary>Text ohne Markdown für ein Textfeld (Fenster, Zwischenablage): Überschriftszeichen, Fettdruck,
    /// Code- und Zitatzeichen entfallen, [#12](Adresse) wird zu #12. Die Adressen liefert Issues.</summary>
    class function Plain(const AMarkdown: string): string; static;
    /// <summary>Nummern der Issues, die die Auswertung nennt (jede einmal, in der Reihenfolge der Gruppen).</summary>
    class function Issues(const AAnalysis: THangAnalysis): TArray<Integer>; static;
    /// <summary>Dauer lesbar: 800 ms, 29,6 s (englisch 29.6 s), 2 min 5 s, 1 h 2 min.</summary>
    class function Duration(AMs: Int64; AEnglish: Boolean): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.StrUtils,
  System.Generics.Collections;

const
  cSecondMs = 1000;
  cMinuteMs = 60000;
  cHourMs = 3600000;
  cMillisecondsFormat = '%d ms';
  cSecondsFormat = '%d%s%d s';
  cMinutesFormat = '%d min %d s';
  cHoursFormat = '%d h %d min';
  // Auszeichnung, die Plain entfernt.
  cHeadingMark = '#';
  cQuoteMark = '> ';
  cBoldMark = '**';
  cCodeMark = '`';
  cLinkOpen = '[';
  cLinkMiddle = '](';
  cLinkClose = ')';

type
  /// <summary>Ein Text in beiden Sprachen (Atlas.Text kennt Atlas.Common und damit TAtlasText nicht).</summary>
  THangText = record
    De: string;
    En: string;
  end;

{$SCOPEDENUMS ON}
  THangTextId = (Title, Summary, VersionUnknown, SessionOne, SessionMany, HangOne, HangMany, TogetherSummary,
    CountLine, CountOne, CountMany, Times, Frames, Memory, AddressSpace, NoHangs, CausesInAtlas, NotSolvable,
    NoAtlasInStack, NoActionNamed, VerdictNew, VerdictKnown, VerdictKnownStill, VerdictFixed, VerdictNotAtlas, VerdictUnclear,
    AdviceGone, AdviceGoneNoVersion, AdviceStill, AdviceNew, AdviceNotAtlas, KnownNote, NotLoaded, NotesHeader,
    NoCaller, NeedsSymbols);
{$SCOPEDENUMS OFF}

const
  cTexts: array[THangTextId] of THangText = (
    (De: '## Auswertung des Diagnosepakets: Hänger'; En: '## Diagnostic package: hangs'),
    (De: 'Atlas %s'; En: 'Atlas %s'),
    (De: 'Version unbekannt'; En: 'version unknown'),
    (De: 'Sitzung'; En: 'session'),
    (De: 'Sitzungen'; En: 'sessions'),
    (De: 'Hänger'; En: 'hang'),
    (De: 'Hänger'; En: 'hangs'),
    (De: ', zusammen '; En: ', together '),
    (De: '%d %s, zusammen %s, längster %s'; En: '%d %s, together %s, longest %s'),
    (De: 'Hänger'; En: 'hang'),
    (De: 'Hänger'; En: 'hangs'),
    (De: 'Zeitpunkte: '; En: 'Times: '),
    (De: 'Atlas-Rahmen: '; En: 'Atlas frames: '),
    (De: 'Speicher beim längsten Hänger: '; En: 'Memory during the longest hang: '),
    (De: 'Adressraum'; En: 'address space'),
    (De: 'Keine Hänger im Paket.'; En: 'No hangs in the package.'),
    (De: '### Ursachen in Atlas, längste Gesamtzeit zuerst'; En: '### Causes in Atlas, longest total time first'),
    (De: '### Nicht in Atlas lösbar'; En: '### Not solvable in Atlas'),
    (De: 'Ohne Atlas im Aufrufstapel'; En: 'No Atlas in the call stack'),
    (De: 'Atlas beteiligt, ohne Aktion'; En: 'Atlas involved, no action named'),
    (De: 'neu'; En: 'new'),
    (De: 'bekannt'; En: 'known'),
    (De: ', behoben in Version %s, tritt in Version %s trotzdem auf';
     En: ', fixed in version %s, but occurs in version %s anyway'),
    (De: 'behoben in Version %s'; En: 'fixed in version %s'),
    (De: 'nicht Atlas'; En: 'not Atlas'),
    (De: 'unklar'; En: 'unclear'),
    (De: 'Das Paket stammt aus Version %s: nach dem Update auf %s oder neuer ist das weg.';
     En: 'The package comes from version %s: after the update to %s or newer this is gone.'),
    (De: 'Stammt das Paket aus einer älteren Version als %s, ist das nach dem Update weg.';
     En: 'If the package comes from a version older than %s, this is gone after the update.'),
    (De: 'Die Behebung greift hier nicht: bitte am Issue melden und das Diagnosepaket anhängen.';
     En: 'The fix does not take effect here: please report it on the issue and attach the diagnostic package.'),
    (De: 'Noch nicht bekannt. Bitte als Issue melden und das Diagnosepaket anhängen.';
     En: 'Not known yet. Please report it as an issue and attach the diagnostic package.'),
    (De: 'Atlas steht nicht im Aufrufstapel: Die Zeit geht an die IDE oder andere Software.';
     En: 'Atlas is not in the call stack: the time goes to the IDE or other software.'),
    (De: 'known-hangs.json ist nicht nutzbar (%s). Die Auswertung läuft ohne Urteile „bekannt“, „behoben“ und ' +
      '„nicht Atlas“ weiter.';
     En: 'known-hangs.json is not usable (%s). The analysis goes on without the verdicts “known”, “fixed” and ' +
      '“not Atlas”.'),
    (De: 'nicht geladen'; En: 'not loaded'),
    (De: '### Hinweise'; En: '### Notes'),
    (De: '- Bei %d Ursache(n) nennt das Protokoll Atlas, aber keinen Atlas-Rahmen im Aufrufstapel. Mit ' +
      'eingeschaltetem Diagnosemodus nennt der Bericht „Plugin-Zeiten“ (Fenster „Atlas-Diagnose“, „Bericht ' +
      'kopieren“) die Atlas-Rahmen; ein neues Paket nach dem nächsten Hänger hilft dann weiter.';
     En: '- For %d cause(s) the log names Atlas but no Atlas frame in the call stack. With the diagnostic mode ' +
      'switched on, the “Plugin timings” report (window “Atlas diagnostics”, “Copy report”) names the Atlas ' +
      'frames; a new package after the next hang then helps.'),
    (De: '- Bekannte Ursachen, die Routinen nennen, ließen sich ohne Symbole (Map-Datei des Builds) nicht prüfen.';
     En: '- Known causes that name routines could not be checked without symbols (the map file of the build).'));

/// <summary>Text AId in der gewählten Sprache.</summary>
function Say(AEnglish: Boolean; AId: THangTextId): string;
begin
  Result := cTexts[AId].De;
  if AEnglish then
  begin
    Result := cTexts[AId].En;
  end;
end;

/// <summary>Text AId mit Platzhaltern wie Format.</summary>
function SayFmt(AEnglish: Boolean; AId: THangTextId; const AArgs: array of const): string;
begin
  Result := Format(Say(AEnglish, AId), AArgs);
end;

/// <summary>Deutscher oder englischer Text aus der Datei der bekannten Ursachen.</summary>
function Pick(AEnglish: Boolean; const AGerman, AEnglishText: string): string;
begin
  Result := AGerman;
  if AEnglish then
  begin
    Result := AEnglishText;
  end;
end;

function IssueLink(AIssue: Integer): string;
begin
  Result := Format('[#%d](%s%d)', [AIssue, THangRender.cIssueUrl, AIssue]);
end;

/// <summary>AOne bei genau einem Stück, sonst AMany.</summary>
function Plural(ACount: Integer; AEnglish: Boolean; AOne, AMany: THangTextId): string;
begin
  if ACount = 1 then
  begin
    Result := Say(AEnglish, AOne);
  end
  else
  begin
    Result := Say(AEnglish, AMany);
  end;
end;

/// <summary>[Text](Adresse) wird zu Text.</summary>
function WithoutLinks(const AText: string): string;
var
  mOpen, mMiddle, mClose: Integer;
begin
  Result := AText;
  mOpen := Pos(cLinkOpen, Result);
  while mOpen > 0 do
  begin
    mMiddle := PosEx(cLinkMiddle, Result, mOpen + 1);
    mClose := 0;
    if mMiddle > 0 then
    begin
      mClose := PosEx(cLinkClose, Result, mMiddle + Length(cLinkMiddle));
    end;
    if mClose = 0 then
    begin
      Break;
    end;
    Result := Copy(Result, 1, mOpen - 1) + Copy(Result, mOpen + 1, mMiddle - mOpen - 1) + Copy(Result, mClose + 1,
      MaxInt);
    mOpen := PosEx(cLinkOpen, Result, mOpen);
  end;
end;

/// <summary>Eine Zeile Markdown ohne Überschrifts-, Zitat-, Fett- und Codezeichen und ohne Adressen.</summary>
function PlainLine(const ALine: string): string;
begin
  Result := ALine;
  if Result.StartsWith(cQuoteMark) then
  begin
    Result := Copy(Result, Length(cQuoteMark) + 1, MaxInt);
  end
  else if Result.StartsWith(cHeadingMark) then
  begin
    Result := Result.TrimLeft([cHeadingMark, ' ']);
  end;
  Result := WithoutLinks(Result.Replace(cBoldMark, '').Replace(cCodeMark, ''));
end;

{ THangRender }

class function THangRender.Plain(const AMarkdown: string): string;
var
  mLines: TStringList;
  mIndex: Integer;
begin
  mLines := TStringList.Create;
  try
    mLines.Text := AMarkdown;
    for mIndex := 0 to mLines.Count - 1 do
    begin
      mLines[mIndex] := PlainLine(mLines[mIndex]);
    end;
    Result := mLines.Text.TrimRight;
  finally
    mLines.Free;
  end;
end;

class function THangRender.Issues(const AAnalysis: THangAnalysis): TArray<Integer>;
var
  mGroup: THangGroup;
  mIssue: Integer;
  mIssues: TList<Integer>;
  mSeen: TDictionary<Integer, Boolean>;
begin
  mIssues := TList<Integer>.Create;
  mSeen := TDictionary<Integer, Boolean>.Create;
  try
    for mGroup in AAnalysis.Groups do
    begin
      mIssue := mGroup.Known.Issue;
      if mGroup.HasKnown and (mIssue > 0) and not mSeen.ContainsKey(mIssue) then
      begin
        mSeen.Add(mIssue, True);
        mIssues.Add(mIssue);
      end;
    end;
    Result := mIssues.ToArray;
  finally
    mSeen.Free;
    mIssues.Free;
  end;
end;

class function THangRender.Duration(AMs: Int64; AEnglish: Boolean): string;
var
  mSeparator: string;
begin
  mSeparator := Pick(AEnglish, ',', '.');
  if AMs < cSecondMs then
  begin
    Result := Format(cMillisecondsFormat, [AMs]);
  end
  else if AMs < cMinuteMs then
  begin
    Result := Format(cSecondsFormat, [AMs div cSecondMs, mSeparator, (AMs mod cSecondMs) div 100]);
  end
  else if AMs < cHourMs then
  begin
    Result := Format(cMinutesFormat, [AMs div cMinuteMs, (AMs mod cMinuteMs) div cSecondMs]);
  end
  else
  begin
    Result := Format(cHoursFormat, [AMs div cHourMs, (AMs mod cHourMs) div cMinuteMs]);
  end;
end;

/// <summary>Überschrift einer Gruppe: Titel der bekannten Ursache, sonst Aktion von Atlas oder Beschreibung.
/// </summary>
function GroupTitle(const AGroup: THangGroup; AEnglish: Boolean): string;
begin
  if AGroup.HasKnown then
  begin
    Result := Pick(AEnglish, AGroup.Known.TitleDe, AGroup.Known.TitleEn);
  end
  else if AGroup.Verdict = THangVerdict.NotAtlas then
  begin
    Result := Say(AEnglish, THangTextId.NoAtlasInStack);
    if AGroup.TopModule <> '' then
    begin
      Result := Result + ' (' + AGroup.TopModule + ')';
    end;
  end
  else if AGroup.Activity <> '' then
  begin
    Result := AGroup.Activity;
  end
  else
  begin
    Result := Say(AEnglish, THangTextId.NoActionNamed);
  end;
end;

function KnownVerdict(const AGroup: THangGroup; const AVersion: string; AEnglish: Boolean): string;
begin
  Result := Say(AEnglish, THangTextId.VerdictKnown);
  if AGroup.Known.Issue > 0 then
  begin
    Result := Result + ' (' + IssueLink(AGroup.Known.Issue) + ')';
  end;
  if AGroup.StillAfterFix then
  begin
    Result := Result + SayFmt(AEnglish, THangTextId.VerdictKnownStill, [AGroup.Known.FixedIn, AVersion]);
  end;
end;

function FixedVerdict(const AGroup: THangGroup; AEnglish: Boolean): string;
begin
  Result := SayFmt(AEnglish, THangTextId.VerdictFixed, [AGroup.Known.FixedIn]);
  if AGroup.Known.Issue > 0 then
  begin
    Result := Result + ' (' + IssueLink(AGroup.Known.Issue) + ')';
  end;
end;

function VerdictText(const AGroup: THangGroup; const AVersion: string; AEnglish: Boolean): string;
begin
  case AGroup.Verdict of
    THangVerdict.New:
      Result := Say(AEnglish, THangTextId.VerdictNew);
    THangVerdict.Known:
      Result := KnownVerdict(AGroup, AVersion, AEnglish);
    THangVerdict.Fixed:
      Result := FixedVerdict(AGroup, AEnglish);
    THangVerdict.NotAtlas:
      Result := Say(AEnglish, THangTextId.VerdictNotAtlas);
  else
    Result := Say(AEnglish, THangTextId.VerdictUnclear);
  end;
end;

/// <summary>Hinweis zum Urteil: was der Nutzer tun kann oder warum es sich erledigt.</summary>
function AdviceText(const AGroup: THangGroup; const AVersion: string; AEnglish: Boolean): string;
begin
  Result := '';
  if AGroup.GoneAfterUpdate and (AVersion <> '') then
  begin
    Result := SayFmt(AEnglish, THangTextId.AdviceGone, [AVersion, AGroup.Known.FixedIn]);
  end
  else if AGroup.GoneAfterUpdate then
  begin
    Result := SayFmt(AEnglish, THangTextId.AdviceGoneNoVersion, [AGroup.Known.FixedIn]);
  end
  else if AGroup.StillAfterFix then
  begin
    Result := Say(AEnglish, THangTextId.AdviceStill);
  end
  else if AGroup.Verdict = THangVerdict.New then
  begin
    Result := Say(AEnglish, THangTextId.AdviceNew);
  end
  else if (AGroup.Verdict = THangVerdict.NotAtlas) and not AGroup.HasKnown then
  begin
    Result := Say(AEnglish, THangTextId.AdviceNotAtlas);
  end;
end;

function CountText(const AGroup: THangGroup; AEnglish: Boolean): string;
begin
  Result := SayFmt(AEnglish, THangTextId.CountLine, [AGroup.Count,
    Plural(AGroup.Count, AEnglish, THangTextId.CountOne, THangTextId.CountMany),
    THangRender.Duration(AGroup.TotalMs, AEnglish), THangRender.Duration(AGroup.MaxMs, AEnglish)]);
end;

function Joined(const AItems: TArray<string>; AQuote: Boolean): string;
var
  mItem: string;
begin
  Result := '';
  for mItem in AItems do
  begin
    if Result <> '' then
    begin
      Result := Result + ', ';
    end;
    if AQuote then
    begin
      Result := Result + '`' + mItem + '`';
    end
    else
    begin
      Result := Result + mItem;
    end;
  end;
end;

/// <summary>Speicher aus dem Protokoll des Plugins; dessen einziges Wort in der Sprache des Berichts.</summary>
function MemoryText(const AGroup: THangGroup; AEnglish: Boolean): string;
begin
  Result := AGroup.Memory.Replace(Say(False, THangTextId.AddressSpace), Say(AEnglish, THangTextId.AddressSpace));
end;

procedure AddGroup(ALines: TStrings; ANumber: Integer; const AGroup: THangGroup; const AVersion: string;
  AEnglish: Boolean);
var
  mAdvice: string;
begin
  ALines.Add(Format('%d. **%s**: %s', [ANumber, GroupTitle(AGroup, AEnglish), VerdictText(AGroup, AVersion,
    AEnglish)]));
  ALines.Add('   - ' + CountText(AGroup, AEnglish));
  ALines.Add('   - ' + Say(AEnglish, THangTextId.Times) + Joined(AGroup.Times, False));
  if Length(AGroup.Frames) > 0 then
  begin
    ALines.Add('   - ' + Say(AEnglish, THangTextId.Frames) + Joined(AGroup.Frames, True));
  end;
  if AGroup.Memory <> '' then
  begin
    ALines.Add('   - ' + Say(AEnglish, THangTextId.Memory) + MemoryText(AGroup, AEnglish));
  end;
  if AGroup.HasKnown then
  begin
    ALines.Add('   - ' + Pick(AEnglish, AGroup.Known.ExplanationDe, AGroup.Known.ExplanationEn));
  end;
  mAdvice := AdviceText(AGroup, AVersion, AEnglish);
  if mAdvice <> '' then
  begin
    ALines.Add('   - ' + mAdvice);
  end;
end;

/// <summary>Ursachen in Atlas (ANotAtlas = False) oder außerhalb davon, je nach Gesamtzeit.</summary>
procedure AddGroups(ALines: TStrings; const AAnalysis: THangAnalysis; ANotAtlas, AEnglish: Boolean);
var
  mGroup: THangGroup;
  mNumber: Integer;
begin
  mNumber := 0;
  for mGroup in AAnalysis.Groups do
  begin
    if (mGroup.Verdict = THangVerdict.NotAtlas) = ANotAtlas then
    begin
      Inc(mNumber);
      AddGroup(ALines, mNumber, mGroup, AAnalysis.Version, AEnglish);
    end;
  end;
end;

function HasGroups(const AAnalysis: THangAnalysis; ANotAtlas: Boolean): Boolean;
var
  mGroup: THangGroup;
begin
  Result := False;
  for mGroup in AAnalysis.Groups do
  begin
    Result := Result or ((mGroup.Verdict = THangVerdict.NotAtlas) = ANotAtlas);
  end;
end;

function Summary(const AAnalysis: THangAnalysis; AEnglish: Boolean): string;
var
  mVersion: string;
begin
  mVersion := AAnalysis.Version;
  if mVersion = '' then
  begin
    mVersion := Say(AEnglish, THangTextId.VersionUnknown);
  end;
  Result := SayFmt(AEnglish, THangTextId.Summary, [mVersion]);
  if AAnalysis.SessionCount > 0 then
  begin
    Result := Result + ' · ' + IntToStr(AAnalysis.SessionCount) + ' ' + Plural(AAnalysis.SessionCount, AEnglish,
      THangTextId.SessionOne, THangTextId.SessionMany);
  end;
  Result := Result + ' · ' + IntToStr(AAnalysis.HangCount) + ' ' + Plural(AAnalysis.HangCount, AEnglish,
    THangTextId.HangOne, THangTextId.HangMany) + Say(AEnglish, THangTextId.TogetherSummary) +
    THangRender.Duration(AAnalysis.TotalMs, AEnglish);
end;

function KnownNote(const AAnalysis: THangAnalysis; AEnglish: Boolean): string;
var
  mProblem: string;
begin
  mProblem := AAnalysis.KnownProblem;
  if mProblem = '' then
  begin
    mProblem := Say(AEnglish, THangTextId.NotLoaded);
  end;
  Result := SayFmt(AEnglish, THangTextId.KnownNote, [mProblem]);
end;

function NoCallerCount(const AAnalysis: THangAnalysis): Integer;
var
  mGroup: THangGroup;
begin
  Result := 0;
  for mGroup in AAnalysis.Groups do
  begin
    if mGroup.NoAtlasCaller then
    begin
      Inc(Result);
    end;
  end;
end;

procedure AddNotes(ALines: TStrings; const AAnalysis: THangAnalysis; AEnglish: Boolean);
var
  mNoCaller: Integer;
begin
  mNoCaller := NoCallerCount(AAnalysis);
  if (mNoCaller = 0) and not AAnalysis.NeedsSymbols then
  begin
    Exit;
  end;
  ALines.Add('');
  ALines.Add(Say(AEnglish, THangTextId.NotesHeader));
  ALines.Add('');
  if mNoCaller > 0 then
  begin
    ALines.Add(SayFmt(AEnglish, THangTextId.NoCaller, [mNoCaller]));
  end;
  if AAnalysis.NeedsSymbols then
  begin
    ALines.Add(Say(AEnglish, THangTextId.NeedsSymbols));
  end;
end;

class function THangRender.Text(const AAnalysis: THangAnalysis; AEnglish: Boolean): string;
var
  mLines: TStringList;
begin
  mLines := TStringList.Create;
  try
    mLines.Add(Say(AEnglish, THangTextId.Title));
    mLines.Add('');
    mLines.Add(Summary(AAnalysis, AEnglish));
    if not AAnalysis.KnownUsed then
    begin
      mLines.Add('');
      mLines.Add('> ' + KnownNote(AAnalysis, AEnglish));
    end;
    if AAnalysis.HangCount = 0 then
    begin
      mLines.Add('');
      mLines.Add(Say(AEnglish, THangTextId.NoHangs));
    end;
    if HasGroups(AAnalysis, False) then
    begin
      mLines.Add('');
      mLines.Add(Say(AEnglish, THangTextId.CausesInAtlas));
      mLines.Add('');
      AddGroups(mLines, AAnalysis, False, AEnglish);
    end;
    if HasGroups(AAnalysis, True) then
    begin
      mLines.Add('');
      mLines.Add(Say(AEnglish, THangTextId.NotSolvable));
      mLines.Add('');
      AddGroups(mLines, AAnalysis, True, AEnglish);
    end;
    AddNotes(mLines, AAnalysis, AEnglish);
    Result := mLines.Text;
  finally
    mLines.Free;
  end;
end;

end.
