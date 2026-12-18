unit Atlas.Common.Findings.Corpus.TestSupport;

// Gemeinsame Hilfen der Tests des Korpuslaufs (#3857).

interface

uses
  Atlas.Common.Findings.Corpus;

/// <summary>Befund eines Korpuslaufs mit Projekt, Datei, Regel und Zeile.</summary>
function CorpusFinding(const AProject, AFile, ARule: string; ALine: Integer): TCorpusFinding;

implementation

function CorpusFinding(const AProject, AFile, ARule: string; ALine: Integer): TCorpusFinding;
begin
  Result.Project := AProject;
  Result.FileName := AFile;
  Result.RuleId := ARule;
  Result.Line := ALine;
end;

end.
