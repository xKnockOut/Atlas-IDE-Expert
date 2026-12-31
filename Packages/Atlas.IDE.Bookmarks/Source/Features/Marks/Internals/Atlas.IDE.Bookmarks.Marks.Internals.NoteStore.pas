/// <summary>Persönliche Notizen an Codezeilen ohne VCL und OTA: Notizbuch je Projekt und Ablage unter
/// %LOCALAPPDATA%.</summary>
/// <remarks>
/// Persönliche Notizen an Codezeilen (#545), ohne VCL und Open Tools API:
/// Notizbuch je Projekt (Anlegen, Ändern, Löschen, Neuverankern, Liste nach
/// Datei mit verwaisten Notizen am Ende) und die Ablage. Die Notizen landen
/// nie im Quelltext und nie im Projektordner, deshalb zeigt `git status` nach
/// dem Anlegen nichts.
///
/// Ablage: %LOCALAPPDATA%\Atlas\Notes\&lt;schlüssel&gt;.json je Projekt. Der
/// Schlüssel ist derselbe wie bei der Projekt-Zusammenfassung (#592,
/// TAtlasProjectSummaries.KeyOf über den Pfad der Projektdatei). Lesbar ohne
/// laufenden Server und ohne geöffnetes Projekt (Load, Parse, LoadAll), etwa
/// für „Weiterarbeiten“ auf der Willkommensseite (#755).
///
/// Format 1 (UTF-8 ohne BOM; Zeiten in UTC wie "2026-10-15T09:30:00Z"):
///   {
///     "format": 1,
///     "project": "C:\\Projekte\\Demo.dproj",
///     "notes": [
///       {"id": "5f0c…", "file": "C:\\Projekte\\Kunde.pas", "line": 42,
///        "text": "hier noch Rundung prüfen\nzweite Zeile",
///        "method": "TKunde.Runde", "signature": "double", "offset": 2,
///        "lineText": "Result := Round(Betrag);",
///        "before": ["begin", "…"], "after": ["end;", "…"],
///        "created": "…", "changed": "…", "orphaned": true, "lineChanged": true,
///        "remind": {"kind": "date", "value": "2026-12-24", "notBefore": "…"},
///        "reminded": "…"}
///     ]
///   }
/// "file" ist der volle Pfad; außerhalb des Projektordners steht eine Wurzel
/// der IDE als $(Name) davor (#3337, TAtlasMarkPaths), damit die Notiz nach
/// einem Wechsel der Delphi-Version ihre Datei findet. Kennt diese IDE die
/// Variable nicht, ist die Notiz verwaist und behält den Pfad.
/// "line" zählt ab 1 (wie im Editor). "lineText", "before" und "after" sind
/// die normierte Zeile und ihre Nachbarn (die nächste zuerst) für die
/// Verankerung (Atlas.Text.Anchors.Line). "orphaned" steht nur bei verwaisten
/// Notizen. "method", "signature" und "offset" (#3334) stehen nur bei einer
/// Notiz im Rumpf einer Methode, wie bei Lesezeichen (Atlas.Text.Anchors.Method):
/// Relocate sucht zuerst die Methode, dann die Zeile darin; fehlt die Zeile,
/// bleibt die Notiz an Kopfzeile plus Abstand und trägt "lineChanged" („Zeile
/// geändert“), bis die Zeile wieder da ist oder ConfirmLine sie übernimmt.
/// Fehlt die Methode, gilt wie bisher die ganze Datei, sonst ist die Notiz
/// verwaist. Ältere Notizen bekommen die Methodenfelder beim nächsten
/// Verankern. "remind" (#2553) steht nur bei einer Erinnerung: "kind" ist "date" (Tag als "JJJJ-MM-TT"), "issue"
/// (Kennung wie im Tracker) oder "merged" (Name des Branches), "notBefore" nur nach „Später erinnern“; "reminded"
/// ist der Zeitpunkt der Meldung. Ältere Fassungen behalten beide als unbekannte Felder. Unbekannte Felder (oben
/// und je Notiz) bleiben beim Schreiben
/// erhalten; "format" steigt nur bei einer inkompatiblen Änderung, eine Datei
/// mit höherem Format wird weder gelesen noch überschrieben. Ein leeres
/// Notizbuch löscht seine Datei.
/// Lesen und Schreiben über TAtlasDataFile: atomar ersetzt
/// (kein Löschen und Umbenennen), eine unbrauchbare Datei liegt danach als
/// .defekt daneben; eine beim Lesen gesperrte merkt sich das Notizbuch
/// (KeptFile), und Save überschreibt sie nicht.
/// Nicht threadsicher: Die IDE liest und schreibt nur im Hauptthread.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Internals.NoteStore;

interface

uses
  System.SysUtils,
  Atlas.Text.Anchors.Line,
  Atlas.Text.Anchors.Method,
  Atlas.IDE.Bookmarks.Marks.Contract;

type
  TAtlasNote = record
    /// <summary>Eindeutig im Notizbuch (GUID ohne Klammern, klein).</summary>
    Id: string;
    /// <summary>Vollständiger Pfad der Datei.</summary>
    FileName: string;
    /// <summary>Text der Notiz, ein- oder mehrzeilig (Zeilen mit #10 getrennt).</summary>
    Text: string;
    Anchor: TAtlasLineAnchor;
    /// <summary>Methode um die Zeile (voller Name, #3334); leer außerhalb einer Methode.</summary>
    Method: string;
    /// <summary>Parametertypen der Methode für Überladungen.</summary>
    Signature: string;
    /// <summary>Abstand der Zeile zur Kopfzeile der Methode.</summary>
    Offset: Integer;
    /// <summary>Die Zeile fehlt in der Methode, die Notiz steht an Kopfzeile plus Abstand („Zeile geändert“).
    /// </summary>
    LineChanged: Boolean;
    /// <summary>UTC.</summary>
    Created: TDateTime;
    /// <summary>Letzte Änderung des Textes (UTC).</summary>
    Changed: TDateTime;
    /// <summary>Die Codezeile ist nicht mehr zuordenbar.</summary>
    Orphaned: Boolean;
    /// <summary>Unbekannte Felder als JSON-Objekt; bleiben beim Schreiben erhalten.</summary>
    Extra: string;
    /// <summary>Erinnerung (#2553); Kind None ohne.</summary>
    Remind: TAtlasNoteRemind;
    /// <summary>Gemeldet (UTC); 0 = noch nicht.</summary>
    Reminded: TDateTime;
    /// <summary>Fällig nach der letzten Prüfung; nur im Speicher.</summary>
    Due: Boolean;
    /// <summary>Zeile, 0-basiert.</summary>
    function Line: Integer;
    /// <summary>Anker samt Methode, wie bei Lesezeichen.</summary>
    function MethodAnchor: TAtlasMethodAnchor;
    /// <summary>Erste nicht leere Zeile des Textes, mit „…“, wenn mehr folgt.</summary>
    function Title: string;
    /// <summary>Ansicht für Rinne und Tooltip (Vertrag).</summary>
    function View: TAtlasNoteView;
  end;

  /// <summary>Gruppe der Liste: eine Datei, (Orphaned) alle verwaisten Notizen oder (Due) alle fälligen.</summary>
  TAtlasNoteGroup = record
    FileName: string;
    Orphaned: Boolean;
    /// <summary>Fällige Notizen (#2553), vorn in der Liste.</summary>
    Due: Boolean;
    Notes: TArray<TAtlasNote>;
  end;

  /// <summary>Notizen eines Projekts.</summary>
  TAtlasNoteBook = record
    /// <summary>Pfad der Projektdatei.</summary>
    Project: string;
    Notes: TArray<TAtlasNote>;
    /// <summary>Gelesener Text der Datei; ToJson behält daraus unbekannte Felder.</summary>
    Raw: string;
    /// <summary>Vorhandene Datei, die beim Lesen gesperrt war: Save überschreibt sie nicht, sonst gingen ihre
    /// Notizen verloren. '' sonst.</summary>
    KeptFile: string;
    /// <summary>Leeres Notizbuch für das Projekt AProject.</summary>
    class function Create(const AProject: string): TAtlasNoteBook; static;
    /// <summary>Anzahl der Notizen.</summary>
    function Count: Integer;
    /// <summary>Index der Notiz AId (Groß-/Kleinschreibung egal); -1 ohne.</summary>
    function IndexOf(const AId: string): Integer;
    /// <summary>Erste nicht verwaiste Notiz an ALine (0-basiert) in AFileName; -1 ohne.</summary>
    function IndexAt(const AFileName: string; ALine: Integer): Integer;
    /// <summary>Alle nicht verwaisten Notizen an ALine.</summary>
    function AtLine(const AFileName: string; ALine: Integer): TArray<TAtlasNote>;
    /// <summary>Alle Notizen der Datei, auch verwaiste.</summary>
    function ForFile(const AFileName: string): TArray<TAtlasNote>;
    /// <summary>Dateien mit Notizen, jede einmal.</summary>
    function Files: TArray<string>;
    /// <summary>Anzahl der verwaisten Notizen.</summary>
    function OrphanCount: Integer;
    /// <summary>Neue Notiz an ALine von ALines (Text der Datei); liefert ihre Kennung.</summary>
    function Add(const AFileName: string; const ALines: TArray<string>; ALine: Integer; const AText: string;
      ANowUtc: TDateTime): string;
    /// <summary>Text ändern; False ohne diese Notiz.</summary>
    function SetText(const AId, AText: string; ANowUtc: TDateTime): Boolean;
    /// <summary>Erinnerung setzen (Kind None entfernt sie); eine andere als bisher wird neu gemeldet. False ohne
    /// diese Notiz.</summary>
    function SetRemind(const AId: string; const ARemind: TAtlasNoteRemind): Boolean;
    /// <summary>Entfernt die Notiz AId; False, wenn es sie nicht gibt.</summary>
    function Remove(const AId: string): Boolean;
    /// <summary>Notizen von AFileName gegen dessen aktuellen Text neu verankern (folgen eingefügten und
    /// gelöschten Zeilen, merken geänderte Zeilen, werden verwaist bzw. wieder gefunden). True, wenn sich
    /// etwas geändert hat.</summary>
    function Relocate(const AFileName: string; const ALines: TArray<string>): Boolean;
    /// <summary>„Zeile geändert“ bestätigen: Die Notiz gehört zur Zeile, an der sie jetzt steht. False ohne diese
    /// Notiz.</summary>
    function ConfirmLine(const AId: string; const ALines: TArray<string>): Boolean;
    /// <summary>„An Cursorzeile heften“: an ALine von AFileName (Text ALines) neu verankern. False ohne diese
    /// Notiz.</summary>
    function PinAt(const AId, AFileName: string; const ALines: TArray<string>; ALine: Integer): Boolean;
    /// <summary>„Nach … umziehen“: die Methode der Notiz in AFileName (Text ALines) suchen und die Notiz dorthin
    /// verankern. False ohne diese Notiz, ohne Methode oder wenn die Methode dort fehlt.</summary>
    function MoveTo(const AId, AFileName: string; const ALines: TArray<string>): Boolean;
    /// <summary>Die Datei fehlt: alle ihre Notizen verwaist. True, wenn sich etwas geändert hat.</summary>
    function OrphanFile(const AFileName: string): Boolean;
    /// <summary>Liste: fällige Notizen in einer Gruppe vorn, dann Dateien nach Name, darin nach Zeile; verwaiste
    /// Notizen in einer Gruppe am Ende.</summary>
    function Groups: TArray<TAtlasNoteGroup>;
  end;

  TAtlasNotes = class
  public const
    /// <summary>Format, das diese Fassung liest und schreibt.</summary>
    cFormat = 1;
    /// <summary>Unterordner von %LOCALAPPDATA%\Atlas.</summary>
    cFolderName = 'Notes';
  public
    /// <summary>%LOCALAPPDATA%\Atlas\Notes; ohne LOCALAPPDATA unter TAppData.Local (immer absolut).</summary>
    class function DefaultFolder: string; static;
    /// <summary>AFolder\&lt;schlüssel&gt;.json; Schlüssel wie TAtlasProjectSummaries.KeyOf.</summary>
    class function FileFor(const AFolder, AProject: string): string; static;
    /// <summary>Liest AJson. False bei ungültigem Inhalt oder höherem Format; ABook ist dann leer.</summary>
    class function Parse(const AJson: string; out ABook: TAtlasNoteBook): Boolean; static;
    /// <summary>JSON-Text des Notizbuchs ABook; unbekannte Felder der gelesenen Datei bleiben erhalten.</summary>
    class function ToJson(const ABook: TAtlasNoteBook): string; static;
    /// <summary>Liest die Datei zu AProject über TAtlasDataFile.Load; False ohne, bei unbrauchbarer (dann als
    /// .defekt beiseitegelegt) oder gesperrter Datei (dann KeptFile). ABook ist dann leer mit Project = AProject.
    /// </summary>
    class function Load(const AFolder, AProject: string; out ABook: TAtlasNoteBook): Boolean; static;
    /// <summary>Ersetzt die Datei atomar; ohne Notizen wird sie gelöscht. False bei Fehler (einmal
    /// protokolliert), wenn die vorhandene Datei ein höheres Format hat, gerade nicht lesbar ist oder beim Laden
    /// gesperrt war (ABook.KeptFile).</summary>
    class function Save(const AFolder: string; const ABook: TAtlasNoteBook): Boolean; static;
    /// <summary>Alle lesbaren Notizbücher in AFolder (ohne geöffnetes Projekt), nach Projektpfad.</summary>
    class function LoadAll(const AFolder: string): TArray<TAtlasNoteBook>; static;
  end;

implementation

uses
{$IFDEF MSWINDOWS}
  Winapi.Windows,
{$ENDIF}
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Plugin.Projects.Summary.Json,
  Atlas.Plugin.Files.DataFile,
  Atlas.IDE.Bookmarks.Marks.Internals.Ids,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteRemind,
  Atlas.IDE.Bookmarks.Marks.Internals.Paths,
  Atlas.Text.Json,
  Atlas.Text.PortablePaths,
  Atlas.Text.Uris,
  Atlas.Text.AppData,
  Atlas.Text.PathKeys;

const
  // Bekannte Felder; alles andere bleibt beim Schreiben erhalten.
  cTopKeys: array[0..2] of string = ('format', 'project', 'notes');
  cNoteKeys: array[0..15] of string = ('id', 'file', 'line', 'text', 'lineText', 'before', 'after', 'created',
    'changed', 'orphaned', 'remind', 'reminded', 'method', 'signature', 'offset', 'lineChanged');

{ TAtlasNote }

function TAtlasNote.Line: Integer;
begin
  Result := Anchor.Line;
end;

function TAtlasNote.MethodAnchor: TAtlasMethodAnchor;
begin
  Result := Default(TAtlasMethodAnchor);
  Result.Method := Method;
  Result.Signature := Signature;
  Result.Offset := Offset;
  Result.Anchor := Anchor;
end;

/// <summary>Anker samt Methode in ANote übernehmen.</summary>
procedure TakeAnchor(var ANote: TAtlasNote; const AAnchor: TAtlasMethodAnchor);
begin
  ANote.Anchor := AAnchor.Anchor;
  ANote.Method := AAnchor.Method;
  ANote.Signature := AAnchor.Signature;
  ANote.Offset := AAnchor.Offset;
end;

function TAtlasNote.View: TAtlasNoteView;
begin
  Result := Default(TAtlasNoteView);
  Result.Id := Id;
  Result.FileName := FileName;
  Result.Text := Text;
  Result.AnchorText := Anchor.Text;
  Result.Line := Line;
  Result.Created := Created;
  Result.Changed := Changed;
  Result.Due := Due;
  Result.RemindText := TAtlasNoteReminds.Describe(Remind);
  Result.LineChanged := LineChanged;
  Result.Location := TAtlasMarkPaths.Place(FileName, Line, Method);
end;

function TAtlasNote.Title: string;
var
  mLines: TArray<string>;
  mIndex, mFirst: Integer;
begin
  Result := '';
  mLines := TAtlasLineAnchors.Lines(Text);
  mFirst := -1;
  for mIndex := 0 to High(mLines) do
  begin
    if Trim(mLines[mIndex]) <> '' then
    begin
      mFirst := mIndex;
      Break;
    end;
  end;
  if mFirst < 0 then
  begin
    Exit;
  end;
  Result := Trim(mLines[mFirst]);
  for mIndex := mFirst + 1 to High(mLines) do
  begin
    if Trim(mLines[mIndex]) <> '' then
    begin
      Result := Result + ' …';
      Break;
    end;
  end;
end;

{ TAtlasNoteBook }

class function TAtlasNoteBook.Create(const AProject: string): TAtlasNoteBook;
begin
  Result := Default(TAtlasNoteBook);
  Result.Project := AProject;
end;

function TAtlasNoteBook.Count: Integer;
begin
  Result := Length(Notes);
end;

function TAtlasNoteBook.IndexOf(const AId: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(Notes) do
  begin
    if SameText(Notes[mIndex].Id, AId) then
    begin
      Exit(mIndex);
    end;
  end;
end;

function TAtlasNoteBook.IndexAt(const AFileName: string; ALine: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(Notes) do
  begin
    if not Notes[mIndex].Orphaned and (Notes[mIndex].Line = ALine) and
      TPathKeys.Same(Notes[mIndex].FileName, AFileName) then
    begin
      Exit(mIndex);
    end;
  end;
end;

function TAtlasNoteBook.AtLine(const AFileName: string; ALine: Integer): TArray<TAtlasNote>;
var
  mNote: TAtlasNote;
begin
  Result := nil;
  for mNote in Notes do
  begin
    if not mNote.Orphaned and (mNote.Line = ALine) and TPathKeys.Same(mNote.FileName, AFileName) then
    begin
      Result := Result + [mNote];
    end;
  end;
end;

function TAtlasNoteBook.ForFile(const AFileName: string): TArray<TAtlasNote>;
var
  mNote: TAtlasNote;
begin
  Result := nil;
  for mNote in Notes do
  begin
    if TPathKeys.Same(mNote.FileName, AFileName) then
    begin
      Result := Result + [mNote];
    end;
  end;
end;

function TAtlasNoteBook.Files: TArray<string>;
var
  mNote: TAtlasNote;
  mName: string;
  mKnown: Boolean;
begin
  Result := nil;
  for mNote in Notes do
  begin
    mKnown := False;
    for mName in Result do
    begin
      if TPathKeys.Same(mName, mNote.FileName) then
      begin
        mKnown := True;
        Break;
      end;
    end;
    if not mKnown then
    begin
      Result := Result + [mNote.FileName];
    end;
  end;
end;

function TAtlasNoteBook.OrphanCount: Integer;
var
  mNote: TAtlasNote;
begin
  Result := 0;
  for mNote in Notes do
  begin
    if mNote.Orphaned then
    begin
      Inc(Result);
    end;
  end;
end;

function TAtlasNoteBook.Add(const AFileName: string; const ALines: TArray<string>; ALine: Integer;
  const AText: string; ANowUtc: TDateTime): string;
var
  mNote: TAtlasNote;
begin
  mNote := Default(TAtlasNote);
  mNote.Id := TAtlasMarkIds.NewId;
  mNote.FileName := AFileName;
  mNote.Text := AText;
  TakeAnchor(mNote, TAtlasMethodAnchors.Capture(TAtlasMethodAnchorText.OfLines(ALines), ALine));
  mNote.Created := ANowUtc;
  mNote.Changed := ANowUtc;
  Notes := Notes + [mNote];
  Result := mNote.Id;
end;

function TAtlasNoteBook.SetText(const AId, AText: string; ANowUtc: TDateTime): Boolean;
var
  mIndex: Integer;
begin
  mIndex := IndexOf(AId);
  Result := mIndex >= 0;
  if not Result then
  begin
    Exit;
  end;
  Notes[mIndex].Text := AText;
  Notes[mIndex].Changed := ANowUtc;
end;

function TAtlasNoteBook.SetRemind(const AId: string; const ARemind: TAtlasNoteRemind): Boolean;
var
  mIndex: Integer;
  mRemind: TAtlasNoteRemind;
begin
  mIndex := IndexOf(AId);
  Result := mIndex >= 0;
  if not Result then
  begin
    Exit;
  end;
  mRemind := TAtlasNoteReminds.Normalize(ARemind);
  if TAtlasNoteReminds.SameRemind(Notes[mIndex].Remind, mRemind) then
  begin
    Exit;
  end;
  // Neue Bedingung: wieder melden, „Später“ gilt nicht mehr.
  mRemind.NotBefore := 0;
  Notes[mIndex].Remind := mRemind;
  Notes[mIndex].Reminded := 0;
  Notes[mIndex].Due := False;
end;

function TAtlasNoteBook.Remove(const AId: string): Boolean;
var
  mIndex: Integer;
begin
  mIndex := IndexOf(AId);
  Result := mIndex >= 0;
  if Result then
  begin
    Delete(Notes, mIndex, 1);
  end;
end;

/// <summary>ANote über ihre Methode in AText wiederfinden (TAtlasMethodAnchors.Follow); False ohne.</summary>
function Followed(var ANote: TAtlasNote; const AText: TAtlasMethodAnchorText): Boolean;
var
  mLine: Integer;
  mLineChanged: Boolean;
begin
  Result := TAtlasMethodAnchors.Follow(AText, ANote.MethodAnchor, mLine, mLineChanged);
  if not Result then
  begin
    Exit;
  end;
  if mLineChanged then
  begin
    // Zeilentext und Nachbarn behalten: Kommt die Zeile zurück (Rückgängig), findet die Notiz sie wieder.
    ANote.Anchor.Line := mLine;
  end
  else
  begin
    // Neuen Stand merken, damit die Notiz auch weiteren Änderungen folgt.
    TakeAnchor(ANote, TAtlasMethodAnchors.Capture(AText, mLine));
  end;
  ANote.LineChanged := mLineChanged;
  ANote.Orphaned := False;
end;

/// <summary>ANote nach AText: über die Methode, sonst (Methode umbenannt) wie bisher über die ganze Datei, sonst
/// verwaist.</summary>
function Relocated(const ANote: TAtlasNote; const AText: TAtlasMethodAnchorText): TAtlasNote;
var
  mLine: Integer;
begin
  Result := ANote;
  if Followed(Result, AText) then
  begin
    Exit;
  end;
  if (ANote.Method <> '') and
    (TAtlasLineAnchors.Locate(AText.Lines, ANote.Anchor, mLine) <> TAtlasLineMatch.Orphaned) then
  begin
    TakeAnchor(Result, TAtlasMethodAnchors.Capture(AText, mLine));
    Result.LineChanged := False;
    Result.Orphaned := False;
    Exit;
  end;
  Result.Orphaned := True;
end;

function SamePlace(const A, B: TAtlasNote): Boolean;
begin
  Result := A.MethodAnchor.SameAs(B.MethodAnchor) and (A.Orphaned = B.Orphaned) and
    (A.LineChanged = B.LineChanged);
end;

function TAtlasNoteBook.Relocate(const AFileName: string; const ALines: TArray<string>): Boolean;
var
  mIndex: Integer;
  mText: TAtlasMethodAnchorText;
  mReady: Boolean;
  mNote: TAtlasNote;
begin
  Result := False;
  mReady := False;
  mText := Default(TAtlasMethodAnchorText);
  for mIndex := 0 to High(Notes) do
  begin
    if not TPathKeys.Same(Notes[mIndex].FileName, AFileName) then
    begin
      Continue;
    end;
    // Erst parsen, wenn die Datei Notizen hat.
    if not mReady then
    begin
      mText := TAtlasMethodAnchorText.OfLines(ALines);
      mReady := True;
    end;
    mNote := Relocated(Notes[mIndex], mText);
    if not SamePlace(Notes[mIndex], mNote) then
    begin
      Notes[mIndex] := mNote;
      Result := True;
    end;
  end;
end;

function TAtlasNoteBook.ConfirmLine(const AId: string; const ALines: TArray<string>): Boolean;
var
  mIndex: Integer;
begin
  mIndex := IndexOf(AId);
  Result := mIndex >= 0;
  if Result then
  begin
    TakeAnchor(Notes[mIndex], TAtlasMethodAnchors.Capture(TAtlasMethodAnchorText.OfLines(ALines),
      Notes[mIndex].Line));
    Notes[mIndex].LineChanged := False;
  end;
end;

function TAtlasNoteBook.PinAt(const AId, AFileName: string; const ALines: TArray<string>; ALine: Integer): Boolean;
var
  mIndex: Integer;
begin
  mIndex := IndexOf(AId);
  Result := mIndex >= 0;
  if Result then
  begin
    Notes[mIndex].FileName := AFileName;
    TakeAnchor(Notes[mIndex], TAtlasMethodAnchors.Capture(TAtlasMethodAnchorText.OfLines(ALines), ALine));
    Notes[mIndex].LineChanged := False;
    Notes[mIndex].Orphaned := False;
  end;
end;

function TAtlasNoteBook.MoveTo(const AId, AFileName: string; const ALines: TArray<string>): Boolean;
var
  mIndex: Integer;
  mNote: TAtlasNote;
begin
  mIndex := IndexOf(AId);
  Result := (mIndex >= 0) and (Notes[mIndex].Method <> '');
  if not Result then
  begin
    Exit;
  end;
  mNote := Notes[mIndex];
  Result := Followed(mNote, TAtlasMethodAnchorText.OfLines(ALines));
  if Result then
  begin
    mNote.FileName := AFileName;
    Notes[mIndex] := mNote;
  end;
end;

function TAtlasNoteBook.OrphanFile(const AFileName: string): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  for mIndex := 0 to High(Notes) do
  begin
    if TPathKeys.Same(Notes[mIndex].FileName, AFileName) and not Notes[mIndex].Orphaned then
    begin
      Notes[mIndex].Orphaned := True;
      Result := True;
    end;
  end;
end;

function CompareNotes(const A, B: TAtlasNote): Integer;
begin
  Result := CompareText(TTextUris.FileNameOf(A.FileName), TTextUris.FileNameOf(B.FileName));
  if Result = 0 then
  begin
    Result := CompareText(A.FileName, B.FileName);
  end;
  if Result = 0 then
  begin
    Result := A.Line - B.Line;
  end;
end;

function TAtlasNoteBook.Groups: TArray<TAtlasNoteGroup>;
var
  mSorted: TArray<TAtlasNote>;
  mNote: TAtlasNote;
  mGroup, mOrphans, mDue: TAtlasNoteGroup;
begin
  Result := nil;
  mSorted := Copy(Notes, 0, Length(Notes));
  TArray.Sort<TAtlasNote>(mSorted, TComparer<TAtlasNote>.Construct(
    function(const A, B: TAtlasNote): Integer
    begin
      Result := CompareNotes(A, B);
    end));
  mGroup := Default(TAtlasNoteGroup);
  mOrphans := Default(TAtlasNoteGroup);
  mOrphans.Orphaned := True;
  mDue := Default(TAtlasNoteGroup);
  mDue.Due := True;
  for mNote in mSorted do
  begin
    if mNote.Due then
    begin
      mDue.Notes := mDue.Notes + [mNote];
      Continue;
    end;
    if mNote.Orphaned then
    begin
      mOrphans.Notes := mOrphans.Notes + [mNote];
      Continue;
    end;
    if (Length(mGroup.Notes) > 0) and not TPathKeys.Same(mGroup.FileName, mNote.FileName) then
    begin
      Result := Result + [mGroup];
      mGroup := Default(TAtlasNoteGroup);
    end;
    mGroup.FileName := mNote.FileName;
    mGroup.Notes := mGroup.Notes + [mNote];
  end;
  if Length(mGroup.Notes) > 0 then
  begin
    Result := Result + [mGroup];
  end;
  if Length(mDue.Notes) > 0 then
  begin
    Insert(mDue, Result, 0);
  end;
  if Length(mOrphans.Notes) > 0 then
  begin
    Result := Result + [mOrphans];
  end;
end;

{ JSON-Helfer }

/// <summary>Nur die unbekannten Felder einer Notiz als JSON-Objekt; '' ohne.</summary>
function ExtraOf(AObject: TJSONObject): string;
var
  mExtra: TJSONObject;
begin
  Result := '';
  mExtra := TJSONObject.Create;
  try
    KeepUnknown(mExtra, AObject, cNoteKeys);
    if mExtra.Count > 0 then
    begin
      Result := mExtra.ToJSON;
    end;
  finally
    mExtra.Free;
  end;
end;

/// <summary>"remind" einer Notiz; Kind None ohne, bei unbekannter Art oder ungültigem Wert.</summary>
function RemindOf(AObject: TJSONObject): TAtlasNoteRemind;
var
  mValue: TJSONValue;
  mObject: TJSONObject;
begin
  Result := Default(TAtlasNoteRemind);
  mValue := AObject.GetValue('remind');
  if not (mValue is TJSONObject) then
  begin
    Exit;
  end;
  mObject := TJSONObject(mValue);
  Result.Kind := TAtlasNoteReminds.KindOf(TJsonRead.Text(mObject, 'kind'));
  Result.Value := TJsonRead.Text(mObject, 'value');
  Result.NotBefore := SummaryTimeOf(TJsonRead.Text(mObject, 'notBefore'));
  if (Result.Kind = TAtlasNoteRemindKind.None) or not TAtlasNoteReminds.IsValid(Result) then
  begin
    Result := Default(TAtlasNoteRemind);
  end;
end;

function RemindJson(const ARemind: TAtlasNoteRemind): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('kind', TAtlasNoteReminds.KindName(ARemind.Kind));
  Result.AddPair('value', ARemind.Value);
  if ARemind.NotBefore > 0 then
  begin
    Result.AddPair('notBefore', SummaryTimeText(ARemind.NotBefore));
  end;
end;

function NoteOf(AObject: TJSONObject; out ANote: TAtlasNote): Boolean;
var
  mUnknown: Boolean;
begin
  ANote := Default(TAtlasNote);
  ANote.Id := TJsonRead.Text(AObject, 'id');
  ANote.FileName := TJsonRead.Text(AObject, 'file');
  // Ohne Kennung oder Datei lässt sich die Notiz weder zeigen noch ändern.
  Result := (ANote.Id <> '') and (ANote.FileName <> '');
  if not Result then
  begin
    Exit;
  end;
  ANote.Text := TJsonRead.Text(AObject, 'text');
  // Zeile, Umfeld und Methode wie bei Lesezeichen.
  TakeAnchor(ANote, TAtlasMethodAnchors.ReadFrom(AObject));
  ANote.LineChanged := TJsonRead.Flag(AObject, 'lineChanged');
  ANote.Created := SummaryTimeOf(TJsonRead.Text(AObject, 'created'));
  ANote.Changed := SummaryTimeOf(TJsonRead.Text(AObject, 'changed'));
  mUnknown := False;
  if ANote.FileName.StartsWith(TAtlasMarkPaths.cVariableStart) then
  begin
    ANote.FileName := TPortablePaths.Resolve(ANote.FileName, '', TAtlasMarkPaths.Variables, mUnknown);
  end;
  // Unbekannte Variable: Die Datei lässt sich nicht finden, die Notiz bleibt mit ihr stehen.
  ANote.Orphaned := TJsonRead.Flag(AObject, 'orphaned') or mUnknown;
  ANote.Remind := RemindOf(AObject);
  ANote.Reminded := SummaryTimeOf(TJsonRead.Text(AObject, 'reminded'));
  ANote.Extra := ExtraOf(AObject);
end;

/// <summary>AProjectFolder: Ordner der Projektdatei; Dateien darunter bleiben absolut.</summary>
function NoteJson(const ANote: TAtlasNote; const AProjectFolder: string): TJSONObject;
var
  mExtra: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', ANote.Id);
  Result.AddPair('file', TAtlasMarkPaths.Portable(ANote.FileName, AProjectFolder));
  Result.AddPair('text', ANote.Text);
  TAtlasMethodAnchors.AddTo(Result, ANote.MethodAnchor);
  if ANote.LineChanged then
  begin
    Result.AddPair('lineChanged', TJSONBool.Create(True));
  end;
  if ANote.Created > 0 then
  begin
    Result.AddPair('created', SummaryTimeText(ANote.Created));
  end;
  if ANote.Changed > 0 then
  begin
    Result.AddPair('changed', SummaryTimeText(ANote.Changed));
  end;
  // Mit Variable im Pfad war sie beim Lesen unbekannt; die nächste IDE, die das Notizbuch liest, kennt sie vielleicht.
  if ANote.Orphaned and not ANote.FileName.StartsWith(TAtlasMarkPaths.cVariableStart) then
  begin
    Result.AddPair('orphaned', TJSONBool.Create(True));
  end;
  if ANote.Remind.Kind <> TAtlasNoteRemindKind.None then
  begin
    Result.AddPair('remind', RemindJson(ANote.Remind));
    if ANote.Reminded > 0 then
    begin
      Result.AddPair('reminded', SummaryTimeText(ANote.Reminded));
    end;
  end;
  mExtra := TJsonRead.ParseObject(ANote.Extra);
  try
    KeepUnknown(Result, mExtra, cNoteKeys);
  finally
    mExtra.Free;
  end;
end;

{ TAtlasNotes }

class function TAtlasNotes.DefaultFolder: string;
var
  mBase: string;
begin
  Result := '';
  mBase := TAppData.Local;
  if mBase <> '' then
  begin
    Result := IncludeTrailingPathDelimiter(IncludeTrailingPathDelimiter(mBase) + 'Atlas') + cFolderName;
  end;
end;

class function TAtlasNotes.FileFor(const AFolder, AProject: string): string;
begin
  Result := IncludeTrailingPathDelimiter(AFolder) + SummaryKeyOf(AProject) + '.json';
end;

class function TAtlasNotes.Parse(const AJson: string; out ABook: TAtlasNoteBook): Boolean;
var
  mRoot: TJSONObject;
  mValue: TJSONValue;
  mList: TJSONArray;
  mIndex: Integer;
  mNote: TAtlasNote;
begin
  ABook := TAtlasNoteBook.Create('');
  Result := False;
  mRoot := TJsonRead.ParseObject(AJson);
  try
    if mRoot = nil then
    begin
      Exit;
    end;
    // Ohne "format" gilt 1; ein höheres Format kennt diese Fassung nicht.
    if TJsonRead.IntOr(mRoot, 'format', 1) > cFormat then
    begin
      Exit;
    end;
    ABook.Raw := AJson;
    ABook.Project := TJsonRead.Text(mRoot, 'project');
    mValue := mRoot.GetValue('notes');
    if mValue is TJSONArray then
    begin
      mList := TJSONArray(mValue);
      for mIndex := 0 to mList.Count - 1 do
      begin
        if (mList.Items[mIndex] is TJSONObject) and NoteOf(TJSONObject(mList.Items[mIndex]), mNote) then
        begin
          ABook.Notes := ABook.Notes + [mNote];
        end;
      end;
    end;
    Result := True;
  finally
    mRoot.Free;
  end;
end;

class function TAtlasNotes.ToJson(const ABook: TAtlasNoteBook): string;
var
  mOriginal, mRoot: TJSONObject;
  mList: TJSONArray;
  mNote: TAtlasNote;
begin
  mOriginal := TJsonRead.ParseObject(ABook.Raw);
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('format', TJSONNumber.Create(cFormat));
    mRoot.AddPair('project', ABook.Project);
    mList := TJSONArray.Create;
    mRoot.AddPair('notes', mList);
    for mNote in ABook.Notes do
    begin
      mList.AddElement(NoteJson(mNote, ExtractFilePath(ABook.Project)));
    end;
    KeepUnknown(mRoot, mOriginal, cTopKeys);
    Result := mRoot.ToJSON;
  finally
    mRoot.Free;
    mOriginal.Free;
  end;
end;

class function TAtlasNotes.Load(const AFolder, AProject: string; out ABook: TAtlasNoteBook): Boolean;
var
  mFileName: string;
  mBook: TAtlasNoteBook;
  mParsed: Boolean;
  mLoad: TAtlasDataLoad;
begin
  ABook := TAtlasNoteBook.Create(AProject);
  Result := False;
  if (AFolder = '') or (Trim(AProject) = '') then
  begin
    Exit;
  end;
  mFileName := FileFor(AFolder, AProject);
  mParsed := False;
  mLoad := TAtlasDataFile.Load(mFileName, 'Notizen',
    function(const AText: string): Boolean
    begin
      mParsed := Parse(AText, mBook);
      // Ein höheres Format ist nicht unbrauchbar: nicht beiseitelegen; Save überschreibt es nicht.
      Result := mParsed or (TJsonRead.FormatOf(AText) > cFormat);
    end);
  Result := mParsed and (mLoad = TAtlasDataLoad.Loaded);
  if Result then
  begin
    ABook := mBook;
    if ABook.Project = '' then
    begin
      ABook.Project := AProject;
    end;
  end
  else if not TAtlasDataFile.Writable(mLoad) then
  begin
    ABook.KeptFile := mFileName;
  end;
end;

class function TAtlasNotes.Save(const AFolder: string; const ABook: TAtlasNoteBook): Boolean;
var
  mFileName, mText: string;
begin
  Result := False;
  if (AFolder = '') or (Trim(ABook.Project) = '') then
  begin
    Exit;
  end;
  mFileName := FileFor(AFolder, ABook.Project);
  // Beim Laden gesperrt: Das Notizbuch kennt den Inhalt der Datei nicht.
  if TPathKeys.Same(mFileName, ABook.KeptFile) then
  begin
    Exit;
  end;
  try
    // Eine neuere Fassung hat die Datei geschrieben oder sie ist gerade nicht lesbar: nicht überschreiben.
    if FileExists(mFileName) and
      (not TAtlasDataFile.TryRead(mFileName, mText) or (TJsonRead.FormatOf(mText) > cFormat)) then
    begin
      Exit;
    end;
    if ABook.Count = 0 then
    begin
      // Keine Notizen mehr: keine leere Datei liegen lassen.
      Result := not FileExists(mFileName) or System.SysUtils.DeleteFile(mFileName);
      Exit;
    end;
    // Atomar ersetzt, UTF-8 ohne BOM wie JSON üblich.
    TAtlasDataFile.Write(mFileName, ToJson(ABook));
    Result := True;
  except
    on E: Exception do
      TAtlasDataFile.ReportNotWritten('Notizen', E);
  end;
end;

class function TAtlasNotes.LoadAll(const AFolder: string): TArray<TAtlasNoteBook>;
var
  mSearch: TSearchRec;
  mBook: TAtlasNoteBook;
  mText: string;
begin
  Result := nil;
  if (AFolder = '') or not DirectoryExists(AFolder) then
  begin
    Exit;
  end;
  if FindFirst(IncludeTrailingPathDelimiter(AFolder) + '*.json', faAnyFile, mSearch) = 0 then
    try
      repeat
        // Gesperrt oder verschwunden: übergehen; nur lesen, beiseitegelegt wird beim Laden des Projekts.
        if ((mSearch.Attr and faDirectory) <> 0) or
          not TAtlasDataFile.TryRead(IncludeTrailingPathDelimiter(AFolder) + mSearch.Name, mText) then
        begin
          Continue;
        end;
        if Parse(mText, mBook) and (mBook.Project <> '') then
        begin
          Result := Result + [mBook];
        end;
      until FindNext(mSearch) <> 0;
    finally
      // Winapi.Windows hat ein gleichnamiges FindClose für Handles.
      System.SysUtils.FindClose(mSearch);
    end;
  TArray.Sort<TAtlasNoteBook>(Result, TComparer<TAtlasNoteBook>.Construct(
    function(const A, B: TAtlasNoteBook): Integer
    begin
      Result := CompareText(A.Project, B.Project);
    end));
end;

end.
