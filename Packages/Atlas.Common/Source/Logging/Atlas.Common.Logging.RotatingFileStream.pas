/// <summary>Schreibstrom für Logdatei und Mitschnitt (#283) mit geteiltem Lesen, Ausweichdatei bei Belegung und
/// Rotation nach Größe; nicht threadsicher.</summary>
/// <remarks>
/// - Andere Prozesse dürfen die Datei lesen, aber nicht gleichzeitig hinein-
///   schreiben, damit sich Zeilen nicht mischen. Ist die Datei schon von einem
///   zweiten Server belegt, weicht der Strom auf "&lt;Name&gt;.&lt;Kennung&gt;.&lt;Endung&gt;"
///   aus (die Kennung ist üblicherweise die Prozess-ID).
/// - Überschreitet die Datei MaxBytes, wird sie zu "&lt;Datei&gt;.1" (ein Vorgänger,
///   ein älterer entfällt) und neu begonnen.
/// - Nicht threadsicher; der Logger serialisiert die Aufrufe.</remarks>
unit Atlas.Common.Logging.RotatingFileStream;

interface

uses
  System.SysUtils,
  System.Classes;

type
  TRotatingFileStream = class(TStream)
  public const
    cDefaultMaxBytes = 10 * 1024 * 1024;
  private
    FFileName: string;
    FMaxBytes: Int64;
    /// <summary>nil, nachdem ein Wechsel der Datei scheiterte; das nächste Schreiben öffnet sie erneut.</summary>
    FStream: TFileStream;
    /// <summary>Benennt die volle Datei in „&lt;Datei&gt;.1“ um (ein älterer Vorgänger entfällt) und beginnt eine neue;
    /// scheitert das Umbenennen, beginnt die Datei von vorn.</summary>
    procedure Rotate;
  protected
    function GetSize: Int64; override;
  public
    /// <summary>AAppend: vorhandene Datei fortschreiben, sonst neu beginnen.
    /// AFallbackTag: Kennung für den Ausweichnamen; '' = kein Ausweichen.
    /// AMaxBytes = 0 schaltet die Rotation ab.</summary>
    constructor Create(const AFileName: string; AAppend: Boolean; const AFallbackTag: string;
      AMaxBytes: Int64); overload;
    /// <summary>Wie oben mit AMaxBytes = cDefaultMaxBytes.</summary>
    constructor Create(const AFileName: string; AAppend: Boolean; const AFallbackTag: string); overload;
    destructor Destroy; override;
    /// <summary>Tatsächlich benutzte Datei (nach einem Ausweichen die mit Kennung).</summary>
    property FileName: string read FFileName;
    function Read(var Buffer; Count: Longint): Longint; override;
    function Write(const Buffer; Count: Longint): Longint; override;
    function Seek(const Offset: Int64; Origin: TSeekOrigin): Int64; override;
    /// <summary>Ausweichname: "server.log" mit Kennung 42 wird "server.42.log".</summary>
    class function FallbackName(const AFileName, ATag: string): string; static;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TRotatingFileStreamText = (LogStreamIsWriteOnly);

const
  cTexts: array[TRotatingFileStreamText] of TAtlasText = (
    (De: 'Logstrom ist nur zum Schreiben'; En: 'Log stream is write-only'));

{$SCOPEDENUMS OFF}

const
{$IFDEF MSWINDOWS}
  /// <summary>Freigabe für den Schreiber: andere lesen mit, schreiben nicht.</summary>
  cWriterShare = fmShareDenyWrite;
{$ELSE}
  /// <summary>Unter Linux sperrt fmShareDenyWrite (flock LOCK_SH) einen zweiten Schreiber nicht, erst
  /// fmShareExclusive (LOCK_EX). flock ist beratend: Leser ohne Sperre (less, tail) lesen weiter mit.</summary>
  cWriterShare = fmShareExclusive;
{$ENDIF}

function OpenFile(const AFileName: string; AAppend: Boolean): TFileStream;
begin
  if FileExists(AFileName) then
  begin
    // Erst öffnen (und damit sperren), dann leeren: fmCreate kürzt unter Linux schon vor der Sperre und nähme
    // einem zweiten Server die laufende Datei.
    Result := TFileStream.Create(AFileName, fmOpenWrite or cWriterShare);
    if AAppend then
    begin
      Result.Seek(0, soEnd);
    end
    else
    begin
      Result.Size := 0;
    end;
  end
  else
  begin
    Result := TFileStream.Create(AFileName, fmCreate or cWriterShare);
  end;
end;

{ TRotatingFileStream }

constructor TRotatingFileStream.Create(const AFileName: string; AAppend: Boolean; const AFallbackTag: string;
  AMaxBytes: Int64);
var
  mDirectory: string;
begin
  inherited Create;
  FMaxBytes := AMaxBytes;
  FFileName := AFileName;
  mDirectory := TPath.GetDirectoryName(TPath.GetFullPath(AFileName));
  if mDirectory <> '' then
  begin
    ForceDirectories(mDirectory);
  end;
  try
    FStream := OpenFile(FFileName, AAppend);
  except
    on EFOpenError do
    begin
      // Belegt, z. B. von einem zweiten Server mit derselben Logdatei.
      if AFallbackTag = '' then
      begin
        raise;
      end;
      FFileName := FallbackName(AFileName, AFallbackTag);
      FStream := OpenFile(FFileName, AAppend);
    end;
    on EFCreateError do
    begin
      if AFallbackTag = '' then
      begin
        raise;
      end;
      FFileName := FallbackName(AFileName, AFallbackTag);
      FStream := OpenFile(FFileName, AAppend);
    end;
  end;
end;

constructor TRotatingFileStream.Create(const AFileName: string; AAppend: Boolean; const AFallbackTag: string);
begin
  Create(AFileName, AAppend, AFallbackTag, cDefaultMaxBytes);
end;

destructor TRotatingFileStream.Destroy;
begin
  FStream.Free;
  inherited;
end;

function TRotatingFileStream.GetSize: Int64;
begin
  Result := 0;
  if FStream <> nil then
  begin
    Result := FStream.Size;
  end;
end;

function TRotatingFileStream.Read(var Buffer; Count: Longint): Longint;
begin
  raise EStreamError.Create(cTexts[TRotatingFileStreamText.LogStreamIsWriteOnly].Text);
end;

function TRotatingFileStream.Write(const Buffer; Count: Longint): Longint;
begin
  if FStream = nil then
  begin
    FStream := OpenFile(FFileName, True);
  end;
  if (FMaxBytes > 0) and (FStream.Size > 0) and (FStream.Size + Count > FMaxBytes) then
  begin
    Rotate;
  end;
  Result := FStream.Write(Buffer, Count);
end;

function TRotatingFileStream.Seek(const Offset: Int64; Origin: TSeekOrigin): Int64;
begin
  Result := 0;
  if FStream <> nil then
  begin
    Result := FStream.Seek(Offset, Origin);
  end;
end;

procedure TRotatingFileStream.Rotate;
var
  mPrevious: string;
begin
  mPrevious := FFileName + '.1';
  FreeAndNil(FStream);
  if FileExists(mPrevious) then
  begin
    System.SysUtils.DeleteFile(mPrevious);
  end;
  // Klappt das Umbenennen nicht, beginnt die Datei eben von vorn.
  RenameFile(FFileName, mPrevious); // lsp-ignore: inline-not-expanded -- Common ohne Winapi
  FStream := TFileStream.Create(FFileName, fmCreate or cWriterShare);
end;

class function TRotatingFileStream.FallbackName(const AFileName, ATag: string): string;
begin
  Result := ChangeFileExt(AFileName, '') + '.' + ATag + ExtractFileExt(AFileName);
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Logging.RotatingFileStream', cTexts);

end.
