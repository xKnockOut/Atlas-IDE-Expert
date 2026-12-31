/// <summary>Ausgabe von Konsolenprogrammen andocken ohne VCL und Open Tools API: Puffer, Startwahl und
/// Anhängen.</summary>
/// <remarks>
/// Ausgabe von Konsolenprogrammen andocken (#581), ohne VCL und Open Tools API:
/// - TAtlasConsoleBuffer: Zeilen aus stdout und stderr (je eine
///   TAtlasOutputLines aus Base: UTF-8, sonst Ersatz-Codepage), dazu Eingaben
///   und Hinweise. Eine angefangene Zeile (die Frage vor einem Readln) zeigt das
///   Fenster als letzte Zeile; eine Eingabe schließt sie ab wie in einer
///   Konsole („Name: Marco“, die Frage in der Farbe der Ausgabe). Höchstens
///   AMaxLines Zeilen, ältere fallen weg (Dropped zählt sie).
/// - TAtlasConsoleImage: Konsolen- oder Fensterprogramm aus dem PE-Kopf der EXE
///   (Subsystem 3 bzw. 2), unabhängig von {$APPTYPE} im Quelltext.
/// - TAtlasConsoleLaunch: Entscheidung vor dem Start, ob Atlas den Start
///   übernimmt (Einstellung an, Windows-Plattform, Konsolenprogramm, keine
///   Host-Anwendung, kein anderer Lauf im Fenster) oder die IDE startet.
/// - TAtlasConsoleColors: stderr rot, Eingaben blau, Hinweise grau, jeweils
///   lesbar auf hellem und dunklem Thema.
/// - TAtlasConsoleAttach: nächster Schritt nach dem Anhängen des Debuggers an
///   den angehalten gestarteten Prozess: warten, fortsetzen, sobald die IDE den
///   Prozess laufend oder angehalten führt, oder nach der Wartezeit trotzdem
///   fortsetzen.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.ConsoleCapture;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Processes.OutputLines,
  Atlas.IDE.Debugger.Debug.Contract.Console;

type
  TAtlasConsoleBuffer = class(TInterfacedObject, IAtlasConsoleBuffer)
  private
    FOutput: TAtlasOutputLines;
    FError: TAtlasOutputLines;
    FLines: TList<TAtlasConsoleLine>;
    FMaxLines: Integer;
    FDropped: Integer;
    FCodePage: Integer;
    /// <summary>Hängt AText als fertige Zeile des Stroms AStream an; APromptLength ist die Länge einer vorangestellten
    /// Frage.</summary>
    procedure Append(AStream: TAtlasConsoleStream; const AText: string; APromptLength: Integer);
    /// <summary>Kürzt die Zeilen auf die Höchstzahl, ein Zehntel mehr auf einmal, und zählt die
    /// weggefallenen.</summary>
    procedure Trim;
    /// <summary>Angefangene Zeilen des Stroms AStream (stdout bzw. stderr).</summary>
    function LinesOf(AStream: TAtlasConsoleStream): TAtlasOutputLines;
  public
    /// <summary>ACodePage für Ausgaben, die kein UTF-8 sind (0 = nur UTF-8); AMaxLines ab 100.</summary>
    constructor Create(ACodePage, AMaxLines: Integer);
    destructor Destroy; override;
    /// <inheritdoc/>
    function Add(AStream: TAtlasConsoleStream; const ABytes: TBytes; ACount: Integer): Integer;
    /// <inheritdoc/>
    procedure AddInput(const AText: string);
    /// <inheritdoc/>
    procedure AddNote(const AText: string);
    /// <inheritdoc/>
    procedure Finish;
    /// <inheritdoc/>
    procedure Clear;
    /// <inheritdoc/>
    function Count: Integer;
    /// <inheritdoc/>
    function Line(AIndex: Integer): TAtlasConsoleLine;
    /// <inheritdoc/>
    function PendingLines: TArray<TAtlasConsoleLine>;
    /// <inheritdoc/>
    function Text: string;
    /// <summary>Wegen AMaxLines weggefallene Zeilen.</summary>
    function GetDropped: Integer;
    /// <inheritdoc/>
    property Dropped: Integer read GetDropped;
  end;

  TAtlasConsoleImage = record
  public const
    cHeaderBytes = 4096;
  public
    /// <summary>Art nach dem Kopf einer EXE (die ersten Bytes reichen, cHeaderBytes).</summary>
    class function KindOf(const AHeader: TBytes): TAtlasImageKind; static;
    /// <summary>Art der Datei AFileName; Unknown, wenn sie fehlt oder kein PE ist.</summary>
    class function KindOfFile(const AFileName: string): TAtlasImageKind; static;
  end;

  TAtlasConsoleLaunch = record
  public
    /// <summary>Ob Atlas das Programm selbst mit umgeleiteter Konsole startet oder die IDE: nur lokale
    /// Konsolenprogramme bei eingeschalteter Einstellung.</summary>
    class function Choose(const AFacts: TAtlasConsoleLaunchFacts): TAtlasConsoleLaunchChoice; static;
    /// <summary>Plattform, deren Programme Atlas selbst starten kann (Windows auf diesem Rechner).</summary>
    class function LocalPlatform(const APlatform: string): Boolean; static;
    /// <summary>Exit-Code als Text: dezimal, ab $80000000 (NTSTATUS, etwa Zugriffsverletzung) auch hexadezimal.
    /// </summary>
    class function ExitCodeText(ACode: Cardinal): string; static;
  end;

  /// <summary>Farben der Zeilen, lesbar auf hellem und dunklem Hintergrund.</summary>
  TAtlasConsoleColors = record
  public
    /// <summary>Farbe für AStream auf ABackground; ADefault ist die Schrift der Liste (Ausgabe).</summary>
    class function ForStream(AStream: TAtlasConsoleStream; ABackground, ADefault: TAtlasColor): TAtlasColor; static;
  end;

  TAtlasConsoleAttach = record
  public
    /// <summary>Nächster Schritt beim Anhängen an die Konsole: Prozess weg, warten oder anhängen.</summary>
    class function Next(const AFacts: TAtlasConsoleAttachFacts): TAtlasConsoleAttachStep; static;
  end;

implementation

uses
  System.Classes;

const
  cMinLines = 100;
  cDosMagic = $5A4D;
  cPeOffsetAt = $3C;
  cPeMagic = $00004550;
  cOptionalHeaderOffset = 24;
  cSubsystemOffset = 68;
  cSubsystemGui = 2;
  cSubsystemConsole = 3;
  cFirstNtStatus = Cardinal($80000000);
  cHexDigits = 8;
  // Farben je Strom auf dunklem und hellem Grund ($00BBGGRR).
  cErrorOnDark: TAtlasColor = $007878FF;
  cErrorOnLight: TAtlasColor = $000000BE;
  cInputOnDark: TAtlasColor = $00FFB478;
  cInputOnLight: TAtlasColor = $00BE5000;

{ TAtlasConsoleBuffer }

constructor TAtlasConsoleBuffer.Create(ACodePage, AMaxLines: Integer);
begin
  inherited Create;
  FCodePage := ACodePage;
  FMaxLines := AMaxLines;
  if FMaxLines < cMinLines then
  begin
    FMaxLines := cMinLines;
  end;
  FOutput := TAtlasOutputLines.Create(FCodePage);
  FError := TAtlasOutputLines.Create(FCodePage);
  FLines := TList<TAtlasConsoleLine>.Create;
end;

destructor TAtlasConsoleBuffer.Destroy;
begin
  FLines.Free;
  FError.Free;
  FOutput.Free;
  inherited Destroy;
end;

function TAtlasConsoleBuffer.LinesOf(AStream: TAtlasConsoleStream): TAtlasOutputLines;
begin
  Result := FOutput;
  if AStream = TAtlasConsoleStream.Error then
  begin
    Result := FError;
  end;
end;

procedure TAtlasConsoleBuffer.Append(AStream: TAtlasConsoleStream; const AText: string; APromptLength: Integer);
var
  mLine: TAtlasConsoleLine;
begin
  mLine := Default(TAtlasConsoleLine);
  mLine.Text := AText;
  mLine.Stream := AStream;
  mLine.PromptLength := APromptLength;
  FLines.Add(mLine);
end;

procedure TAtlasConsoleBuffer.Trim;
var
  mExcess: Integer;
begin
  if FLines.Count <= FMaxLines then
  begin
    Exit;
  end;
  // Ein Zehntel mehr als nötig auf einmal: Löschen am Anfang verschiebt die ganze Liste.
  mExcess := FLines.Count - FMaxLines + FMaxLines div 10;
  if mExcess > FLines.Count then
  begin
    mExcess := FLines.Count;
  end;
  FLines.DeleteRange(0, mExcess);
  Inc(FDropped, mExcess);
end;

function TAtlasConsoleBuffer.Add(AStream: TAtlasConsoleStream; const ABytes: TBytes; ACount: Integer): Integer;
var
  mText: string;
begin
  Result := 0;
  if not (AStream in [TAtlasConsoleStream.Output, TAtlasConsoleStream.Error]) then
  begin
    Exit;
  end;
  for mText in LinesOf(AStream).Feed(ABytes, ACount) do
  begin
    Append(AStream, mText, 0);
    Inc(Result);
  end;
  Trim;
end;

procedure TAtlasConsoleBuffer.AddInput(const AText: string);
var
  mPrompt: string;
begin
  // Die Frage steht in stdout; eine Konsole zeigt die Eingabe dahinter auf derselben Zeile.
  mPrompt := FOutput.TakePending;
  Append(TAtlasConsoleStream.Input, mPrompt + AText, Length(mPrompt));
  Trim;
end;

procedure TAtlasConsoleBuffer.AddNote(const AText: string);
begin
  Append(TAtlasConsoleStream.Note, AText, 0);
  Trim;
end;

procedure TAtlasConsoleBuffer.Finish;
var
  mText: string;
begin
  for mText in FOutput.Flush do
  begin
    Append(TAtlasConsoleStream.Output, mText, 0);
  end;
  for mText in FError.Flush do
  begin
    Append(TAtlasConsoleStream.Error, mText, 0);
  end;
  Trim;
end;

procedure TAtlasConsoleBuffer.Clear;
begin
  FLines.Clear;
  FDropped := 0;
  // Angefangene Zeilen gehören zum gelöschten Stand.
  FOutput.TakePending;
  FError.TakePending;
end;

function TAtlasConsoleBuffer.Count: Integer;
begin
  Result := FLines.Count;
end;

function TAtlasConsoleBuffer.Line(AIndex: Integer): TAtlasConsoleLine;
begin
  Result := FLines[AIndex];
end;

function TAtlasConsoleBuffer.PendingLines: TArray<TAtlasConsoleLine>;
var
  mLine: TAtlasConsoleLine;
  mStream: TAtlasConsoleStream;
  mCount: Integer;
begin
  Result := nil;
  // Höchstens eine offene Zeile je Strom.
  SetLength(Result, Ord(High(TAtlasConsoleStream)) + 1);
  mCount := 0;
  for mStream in [TAtlasConsoleStream.Output, TAtlasConsoleStream.Error] do
  begin
    mLine := Default(TAtlasConsoleLine);
    mLine.Text := LinesOf(mStream).Pending;
    mLine.Stream := mStream;
    if mLine.Text <> '' then
    begin
      Result[mCount] := mLine;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

function TAtlasConsoleBuffer.GetDropped: Integer;
begin
  Result := FDropped;
end;

function TAtlasConsoleBuffer.Text: string;
var
  mBuilder: TStringBuilder;
  mLine: TAtlasConsoleLine;
begin
  mBuilder := TStringBuilder.Create;
  try
    for mLine in FLines do
    begin
      mBuilder.Append(mLine.Text).Append(sLineBreak);
    end;
    for mLine in PendingLines do
    begin
      mBuilder.Append(mLine.Text).Append(sLineBreak);
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

{ TAtlasConsoleImage }

// PE-Köpfe sind little-endian wie Win32 und Win64.
function ReadWord(const ABytes: TBytes; AOffset: Integer): Cardinal;
var
  mValue: Word;
begin
  mValue := 0;
  Move(ABytes[AOffset], mValue, SizeOf(mValue));
  Result := mValue;
end;

function ReadLong(const ABytes: TBytes; AOffset: Integer): Cardinal;
begin
  Result := 0;
  Move(ABytes[AOffset], Result, SizeOf(Result));
end;

class function TAtlasConsoleImage.KindOf(const AHeader: TBytes): TAtlasImageKind;
var
  mPe: Int64;
  mSubsystemAt: Int64;
begin
  Result := TAtlasImageKind.Unknown;
  if (Length(AHeader) < cPeOffsetAt + SizeOf(Cardinal)) or (ReadWord(AHeader, 0) <> cDosMagic) then
  begin
    Exit;
  end;
  mPe := ReadLong(AHeader, cPeOffsetAt);
  // Das Subsystem steht im optionalen Kopf an derselben Stelle für PE32 (Win32) und PE32+ (Win64).
  mSubsystemAt := mPe + cOptionalHeaderOffset + cSubsystemOffset;
  if (mSubsystemAt + 2 > Length(AHeader)) or (ReadLong(AHeader, Integer(mPe)) <> cPeMagic) then
  begin
    Exit;
  end;
  case ReadWord(AHeader, Integer(mSubsystemAt)) of
    cSubsystemConsole:
      Result := TAtlasImageKind.Console;
    cSubsystemGui:
      Result := TAtlasImageKind.Gui;
  end;
end;

class function TAtlasConsoleImage.KindOfFile(const AFileName: string): TAtlasImageKind;
var
  mStream: TFileStream;
  mHeader: TBytes;
  mRead: Integer;
begin
  Result := TAtlasImageKind.Unknown;
  if (AFileName = '') or not FileExists(AFileName) then
  begin
    Exit;
  end;
  try
    mStream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
    try
      SetLength(mHeader, cHeaderBytes);
      mRead := mStream.Read(mHeader[0], cHeaderBytes);
      SetLength(mHeader, mRead);
    finally
      mStream.Free;
    end;
  except
    // Gesperrt oder nicht lesbar: Die IDE startet wie immer.
    on EFOpenError do
      Exit;
  end;
  Result := KindOf(mHeader);
end;

{ TAtlasConsoleLaunch }

class function TAtlasConsoleLaunch.LocalPlatform(const APlatform: string): Boolean;
begin
  // Win64x ist die Win64-Plattform mit Clang (Delphi 12.2 und neuer).
  Result := SameText(APlatform, 'Win32') or SameText(APlatform, 'Win64') or SameText(APlatform, 'Win64x');
end;

class function TAtlasConsoleLaunch.Choose(const AFacts: TAtlasConsoleLaunchFacts): TAtlasConsoleLaunchChoice;
begin
  Result := TAtlasConsoleLaunchChoice.Ide;
  if not AFacts.Enabled or (AFacts.Kind <> TAtlasImageKind.Console) or not LocalPlatform(AFacts.Platform) or
    (AFacts.Host <> '') then
  begin
    Exit;
  end;
  Result := TAtlasConsoleLaunchChoice.Capture;
  if AFacts.Busy then
  begin
    Result := TAtlasConsoleLaunchChoice.Busy;
  end;
end;

class function TAtlasConsoleLaunch.ExitCodeText(ACode: Cardinal): string;
begin
  Result := IntToStr(Integer(ACode));
  if ACode >= cFirstNtStatus then
  begin
    Result := Result + ' ($' + IntToHex(ACode, cHexDigits) + ')';
  end;
end;

{ TAtlasConsoleColors }

class function TAtlasConsoleColors.ForStream(AStream: TAtlasConsoleStream;
  ABackground, ADefault: TAtlasColor): TAtlasColor;
const
  cNoteAlpha = 0.55;
var
  mDark: Boolean;
begin
  mDark := TAtlasColorMath.IsDark(ABackground);
  case AStream of
    TAtlasConsoleStream.Error:
      if mDark then
      begin
        Result := cErrorOnDark;
      end
      else
      begin
        Result := cErrorOnLight;
      end;
    TAtlasConsoleStream.Input:
      if mDark then
      begin
        Result := cInputOnDark;
      end
      else
      begin
        Result := cInputOnLight;
      end;
    TAtlasConsoleStream.Note:
      Result := TAtlasColorMath.Mix(ADefault, ABackground, cNoteAlpha);
  else
    Result := ADefault;
  end;
end;

{ TAtlasConsoleAttach }

class function TAtlasConsoleAttach.Next(const AFacts: TAtlasConsoleAttachFacts): TAtlasConsoleAttachStep;
begin
  if not AFacts.Alive then
  begin
    Exit(TAtlasConsoleAttachStep.Gone);
  end;
  if AFacts.IdeReady then
  begin
    Exit(TAtlasConsoleAttachStep.Resume);
  end;
  Result := TAtlasConsoleAttachStep.Wait;
  if AFacts.ElapsedMs >= AFacts.TimeoutMs then
  begin
    Result := TAtlasConsoleAttachStep.ResumeLate;
  end;
end;

end.
