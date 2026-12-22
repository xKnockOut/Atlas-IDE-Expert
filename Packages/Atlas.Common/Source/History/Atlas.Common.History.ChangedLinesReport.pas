/// <summary>Antwort des Serverbefehls atlas/changedLines (#2405): geänderte Zeilen der Quelltexte gegenüber einer
/// Basis.</summary>
/// <remarks>
/// Antwort des Serverbefehls atlas/changedLines (#2405): die geänderten Zeilen der Quelltexte eines Arbeitsbereichs
/// gegenüber einer Basis. Die Unit wertet nur Text aus und schreibt die Antwort; git bzw. svn startet die Shell
/// (Core.ChangedLines). Dieselbe Basiswahl braucht die Atlas-Prüfung mit „Nur neuer Code“ (#2374), deshalb heißen die
/// Basen wie die Einstellung problems.newCode.base:
///   uncommitted   was noch nicht übertragen ist (Arbeitsverzeichnis gegen den letzten Stand)
///   branch        was seit dem Abzweig vom Hauptzweig dazukam, nicht Übertragenes eingeschlossen
///   days          was in den letzten problems.newCode.days Tagen dazukam, nicht Übertragenes eingeschlossen
/// Antwort: format, vcs, base, ref (Hauptzweig, HEAD, BASE, Commit oder Datum), substituted (die Basis gab es nicht,
/// z. B. kennt SVN keinen Abzweig; base nennt die, die galt), days (nur bei days), root, files [{uri, whole, spans
/// [[first, last], …]}]. Zeilen sind 0-basiert und einschließlich; ganz neue Dateien sind ein Bereich 0 bis MaxInt
/// (whole). Nur Quelltexte stehen darin: Dateien, zu denen ein Abdeckungsbericht Zeilen hätte.</remarks>
unit Atlas.Common.History.ChangedLinesReport;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.History.ChangedFiles;

{$SCOPEDENUMS ON}

type
  TChangedBase = (Uncommitted, Branch, Days);

  TChangedLinesAnswer = record
    /// <summary>"Git" oder "SVN".</summary>
    Vcs: string;
    /// <summary>Die Basis, die galt.</summary>
    Base: TChangedBase;
    /// <summary>Wogegen verglichen wurde: Hauptzweig, HEAD, BASE, Commit oder Datum.</summary>
    Ref: string;
    /// <summary>Die verlangte Basis gab es nicht; Base ist die, die galt.</summary>
    Substituted: Boolean;
    /// <summary>Base = Branch: Der Abzweig ist der letzte übertragene Stand selbst; der Zweig bringt nichts Eigenes
    /// mit, verglichen ist nur nicht Übertragenes (#2053).</summary>
    AtHead: Boolean;
    /// <summary>Tage bei Base = Days, sonst 0.</summary>
    Days: Integer;
    RepoRoot: string;
    /// <summary>Pfade relativ zu RepoRoot, mit "/" getrennt.</summary>
    Files: TArray<TChangedLines>;
  end;

  TChangedLinesReport = class
  public const
    cMethod = 'atlas/changedLines';
    cFormat = 1;
  public
    /// <summary>uncommitted, branch oder days.</summary>
    class function BaseName(ABase: TChangedBase): string; static;
    /// <summary>Basis zum Namen aus der Einstellung; Unbekanntes und '' ergeben den Abzweig (die Vorgabe).</summary>
    class function BaseOf(const AName: string): TChangedBase; static;
    /// <summary>Ist APath ein Quelltext (.pas, .dpr, .dpk, .inc), zu dem ein Abdeckungsbericht Zeilen kennt?</summary>
    class function IsSource(const APath: string): Boolean; static;
    /// <summary>Die Quelltexte unter AFiles, Reihenfolge und Bereiche unverändert.</summary>
    class function Sources(const AFiles: TArray<TChangedLines>): TArray<TChangedLines>; static;
    /// <summary>Antwort; der Aufrufer übernimmt das Objekt.</summary>
    class function ToJson(const AAnswer: TChangedLinesAnswer): TJSONObject; static;
  end;

implementation

uses
  Atlas.Common.Documents.Uris;

const
  cSourceExtensions: array[0..3] of string = ('.pas', '.dpr', '.dpk', '.inc');
  cBaseNames: array[TChangedBase] of string = ('uncommitted', 'branch', 'days');

{ TChangedLinesReport }

class function TChangedLinesReport.BaseName(ABase: TChangedBase): string;
begin
  Result := cBaseNames[ABase];
end;

class function TChangedLinesReport.BaseOf(const AName: string): TChangedBase;
var
  mBase: TChangedBase;
begin
  Result := TChangedBase.Branch;
  for mBase := Low(TChangedBase) to High(TChangedBase) do
  begin
    if SameText(Trim(AName), cBaseNames[mBase]) then
    begin
      Result := mBase;
    end;
  end;
end;

class function TChangedLinesReport.IsSource(const APath: string): Boolean;
var
  mExtension: string;
begin
  Result := False;
  for mExtension in cSourceExtensions do
  begin
    if SameText(ExtractFileExt(APath), mExtension) then
    begin
      Result := True;
    end;
  end;
end;

class function TChangedLinesReport.Sources(const AFiles: TArray<TChangedLines>): TArray<TChangedLines>;
var
  mFile: TChangedLines;
begin
  Result := nil;
  for mFile in AFiles do
  begin
    if IsSource(mFile.Path) then
    begin
      Result := Result + [mFile];
    end;
  end;
end;

/// <summary>Bereiche als [[first, last], …].</summary>
function SpansJson(const ASpans: TArray<TLineSpan>): TJSONArray;
var
  mSpan: TLineSpan;
  mPair: TJSONArray;
begin
  Result := TJSONArray.Create;
  for mSpan in ASpans do
  begin
    mPair := TJSONArray.Create;
    mPair.Add(mSpan.First);
    mPair.Add(mSpan.Last);
    Result.AddElement(mPair);
  end;
end;

/// <summary>Ein Bereich von der ersten Zeile bis MaxInt: die Datei ist ganz neu.</summary>
function IsWhole(const ASpans: TArray<TLineSpan>): Boolean;
begin
  Result := (Length(ASpans) = 1) and (ASpans[0].First = 0) and (ASpans[0].Last = MaxInt);
end;

function FileJson(const ARoot: string; const AFile: TChangedLines): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('uri', TDocumentUris.FromPath(TChangedFiles.FullPath(ARoot, AFile.Path)));
  Result.AddPair('whole', TJSONBool.Create(IsWhole(AFile.Spans)));
  Result.AddPair('spans', SpansJson(AFile.Spans));
end;

class function TChangedLinesReport.ToJson(const AAnswer: TChangedLinesAnswer): TJSONObject;
var
  mFiles: TJSONArray;
  mFile: TChangedLines;
begin
  Result := TJSONObject.Create;
  Result.AddPair('format', TJSONNumber.Create(cFormat));
  Result.AddPair('vcs', AAnswer.Vcs);
  Result.AddPair('base', BaseName(AAnswer.Base));
  Result.AddPair('ref', AAnswer.Ref);
  Result.AddPair('substituted', TJSONBool.Create(AAnswer.Substituted));
  Result.AddPair('atHead', TJSONBool.Create(AAnswer.AtHead));
  if AAnswer.Base = TChangedBase.Days then
  begin
    Result.AddPair('days', TJSONNumber.Create(AAnswer.Days));
  end;
  Result.AddPair('root', AAnswer.RepoRoot);
  mFiles := TJSONArray.Create;
  Result.AddPair('files', mFiles);
  for mFile in AAnswer.Files do
  begin
    mFiles.AddElement(FileJson(AAnswer.RepoRoot, mFile));
  end;
end;

end.
