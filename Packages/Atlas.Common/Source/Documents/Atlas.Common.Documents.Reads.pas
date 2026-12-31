/// <summary>Lesen einer Datei über einen hereingereichten Leser, mit leerem Text statt eines Fehlers.</summary>
unit Atlas.Common.Documents.Reads;

interface

uses
  Atlas.Common.Documents.Contract;

type
  /// <summary>Liest über einen TDocumentReadText.</summary>
  TDocumentReads = class abstract
  public
    /// <summary>Text von AFileName über AReadText; '' wenn sie nicht lesbar ist.</summary>
    class function TextOrEmpty(const AReadText: TDocumentReadText; const AFileName: string): string; static;
  end;

implementation

{ TDocumentReads }

class function TDocumentReads.TextOrEmpty(const AReadText: TDocumentReadText; const AFileName: string): string;
begin
  if not AReadText(AFileName, Result) then
  begin
    Result := '';
  end;
end;

end.
