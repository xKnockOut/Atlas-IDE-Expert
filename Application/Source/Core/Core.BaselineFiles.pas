/// <summary>Dateizugriffe der Baselines: lesen mit erkannter Kodierung, atomar schreiben, defekte
/// beiseitelegen.</summary>
unit Core.BaselineFiles;

interface

uses
  Atlas.Common.Index.Contract;

type
  /// <summary>Dateizugriffe der Baselines (#97, #530); volle Pfade.</summary>
  TCoreBaselineFiles = record
    /// <summary>Gibt es AFileName?</summary>
    class function Exists(const AFileName: string): Boolean; static;
    /// <summary>Text von AFileName mit erkannter Kodierung; False und '', wenn die Datei fehlt.</summary>
    class function Read(const AFileName: string; out AText: string): Boolean; static;
    /// <summary>Ersetzt AFileName über ADisk in einem Schritt durch AText; löst EInOutError aus, wenn es nicht
    /// geht.</summary>
    class procedure Write(const ADisk: IIndexFileSystem; const AFileName, AText: string); static;
    /// <summary>Benennt AFileName in ATarget (AFileName + '.defekt') um; False, wenn es nicht ging.</summary>
    class function SetAside(const AFileName: string; out ATarget: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Documents.AtomicFile,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  TBaselineFileText = (NotWritten);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TBaselineFileText] of TAtlasText = (
    (De: '%s nicht geschrieben (%s)'; En: '%s not written (%s)'));

{ TCoreBaselineFiles }

class function TCoreBaselineFiles.Exists(const AFileName: string): Boolean;
begin
  Result := TFile.Exists(AFileName);
end;

class function TCoreBaselineFiles.Read(const AFileName: string; out AText: string): Boolean;
var
  mFileFormat: TFileFormat;
begin
  Result := TFile.Exists(AFileName);
  if Result then
  begin
    AText := TFileEncoding.LoadFromFile(AFileName, nil, mFileFormat);
  end
  else
  begin
    AText := '';
  end;
end;

class procedure TCoreBaselineFiles.Write(const ADisk: IIndexFileSystem; const AFileName, AText: string);
var
  mError: string;
begin
  // Atomar wie der Index-Cache: Der Arbeitsbereich liest die Datei nach dem Zeitstempel und sah
  // mit TFile.WriteAllText womöglich einen halben Stand; ein Abbruch hinterließ eine kaputte Baseline.
  // UTF-8 ohne BOM wie bisher.
  if not ADisk.WriteBytes(AFileName, TEncoding.UTF8.GetBytes(AText), mError) then
  begin
    raise EInOutError.Create(cTexts[TBaselineFileText.NotWritten].Fmt([AFileName, mError]));
  end;
end;

class function TCoreBaselineFiles.SetAside(const AFileName: string; out ATarget: string): Boolean;
begin
  ATarget := AFileName + '.defekt';
  // Eine ältere beiseitegelegte Datei wird in einem Schritt ersetzt: Die jüngere hat den neueren Stand.
  Result := TAtomicFile.Replace(AFileName, ATarget);
end;

initialization
  TAtlasTextTables.Add('Core.BaselineFiles', cTexts);

end.
