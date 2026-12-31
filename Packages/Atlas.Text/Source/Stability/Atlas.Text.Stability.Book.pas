/// <summary>Stabilitätsbuch (#4016): eine Zeile JSON je Ereignis in stability.jsonl, Lesen mit Überspringen
/// beschädigter Zeilen, Aufbewahrung, Anhängen und Aufräumen der Datei.</summary>
/// <remarks>
/// Format: je Zeile ein JSON-Objekt mit t (UTC, ISO 8601), kind (crash, hang, trip, serverCrash, compilerInternal,
/// brake), atlas, delphi und je nach Art feature, detail, ms, thresholdMs, count, addressMb; Zeilenende LF. Unbekannte
/// Felder werden überlesen, Zeilen ohne gültige Zeit oder Art zählen als beschädigt.
///
/// Datenschutz (#3373): Was LineOf schreibt, enthält keine gekennzeichneten Namen, Pfade oder fremden Texte
/// (Atlas.Text.LogMarks); von einem internen Compilerfehler bleiben nur die Codes (CompilerCode).
///
/// Mehrere IDE-Instanzen: Append öffnet die Datei kurz exklusiv (TTextFiles.OpenExclusive, wartet bis 2 s) und
/// schreibt die ganze Zeile in einem Schreibvorgang; fehlt am Dateiende der Zeilenumbruch (abgebrochenes Schreiben),
/// beginnt die neue Zeile auf einer eigenen Zeile. Compact schreibt unter derselben Sperre nur, wenn sich etwas
/// ändert (alte oder beschädigte Zeilen). Atlas.Common.Documents.AtomicFile steht dem Plugin nicht zur Verfügung;
/// bricht Compact mitten im Schreiben ab, überspringt das nächste Lesen die halbe Zeile.</remarks>
unit Atlas.Text.Stability.Book;

interface

uses
  Atlas.Text.Stability.Contract,
  Atlas.Text.TestSeam;

type
  TStabilityBook = class
  public const
    /// <summary>Name der Datei unter %LOCALAPPDATA%\Atlas.</summary>
    cFileName = 'stability.jsonl';
  public
    /// <summary>%LOCALAPPDATA%\Atlas\stability.jsonl: Alle IDEs des Benutzers schreiben in dasselbe Buch.</summary>
    class function DefaultFile: string; static;
    /// <summary>AEvent als eine Zeile JSON ohne Zeilenumbruch, ohne gekennzeichnete Namen und Pfade; bei einem
    /// Compilerfehler nur die Codes.</summary>
    class function LineOf(const AEvent: TStabilityEvent): string; static;
    /// <summary>Liest eine Zeile; False bei ungültigem JSON, unbekannter Art oder fehlender Zeit.</summary>
    class function TryParseLine(const ALine: string; out AEvent: TStabilityEvent): Boolean; static;
    /// <summary>Alle gültigen Zeilen von AText; beschädigte zählen in Skipped.</summary>
    class function Parse(const AText: string): TStabilityRead; static;
    /// <summary>Die gültigen Zeilen von AText, die jünger als ADays Tage vor ANowUtc sind, unverändert und je mit LF;
    /// für das Aufräumen und das Diagnosepaket (letzte 30 Tage).</summary>
    class function Recent(const AText: string; ANowUtc: TDateTime; ADays: Integer): string; static;
    /// <summary>Codes eines internen Compilerfehlers aus AMessage (z. B. „F2084 URW1147“); '' ohne Code.</summary>
    /// <remarks>Ein Code zählt nur am Textanfang und hinter „:“ oder „]“. Unit- und Projektnamen, die wie ein Code
    /// aussehen (U1234.pas, FRM0815), kommen so nicht ins Buch.</remarks>
    class function CompilerCode(const AMessage: string): string; static;
    /// <summary>Hängt AEvent als eine Zeile an AFileName an (Ordner wird angelegt). False mit Grund in AError, wenn
    /// die Datei nicht zu öffnen oder zu schreiben war.</summary>
    class function Append(const AFileName: string; const AEvent: TStabilityEvent; out AError: string): Boolean;
      static;
    /// <summary>Inhalt von AFileName in AText; wartet wie Append, solange eine andere IDE schreibt. False mit Grund in
    /// AError, wenn die Datei nicht zu lesen war; noch keine Datei ist kein Fehler (AText leer).</summary>
    /// <remarks>Eine Zeile mit ungültigem UTF-8 (abgerissenes Zeichen) steht als beschädigte Zeile im Ergebnis; die
    /// übrigen bleiben lesbar.</remarks>
    class function ReadText(const AFileName: string; out AText, AError: string): Boolean; static;
    /// <summary>Wie ReadText für den Hauptthread: liest neben anderen Lesern mit und wartet auf einen Schreiber
    /// höchstens 0,1 s.</summary>
    /// <remarks>Ein anderer Schreiber kann die letzte Zeile gerade erst halb geschrieben haben; Parse und Recent
    /// überspringen sie.</remarks>
    class function PeekText(const AFileName: string; out AText, AError: string): Boolean; static;
    /// <summary>Entfernt alle Ereignisse; wartet wie Append. False mit Grund in AError, wenn die Datei nicht zu
    /// schreiben war; noch keine Datei ist kein Fehler.</summary>
    class function Clear(const AFileName: string; out AError: string): Boolean; static;
    /// <summary>Liest AFileName (für Tests); fehlt die Datei oder ist sie nicht lesbar, ist das Ergebnis
    /// leer.</summary>
    [TestSeam]
    class function Load(const AFileName: string): TStabilityRead; static;
    /// <summary>Entfernt Ereignisse, die älter als ADays Tage sind, und beschädigte Zeilen. True, wenn die Datei
    /// neu geschrieben wurde.</summary>
    class function Compact(const AFileName: string; ANowUtc: TDateTime; ADays: Integer): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  Atlas.Text.AppData,
  Atlas.Text.Encoding,
  Atlas.Text.Json,
  Atlas.Text.Files,
  Atlas.Text.LogMarks;

const
  cKindNames: array[TStabilityKind] of string = ('crash', 'hang', 'trip', 'serverCrash', 'compilerInternal',
    'brake');
  cTime = 't';
  cKind = 'kind';
  cAtlas = 'atlas';
  cDelphi = 'delphi';
  cFeature = 'feature';
  cDetail = 'detail';
  cDuration = 'ms';
  cThreshold = 'thresholdMs';
  cCount = 'count';
  cAddress = 'addressMb';
  cLineFeed = #10;
  // Steht für eine Zeile mit ungültigem UTF-8; kein JSON, zählt also als beschädigt.
  cDamagedLine = '?';
  cWaitMs = 2000;
  cStepMs = 20;
  // Ein Schreibvorgang dauert wenige Millisekunden.
  cPeekWaitMs = 100;
  cMaxCodes = 3;
  // Platz für so viele Ereignisse beim ersten Vergrößern der Liste.
  cFirstCapacity = 64;
  cMaxLetters = 4;
  cMinDigits = 3;
  cMaxDigits = 5;
  cLockedError = 'the stability book is locked by another process';

/// <summary>AText ohne gekennzeichnete Werte (Namen, Pfade, fremde Texte), Leerraum zusammengefasst.</summary>
function Clean(const AText: string): string;
begin
  Result := TLogMarks.Resolve(AText,
    function(AKind: TLogMarkKind; const AValue: string): string
    begin
      Result := '';
    end);
  while Result.Contains('  ') do
  begin
    Result := Result.Replace('  ', ' ');
  end;
  Result := Trim(Result);
end;

/// <summary>Art zum Namen AName aus der Zeile; False bei unbekanntem Namen.</summary>
function TryKindOf(const AName: string; out AKind: TStabilityKind): Boolean;
var
  mKind: TStabilityKind;
begin
  for mKind := Low(TStabilityKind) to High(TStabilityKind) do
  begin
    if cKindNames[mKind] = AName then
    begin
      AKind := mKind;
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Ein Wort aus 1 bis 4 Großbuchstaben und 3 bis 5 Ziffern (F2084, URW1147, C1234).</summary>
function IsCode(const AWord: string): Boolean;
var
  mIndex, mLetters: Integer;
begin
  mLetters := 0;
  while (mLetters < Length(AWord)) and CharInSet(AWord[mLetters + 1], ['A'..'Z']) do
  begin
    Inc(mLetters);
  end;
  Result := (mLetters >= 1) and (mLetters <= cMaxLetters) and (Length(AWord) - mLetters >= cMinDigits) and
    (Length(AWord) - mLetters <= cMaxDigits);
  for mIndex := mLetters + 1 to Length(AWord) do
  begin
    Result := Result and CharInSet(AWord[mIndex], ['0'..'9']);
  end;
end;

/// <summary>Zahl AValue unter AName; 0 bleibt weg, damit die Zeile kurz bleibt.</summary>
procedure AddNumber(AObject: TJSONObject; const AName: string; AValue: Int64);
begin
  if AValue <> 0 then
  begin
    TJsonBuild.AddNumber(AObject, AName, AValue);
  end;
end;

/// <summary>Text AValue unter AName; '' bleibt weg.</summary>
procedure AddText(AObject: TJSONObject; const AName, AValue: string);
begin
  if AValue <> '' then
  begin
    TJsonBuild.AddText(AObject, AName, AValue);
  end;
end;

/// <summary>Ursache, wie sie ins Buch kommt: ohne gekennzeichnete Werte, beim Compilerfehler nur die Codes.</summary>
function DetailOf(const AEvent: TStabilityEvent): string;
begin
  if AEvent.Kind = TStabilityKind.CompilerInternal then
  begin
    Result := TStabilityBook.CompilerCode(Clean(AEvent.Detail));
  end
  else
  begin
    Result := Clean(AEvent.Detail);
  end;
end;

/// <summary>Fehlt am Ende von AStream der Zeilenumbruch? Das ist so, wenn ein Schreiben abgebrochen ist; nach einem
/// Stromausfall endet die Datei oft auf Nullbytes. Eine leere Datei braucht keinen.</summary>
function LacksLineFeed(AStream: TStream): Boolean;
var
  mLast: Byte;
begin
  Result := AStream.Size > 0;
  if Result then
  begin
    AStream.Position := AStream.Size - 1;
    AStream.ReadBuffer(mLast, 1);
    Result := mLast <> Ord(cLineFeed);
  end;
end;

/// <summary>Schreibt AText als UTF-8 in einem Schreibvorgang: mit AReplace statt des bisherigen Inhalts, sonst ans
/// Ende.</summary>
procedure Store(AStream: TStream; const AText: string; AReplace: Boolean);
var
  mBytes: TBytes;
begin
  if AReplace then
  begin
    AStream.Size := 0;
  end;
  AStream.Position := AStream.Size;
  mBytes := TEncoding.UTF8.GetBytes(AText);
  if Length(mBytes) > 0 then
  begin
    AStream.WriteBuffer(mBytes[0], Length(mBytes));
  end;
end;

/// <summary>ABytes als UTF-8. Eine Zeile mit einer ungültigen Folge wird zu cDamagedLine: Delphis TEncoding.UTF8 wirft
/// sonst für den ganzen Text, und ein einziges abgerissenes Zeichen machte das Buch unlesbar.</summary>
function LinesOf(const ABytes: TBytes): string;
var
  mBuilder: TStringBuilder;
  mStart, mIndex: Integer;
  mLine: TBytes;
begin
  if TTextEncodingProbe.IsValidUtf8(ABytes, 0) then
  begin
    Exit(TTextEncodingProbe.DecodeUtf8(ABytes));
  end;
  mBuilder := TStringBuilder.Create;
  try
    mStart := 0;
    for mIndex := 0 to High(ABytes) do
    begin
      if (ABytes[mIndex] = Ord(cLineFeed)) or (mIndex = High(ABytes)) then
      begin
        mLine := Copy(ABytes, mStart, mIndex - mStart + 1);
        if TTextEncodingProbe.IsValidUtf8(mLine, 0) then
        begin
          mBuilder.Append(TTextEncodingProbe.DecodeUtf8(mLine));
        end
        else
        begin
          mBuilder.Append(cDamagedLine).Append(cLineFeed);
        end;
        mStart := mIndex + 1;
      end;
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

/// <summary>Ganzer Inhalt von AStream (LinesOf).</summary>
function StreamText(AStream: TStream): string;
var
  mBytes: TBytes;
begin
  SetLength(mBytes, AStream.Size);
  AStream.Position := 0;
  if Length(mBytes) > 0 then
  begin
    AStream.ReadBuffer(mBytes[0], Length(mBytes));
  end;
  Result := LinesOf(mBytes);
end;

/// <summary>Führt AWork auf der allein geöffneten Datei AFileName aus; bei ACreate entsteht sie samt Ordner. Ergebnis
/// ist der Grund, wenn sie nicht zu öffnen, zu lesen oder zu schreiben war, sonst ''. Eine fehlende Datei ist ohne
/// ACreate kein Fehler, AWork läuft dann nicht.</summary>
function OnFile(const AFileName: string; ACreate: Boolean; const AWork: TProc<TStream>): string;
var
  mStream: TStream;
begin
  Result := '';
  try
    if ACreate then
    begin
      ForceDirectories(ExtractFileDir(AFileName));
    end;
    case TTextFiles.OpenExclusive(AFileName, ACreate, cWaitMs, cStepMs, mStream, Result) of
      TTextExclusiveOpen.Opened:
        try
          AWork(mStream);
        finally
          mStream.Free;
        end;
      TTextExclusiveOpen.Locked:
        Result := cLockedError;
      TTextExclusiveOpen.Missing:
        Result := '';
    end;
  except
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
      Result := E.Message;
    end;
  end;
end;

/// <summary>Liest AFileName einmal ohne Sperre; False mit Grund in AError, wenn ein anderer sie allein hält oder das
/// Lesen scheitert.</summary>
function TryPeek(const AFileName: string; out AText, AError: string): Boolean;
var
  mStream: TFileStream;
begin
  AText := '';
  AError := '';
  try
    mStream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
    try
      AText := StreamText(mStream);
    finally
      mStream.Free;
    end;
  except
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
      AError := E.Message;
    end;
  end;
  Result := AError = '';
end;

{ TStabilityBook }

class function TStabilityBook.DefaultFile: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'), cFileName);
end;

class function TStabilityBook.LineOf(const AEvent: TStabilityEvent): string;
var
  mObject: TJSONObject;
begin
  mObject := TJSONObject.Create;
  TJsonBuild.AddText(mObject, cTime, TJsonBuild.IsoTime(AEvent.TimeUtc));
  TJsonBuild.AddText(mObject, cKind, cKindNames[AEvent.Kind]);
  AddText(mObject, cAtlas, Clean(AEvent.AtlasVersion));
  AddText(mObject, cDelphi, Clean(AEvent.DelphiVersion));
  AddText(mObject, cFeature, Clean(AEvent.Feature));
  AddText(mObject, cDetail, DetailOf(AEvent));
  AddNumber(mObject, cDuration, AEvent.DurationMs);
  AddNumber(mObject, cThreshold, AEvent.ThresholdMs);
  AddNumber(mObject, cCount, AEvent.Count);
  AddNumber(mObject, cAddress, AEvent.AddressSpaceMb);
  Result := TJsonBuild.TextAndFree(mObject);
end;

class function TStabilityBook.TryParseLine(const ALine: string; out AEvent: TStabilityEvent): Boolean;
var
  mObject: TJSONObject;
begin
  AEvent := Default(TStabilityEvent);
  mObject := TJsonRead.ParseObject(ALine);
  if mObject = nil then
  begin
    Exit(False);
  end;
  try
    AEvent.TimeUtc := TJsonRead.IsoTime(mObject, cTime, True);
    Result := (AEvent.TimeUtc > 0) and TryKindOf(TJsonRead.Text(mObject, cKind), AEvent.Kind);
    AEvent.AtlasVersion := TJsonRead.Text(mObject, cAtlas);
    AEvent.DelphiVersion := TJsonRead.Text(mObject, cDelphi);
    AEvent.Feature := TJsonRead.Text(mObject, cFeature);
    AEvent.Detail := TJsonRead.Text(mObject, cDetail);
    AEvent.DurationMs := TJsonRead.Int64Or(mObject, cDuration, 0);
    AEvent.ThresholdMs := TJsonRead.IntOr(mObject, cThreshold, 0);
    AEvent.Count := TJsonRead.IntOr(mObject, cCount, 0);
    AEvent.AddressSpaceMb := TJsonRead.IntOr(mObject, cAddress, 0);
  finally
    mObject.Free;
  end;
end;

class function TStabilityBook.Parse(const AText: string): TStabilityRead;
var
  mLine: string;
  mEvent: TStabilityEvent;
  mCount: Integer;
begin
  Result := Default(TStabilityRead);
  mCount := 0;
  for mLine in AText.Split([cLineFeed]) do
  begin
    if Trim(mLine) = '' then
    begin
      Continue;
    end;
    if TryParseLine(Trim(mLine), mEvent) then
    begin
      if mCount = Length(Result.Events) then
      begin
        SetLength(Result.Events, mCount * 2 + cFirstCapacity);
      end;
      Result.Events[mCount] := mEvent;
      Inc(mCount);
    end
    else
    begin
      Inc(Result.Skipped);
    end;
  end;
  SetLength(Result.Events, mCount);
end;

class function TStabilityBook.Recent(const AText: string; ANowUtc: TDateTime; ADays: Integer): string;
var
  mBuilder: TStringBuilder;
  mLine: string;
  mEvent: TStabilityEvent;
begin
  mBuilder := TStringBuilder.Create;
  try
    for mLine in AText.Split([cLineFeed]) do
    begin
      // Die Zeile selbst, nicht LineOf(mEvent): CompilerCode nähme „F2084 URW1147“ beim zweiten Mal den zweiten Code.
      if TryParseLine(Trim(mLine), mEvent) and (mEvent.TimeUtc >= ANowUtc - ADays) then
      begin
        mBuilder.Append(Trim(mLine)).Append(cLineFeed);
      end;
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

class function TStabilityBook.CompilerCode(const AMessage: string): string;
var
  mWord, mCode: string;
  mCount: Integer;
  mExpected: Boolean;
begin
  Result := '';
  mCount := 0;
  mExpected := True;
  for mWord in AMessage.Replace(':', ': ').Replace(']', '] ').Split([' ', #9, #10, #13],
    TStringSplitOptions.ExcludeEmpty) do
  begin
    mCode := mWord.TrimRight([':', ',', ';', '.', ')', ']']);
    if mExpected and (mCount < cMaxCodes) and IsCode(mCode) and
      ((' ' + Result + ' ').IndexOf(' ' + mCode + ' ') < 0) then
    begin
      Result := Trim(Result + ' ' + mCode);
      Inc(mCount);
    end;
    mExpected := mWord.EndsWith(':') or mWord.EndsWith(']');
  end;
end;

class function TStabilityBook.Append(const AFileName: string; const AEvent: TStabilityEvent;
  out AError: string): Boolean;
var
  mLine: string;
begin
  mLine := LineOf(AEvent) + cLineFeed;
  AError := OnFile(AFileName, True,
    procedure(AStream: TStream)
    begin
      if LacksLineFeed(AStream) then
      begin
        Store(AStream, cLineFeed + mLine, False);
      end
      else
      begin
        Store(AStream, mLine, False);
      end;
    end);
  Result := AError = '';
end;

class function TStabilityBook.ReadText(const AFileName: string; out AText, AError: string): Boolean;
var
  mText: string;
begin
  mText := '';
  AError := OnFile(AFileName, False,
    procedure(AStream: TStream)
    begin
      mText := StreamText(AStream);
    end);
  AText := mText;
  Result := AError = '';
end;

class function TStabilityBook.PeekText(const AFileName: string; out AText, AError: string): Boolean;
var
  mWaited: Integer;
begin
  AText := '';
  AError := '';
  if not FileExists(AFileName) then
  begin
    Exit(True);
  end;
  mWaited := 0;
  Result := TryPeek(AFileName, AText, AError);
  while not Result and (mWaited < cPeekWaitMs) do
  begin
    Sleep(cStepMs);
    Inc(mWaited, cStepMs);
    Result := TryPeek(AFileName, AText, AError);
  end;
end;

class function TStabilityBook.Clear(const AFileName: string; out AError: string): Boolean;
begin
  AError := OnFile(AFileName, False,
    procedure(AStream: TStream)
    begin
      AStream.Size := 0;
    end);
  Result := AError = '';
end;

class function TStabilityBook.Load(const AFileName: string): TStabilityRead;
var
  mText, mError: string;
begin
  ReadText(AFileName, mText, mError);
  Result := Parse(mText);
end;

class function TStabilityBook.Compact(const AFileName: string; ANowUtc: TDateTime; ADays: Integer): Boolean;
var
  mStream: TStream;
  mError, mText, mKept: string;
begin
  Result := False;
  if not FileExists(AFileName) or
    (TTextFiles.OpenExclusive(AFileName, False, cWaitMs, cStepMs, mStream, mError) <> TTextExclusiveOpen.Opened) then
  begin
    Exit;
  end;
  try
    try
      mText := StreamText(mStream);
      mKept := Recent(mText, ANowUtc, ADays);
      if mKept <> mText then
      begin
        Store(mStream, mKept, True);
        Result := True;
      end;
    finally
      mStream.Free;
    end;
  except
    // Aufräumen nach Kräften: Ein Dateifehler lässt das Buch, wie es ist; eine halb geschriebene letzte Zeile
    // überspringt das nächste Lesen.
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
    end;
  end;
end;

end.
