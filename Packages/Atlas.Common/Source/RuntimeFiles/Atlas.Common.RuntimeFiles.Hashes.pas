/// <summary>SHA-256 von Dateien als 64 kleine Hexziffern für die Stückliste (#573, #3613).</summary>
/// <remarks>
/// SHA-256 von Dateien als 64 kleine Hexziffern (#573, #3613): der Hash, den die Stückliste je Laufzeitdatei und
/// für die exe nennt. Gelesen wird in Blöcken, damit auch große DLLs nicht ganz im Speicher liegen; für Bytes im
/// Speicher gibt es TTextHashes.</remarks>
unit Atlas.Common.RuntimeFiles.Hashes;

interface

type
  TRuntimeHashes = class
  public
    /// <summary>SHA-256 des Dateiinhalts; '' bei einer Datei, die sich nicht lesen lässt.</summary>
    class function Sha256OfFile(const AFileName: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Hash;

const
  cBlockSize = 65536;

{ TRuntimeHashes }

class function TRuntimeHashes.Sha256OfFile(const AFileName: string): string;
var
  mStream: TFileStream;
  mBlock: TBytes;
  mRead: Integer;
  mHash: THashSHA2;
begin
  Result := '';
  try
    mStream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
  except
    on EFOpenError do
    begin
      Exit;
    end;
  end;
  try
    mHash := THashSHA2.Create(THashSHA2.TSHA2Version.SHA256);
    SetLength(mBlock, cBlockSize);
    repeat
      mRead := mStream.Read(mBlock[0], cBlockSize);
      if mRead > 0 then
      begin
        mHash.Update(mBlock, mRead);
      end;
    until mRead <= 0;
    Result := LowerCase(mHash.HashAsString);
  finally
    mStream.Free;
  end;
end;

end.
