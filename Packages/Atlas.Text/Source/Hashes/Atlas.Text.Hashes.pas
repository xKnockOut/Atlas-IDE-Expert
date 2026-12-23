/// <summary>SHA-256 von Bytes als 64 kleine Hexziffern.</summary>
/// <remarks>
/// Gemeinsam für Server und Plugin (#4005): Der lokale Verlauf benennt seine Inhalte danach.</remarks>
unit Atlas.Text.Hashes;

interface

uses
  System.SysUtils;

type
  TTextHashes = class
  public
    /// <summary>SHA-256 von ABytes als 64 kleine Hexziffern; auch für leere Bytes.</summary>
    class function Sha256(const ABytes: TBytes): string; static;
  end;

implementation

uses
  System.Hash;

{ TTextHashes }

class function TTextHashes.Sha256(const ABytes: TBytes): string;
var
  mHash: THashSHA2;
begin
  mHash := THashSHA2.Create(THashSHA2.TSHA2Version.SHA256);
  if Length(ABytes) > 0 then
  begin
    mHash.Update(ABytes);
  end;
  Result := LowerCase(mHash.HashAsString);
end;

end.
