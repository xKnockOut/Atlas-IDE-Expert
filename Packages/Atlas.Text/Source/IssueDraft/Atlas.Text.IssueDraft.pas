/// <summary>Entwurf eines Fehler-Issues aus einer Exception, einem Absturz- oder einem Leckbericht (#2643): Titel,
/// eigene Rahmen, voller Stapel, Umgebung und Schritte als Markdown.</summary>
/// <remarks>
/// Gemeinsam für Server (MCP analyze_report mit issueDraft) und Plugin (Dialog „Neues Issue“), rein auf
/// Zeichenketten, ohne VCL und ohne Dateisystem:
/// - Titel aus Exception-Klasse, oberster eigener Routine und Meldung, in einer Zeile; in der Meldung werden
///   Adressen, Zahlen und Pfade zu „…“ (CleanMessage), damit gleiche Fehler gleiche Titel haben und nichts Fremdes
///   im Titel steht.
/// - Die Meldung steht im Markdown als Code (mehrzeilig als Codeblock), ebenso generische Namen: Sonst entfernt
///   GitHub „&lt;pfad&gt;“ und „&lt;T&gt;“ als HTML, und „@name“ oder „#12“ werden zu Erwähnung und Verweis.
/// - Eigene Rahmen: nach den Kennzeichen in TIssueDraftInput.Own (der Aufrufer weiß, welche Units zum Projekt
///   gehören), sonst jeder Rahmen mit Unit oder Datei außerhalb der Bibliotheken
///   (TCrashReports.IsLibraryUnit). Ohne eigene Rahmen steht der volle Stapel offen da, sonst eingeklappt darunter.
/// - Datenschutz: Dateien und Module nur mit Namen (ohne Ordner); die Meldung läuft durch
///   TTextAnonymizer.AnonymizePaths mit den Arbeitsbereichen und Benutzer- und Rechnernamen des Aufrufers,
///   dieselben Regeln wie für Fehlerberichte (#108).
/// - Umgebung (Atlas-Version, Delphi, Plattform, Branch, Commit) füllt der Aufrufer; leere Teile entfallen.
/// - Verweise: Mit LinkRoot und LinkBase wird aus Datei:Zeile eines eigenen Rahmens ein Verweis auf die Zeile im
///   Repository; ob der Commit dort schon liegt, prüft der Aufrufer (sonst bleibt LinkBase leer).
/// - StackText: Klasse, Meldung und Stapel ohne Markdown für das Protokollfeld einer Issue-Vorlage.</remarks>
unit Atlas.Text.IssueDraft;

interface

uses
  Atlas.Text.CrashReport,
  Atlas.Text.LeakReport.Contract;

type
  /// <summary>Ein fester Text eines Entwurfs in beiden Sprachen (Atlas.Text kennt Atlas.Common nicht); auch für
  /// den Entwurf aus einer Notiz (Atlas.Text.Notes.Handoff).</summary>
  TIssueDraftText = record
    De: string;
    En: string;
    /// <summary>En bei AEnglish, sonst De.</summary>
    function Text(AEnglish: Boolean): string;
  end;

  /// <summary>Fertiger Entwurf: Titel und Beschreibung als Markdown.</summary>
  TIssueDraft = record
    Title: string;
    Markdown: string;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Abschnitt der Vorlage, den der Melder ausfüllt (#2646 fügt fehlende ein).</summary>
  TIssueDraftSection = (Steps, Expected, Actual);
{$SCOPEDENUMS OFF}

  /// <summary>Alles, was in den Entwurf eingeht.</summary>
  TIssueDraftInput = record
    ExceptionClass: string;
    ExceptionMessage: string;
    /// <summary>Name des geleakten Blocks (Klasse, String, Größe); '' bei einer Exception.</summary>
    LeakName: string;
    /// <summary>Anzahl gleichartiger Lecks; 0 bei einer Exception.</summary>
    LeakCount: Integer;
    /// <summary>Voller Stapel, oberster Rahmen zuerst, möglichst schon über die Map aufgelöst.</summary>
    Frames: TArray<TCrashFrame>;
    /// <summary>Je Rahmen: gehört er zum Projekt? Leer, wenn der Aufrufer das nicht weiß; dann gilt jeder Rahmen
    /// mit Ort außerhalb der Bibliotheken als eigener.</summary>
    Own: TArray<Boolean>;
    AtlasVersion: string;
    DelphiVersion: string;
    Platform: string;
    Branch: string;
    Commit: string;
    /// <summary>Commit ist der des letzten lokalen Builds, nicht sicher der des Programms mit dem Fehler.</summary>
    LastBuild: Boolean;
    /// <summary>Der Build enthielt nicht eingecheckte Änderungen.</summary>
    Dirty: Boolean;
    /// <summary>Arbeitsbereiche; Pfade darunter werden &lt;ws&gt;/&lt;datei&gt;.</summary>
    Roots: TArray<string>;
    /// <summary>Benutzer- und Rechnernamen, die nicht im Entwurf stehen dürfen.</summary>
    Identity: TArray<string>;
    /// <summary>Überschriften und feste Texte englisch statt deutsch.</summary>
    English: Boolean;
    /// <summary>Wurzel der Arbeitskopie; eigene Rahmen darunter werden mit LinkBase zu Verweisen. '' = ohne.
    /// </summary>
    LinkRoot: string;
    /// <summary>Adresse der Wurzel im Repository zum Commit („https://github.com/o/r/blob/1a2b…/“); '' = ohne
    /// Verweise.</summary>
    LinkBase: string;
    /// <summary>Dateien und Ordner mit vollem Pfad, die anders aussehen als im Commit von LinkBase: Ihre Zeilen stimmen
    /// dort nicht, sie bekommen keinen Verweis.</summary>
    Unlinked: TArray<string>;
    /// <summary>Exception und Stapel des Absturz-Threads aus einem gelesenen Bericht; Umgebung leer.</summary>
    class function FromCrash(const AReport: TCrashReport): TIssueDraftInput; static;
    /// <summary>Name, Anzahl und Stapel einer Leckgruppe; Umgebung leer.</summary>
    class function FromLeak(const AGroup: TLeakGroup): TIssueDraftInput; static;
  end;

  TIssueDrafts = class
  public const
    /// <summary>Längster Titel; längere enden mit „…“.</summary>
    cMaxTitleLength = 120;
    /// <summary>Höchstzahl der Rahmen im vollen Stapel.</summary>
    cMaxFrames = 60;
  public
    /// <summary>AMessage mit „…“ statt Adressen (6 und mehr Hexziffern, $… oder 0x…), Zahlen und absoluten Pfaden;
    /// Wörter mit Ziffern wie Win32 oder TForm1 bleiben.</summary>
    class function CleanMessage(const AMessage: string): string; static;
    /// <summary>Die eigenen Rahmen von AInput in Stapelreihenfolge (siehe TIssueDraftInput.Own).</summary>
    class function OwnFrames(const AInput: TIssueDraftInput): TArray<TCrashFrame>; static;
    /// <summary>Titel: Klasse (bzw. Leck mit Anzahl), „in“ oberste eigene Routine (ohne Klasse sie allein), „:“
    /// bereinigte Meldung;
    /// höchstens cMaxTitleLength Zeichen.</summary>
    class function Title(const AInput: TIssueDraftInput): string; static;
    /// <summary>Zeile mit Atlas-Version, Delphi und Plattform, Branch und Commit (kurz, dahinter LastBuild und
    /// Dirty); leere Teile entfallen.</summary>
    class function Environment(const AInput: TIssueDraftInput): string; static;
    /// <summary>Klasse bzw. Leck, Meldung und voller Stapel (höchstens cMaxFrames Rahmen) als Text ohne Markdown;
    /// '' ohne Angaben.</summary>
    class function StackText(const AInput: TIssueDraftInput): string; static;
    /// <summary>Markdown des Entwurfs ohne die Vorlage für Schritte, Erwartet und Tatsächlich und ohne Leerzeilen am
    /// Ende; für Formulare mit eigenen Feldern dafür.</summary>
    class function Details(const AInput: TIssueDraftInput): string; static;
    /// <summary>Titel und Markdown des Entwurfs.</summary>
    class function Build(const AInput: TIssueDraftInput): TIssueDraft; static;
    /// <summary>Überschrift des Abschnitts ASection mit Vorlage (Schritte: „1. …“, „2. …“), jede Zeile mit
    /// sLineBreak abgeschlossen; englisch mit AEnglish.</summary>
    class function SectionTemplate(ASection: TIssueDraftSection; AEnglish: Boolean): string; static;
    /// <summary>Zaun eines Codeblocks um AText: länger als jede Reihe von Rückstrichen darin, mindestens drei.
    /// </summary>
    class function Fence(const AText: string): string; static;
    /// <summary>AText als Code im Fließtext, Zeilenumbrüche als Leerzeichen: So bleiben Typparameter (TList&lt;T&gt;)
    /// stehen, die Markdown sonst für HTML hält. '' bleibt ''.</summary>
    class function CodeSpan(const AText: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Atlas.Text.Chars,
  Atlas.Text.Lines,
  Atlas.Text.Uris,
  Atlas.Text.Anonymize;

const
  cEllipsis = #$2026;
  cMiddleDot = #$00B7;
  /// <summary>Kurzform des Commits im Entwurf.</summary>
  cShortCommitLength = 8;
  /// <summary>Kürzere Hexzahlen ohne Präfix sind eher Wörter (Face, Add) als Adressen.</summary>
  cMinBareHexDigits = 6;
  cHexPrefix = '0x';
  cPascalExtension = '.pas';
  cBacktick = '`';
  cFence = '```';
  cBold = '**';

{$SCOPEDENUMS ON}
type
  TIssueDraftTextId = (Leak, OwnStack, Stack, FullStack, MoreFrames, LastBuild, Dirty, Steps, Expected, Actual);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TIssueDraftTextId] of TIssueDraftText = (
    (De: 'Speicherleck: %s (%d×)'; En: 'Memory leak: %s (%d×)'),
    (De: '### Stapel (eigene Rahmen)'; En: '### Stack (own frames)'),
    (De: '### Stapel'; En: '### Stack'),
    (De: '<details><summary>Voller Stapel (%d Rahmen)</summary>'; En: '<details><summary>Full stack (%d frames)</summary>'),
    (De: '… %d weitere Rahmen'; En: '… %d more frames'),
    (De: 'letzter lokaler Build'; En: 'last local build'),
    (De: 'geändert'; En: 'modified'),
    (De: '## Schritte'; En: '## Steps'),
    (De: '## Erwartet'; En: '## Expected'),
    (De: '## Tatsächlich'; En: '## Actual'));

{ TIssueDraftText }

function TIssueDraftText.Text(AEnglish: Boolean): string;
begin
  if AEnglish then
  begin
    Exit(En);
  end;
  Result := De;
end;

/// <summary>Text AId in der Sprache von AInput.</summary>
function Say(const AInput: TIssueDraftInput; AId: TIssueDraftTextId): string;
begin
  Result := cTexts[AId].Text(AInput.English);
end;

{ TIssueDraftInput }

class function TIssueDraftInput.FromCrash(const AReport: TCrashReport): TIssueDraftInput;
begin
  Result := Default(TIssueDraftInput);
  Result.ExceptionClass := AReport.ExceptionClass;
  Result.ExceptionMessage := AReport.ExceptionMessage;
  Result.Frames := AReport.CrashFrames;
end;

class function TIssueDraftInput.FromLeak(const AGroup: TLeakGroup): TIssueDraftInput;
var
  mLeak: TLeakFrame;
  mFrame: TCrashFrame;
begin
  Result := Default(TIssueDraftInput);
  Result.LeakName := AGroup.Name;
  Result.LeakCount := AGroup.Count;
  for mLeak in AGroup.Frames do
  begin
    mFrame := Default(TCrashFrame);
    mFrame.Address := mLeak.Address;
    mFrame.FileName := mLeak.FileName;
    mFrame.UnitName := mLeak.UnitName;
    mFrame.Routine := mLeak.Routine;
    mFrame.Line := mLeak.Line;
    Result.Frames := Result.Frames + [mFrame];
  end;
end;

{ Hilfen }

/// <summary>Besteht AText nur aus Hexziffern und ist nicht leer?</summary>
function IsHex(const AText: string): Boolean;
var
  mChar: Char;
begin
  for mChar in AText do
  begin
    if TTextChars.HexDigitValue(mChar) < 0 then
    begin
      Exit(False);
    end;
  end;
  Result := AText <> '';
end;

/// <summary>Ist das Wort AToken eine Zahl oder Adresse: Ziffern, 0x… oder mindestens sechs Hexziffern mit einer
/// Ziffer darunter?</summary>
function IsNumberToken(const AToken: string): Boolean;
begin
  if TTextChars.IsDigits(AToken) then
  begin
    Exit(True);
  end;
  if SameText(Copy(AToken, 1, Length(cHexPrefix)), cHexPrefix) and IsHex(Copy(AToken, Length(cHexPrefix) + 1,
    MaxInt)) then
  begin
    Exit(True);
  end;
  Result := (Length(AToken) >= cMinBareHexDigits) and IsHex(AToken) and (LastDelimiter('0123456789', AToken) > 0);
end;

/// <summary>Dateiname ohne Ordner, "\" und "/" als Trenner.</summary>
function BaseName(const APath: string): string;
begin
  Result := Copy(APath, LastDelimiter('\/', APath) + 1, MaxInt);
end;

/// <summary>Unit des Rahmens: Unit-Name, sonst der Dateiname ohne Endung.</summary>
function UnitOf(const AFrame: TCrashFrame): string;
begin
  Result := AFrame.UnitName;
  if Result = '' then
  begin
    Result := ChangeFileExt(BaseName(AFrame.FileName), '');
  end;
end;

/// <summary>„Datei.pas:Zeile“ ohne Ordner; ohne Datei aus der Unit, '' ohne beides.</summary>
function FileLineOf(const AFrame: TCrashFrame): string;
begin
  Result := BaseName(AFrame.FileName);
  if (Result = '') and (AFrame.UnitName <> '') then
  begin
    Result := AFrame.UnitName + cPascalExtension;
  end;
  if (Result <> '') and (AFrame.Line > 0) then
  begin
    Result := Result + ':' + IntToStr(AFrame.Line);
  end;
end;

/// <summary>Routine des Rahmens ohne die Unit davor (über die Map aufgelöste Rahmen tragen sie).</summary>
function RoutineOf(const AFrame: TCrashFrame): string;
begin
  Result := AFrame.Routine;
  if (AFrame.UnitName <> '') and Result.StartsWith(AFrame.UnitName + '.', True) then
  begin
    Result := Copy(Result, Length(AFrame.UnitName) + 2, MaxInt);
  end;
end;

/// <summary>Gilt Rahmen AIndex als eigener (siehe TIssueDraftInput.Own)?</summary>
function IsOwnFrame(const AInput: TIssueDraftInput; AIndex: Integer): Boolean;
begin
  if Length(AInput.Own) > 0 then
  begin
    Exit((AIndex < Length(AInput.Own)) and AInput.Own[AIndex]);
  end;
  Result := (UnitOf(AInput.Frames[AIndex]) <> '') and not TCrashReports.IsLibraryUnit(UnitOf(AInput.Frames[AIndex]));
end;

/// <summary>Meldung ohne Pfade, Benutzer- und Rechnernamen nach den Regeln der Fehlerberichte.</summary>
function SafeMessage(const AInput: TIssueDraftInput): string;
begin
  Result := TTextAnonymizer.AnonymizePaths(AInput.ExceptionMessage, AInput.Roots, AInput.Identity).Trim;
end;

/// <summary>Klasse der Exception bzw. Leck mit Anzahl.</summary>
function HeadOf(const AInput: TIssueDraftInput): string;
begin
  Result := AInput.ExceptionClass;
  if AInput.LeakName <> '' then
  begin
    Result := Format(Say(AInput, TIssueDraftTextId.Leak), [AInput.LeakName, AInput.LeakCount]);
  end;
end;

/// <summary>AText als Code in einer Zeile Markdown. Der Zaun aus Backticks ist länger als jede Folge im Text; mit
/// Abstand, wenn der Text mit einem Backtick beginnt oder endet.</summary>
function InlineCode(const AText: string): string;
var
  mChar: Char;
  mRun, mLongest: Integer;
begin
  mRun := 0;
  mLongest := 0;
  for mChar in AText do
  begin
    Inc(mRun);
    if mChar <> cBacktick then
    begin
      mRun := 0;
    end;
    mLongest := Max(mLongest, mRun);
  end;
  Result := AText;
  if Result.StartsWith(cBacktick) or Result.EndsWith(cBacktick) then
  begin
    Result := ' ' + Result + ' ';
  end;
  Result := StringOfChar(cBacktick, mLongest + 1) + Result + StringOfChar(cBacktick, mLongest + 1);
end;

/// <summary>AName für Markdown: ein generischer Name („TListe&lt;T&gt;“) als Code, sonst unverändert.</summary>
function NameCode(const AName: string): string;
begin
  Result := AName;
  if AName.Contains('<') then
  begin
    Result := InlineCode(AName);
  end;
end;

{ TIssueDrafts }

class function TIssueDrafts.CleanMessage(const AMessage: string): string;
var
  mText, mToken: string;
  mIndex, mEnd: Integer;
begin
  mText := StringReplace(TTextAnonymizer.AnonymizePaths(AMessage, nil, nil), TTextAnonymizer.cPathLabel, cEllipsis,
    [rfReplaceAll]);
  Result := '';
  mIndex := 1;
  while mIndex <= Length(mText) do
  begin
    if not TTextChars.IsIdentChar(mText[mIndex]) then
    begin
      Result := Result + mText[mIndex];
      Inc(mIndex);
      Continue;
    end;
    mEnd := TTextChars.IdentEnd(mText, mIndex);
    mToken := Copy(mText, mIndex, mEnd - mIndex);
    if (mIndex > 1) and (mText[mIndex - 1] = '$') and IsHex(mToken) then
    begin
      Result := Copy(Result, 1, Length(Result) - 1) + cEllipsis;
    end
    else if IsNumberToken(mToken) then
    begin
      Result := Result + cEllipsis;
    end
    else
    begin
      Result := Result + mToken;
    end;
    mIndex := mEnd;
  end;
end;

class function TIssueDrafts.OwnFrames(const AInput: TIssueDraftInput): TArray<TCrashFrame>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(AInput.Frames) do
  begin
    if IsOwnFrame(AInput, mIndex) then
    begin
      Result := Result + [AInput.Frames[mIndex]];
    end;
  end;
end;

class function TIssueDrafts.Title(const AInput: TIssueDraftInput): string;
var
  mOwn: TArray<TCrashFrame>;
  mMessage: string;
begin
  Result := HeadOf(AInput);
  mOwn := OwnFrames(AInput);
  if (Length(mOwn) > 0) and (RoutineOf(mOwn[0]) <> '') then
  begin
    if Result <> '' then
    begin
      Result := Result + ' in ';
    end;
    Result := Result + RoutineOf(mOwn[0]);
  end;
  mMessage := CleanMessage(TTextLines.CollapseSpace(SafeMessage(AInput))).TrimRight([' ', '.']);
  if (Result <> '') and (mMessage <> '') then
  begin
    Result := Result + ': ';
  end;
  Result := (Result + mMessage).Trim;
  if Length(Result) > cMaxTitleLength then
  begin
    Result := Copy(Result, 1, cMaxTitleLength - 1) + cEllipsis;
  end;
end;

/// <summary>Kopf ohne Markdown: Klasse bzw. Leck, dahinter die anonymisierte Meldung.</summary>
function PlainHead(const AInput: TIssueDraftInput): string;
begin
  Result := HeadOf(AInput);
  if (Result <> '') and (SafeMessage(AInput) <> '') then
  begin
    Result := Result + ': ';
  end;
  Result := Result + SafeMessage(AInput);
end;

/// <summary>Kopf als Markdown: Klasse bzw. Leck fett, dahinter die anonymisierte Meldung als Code, eine mehrzeilige
/// darunter als Codeblock.</summary>
function MarkdownHead(const AInput: TIssueDraftInput): string;
var
  mNames: TIssueDraftInput;
  mMessage: string;
begin
  mNames := AInput;
  mNames.ExceptionClass := NameCode(AInput.ExceptionClass);
  mNames.LeakName := NameCode(AInput.LeakName);
  Result := HeadOf(mNames);
  if Result <> '' then
  begin
    Result := cBold + Result + cBold;
  end;
  mMessage := TTextLines.NormalizeLineBreaks(SafeMessage(AInput), sLineBreak);
  if mMessage = '' then
  begin
    Exit;
  end;
  if Result <> '' then
  begin
    Result := Result + ':';
  end;
  if mMessage.Contains(sLineBreak) then
  begin
    Result := Result + sLineBreak + cFence + 'text' + sLineBreak + TTextAnonymizer.FenceSafe(mMessage) + sLineBreak +
      cFence;
  end
  else
  begin
    Result := Result + ' ' + InlineCode(mMessage);
  end;
  Result := Result.TrimLeft;
end;

/// <summary>Zeile des vollen Stapels: Adresse, Modul, Datei:Zeile, Routine; leere Teile entfallen.</summary>
function FullStackLine(const AFrame: TCrashFrame): string;
begin
  Result := '';
  if AFrame.Address <> 0 then
  begin
    Result := IntToHex(Int64(AFrame.Address), cShortCommitLength);
  end;
  Result := (Result + ' ' + BaseName(AFrame.Module)).Trim;
  Result := (Result + ' ' + FileLineOf(AFrame)).Trim;
  Result := TTextAnonymizer.FenceSafe((Result + ' ' + RoutineOf(AFrame)).Trim);
end;

/// <summary>Zeilen des vollen Stapels, höchstens TIssueDrafts.cMaxFrames.</summary>
procedure AppendFrames(ABuilder: TStringBuilder; const AInput: TIssueDraftInput);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(AInput.Frames) do
  begin
    if mIndex >= TIssueDrafts.cMaxFrames then
    begin
      ABuilder.AppendLine(Format(Say(AInput, TIssueDraftTextId.MoreFrames), [Length(AInput.Frames) - mIndex]));
      Break;
    end;
    ABuilder.AppendLine(FullStackLine(AInput.Frames[mIndex]));
  end;
end;

/// <summary>Voller Stapel als Codeblock.</summary>
procedure AppendFullStack(ABuilder: TStringBuilder; const AInput: TIssueDraftInput);
begin
  ABuilder.AppendLine(cFence + 'text');
  AppendFrames(ABuilder, AInput);
  ABuilder.AppendLine(cFence);
end;

/// <summary>APath mit „/“ als Trenner, ohne einen am Ende.</summary>
function SlashPath(const APath: string): string;
begin
  Result := APath.Replace('\', '/').TrimRight(['/']);
end;

/// <summary>Ist AFile (mit „/“) eine der Dateien aus AEntries, oder liegt sie in einem der Ordner?</summary>
function IsAmong(const AFile: string; const AEntries: TArray<string>): Boolean;
var
  mEntry: string;
begin
  Result := False;
  for mEntry in AEntries do
  begin
    Result := Result or (AFile + '/').StartsWith(SlashPath(mEntry) + '/', True);
  end;
end;

/// <summary>Adresse der Zeile von AFrame im Repository; '' ohne LinkBase, ohne Zeile, außerhalb von LinkRoot oder in
/// einer Datei aus Unlinked.</summary>
function LinkOf(const AInput: TIssueDraftInput; const AFrame: TCrashFrame): string;
var
  mRoot, mFile: string;
begin
  Result := '';
  if (AInput.LinkBase = '') or (AInput.LinkRoot = '') or (AFrame.Line <= 0) then
  begin
    Exit;
  end;
  mRoot := SlashPath(AInput.LinkRoot) + '/';
  mFile := SlashPath(AFrame.FileName);
  if mFile.StartsWith(mRoot, True) and not IsAmong(mFile, AInput.Unlinked) then
  begin
    Result := AInput.LinkBase.TrimRight(['/']) + '/' + TTextUris.PercentEncode(Copy(mFile, Length(mRoot) + 1,
      MaxInt)) + '#L' + IntToStr(AFrame.Line);
  end;
end;

/// <summary>Listenpunkt eines eigenen Rahmens: Datei:Zeile als Code (mit Verweis ins Repository, wenn bekannt),
/// dahinter die Routine.</summary>
function OwnLine(const AInput: TIssueDraftInput; const AFrame: TCrashFrame): string;
var
  mPlace: string;
begin
  mPlace := FileLineOf(AFrame);
  if mPlace <> '' then
  begin
    mPlace := '`' + mPlace + '`';
    if LinkOf(AInput, AFrame) <> '' then
    begin
      mPlace := '[' + mPlace + '](' + LinkOf(AInput, AFrame) + ')';
    end;
    mPlace := mPlace + ' ';
  end;
  Result := ('- ' + mPlace + NameCode(RoutineOf(AFrame))).TrimRight;
end;

/// <summary>Eigene Rahmen als Liste und der volle Stapel eingeklappt; ohne eigene Rahmen der volle Stapel offen.
/// </summary>
procedure AppendStacks(ABuilder: TStringBuilder; const AInput: TIssueDraftInput);
var
  mFrame: TCrashFrame;
  mOwn: TArray<TCrashFrame>;
begin
  if Length(AInput.Frames) = 0 then
  begin
    Exit;
  end;
  mOwn := TIssueDrafts.OwnFrames(AInput);
  if Length(mOwn) = 0 then
  begin
    ABuilder.AppendLine(Say(AInput, TIssueDraftTextId.Stack));
    AppendFullStack(ABuilder, AInput);
    ABuilder.AppendLine;
    Exit;
  end;
  ABuilder.AppendLine(Say(AInput, TIssueDraftTextId.OwnStack));
  for mFrame in mOwn do
  begin
    ABuilder.AppendLine(OwnLine(AInput, mFrame));
  end;
  ABuilder.AppendLine;
  ABuilder.AppendLine(Format(Say(AInput, TIssueDraftTextId.FullStack), [Length(AInput.Frames)])).AppendLine;
  AppendFullStack(ABuilder, AInput);
  ABuilder.AppendLine('</details>').AppendLine;
end;

/// <summary>Die nicht leeren Teile aus AParts.</summary>
function NonEmpty(const AParts: array of string): TArray<string>;
var
  mPart: string;
begin
  Result := nil;
  for mPart in AParts do
  begin
    if mPart <> '' then
    begin
      Result := Result + [mPart];
    end;
  end;
end;

/// <summary>Kurzer Commit, dahinter in Klammern, was ihn einschränkt (LastBuild, Dirty); '' ohne Commit.</summary>
function CommitOf(const AInput: TIssueDraftInput): string;
var
  mNotes: TArray<string>;
begin
  Result := Copy(AInput.Commit, 1, cShortCommitLength);
  mNotes := nil;
  if AInput.LastBuild then
  begin
    mNotes := [Say(AInput, TIssueDraftTextId.LastBuild)];
  end;
  if AInput.Dirty then
  begin
    mNotes := mNotes + [Say(AInput, TIssueDraftTextId.Dirty)];
  end;
  if (Result <> '') and (mNotes <> nil) then
  begin
    Result := Result + ' (' + string.Join(', ', mNotes) + ')';
  end;
end;

class function TIssueDrafts.Environment(const AInput: TIssueDraftInput): string;
var
  mAtlas: string;
begin
  mAtlas := '';
  if AInput.AtlasVersion <> '' then
  begin
    mAtlas := 'Atlas ' + AInput.AtlasVersion;
  end;
  Result := string.Join(' ' + cMiddleDot + ' ', NonEmpty([mAtlas, (AInput.DelphiVersion + ' ' + AInput.Platform).Trim,
    AInput.Branch, CommitOf(AInput)]));
end;

/// <summary>Vorlage für Schritte, Erwartet und Tatsächlich.</summary>
procedure AppendSteps(ABuilder: TStringBuilder; const AInput: TIssueDraftInput);
begin
  ABuilder.Append(TIssueDrafts.SectionTemplate(TIssueDraftSection.Steps, AInput.English)).AppendLine;
  ABuilder.Append(TIssueDrafts.SectionTemplate(TIssueDraftSection.Expected, AInput.English)).AppendLine;
  ABuilder.Append(TIssueDrafts.SectionTemplate(TIssueDraftSection.Actual, AInput.English));
end;

class function TIssueDrafts.SectionTemplate(ASection: TIssueDraftSection; AEnglish: Boolean): string;
const
  cHeadings: array[TIssueDraftSection] of TIssueDraftTextId = (TIssueDraftTextId.Steps, TIssueDraftTextId.Expected,
    TIssueDraftTextId.Actual);
var
  mInput: TIssueDraftInput;
begin
  mInput := Default(TIssueDraftInput);
  mInput.English := AEnglish;
  Result := Say(mInput, cHeadings[ASection]) + sLineBreak;
  if ASection = TIssueDraftSection.Steps then
  begin
    Result := Result + '1. ' + cEllipsis + sLineBreak + '2. ' + cEllipsis + sLineBreak;
  end;
end;

class function TIssueDrafts.StackText(const AInput: TIssueDraftInput): string;
var
  mBuilder: TStringBuilder;
begin
  mBuilder := TStringBuilder.Create;
  try
    mBuilder.AppendLine(PlainHead(AInput));
    AppendFrames(mBuilder, AInput);
    Result := mBuilder.ToString.Trim;
  finally
    mBuilder.Free;
  end;
end;

class function TIssueDrafts.Details(const AInput: TIssueDraftInput): string;
var
  mBuilder: TStringBuilder;
begin
  mBuilder := TStringBuilder.Create;
  try
    mBuilder.AppendLine(MarkdownHead(AInput)).AppendLine;
    AppendStacks(mBuilder, AInput);
    mBuilder.Append(Environment(AInput));
    Result := mBuilder.ToString.TrimRight;
  finally
    mBuilder.Free;
  end;
end;

class function TIssueDrafts.Build(const AInput: TIssueDraftInput): TIssueDraft;
var
  mBuilder: TStringBuilder;
begin
  Result.Title := Title(AInput);
  mBuilder := TStringBuilder.Create;
  try
    mBuilder.AppendLine(Details(AInput)).AppendLine;
    AppendSteps(mBuilder, AInput);
    Result.Markdown := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

class function TIssueDrafts.Fence(const AText: string): string;
begin
  Result := cFence;
  while Pos(Result, AText) > 0 do
  begin
    Result := Result + cBacktick;
  end;
end;

class function TIssueDrafts.CodeSpan(const AText: string): string;
begin
  Result := AText.Replace(#13#10, ' ').Replace(#13, ' ').Replace(#10, ' ');
  if Result <> '' then
  begin
    Result := InlineCode(Result);
  end;
end;

end.
