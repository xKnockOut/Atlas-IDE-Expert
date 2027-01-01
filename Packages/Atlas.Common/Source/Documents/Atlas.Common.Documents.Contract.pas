/// <summary>Contract des Framework-Features Documents: geöffnete Dateien als unveränderliche Momentaufnahmen und ihr
/// Speicher.</summary>
/// <remarks>
/// Contract des Framework-Features Documents: im Editor geöffnete Dateien als
/// unveränderliche Momentaufnahmen und der Speicher, der sie verwaltet.
///
/// Positionen zählen wie im LSP in UTF-16-Codeeinheiten. Das entspricht den
/// Zeichen eines Delphi-string, Zeile und Spalte beginnen bei 0.</remarks>
unit Atlas.Common.Documents.Contract;

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils,
  Atlas.Text.Lines.Contract;

type
  /// <summary>Position im Text: Zeile und Spalte, beide ab 0, Spalte in UTF-16-Codeeinheiten.
  /// Derselbe Typ wie in Atlas.Text.Lines.Contract, damit TLineTable ohne Umrechnung passt.</summary>
  TTextPosition = Atlas.Text.Lines.Contract.TTextPosition;

  /// <summary>Bereich von StartPos (einschließlich) bis EndPos (ausschließlich).</summary>
  TTextRange = record
    StartPos: TTextPosition;
    EndPos: TTextPosition;
    /// <summary>Bereich von AStartPos (einschließlich) bis AEndPos (ausschließlich).</summary>
    constructor Create(const AStartPos, AEndPos: TTextPosition); overload;
    /// <summary>Bereich aus Zeilen und Spalten (ab 0, Spalten in UTF-16-Einheiten); das Ende ist
    /// ausschließlich.</summary>
    constructor Create(AStartLine, AStartCharacter, AEndLine, AEndCharacter: Integer); overload;
    /// <summary>Gleicher Anfang und gleiches Ende.</summary>
    class operator Equal(const A, B: TTextRange): Boolean;
    /// <summary>Liegt APosition im Bereich (StartPos einschließlich, EndPos ausschließlich)?</summary>
    function Contains(const APosition: TTextPosition): Boolean;
    /// <summary>Liegt APosition in einem der Bereiche ARanges (etwa den inaktiven Zweigen einer Unit)?</summary>
    class function AnyContains(const ARanges: TArray<TTextRange>; const APosition: TTextPosition): Boolean; static;
    /// <summary>Wie Contains, aber EndPos eingeschlossen (Cursor direkt hinter dem Bereich zählt mit).</summary>
    function Encloses(const APosition: TTextPosition): Boolean;
    /// <summary>Text des Bereichs in ALines in einer Zeile: die erste Zeile ab StartPos, die weiteren getrimmt
    /// mit einem Leerzeichen angehängt (bis EndPos.Line, ohne die Spalte zu beachten).</summary>
    function OneLineIn(const ALines: TArray<string>): string;
    /// <summary>Genau der Text des Bereichs in ALines (bis EndPos ausschließlich), Zeilen mit einem Leerzeichen
    /// verbunden.</summary>
    function TextIn(const ALines: TArray<string>): string;
    /// <summary>Umschließt einer der Bereiche ARanges APosition (Encloses)?</summary>
    class function AnyEncloses(const ARanges: TArray<TTextRange>; const APosition: TTextPosition): Boolean; static;
    /// <summary>Überschneiden sich die Bereiche? Beide Enden zählen mit, damit ein Cursor am Ende eines Namens
    /// trifft.</summary>
    function Touches(const AOther: TTextRange): Boolean;
  end;

  /// <summary>Vorgabe-Codepage für Dateien ohne BOM, bei denen die Erkennung nicht entscheidet (#121).</summary>
  IFileEncodings = interface
    ['{5B0B6C0E-6A0D-4B52-9C43-0E6E7B1D9A31}']
    /// <summary>Vorgabe des tiefsten Ordners, der AFileName enthält; sonst 65001.</summary>
    function CodePageFor(const AFileName: string): Integer;
  end;

  /// <summary>Vorgaben, die der Besitzer der Einstellungen ("encoding" in atlas.json) je Ordner setzt.</summary>
  IFolderEncodings = interface(IFileEncodings)
    ['{C6F2D1B4-93F7-4D2B-8A55-2F4C7E90B6D8}']
    /// <summary>Gilt für Dateien unter ARoot; 65001 = UTF-8.</summary>
    procedure SetFolder(const ARoot: string; ACodePage: Integer);
    /// <summary>Vergisst die Vorgabe für ARoot; ohne Vorgabe kein Fehler.</summary>
    procedure RemoveFolder(const ARoot: string);
  end;

  /// <summary>Textänderung: Bereich Range ersetzen durch NewText.</summary>
  TTextEdit = record
    Range: TTextRange;
    NewText: string;
    /// <summary>Änderung, die ARange durch ANewText ersetzt; ein leerer Bereich fügt ein, ein leerer Text
    /// löscht.</summary>
    constructor Create(const ARange: TTextRange; const ANewText: string);
  end;

  /// <summary>Eine Änderung aus didChange: ersetzt einen Bereich oder den ganzen Text.</summary>
  TTextChange = record
    HasRange: Boolean;
    Range: TTextRange;
    Text: string;
    /// <summary>Ersetzt den ganzen Text.</summary>
    class function Full(const AText: string): TTextChange; static;
    /// <summary>Ersetzt ARange durch AText.</summary>
    class function Ranged(const ARange: TTextRange; const AText: string): TTextChange; static;
  end;

  /// <summary>
  /// Unveränderliche Momentaufnahme eines Dokuments. Threadsicher lesbar, auch
  /// in nebenläufigen Anfragen, während der Editor weiter ändert.
  /// </summary>
  ITextDocument = interface
    ['{8B3E2D71-5C4A-4F9E-A1B6-0D7C9E2F4A63}']
    /// <summary>Lesezugriff für Uri.</summary>
    function GetUri: string;
    /// <summary>Lesezugriff für LanguageId.</summary>
    function GetLanguageId: string;
    /// <summary>Lesezugriff für Version.</summary>
    function GetVersion: Integer;
    /// <summary>Lesezugriff für Text.</summary>
    function GetText: string;
    /// <summary>Lesezugriff für LineCount.</summary>
    function GetLineCount: Integer;
    /// <summary>Text der Zeile ohne Zeilenumbruch; außerhalb des Dokuments leer.</summary>
    function LineText(ALine: Integer): string;
    /// <summary>
    /// Offset ab 0 in Text. Eine Spalte hinter dem Zeilenende zählt als
    /// Zeilenende, eine Zeile hinter dem Dokument als Dokumentende (LSP-Spezifikation).
    /// </summary>
    function OffsetAt(const APosition: TTextPosition): Integer;
    /// <summary>Position zu einem Offset ab 0; Werte außerhalb werden begrenzt.</summary>
    function PositionAt(AOffset: Integer): TTextPosition;
    /// <summary>Neue Momentaufnahme mit den Änderungen, nacheinander angewendet.</summary>
    function ApplyChanges(const AChanges: TArray<TTextChange>; AVersion: Integer): ITextDocument;
    /// <summary>
    /// Aus dieser Momentaufnahme abgeleitete Daten unter AKey, z. B. der Syntaxbaum (#262).
    /// Der erste Aufruf erzeugt sie mit AFactory, gleichzeitige Aufrufer warten auf dasselbe
    /// Ergebnis. Liefert AFactory nil, wird nichts abgelegt. Die Daten leben so lange wie die
    /// Momentaufnahme.
    /// </summary>
    function Derived(const AKey: string; const AFactory: TFunc<IInterface>): IInterface;
    /// <summary>URI des Dokuments, wie der Client sie gesendet hat (file-URI).</summary>
    property Uri: string read GetUri;
    /// <summary>Sprachkennung des Clients, etwa "pascal"; kann '' sein.</summary>
    property LanguageId: string read GetLanguageId;
    /// <summary>Version des Clients aus didOpen bzw. didChange; steigt mit jeder Änderung.</summary>
    property Version: Integer read GetVersion;
    /// <summary>Ganzer Text mit den Zeilenumbrüchen, wie sie im Dokument stehen.</summary>
    property Text: string read GetText;
    /// <summary>Zahl der Zeilen: Zeilenumbrüche plus eins, also mindestens 1 (auch bei leerem Text).</summary>
    property LineCount: Integer read GetLineCount;
  end;

  TDocumentEventKind = (Opened, Changed, Saved, Closed);

  /// <summary>
  /// Wird nach jeder Änderung am Speicher im Thread der Nachrichtenschleife
  /// aufgerufen, z. B. um nur die betroffene Datei neu zu parsen.
  /// Bei Closed ist ADocument der letzte Stand.
  /// </summary>
  TDocumentListener = reference to procedure(AKind: TDocumentEventKind; const ADocument: ITextDocument);

  /// <summary>Text der Datei AFileName (geöffnete Dokumente zuerst); False, wenn sie nicht lesbar ist. Gemeinsamer
  /// Typ, damit Leser ohne Umweg zwischen den Features wandern (Delphi 12 hält gleich gebaute Typen für
  /// verschieden).</summary>
  TDocumentReadText = reference to function(const AFileName: string; out AText: string): Boolean;

  /// <summary>Fehler bei der Dokumentverwaltung, z. B. Änderung an einem nicht geöffneten Dokument.</summary>
  EDocumentError = class(Exception);

  /// <summary>Die geöffneten Dokumente, je URI. Threadsicher.</summary>
  IDocumentStore = interface
    ['{2C9F6A15-8E3D-4B72-9A04-F5E1B8C3D726}']
    /// <summary>Öffnet ein Dokument; ein bereits geöffnetes wird ersetzt.</summary>
    function Open(const AUri, ALanguageId: string; AVersion: Integer; const AText: string): ITextDocument;
    /// <summary>Wendet Änderungen an. EDocumentError, wenn das Dokument nicht geöffnet ist.</summary>
    function Change(const AUri: string; AVersion: Integer; const AChanges: TArray<TTextChange>): ITextDocument;
    /// <summary>Meldet das Speichern; unbekannte Dokumente werden ignoriert.</summary>
    procedure Save(const AUri: string);
    /// <summary>Schließt ein Dokument; unbekannte Dokumente werden ignoriert.</summary>
    procedure Close(const AUri: string);
    /// <summary>Momentaufnahme des geöffneten Dokuments zu AUri (verschiedene Schreibweisen derselben Datei gelten
    /// gleich); False, wenn es nicht offen ist.</summary>
    function TryGet(const AUri: string; out ADocument: ITextDocument): Boolean;
    /// <summary>Momentaufnahmen aller geöffneten Dokumente.</summary>
    function Documents: TArray<ITextDocument>;
    /// <summary>Meldet AListener für alle künftigen Änderungen an; er wird außerhalb der Sperre aufgerufen. Abmelden
    /// gibt es nicht.</summary>
    procedure Subscribe(const AListener: TDocumentListener);
  end;

implementation

{ TTextRange }

constructor TTextRange.Create(const AStartPos, AEndPos: TTextPosition);
begin
  StartPos := AStartPos;
  EndPos := AEndPos;
end;

constructor TTextRange.Create(AStartLine, AStartCharacter, AEndLine, AEndCharacter: Integer);
begin
  StartPos := TTextPosition.Create(AStartLine, AStartCharacter);
  EndPos := TTextPosition.Create(AEndLine, AEndCharacter);
end;

function TTextRange.Contains(const APosition: TTextPosition): Boolean;
begin
  Result := ((StartPos.Line < APosition.Line) or ((StartPos.Line = APosition.Line) and
    (StartPos.Character <= APosition.Character))) and ((APosition.Line < EndPos.Line) or
    ((APosition.Line = EndPos.Line) and (APosition.Character < EndPos.Character)));
end;

class function TTextRange.AnyContains(const ARanges: TArray<TTextRange>; const APosition: TTextPosition): Boolean;
var
  mRange: TTextRange;
begin
  for mRange in ARanges do
  begin
    if mRange.Contains(APosition) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TTextRange.OneLineIn(const ALines: TArray<string>): string;
var
  mLine: Integer;
begin
  Result := '';
  for mLine := StartPos.Line to EndPos.Line do
  begin
    if (mLine < 0) or (mLine > High(ALines)) then
    begin
      Break;
    end;
    if mLine = StartPos.Line then
    begin
      Result := Copy(ALines[mLine], StartPos.Character + 1, MaxInt);
    end
    else
    begin
      Result := Result + ' ' + Trim(ALines[mLine]);
    end;
  end;
end;

function TTextRange.TextIn(const ALines: TArray<string>): string;
var
  mIndex: Integer;
begin
  if StartPos.Line = EndPos.Line then
  begin
    Exit(Copy(ALines[StartPos.Line], StartPos.Character + 1, EndPos.Character - StartPos.Character));
  end;
  Result := Copy(ALines[StartPos.Line], StartPos.Character + 1, MaxInt);
  for mIndex := StartPos.Line + 1 to EndPos.Line - 1 do
  begin
    Result := Result + ' ' + ALines[mIndex];
  end;
  Result := Result + ' ' + Copy(ALines[EndPos.Line], 1, EndPos.Character);
end;

class operator TTextRange.Equal(const A, B: TTextRange): Boolean;
begin
  Result := (A.StartPos = B.StartPos) and (A.EndPos = B.EndPos);
end;

function TTextRange.Encloses(const APosition: TTextPosition): Boolean;
begin
  Result := (TTextPosition.Compare(StartPos, APosition) <= 0) and (TTextPosition.Compare(APosition, EndPos) <= 0);
end;

function TTextRange.Touches(const AOther: TTextRange): Boolean;
begin
  Result := (TTextPosition.Compare(EndPos, AOther.StartPos) >= 0) and
    (TTextPosition.Compare(AOther.EndPos, StartPos) >= 0);
end;

class function TTextRange.AnyEncloses(const ARanges: TArray<TTextRange>; const APosition: TTextPosition): Boolean;
var
  mRange: TTextRange;
begin
  for mRange in ARanges do
  begin
    if mRange.Encloses(APosition) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

{ TTextEdit }

constructor TTextEdit.Create(const ARange: TTextRange; const ANewText: string);
begin
  Range := ARange;
  NewText := ANewText;
end;

{ TTextChange }

class function TTextChange.Full(const AText: string): TTextChange;
begin
  Result := Default(TTextChange);
  Result.Text := AText;
end;

class function TTextChange.Ranged(const ARange: TTextRange; const AText: string): TTextChange;
begin
  Result := Default(TTextChange);
  Result.HasRange := True;
  Result.Range := ARange;
  Result.Text := AText;
end;

end.
