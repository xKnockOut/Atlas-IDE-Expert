/// <summary>Prüft einen Fehlerbericht vor dem Anlegen auf Vollständigkeit (#2646): Version, Schritte, Erwartet und
/// Tatsächlich, private Pfade und Namen; dazu die Knöpfe, die den Text ergänzen oder anonymisieren.</summary>
/// <remarks>
/// Rein auf Zeichenketten, ohne VCL, für den Dialog „Neues Issue“ (Hinweise neben dem Feld, nie blockierend):
/// - Abschnitte erkennt die Prüfung an Markdown-Überschriften (#…), fett gesetzten Zeilen (**…**) und bekannten
///   Bezeichnern mit Doppelpunkt („Erwartet: …“), deutsch und englisch („Schritte“/„Steps“, „Erwartet“/„Expected“,
///   „Tatsächlich“/„Actual“). Überschriften und Versionen in Codeblöcken zählen nicht.
/// - Eine tiefere fremde Überschrift gliedert ihren Abschnitt („## Schritte“, „### Vorbereitung“), außer bei
///   üblichen Abschnittsnamen wie „Umgebung“: Die beenden ihn. Zwei Kopfzeilen
///   derselben Art ohne Inhalt dazwischen sind ein Abschnitt, wie in der Standardvorlage von GitHub („**To
///   Reproduce**“, „Steps to reproduce the behavior:“).
/// - Leer ist ein Abschnitt, der nur Platzhalter enthält: „…“ aus dem Entwurf (#2643), „_No response_“ aus
///   GitHub-Formularen, HTML-Kommentare, leere Listenpunkte.
/// - Lieber zu wenig als falsch melden: Eine nummerierte Liste ohne Überschrift gilt als Schritte, jede Zahl mit
///   Punkt („2.6“) und „Delphi 12“, „Version 5“ als Version.
/// - Private Daten nach den Regeln der Fehlerberichte (TTextAnonymizer.AnonymizePaths, #108), auch im Stapel;
///   Bibliothekspfade von Delphi (…\Embarcadero\Studio\… außerhalb von Users und Documents) bleiben stehen, ebenso
///   Adressen im Repository des Trackers: Dort liegt das Issue ohnehin.
/// - Die Knöpfe (WithVersion, WithSection, WithNumberedSteps, Anonymized) behalten die Zeilenumbrüche des Texts.
/// </remarks>
unit Atlas.Text.IssueDraft.BugCheck;

interface

uses
  Atlas.Text.IssueDraft;

type
{$SCOPEDENUMS ON}
  /// <summary>Art eines Hinweises zum Fehlerbericht.</summary>
  TBugCheckKind = (
    /// <summary>Keine Version genannt (außerhalb von Codeblöcken).</summary>
    MissingVersion,
    /// <summary>Kein Abschnitt Schritte bzw. nur Platzhalter darin.</summary>
    MissingSteps,
    /// <summary>Schritte vorhanden, aber nicht nummeriert.</summary>
    UnnumberedSteps,
    /// <summary>Kein bzw. leerer Abschnitt Erwartet.</summary>
    MissingExpected,
    /// <summary>Kein bzw. leerer Abschnitt Tatsächlich.</summary>
    MissingActual,
    /// <summary>Pfade, Benutzer- oder Rechnernamen im Text oder Stapel.</summary>
    PrivateData);
{$SCOPEDENUMS OFF}

  /// <summary>Ein Hinweis der Prüfung.</summary>
  TBugCheckFinding = record
    Kind: TBugCheckKind;
    /// <summary>Zeile (ab 1) der Überschrift bzw. der ersten Zeile mit privaten Daten; 0, wenn der Abschnitt
    /// fehlt.</summary>
    Line: Integer;
    /// <summary>Bei PrivateData die erste betroffene Zeile ohne Leerraum außen; sonst ''.</summary>
    Detail: string;
  end;

  /// <summary>Prüfungen und Knöpfe für Fehlerberichte.</summary>
  TBugChecks = class
  public
    /// <summary>Ist das Issue ein Fehler: Typ oder eines der Labels gleich einem Namen aus ABugNames (Groß- und
    /// Kleinschreibung egal)?</summary>
    class function IsBug(const AIssueType: string; const ALabels, ABugNames: TArray<string>): Boolean; static;
    /// <summary>Hinweise zu AText in fester Reihenfolge: Version, Schritte, Erwartet, Tatsächlich, private Daten.
    /// ARoots und AIdentity wie bei TTextAnonymizer.AnonymizePaths; APage ist die Seite des Repositorys, in dem das
    /// Issue entsteht („https://github.com/firma/kunden“), '' ohne.</summary>
    class function Check(const AText: string; const ARoots, AIdentity: TArray<string>; const APage: string):
      TArray<TBugCheckFinding>; static;
    /// <summary>AText Zeile für Zeile anonymisiert wie Fehlerberichte; Bibliothekspfade von Delphi und Adressen unter
    /// APage bleiben.</summary>
    class function Anonymized(const AText: string; const ARoots, AIdentity: TArray<string>; const APage: string):
      string; static;
    /// <summary>AText mit der Zeile AVersion vor dem ersten Abschnitt Schritte, Erwartet oder Tatsächlich, ohne
    /// Abschnitt am Ende; je durch eine Leerzeile getrennt.</summary>
    class function WithVersion(const AText, AVersion: string): string; static;
    /// <summary>AText mit der Vorlage des Abschnitts ASection (TIssueDrafts.SectionTemplate) vor dem ersten
    /// späteren Abschnitt, sonst am Ende. Gibt es den Abschnitt schon, bekommt er höchstens eine leere Zeile unter
    /// die Überschrift, wenn er leer ist und dort keine steht.</summary>
    class function WithSection(const AText: string; ASection: TIssueDraftSection; AEnglish: Boolean): string; static;
    /// <summary>AText mit nummerierten Schritten: jede nicht leere Zeile des Abschnitts Schritte außerhalb von
    /// Codeblöcken wird „1. “, „2. “ … (Aufzählungszeichen entfallen); ein Schritt neben der Überschrift
    /// („Schritte: …“) rückt als erster darunter.</summary>
    class function WithNumberedSteps(const AText: string): string; static;
  end;

implementation

uses
  System.Character,
  System.StrUtils,
  System.SysUtils,
  Atlas.Text.Anonymize,
  Atlas.Text.Lines;

type
{$SCOPEDENUMS ON}
  /// <summary>Erkannter Abschnitt; None für andere Überschriften.</summary>
  TSectionKind = (None, Steps, Expected, Actual);
{$SCOPEDENUMS OFF}

  /// <summary>Abschnitt ab einer Überschrift bis vor die nächste, die ihn beendet.</summary>
  TSectionSpan = record
    Kind: TSectionKind;
    /// <summary>Ebene der Überschrift: Zahl der #, darunter cBoldLevel und cLabelLevel.</summary>
    Level: Integer;
    /// <summary>Zeile der Überschrift (ab 0).</summary>
    Head: Integer;
    /// <summary>Text hinter „Bezeichner:“ in der Zeile vor First.</summary>
    Rest: string;
    /// <summary>Die Überschrift beendet den Abschnitt davor auf jeder Ebene: einer der drei bekannten Abschnitte oder
    /// einer aus cOtherSections.</summary>
    Ends: Boolean;
    /// <summary>Erste und letzte Zeile des Inhalts (ab 0); Last &lt; First ohne Inhalt. Davor steht die Kopfzeile, bei
    /// zweien derselben Art die zweite.</summary>
    First: Integer;
    Last: Integer;
  end;

  /// <summary>Zeilen des Berichts mit der Maske der Codeblöcke und ohne HTML-Kommentare.</summary>
  TReport = record
    Lines: TArray<string>;
    LineBreak: string;
    /// <summary>Zeile gehört zu einem Codeblock (auch die Zäune).</summary>
    Code: TArray<Boolean>;
    /// <summary>Zeile ohne die HTML-Kommentare an ihrem Anfang und ohne Leerraum außen; '' für eine Zeile, die ganz
    /// in einem Kommentar steht.</summary>
    Shown: TArray<string>;
    /// <summary>Zeile ist eine Überschrift, auch eine Zwischenüberschrift; sie ist nie Inhalt.</summary>
    Heading: TArray<Boolean>;
    Sections: TArray<TSectionSpan>;
  end;

const
  cMinStepsWithoutHeading = 2;
  /// <summary>Länge der Auszeichnung einer fett gesetzten Zeile (** vorn und hinten).</summary>
  cBoldMarkupLength = 4;
  /// <summary>Ebene einer fett gesetzten Zeile und eines Bezeichners mit Doppelpunkt, unter ###### (6).</summary>
  cBoldLevel = 7;
  cLabelLevel = 8;
  /// <summary>Erste Stelle hinter „c:“ in einem Pfad ab dem Laufwerk.</summary>
  cAfterDrive = 3;
  /// <summary>Anfang und Ende eines HTML-Kommentars.</summary>
  cCommentStart = '<!--';
  cCommentEnd = '-->';
  cLibraryMarker = '\embarcadero\studio\';
  cPrivateMarkers: array[0..1] of string = ('\users\', '\documents\');
  cPathEnd: TSysCharSet = [#0..' ', '"', '''', '|', '`', '(', ')', '[', ']', '{', '}', ',', ';', '<', '>', '*',
    '?'];
  /// <summary>Erster Zeichencode der Platzhalter für Bibliothekspfade und Adressen beim Anonymisieren (Private Use
  /// Area, hinter den Marken von Atlas.Text.LogMarks).</summary>
  cMaskBase = $F700;
  /// <summary>Platzhalter für schon anonymisierte Dateien (&lt;ws&gt;/&lt;datei&gt;), die AnonymizePaths sonst noch
  /// einmal kürzen würde.</summary>
  cAnonymizedFile = #$F6FF;
  /// <summary>Zeichen, die zwischen Laufwerk und Kennzeichen eines Bibliothekspfads nicht stehen.</summary>
  cNotInLibraryPath: TSysCharSet = [#0..#31, '"', '''', '|', '`', '<', '>', '*', '?', ',', ';', ':'];
  /// <summary>Kopftexte des Abschnitts Schritte (klein geschrieben; Erkennungswörter, kein angezeigter Text).
  /// </summary>
  cStepWords: array[0..8] of string = ('schritte',
    'schritte zum reproduzieren', // german-ok: Erkennungswort, kein angezeigter Text
    'schritte zum nachstellen', // german-ok: Erkennungswort, kein angezeigter Text
    'reproduktion', 'steps', 'steps to reproduce', 'to reproduce', 'how to reproduce', 'reproduction steps');
  /// <summary>Kopftexte des Abschnitts Erwartet.</summary>
  cExpectedWords: array[0..7] of string = ('erwartet', 'erwartetes verhalten', 'erwartetes ergebnis',
    'soll-verhalten', 'expected', 'expected behavior', 'expected behaviour', 'expected result');
  /// <summary>Kopftexte des Abschnitts Tatsächlich.</summary>
  cActualWords: array[0..7] of string = (
    'tatsächlich', // german-ok: Erkennungswort, kein angezeigter Text
    'tatsächliches verhalten', // german-ok: Erkennungswort, kein angezeigter Text
    'tatsächliches ergebnis', // german-ok: Erkennungswort, kein angezeigter Text
    'ist-verhalten', 'actual', 'actual behavior', 'actual behaviour', 'actual result');
  /// <summary>Weitere übliche Abschnitte eines Fehlerberichts (klein geschrieben): Sie gliedern die Schritte nie, auch
  /// fett gesetzt oder tiefer (#4348). Nur der ganze Kopftext zählt, „Umgebung einrichten“ ist ein Schritt.</summary>
  cOtherSections: array[0..21] of string = ('umgebung', 'environment', 'version', 'versionen', 'versions', 'system',
    'betriebssystem', 'operating system', 'kontext', 'context', 'weiterer kontext',
    'zusätzlicher kontext', // german-ok: Abschnittsname, den Atlas erkennt, kein Text der Oberfläche
    'additional context', 'additional information', 'weitere informationen', 'screenshots', 'protokoll', 'logs',
    'anmerkungen', 'hinweise', 'notes', 'workaround');
  /// <summary>Platzhalter leerer Formularfelder und Vorlagen (klein geschrieben).</summary>
  cPlaceholders: array[0..5] of string = ('...', '_no response_', '_keine antwort_', 'todo', 'n/a', '-');
  /// <summary>Wörter, hinter denen eine Zahl als Version gilt (klein geschrieben).</summary>
  cVersionWords: array[0..4] of string = ('atlas ', 'delphi ', 'rad studio ', 'version ', 'v');

{ Zeilen }

/// <summary>Ist ALine ein Zaun eines Codeblocks (``` oder ~~~)?</summary>
function IsFence(const ALine: string): Boolean;
begin
  Result := ALine.TrimLeft.StartsWith('```') or ALine.TrimLeft.StartsWith('~~~');
end;

/// <summary>Maske der Zeilen in Codeblöcken samt Zäunen.</summary>
function CodeMask(const ALines: TArray<string>): TArray<Boolean>;
var
  mIndex: Integer;
  mInside: Boolean;
begin
  SetLength(Result, Length(ALines));
  mInside := False;
  for mIndex := 0 to High(ALines) do
  begin
    Result[mIndex] := mInside or IsFence(ALines[mIndex]);
    if IsFence(ALines[mIndex]) then
    begin
      mInside := not mInside;
    end;
  end;
end;

/// <summary>ALine hinter den HTML-Kommentaren an ihrem Anfang; AInside: Die Zeile beginnt in einem Kommentar, danach:
/// die nächste.</summary>
function BehindComments(const ALine: string; var AInside: Boolean): string;
var
  mEnd: Integer;
begin
  Result := ALine.Trim;
  AInside := AInside or Result.StartsWith(cCommentStart);
  while AInside do
  begin
    mEnd := Pos(cCommentEnd, Result);
    if mEnd = 0 then
    begin
      Result := '';
      Exit;
    end;
    Result := Copy(Result, mEnd + Length(cCommentEnd), MaxInt).Trim;
    AInside := Result.StartsWith(cCommentStart);
  end;
end;

/// <summary>Die Zeilen ohne HTML-Kommentare an ihrem Anfang (siehe TReport.Shown).</summary>
function ShownLines(const ALines: TArray<string>): TArray<string>;
var
  mIndex: Integer;
  mInside: Boolean;
begin
  SetLength(Result, Length(ALines));
  mInside := False;
  for mIndex := 0 to High(ALines) do
  begin
    Result[mIndex] := BehindComments(ALines[mIndex], mInside);
  end;
end;

/// <summary>Kopftext ohne Auszeichnung (*, _), ohne Doppelpunkt am Ende, klein geschrieben.</summary>
function NormalName(const AName: string): string;
begin
  Result := StringReplace(StringReplace(AName, '*', '', [rfReplaceAll]), '_', ' ', [rfReplaceAll]).Trim;
  Result := Result.TrimRight([':', ' ']).ToLower;
end;

/// <summary>Steht ANormal in AWords oder beginnt mit einem Eintrag und einem Leerzeichen?</summary>
function MatchesWord(const ANormal: string; const AWords: array of string): Boolean;
var
  mWord: string;
begin
  for mWord in AWords do
  begin
    if (ANormal = mWord) or ANormal.StartsWith(mWord + ' ') then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Abschnitt zum Kopftext AName.</summary>
function SectionOf(const AName: string): TSectionKind;
var
  mNormal: string;
begin
  mNormal := NormalName(AName);
  if MatchesWord(mNormal, cStepWords) then
  begin
    Exit(TSectionKind.Steps);
  end;
  if MatchesWord(mNormal, cExpectedWords) then
  begin
    Exit(TSectionKind.Expected);
  end;
  if MatchesWord(mNormal, cActualWords) then
  begin
    Exit(TSectionKind.Actual);
  end;
  Result := TSectionKind.None;
end;

/// <summary>Markdown-Überschrift (# bis ######) oder ganz fett gesetzte Zeile; AName ohne Auszeichnung, ALevel wie
/// TSectionSpan.Level.</summary>
function IsMarkedHeading(const ALine: string; out AName: string; out ALevel: Integer): Boolean;
var
  mLine: string;
begin
  mLine := ALine.Trim;
  if mLine.StartsWith('#') then
  begin
    AName := mLine.TrimLeft(['#']);
    ALevel := Length(mLine) - Length(AName);
    Exit((AName = '') or (AName[1] = ' '));
  end;
  AName := mLine;
  ALevel := cBoldLevel;
  Result := (Length(mLine) > cBoldMarkupLength) and ((mLine.StartsWith('**') and mLine.EndsWith('**')) or
    (mLine.StartsWith('__') and mLine.EndsWith('__')));
end;

/// <summary>Beginnt ALine eine Überschrift: markiert (siehe IsMarkedHeading) oder ein bekannter Bezeichner mit
/// Doppelpunkt? Setzt Kind, Level, Ends und Rest von ASpan; Rest ist noch der ganze Text hinter dem
/// Doppelpunkt.</summary>
function HeadingAt(const ALine: string; var ASpan: TSectionSpan): Boolean;
var
  mName: string;
  mColon: Integer;
begin
  ASpan.Rest := '';
  if IsMarkedHeading(ALine, mName, ASpan.Level) then
  begin
    ASpan.Kind := SectionOf(mName);
    ASpan.Ends := (ASpan.Kind <> TSectionKind.None) or MatchStr(NormalName(mName), cOtherSections);
    Exit(True);
  end;
  mColon := Pos(':', ALine);
  ASpan.Kind := TSectionKind.None;
  ASpan.Level := cLabelLevel;
  if mColon > 1 then
  begin
    ASpan.Kind := SectionOf(Copy(ALine, 1, mColon - 1));
    ASpan.Rest := Copy(ALine, mColon + 1, MaxInt).Trim;
  end;
  ASpan.Ends := ASpan.Kind <> TSectionKind.None;
  Result := ASpan.Ends;
end;

/// <summary>AInline (Text hinter dem Doppelpunkt einer Überschrift) ohne das Ende ihrer Fettschrift („**Schritte:**“)
/// und ohne HTML-Kommentare davor.</summary>
function RestOf(const AInline: string): string;
var
  mInside: Boolean;
begin
  Result := AInline;
  if Result.StartsWith('**') or Result.StartsWith('__') then
  begin
    Result := Copy(Result, cBoldMarkupLength div 2 + 1, MaxInt);
  end;
  mInside := False;
  Result := BehindComments(Result, mInside);
end;

{ Inhalt }

/// <summary>Länge eines Listenzeichens am Anfang von ALine (ohne Einrückung): „- “, „* “, „+ “ oder „1. “ bzw.
/// „1) “ mit Leerzeichen, die Nummer auch allein in der Zeile; 0 ohne.</summary>
function ListMarkerLength(const ALine: string; out ANumbered: Boolean): Integer;
var
  mIndex: Integer;
begin
  ANumbered := False;
  if (Length(ALine) >= 2) and CharInSet(ALine[1], ['-', '*', '+']) and (ALine[2] = ' ') then
  begin
    Exit(2);
  end;
  mIndex := 1;
  while (mIndex <= Length(ALine)) and CharInSet(ALine[mIndex], ['0'..'9']) do
  begin
    Inc(mIndex);
  end;
  Result := 0;
  if (mIndex > 1) and (mIndex <= Length(ALine)) and CharInSet(ALine[mIndex], ['.', ')']) and
    ((mIndex = Length(ALine)) or (ALine[mIndex + 1] = ' ')) then
  begin
    ANumbered := True;
    Result := mIndex + 1;
  end;
end;

/// <summary>ALine ohne Einrückung und Listenzeichen.</summary>
function ItemText(const ALine: string; out ANumbered: Boolean): string;
begin
  Result := ALine.Trim;
  Result := Copy(Result, ListMarkerLength(Result, ANumbered) + 1, MaxInt).Trim;
end;

/// <summary>Sagt AText etwas aus: kein Platzhalter und mindestens ein Buchstabe oder eine Ziffer?</summary>
function IsMeaningful(const AText: string): Boolean;
var
  mChar: Char;
  mPlaceholder: string;
begin
  for mPlaceholder in cPlaceholders do
  begin
    if SameText(AText, mPlaceholder) then
    begin
      Exit(False);
    end;
  end;
  for mChar in AText do
  begin
    if mChar.IsLetterOrDigit then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Sagt Zeile AIndex etwas aus (Überschriften, Zäune und HTML-Kommentare nie)?</summary>
function IsContentLine(const AReport: TReport; AIndex: Integer): Boolean;
var
  mNumbered: Boolean;
begin
  Result := not AReport.Heading[AIndex] and not IsFence(AReport.Lines[AIndex]) and
    IsMeaningful(ItemText(AReport.Shown[AIndex], mNumbered));
end;

/// <summary>Kann WithNumberedSteps Zeile AIndex nummerieren: Inhalt außerhalb von Codeblöcken?</summary>
function IsStepLine(const AReport: TReport; AIndex: Integer): Boolean;
begin
  Result := not AReport.Code[AIndex] and IsContentLine(AReport, AIndex);
end;

/// <summary>Ist Zeile AIndex ein nummerierter Listenpunkt mit Inhalt außerhalb von Codeblöcken?</summary>
function IsNumberedLine(const AReport: TReport; AIndex: Integer): Boolean;
var
  mNumbered: Boolean;
begin
  Result := IsStepLine(AReport, AIndex) and (ItemText(AReport.Shown[AIndex], mNumbered) <> '') and mNumbered;
end;

/// <summary>Hat der Abschnitt ASpan Inhalt (in der Zeile der Überschrift oder darunter)?</summary>
function IsFilled(const AReport: TReport; const ASpan: TSectionSpan): Boolean;
var
  mIndex: Integer;
begin
  if IsMeaningful(ASpan.Rest) then
  begin
    Exit(True);
  end;
  for mIndex := ASpan.First to ASpan.Last do
  begin
    if IsContentLine(AReport, mIndex) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

{ Bericht }

/// <summary>Neuer Abschnitt ASpan in AReport; er beendet den vorigen. Ist der leer und von derselben Art, geht er in
/// ihm auf: Seine Kopfzeile bleibt, der Inhalt beginnt hinter der neuen.</summary>
procedure AddSection(var AReport: TReport; const ASpan: TSectionSpan);
var
  mLast: Integer;
begin
  mLast := High(AReport.Sections);
  if mLast >= 0 then
  begin
    AReport.Sections[mLast].Last := ASpan.Head - 1;
    if (ASpan.Kind = AReport.Sections[mLast].Kind) and not IsFilled(AReport, AReport.Sections[mLast]) then
    begin
      AReport.Sections[mLast].Rest := ASpan.Rest;
      AReport.Sections[mLast].First := ASpan.First;
      AReport.Sections[mLast].Last := ASpan.Last;
      Exit;
    end;
  end;
  AReport.Sections := AReport.Sections + [ASpan];
end;

/// <summary>Abschnitte und Überschriften von AReport in Textreihenfolge; Überschriften in Codeblöcken zählen nicht.
/// </summary>
procedure ScanSections(var AReport: TReport);
var
  mIndex: Integer;
  mSpan: TSectionSpan;
begin
  AReport.Sections := nil;
  AReport.Heading := nil;
  SetLength(AReport.Heading, Length(AReport.Lines));
  mSpan := Default(TSectionSpan);
  for mIndex := 0 to High(AReport.Lines) do
  begin
    AReport.Heading[mIndex] := not AReport.Code[mIndex] and HeadingAt(AReport.Lines[mIndex], mSpan);
    // Eine tiefere fremde Überschrift gliedert den Abschnitt nur.
    if AReport.Heading[mIndex] and (mSpan.Ends or (Length(AReport.Sections) = 0) or
      (mSpan.Level <= AReport.Sections[High(AReport.Sections)].Level)) then
    begin
      mSpan.Rest := RestOf(mSpan.Rest);
      mSpan.Head := mIndex;
      mSpan.First := mIndex + 1;
      mSpan.Last := High(AReport.Lines);
      AddSection(AReport, mSpan);
    end;
  end;
end;

/// <summary>Bericht in Zeilen mit ihrer Einordnung und Abschnitten.</summary>
function ReportOf(const AText: string): TReport;
begin
  Result.Lines := TTextLines.SplitLines(AText, Result.LineBreak);
  Result.Code := CodeMask(Result.Lines);
  Result.Shown := ShownLines(Result.Lines);
  ScanSections(Result);
end;

/// <summary>Zeilen von AReport mit seinem Umbruch.</summary>
function TextOf(const AReport: TReport): string;
begin
  Result := TTextLines.JoinLines(AReport.Lines, AReport.LineBreak);
end;

/// <summary>Hat der Abschnitt ASpan Schritte, aber keinen nummerierten? Schritte nur im Codeblock zählen nicht:
/// Dort setzt WithNumberedSteps keine Nummern.</summary>
function LacksNumbers(const AReport: TReport; const ASpan: TSectionSpan): Boolean;
var
  mIndex: Integer;
begin
  Result := IsMeaningful(ASpan.Rest);
  for mIndex := ASpan.First to ASpan.Last do
  begin
    if IsNumberedLine(AReport, mIndex) then
    begin
      Exit(False);
    end;
    Result := Result or IsStepLine(AReport, mIndex);
  end;
end;

/// <summary>Anzahl nummerierter Punkte mit Inhalt im ganzen Bericht.</summary>
function NumberedLineCount(const AReport: TReport): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex := 0 to High(AReport.Lines) do
  begin
    if IsNumberedLine(AReport, mIndex) then
    begin
      Inc(Result);
    end;
  end;
end;

/// <summary>Index des ersten Abschnitts der Art AKind in AReport.Sections; -1 ohne.</summary>
function SectionIndex(const AReport: TReport; AKind: TSectionKind): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(AReport.Sections) do
  begin
    if AReport.Sections[mIndex].Kind = AKind then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

{ Version }

/// <summary>Folgt bei AIndex auf Ziffern ein Punkt und wieder eine Ziffer (2.6, 12.1.3)?</summary>
function IsDottedNumberAt(const ALine: string; AIndex: Integer): Boolean;
begin
  while (AIndex <= Length(ALine)) and CharInSet(ALine[AIndex], ['0'..'9']) do
  begin
    Inc(AIndex);
  end;
  Result := (AIndex < Length(ALine)) and (ALine[AIndex] = '.') and CharInSet(ALine[AIndex + 1], ['0'..'9']);
end;

/// <summary>Steht hinter einem Wort aus cVersionWords (am Wortanfang) eine Ziffer?</summary>
function HasVersionWord(const ALower: string): Boolean;
var
  mWord: string;
  mAt, mAfter: Integer;
begin
  for mWord in cVersionWords do
  begin
    mAt := Pos(mWord, ALower);
    while mAt > 0 do
    begin
      mAfter := mAt + Length(mWord);
      if ((mAt = 1) or not ALower[mAt - 1].IsLetterOrDigit) and (mAfter <= Length(ALower)) and
        CharInSet(ALower[mAfter], ['0'..'9']) then
      begin
        Exit(True);
      end;
      mAt := Pos(mWord, ALower, mAt + 1);
    end;
  end;
  Result := False;
end;

/// <summary>Nennt ALine eine Version: Zahl mit Punkt am Wortanfang oder ein Wort aus cVersionWords mit Zahl?
/// </summary>
function HasVersion(const ALine: string): Boolean;
var
  mIndex: Integer;
begin
  for mIndex := 1 to Length(ALine) do
  begin
    if CharInSet(ALine[mIndex], ['0'..'9']) and ((mIndex = 1) or not ALine[mIndex - 1].IsLetterOrDigit) and
      IsDottedNumberAt(ALine, mIndex) then
    begin
      Exit(True);
    end;
  end;
  Result := HasVersionWord(ALine.ToLower);
end;

/// <summary>Nennt eine Zeile außerhalb von Codeblöcken eine Version?</summary>
function ReportHasVersion(const AReport: TReport): Boolean;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(AReport.Lines) do
  begin
    if not AReport.Code[mIndex] and HasVersion(AReport.Shown[mIndex]) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

{ Private Daten }

/// <summary>Ist der Pfad APath (klein, mit \, ab dem Laufwerk) ein Bibliothekspfad von Delphi: mit Kennzeichen,
/// ohne Users und Documents und ohne fremde Zeichen vor dem Kennzeichen?</summary>
function IsLibraryPath(const APath: string): Boolean;
var
  mMarker: string;
  mIndex: Integer;
begin
  for mIndex := cAfterDrive to Pos(cLibraryMarker, APath) do
  begin
    if CharInSet(APath[mIndex], cNotInLibraryPath) then
    begin
      Exit(False);
    end;
  end;
  for mMarker in cPrivateMarkers do
  begin
    if Pos(mMarker, APath) > 0 then
    begin
      Exit(False);
    end;
  end;
  Result := Pos(cLibraryMarker, APath) > 0;
end;

/// <summary>Bibliothekspfade in ALine durch je ein Zeichen aus der Private Use Area ersetzen; AMasked nimmt sie
/// in Reihenfolge auf.</summary>
function MaskLibraryPaths(const ALine: string; var AMasked: TArray<string>): string;
var
  mSearch: string;
  mStart, mStop: Integer;
begin
  Result := ALine;
  mSearch := StringReplace(Result, '/', '\', [rfReplaceAll]).ToLower;
  mStart := Pos(':\', mSearch);
  while mStart > 1 do
  begin
    mStop := Pos(cLibraryMarker, mSearch, mStart);
    if mStop = 0 then
    begin
      Break;
    end;
    while (mStop <= Length(mSearch)) and not CharInSet(mSearch[mStop], cPathEnd) do
    begin
      Inc(mStop);
    end;
    if IsLibraryPath(Copy(mSearch, mStart - 1, mStop - mStart + 1)) then
    begin
      AMasked := AMasked + [Copy(Result, mStart - 1, mStop - mStart + 1)];
      Result := Copy(Result, 1, mStart - 2) + Char(cMaskBase + High(AMasked)) + Copy(Result, mStop, MaxInt);
      mSearch := Copy(mSearch, 1, mStart - 2) + Char(cMaskBase + High(AMasked)) + Copy(mSearch, mStop, MaxInt);
    end;
    mStart := Pos(':\', mSearch, mStart + 1);
  end;
end;

/// <summary>Adressen unter APage in ALine wie MaskLibraryPaths durch Platzhalter ersetzen. Heißt der Benutzer oder
/// die Domäne wie der Eigentümer des Repositorys, zerstörte das Anonymisieren sonst die Verweise des Entwurfs.
/// </summary>
function MaskPageLinks(const ALine, APage: string; var AMasked: TArray<string>): string;
var
  mStart, mStop: Integer;
begin
  Result := ALine;
  mStart := Pos(APage.ToLower, Result.ToLower);
  while mStart > 0 do
  begin
    mStop := mStart + Length(APage);
    // „kunden-intern“ ist ein anderes Repository als „kunden“.
    if (mStop > Length(Result)) or CharInSet(Result[mStop], cPathEnd + ['/', '#']) then
    begin
      while (mStop <= Length(Result)) and not CharInSet(Result[mStop], cPathEnd) do
      begin
        Inc(mStop);
      end;
      AMasked := AMasked + [Copy(Result, mStart, mStop - mStart)];
      Result := Copy(Result, 1, mStart - 1) + Char(cMaskBase + High(AMasked)) + Copy(Result, mStop, MaxInt);
    end;
    mStart := Pos(APage.ToLower, Result.ToLower, mStart + 1);
  end;
end;

/// <summary>Die Platzhalter aus MaskLibraryPaths und MaskPageLinks wieder durch den Text ersetzen.</summary>
function Unmasked(const ALine: string; const AMasked: TArray<string>): string;
var
  mIndex: Integer;
begin
  Result := ALine;
  for mIndex := 0 to High(AMasked) do
  begin
    Result := StringReplace(Result, Char(cMaskBase + mIndex), AMasked[mIndex], []);
  end;
end;

/// <summary>ALine anonymisiert wie Fehlerberichte; Bibliothekspfade von Delphi, Adressen unter APage und schon
/// anonymisierte Dateien bleiben, damit der Hinweis nach dem Anonymisieren verschwindet.</summary>
function AnonymizedLine(const ALine: string; const ARoots, AIdentity: TArray<string>; const APage: string): string;
var
  mMasked: TArray<string>;
begin
  mMasked := nil;
  Result := StringReplace(ALine, TTextAnonymizer.cWorkspaceLabel + '/' + TTextAnonymizer.cFileLabel, cAnonymizedFile,
    [rfReplaceAll]);
  Result := MaskPageLinks(MaskLibraryPaths(Result, mMasked), APage, mMasked);
  Result := Unmasked(TTextAnonymizer.AnonymizePaths(Result, ARoots, AIdentity), mMasked);
  Result := StringReplace(Result, cAnonymizedFile, TTextAnonymizer.cWorkspaceLabel + '/' + TTextAnonymizer.cFileLabel,
    [rfReplaceAll]);
end;

{ Hinweise }

/// <summary>Hinweis der Art AKind an Zeile ALine (ab 1).</summary>
function Finding(AKind: TBugCheckKind; ALine: Integer; const ADetail: string): TBugCheckFinding;
begin
  Result.Kind := AKind;
  Result.Line := ALine;
  Result.Detail := ADetail;
end;

/// <summary>Hinweis zu Schritten: fehlend bzw. leer oder nicht nummeriert; nichts, wenn alles da ist.</summary>
procedure CheckSteps(const AReport: TReport; var AFindings: TArray<TBugCheckFinding>);
var
  mIndex: Integer;
begin
  mIndex := SectionIndex(AReport, TSectionKind.Steps);
  if mIndex < 0 then
  begin
    if NumberedLineCount(AReport) < cMinStepsWithoutHeading then
    begin
      AFindings := AFindings + [Finding(TBugCheckKind.MissingSteps, 0, '')];
    end;
    Exit;
  end;
  if not IsFilled(AReport, AReport.Sections[mIndex]) then
  begin
    AFindings := AFindings + [Finding(TBugCheckKind.MissingSteps, AReport.Sections[mIndex].Head + 1, '')];
  end
  else if LacksNumbers(AReport, AReport.Sections[mIndex]) then
  begin
    AFindings := AFindings + [Finding(TBugCheckKind.UnnumberedSteps, AReport.Sections[mIndex].Head + 1, '')];
  end;
end;

/// <summary>Hinweis AMissing, wenn der Abschnitt AKind fehlt oder leer ist.</summary>
procedure CheckSection(const AReport: TReport; AKind: TSectionKind; AMissing: TBugCheckKind;
  var AFindings: TArray<TBugCheckFinding>);
var
  mIndex: Integer;
begin
  mIndex := SectionIndex(AReport, AKind);
  if mIndex < 0 then
  begin
    AFindings := AFindings + [Finding(AMissing, 0, '')];
  end
  else if not IsFilled(AReport, AReport.Sections[mIndex]) then
  begin
    AFindings := AFindings + [Finding(AMissing, AReport.Sections[mIndex].Head + 1, '')];
  end;
end;

/// <summary>Hinweis zur ersten Zeile, die sich beim Anonymisieren ändert.</summary>
procedure CheckPrivate(const AReport: TReport; const ARoots, AIdentity: TArray<string>; const APage: string;
  var AFindings: TArray<TBugCheckFinding>);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(AReport.Lines) do
  begin
    if AnonymizedLine(AReport.Lines[mIndex], ARoots, AIdentity, APage) <> AReport.Lines[mIndex] then
    begin
      AFindings := AFindings + [Finding(TBugCheckKind.PrivateData, mIndex + 1, AReport.Lines[mIndex].Trim)];
      Exit;
    end;
  end;
end;

{ Einfügen }

/// <summary>Zeilen der Vorlage ohne Umbruch am Ende.</summary>
function TemplateLines(ASection: TIssueDraftSection; AEnglish: Boolean): TArray<string>;
var
  mBreak: string;
begin
  Result := TTextLines.SplitLines(TIssueDrafts.SectionTemplate(ASection, AEnglish).TrimRight([#13, #10]), mBreak);
end;

/// <summary>ABlock vor Zeile AAt einfügen, mit Leerzeile dahinter.</summary>
procedure InsertBefore(var AReport: TReport; AAt: Integer; const ABlock: TArray<string>);
begin
  AReport.Lines := TTextLines.ReplaceRange(AReport.Lines, AAt, 0, ABlock + ['']);
end;

/// <summary>ABlock ans Ende, durch eine Leerzeile vom Text getrennt; endet der Text mit einem Umbruch, auch der
/// Block.</summary>
procedure AppendBlock(var AReport: TReport; const ABlock: TArray<string>);
var
  mTrailing: Boolean;
begin
  mTrailing := (Length(AReport.Lines) > 1) and (AReport.Lines[High(AReport.Lines)] = '');
  if mTrailing then
  begin
    SetLength(AReport.Lines, Length(AReport.Lines) - 1);
  end;
  if (Length(AReport.Lines) > 0) and (AReport.Lines[High(AReport.Lines)].Trim <> '') then
  begin
    AReport.Lines := AReport.Lines + [''];
  end;
  AReport.Lines := AReport.Lines + ABlock;
  if mTrailing then
  begin
    AReport.Lines := AReport.Lines + [''];
  end;
end;

/// <summary>Kopfzeile des ersten Abschnitts aus AKinds; -1 ohne.</summary>
function FirstHeadOf(const AReport: TReport; const AKinds: TArray<TSectionKind>): Integer;
var
  mSpan: TSectionSpan;
  mKind: TSectionKind;
begin
  for mSpan in AReport.Sections do
  begin
    for mKind in AKinds do
    begin
      if mSpan.Kind = mKind then
      begin
        Exit(mSpan.Head);
      end;
    end;
  end;
  Result := -1;
end;

/// <summary>ABlock vor die Überschrift des ersten Abschnitts aus AKinds, ohne einen solchen ans Ende.</summary>
function Inserted(const AText: string; const ABlock: TArray<string>; const AKinds: TArray<TSectionKind>): string;
var
  mReport: TReport;
  mAt: Integer;
begin
  mReport := ReportOf(AText);
  mAt := FirstHeadOf(mReport, AKinds);
  if mAt >= 0 then
  begin
    InsertBefore(mReport, mAt, ABlock);
  end
  else
  begin
    AppendBlock(mReport, ABlock);
  end;
  Result := TextOf(mReport);
end;

/// <summary>AText mit einer leeren Zeile unter der Überschrift von Abschnitt ASection in AReport, wenn er leer ist und
/// dort gleich die nächste Überschrift, auch eine Zwischenüberschrift, oder das Ende folgt; sonst AText.</summary>
function WithRoom(const AText: string; const AReport: TReport; ASection: Integer): string;
var
  mReport: TReport;
  mSpan: TSectionSpan;
begin
  Result := AText;
  mSpan := AReport.Sections[ASection];
  if ((mSpan.Last < mSpan.First) or AReport.Heading[mSpan.First]) and not IsFilled(AReport, mSpan) then
  begin
    mReport := AReport;
    mReport.Lines := TTextLines.ReplaceRange(AReport.Lines, mSpan.First, 0, TArray<string>.Create(''));
    Result := TextOf(mReport);
  end;
end;

/// <summary>AReport mit dem Schritt aus der Kopfzeile von ASpan („Schritte: Datei öffnen“) als erstem Punkt darunter;
/// die Kopfzeile endet dann mit dem Doppelpunkt samt Auszeichnung („**Schritte:**“).</summary>
procedure MoveStepBelowHead(var AReport: TReport; const ASpan: TSectionSpan);
var
  mHead, mStep: string;
  mEnd: Integer;
  mNumbered: Boolean;
begin
  mHead := AReport.Lines[ASpan.First - 1];
  mEnd := Pos(':', mHead);
  while (mEnd < Length(mHead)) and CharInSet(mHead[mEnd + 1], ['*', '_']) do
  begin
    Inc(mEnd);
  end;
  mStep := '1. ' + ItemText(Copy(mHead, mEnd + 1, MaxInt), mNumbered);
  AReport.Lines[ASpan.First - 1] := Copy(mHead, 1, mEnd);
  AReport.Lines := TTextLines.ReplaceRange(AReport.Lines, ASpan.First, 0, TArray<string>.Create(mStep));
end;

/// <summary>Zeile AIndex von AReport als Schritt ANumber: ohne Einrückung und Aufzählungszeichen, ein Kommentar
/// davor bleibt.</summary>
function NumberedLine(const AReport: TReport; AIndex, ANumber: Integer): string;
var
  mLine: string;
  mNumbered: Boolean;
begin
  mLine := AReport.Lines[AIndex].Trim;
  Result := Copy(mLine, 1, Length(mLine) - Length(AReport.Shown[AIndex])) + IntToStr(ANumber) + '. ' +
    ItemText(AReport.Shown[AIndex], mNumbered);
end;

{ TBugChecks }

class function TBugChecks.IsBug(const AIssueType: string; const ALabels, ABugNames: TArray<string>): Boolean;
var
  mName, mLabel: string;
begin
  for mName in ABugNames do
  begin
    if (mName <> '') and SameText(AIssueType, mName) then
    begin
      Exit(True);
    end;
    for mLabel in ALabels do
    begin
      if (mName <> '') and SameText(mLabel, mName) then
      begin
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

class function TBugChecks.Check(const AText: string; const ARoots, AIdentity: TArray<string>; const APage: string):
  TArray<TBugCheckFinding>;
var
  mReport: TReport;
begin
  Result := nil;
  mReport := ReportOf(AText);
  if not ReportHasVersion(mReport) then
  begin
    Result := Result + [Finding(TBugCheckKind.MissingVersion, 0, '')];
  end;
  CheckSteps(mReport, Result);
  CheckSection(mReport, TSectionKind.Expected, TBugCheckKind.MissingExpected, Result);
  CheckSection(mReport, TSectionKind.Actual, TBugCheckKind.MissingActual, Result);
  CheckPrivate(mReport, ARoots, AIdentity, APage, Result);
end;

class function TBugChecks.Anonymized(const AText: string; const ARoots, AIdentity: TArray<string>;
  const APage: string): string;
var
  mReport: TReport;
  mIndex: Integer;
begin
  mReport := ReportOf(AText);
  for mIndex := 0 to High(mReport.Lines) do
  begin
    mReport.Lines[mIndex] := AnonymizedLine(mReport.Lines[mIndex], ARoots, AIdentity, APage);
  end;
  Result := TextOf(mReport);
end;

class function TBugChecks.WithVersion(const AText, AVersion: string): string;
begin
  Result := Inserted(AText, [AVersion], [TSectionKind.Steps, TSectionKind.Expected, TSectionKind.Actual]);
end;

class function TBugChecks.WithSection(const AText: string; ASection: TIssueDraftSection; AEnglish: Boolean): string;
const
  cKinds: array[TIssueDraftSection] of TSectionKind = (TSectionKind.Steps, TSectionKind.Expected,
    TSectionKind.Actual);
var
  mReport: TReport;
  mLater: TArray<TSectionKind>;
  mSection: Integer;
begin
  mReport := ReportOf(AText);
  mSection := SectionIndex(mReport, cKinds[ASection]);
  if mSection >= 0 then
  begin
    Exit(WithRoom(AText, mReport, mSection));
  end;
  mLater := nil;
  for mSection := Ord(ASection) + 1 to Ord(High(TIssueDraftSection)) do
  begin
    mLater := mLater + [cKinds[TIssueDraftSection(mSection)]];
  end;
  Result := Inserted(AText, TemplateLines(ASection, AEnglish), mLater);
end;

class function TBugChecks.WithNumberedSteps(const AText: string): string;
var
  mReport: TReport;
  mSpan: TSectionSpan;
  mIndex, mNumber: Integer;
begin
  mReport := ReportOf(AText);
  mIndex := SectionIndex(mReport, TSectionKind.Steps);
  if mIndex < 0 then
  begin
    Exit(AText);
  end;
  mSpan := mReport.Sections[mIndex];
  // Der Schritt neben der Überschrift ist der erste.
  mNumber := Ord(IsMeaningful(mSpan.Rest));
  for mIndex := mSpan.First to mSpan.Last do
  begin
    if IsStepLine(mReport, mIndex) then
    begin
      Inc(mNumber);
      mReport.Lines[mIndex] := NumberedLine(mReport, mIndex, mNumber);
    end;
  end;
  if IsMeaningful(mSpan.Rest) then
  begin
    MoveStepBelowHead(mReport, mSpan);
  end;
  Result := TextOf(mReport);
end;

end.
