/// <summary>Adapter für atlas.server.dcuCheck: .dcu- und .pas-Dateien eines Ordners und der Kopf einer .dcu auf der
/// Platte.</summary>
/// <remarks>
/// Host-Adapter für atlas.server.dcuCheck (#552): die Dateizugriffe der Prüfung auf der Platte, nämlich die .dcu- und
/// .pas-Dateien eines Ordners mit ihrem Änderungsdatum und die ersten Bytes einer Datei (Kopf der .dcu). Erzeugt nur in
/// Shell.Composition.*; kennt nur Atlas.Common.</remarks>
unit Adapters.Lsp.DcuFiles;

interface

uses
  System.SysUtils,
  Atlas.Common.Projects.DcuCheck;

type
  TLspDcuFiles = class
  public
    /// <summary>Die .dcu- und .pas-Dateien in AFolder (ohne Unterordner); leer, wenn der Ordner fehlt oder sich nicht
    /// lesen lässt.</summary>
    class function ListFolder(const AFolder: string): TArray<TDcuListing>; static;
    /// <summary>Die ersten ACount Bytes von AFileName; leer, wenn die Datei fehlt, kürzer ist oder sich nicht lesen
    /// lässt.</summary>
    class function ReadHeader(const AFileName: string; ACount: Integer): TBytes; static;
  end;

implementation

uses
  System.Classes,
  System.IOUtils;

const
  cMasks: array[0..1] of string = ('*.dcu', '*.pas');

class function TLspDcuFiles.ListFolder(const AFolder: string): TArray<TDcuListing>;
var
  mMask, mFile: string;
  mListing: TDcuListing;
begin
  Result := nil;
  try
    if not TDirectory.Exists(AFolder) then
    begin
      Exit;
    end;
    for mMask in cMasks do
    begin
      for mFile in TDirectory.GetFiles(AFolder, mMask) do
      begin
        mListing.Name := ExtractFileName(mFile);
        mListing.Stamp := TFile.GetLastWriteTime(mFile);
        Result := Result + [mListing];
      end;
    end;
  except
    // EInOutError schließt fehlende Ordner und verweigerten Zugriff ein.
    on EInOutError do
    begin
      Result := nil;
    end;
    on EArgumentException do
    begin
      Result := nil;
    end;
  end;
end;

class function TLspDcuFiles.ReadHeader(const AFileName: string; ACount: Integer): TBytes;
var
  mStream: TFileStream;
begin
  Result := nil;
  try
    mStream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
    try
      if mStream.Size >= ACount then
      begin
        SetLength(Result, ACount);
        mStream.ReadBuffer(Result[0], ACount);
      end;
    finally
      mStream.Free;
    end;
  except
    on EFOpenError do
    begin
      Result := nil;
    end;
    on EReadError do
    begin
      Result := nil;
    end;
  end;
end;

end.
