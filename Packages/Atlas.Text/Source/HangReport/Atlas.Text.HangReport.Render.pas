unit Atlas.Text.HangReport.Render;

// Text der Auswertung des Diagnosepakets (#3636) als Markdown, deutsch oder englisch: Kopf mit Version, Sitzungen
// und Zeit, die Ursachen in Atlas nach Gesamtzeit mit Urteil (neu, bekannt, behoben in Version x), der Abschnitt
// „Nicht in Atlas lösbar“ und Hinweise (kein Atlas-Rahmen im Protokoll, fehlende Symbole, nicht nutzbare
// known-hangs.json). Issue-Nummern sind Links. Der Text nennt nur, was im Paket steht (Aktionen, Zeiten, Rahmen,
// Modulnamen), nie Fenstertitel, Pfade oder Namen (#1478, #3373).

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
    /// <summary>Dauer lesbar: 800 ms, 29,6 s (englisch 29.6 s), 2 min 5 s, 1 h 2 min.</summary>
    class function Duration(AMs: Int64; AEnglish: Boolean): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes;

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

function Plural(ACount: Integer; AEnglish: Boolean; const AGermanOne, AGermanMany, AEnglishOne,
  AEnglishMany: string): string;
begin
  if ACount = 1 then
  begin
    Result := Pick(AEnglish, AGermanOne, AEnglishOne);
  end
  else
  begin
    Result := Pick(AEnglish, AGermanMany, AEnglishMany);
  end;
end;

{ THangRender }

class function THangRender.Duration(AMs: Int64; AEnglish: Boolean): string;
var
  mSeparator: string;
begin
  mSeparator := Pick(AEnglish, ',', '.');
  if AMs < 1000 then
  begin
    Result := Format('%d ms', [AMs]);
  end
  else if AMs < 60000 then
  begin
    Result := Format('%d%s%d s', [AMs div 1000, mSeparator, (AMs mod 1000) div 100]);
  end
  else if AMs < 3600000 then
  begin
    Result := Format('%d min %d s', [AMs div 60000, (AMs mod 60000) div 1000]);
  end
  else
  begin
    Result := Format('%d h %d min', [AMs div 3600000, (AMs mod 3600000) div 60000]);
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
    Result := Pick(AEnglish, 'Ohne Atlas im Aufrufstapel', 'No Atlas in the call stack');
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
    Result := Pick(AEnglish, 'Atlas beteiligt, ohne Aktion', 'Atlas involved, no action named');
  end;
end;

function KnownVerdict(const AGroup: THangGroup; const AVersion: string; AEnglish: Boolean): string;
begin
  Result := Pick(AEnglish, 'bekannt', 'known');
  if AGroup.Known.Issue > 0 then
  begin
    Result := Result + ' (' + IssueLink(AGroup.Known.Issue) + ')';
  end;
  if AGroup.StillAfterFix then
  begin
    Result := Result + Pick(AEnglish, ', behoben in Version ', ', fixed in version ') + AGroup.Known.FixedIn +
      Pick(AEnglish, ', tritt in Version ', ', but occurs in version ') + AVersion +
      Pick(AEnglish, ' trotzdem auf', ' anyway');
  end;
end;

function FixedVerdict(const AGroup: THangGroup; AEnglish: Boolean): string;
begin
  Result := Pick(AEnglish, 'behoben in Version ', 'fixed in version ') + AGroup.Known.FixedIn;
  if AGroup.Known.Issue > 0 then
  begin
    Result := Result + ' (' + IssueLink(AGroup.Known.Issue) + ')';
  end;
end;

function VerdictText(const AGroup: THangGroup; const AVersion: string; AEnglish: Boolean): string;
begin
  case AGroup.Verdict of
    THangVerdict.New:
      Result := Pick(AEnglish, 'neu', 'new');
    THangVerdict.Known:
      Result := KnownVerdict(AGroup, AVersion, AEnglish);
    THangVerdict.Fixed:
      Result := FixedVerdict(AGroup, AEnglish);
    THangVerdict.NotAtlas:
      Result := Pick(AEnglish, 'nicht Atlas', 'not Atlas');
  else
    Result := Pick(AEnglish, 'unklar', 'unclear');
  end;
end;

/// <summary>Hinweis zum Urteil: was der Nutzer tun kann oder warum es sich erledigt.</summary>
function AdviceText(const AGroup: THangGroup; const AVersion: string; AEnglish: Boolean): string;
begin
  Result := '';
  if AGroup.GoneAfterUpdate and (AVersion <> '') then
  begin
    Result := Pick(AEnglish, 'Das Paket stammt aus Version ' + AVersion + ': nach dem Update auf ' +
      AGroup.Known.FixedIn + ' oder neuer ist das weg.', 'The package comes from version ' + AVersion +
      ': after the update to ' + AGroup.Known.FixedIn + ' or newer this is gone.');
  end
  else if AGroup.GoneAfterUpdate then
  begin
    Result := Pick(AEnglish, 'Stammt das Paket aus einer älteren Version als ' + AGroup.Known.FixedIn +
      ', ist das nach dem Update weg.', 'If the package comes from a version older than ' + AGroup.Known.FixedIn +
      ', this is gone after the update.');
  end
  else if AGroup.StillAfterFix then
  begin
    Result := Pick(AEnglish, 'Die Behebung greift hier nicht: bitte am Issue melden und das Diagnosepaket anhängen.',
      'The fix does not take effect here: please report it on the issue and attach the diagnostic package.');
  end
  else if AGroup.Verdict = THangVerdict.New then
  begin
    Result := Pick(AEnglish, 'Noch nicht bekannt. Bitte als Issue melden und das Diagnosepaket anhängen.',
      'Not known yet. Please report it as an issue and attach the diagnostic package.');
  end
  else if (AGroup.Verdict = THangVerdict.NotAtlas) and not AGroup.HasKnown then
  begin
    Result := Pick(AEnglish, 'Atlas steht nicht im Aufrufstapel: Die Zeit geht an die IDE oder andere Software.',
      'Atlas is not in the call stack: the time goes to the IDE or other software.');
  end;
end;

function CountText(const AGroup: THangGroup; AEnglish: Boolean): string;
begin
  Result := Format('%d %s, %s %s, %s %s', [AGroup.Count,
    Plural(AGroup.Count, AEnglish, 'Hänger', 'Hänger', 'hang', 'hangs'), Pick(AEnglish, 'zusammen', 'together'),
    THangRender.Duration(AGroup.TotalMs, AEnglish), Pick(AEnglish, 'längster', 'longest'),
    THangRender.Duration(AGroup.MaxMs, AEnglish)]);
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

procedure AddGroup(ALines: TStrings; ANumber: Integer; const AGroup: THangGroup; const AVersion: string;
  AEnglish: Boolean);
var
  mAdvice: string;
begin
  ALines.Add(Format('%d. **%s**: %s', [ANumber, GroupTitle(AGroup, AEnglish), VerdictText(AGroup, AVersion,
    AEnglish)]));
  ALines.Add('   - ' + CountText(AGroup, AEnglish));
  ALines.Add('   - ' + Pick(AEnglish, 'Zeitpunkte: ', 'Times: ') + Joined(AGroup.Times, False));
  if Length(AGroup.Frames) > 0 then
  begin
    ALines.Add('   - ' + Pick(AEnglish, 'Atlas-Rahmen: ', 'Atlas frames: ') + Joined(AGroup.Frames, True));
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
begin
  Result := 'Atlas ';
  if AAnalysis.Version <> '' then
  begin
    Result := Result + AAnalysis.Version;
  end
  else
  begin
    Result := Result + Pick(AEnglish, 'Version unbekannt', 'version unknown');
  end;
  if AAnalysis.SessionCount > 0 then
  begin
    Result := Result + ' · ' + IntToStr(AAnalysis.SessionCount) + ' ' + Plural(AAnalysis.SessionCount, AEnglish,
      'Sitzung', 'Sitzungen', 'session', 'sessions');
  end;
  Result := Result + ' · ' + IntToStr(AAnalysis.HangCount) + ' ' + Plural(AAnalysis.HangCount, AEnglish, 'Hänger',
    'Hänger', 'hang', 'hangs') + Pick(AEnglish, ', zusammen ', ', together ') +
    THangRender.Duration(AAnalysis.TotalMs, AEnglish);
end;

function KnownNote(const AAnalysis: THangAnalysis; AEnglish: Boolean): string;
var
  mProblem: string;
begin
  mProblem := AAnalysis.KnownProblem;
  if mProblem = '' then
  begin
    mProblem := Pick(AEnglish, 'nicht geladen', 'not loaded');
  end;
  Result := Pick(AEnglish, 'known-hangs.json ist nicht nutzbar (' + mProblem + '). Die Auswertung läuft ohne ' +
    'Urteile „bekannt“, „behoben“ und „nicht Atlas“ weiter.', 'known-hangs.json is not usable (' + mProblem +
    '). The analysis goes on without the verdicts “known”, “fixed” and “not Atlas”.');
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
  ALines.Add(Pick(AEnglish, '### Hinweise', '### Notes'));
  ALines.Add('');
  if mNoCaller > 0 then
  begin
    ALines.Add(Pick(AEnglish, '- Bei ' + IntToStr(mNoCaller) + ' Ursache(n) nennt das Protokoll Atlas, aber keinen ' +
      'Atlas-Rahmen im Aufrufstapel. Mit eingeschaltetem Diagnosemodus nennt der Bericht „Plugin-Zeiten“ (Fenster ' +
      '„Atlas-Diagnose“, „Bericht kopieren“) die Atlas-Rahmen; ein neues Paket nach dem nächsten Hänger hilft dann ' +
      'weiter.', '- For ' + IntToStr(mNoCaller) + ' cause(s) the log names Atlas but no Atlas frame in the call ' +
      'stack. With the diagnostic mode switched on, the “Plugin timings” report (window “Atlas diagnostics”, “Copy ' +
      'report”) names the Atlas frames; a new package after the next hang then helps.'));
  end;
  if AAnalysis.NeedsSymbols then
  begin
    ALines.Add(Pick(AEnglish, '- Bekannte Ursachen, die Routinen nennen, ließen sich ohne Symbole (Map-Datei des ' +
      'Builds) nicht prüfen.', '- Known causes that name routines could not be checked without symbols (the map ' +
      'file of the build).'));
  end;
end;

class function THangRender.Text(const AAnalysis: THangAnalysis; AEnglish: Boolean): string;
var
  mLines: TStringList;
begin
  mLines := TStringList.Create;
  try
    mLines.Add(Pick(AEnglish, '## Auswertung des Diagnosepakets: Hänger', '## Diagnostic package: hangs'));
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
      mLines.Add(Pick(AEnglish, 'Keine Hänger im Paket.', 'No hangs in the package.'));
    end;
    if HasGroups(AAnalysis, False) then
    begin
      mLines.Add('');
      mLines.Add(Pick(AEnglish, '### Ursachen in Atlas, längste Gesamtzeit zuerst',
        '### Causes in Atlas, longest total time first'));
      mLines.Add('');
      AddGroups(mLines, AAnalysis, False, AEnglish);
    end;
    if HasGroups(AAnalysis, True) then
    begin
      mLines.Add('');
      mLines.Add(Pick(AEnglish, '### Nicht in Atlas lösbar', '### Not solvable in Atlas'));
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
