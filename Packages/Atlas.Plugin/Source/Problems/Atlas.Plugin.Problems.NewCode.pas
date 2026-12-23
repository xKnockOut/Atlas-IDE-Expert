/// <summary>„Nur neuer Code“ im Fenster „Atlas-Prüfung“ ohne VCL und Open Tools API: geänderte Zeilen je
/// Quelltext.</summary>
/// <remarks>
/// „Nur neuer Code“ im Fenster „Atlas-Prüfung“ (#2374) ohne VCL und Open Tools API.
/// - TAtlasChangedLines: Anfrage und Antwort des Serverbefehls atlas/changedLines (#2405): geänderte Zeilen je
///   Quelltext gegenüber der Basis aus problems.newCode.base (uncommitted, branch, days). Dieselbe Antwort nutzt
///   „Geänderter Code ohne Test“ (Atlas.IDE.Tests.Testing.PatchCoverage).
/// - TAtlasNewCodeLines: die geänderten Bereiche zum Nachschlagen für den Filter (TAtlasFindingFilter.NewCode). Ein
///   Befund ist neu, wenn eine seiner Zeilen (StartLine bis EndLine) in einem geänderten Bereich liegt; Befunde ganz
///   neuer Dateien sind alle neu. Pfade gelten ohne Rücksicht auf Groß-/Kleinschreibung, "/" wie "\".
/// Ein Befund in einer unveränderten Zeile, den eine Änderung an anderer Stelle auslöst (etwa unused-uses), gilt als
/// alt, wie bei „Focus on New Code“ von SonarQube for IDE. Zeilen sind 0-basiert wie in TAtlasProblem.
/// </remarks>
unit Atlas.Plugin.Problems.NewCode;

interface

uses
  System.SysUtils,
  System.Generics.Collections;

type
  /// <summary>Zeilen von First bis Last, 0-basiert und einschließlich.</summary>
  TAtlasChangedSpan = record
    First: Integer;
    Last: Integer;
  end;

  TAtlasChangedFile = record
    /// <summary>Voller Pfad.</summary>
    FileName: string;
    /// <summary>Ganz neue Datei: Alle Zeilen sind neu.</summary>
    Whole: Boolean;
    Spans: TArray<TAtlasChangedSpan>;
  end;

  /// <summary>Antwort von atlas/changedLines.</summary>
  TAtlasChangedAnswer = record
    /// <summary>"Git" oder "SVN".</summary>
    Vcs: string;
    /// <summary>uncommitted, branch oder days: die Basis, die galt.</summary>
    Base: string;
    /// <summary>Wogegen verglichen wurde: Hauptzweig, HEAD, BASE, Commit oder Datum.</summary>
    Ref: string;
    /// <summary>Die verlangte Basis gab es nicht (SVN kennt keinen Abzweig); Base ist die, die galt.</summary>
    Substituted: Boolean;
    /// <summary>Der Abzweig ist der letzte übertragene Stand selbst (#2053): Der Zweig bringt nichts Eigenes mit.
    /// </summary>
    AtHead: Boolean;
    Days: Integer;
    /// <summary>Wurzel der Arbeitskopie.</summary>
    Root: string;
    Files: TArray<TAtlasChangedFile>;
  end;

  TAtlasChangedLines = class
  public const
    cMethod = 'atlas/changedLines';
  public
    /// <summary>Parameter der Anfrage als JSON: eine Datei des Arbeitsbereichs, Basis (uncommitted, branch, days),
    /// Tage und ob Nicht-Übertragenes mitzählt.</summary>
    class function Params(const AUri, ABase: string; ADays: Integer; AIncludeUncommitted: Boolean): string; static;
    /// <summary>Wie Params mit nicht Übertragenem, aber für offene Dateien nach ihrem Text im Editor, wie ihn der
    /// Server kennt. AOnlyTexts: Seit der letzten Anfrage hat sich nur solcher Text geändert.</summary>
    class function EditorParams(const AUri, ABase: string; ADays: Integer; AOnlyTexts: Boolean): string; static;
    /// <summary>Parameter der Anfrage gegen den Abzweig vom Zweig ARef, samt Nicht-Übertragenem (#2053).</summary>
    class function BranchParams(const AUri, ARef: string): string; static;
    /// <summary>Antwort lesen; False, wenn sie kein Objekt ist. AUriToPath macht aus einer URI den Pfad.</summary>
    class function FromJson(const AJson: string; const AUriToPath: TFunc<string, string>;
      out AAnswer: TAtlasChangedAnswer): Boolean; static;
    /// <summary>Liegt eine der Zeilen AFirst bis ALast in einem der Bereiche? Ein ALast vor AFirst zählt als
    /// AFirst.</summary>
    class function Overlaps(const ASpans: TArray<TAtlasChangedSpan>; AFirst, ALast: Integer): Boolean; static;
  end;

  /// <summary>Geänderte Zeilen für den Filter „Nur neu“; nil im Filter = Schalter aus.</summary>
  IAtlasNewCodeLines = interface
    ['{6B0C2E4A-93F1-4D8B-A4C7-2E5D1F7A9B30}']
    /// <summary>Liegt eine der Zeilen AFirst bis ALast (0-basiert) von AFileName in einem geänderten Bereich?
    /// </summary>
    function Touches(const AFileName: string; AFirst, ALast: Integer): Boolean;
  end;

  TAtlasNewCodeLines = class(TInterfacedObject, IAtlasNewCodeLines)
  private
    FFiles: TDictionary<string, TAtlasChangedFile>;
  public
    /// <summary>Geänderte Zeilen aus der Antwort AAnswer, je Datei nachschlagbar.</summary>
    constructor Create(const AAnswer: TAtlasChangedAnswer);
    destructor Destroy; override;
    /// <inheritdoc/>
    function Touches(const AFileName: string; AFirst, ALast: Integer): Boolean;
  end;

implementation

uses
  System.JSON,
  Atlas.Text.Json;

const
  /// <summary>Basis „Abzweig“ der Anfrage.</summary>
  cBranchBase = 'branch';

{ TAtlasChangedLines }

/// <summary>Anfrage zur Datei AUri gegen die Basis ABase; der Aufrufer gibt sie frei.</summary>
function ParamsOf(const AUri, ABase: string): TJSONObject;
var
  mDocument: TJSONObject;
begin
  mDocument := TJSONObject.Create;
  mDocument.AddPair('uri', AUri);
  Result := TJSONObject.Create;
  Result.AddPair('textDocument', mDocument);
  Result.AddPair('base', ABase);
end;

/// <summary>Wie ParamsOf mit Tagen und Nicht-Übertragenem; der Aufrufer gibt sie frei.</summary>
function DaysParams(const AUri, ABase: string; ADays: Integer; AIncludeUncommitted: Boolean): TJSONObject;
begin
  Result := ParamsOf(AUri, ABase);
  Result.AddPair('days', TJSONNumber.Create(ADays));
  Result.AddPair('includeUncommitted', TJSONBool.Create(AIncludeUncommitted));
end;

class function TAtlasChangedLines.Params(const AUri, ABase: string; ADays: Integer;
  AIncludeUncommitted: Boolean): string;
begin
  Result := TJsonBuild.TextAndFree(DaysParams(AUri, ABase, ADays, AIncludeUncommitted));
end;

class function TAtlasChangedLines.EditorParams(const AUri, ABase: string; ADays: Integer;
  AOnlyTexts: Boolean): string;
var
  mParams: TJSONObject;
begin
  mParams := DaysParams(AUri, ABase, ADays, True);
  mParams.AddPair('openDocuments', TJSONBool.Create(True));
  mParams.AddPair('onlyTexts', TJSONBool.Create(AOnlyTexts));
  Result := TJsonBuild.TextAndFree(mParams);
end;

class function TAtlasChangedLines.BranchParams(const AUri, ARef: string): string;
var
  mParams: TJSONObject;
begin
  mParams := ParamsOf(AUri, cBranchBase);
  mParams.AddPair('ref', ARef);
  mParams.AddPair('includeUncommitted', TJSONBool.Create(True));
  Result := TJsonBuild.TextAndFree(mParams);
end;

/// <summary>Bereiche [[first, last], …] des Eintrags; andere Einträge fallen weg.</summary>
function SpansOf(AEntry: TJSONObject): TArray<TAtlasChangedSpan>;
var
  mSpans: TJSONArray;
  mItem: TJSONValue;
  mSpan: TAtlasChangedSpan;
begin
  Result := nil;
  mSpans := TJsonRead.Items(AEntry, 'spans');
  if mSpans = nil then
  begin
    Exit;
  end;
  for mItem in mSpans do
  begin
    if (mItem is TJSONArray) and (TJSONArray(mItem).Count = 2) then
    begin
      mSpan.First := TJSONArray(mItem).Items[0].GetValue<Integer>;
      mSpan.Last := TJSONArray(mItem).Items[1].GetValue<Integer>;
      Result := Result + [mSpan];
    end;
  end;
end;

function FileOf(AEntry: TJSONObject; const AUriToPath: TFunc<string, string>): TAtlasChangedFile;
begin
  Result := Default(TAtlasChangedFile);
  Result.FileName := TJsonRead.Text(AEntry, 'uri');
  if Assigned(AUriToPath) then
  begin
    Result.FileName := AUriToPath(Result.FileName);
  end;
  Result.Whole := TJsonRead.Flag(AEntry, 'whole');
  Result.Spans := SpansOf(AEntry);
end;

class function TAtlasChangedLines.FromJson(const AJson: string; const AUriToPath: TFunc<string, string>;
  out AAnswer: TAtlasChangedAnswer): Boolean;
var
  mRoot, mEntry: TJSONObject;
begin
  AAnswer := Default(TAtlasChangedAnswer);
  mRoot := TJsonRead.ParseObject(AJson);
  Result := mRoot <> nil;
  if not Result then
  begin
    Exit;
  end;
  try
    AAnswer.Vcs := TJsonRead.Text(mRoot, 'vcs');
    AAnswer.Base := TJsonRead.Text(mRoot, 'base');
    AAnswer.Ref := TJsonRead.Text(mRoot, 'ref');
    AAnswer.Substituted := TJsonRead.Flag(mRoot, 'substituted');
    AAnswer.AtHead := TJsonRead.Flag(mRoot, 'atHead');
    AAnswer.Days := TJsonRead.Int(mRoot, 'days');
    AAnswer.Root := TJsonRead.Text(mRoot, 'root');
    for mEntry in TJsonRead.Objects(mRoot, 'files') do
    begin
      AAnswer.Files := AAnswer.Files + [FileOf(mEntry, AUriToPath)];
    end;
  finally
    mRoot.Free;
  end;
end;

class function TAtlasChangedLines.Overlaps(const ASpans: TArray<TAtlasChangedSpan>; AFirst, ALast: Integer): Boolean;
var
  mSpan: TAtlasChangedSpan;
begin
  if ALast < AFirst then
  begin
    ALast := AFirst;
  end;
  for mSpan in ASpans do
  begin
    if (mSpan.First <= ALast) and (mSpan.Last >= AFirst) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

{ TAtlasNewCodeLines }

/// <summary>Schlüssel eines Pfads: klein geschrieben, "/" als "\".</summary>
function FileKey(const AFileName: string): string;
begin
  Result := AnsiLowerCase(StringReplace(AFileName, '/', '\', [rfReplaceAll]));
end;

constructor TAtlasNewCodeLines.Create(const AAnswer: TAtlasChangedAnswer);
var
  mFile: TAtlasChangedFile;
begin
  inherited Create;
  FFiles := TDictionary<string, TAtlasChangedFile>.Create(Length(AAnswer.Files));
  for mFile in AAnswer.Files do
  begin
    FFiles.AddOrSetValue(FileKey(mFile.FileName), mFile);
  end;
end;

destructor TAtlasNewCodeLines.Destroy;
begin
  FFiles.Free;
  inherited Destroy;
end;

function TAtlasNewCodeLines.Touches(const AFileName: string; AFirst, ALast: Integer): Boolean;
var
  mFile: TAtlasChangedFile;
begin
  Result := FFiles.TryGetValue(FileKey(AFileName), mFile) and
    (mFile.Whole or TAtlasChangedLines.Overlaps(mFile.Spans, AFirst, ALast));
end;

end.
