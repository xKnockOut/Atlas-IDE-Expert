/// <summary>Vertrag von „An Issue anhängen“ ohne VCL: Dateien, Hochladen beim Tracker, Ordner des Laufs und
/// Dialoge.</summary>
/// <remarks>
/// „An Issue anhängen“ (#1276) zwischen Steuerung und Dialog: Dateien, Ordner des Laufs und die Dialoge (in der IDE aus
/// Atlas.IDE.Tracker.Issues.Hosting.AttachDialog, ohne Fenster still). IAtlasTrackerAttach setzen die Anbieter um:
/// YouTrack lädt Dateien hoch und verweist im Kommentar auf sie; GitHub nimmt per Schnittstelle keine Dateien an, dort
/// gehen Texte als Codeblock in einen Kommentar.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Attach;

interface

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.Visibility;

type
{$SCOPEDENUMS ON}
  TAtlasAttachKind = (Screenshot, Form, LogFile, DebugNote, Exceptions);
{$SCOPEDENUMS OFF}

  TAtlasAttachFile = record
    Kind: TAtlasAttachKind;
    /// <summary>Dateiname beim Tracker, z. B. "bildschirmfoto.png".</summary>
    Name: string;
    /// <summary>Überschrift im Kommentar und Zeile im Dialog, z. B. "app.log (letzte 200 Zeilen)"; '' = Name.
    /// </summary>
    Caption: string;
    MimeType: string;
    Data: TBytes;
    /// <summary>Bild (PNG) aus AData.</summary>
    class function CreateImage(AKind: TAtlasAttachKind; const AName: string; const AData: TBytes): TAtlasAttachFile;
      static;
    /// <summary>Text als UTF-8; MIME-Typ nach der Endung (.md = text/markdown, sonst text/plain).</summary>
    class function CreateText(AKind: TAtlasAttachKind; const AName, AText: string): TAtlasAttachFile; static;
    /// <summary>Größe des Inhalts in Byte.</summary>
    function Size: Int64;
    /// <summary>Ist die Datei ein Bild (MIME-Typ image/…)?</summary>
    function IsImage: Boolean;
    /// <summary>Ist die Datei Markdown (MIME-Typ text/markdown)?</summary>
    function IsMarkdown: Boolean;
    /// <summary>Inhalt als UTF-8-Text; '' bei Bildern.</summary>
    function Text: string;
    /// <summary>Name für die Anzeige: die Beschriftung, ohne sie der Dateiname.</summary>
    function DisplayName: string;
    /// <summary>Gleiche Namen (ohne Groß/klein) bekommen -2, -3 … vor der Endung; unzulässige Zeichen werden „_“.
    /// </summary>
    class function UniqueNames(const AFiles: TArray<TAtlasAttachFile>): TArray<TAtlasAttachFile>; static;
    /// <summary>Name wie SafeFileName, dazu ohne Klammern und Leerzeichen (Markdown-Verweise).
    /// </summary>
    class function SafeName(const AName: string): string; static;
    /// <summary>Dateiname für einen Anhang (ohne Pfadteile und verbotene Zeichen).</summary>
    class function SafeFileName(const AName: string): string; static;
  end;

  TAtlasAttachFiles = TArray<TAtlasAttachFile>;

  /// <summary>Kommentar zu den angehängten Dateien.</summary>
  TAtlasAttachNote = record
    /// <summary>Kennung des Issues.</summary>
    Key: string;
    /// <summary>Text (Markdown).</summary>
    Markdown: string;
    /// <summary>Wer ihn sieht (#2436); GitHub ohne Bedeutung.</summary>
    Audience: TAtlasCommentAudience;
  end;

  /// <summary>Optionale Schnittstelle eines Tracker-Anbieters für „An Issue anhängen“ (#1276).</summary>
  IAtlasTrackerAttach = interface
    ['{8E3C1F52-4A7D-4B29-9C60-D51E7A2B3F94}']
    /// <summary>Nimmt der Tracker Dateien per Schnittstelle an (YouTrack ja, GitHub nein)?</summary>
    function CanUpload: Boolean;
    /// <summary>Alle Dateien an AKey hängen; False mit AError.</summary>
    function Upload(const ATarget: TAtlasTrackerTarget; const ASend: IAtlasCiPost; const AKey: string;
      const AFiles: TAtlasAttachFiles; ATimeoutMs: Integer; out AError: TAtlasCiFetchError): Boolean;
    /// <summary>Kommentar ANote schreiben.</summary>
    function Comment(const ATarget: TAtlasTrackerTarget; const ASend: IAtlasCiPost; const ANote: TAtlasAttachNote;
      ATimeoutMs: Integer): TAtlasTrackerWriteResult;
    /// <summary>Kommentar aus AComment und den Dateien: mit CanUpload Verweise auf die Anhänge, sonst die Texte
    /// selbst (Bilder fehlen darin).</summary>
    function CommentText(const AComment: string; const AFiles: TAtlasAttachFiles): string;
  end;

  /// <summary>Ordner eines Laufs für die Dateien des Dialogs (Doppelklick öffnet sie).</summary>
  IAtlasAttachTemp = interface
    ['{2F6B8C14-7D39-4A5E-B1C2-94E0A7D3F518}']
    /// <summary>Ordner dieses Laufs; wird beim ersten Aufruf angelegt.</summary>
    function Folder: string;
    /// <summary>AFile in den Ordner schreiben; liefert den Pfad, '' wenn das Schreiben scheitert.</summary>
    function Write(const AFile: TAtlasAttachFile): string;
    /// <summary>Ordner dieses Laufs samt Inhalt löschen; danach legt Folder einen neuen an.</summary>
    procedure Cleanup;
  end;

  /// <summary>Ende der Protokolldatei AFileName (ALines Zeilen, &lt;= 0 = alle); False, wenn sie fehlt oder nicht
  /// lesbar ist.</summary>
  TAtlasAttachLogRead = reference to function(const AFileName: string; ALines: Integer; out AText: string): Boolean;

  /// <summary>Was am gewählten Issue gesperrt ist (#2437), je mit dem Grund; '' = erlaubt bzw. unbekannt.</summary>
  TAtlasAttachLocks = record
    /// <summary>Warum keine Dateien hinausgehen dürfen.</summary>
    Files: string;
    /// <summary>Warum kein Kommentar hinausgehen darf.</summary>
    Comment: string;
  end;

  /// <summary>Was die Steuerung dem Dialog „An Issue anhängen“ mitgibt; die Quellen der IDE (Prozess, Formular,
  /// Debug-Notiz, Exceptions) sammelt der Dialog selbst.</summary>
  TAtlasAttachAsk = record
    /// <summary>Anzeigename des Trackers („YouTrack“, „GitHub“).</summary>
    Tracker: string;
    /// <summary>Nimmt der Tracker Dateien an (sonst Rückfall über Zwischenablage und Kommentar)?</summary>
    CanUpload: Boolean;
    /// <summary>Vorschläge „KEY Titel“ (etwa aus „Meine Issues“).</summary>
    Issues: TArray<string>;
    /// <summary>Vorgewähltes Issue; '' = keins.</summary>
    Key: string;
    /// <summary>Kennung aus der Eingabe; '' = ungültig.</summary>
    KeyOf: TFunc<string, string>;
    /// <summary>Vorgeschlagene Protokolldateien (issues.attach.logFiles).</summary>
    LogFiles: TArray<string>;
    /// <summary>Vorgabe für „nur die letzten N Zeilen“.</summary>
    LogLines: Integer;
    ReadLog: TAtlasAttachLogRead;
    MaxImageWidth: Integer;
    /// <summary>„Per Klick wählen“ holt das Hauptfenster des Programms nach vorn.</summary>
    RaiseProgram: Boolean;
    /// <summary>Weitere Dateien, vorgewählt (etwa die eines Absturzfalls, #1355).</summary>
    Extra: TAtlasAttachFiles;
    /// <summary>Datei mit dem zugeordneten Programm öffnen.</summary>
    OpenFile: TProc<string>;
    Temp: IAtlasAttachTemp;
    /// <summary>Auswahl, wer den Kommentar am Issue mit dieser Kennung sieht (#2436); Issues eines Projekts teilen
    /// sich eine. nil = keine Auswahl.</summary>
    AudienceOf: TFunc<string, IAtlasAudienceChoice>;
    /// <summary>Was am Issue mit dieser Kennung gesperrt ist (#2437); nil = nie etwas.</summary>
    LocksOf: TFunc<string, TAtlasAttachLocks>;
    /// <summary>Nimmt entgegen, was nach jedem Lesen der Rechte laufen soll (#2437); mit nil endet das. nil = die
    /// Rechte ändern sich nicht, solange der Dialog offen ist.</summary>
    Watch: TProc<TProc>;
  end;

  /// <summary>Antwort nach „Senden“.</summary>
  TAtlasAttachAnswer = record
    Key: string;
    Files: TAtlasAttachFiles;
    /// <summary>Text des Nutzers; '' = keiner.</summary>
    Comment: string;
    /// <summary>Wer den Kommentar sieht (#2436).</summary>
    Audience: TAtlasCommentAudience;
    WithComment: Boolean;
  end;

  IAtlasAttachDialogs = interface
    ['{9C3E5A27-1B86-4D4F-A0E9-6F2D7B81C453}']
    /// <summary>Beim Debuggen das gestartete Projekt; '' sonst.</summary>
    function LaunchProject: string;
    /// <summary>Dialog modal; True nach „Senden“ mit AAnswer.</summary>
    function Ask(const AAsk: TAtlasAttachAsk; out AAnswer: TAtlasAttachAnswer): Boolean;
    /// <summary>Bilder (PNG) untereinander mit AGap Abstand in die Zwischenablage; liefert die Zahl der Bilder.
    /// </summary>
    function CopyImages(const AImages: TAtlasAttachFiles; AGap: Integer): Integer;
  end;

implementation

uses
  System.Generics.Collections;

const
  /// <summary>Höchstlänge des Dateinamens eines Anhangs.</summary>
  cMaxFileNameLength = 120;

/// <summary>AName auf die Höchstlänge gekürzt; eine Endung bleibt, solange davor noch ein Zeichen passt.</summary>
function ShortName(const AName: string): string;
var
  mExtension: string;
begin
  Result := AName;
  if Length(AName) > cMaxFileNameLength then
  begin
    mExtension := ExtractFileExt(AName);
    if Length(mExtension) >= cMaxFileNameLength then
    begin
      mExtension := '';
    end;
    Result := Copy(AName, 1, cMaxFileNameLength - Length(mExtension)) + mExtension;
  end;
end;

class function TAtlasAttachFile.SafeFileName(const AName: string): string;
var
  mIndex: Integer;
begin
  // Letzter Teil nach / bzw. \, unabhängig vom Trennzeichen des Systems.
  Result := Trim(AName);
  Result := Copy(Result, LastDelimiter('/\', Result) + 1, MaxInt);
  for mIndex := 1 to Length(Result) do
  begin
    if CharInSet(Result[mIndex], ['<', '>', ':', '"', '|', '?', '*']) or (Result[mIndex] < ' ') then
    begin
      Result[mIndex] := '_';
    end;
  end;
  while (Result <> '') and CharInSet(Result[Length(Result)], ['.', ' ']) do
  begin
    Delete(Result, Length(Result), 1);
  end;
  while (Result <> '') and (Result[1] = '.') do
  begin
    Delete(Result, 1, 1);
  end;
  if Result = '' then
  begin
    Result := 'anhang';
  end;
  Result := ShortName(Result);
end;

class function TAtlasAttachFile.CreateImage(AKind: TAtlasAttachKind; const AName: string;
  const AData: TBytes): TAtlasAttachFile;
begin
  Result := Default(TAtlasAttachFile);
  Result.Kind := AKind;
  Result.Name := SafeName(AName);
  Result.MimeType := 'image/png';
  Result.Data := AData;
end;

class function TAtlasAttachFile.CreateText(AKind: TAtlasAttachKind; const AName, AText: string): TAtlasAttachFile;
const
  cMarkdownType = 'text/markdown; charset=utf-8';
  cTextType = 'text/plain; charset=utf-8';
begin
  Result := Default(TAtlasAttachFile);
  Result.Kind := AKind;
  Result.Name := SafeName(AName);
  if SameText(ExtractFileExt(Result.Name), '.md') then
  begin
    Result.MimeType := cMarkdownType;
  end
  else
  begin
    Result.MimeType := cTextType;
  end;
  Result.Data := TEncoding.UTF8.GetBytes(AText);
end;

function TAtlasAttachFile.Size: Int64;
begin
  Result := Length(Data);
end;

function TAtlasAttachFile.IsImage: Boolean;
begin
  Result := MimeType.StartsWith('image/', True);
end;

function TAtlasAttachFile.IsMarkdown: Boolean;
begin
  Result := MimeType.StartsWith('text/markdown', True);
end;

function TAtlasAttachFile.Text: string;
begin
  Result := '';
  if not IsImage then
  begin
    Result := TEncoding.UTF8.GetString(Data);
  end;
end;

function TAtlasAttachFile.DisplayName: string;
begin
  Result := Caption;
  if Result = '' then
  begin
    Result := Name;
  end;
end;

class function TAtlasAttachFile.UniqueNames(const AFiles: TArray<TAtlasAttachFile>): TArray<TAtlasAttachFile>;
var
  mIndex, mNumber: Integer;
  mSeen: TDictionary<string, Boolean>;
  mBase, mExt, mName: string;
begin
  Result := Copy(AFiles);
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mIndex := 0 to High(Result) do
    begin
      mName := SafeName(Result[mIndex].Name);
      mExt := ExtractFileExt(mName);
      mBase := Copy(mName, 1, Length(mName) - Length(mExt));
      mNumber := 1;
      while mSeen.ContainsKey(LowerCase(mName)) do
      begin
        Inc(mNumber);
        mName := mBase + '-' + IntToStr(mNumber) + mExt;
      end;
      mSeen.Add(LowerCase(mName), True);
      Result[mIndex].Name := mName;
    end;
  finally
    mSeen.Free;
  end;
end;

class function TAtlasAttachFile.SafeName(const AName: string): string;
var
  mIndex: Integer;
begin
  // Regeln für Dateinamen wie beim Laden von Anhängen (#1264) …
  Result := SafeFileName(AName);
  // … dazu Zeichen, die einen Markdown-Verweis ![](Name) beenden; Leerzeichen trennen dort die Adresse vom Titel.
  for mIndex := 1 to Length(Result) do
  begin
    if CharInSet(Result[mIndex], ['(', ')', '[', ']']) then
    begin
      Result[mIndex] := '_';
    end
    else if Result[mIndex] = ' ' then
    begin
      Result[mIndex] := '-';
    end;
  end;
end;

end.
