/// <summary>Prüfregeln für Bilder von Personen (#2455): welche Adressen Atlas lädt, in welcher Größe, wann das Token
/// mitgeht und welche Dateien als Bild gelten.</summary>
/// <remarks>
/// Bildadressen von Personen (#2455), ohne Netz und VCL. Die Anbieter rufen Checked beim Lesen einer Antwort; danach
/// gilt jede Adresse in TAtlasTrackerUser.Avatar als geprüft.
/// - Erlaubt sind nur https-Adressen beim eingetragenen Server; GitHub legt die Bilder auf einen eigenen Rechner
///   (avatars.githubusercontent.com), der deshalb bei github.com dazukommt.
/// - YouTrack nennt seine Bilder relativ zum Server („/hub/api/rest/avatar/…“).
/// - Alles andere wird '': Das Fenster zeigt Initialen, der fremde Rechner erfährt nichts.
/// - Das Token geht nur an den eingetragenen Server (NeedsToken).
/// - Eine Bilddatei prüft TAtlasAvatarData am Kopf, bevor sie jemand dekodiert: Wenige KB können ein riesiges Bild
///   enthalten.</remarks>
unit Atlas.IDE.Tracker.Issues.Avatars;

interface

uses
  System.SysUtils,
  System.Types;

type
  /// <summary>Regeln für Bildadressen von Personen.</summary>
  TAtlasAvatars = class
  public
    /// <summary>AUrl aus einer Antwort des Trackers AServer (dessen Adresse, auch mit Pfad), relative Adressen beim
    /// Server ergänzt; '' ohne https oder auf einem fremden Rechner.</summary>
    class function Checked(const AUrl, AServer: string): string; static;
    /// <summary>AUrl mit der gewünschten Kantenlänge ASize in Pixeln („s=“); nur beim Bildserver von GitHub, sonst
    /// unverändert.</summary>
    class function Sized(const AUrl: string; ASize: Integer): string; static;
    /// <summary>Braucht die Abfrage von AUrl das Token von AServer? Nur bei demselben Ursprung über https.</summary>
    class function NeedsToken(const AUrl, AServer: string): Boolean; static;
  end;

  /// <summary>Bilddateien von Personen, nur am Kopf geprüft; auch im Hintergrund.</summary>
  TAtlasAvatarData = class
  public const
    /// <summary>Längste erlaubte Kante in Bildpunkten.</summary>
    cMaxEdge = 4096;
  public
    /// <summary>Breite und Höhe aus dem Kopf eines PNG, JPEG oder GIF; 0 mal 0, wenn er fehlt oder unvollständig ist.
    /// </summary>
    class function EdgesOf(const AData: TBytes): TSize; static;
    /// <summary>AData beginnt wie ein PNG, JPEG oder GIF, und beide Kanten liegen zwischen 1 und cMaxEdge.</summary>
    class function IsImage(const AData: TBytes): Boolean; static;
  end;

implementation

uses
  System.Math,
  System.StrUtils,
  Atlas.IDE.Tracker.Issues.Internals.CiAddresses;

const
  cHttps = 'https://';
  /// <summary>Bildserver von github.com.</summary>
  cImageServer = 'https://avatars.githubusercontent.com';
  /// <summary>Server, deren Bilder auf cImageServer liegen: Weboberfläche und Schnittstelle.</summary>
  cGitHubServers: array[0..2] of string = ('https://github.com', 'https://www.github.com', 'https://api.github.com');
  /// <summary>Angabe der Kantenlänge beim Bildserver.</summary>
  cSizeParameter = 's=';

  /// <summary>Anfang eines PNG samt Länge und Namen des Kopfblocks (IHDR).</summary>
  cPngHead: array[0..15] of Byte = ($89, $50, $4E, $47, $0D, $0A, $1A, $0A, $00, $00, $00, $0D, $49, $48, $44, $52);
  cJpegHead: array[0..2] of Byte = ($FF, $D8, $FF);
  cGif87Head: array[0..5] of Byte = ($47, $49, $46, $38, $37, $61);
  cGif89Head: array[0..5] of Byte = ($47, $49, $46, $38, $39, $61);
  /// <summary>Wert der nächsthöheren Stelle.</summary>
  cByteBase = 256;

/// <summary>AUrl ohne Leerraum und Steuerzeichen? Ein Zeilenumbruch könnte sonst in die Anfrage gelangen.</summary>
function IsClean(const AUrl: string): Boolean;
var
  mChar: Char;
begin
  Result := True;
  for mChar in AUrl do
  begin
    Result := Result and (mChar > ' ') and (mChar <> #127);
  end;
end;

/// <summary>Beginnt AData mit AHead?</summary>
function HasHead(const AData: TBytes; const AHead: array of Byte): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(AData) >= Length(AHead);
  for mIndex := 0 to High(AHead) do
  begin
    Result := Result and (AData[mIndex] = AHead[mIndex]);
  end;
end;

/// <summary>Byte AIndex von AData; 0 hinter dem Ende.</summary>
function ByteAt(const AData: TBytes; AIndex: Integer): Integer;
begin
  Result := 0;
  if AIndex < Length(AData) then
  begin
    Result := AData[AIndex];
  end;
end;

/// <summary>Zahl aus zwei Bytes ab AIndex, das höhere zuerst.</summary>
function BigWord(const AData: TBytes; AIndex: Integer): Integer;
begin
  Result := ByteAt(AData, AIndex) * cByteBase + ByteAt(AData, AIndex + 1);
end;

/// <summary>Zahl aus zwei Bytes ab AIndex, das niedrigere zuerst.</summary>
function SmallWord(const AData: TBytes; AIndex: Integer): Integer;
begin
  Result := ByteAt(AData, AIndex) + ByteAt(AData, AIndex + 1) * cByteBase;
end;

/// <summary>Kante aus den vier Bytes ab AIndex eines PNG; mehr als 65535 wird zu MaxInt.</summary>
function PngEdge(const AData: TBytes; AIndex: Integer): Integer;
const
  cLowWord = 2;
begin
  Result := BigWord(AData, AIndex + cLowWord);
  if BigWord(AData, AIndex) > 0 then
  begin
    Result := MaxInt;
  end;
end;

/// <summary>Maße eines JPEG aus dem ersten Rahmen (SOF); 0 mal 0 ohne.</summary>
function JpegSize(const AData: TBytes): TSize;
const
  cMark = $FF;
  /// <summary>Rahmen: C0 bis CF außer C4 (Huffman-Tabelle), C8 (Erweiterung) und CC (arithmetische Tabelle).</summary>
  cFrames = [$C0..$C3, $C5..$C7, $C9..$CB, $CD..$CF];
  /// <summary>Marken ohne Länge.</summary>
  cBare = [$01, $D0..$D8];
  /// <summary>Hinter der Marke: Länge (2), Farbtiefe (1), Höhe (2), Breite (2).</summary>
  cHeight = 3;
  cWidth = 5;
var
  mPos, mMark: Integer;
begin
  Result := TSize.Create(0, 0);
  mPos := 0;
  while (mPos < Length(AData)) and (Result.cx = 0) do
  begin
    mMark := ByteAt(AData, mPos + 1);
    if (AData[mPos] <> cMark) or (mMark = cMark) then
    begin
      // Füllbytes vor einer Marke.
      Inc(mPos);
    end
    else if mMark in cFrames then
    begin
      Result := TSize.Create(BigWord(AData, mPos + 2 + cWidth), BigWord(AData, mPos + 2 + cHeight));
      mPos := Length(AData);
    end
    else
    begin
      Inc(mPos, 2);
      if not (mMark in cBare) then
      begin
        Inc(mPos, BigWord(AData, mPos));
      end;
    end;
  end;
end;

/// <summary>Maße eines GIF: die größeren aus Zeichenfläche und erstem Bild; 0 mal 0 ohne Bild.</summary>
function GifSize(const AData: TBytes): TSize;
const
  cScreen = 6;
  cFlags = 10;
  /// <summary>Hinter dem Kopf beginnt die Farbtabelle bzw. der erste Block.</summary>
  cBody = 13;
  cHasTable = $80;
  cTableBits = $07;
  cColorBytes = 3;
  cExtension = $21;
  cImage = $2C;
  /// <summary>Breite und Höhe hinter dem Anfang des Bildblocks (Marke, links, oben).</summary>
  cImageSize = 5;
var
  mPos: Integer;
begin
  Result := TSize.Create(0, 0);
  mPos := cBody;
  if ByteAt(AData, cFlags) and cHasTable <> 0 then
  begin
    Inc(mPos, cColorBytes shl ((ByteAt(AData, cFlags) and cTableBits) + 1));
  end;
  while ByteAt(AData, mPos) = cExtension do
  begin
    // Marke, Art, dann Teile mit Länge davor bis zur Länge 0.
    Inc(mPos, 2);
    while ByteAt(AData, mPos) > 0 do
    begin
      Inc(mPos, ByteAt(AData, mPos) + 1);
    end;
    Inc(mPos);
  end;
  if ByteAt(AData, mPos) = cImage then
  begin
    Result := TSize.Create(Max(SmallWord(AData, cScreen), SmallWord(AData, mPos + cImageSize)),
      Max(SmallWord(AData, cScreen + 2), SmallWord(AData, mPos + cImageSize + 2)));
  end;
end;

{ TAtlasAvatars }

class function TAtlasAvatars.Checked(const AUrl, AServer: string): string;
var
  mUrl, mOrigin, mServer: string;
begin
  Result := '';
  mServer := TAtlasCiAddresses.OriginOf(AServer);
  mUrl := TAtlasCiAddresses.Resolve(AServer, AUrl);
  mOrigin := TAtlasCiAddresses.OriginOf(mUrl);
  if not IsClean(mUrl) or not StartsStr(cHttps, mOrigin) then
  begin
    Exit;
  end;
  if (mOrigin = mServer) or ((mOrigin = cImageServer) and MatchStr(mServer, cGitHubServers)) then
  begin
    Result := mUrl;
  end;
end;

class function TAtlasAvatars.Sized(const AUrl: string; ASize: Integer): string;
var
  mQuery: Integer;
  mPart: string;
  mKept: TArray<string>;
begin
  Result := AUrl;
  if (ASize <= 0) or (TAtlasCiAddresses.OriginOf(AUrl) <> cImageServer) then
  begin
    Exit;
  end;
  mKept := nil;
  mQuery := Pos('?', AUrl);
  if mQuery > 0 then
  begin
    Result := Copy(AUrl, 1, mQuery - 1);
    for mPart in Copy(AUrl, mQuery + 1, MaxInt).Split(['&']) do
    begin
      if (mPart <> '') and not StartsStr(cSizeParameter, mPart) then
      begin
        mKept := mKept + [mPart];
      end;
    end;
  end;
  mKept := mKept + [cSizeParameter + IntToStr(ASize)];
  Result := Result + '?' + string.Join('&', mKept);
end;

class function TAtlasAvatars.NeedsToken(const AUrl, AServer: string): Boolean;
begin
  Result := TAtlasCiAddresses.MayAuthenticate(AUrl, TAtlasCiAddresses.OriginOf(AServer));
end;

{ TAtlasAvatarData }

class function TAtlasAvatarData.EdgesOf(const AData: TBytes): TSize;
const
  cEdgeBytes = 4;
begin
  Result := TSize.Create(0, 0);
  if HasHead(AData, cPngHead) then
  begin
    Result := TSize.Create(PngEdge(AData, Length(cPngHead)), PngEdge(AData, Length(cPngHead) + cEdgeBytes));
  end
  else if HasHead(AData, cJpegHead) then
  begin
    Result := JpegSize(AData);
  end
  else if HasHead(AData, cGif87Head) or HasHead(AData, cGif89Head) then
  begin
    Result := GifSize(AData);
  end;
end;

class function TAtlasAvatarData.IsImage(const AData: TBytes): Boolean;
var
  mSize: TSize;
begin
  mSize := EdgesOf(AData);
  Result := (Min(mSize.cx, mSize.cy) > 0) and (Max(mSize.cx, mSize.cy) <= cMaxEdge);
end;

end.
