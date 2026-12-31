/// <summary>Jetziger Zustand einer Datei für den Vergleich mit einem Stand: Puffer, sonst Platte.</summary>
/// <remarks>
/// #4005: Der Aufrufer liefert die Texte der Puffer aus dem Hauptthread mit; alles andere hier läuft im Hintergrund.
/// Look fragt nur Schreibzeit und Größe ab, erst Read liest den Inhalt.</remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Internals.Current;

interface

uses
  System.SysUtils,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store,
  Atlas.IDE.VersionControl.LocalHistory.Internals.Capture;

type
  /// <summary>Zustand einer Datei.</summary>
  TAtlasLocalHistoryCurrent = record
  private
    FFileName: string;
    /// <summary>Text des Puffers.</summary>
    FText: string;
  public
    /// <summary>Es gibt die Datei im Puffer oder auf der Platte.</summary>
    Exists: Boolean;
    /// <summary>Ihr Text steht in einem Puffer.</summary>
    Buffered: Boolean;
    /// <summary>Schreibzeit und Größe auf der Platte.</summary>
    Stamp: TAtlasLocalHistoryStamp;
    /// <summary>Kennzeichen des Inhalts, nie leer.</summary>
    Key: string;
    /// <summary>Zustand der Datei AFileName; ABuffers sind die Puffer, die vor der Platte gelten.</summary>
    class function Look(const AFileName: string;
      const ABuffers: TArray<TAtlasLocalHistoryBuffer>): TAtlasLocalHistoryCurrent; static;
    /// <summary>Hat die Datei auf der Platte den Inhalt mit dem Hash AHash? Ein Puffer zählt nicht.</summary>
    function HasHash(const AHash: string): Boolean;
    /// <summary>Ist der Inhalt größer, als der Verlauf festhält? Bei einem Puffer zählt sein Text als UTF-8.</summary>
    function IsTooLarge: Boolean;
    /// <summary>Text und Kodierung; mit Error, wenn beides nicht lesbar ist. Für einen Puffer ohne Kodierung.
    /// </summary>
    function Read: TAtlasLocalHistoryContent;
  end;

implementation

uses
  Atlas.Text.Hashes,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Files.EncodingDefault,
  Atlas.Plugin.Files.TextFile,
  Atlas.IDE.VersionControl.LocalHistory.Internals.Filter;

const
  /// <summary>Kennzeichen einer Datei, die es nicht gibt; die anderen beginnen mit einem Buchstaben.</summary>
  cNoFile = '-';
  cBufferKey = 'p';
  cDiskKey = 'd%.0f/%d';

{ TAtlasLocalHistoryCurrent }

class function TAtlasLocalHistoryCurrent.Look(const AFileName: string;
  const ABuffers: TArray<TAtlasLocalHistoryBuffer>): TAtlasLocalHistoryCurrent;
var
  mBuffer: TAtlasLocalHistoryBuffer;
begin
  Result := Default(TAtlasLocalHistoryCurrent);
  Result.FFileName := AFileName;
  Result.Stamp := TAtlasLocalHistoryStamp.Look(AFileName);
  for mBuffer in ABuffers do
  begin
    if TPathKeys.Same(mBuffer.FileName, AFileName) then
    begin
      Result.Buffered := True;
      Result.FText := mBuffer.Text;
    end;
  end;
  Result.Exists := Result.Buffered or Result.Stamp.Exists;
  if Result.Buffered then
  begin
    Result.Key := cBufferKey + TTextHashes.Sha256(TEncoding.Unicode.GetBytes(Result.FText));
  end
  else if Result.Exists then
  begin
    Result.Key := Format(cDiskKey, [Result.Stamp.WriteUtc * MSecsPerDay, Result.Stamp.Size],
      TFormatSettings.Invariant);
  end
  else
  begin
    Result.Key := cNoFile;
  end;
end;

function TAtlasLocalHistoryCurrent.HasHash(const AHash: string): Boolean;
var
  mBytes: TBytes;
begin
  Result := not Buffered and Stamp.Exists and TAtlasTextFile.TryReadAllBytes(FFileName, mBytes) and
    (TTextHashes.Sha256(mBytes) = AHash);
end;

function TAtlasLocalHistoryCurrent.IsTooLarge: Boolean;
var
  mBytes: Int64;
begin
  mBytes := Stamp.Size;
  if Buffered then
  begin
    mBytes := TEncoding.UTF8.GetByteCount(FText);
  end;
  Result := mBytes > TAtlasLocalHistoryFilter.cMaxFileBytes;
end;

function TAtlasLocalHistoryCurrent.Read: TAtlasLocalHistoryContent;
begin
  Result := Default(TAtlasLocalHistoryContent);
  if Buffered then
  begin
    Result.Decoded.Text := FText;
  end
  else if Exists then
  begin
    try
      Result.Decoded := TAtlasTextFile.Load(FFileName, TAtlasEncodingDefault.CodePageFor(FFileName));
    except
      on E: Exception do
      begin
        // Gesperrt, eben gelöscht, binäres Formular oder kein gültiger Text: Die Datei bleibt, wie sie ist.
        Result.Error := E.Message;
      end;
    end;
  end;
end;

end.
