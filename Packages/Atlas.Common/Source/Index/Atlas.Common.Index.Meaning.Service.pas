/// <summary>Suche nach Bedeutung (#2294) über die Projekt-Units des Symbolindex für das MCP-Werkzeug
/// search_meaning.</summary>
/// <remarks>
/// Suche nach Bedeutung (#2294, Stufe 1 ohne KI) über die Projekt-Units des Symbolindex, für das MCP-Werkzeug
/// search_meaning.
///
/// - Vor jeder Frage gleicht Refresh den Index der Bedeutung mit dem Symbolindex ab: Units, deren Stand
///   (TUnitIndex.Stamp) sich geändert hat, werden neu gelesen und zerlegt, verschwundene entfernt, alle anderen
///   bleiben. Der erste Aufruf liest alle Projekt-Units; Bibliotheks-Units (RTL, VCL) zählen nicht.
/// - QueryWords macht aus der Frage Wörter mit Varianten: Term und seine Synonyme (eingebaute Liste und
///   navigation.meaningSynonyms).
/// - Threadsicher über die eigene Sperre: Zwei Fragen gleichzeitig warten aufeinander.</remarks>
unit Atlas.Common.Index.Meaning.Service;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Meaning,
  Atlas.Common.Index.Internals.Meaning.Terms;

type
  /// <summary>Liest eine Datei; derselbe Typ wie bei den Dokumenten, damit Delphi 12 ihn annimmt.</summary>
  TMeaningReadText = TDocumentReadText;

  TMeaningResult = record
    Query: string;
    Words: TArray<TMeaningQueryWord>;
    Hits: TArray<TMeaningHit>;
    Documents: Integer;
    Units: Integer;
    /// <summary>Units, die dieser Aufruf neu gelesen hat.</summary>
    Updated: Integer;
  end;

  TMeaningSearchService = class
  public const
    cDefaultLimit = 20;
    cMaxLimit = 100;
  private
    FIndex: ISymbolIndex;
    FReadText: TMeaningReadText;
    FMeaning: TMeaningIndex;
    FStamps: TDictionary<string, Int64>;
    FSynonyms: TMeaningSynonyms;
    FSynonymKey: string;
    /// <summary>Gleicht den Index der Bedeutung mit den Projekt-Units ab: geänderte neu lesen, verschwundene entfernen.
    /// Liefert die Zahl neu gelesener Units.</summary>
    function Refresh: Integer;
    /// <summary>Synonyme aus den eingebauten Einträgen und AEntries; gleiche Einträge wie beim letzten Mal bauen nichts
    /// neu.</summary>
    procedure UseSynonyms(const AEntries: TArray<string>);
    /// <summary>Liest und parst die Datei der Unit und baut ihre Dokumente; nil, wenn sie nicht lesbar ist.</summary>
    function DocumentsOf(const AUnit: TUnitIndex): TArray<TMeaningDocument>;
  public
    /// <summary>AIndex: Symbolindex der Projekt-Units; AReadText liest eine Datei.</summary>
    constructor Create(const AIndex: ISymbolIndex; const AReadText: TMeaningReadText);
    destructor Destroy; override;
    /// <summary>Die besten ALimit Treffer zu AQuery; ASynonyms: eigene Einträge "wort=synonym,synonym".</summary>
    function Search(const AQuery: string; ALimit: Integer; const ASynonyms: TArray<string>): TMeaningResult;
    /// <summary>Wörter der Frage mit Varianten; Füllwörter und doppelte Terme fallen weg.</summary>
    class function QueryWords(const AQuery: string; ASynonyms: TMeaningSynonyms): TArray<TMeaningQueryWord>;
      static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Index.Meaning.Documents;

{ TMeaningSearchService }

constructor TMeaningSearchService.Create(const AIndex: ISymbolIndex; const AReadText: TMeaningReadText);
begin
  inherited Create;
  FIndex := AIndex;
  FReadText := AReadText;
  FMeaning := TMeaningIndex.Create;
  FStamps := TDictionary<string, Int64>.Create;
end;

destructor TMeaningSearchService.Destroy;
begin
  FSynonyms.Free;
  FStamps.Free;
  FMeaning.Free;
  inherited Destroy;
end;

function TMeaningSearchService.DocumentsOf(const AUnit: TUnitIndex): TArray<TMeaningDocument>;
var
  mText: string;
  mTree: TSyntaxTree;
begin
  Result := nil;
  if not Assigned(FReadText) or not FReadText(AUnit.FileName, mText) then
  begin
    Exit;
  end;
  mTree := TSyntaxTreeCache.Parse(mText);
  try
    Result := TMeaningDocuments.Build(mTree, AUnit.UnitName, AUnit.FileName);
  finally
    mTree.Free;
  end;
end;

function TMeaningSearchService.Refresh: Integer;
var
  mUnit: TUnitIndex;
  mSeen: TDictionary<string, Boolean>;
  mStamp: Int64;
  mFile: string;
begin
  Result := 0;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mUnit in FIndex.Units do
    begin
      if mUnit.Library_ or (mUnit.FileName = '') or mSeen.ContainsKey(mUnit.FileName) then
      begin
        Continue;
      end;
      mSeen.Add(mUnit.FileName, True);
      if FStamps.TryGetValue(mUnit.FileName, mStamp) and (mStamp = mUnit.Stamp) then
      begin
        Continue;
      end;
      FMeaning.SetFile(mUnit.FileName, DocumentsOf(mUnit));
      FStamps.AddOrSetValue(mUnit.FileName, mUnit.Stamp);
      Inc(Result);
    end;
    for mFile in FMeaning.Files do
    begin
      if not mSeen.ContainsKey(mFile) then
      begin
        FMeaning.RemoveFile(mFile);
        FStamps.Remove(mFile);
      end;
    end;
  finally
    mSeen.Free;
  end;
end;

procedure TMeaningSearchService.UseSynonyms(const AEntries: TArray<string>);
var
  mKey: string;
begin
  mKey := string.Join(#10, AEntries);
  if (FSynonyms <> nil) and (mKey = FSynonymKey) then
  begin
    Exit;
  end;
  FSynonyms.Free;
  FSynonyms := TMeaningSynonyms.Create;
  FSynonyms.AddEntries(TMeaningTerms.BuiltInSynonyms);
  FSynonyms.AddEntries(AEntries);
  FSynonymKey := mKey;
end;

class function TMeaningSearchService.QueryWords(const AQuery: string;
  ASynonyms: TMeaningSynonyms): TArray<TMeaningQueryWord>;
var
  mWord, mTerm, mSynonym: string;
  mSeen: TDictionary<string, Boolean>;
  mEntry: TMeaningQueryWord;
begin
  Result := nil;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mWord in TMeaningTerms.Words(AQuery) do
    begin
      if TMeaningTerms.IsStopWord(mWord) then
      begin
        Continue;
      end;
      mTerm := TMeaningTerms.Stem(mWord);
      if mSeen.ContainsKey(mTerm) then
      begin
        Continue;
      end;
      mSeen.Add(mTerm, True);
      mEntry.Word := mWord;
      mEntry.Variants := [mTerm];
      mEntry.Shown := [mWord];
      if ASynonyms <> nil then
      begin
        for mSynonym in ASynonyms.Expand(mTerm) do
        begin
          mEntry.Variants := mEntry.Variants + [mSynonym];
          mEntry.Shown := mEntry.Shown + [ASynonyms.Shown(mSynonym)];
        end;
      end;
      Result := Result + [mEntry];
    end;
  finally
    mSeen.Free;
  end;
end;

function TMeaningSearchService.Search(const AQuery: string; ALimit: Integer;
  const ASynonyms: TArray<string>): TMeaningResult;
begin
  Result := Default(TMeaningResult);
  Result.Query := AQuery;
  System.TMonitor.Enter(Self);
  try
    Result.Updated := Refresh;
    UseSynonyms(ASynonyms);
    Result.Words := QueryWords(AQuery, FSynonyms);
    Result.Hits := FMeaning.Search(Result.Words, EnsureRange(ALimit, 1, cMaxLimit));
    Result.Documents := FMeaning.DocumentCount;
    Result.Units := FStamps.Count;
  finally
    System.TMonitor.Exit(Self);
  end;
end;

end.
