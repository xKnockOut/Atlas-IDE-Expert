/// <summary>Abschlussprüfung beim Beenden eines Issues ohne VCL: Checkliste, betroffene Tests und neue
/// Befunde bewerten.</summary>
/// <remarks>
/// Bewertung der Abschlussprüfung beim Beenden eines Issues (#2053, Teil 1), ohne VCL und Open Tools API.
/// - OpenItems: offene Checklistenpunkte der Beschreibung im Wortlaut (#1273), Fortsetzungszeilen als Leerzeichen.
/// - Evaluate bewertet drei Abschnitte: Checkliste, betroffene Tests (Ergebnis des letzten Testlaufs) und
///   Atlas-Befunde in geänderten Zeilen (gegen den Abzweigpunkt). Ein Abschnitt ist grün, eine Warnung, läuft noch,
///   ist „nicht geprüft“ (Zeitlimit überschritten, keine Antwort) oder abgeschaltet (Einstellung). Was bis zum
///   Zeitlimit an Befunden bekannt ist, steht als Warnung da, mit dem Zusatz „nicht vollständig geprüft“.
/// - Tests sind nur grün, wenn ihr Ergebnis jünger ist als der geänderte Code und alle geänderten Quellen zu den
///   Projekten gehören: Sonst sagt es nichts über den Stand, der beendet wird.
/// - Weitere Arbeitskopien des Issues (issues.projects, "paths") prüft niemand: Tests und Befunde nennen sie, und es
///   heißt nur „Alles Geprüfte ist grün“.
/// - Einschätzung des KI-Anbieters (Teil 2): welcher Punkt wo belegt sein könnte. Sie ist eine Vermutung und zählt für
///   kein Urteil; ohne Anbieter oder ohne Punkte gibt es den Abschnitt nicht.
/// - Gesamturteil: grün nur ohne Warnung und ohne „nicht geprüft“; läuft, solange ein Abschnitt läuft; mit
///   abgeschalteter Prüfung Disabled (Beenden wie bisher).
/// Gesammelt wird in Atlas.IDE.Tracker.Issues.Internals.FinishRun, das Ergebnis und der Dialog stehen in
/// Atlas.IDE.Tracker.Issues.Contract.FinishCheck.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.FinishCheck;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.FinishCheck,
  Atlas.Plugin.Localization.Language;

type
{$SCOPEDENUMS ON}
  /// <summary>Stand einer Quelle: liegt vor, wird noch geholt, kam nicht (Zeitlimit, Fehler).</summary>
  TAtlasFinishProgress = (Done, Running, Missed);
  /// <summary>Texte der Prüfung.</summary>
  TAtlasFinishText = (Caption, ChecklistTitle, ChecklistNone, ChecklistDone, ChecklistOpen, TestsTitle, TestsNone,
    TestsCount, TestsAll, TestsOutdated, TestsOutside, FindingsTitle, FindingsNone, FindingsCount, FindingsIncludes,
    OnlyUncommitted, OtherCopies, Unsaved, Partly, Checking, NotChecked, SwitchedOff, AllGreen, CheckedGreen,
    GuessTitle, GuessAsking, GuessCount, GuessLeft, GuessWithheld, GuessUnreadable, GuessCovered, GuessUnclear);
{$SCOPEDENUMS OFF}

  /// <summary>Einstellungen der Prüfung (issues.finishCheck*).</summary>
  TAtlasFinishOptions = record
  public const
    /// <summary>Kleinstes Zeitlimit in Sekunden.</summary>
    cMinTimeout = 5;
    /// <summary>Größtes Zeitlimit in Sekunden.</summary>
    cMaxTimeout = 120;
    /// <summary>Vorgabe des Zeitlimits in Sekunden.</summary>
    cDefaultTimeout = 20;
  public
    /// <summary>issues.finishCheck: Prüfung beim Beenden.</summary>
    Enabled: Boolean;
    /// <summary>issues.finishCheck.tests: betroffene Tests.</summary>
    Tests: Boolean;
    /// <summary>issues.finishCheck.findings: Befunde in geänderten Zeilen.</summary>
    Findings: Boolean;
    /// <summary>issues.finishCheck.timeoutSeconds, unbegrenzt wie gespeichert.</summary>
    TimeoutSeconds: Integer;
    /// <summary>Alles an, Zeitlimit 20 Sekunden.</summary>
    class function Defaults: TAtlasFinishOptions; static;
    /// <summary>TimeoutSeconds, begrenzt auf cMinTimeout..cMaxTimeout.</summary>
    function Timeout: Integer;
  end;

  /// <summary>Letztes Ergebnis der betroffenen Tests.</summary>
  TAtlasFinishTests = record
    /// <summary>Liegt das Ergebnis vor?</summary>
    Progress: TAtlasFinishProgress;
    /// <summary>Zahl der bestandenen Tests.</summary>
    Passed: Integer;
    /// <summary>Zahl der fehlgeschlagenen Tests.</summary>
    Failed: Integer;
    /// <summary>Zahl der Tests ohne Ergebnis.</summary>
    NotRun: Integer;
    /// <summary>Zahl der Tests, die bestanden, bevor der Code zuletzt geändert wurde.</summary>
    Outdated: Integer;
    /// <summary>Zahl der geänderten Quellen außerhalb der Projekte: Ihre Tests kennt niemand.</summary>
    Outside: Integer;
    /// <summary>Namen der betroffenen Testunits.</summary>
    Units: TArray<string>;
    /// <summary>Alle Tests nötig (Projektdatei geändert, Analyse unvollständig); die Zahlen gelten dann allen Tests.
    /// </summary>
    All: Boolean;
    /// <summary>Geprüfte Tests: bestanden, fehlgeschlagen, nicht gelaufen und die betroffenen Units.</summary>
    class function Create(APassed, AFailed, ANotRun: Integer; const AUnits: TArray<string>): TAtlasFinishTests;
      static;
    /// <summary>Zahl aller geprüften Tests.</summary>
    function Total: Integer;
    /// <summary>Noch kein Ergebnis: AProgress Running oder Missed.</summary>
    class function Pending(AProgress: TAtlasFinishProgress): TAtlasFinishTests; static;
    /// <summary>Tests nicht geprüft.</summary>
    class function Unchecked: TAtlasFinishTests; static;
  end;

  /// <summary>Befunde in geänderten Zeilen.</summary>
  TAtlasFinishFindings = record
    /// <summary>Liegen die Befunde vor? Missed mit Items: nur ein Teil der Dateien ist geprüft.</summary>
    Progress: TAtlasFinishProgress;
    /// <summary>Die neuen Befunde, nach Datei und Zeile.</summary>
    Items: TArray<TAtlasFinishFinding>;
    /// <summary>Zahl der geänderten Include-Dateien; für sie gibt es keine Befunde.</summary>
    Includes: Integer;
    /// <summary>Geprüfte Befunde AItems.</summary>
    class function Create(const AItems: TArray<TAtlasFinishFinding>): TAtlasFinishFindings; static;
    /// <summary>Noch kein Ergebnis: AProgress Running oder Missed.</summary>
    class function Pending(AProgress: TAtlasFinishProgress): TAtlasFinishFindings; static;
    /// <summary>Befunde nicht geprüft.</summary>
    class function Unchecked: TAtlasFinishFindings; static;
  end;

  /// <summary>Einschätzung des KI-Anbieters.</summary>
  TAtlasFinishGuesses = record
    /// <summary>Gibt es den Abschnitt? Nur mit Anbieter und Punkten in der Checkliste.</summary>
    Wanted: Boolean;
    /// <summary>Liegt die Antwort vor?</summary>
    Progress: TAtlasFinishProgress;
    /// <summary>Anbieter und Modell, an die die Anfrage geht.</summary>
    Provider: string;
    /// <summary>Je Punkt der Checkliste eine Vermutung, in deren Reihenfolge.</summary>
    Items: TArray<TAtlasFinishGuess>;
    /// <summary>Warum es keine Antwort gibt; '' ohne Angabe.</summary>
    Reason: string;
    /// <summary>Zahl der geänderten Dateien, die nach assistants.exclude nicht an den Anbieter gehen.</summary>
    Withheld: Integer;
    /// <summary>Zahl der Punkte, nach denen niemand fragt, weil die Checkliste zu lang ist.</summary>
    Left: Integer;
  end;

  /// <summary>Was die Prüfung bewertet: Kennung, Beschreibung, Tests, Befunde und Einschätzung.</summary>
  TAtlasFinishInput = record
    /// <summary>Kennung des Issues.</summary>
    Key: string;
    /// <summary>Liegt die Beschreibung vor?</summary>
    Described: TAtlasFinishProgress;
    /// <summary>Beschreibung mit der Checkliste (Markdown).</summary>
    Description: string;
    /// <summary>Betroffene Tests.</summary>
    Tests: TAtlasFinishTests;
    /// <summary>Befunde in geänderten Zeilen.</summary>
    Findings: TAtlasFinishFindings;
    /// <summary>Einschätzung des KI-Anbieters.</summary>
    Guess: TAtlasFinishGuesses;
    /// <summary>Verglichen wurde nur mit dem letzten übertragenen Stand: SVN kennt keinen Abzweig, und auf dem
    /// Hauptzweig selbst gibt es keinen.</summary>
    OnlyUncommitted: Boolean;
    /// <summary>Quelltexte der Arbeitskopie mit ungespeicherten Änderungen: Für sie stimmen weder die geänderten Zeilen
    /// noch die betroffenen Tests.</summary>
    Unsaved: Integer;
    /// <summary>Namen der weiteren Arbeitskopien des Issues; sie sind nicht geprüft.</summary>
    OtherCopies: TArray<string>;
    /// <summary>Namen für OtherCopies aus allen Arbeitskopien AFolders, von denen nur die erste geprüft wird: der
    /// letzte Ordner, bei gleichen Namen der ganze Pfad.</summary>
    class function OtherCopiesOf(const AFolders: TArray<string>): TArray<string>; static;
    /// <summary>Eingabe der Prüfung für das Issue AKey mit Beschreibung, Tests und Befunden.</summary>
    class function Create(const AKey, ADescription: string; const ATests: TAtlasFinishTests;
      const AFindings: TAtlasFinishFindings): TAtlasFinishInput; static;
    /// <summary>Eingabe zu Beginn der Prüfung für AKey: Alles wird noch geholt.</summary>
    class function Started(const AKey: string): TAtlasFinishInput; static;
  end;

  /// <summary>Bewertung der Prüfung.</summary>
  TAtlasFinishCheck = class
  private
    /// <summary>Abschnitt Checkliste aus den offenen Punkten der Beschreibung in AInput.</summary>
    class function ChecklistSection(const AInput: TAtlasFinishInput): TAtlasFinishSection; static;
    /// <summary>Abschnitt betroffene Tests; übersprungen, wenn aus oder ohne Ergebnis.</summary>
    class function TestsSection(const ATests: TAtlasFinishTests; AEnabled: Boolean): TAtlasFinishSection; static;
    /// <summary>Zahlen und Umfang der Tests als eine Zeile.</summary>
    class function TestsBrief(const ATests: TAtlasFinishTests): string; static;
    /// <summary>Abschnitt neue Befunde; übersprungen, wenn aus oder ohne Ergebnis.</summary>
    class function FindingsSection(const AFindings: TAtlasFinishFindings; AEnabled: Boolean): TAtlasFinishSection;
      static;
    /// <summary>Abschnitt Einschätzung des KI-Anbieters; Off, wenn es ihn nicht gibt.</summary>
    class function GuessSection(const AGuess: TAtlasFinishGuesses): TAtlasFinishSection; static;
    /// <summary>„…“ → belegt durch Laden.pas:212 (Grund)“ bzw. „nicht erkennbar“.</summary>
    class function GuessText(const AGuess: TAtlasFinishGuess): string; static;
    /// <summary>In einem geprüften Abschnitt nennen, was der Vergleich nicht sieht; mit ungespeicherten Änderungen
    /// gilt er nicht als in Ordnung.</summary>
    class procedure Limit(const AInput: TAtlasFinishInput; var ASection: TAtlasFinishSection); static;
    /// <summary>Gesamturteil aus den drei Abschnitten.</summary>
    class function VerdictOf(const AResult: TAtlasFinishResult): TAtlasFinishVerdict; static;
    /// <summary>Zusammenfassung zum Gesamturteil; '' bei Warnungen.</summary>
    class function SummaryOf(const AResult: TAtlasFinishResult): string; static;
  public const
    /// <summary>So viele Testunits bzw. Arbeitskopien nennt ein Abschnitt höchstens.</summary>
    cMaxNames = 3;
    /// <summary>So viele Zeichen eines Punkts zeigt die Einschätzung höchstens; ganz steht er in der Checkliste.
    /// </summary>
    cMaxGuessItem = 70;
    /// <summary>So viele Zeichen der Meldung eines Anbieters zeigt die Einschätzung höchstens.</summary>
    cMaxGuessReason = 200;
  public
    /// <summary>Wortlaut der Punkte der Checkliste in ADescription, in ihrer Reihenfolge; Fortsetzungszeilen als
    /// Leerzeichen. AOpenOnly: nur die offenen.</summary>
    class function ItemTexts(const ADescription: string; AOpenOnly: Boolean): TArray<string>; static;
    /// <summary>Wortlaut der offenen Punkte der Checkliste in ADescription, in ihrer Reihenfolge.</summary>
    class function OpenItems(const ADescription: string): TArray<string>; static;
    /// <summary>Abschnitte und Gesamturteil für AInput.</summary>
    class function Evaluate(const AInput: TAtlasFinishInput; const AOptions: TAtlasFinishOptions): TAtlasFinishResult;
      static;
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasFinishText): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.StrUtils,
  Atlas.Text.Lines,
  Atlas.Plugin.Markdown.Checklist,
  Atlas.Plugin.Markdown.Contract;

const
  /// <summary>Texte je Sprache.</summary>
  cTexts: array[TAtlasFinishText] of TAtlasUiText = (
    (De: '%s beenden'; En: 'End %s'),
    (De: 'Checkliste'; En: 'Checklist'),
    (De: 'keine Punkte'; En: 'no items'),
    (De: 'alle erledigt'; En: 'all done'),
    (De: '%d offen'; En: '%d open'),
    (De: 'Betroffene Tests'; En: 'Affected tests'),
    (De: 'keine betroffenen Tests'; En: 'no affected tests'),
    (De: '%d von %d grün'; En: '%d of %d passed'),
    (De: 'alle Tests nötig'; En: 'all tests needed'),
    (De: 'Ergebnis älter als der Code: %d'; En: 'result older than the code: %d'),
    (De: 'Dateien außerhalb der Projekte: %d'; En: 'files outside the projects: %d'),
    (De: 'Atlas-Befunde in geänderten Zeilen'; En: 'Atlas findings in changed lines'),
    (De: 'keine neuen'; En: 'none new'),
    (De: '%d neu'; En: '%d new'),
    (De: 'Include-Dateien nicht geprüft: %d'; En: 'include files not checked: %d'),
    (De: 'nur nicht Übertragenes'; En: 'uncommitted changes only'),
    (De: 'weitere Arbeitskopien nicht geprüft: %s'; En: 'other working copies not checked: %s'),
    (De: 'Dateien nicht gespeichert: %d'; En: 'files not saved: %d'),
    (De: 'nicht vollständig geprüft'; En: 'not completely checked'),
    (De: 'wird geprüft …'; En: 'checking …'),
    (De: 'nicht geprüft'; En: 'not checked'),
    (De: 'abgeschaltet'; En: 'switched off'),
    (De: 'Alles grün: Checkliste erledigt, Tests grün, keine neuen Befunde.';
     En: 'All green: checklist done, tests passed, no new findings.'),
    (De: 'Alles Geprüfte ist grün.'; En: 'Everything checked is green.'),
    (De: 'Einschätzung KI-Anbieter (Vermutung)'; En: 'AI provider''s assessment (a guess)'),
    (De: 'wird gefragt: %s'; En: 'asking: %s'),
    (De: '%d von %d Punkten vermutlich belegt'; En: '%d of %d items probably covered'),
    (De: 'weitere Punkte nicht gefragt: %d'; En: 'further items not asked about: %d'),
    (De: 'nicht gesendete Dateien: %d'; En: 'files not sent: %d'),
    (De: 'Antwort nicht lesbar'; En: 'answer not readable'),
    (De: '„%s“ → belegt durch %s:%d'; En: '"%s" → covered by %s:%d'),
    (De: '„%s“ → nicht erkennbar'; En: '"%s" → not recognizable'));
  /// <summary>Trennt die Teile eines Stands.</summary>
  cSeparator = ' · ';

/// <summary>Abschnitt ATitle mit dem Stand ABrief, ohne Punkte.</summary>
function Section(AState: TAtlasFinishState; const ATitle, ABrief: string): TAtlasFinishSection;
begin
  Result.State := AState;
  Result.Title := ATitle;
  Result.Brief := ABrief;
  Result.Lines := nil;
end;

/// <summary>Abschnitt „abgeschaltet“, „wird geprüft“ bzw. „nicht geprüft“; False (ASection mit ATitle), wenn der
/// Abschnitt bewertet werden kann.</summary>
function Skipped(AEnabled: Boolean; AProgress: TAtlasFinishProgress; const ATitle: string;
  out ASection: TAtlasFinishSection): Boolean;
begin
  Result := True;
  ASection := Section(TAtlasFinishState.Ok, ATitle, '');
  if not AEnabled then
  begin
    ASection := Section(TAtlasFinishState.Off, ATitle, TAtlasFinishCheck.Text(TAtlasFinishText.SwitchedOff));
  end
  else if AProgress = TAtlasFinishProgress.Running then
  begin
    ASection := Section(TAtlasFinishState.Running, ATitle, TAtlasFinishCheck.Text(TAtlasFinishText.Checking));
  end
  else if AProgress = TAtlasFinishProgress.Missed then
  begin
    ASection := Section(TAtlasFinishState.NotChecked, ATitle, TAtlasFinishCheck.Text(TAtlasFinishText.NotChecked));
  end
  else
  begin
    Result := False;
  end;
end;

/// <summary>„#1926“ für Nummern (GitHub), sonst die Kennung wie sie ist („ATL-5“).</summary>
function DisplayKey(const AKey: string): string;
begin
  Result := AKey;
  if (AKey <> '') and CharInSet(AKey[1], ['0'..'9']) then
  begin
    Result := '#' + AKey;
  end;
end;

/// <summary>Die ersten Testunits bzw. Arbeitskopien und wie viele es sonst noch sind: „A.Tests, B.Tests (+4)“.
/// </summary>
function NamesText(const ANames: TArray<string>): string;
begin
  Result := string.Join(', ', Copy(ANames, 0, TAtlasFinishCheck.cMaxNames));
  if Length(ANames) > TAtlasFinishCheck.cMaxNames then
  begin
    Result := Format('%s (+%d)', [Result, Length(ANames) - TAtlasFinishCheck.cMaxNames]);
  end;
end;

{ TAtlasFinishOptions }

class function TAtlasFinishOptions.Defaults: TAtlasFinishOptions;
begin
  Result.Enabled := True;
  Result.Tests := True;
  Result.Findings := True;
  Result.TimeoutSeconds := cDefaultTimeout;
end;

function TAtlasFinishOptions.Timeout: Integer;
begin
  Result := EnsureRange(TimeoutSeconds, cMinTimeout, cMaxTimeout);
end;

{ TAtlasFinishTests }

class function TAtlasFinishTests.Create(APassed, AFailed, ANotRun: Integer; const AUnits: TArray<string>):
  TAtlasFinishTests;
begin
  Result := Pending(TAtlasFinishProgress.Done);
  Result.Passed := APassed;
  Result.Failed := AFailed;
  Result.NotRun := ANotRun;
  Result.Units := AUnits;
end;

function TAtlasFinishTests.Total: Integer;
begin
  Result := Passed + Failed + NotRun + Outdated;
end;

class function TAtlasFinishTests.Pending(AProgress: TAtlasFinishProgress): TAtlasFinishTests;
begin
  Result := Default(TAtlasFinishTests);
  Result.Progress := AProgress;
end;

class function TAtlasFinishTests.Unchecked: TAtlasFinishTests;
begin
  Result := Pending(TAtlasFinishProgress.Missed);
end;

{ TAtlasFinishFindings }

class function TAtlasFinishFindings.Create(const AItems: TArray<TAtlasFinishFinding>): TAtlasFinishFindings;
begin
  Result := Pending(TAtlasFinishProgress.Done);
  Result.Items := AItems;
end;

class function TAtlasFinishFindings.Pending(AProgress: TAtlasFinishProgress): TAtlasFinishFindings;
begin
  Result := Default(TAtlasFinishFindings);
  Result.Progress := AProgress;
end;

class function TAtlasFinishFindings.Unchecked: TAtlasFinishFindings;
begin
  Result := Pending(TAtlasFinishProgress.Missed);
end;

{ TAtlasFinishInput }

/// <summary>Letzter Ordner des Pfads AFolder; Trenner „\“ und „/“.</summary>
function LastFolder(const AFolder: string): string;
begin
  Result := Copy(AFolder, LastDelimiter('\/', AFolder) + 1, MaxInt);
end;

/// <summary>Zahl der Ordner in AFolders, deren letzter Ordner AName heißt.</summary>
function CountNamed(const AFolders: TArray<string>; const AName: string): Integer;
var
  mFolder: string;
begin
  Result := 0;
  for mFolder in AFolders do
  begin
    Inc(Result, Ord(SameText(LastFolder(mFolder), AName)));
  end;
end;

class function TAtlasFinishInput.OtherCopiesOf(const AFolders: TArray<string>): TArray<string>;
var
  mFolders: TArray<string>;
  mFolder, mName: string;
begin
  // Ein Ordner kann mehrfach eingetragen sein.
  mFolders := nil;
  for mFolder in AFolders do
  begin
    if not MatchText(mFolder, mFolders) then
    begin
      mFolders := mFolders + [mFolder];
    end;
  end;
  Result := nil;
  for mFolder in Copy(mFolders, 1, MaxInt) do
  begin
    mName := LastFolder(mFolder);
    if CountNamed(mFolders, mName) > 1 then
    begin
      mName := mFolder;
    end;
    Result := Result + [mName];
  end;
end;

class function TAtlasFinishInput.Create(const AKey, ADescription: string; const ATests: TAtlasFinishTests;
  const AFindings: TAtlasFinishFindings): TAtlasFinishInput;
begin
  Result := Default(TAtlasFinishInput);
  Result.Key := AKey;
  Result.Described := TAtlasFinishProgress.Done;
  Result.Description := ADescription;
  Result.Tests := ATests;
  Result.Findings := AFindings;
end;

class function TAtlasFinishInput.Started(const AKey: string): TAtlasFinishInput;
begin
  Result := Create(AKey, '', TAtlasFinishTests.Pending(TAtlasFinishProgress.Running),
    TAtlasFinishFindings.Pending(TAtlasFinishProgress.Running));
  Result.Described := TAtlasFinishProgress.Running;
end;

{ TAtlasFinishCheck }

class function TAtlasFinishCheck.Text(AId: TAtlasFinishText): string;
begin
  Result := cTexts[AId].Text;
end;

class function TAtlasFinishCheck.ItemTexts(const ADescription: string; AOpenOnly: Boolean): TArray<string>;
var
  mItem: TAtlasChecklistItem;
  mCount: Integer;
begin
  mCount := 0;
  Result := nil;
  for mItem in TAtlasChecklist.Items(ADescription) do
  begin
    if not (AOpenOnly and mItem.Checked) then
    begin
      SetLength(Result, mCount + 1);
      Result[mCount] := Trim(string.Join(' ', TTextLines.SplitLines(mItem.Text)));
      Inc(mCount);
    end;
  end;
end;

class function TAtlasFinishCheck.OpenItems(const ADescription: string): TArray<string>;
begin
  Result := ItemTexts(ADescription, True);
end;

class function TAtlasFinishCheck.ChecklistSection(const AInput: TAtlasFinishInput): TAtlasFinishSection;
var
  mProgress: TAtlasChecklistProgress;
begin
  if Skipped(True, AInput.Described, Text(TAtlasFinishText.ChecklistTitle), Result) then
  begin
    Exit;
  end;
  mProgress := TAtlasChecklist.Progress(AInput.Description);
  if not mProgress.Any then
  begin
    Result.Brief := Text(TAtlasFinishText.ChecklistNone);
    Exit;
  end;
  Result.Title := Result.Title + ' ' + mProgress.Text;
  Result.Brief := Text(TAtlasFinishText.ChecklistDone);
  Result.Lines := OpenItems(AInput.Description);
  if Result.Lines <> nil then
  begin
    Result.State := TAtlasFinishState.Warning;
    Result.Brief := Format(Text(TAtlasFinishText.ChecklistOpen), [Length(Result.Lines)]);
  end;
end;

class function TAtlasFinishCheck.TestsBrief(const ATests: TAtlasFinishTests): string;
begin
  Result := Text(TAtlasFinishText.TestsNone);
  if ATests.Total > 0 then
  begin
    Result := Format(Text(TAtlasFinishText.TestsCount), [ATests.Passed, ATests.Total]);
  end;
  if ATests.Outdated > 0 then
  begin
    Result := Result + cSeparator + Format(Text(TAtlasFinishText.TestsOutdated), [ATests.Outdated]);
  end;
  if ATests.All then
  begin
    Result := Result + cSeparator + Text(TAtlasFinishText.TestsAll);
  end
  else if (ATests.Total > 0) and (ATests.Units <> nil) then
  begin
    Result := Result + cSeparator + NamesText(ATests.Units);
  end;
  if ATests.Outside > 0 then
  begin
    // Vorn, damit eine lange Liste der Testunits es nicht aus der Zeile schiebt.
    Result := Format(Text(TAtlasFinishText.TestsOutside), [ATests.Outside]) + cSeparator + Result;
  end;
end;

class function TAtlasFinishCheck.TestsSection(const ATests: TAtlasFinishTests; AEnabled: Boolean):
  TAtlasFinishSection;
var
  mProgress: TAtlasFinishProgress;
begin
  mProgress := ATests.Progress;
  if ATests.All and (ATests.Total = 0) and (mProgress = TAtlasFinishProgress.Done) then
  begin
    // Alle Tests nötig, aber keiner bekannt (kein Testprojekt offen): Das ist nicht grün.
    mProgress := TAtlasFinishProgress.Missed;
  end;
  if Skipped(AEnabled, mProgress, Text(TAtlasFinishText.TestsTitle), Result) then
  begin
    Exit;
  end;
  Result.Brief := TestsBrief(ATests);
  if ATests.Total > ATests.Passed then
  begin
    Result.State := TAtlasFinishState.Warning;
  end
  else if ATests.Outside > 0 then
  begin
    Result.State := TAtlasFinishState.NotChecked;
  end;
end;

class function TAtlasFinishCheck.FindingsSection(const AFindings: TAtlasFinishFindings; AEnabled: Boolean):
  TAtlasFinishSection;
var
  mProgress: TAtlasFinishProgress;
  mIndex: Integer;
begin
  mProgress := AFindings.Progress;
  if (mProgress = TAtlasFinishProgress.Missed) and (AFindings.Items <> nil) then
  begin
    // Was gefunden ist, gilt, auch wenn nicht alle Dateien an die Reihe kamen.
    mProgress := TAtlasFinishProgress.Done;
  end;
  if Skipped(AEnabled, mProgress, Text(TAtlasFinishText.FindingsTitle), Result) then
  begin
    Exit;
  end;
  Result.Brief := Text(TAtlasFinishText.FindingsNone);
  if AFindings.Items <> nil then
  begin
    Result.State := TAtlasFinishState.Warning;
    Result.Brief := Format(Text(TAtlasFinishText.FindingsCount), [Length(AFindings.Items)]);
  end;
  if AFindings.Progress = TAtlasFinishProgress.Missed then
  begin
    Result.Brief := Result.Brief + cSeparator + Text(TAtlasFinishText.Partly);
  end;
  if AFindings.Includes > 0 then
  begin
    Result.Brief := Format(Text(TAtlasFinishText.FindingsIncludes), [AFindings.Includes]) + cSeparator + Result.Brief;
    if Result.State = TAtlasFinishState.Ok then
    begin
      Result.State := TAtlasFinishState.NotChecked;
    end;
  end;
  SetLength(Result.Lines, Length(AFindings.Items));
  for mIndex := 0 to High(AFindings.Items) do
  begin
    Result.Lines[mIndex] := AFindings.Items[mIndex].Text;
  end;
end;

class function TAtlasFinishCheck.GuessText(const AGuess: TAtlasFinishGuess): string;
var
  mItem: string;
begin
  mItem := TTextLines.ShortLine(AGuess.Item, cMaxGuessItem);
  if not AGuess.Covered then
  begin
    Result := Format(Text(TAtlasFinishText.GuessUnclear), [mItem]);
    Exit;
  end;
  // LastDelimiter statt ExtractFileName: Der Pfad kann beide Trenner enthalten.
  Result := Format(Text(TAtlasFinishText.GuessCovered), [mItem, Copy(AGuess.FileName,
    LastDelimiter('\/', AGuess.FileName) + 1, MaxInt), AGuess.Line]);
  if AGuess.Why <> '' then
  begin
    Result := Result + ' (' + AGuess.Why + ')';
  end;
end;

class function TAtlasFinishCheck.GuessSection(const AGuess: TAtlasFinishGuesses): TAtlasFinishSection;
var
  mIndex, mCovered: Integer;
begin
  if Skipped(AGuess.Wanted, AGuess.Progress, Text(TAtlasFinishText.GuessTitle), Result) then
  begin
    if (Result.State = TAtlasFinishState.Running) and (AGuess.Provider <> '') then
    begin
      // Der Benutzer sieht, wohin seine Änderungen gehen.
      Result.Brief := Format(Text(TAtlasFinishText.GuessAsking), [AGuess.Provider]);
    end;
    if (Result.State = TAtlasFinishState.NotChecked) and (AGuess.Reason <> '') then
    begin
      Result.Brief := Result.Brief + cSeparator + TTextLines.ShortLine(AGuess.Reason, cMaxGuessReason);
    end;
  end
  else
  begin
    Result.State := TAtlasFinishState.Guess;
    mCovered := 0;
    SetLength(Result.Lines, Length(AGuess.Items));
    for mIndex := 0 to High(AGuess.Items) do
    begin
      Result.Lines[mIndex] := GuessText(AGuess.Items[mIndex]);
      Inc(mCovered, Ord(AGuess.Items[mIndex].Covered));
    end;
    Result.Brief := Format(Text(TAtlasFinishText.GuessCount), [mCovered, Length(AGuess.Items)]);
    if AGuess.Left > 0 then
    begin
      Result.Brief := Result.Brief + cSeparator + Format(Text(TAtlasFinishText.GuessLeft), [AGuess.Left]);
    end;
  end;
  if (AGuess.Withheld > 0) and (Result.State <> TAtlasFinishState.Off) then
  begin
    Result.Brief := Result.Brief + cSeparator + Format(Text(TAtlasFinishText.GuessWithheld), [AGuess.Withheld]);
  end;
end;

class procedure TAtlasFinishCheck.Limit(const AInput: TAtlasFinishInput; var ASection: TAtlasFinishSection);
begin
  if not (ASection.State in [TAtlasFinishState.Ok, TAtlasFinishState.Warning, TAtlasFinishState.Guess]) then
  begin
    Exit;
  end;
  // Vorn, damit eine lange Liste der Testunits es nicht aus der Zeile schiebt.
  if AInput.OtherCopies <> nil then
  begin
    ASection.Brief := Format(Text(TAtlasFinishText.OtherCopies), [NamesText(AInput.OtherCopies)]) + cSeparator +
      ASection.Brief;
  end;
  if AInput.OnlyUncommitted then
  begin
    ASection.Brief := Text(TAtlasFinishText.OnlyUncommitted) + cSeparator + ASection.Brief;
  end;
  if AInput.Unsaved > 0 then
  begin
    ASection.Brief := Format(Text(TAtlasFinishText.Unsaved), [AInput.Unsaved]) + cSeparator + ASection.Brief;
    if ASection.State = TAtlasFinishState.Ok then
    begin
      ASection.State := TAtlasFinishState.NotChecked;
    end;
  end;
end;

class function TAtlasFinishCheck.VerdictOf(const AResult: TAtlasFinishResult): TAtlasFinishVerdict;
begin
  Result := TAtlasFinishVerdict.Warnings;
  if TAtlasFinishState.Running in [AResult.Checklist.State, AResult.Tests.State, AResult.Findings.State] then
  begin
    Result := TAtlasFinishVerdict.Running;
  end
  else if AResult.Checklist.Green and AResult.Tests.Green and AResult.Findings.Green then
  begin
    Result := TAtlasFinishVerdict.Passed;
  end;
end;

class function TAtlasFinishCheck.SummaryOf(const AResult: TAtlasFinishResult): string;
begin
  case AResult.Verdict of
    TAtlasFinishVerdict.Running:
      Result := Text(TAtlasFinishText.Checking);
    TAtlasFinishVerdict.Passed:
      begin
        Result := Text(TAtlasFinishText.CheckedGreen);
        if AResult.Complete then
        begin
          Result := Text(TAtlasFinishText.AllGreen);
        end;
      end;
  else
    // Aus oder Warnungen: Die Abschnitte sagen, was ist.
    Result := '';
  end;
end;

class function TAtlasFinishCheck.Evaluate(const AInput: TAtlasFinishInput; const AOptions: TAtlasFinishOptions):
  TAtlasFinishResult;
begin
  Result := Default(TAtlasFinishResult);
  Result.Guess.State := TAtlasFinishState.Off;
  Result.Caption := Format(Text(TAtlasFinishText.Caption), [DisplayKey(AInput.Key)]);
  if not AOptions.Enabled then
  begin
    Exit;
  end;
  Result.Checklist := ChecklistSection(AInput);
  Result.Tests := TestsSection(AInput.Tests, AOptions.Tests);
  Result.Findings := FindingsSection(AInput.Findings, AOptions.Findings);
  if Result.Findings.Lines <> nil then
  begin
    Result.Found := AInput.Findings.Items;
  end;
  Limit(AInput, Result.Tests);
  Limit(AInput, Result.Findings);
  Result.Guess := GuessSection(AInput.Guess);
  Result.Guesses := AInput.Guess.Items;
  Limit(AInput, Result.Guess);
  Result.Verdict := VerdictOf(Result);
  Result.Complete := (Result.Verdict = TAtlasFinishVerdict.Passed) and AOptions.Tests and AOptions.Findings and
    not AInput.OnlyUncommitted and (AInput.OtherCopies = nil);
  Result.Summary := SummaryOf(Result);
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.IDE.Tracker.Issues.Internals.FinishCheck', cTexts);

end.
