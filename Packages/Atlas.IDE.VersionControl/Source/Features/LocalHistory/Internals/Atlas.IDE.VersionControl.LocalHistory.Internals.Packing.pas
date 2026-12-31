/// <summary>Inhalte des lokalen Verlaufs: Packen und geprüftes Entpacken.</summary>
/// <remarks>
/// Inhalte des lokalen Verlaufs (#4005): Der Name eines Inhalts ist sein SHA-256, die Datei ein zlib-Strom (RFC 1950).
/// Gepackt wird mit der RTL (Delphi System.ZLib, Free Pascal ZStream), entpackt mit Atlas.Text.Zip.Inflate, das unter
/// beiden Compilern gleich ist und nie eine Ausnahme auslöst. Statt der Prüfsumme des Stroms zählt der Hash: Er erkennt
/// auch einen Inhalt unter falschem Namen.</remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Internals.Packing;

interface

uses
  System.SysUtils;

type
  /// <summary>Packen und Entpacken von Inhalten.</summary>
  TAtlasLocalHistoryPacking = class
  public
    /// <summary>ABytes als zlib-Strom.</summary>
    class function Pack(const ABytes: TBytes): TBytes; static;
    /// <summary>Entpackt APacked; False und leer, wenn der Strom beschädigt ist oder sein Inhalt nicht den Hash AHash
    /// hat.</summary>
    class function TryUnpack(const APacked: TBytes; const AHash: string; out ABytes: TBytes): Boolean; static;
  end;

implementation

uses
  System.Classes,
  System.ZLib,
  Atlas.Text.Hashes,
  Atlas.Text.Zip.Inflate;

const
  /// <summary>Kopf vor und Prüfsumme hinter dem Deflate-Strom (RFC 1950).</summary>
  cHeaderBytes = 2;
  cTrailerBytes = 4;

/// <summary>Packender Strom der RTL nach ATarget, mit zlib-Kopf und üblicher Stufe. Das Freigeben schreibt den Rest und
/// die Prüfsumme.</summary>
function PackingStream(ATarget: TStream): TStream;
begin
{$IFDEF FPC}
  Result := TCompressionStream.Create(clDefault, ATarget);
{$ELSE}
  Result := TZCompressionStream.Create(ATarget);
{$ENDIF}
end;

{ TAtlasLocalHistoryPacking }

class function TAtlasLocalHistoryPacking.Pack(const ABytes: TBytes): TBytes;
var
  mTarget: TBytesStream;
  mPacker: TStream;
begin
  mTarget := TBytesStream.Create;
  try
    mPacker := PackingStream(mTarget);
    try
      if Length(ABytes) > 0 then
      begin
        mPacker.WriteBuffer(ABytes[0], Length(ABytes));
      end;
    finally
      mPacker.Free;
    end;
    Result := Copy(mTarget.Bytes, 0, Integer(mTarget.Size));
  finally
    mTarget.Free;
  end;
end;

class function TAtlasLocalHistoryPacking.TryUnpack(const APacked: TBytes; const AHash: string;
  out ABytes: TBytes): Boolean;
begin
  ABytes := nil;
  Result := (Length(APacked) > cHeaderBytes + cTrailerBytes) and TInflate.TryRun(APacked, cHeaderBytes,
    Length(APacked) - cHeaderBytes - cTrailerBytes, TInflate.cDefaultMaxSize, ABytes) and
    (TTextHashes.Sha256(ABytes) = AHash);
  if not Result then
  begin
    ABytes := nil;
  end;
end;

end.
