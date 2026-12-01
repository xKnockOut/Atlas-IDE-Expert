unit Atlas.IDE.Tracker.Issues.NewIssue;

// „Issue anlegen …“ (#1268), ohne VCL und Open Tools API: Vorschlag für Titel
// und Beschreibung aus dem Editor (Auswahl, TODO unter dem Cursor, Fundstelle
// mit Unit, Zeile, Methode, Branch und Commit, Codeausschnitt) bzw. aus
// Befunden der Atlas-Prüfung, das Eintragen der Kennung in das TODO und die
// Anfragen an den Tracker.
// - TODO-Kommentare in einer Zeile: // TODO …, { TODO … } und (* TODO … *)
//   (auch FIXME, auch mit den Optionen der IDE: { TODO -oMarco -cGUI : … }).
//   WithKey macht daraus // TODO ATL-130: … bzw. { TODO -oMarco : ATL-130: … }.
//   Kommentare in Strings und Direktiven ({$ …}) zählen nicht.
// - YouTrack: Projekt-ID über GET /api/admin/projects?fields=id,shortName
//   (das Kürzel aus der Zuordnung, #1261), Felder Typ, Priorität und
//   Zuständig über /api/admin/projects/<id>/customFields, Anlegen mit
//   POST /api/issues (project.id, summary, description, customFields).
// - GitHub: POST /repos/<owner>/<repo>/issues (title, body, labels,
//   assignees); Typ und Priorität sind Labels (GET /labels), Zuständige aus
//   GET /assignees. Dazu Issue-Vorlagen, Meilenstein, Issue-Typ und
//   Issue-Felder (#2137, Atlas.IDE.Tracker.Issues.NewIssueGitHub): Hat das
//   Repository Issue-Typen, ist „Typ“ der Issue-Typ statt eines Labels.
// - Eigener Benutzer für „mir zuweisen“ über IAtlasTrackerProvider.ProbeUrl.
// Geschrieben wird nur über IAtlasCiSend (nur mit Token, nur https, ohne
// Weiterleitungen). Die Texte der Beschreibung (Fundstelle, Zeile, …) kommen
// über TAtlasNewIssueLabels von der Oberfläche; hier steht nur der Aufbau.

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.NewIssueGitHub;

type
{$SCOPEDENUMS ON}
  /// <summary>Schreibweise eines TODO-Kommentars.</summary>
  TAtlasTodoStyle = (None, Slashes, Braces, Parens);
  /// <summary>Ergebnis von „Anlegen“.</summary>
  TAtlasNewIssueOutcome = (Created, NoToken, NotConfigured, Rejected, ProjectUnknown, Invalid, Unreadable,
    ServerError, Unreachable);
{$SCOPEDENUMS OFF}

  /// <summary>TODO-Kommentar in einer Zeile; Positionen ab 1 in der Zeile.</summary>
  TAtlasTodoComment = record
    Style: TAtlasTodoStyle;
    /// <summary>"TODO" bzw. "FIXME" wie geschrieben.</summary>
    Keyword: string;
    /// <summary>Text nach Marke, Optionen und Doppelpunkt, ohne Leerraum am Rand; ohne eine schon eingetragene
    /// Kennung.</summary>
    Text: string;
    /// <summary>Schon eingetragene Kennung ("ATL-130", "#12"); '' ohne.</summary>
    Key: string;
    /// <summary>Erstes Zeichen nach der Marke.</summary>
    KeywordEnd: Integer;
    /// <summary>Erstes Zeichen des Texts (bzw. der Kennung); bei leerem Text das Ende des Inhalts.</summary>
    TextStart: Integer;
    /// <summary>Die Marke hat Optionen der IDE (-o, -c, Priorität) vor einem Doppelpunkt.</summary>
    HasOptions: Boolean;
  end;

  /// <summary>Stelle im Editor, aus der der Vorschlag entsteht.</summary>
  TAtlasNewIssueContext = record
    /// <summary>Datei; in die Beschreibung kommt nur der Name ohne Pfad.</summary>
    FileName: string;
    /// <summary>Zeile des Cursors ab 1.</summary>
    Line: Integer;
    /// <summary>"TKlasse.Methode" um den Cursor; '' außerhalb.</summary>
    Method: string;
    Branch: string;
    /// <summary>Vollständiger Hash bzw. SVN-Revision; in die Beschreibung kommen 7 Zeichen.</summary>
    Commit: string;
    /// <summary>Ausgewählter Text; '' ohne Auswahl.</summary>
    Selection: string;
    /// <summary>Erste Zeile der Auswahl ab 1 (für die Fundstelle); 0 = Line.</summary>
    SelectionLine: Integer;
    /// <summary>Alle Zeilen der Datei (für ±5 Zeilen um den Cursor ohne Auswahl).</summary>
    Lines: TArray<string>;
    class function Empty: TAtlasNewIssueContext; static;
  end;

  /// <summary>Ein Befund der Atlas-Prüfung, wie er in die Beschreibung geht.</summary>
  TAtlasNewIssueFinding = record
    /// <summary>Regelkennung bzw. Meldungsnummer des Compilers.</summary>
    Rule: string;
    Message: string;
    /// <summary>"Unit1.pas:12:5".</summary>
    Location: string;
    /// <summary>Betroffene Zeile; '' wenn unbekannt.</summary>
    LineText: string;
    class function Create(const ARule, AMessage, ALocation, ALineText: string): TAtlasNewIssueFinding; static;
  end;

  /// <summary>Beschriftungen der Beschreibung in der Sprache der Oberfläche.</summary>
  TAtlasNewIssueLabels = record
    /// <summary>"Fundstelle".</summary>
    Location: string;
    /// <summary>"Zeile".</summary>
    Line: string;
    Method: string;
    Branch: string;
    Commit: string;
    /// <summary>"Befunde".</summary>
    Findings: string;
    /// <summary>Titel für mehrere Befunde mit %d (Anzahl) und %s (Unit): "%d Befunde in %s".</summary>
    FindingsTitle: string;
    /// <summary>Deutsche Beschriftungen (Tests und Rückfall).</summary>
    class function German: TAtlasNewIssueLabels; static;
  end;

  /// <summary>Auswahllisten des Trackers für Typ, Priorität und Zuständig.</summary>
  TAtlasNewIssueFields = record
    /// <summary>YouTrack: Namen der Felder im Projekt ("Type", "Typ", …); '' = gibt es nicht. GitHub: ''.</summary>
    TypeField: string;
    PriorityField: string;
    AssigneeField: string;
    Types: TArray<string>;
    Priorities: TArray<string>;
    /// <summary>Anmeldenamen.</summary>
    Assignees: TArray<string>;
    /// <summary>Eigener Anmeldename; '' unbekannt.</summary>
    Me: string;
    /// <summary>GitHub (#2137): Vorlagen, Meilensteine, Issue-Typen und Issue-Felder; leer bei YouTrack.</summary>
    GitHub: TAtlasGitHubIssueMeta;
    class function Empty: TAtlasNewIssueFields; static;
  end;

  /// <summary>Was gesendet wird, wie im Dialog bearbeitet.</summary>
  TAtlasNewIssueDraft = record
    Title: string;
    Description: string;
    /// <summary>'' = nicht setzen.</summary>
    IssueType: string;
    Priority: string;
    Assignee: string;
    /// <summary>„mir zuweisen“: Zuständig ist der angemeldete Benutzer (ersetzt Assignee).</summary>
    AssignToMe: Boolean;
    /// <summary>Feldnamen aus TAtlasNewIssueFields (YouTrack); '' = übliche Namen.</summary>
    TypeField: string;
    PriorityField: string;
    AssigneeField: string;
    /// <summary>GitHub (#2137): Labels und Zuständige der Vorlage, Meilenstein, Issue-Typ, Projekte, Felder.
    /// </summary>
    GitHub: TAtlasGitHubDraft;
    class function Empty: TAtlasNewIssueDraft; static;
  end;

  TAtlasNewIssueResult = record
    Outcome: TAtlasNewIssueOutcome;
    /// <summary>"ATL-130" bzw. "#130".</summary>
    Key: string;
    Number: Integer;
    /// <summary>Seite des Issues für den Browser; '' ohne.</summary>
    Page: string;
    HttpStatus: Integer;
    /// <summary>Meldung des Trackers bei 400/422 (gekürzt); '' ohne.</summary>
    TrackerMessage: string;
    /// <summary>GitHub (#2137): was das angelegte Issue nicht trägt (Meilenstein, Typ, Projekte).</summary>
    Dropped: TAtlasGitHubDropped;
    class function Create(AOutcome: TAtlasNewIssueOutcome): TAtlasNewIssueResult; static;
  end;

  TAtlasNewIssues = class
  public const
    /// <summary>Zeilen über und unter dem Cursor im Codeausschnitt ohne Auswahl.</summary>
    cContextLines = 5;
    /// <summary>Höchstens so lang wird der vorgeschlagene Titel.</summary>
    cMaxTitle = 120;
    /// <summary>Höchstens so viele Zeilen hat der Codeausschnitt einer Auswahl.</summary>
    cMaxCodeLines = 60;
    /// <summary>Zeitgrenze für Anlegen bzw. Listen laden insgesamt.</summary>
    cTimeoutMs = 10000;
    /// <summary>Höchstens so viele Einträge je Auswahlliste.</summary>
    cMaxValues = 100;
  public
    /// <summary>TODO- bzw. FIXME-Kommentar in ALine; False ohne.</summary>
    class function TodoAt(const ALine: string; out ATodo: TAtlasTodoComment): Boolean; static;
    /// <summary>ALine mit AKey im TODO: "// TODO ATL-130: Text"; unverändert ohne TODO oder mit schon
    /// eingetragener Kennung.</summary>
    class function WithKey(const ALine, AKey: string): string; static;
    /// <summary>Kommentar "// ATL-130" für eine Zeile ohne TODO.</summary>
    class function KeyComment(const AKey: string): string; static;
    /// <summary>ALine mit KeyComment am Ende (nach einem Leerzeichen); eine leere Zeile wird zum Kommentar.</summary>
    class function WithKeyComment(const ALine, AKey: string): string; static;
    /// <summary>Titel: erste nicht leere Zeile der Auswahl, sonst Text des TODO unter dem Cursor, sonst ''.</summary>
    class function TitleOf(const AContext: TAtlasNewIssueContext): string; static;
    /// <summary>Auswahl (höchstens MaxCodeLines Zeilen) bzw. ±ContextLines Zeilen um den Cursor; Einrückung, die
    /// alle Zeilen teilen, fällt weg.</summary>
    class function CodeOf(const AContext: TAtlasNewIssueContext): string; static;
    /// <summary>Fundstelle, Methode, Branch und Commit (Markdown); den Codeausschnitt setzt Compose dazu.</summary>
    class function DescriptionOf(const AContext: TAtlasNewIssueContext; const ALabels: TAtlasNewIssueLabels): string;
      static;
    /// <summary>ADescription, mit AIncludeCode und nicht leerem ACode gefolgt vom Code-Block "pascal". So bleibt
    /// der Codeausschnitt im Dialog ein eigenes Häkchen.</summary>
    class function Compose(const ADescription, ACode: string; AIncludeCode: Boolean): string; static;
    /// <summary>Code-Block "pascal"; enthält ACode selbst ```, dann mit ~~~.</summary>
    class function CodeBlock(const ACode: string): string; static;
    /// <summary>Ein Befund: "Regel: Meldung"; mehrere: ALabels.FindingsTitle mit Anzahl und Unit des ersten.
    /// </summary>
    class function TitleOfFindings(const AFindings: TArray<TAtlasNewIssueFinding>;
      const ALabels: TAtlasNewIssueLabels): string; static;
    /// <summary>Branch und Commit aus AContext, dann die Liste der Befunde mit Regel, Meldung und Fundstelle.
    /// </summary>
    class function DescriptionOfFindings(const AFindings: TArray<TAtlasNewIssueFinding>;
      const AContext: TAtlasNewIssueContext; const ALabels: TAtlasNewIssueLabels): string; static;
    /// <summary>Codeausschnitt zu Befunden: je Befund "// Unit1.pas:12:5" und die Zeile; '' ohne Zeilen.</summary>
    class function CodeOfFindings(const AFindings: TArray<TAtlasNewIssueFinding>): string; static;
    /// <summary>Kürzt auf MaxTitle Zeichen mit „…“, Zeilenumbrüche zu Leerzeichen.</summary>
    class function ShortTitle(const AText: string): string; static;
    { YouTrack }
    class function YouTrackProjectsUrl(const ATarget: TAtlasTrackerTarget): string; static;
    /// <summary>ID zum Kürzel AShortName (ohne Groß-/Kleinschreibung); False ohne Treffer oder bei ungültigem JSON.
    /// </summary>
    class function ParseYouTrackProject(const AText, AShortName: string; out AId: string): Boolean; static;
    class function YouTrackFieldsUrl(const ATarget: TAtlasTrackerTarget; const AProjectId: string): string; static;
    /// <summary>Typ, Priorität und Zuständig aus /customFields; False bei ungültigem JSON.</summary>
    class function ParseYouTrackFields(const AText: string; var AFields: TAtlasNewIssueFields): Boolean; static;
    class function YouTrackCreateUrl(const ATarget: TAtlasTrackerTarget): string; static;
    class function YouTrackBody(const AProjectId: string; const ADraft: TAtlasNewIssueDraft;
      const AMe: string): string; static;
    /// <summary>"idReadable" und "numberInProject" der Antwort; False ohne Kennung.</summary>
    class function ParseYouTrackCreated(const AText: string; out AKey: string; out ANumber: Integer): Boolean;
      static;
    { GitHub }
    class function GitHubCreateUrl(const ATarget: TAtlasTrackerTarget): string; static;
    class function GitHubLabelsUrl(const ATarget: TAtlasTrackerTarget): string; static;
    class function GitHubAssigneesUrl(const ATarget: TAtlasTrackerTarget): string; static;
    class function GitHubBody(const ADraft: TAtlasNewIssueDraft; const AMe: string): string; static;
    /// <summary>"number" der Antwort; False ohne.</summary>
    class function ParseGitHubCreated(const AText: string; out ANumber: Integer): Boolean; static;
    /// <summary>Werte AName ("name", "login") aus einer JSON-Liste von Objekten; False bei ungültigem JSON.
    /// </summary>
    class function ParseNames(const AText, AName: string; out ANames: TArray<string>): Boolean; static;
    /// <summary>"login" aus der Antwort von ProbeUrl; '' ohne.</summary>
    class function ParseLogin(const AText: string): string; static;
    { Ablauf (im Hintergrund) }
    /// <summary>Auswahllisten und eigener Benutzer, bei GitHub dazu Vorlagen (nach ARequest), Meilensteine,
    /// Issue-Typen und Issue-Felder; False, wenn nichts gelesen werden konnte (dann bleiben die Felder frei
    /// eintippbar).</summary>
    class function LoadFields(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
      const ATransport: IAtlasCiTransport; const ARequest: TAtlasGitHubMetaRequest;
      out AFields: TAtlasNewIssueFields): Boolean; static;
    /// <summary>Legt das Issue an; ohne Transport (kein Token) oder ohne IAtlasCiSend kein Netz.</summary>
    class function CreateIssue(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
      const ATransport: IAtlasCiTransport; const ADraft: TAtlasNewIssueDraft): TAtlasNewIssueResult; static;
  end;

implementation

uses
  System.Classes,
  System.Diagnostics,
  System.Math,
  System.JSON,
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Text.Uris,
  Atlas.Text.Lines,
  Atlas.IDE.Tracker.Issues.Internals.GitHubApi,
  Atlas.IDE.Tracker.Issues.QueryTest,
  System.StrUtils;

const
  // Übliche Namen der Felder in YouTrack, auch auf Deutsch angelegte Projekte.
  cYouTrackTypeNames: array[0..1] of string = ('Type', 'Typ');
  cYouTrackPriorityNames: array[0..1] of string = ('Priority', 'Priorität');
  cYouTrackAssigneeNames: array[0..2] of string = ('Assignee', 'Zuständig', 'Bearbeiter');

{ TAtlasNewIssueContext }

class function TAtlasNewIssueContext.Empty: TAtlasNewIssueContext;
begin
  Result := Default(TAtlasNewIssueContext);
  Result.Lines := nil;
end;

{ TAtlasNewIssueFinding }

class function TAtlasNewIssueFinding.Create(const ARule, AMessage, ALocation,
  ALineText: string): TAtlasNewIssueFinding;
begin
  Result.Rule := ARule;
  Result.Message := AMessage;
  Result.Location := ALocation;
  Result.LineText := ALineText;
end;

{ TAtlasNewIssueLabels }

class function TAtlasNewIssueLabels.German: TAtlasNewIssueLabels;
const
  cFindingsTitle = '%d Befunde in %s';
begin
  Result.Location := 'Fundstelle';
  Result.Line := 'Zeile';
  Result.Method := 'Methode';
  Result.Branch := 'Branch';
  Result.Commit := 'Commit';
  Result.Findings := 'Befunde';
  Result.FindingsTitle := cFindingsTitle;
end;

{ TAtlasNewIssueFields }

class function TAtlasNewIssueFields.Empty: TAtlasNewIssueFields;
begin
  Result := Default(TAtlasNewIssueFields);
  Result.Types := nil;
  Result.Priorities := nil;
  Result.Assignees := nil;
  Result.GitHub := TAtlasGitHubIssueMeta.Empty;
end;

{ TAtlasNewIssueDraft }

class function TAtlasNewIssueDraft.Empty: TAtlasNewIssueDraft;
begin
  Result := Default(TAtlasNewIssueDraft);
  Result.GitHub := TAtlasGitHubDraft.Empty;
end;

{ TAtlasNewIssueResult }

class function TAtlasNewIssueResult.Create(AOutcome: TAtlasNewIssueOutcome): TAtlasNewIssueResult;
begin
  Result := Default(TAtlasNewIssueResult);
  Result.Outcome := AOutcome;
  Result.Dropped := TAtlasGitHubDropped.Empty;
end;

{ Hilfen }

function IsSpace(ACh: Char): Boolean;
begin
  Result := (ACh = ' ') or (ACh = #9);
end;

function IsKeyChar(ACh: Char): Boolean;
begin
  Result := CharInSet(ACh, ['A'..'Z', 'a'..'z', '0'..'9', '_']);
end;

/// <summary>Erste Stelle ab AIndex (vor ATo), die kein Leerraum ist.</summary>
function SkipSpaces(const ALine: string; AIndex, ATo: Integer): Integer;
begin
  Result := AIndex;
  while (Result < ATo) and IsSpace(ALine[Result]) do
  begin
    Inc(Result);
  end;
end;

/// <summary>Stelle hinter "#" bzw. "ATL-" ab AStart; 0 ohne.</summary>
function KeyPrefixEnd(const AText: string; AStart: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  if AStart > Length(AText) then
  begin
    Exit;
  end;
  if AText[AStart] = '#' then
  begin
    Exit(AStart + 1);
  end;
  mIndex := AStart;
  while (mIndex <= Length(AText)) and CharInSet(AText[mIndex], ['A'..'Z', '0'..'9', '_']) do
  begin
    Inc(mIndex);
  end;
  if CharInSet(AText[AStart], ['A'..'Z']) and (mIndex <= Length(AText)) and (AText[mIndex] = '-') then
  begin
    Result := mIndex + 1;
  end;
end;

/// <summary>Länge einer Kennung "ATL-130" bzw. "#130" ab AStart in AText; 0 ohne.</summary>
function KeyLength(const AText: string; AStart: Integer): Integer;
var
  mIndex, mEnd: Integer;
begin
  Result := 0;
  mIndex := KeyPrefixEnd(AText, AStart);
  if mIndex = 0 then
  begin
    Exit;
  end;
  mEnd := mIndex;
  while (mEnd <= Length(AText)) and CharInSet(AText[mEnd], ['0'..'9']) do
  begin
    Inc(mEnd);
  end;
  // Danach Ende, Leerraum oder Doppelpunkt: "ATL-130x" ist keine Kennung.
  if (mEnd > mIndex) and not ((mEnd <= Length(AText)) and IsKeyChar(AText[mEnd])) then
  begin
    Result := mEnd - AStart;
  end;
end;

/// <summary>"TODO" bzw. "FIXME" als eigenes Wort ab AFrom (nach Leerraum); „TODOs“ oder „TODO-Liste“ sind keine
/// Einträge.</summary>
function KeywordAt(const ALine: string; AFrom, ATo: Integer; out AStart, AEnd: Integer): Boolean;
var
  mWord: string;
begin
  AStart := SkipSpaces(ALine, AFrom, ATo);
  AEnd := AStart;
  while (AEnd < ATo) and CharInSet(ALine[AEnd], ['A'..'Z', 'a'..'z']) do
  begin
    Inc(AEnd);
  end;
  mWord := Copy(ALine, AStart, AEnd - AStart);
  Result := (SameText(mWord, 'TODO') or SameText(mWord, 'FIXME')) and
    ((AEnd >= ATo) or IsSpace(ALine[AEnd]) or (ALine[AEnd] = ':'));
end;

/// <summary>Optionen der IDE ({ TODO 1 -oMarco -cGUI : Text }) beginnen an AIndex.</summary>
function HasIdeOptions(const ALine: string; AIndex, ATo: Integer): Boolean;
begin
  Result := (AIndex < ATo) and (CharInSet(ALine[AIndex], ['0'..'9']) or ((ALine[AIndex] = '-') and
    (AIndex + 1 < ATo) and CharInSet(ALine[AIndex + 1], ['o', 'O', 'c', 'C'])));
end;

/// <summary>Anfang des Texts nach dem Schlüsselwort: nach den Optionen der IDE bzw. einem Doppelpunkt.</summary>
function TextStartAfter(const ALine: string; AIndex, ATo: Integer; var AHasOptions: Boolean): Integer;
var
  mColon: Integer;
begin
  Result := SkipSpaces(ALine, AIndex, ATo);
  if HasIdeOptions(ALine, Result, ATo) then
  begin
    mColon := Result;
    while (mColon < ATo) and (ALine[mColon] <> ':') do
    begin
      Inc(mColon);
    end;
    if mColon < ATo then
    begin
      AHasOptions := True;
      Result := SkipSpaces(ALine, mColon + 1, ATo);
    end;
  end
  else if (Result < ATo) and (ALine[Result] = ':') then
  begin
    Result := SkipSpaces(ALine, Result + 1, ATo);
  end;
end;

/// <summary>Kennung am Anfang des Texts ("ATL-130: …") in ATodo.Key, der Text dann ohne sie.</summary>
procedure ReadKey(const ALine: string; AIndex, ATo: Integer; var ATodo: TAtlasTodoComment);
var
  mKeyLength, mIndex: Integer;
begin
  mKeyLength := KeyLength(ALine, AIndex);
  if (mKeyLength = 0) or (AIndex + mKeyLength > ATo) then
  begin
    Exit;
  end;
  ATodo.Key := Copy(ALine, AIndex, mKeyLength);
  mIndex := AIndex + mKeyLength;
  if (mIndex < ATo) and (ALine[mIndex] = ':') then
  begin
    Inc(mIndex);
  end;
  ATodo.Text := Trim(Copy(ALine, mIndex, ATo - mIndex));
end;

/// <summary>Inhalt eines Kommentars von AFrom bis vor ATo (ab 1) auf TODO prüfen.</summary>
function ParseBody(const ALine: string; AFrom, ATo: Integer; AStyle: TAtlasTodoStyle;
  out ATodo: TAtlasTodoComment): Boolean;
var
  mStart, mWordEnd, mIndex: Integer;
begin
  Result := KeywordAt(ALine, AFrom, ATo, mStart, mWordEnd);
  if not Result then
  begin
    Exit;
  end;
  ATodo := Default(TAtlasTodoComment);
  ATodo.Style := AStyle;
  ATodo.Keyword := Copy(ALine, mStart, mWordEnd - mStart);
  ATodo.KeywordEnd := mWordEnd;
  mIndex := TextStartAfter(ALine, mWordEnd, ATo, ATodo.HasOptions);
  ATodo.TextStart := mIndex;
  ATodo.Text := Trim(Copy(ALine, mIndex, ATo - mIndex));
  ReadKey(ALine, mIndex, ATo, ATodo);
end;

function IsAt(const ALine: string; AIndex: Integer; const AText: string): Boolean;
begin
  Result := Copy(ALine, AIndex, Length(AText)) = AText;
end;

/// <summary>Zeilenkommentar an AIndex; "///" (XML-Doku) zählt wie "//".</summary>
function SlashTodo(const ALine: string; AIndex: Integer; out ATodo: TAtlasTodoComment): Boolean;
var
  mBody: Integer;
begin
  mBody := AIndex + 2;
  while (mBody <= Length(ALine)) and (ALine[mBody] = '/') do
  begin
    Inc(mBody);
  end;
  Result := ParseBody(ALine, mBody, Length(ALine) + 1, TAtlasTodoStyle.Slashes, ATodo);
end;

/// <summary>Blockkommentar zwischen AOpen und AClose ab AIndex (Direktiven zählen nicht); AIndex danach auf dem
/// letzten Zeichen des Kommentars.</summary>
function BlockTodo(const ALine: string; var AIndex: Integer; const AOpen, AClose: string; AStyle: TAtlasTodoStyle;
  out ATodo: TAtlasTodoComment): Boolean;
var
  mBody, mClose: Integer;
begin
  mBody := AIndex + Length(AOpen);
  mClose := Pos(AClose, ALine, mBody);
  if mClose = 0 then
  begin
    mClose := Length(ALine) + 1;
  end;
  Result := not IsAt(ALine, mBody, '$') and ParseBody(ALine, mBody, mClose, AStyle, ATodo);
  AIndex := mClose + Length(AClose) - 1;
end;

/// <summary>Kommentar an AIndex auf TODO prüfen; AStop: die Suche ist zu Ende (Zeilenkommentar oder gefunden).
/// </summary>
function CommentTodo(const ALine: string; var AIndex: Integer; var ATodo: TAtlasTodoComment;
  out AStop: Boolean): Boolean;
begin
  Result := False;
  AStop := IsAt(ALine, AIndex, '//');
  if AStop then
  begin
    Result := SlashTodo(ALine, AIndex, ATodo);
  end
  else if ALine[AIndex] = '{' then
  begin
    Result := BlockTodo(ALine, AIndex, '{', '}', TAtlasTodoStyle.Braces, ATodo);
  end
  else if IsAt(ALine, AIndex, '(*') then
  begin
    Result := BlockTodo(ALine, AIndex, '(*', '*)', TAtlasTodoStyle.Parens, ATodo);
  end;
  AStop := AStop or Result;
end;

{ TAtlasNewIssues }

class function TAtlasNewIssues.TodoAt(const ALine: string; out ATodo: TAtlasTodoComment): Boolean;
var
  mIndex: Integer;
  mInString, mStop: Boolean;
begin
  ATodo := Default(TAtlasTodoComment);
  Result := False;
  mInString := False;
  mIndex := 1;
  while mIndex <= Length(ALine) do
  begin
    if ALine[mIndex] = '''' then
    begin
      mInString := not mInString;
    end
    else if not mInString then
    begin
      Result := CommentTodo(ALine, mIndex, ATodo, mStop);
      if mStop then
      begin
        Exit;
      end;
    end;
    Inc(mIndex);
  end;
end;

class function TAtlasNewIssues.WithKey(const ALine, AKey: string): string;
var
  mTodo: TAtlasTodoComment;
  mKey, mInsert: string;
begin
  Result := ALine;
  mKey := Trim(AKey);
  if (mKey = '') or not TodoAt(ALine, mTodo) or (mTodo.Key <> '') then
  begin
    Exit;
  end;
  if mTodo.HasOptions then
  begin
    // { TODO -oMarco : Text } → { TODO -oMarco : ATL-130: Text }
    mInsert := mKey + ': ';
    if mTodo.Text = '' then
    begin
      mInsert := mKey + ' ';
    end;
    Result := TrimRight(Copy(ALine, 1, mTodo.TextStart - 1) + mInsert + Copy(ALine, mTodo.TextStart, MaxInt));
    Exit;
  end;
  // // TODO Text → // TODO ATL-130: Text; ohne Text // TODO ATL-130 (bei { } mit Leerzeichen davor).
  mInsert := ' ' + mKey;
  if mTodo.Text <> '' then
  begin
    mInsert := mInsert + ': ';
  end
  else if mTodo.Style <> TAtlasTodoStyle.Slashes then
  begin
    mInsert := mInsert + ' ';
  end;
  Result := Copy(ALine, 1, mTodo.KeywordEnd - 1) + mInsert + Copy(ALine, mTodo.TextStart, MaxInt);
  if mTodo.Style = TAtlasTodoStyle.Slashes then
  begin
    Result := TrimRight(Result);
  end;
end;

class function TAtlasNewIssues.KeyComment(const AKey: string): string;
begin
  Result := '// ' + Trim(AKey);
end;

class function TAtlasNewIssues.WithKeyComment(const ALine, AKey: string): string;
begin
  Result := TrimRight(ALine);
  if Trim(Result) = '' then
  begin
    Exit(ALine + KeyComment(AKey));
  end;
  Result := Result + ' ' + KeyComment(AKey);
end;

class function TAtlasNewIssues.TitleOf(const AContext: TAtlasNewIssueContext): string;
var
  mLine: string;
  mTodo: TAtlasTodoComment;
begin
  Result := '';
  if Trim(AContext.Selection) <> '' then
  begin
    for mLine in TTextLines.SplitLines(AContext.Selection) do
    begin
      if Trim(mLine) <> '' then
      begin
        // Steht ein TODO in der ersten Zeile, gilt dessen Text.
        if TodoAt(mLine, mTodo) and (mTodo.Text <> '') then
        begin
          Exit(ShortTitle(mTodo.Text));
        end;
        Exit(ShortTitle(mLine));
      end;
    end;
    Exit;
  end;
  if (AContext.Line >= 1) and (AContext.Line <= Length(AContext.Lines)) and
    TodoAt(AContext.Lines[AContext.Line - 1], mTodo) then
  begin
    Result := ShortTitle(mTodo.Text);
  end;
end;

class function TAtlasNewIssues.Compose(const ADescription, ACode: string; AIncludeCode: Boolean): string;
var
  mCode: string;
begin
  Result := TrimRight(StringReplace(ADescription, #13#10, #10, [rfReplaceAll]));
  mCode := StringReplace(ACode, #13#10, #10, [rfReplaceAll]);
  while (mCode <> '') and CharInSet(mCode[Length(mCode)], [#10, ' ', #9]) do
  begin
    Delete(mCode, Length(mCode), 1);
  end;
  if not AIncludeCode or (Trim(mCode) = '') then
  begin
    Exit;
  end;
  if Result <> '' then
  begin
    Result := Result + #10#10;
  end;
  Result := Result + CodeBlock(mCode);
end;

/// <summary>Kleinster Einzug der nicht leeren Zeilen von AFirst bis ALast.</summary>
function CommonIndent(const ALines: TArray<string>; AFirst, ALast: Integer): Integer;
var
  mIndex, mCount: Integer;
  mLine: string;
begin
  Result := MaxInt;
  for mIndex := AFirst to ALast do
  begin
    mLine := ALines[mIndex];
    if Trim(mLine) = '' then
    begin
      Continue;
    end;
    mCount := 0;
    while (mCount < Length(mLine)) and IsSpace(mLine[mCount + 1]) do
    begin
      Inc(mCount);
    end;
    Result := Min(Result, mCount);
  end;
end;

/// <summary>Gemeinsame Einrückung aller nicht leeren Zeilen entfernen, leere Zeilen am Rand weglassen.</summary>
function Dedent(const ALines: TArray<string>): string;
var
  mIndent, mFirst, mLast, mIndex: Integer;
begin
  Result := '';
  mFirst := 0;
  while (mFirst <= High(ALines)) and (Trim(ALines[mFirst]) = '') do
  begin
    Inc(mFirst);
  end;
  mLast := High(ALines);
  while (mLast >= mFirst) and (Trim(ALines[mLast]) = '') do
  begin
    Dec(mLast);
  end;
  mIndent := CommonIndent(ALines, mFirst, mLast);
  for mIndex := mFirst to mLast do
  begin
    if mIndex > mFirst then
    begin
      Result := Result + #10;
    end;
    Result := Result + TrimRight(Copy(ALines[mIndex], mIndent + 1, MaxInt));
  end;
end;

class function TAtlasNewIssues.CodeOf(const AContext: TAtlasNewIssueContext): string;
var
  mLines: TArray<string>;
  mFrom, mTo: Integer;
begin
  if Trim(AContext.Selection) <> '' then
  begin
    mLines := TTextLines.SplitLines(AContext.Selection);
    if Length(mLines) > cMaxCodeLines then
    begin
      SetLength(mLines, cMaxCodeLines);
    end;
    Exit(Dedent(mLines));
  end;
  Result := '';
  if (AContext.Line < 1) or (AContext.Line > Length(AContext.Lines)) then
  begin
    Exit;
  end;
  mFrom := AContext.Line - 1 - cContextLines;
  if mFrom < 0 then
  begin
    mFrom := 0;
  end;
  mTo := AContext.Line - 1 + cContextLines;
  if mTo > High(AContext.Lines) then
  begin
    mTo := High(AContext.Lines);
  end;
  Result := Dedent(Copy(AContext.Lines, mFrom, mTo - mFrom + 1));
end;

class function TAtlasNewIssues.CodeBlock(const ACode: string): string;
var
  mFence: string;
begin
  mFence := '```';
  if Pos('```', ACode) > 0 then
  begin
    mFence := '~~~';
  end;
  Result := mFence + 'pascal' + #10 + ACode + #10 + mFence;
end;

function ShortCommit(const ACommit: string): string;
const
  // Längere Angaben sind Git-Hashs; SVN-Revisionen sind kürzer.
  cMaxRevisionLength = 12;
  cGitShortLength = 7;
begin
  Result := Trim(ACommit);
  // Git-Hash auf 7 Zeichen; SVN-Revisionen sind kurz.
  if Length(Result) > cMaxRevisionLength then
  begin
    Result := Copy(Result, 1, cGitShortLength);
  end;
end;

class function TAtlasNewIssues.DescriptionOf(const AContext: TAtlasNewIssueContext;
  const ALabels: TAtlasNewIssueLabels): string;
var
  mLine: Integer;
begin
  Result := '';
  mLine := AContext.Line;
  if (Trim(AContext.Selection) <> '') and (AContext.SelectionLine > 0) then
  begin
    mLine := AContext.SelectionLine;
  end;
  if AContext.FileName <> '' then
  begin
    Result := ALabels.Location + ': `' + ExtractFileName(AContext.FileName) + '`';
    if mLine > 0 then
    begin
      Result := Result + ', ' + ALabels.Line + ' ' + IntToStr(mLine);
    end;
    Result := Result + #10;
  end;
  if AContext.Method <> '' then
  begin
    Result := Result + ALabels.Method + ': `' + AContext.Method + '`' + #10;
  end;
  if AContext.Branch <> '' then
  begin
    Result := Result + ALabels.Branch + ': `' + AContext.Branch + '`';
    if AContext.Commit <> '' then
    begin
      Result := Result + ' (' + ALabels.Commit + ' `' + ShortCommit(AContext.Commit) + '`)';
    end;
    Result := Result + #10;
  end
  else if AContext.Commit <> '' then
  begin
    Result := Result + ALabels.Commit + ': `' + ShortCommit(AContext.Commit) + '`' + #10;
  end;
  Result := TrimRight(Result);
end;

class function TAtlasNewIssues.DescriptionOfFindings(const AFindings: TArray<TAtlasNewIssueFinding>;
  const AContext: TAtlasNewIssueContext; const ALabels: TAtlasNewIssueLabels): string;
var
  mFinding: TAtlasNewIssueFinding;
  mLine, mHead: string;
begin
  Result := '';
  if Length(AFindings) = 0 then
  begin
    Exit;
  end;
  mHead := '';
  if AContext.Branch <> '' then
  begin
    mHead := ALabels.Branch + ': `' + AContext.Branch + '`';
    if AContext.Commit <> '' then
    begin
      mHead := mHead + ' (' + ALabels.Commit + ' `' + ShortCommit(AContext.Commit) + '`)';
    end;
    mHead := mHead + #10#10;
  end;
  Result := mHead + ALabels.Findings + ':' + #10;
  for mFinding in AFindings do
  begin
    mLine := '- ';
    if mFinding.Rule <> '' then
    begin
      mLine := mLine + '`' + mFinding.Rule + '` ';
    end;
    mLine := mLine + mFinding.Message;
    if mFinding.Location <> '' then
    begin
      mLine := mLine + ' – `' + mFinding.Location + '`';
    end;
    Result := Result + mLine + #10;
  end;
  Result := TrimRight(Result);
end;

function UnitOfLocation(const ALocation: string): string;
var
  mIndex: Integer;
begin
  Result := ALocation;
  // "Unit1.pas:12:5" → "Unit1.pas"; Laufwerksbuchstaben gibt es in der Fundstelle nicht.
  mIndex := Pos(':', Result);
  if mIndex > 0 then
  begin
    Result := Copy(Result, 1, mIndex - 1);
  end;
end;

class function TAtlasNewIssues.TitleOfFindings(const AFindings: TArray<TAtlasNewIssueFinding>;
  const ALabels: TAtlasNewIssueLabels): string;
begin
  Result := '';
  if Length(AFindings) = 0 then
  begin
    Exit;
  end;
  if Length(AFindings) = 1 then
  begin
    Result := AFindings[0].Message;
    if AFindings[0].Rule <> '' then
    begin
      Result := AFindings[0].Rule + ': ' + Result;
    end;
    Exit(ShortTitle(Result));
  end;
  Result := ShortTitle(Format(ALabels.FindingsTitle, [Length(AFindings), UnitOfLocation(AFindings[0].Location)]));
end;

class function TAtlasNewIssues.CodeOfFindings(const AFindings: TArray<TAtlasNewIssueFinding>): string;
var
  mFinding: TAtlasNewIssueFinding;
begin
  Result := '';
  for mFinding in AFindings do
  begin
    if Trim(mFinding.LineText) = '' then
    begin
      Continue;
    end;
    if Result <> '' then
    begin
      Result := Result + #10;
    end;
    if mFinding.Location <> '' then
    begin
      Result := Result + '// ' + mFinding.Location + #10;
    end;
    Result := Result + Trim(mFinding.LineText);
  end;
end;

class function TAtlasNewIssues.ShortTitle(const AText: string): string;
begin
  Result := Trim(StringReplace(StringReplace(StringReplace(AText, #13#10, ' ', [rfReplaceAll]), #10, ' ',
    [rfReplaceAll]), #9, ' ', [rfReplaceAll]));
  if Length(Result) > cMaxTitle then
  begin
    Result := TrimRight(Copy(Result, 1, cMaxTitle - 1)) + '…';
  end;
end;

{ JSON }

function AddUnique(const AItems: TArray<string>; const AValue: string): TArray<string>;
var
  mItem: string;
begin
  Result := AItems;
  if (AValue = '') or (Length(Result) >= TAtlasNewIssues.cMaxValues) then
  begin
    Exit;
  end;
  for mItem in Result do
  begin
    if SameText(mItem, AValue) then
    begin
      Exit;
    end;
  end;
  Result := Result + [AValue];
end;

class function TAtlasNewIssues.YouTrackProjectsUrl(const ATarget: TAtlasTrackerTarget): string;
begin
  Result := '';
  if ATarget.Server <> '' then
  begin
    Result := ATarget.Url + '/api/admin/projects?fields=id,shortName&$top=500';
  end;
end;

class function TAtlasNewIssues.ParseYouTrackProject(const AText, AShortName: string; out AId: string): Boolean;
var
  mRoot, mItem: TJSONValue;
begin
  AId := '';
  Result := False;
  mRoot := TJSONObject.ParseJSONValue(AText);
  try
    if not (mRoot is TJSONArray) then
    begin
      Exit;
    end;
    for mItem in TJSONArray(mRoot) do
    begin
      if (mItem is TJSONObject) and SameText(TJsonRead.Text(TJSONObject(mItem), 'shortName'), Trim(AShortName)) then
      begin
        AId := TJsonRead.Text(TJSONObject(mItem), 'id');
        Exit(AId <> '');
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

{ YouTrack }

class function TAtlasNewIssues.YouTrackFieldsUrl(const ATarget: TAtlasTrackerTarget;
  const AProjectId: string): string;
begin
  Result := '';
  if (ATarget.Server = '') or (AProjectId = '') then
  begin
    Exit;
  end;
  Result := ATarget.Url + '/api/admin/projects/' + TTextUris.PercentEncode(AProjectId) + '/customFields?fields=' +
    TTextUris.PercentEncode('field(name),bundle(values(name,login),aggregatedUsers(login))') + '&$top=100';
end;

class function TAtlasNewIssues.YouTrackCreateUrl(const ATarget: TAtlasTrackerTarget): string;
begin
  Result := '';
  if ATarget.Server <> '' then
  begin
    Result := ATarget.Url + '/api/issues?fields=idReadable,numberInProject';
  end;
end;

class function TAtlasNewIssues.ParseYouTrackCreated(const AText: string; out AKey: string;
  out ANumber: Integer): Boolean;
var
  mRoot: TJSONValue;
begin
  AKey := '';
  ANumber := 0;
  mRoot := TJSONObject.ParseJSONValue(AText);
  try
    if mRoot is TJSONObject then
    begin
      AKey := TJsonRead.Text(TJSONObject(mRoot), 'idReadable');
      ANumber := TJsonRead.Int(TJSONObject(mRoot), 'numberInProject');
    end;
  finally
    mRoot.Free;
  end;
  Result := AKey <> '';
end;

/// <summary>Name bzw. bei AUsers der Anmeldename eines Werts aus "values".</summary>
function ValueName(AItem: TJSONObject; AUsers: Boolean): string;
begin
  Result := '';
  if AUsers then
  begin
    Result := TJsonRead.Text(AItem, 'login');
  end;
  if Result = '' then
  begin
    Result := TJsonRead.Text(AItem, 'name');
  end;
end;

/// <summary>Namen bzw. Anmeldenamen aus "values" und "aggregatedUsers" eines Bündels.</summary>
function BundleValues(ABundle: TJSONObject; AUsers: Boolean): TArray<string>;
var
  mList, mItem: TJSONValue;
begin
  Result := nil;
  if ABundle = nil then
  begin
    Exit;
  end;
  mList := ABundle.Values['values'];
  if mList is TJSONArray then
  begin
    for mItem in TJSONArray(mList) do
    begin
      if mItem is TJSONObject then
      begin
        Result := AddUnique(Result, ValueName(TJSONObject(mItem), AUsers));
      end;
    end;
  end;
  mList := ABundle.Values['aggregatedUsers'];
  if not AUsers or not (mList is TJSONArray) then
  begin
    Exit;
  end;
  for mItem in TJSONArray(mList) do
  begin
    if mItem is TJSONObject then
    begin
      Result := AddUnique(Result, TJsonRead.Text(TJSONObject(mItem), 'login'));
    end;
  end;
end;

class function TAtlasNewIssues.ParseYouTrackFields(const AText: string; var AFields: TAtlasNewIssueFields): Boolean;
var
  mRoot, mItem, mField, mBundle: TJSONValue;
  mName: string;
begin
  Result := False;
  mRoot := TJSONObject.ParseJSONValue(AText);
  try
    if not (mRoot is TJSONArray) then
    begin
      Exit;
    end;
    Result := True;
    for mItem in TJSONArray(mRoot) do
    begin
      if not (mItem is TJSONObject) then
      begin
        Continue;
      end;
      mField := TJSONObject(mItem).Values['field'];
      if not (mField is TJSONObject) then
      begin
        Continue;
      end;
      mName := TJsonRead.Text(TJSONObject(mField), 'name');
      mBundle := TJSONObject(mItem).Values['bundle'];
      if not (mBundle is TJSONObject) then
      begin
        mBundle := nil;
      end;
      if MatchText(mName, cYouTrackTypeNames) and (AFields.TypeField = '') then
      begin
        AFields.TypeField := mName;
        AFields.Types := BundleValues(TJSONObject(mBundle), False);
      end
      else if MatchText(mName, cYouTrackPriorityNames) and (AFields.PriorityField = '') then
      begin
        AFields.PriorityField := mName;
        AFields.Priorities := BundleValues(TJSONObject(mBundle), False);
      end
      else if MatchText(mName, cYouTrackAssigneeNames) and (AFields.AssigneeField = '') then
      begin
        AFields.AssigneeField := mName;
        AFields.Assignees := BundleValues(TJSONObject(mBundle), True);
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

class function TAtlasNewIssues.ParseGitHubCreated(const AText: string; out ANumber: Integer): Boolean;
var
  mRoot: TJSONValue;
begin
  ANumber := 0;
  mRoot := TJSONObject.ParseJSONValue(AText);
  try
    if mRoot is TJSONObject then
    begin
      ANumber := TJsonRead.Int(TJSONObject(mRoot), 'number');
    end;
  finally
    mRoot.Free;
  end;
  Result := ANumber > 0;
end;

function FieldName(const AName, ADefault: string): string;
begin
  Result := Trim(AName);
  if Result = '' then
  begin
    Result := ADefault;
  end;
end;

function EnumField(const AName, AValue: string): TJSONObject;
var
  mValue: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('name', AName);
  Result.AddPair('$type', 'SingleEnumIssueCustomField');
  mValue := TJSONObject.Create;
  mValue.AddPair('name', AValue);
  Result.AddPair('value', mValue);
end;

function AssigneeOf(const ADraft: TAtlasNewIssueDraft; const AMe: string): string;
begin
  Result := Trim(ADraft.Assignee);
  if ADraft.AssignToMe and (AMe <> '') then
  begin
    Result := AMe;
  end;
end;

class function TAtlasNewIssues.YouTrackBody(const AProjectId: string; const ADraft: TAtlasNewIssueDraft;
  const AMe: string): string;
var
  mRoot, mProject, mUser, mField: TJSONObject;
  mFields: TJSONArray;
  mAssignee: string;
begin
  mRoot := TJSONObject.Create;
  try
    mProject := TJSONObject.Create;
    mProject.AddPair('id', AProjectId);
    mRoot.AddPair('project', mProject);
    mRoot.AddPair('summary', Trim(ADraft.Title));
    mRoot.AddPair('description', ADraft.Description);
    mFields := TJSONArray.Create;
    mRoot.AddPair('customFields', mFields);
    if Trim(ADraft.IssueType) <> '' then
    begin
      mFields.AddElement(EnumField(FieldName(ADraft.TypeField, 'Type'), Trim(ADraft.IssueType)));
    end;
    if Trim(ADraft.Priority) <> '' then
    begin
      mFields.AddElement(EnumField(FieldName(ADraft.PriorityField, 'Priority'), Trim(ADraft.Priority)));
    end;
    mAssignee := AssigneeOf(ADraft, AMe);
    if mAssignee <> '' then
    begin
      mField := TJSONObject.Create;
      mField.AddPair('name', FieldName(ADraft.AssigneeField, 'Assignee'));
      mField.AddPair('$type', 'SingleUserIssueCustomField');
      mUser := TJSONObject.Create;
      mUser.AddPair('login', mAssignee);
      mField.AddPair('value', mUser);
      mFields.AddElement(mField);
    end;
    Result := mRoot.ToJSON;
  finally
    mRoot.Free;
  end;
end;

class function TAtlasNewIssues.GitHubBody(const ADraft: TAtlasNewIssueDraft; const AMe: string): string;
var
  mRoot: TJSONObject;
  mLabels, mAssignees: TJSONArray;
  mAssignee: string;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('title', Trim(ADraft.Title));
    mRoot.AddPair('body', ADraft.Description);
    // Typ und Priorität sind bei GitHub Labels.
    if (Trim(ADraft.IssueType) <> '') or (Trim(ADraft.Priority) <> '') then
    begin
      mLabels := TJSONArray.Create;
      if Trim(ADraft.IssueType) <> '' then
      begin
        mLabels.Add(Trim(ADraft.IssueType));
      end;
      if (Trim(ADraft.Priority) <> '') and not SameText(Trim(ADraft.Priority), Trim(ADraft.IssueType)) then
      begin
        mLabels.Add(Trim(ADraft.Priority));
      end;
      mRoot.AddPair('labels', mLabels);
    end;
    mAssignee := AssigneeOf(ADraft, AMe);
    if mAssignee <> '' then
    begin
      mAssignees := TJSONArray.Create;
      mAssignees.Add(mAssignee);
      mRoot.AddPair('assignees', mAssignees);
    end;
    // Vorlage, Meilenstein, Issue-Typ und Issue-Felder (#2137).
    TAtlasGitHubNewIssue.AddTo(mRoot, ADraft.GitHub);
    Result := mRoot.ToJSON;
  finally
    mRoot.Free;
  end;
end;

{ GitHub }

function RepoBase(const ATarget: TAtlasTrackerTarget): string;
begin
  Result := '';
  if ATarget.Configured and (TAtlasGitHubApi.Base(ATarget) <> '') then
  begin
    Result := TAtlasGitHubApi.Base(ATarget) + '/repos/' + ATarget.Project;
  end;
end;

class function TAtlasNewIssues.GitHubCreateUrl(const ATarget: TAtlasTrackerTarget): string;
begin
  Result := RepoBase(ATarget);
  if Result <> '' then
  begin
    Result := Result + '/issues';
  end;
end;

class function TAtlasNewIssues.GitHubLabelsUrl(const ATarget: TAtlasTrackerTarget): string;
begin
  Result := RepoBase(ATarget);
  if Result <> '' then
  begin
    Result := Result + '/labels?per_page=100';
  end;
end;

class function TAtlasNewIssues.GitHubAssigneesUrl(const ATarget: TAtlasTrackerTarget): string;
begin
  Result := RepoBase(ATarget);
  if Result <> '' then
  begin
    Result := Result + '/assignees?per_page=100';
  end;
end;

class function TAtlasNewIssues.ParseNames(const AText, AName: string; out ANames: TArray<string>): Boolean;
var
  mRoot, mItem: TJSONValue;
begin
  ANames := nil;
  mRoot := TJSONObject.ParseJSONValue(AText);
  try
    Result := mRoot is TJSONArray;
    if not Result then
    begin
      Exit;
    end;
    for mItem in TJSONArray(mRoot) do
    begin
      if mItem is TJSONObject then
      begin
        ANames := AddUnique(ANames, TJsonRead.Text(TJSONObject(mItem), AName));
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

class function TAtlasNewIssues.ParseLogin(const AText: string): string;
var
  mRoot: TJSONValue;
begin
  Result := '';
  mRoot := TJSONObject.ParseJSONValue(AText);
  try
    if mRoot is TJSONObject then
    begin
      Result := TJsonRead.Text(TJSONObject(mRoot), 'login');
    end;
  finally
    mRoot.Free;
  end;
end;

{ Ablauf }

function Remaining(const AWatch: TStopwatch): Integer;
begin
  Result := TAtlasNewIssues.cTimeoutMs - Integer(AWatch.ElapsedMilliseconds);
  if Result < 1 then
  begin
    Result := 1;
  end;
end;

function IsYouTrack(const AProvider: IAtlasTrackerProvider): Boolean;
begin
  Result := SameText(AProvider.Name, TAtlasTrackerTarget.cYouTrack);
end;

/// <summary>GET mit Status 200 und Text; False sonst.</summary>
function GetText(const ATransport: IAtlasCiTransport; const AUrl: string; const AWatch: TStopwatch;
  out AText: string): Boolean;
var
  mStatus: Integer;
  mError: TAtlasCiFetchError;
begin
  AText := '';
  Result := (AUrl <> '') and ATransport.Get(AUrl, Remaining(AWatch), mStatus, AText, mError) and
    (mStatus = TAtlasHttpStatus.cOk);
end;

class function TAtlasNewIssues.LoadFields(const AProvider: IAtlasTrackerProvider;
  const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; const ARequest: TAtlasGitHubMetaRequest;
  out AFields: TAtlasNewIssueFields): Boolean;
var
  mWatch: TStopwatch;
  mText, mId: string;
  mNames: TArray<string>;
begin
  AFields := TAtlasNewIssueFields.Empty;
  Result := False;
  if (AProvider = nil) or (ATransport = nil) or not ATarget.Configured then
  begin
    Exit;
  end;
  mWatch := TStopwatch.StartNew;
  if GetText(ATransport, AProvider.ProbeUrl(ATarget), mWatch, mText) then
  begin
    AFields.Me := ParseLogin(mText);
    Result := AFields.Me <> '';
  end;
  if IsYouTrack(AProvider) then
  begin
    if (ATarget.Project <> '') and GetText(ATransport, YouTrackProjectsUrl(ATarget), mWatch, mText) and
      ParseYouTrackProject(mText, ATarget.Project, mId) and
      GetText(ATransport, YouTrackFieldsUrl(ATarget, mId), mWatch, mText) and
      ParseYouTrackFields(mText, AFields) then
    begin
      Result := True;
    end;
    Exit;
  end;
  if GetText(ATransport, GitHubLabelsUrl(ATarget), mWatch, mText) and ParseNames(mText, 'name', mNames) then
  begin
    AFields.Types := mNames;
    AFields.Priorities := mNames;
    Result := True;
  end;
  if GetText(ATransport, GitHubAssigneesUrl(ATarget), mWatch, mText) and ParseNames(mText, 'login', mNames) then
  begin
    AFields.Assignees := mNames;
    Result := True;
  end;
  AFields.GitHub := TAtlasGitHubNewIssue.Load(ATarget, ATransport, ARequest, mWatch, cTimeoutMs);
end;

function OutcomeOfStatus(AStatus: Integer): TAtlasNewIssueOutcome;
begin
  case AStatus of
    TAtlasHttpStatus.cUnauthorized, TAtlasHttpStatus.cForbidden:
      Result := TAtlasNewIssueOutcome.Rejected;
    TAtlasHttpStatus.cNotFound:
      Result := TAtlasNewIssueOutcome.ProjectUnknown;
    TAtlasHttpStatus.cBadRequest, TAtlasHttpStatus.cUnprocessable:
      Result := TAtlasNewIssueOutcome.Invalid;
  else
    Result := TAtlasNewIssueOutcome.ServerError;
  end;
end;

function OutcomeOfError(AError: TAtlasCiFetchError): TAtlasNewIssueOutcome;
begin
  case AError of
    TAtlasCiFetchError.Unauthorized:
      Result := TAtlasNewIssueOutcome.NoToken;
    TAtlasCiFetchError.Server:
      Result := TAtlasNewIssueOutcome.ServerError;
  else
    Result := TAtlasNewIssueOutcome.Unreachable;
  end;
end;

/// <summary>AText ist gültiges JSON (sonst etwa eine Anmeldeseite).</summary>
function IsJson(const AText: string): Boolean;
var
  mRoot: TJSONValue;
begin
  mRoot := TJSONObject.ParseJSONValue(AText);
  Result := mRoot <> nil;
  mRoot.Free;
end;

/// <summary>Antwort ohne 2xx als Ergebnis.</summary>
function Failure(AStatus: Integer; const AText: string): TAtlasNewIssueResult;
begin
  Result := TAtlasNewIssueResult.Create(OutcomeOfStatus(AStatus));
  Result.HttpStatus := AStatus;
  if Result.Outcome = TAtlasNewIssueOutcome.Invalid then
  begin
    Result.TrackerMessage := TAtlasTrackerQueryTest.TrackerMessage(AText);
  end;
end;

/// <summary>YouTrack braucht die ID des Projekts, die Zuordnung kennt das Kürzel. False mit AFailure, wenn sie
/// sich nicht lesen lässt.</summary>
function YouTrackProjectId(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  const AWatch: TStopwatch; out AId: string; out AFailure: TAtlasNewIssueResult): Boolean;
var
  mStatus: Integer;
  mText: string;
  mError: TAtlasCiFetchError;
begin
  AId := '';
  AFailure := TAtlasNewIssueResult.Create(TAtlasNewIssueOutcome.ProjectUnknown);
  Result := False;
  if ATarget.Project = '' then
  begin
    Exit;
  end;
  if not ATransport.Get(TAtlasNewIssues.YouTrackProjectsUrl(ATarget), Remaining(AWatch), mStatus, mText,
    mError) then
  begin
    AFailure := TAtlasNewIssueResult.Create(OutcomeOfError(mError));
  end
  else if mStatus <> TAtlasHttpStatus.cOk then
  begin
    AFailure := Failure(mStatus, mText);
  end
  else if TAtlasNewIssues.ParseYouTrackProject(mText, ATarget.Project, AId) then
  begin
    Result := True;
  end
  else if not IsJson(mText) then
  begin
    AFailure.Outcome := TAtlasNewIssueOutcome.Unreadable;
  end;
end;

/// <summary>Kennung und Nummer aus der Antwort auf das Anlegen; ohne Kennung Unreadable (dann nichts in den Code
/// schreiben).</summary>
procedure ReadCreated(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
  const AText: string; var AResult: TAtlasNewIssueResult);
var
  mKey: string;
  mNumber: Integer;
begin
  if IsYouTrack(AProvider) then
  begin
    if TAtlasNewIssues.ParseYouTrackCreated(AText, mKey, mNumber) then
    begin
      AResult.Key := mKey;
      AResult.Number := mNumber;
    end;
  end
  else if TAtlasNewIssues.ParseGitHubCreated(AText, mNumber) then
  begin
    AResult.Key := '#' + IntToStr(mNumber);
    AResult.Number := mNumber;
  end;
  if AResult.Key = '' then
  begin
    AResult.Outcome := TAtlasNewIssueOutcome.Unreadable;
  end
  else
  begin
    AResult.Page := AProvider.IssuePage(ATarget, AResult.Key);
  end;
end;

/// <summary>GitHub nach dem Anlegen (#2137): was die Antwort nicht trägt, und Aufnahme in die Projekte der
/// Vorlage.</summary>
procedure CheckGitHub(const ACall: TAtlasTrackerCall; const AWatch: TStopwatch; const ASend: IAtlasCiSend;
  const ADraft: TAtlasGitHubDraft; const AText: string; var AResult: TAtlasNewIssueResult);
begin
  AResult.Dropped := TAtlasGitHubNewIssue.Dropped(AText, ADraft);
  if Length(ADraft.Projects) > 0 then
  begin
    AResult.Dropped.Projects := TAtlasGitHubNewIssue.AddToProjects(ACall, AWatch, ASend,
      TAtlasGitHubNewIssue.NodeId(AText), ADraft.Projects);
  end;
end;

/// <summary>Adresse der Anfrage zum Anlegen, ABody ihr Inhalt.</summary>
function CreateRequest(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
  const AProjectId, AMe: string; const ADraft: TAtlasNewIssueDraft; out ABody: string): string;
begin
  if IsYouTrack(AProvider) then
  begin
    Result := TAtlasNewIssues.YouTrackCreateUrl(ATarget);
    ABody := TAtlasNewIssues.YouTrackBody(AProjectId, ADraft, AMe);
  end
  else
  begin
    Result := TAtlasNewIssues.GitHubCreateUrl(ATarget);
    ABody := TAtlasNewIssues.GitHubBody(ADraft, AMe);
  end;
end;

/// <summary>Ergebnis zur Antwort auf das Anlegen; bei GitHub danach Meilenstein, Typ und Projekte prüfen.
/// </summary>
function Answered(const AProvider: IAtlasTrackerProvider; const ACall: TAtlasTrackerCall; const AWatch: TStopwatch;
  const ASend: IAtlasCiSend; const ADraft: TAtlasNewIssueDraft; const AResponse: TAtlasCiResponse):
  TAtlasNewIssueResult;
begin
  if (AResponse.Status <> TAtlasHttpStatus.cOk) and (AResponse.Status <> TAtlasHttpStatus.cCreated) then
  begin
    Exit(Failure(AResponse.Status, AResponse.Text));
  end;
  Result := TAtlasNewIssueResult.Create(TAtlasNewIssueOutcome.Created);
  Result.HttpStatus := AResponse.Status;
  ReadCreated(AProvider, ACall.Target, AResponse.Text, Result);
  if not IsYouTrack(AProvider) and (Result.Outcome = TAtlasNewIssueOutcome.Created) then
  begin
    CheckGitHub(ACall, AWatch, ASend, ADraft.GitHub, AResponse.Text, Result);
  end;
end;

class function TAtlasNewIssues.CreateIssue(const AProvider: IAtlasTrackerProvider;
  const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  const ADraft: TAtlasNewIssueDraft): TAtlasNewIssueResult;
var
  mSend: IAtlasCiSend;
  mWatch: TStopwatch;
  mUrl, mText, mId, mMe, mBody: string;
  mResponse: TAtlasCiResponse;
begin
  if (AProvider = nil) or not ATarget.Configured or (Trim(ADraft.Title) = '') then
  begin
    Exit(TAtlasNewIssueResult.Create(TAtlasNewIssueOutcome.NotConfigured));
  end;
  if (ATransport = nil) or not Supports(ATransport, IAtlasCiSend, mSend) then
  begin
    Exit(TAtlasNewIssueResult.Create(TAtlasNewIssueOutcome.NoToken));
  end;
  mWatch := TStopwatch.StartNew;
  mId := '';
  if IsYouTrack(AProvider) and not YouTrackProjectId(ATarget, ATransport, mWatch, mId, Result) then
  begin
    Exit;
  end;
  mMe := '';
  if ADraft.AssignToMe and GetText(ATransport, AProvider.ProbeUrl(ATarget), mWatch, mText) then
  begin
    mMe := ParseLogin(mText);
  end;
  mUrl := CreateRequest(AProvider, ATarget, mId, mMe, ADraft, mBody);
  if mUrl = '' then
  begin
    Result := TAtlasNewIssueResult.Create(TAtlasNewIssueOutcome.NotConfigured);
  end
  else if not mSend.Send('POST', mUrl, mBody, Remaining(mWatch), mResponse) then
  begin
    Result := TAtlasNewIssueResult.Create(OutcomeOfError(mResponse.Error));
  end
  else
  begin
    Result := Answered(AProvider, TAtlasTrackerCall.Create(ATarget, ATransport, cTimeoutMs), mWatch, mSend,
      ADraft, mResponse);
  end;
end;

end.
