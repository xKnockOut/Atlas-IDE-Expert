/// <summary>Quelltexte eines Laufs: Text, Zeilen und Syntaxbaum je Datei höchstens einmal gelesen.</summary>
/// <remarks>
/// Quelltexte eines Laufs: Text, Zeilen und Syntaxbaum je Datei höchstens einmal gelesen bzw. geparst. Gemeinsamer
/// Baustein für Doku-Auflösung, Umbenennen der Doku und ähnliche Läufe über mehrere Dateien.</remarks>
unit Atlas.Common.Pascal.SourceFiles;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree;

type
  TSourceFileCache = class
  private
    FReadText: TDocumentReadText;
    FTexts: TDictionary<string, string>;
    FLines: TDictionary<string, TArray<string>>;
    FTrees: TObjectDictionary<string, TSyntaxTree>;
  public
    /// <summary>AReadText liest die Dateien; nil = keine lesbar.</summary>
    constructor Create(const AReadText: TDocumentReadText);
    destructor Destroy; override;
    /// <summary>Text von AFileName (Groß- und Kleinschreibung egal); False, wenn sie sich nicht lesen lässt.
    /// </summary>
    function Text(const AFileName: string; out AText: string): Boolean;
    /// <summary>Zeilen von AFileName; leer, wenn sie sich nicht lesen lässt.</summary>
    function Lines(const AFileName: string): TArray<string>;
    /// <summary>Syntaxbaum von AFileName (gehört dem Cache); nil, wenn sie sich nicht lesen lässt.</summary>
    function Tree(const AFileName: string): TSyntaxTree;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Atlas.Common.Pascal.TreeCache;

constructor TSourceFileCache.Create(const AReadText: TDocumentReadText);
begin
  inherited Create;
  FReadText := AReadText;
  FTexts := TDictionary<string, string>.Create;
  FLines := TDictionary<string, TArray<string>>.Create;
  FTrees := TObjectDictionary<string, TSyntaxTree>.Create([doOwnsValues]);
end;

destructor TSourceFileCache.Destroy;
begin
  FTrees.Free;
  FLines.Free;
  FTexts.Free;
  inherited;
end;

function TSourceFileCache.Text(const AFileName: string; out AText: string): Boolean;
var
  mKey: string;
begin
  mKey := TPathKeys.KeyOf(AFileName);
  if FTexts.TryGetValue(mKey, AText) then
  begin
    Exit(True);
  end;
  Result := Assigned(FReadText) and FReadText(AFileName, AText);
  if Result then
  begin
    FTexts.Add(mKey, AText);
  end
  else
  begin
    AText := '';
  end;
end;

function TSourceFileCache.Lines(const AFileName: string): TArray<string>;
var
  mKey, mText: string;
begin
  mKey := TPathKeys.KeyOf(AFileName);
  if FLines.TryGetValue(mKey, Result) then
  begin
    Exit;
  end;
  Result := nil;
  if Text(AFileName, mText) then
  begin
    Result := TTextLines.SplitLines(mText);
  end;
  FLines.Add(mKey, Result);
end;

function TSourceFileCache.Tree(const AFileName: string): TSyntaxTree;
var
  mKey, mText: string;
begin
  mKey := TPathKeys.KeyOf(AFileName);
  if FTrees.TryGetValue(mKey, Result) then
  begin
    Exit;
  end;
  Result := nil;
  if Text(AFileName, mText) then
  begin
    Result := TSyntaxTreeCache.Parse(mText);
    FTrees.Add(mKey, Result);
  end;
end;

end.
