/// <summary>Index der Suche nach Bedeutung (#2294): ein Dokument je Routine und Typ, bewertet mit BM25.</summary>
/// <remarks>
/// Index für die Suche nach Bedeutung (#2294, Stufe 1 ohne KI): ein Dokument je Routine und je Typ, bewertet
/// mit BM25 (k1 1,2, b 0,75).
///
/// - Ein Dokument trägt seine Terme (Atlas.Common.Index.Internals.Meaning.Terms) mit gewichteter Häufigkeit: Name 3,
///   Doku 2, Kommentare, Strings und Zusammenhang (Unit, Klasse, Mitglieder) je 1. Je Term merkt es, in welchen
///   Feldern er vorkam, für den Grund eines Treffers.
/// - Dokumente liegen je Datei; SetFile ersetzt die einer Datei, RemoveFile entfernt sie. Die Postinglisten
///   entstehen beim nächsten Search neu, wenn sich etwas geändert hat.
/// - Eine Frage besteht aus Wörtern, jedes mit Varianten (der Term selbst und seine Synonyme). Je Wort zählt in
///   einem Dokument nur die beste Variante, Synonyme mit Faktor 0,8; so heben Synonyme ein Wort nicht doppelt.
/// - Rangfolge eindeutig: Punkte absteigend, bei Gleichstand Name, Datei, Zeile.</remarks>
unit Atlas.Common.Index.Meaning;

interface

uses
  System.Generics.Collections;

type
{$SCOPEDENUMS ON}
  TMeaningField = (Name, Doc, Comment, Text, Context);
  TMeaningKind = (Routine, TypeDecl);
{$SCOPEDENUMS OFF}
  TMeaningFields = set of TMeaningField;

  TMeaningDocument = record
    /// <summary>Name wie deklariert, Methoden mit Typ (TFoo.Bar).</summary>
    Name: string;
    Kind: TMeaningKind;
    UnitName: string;
    FileName: string;
    /// <summary>Zeile der Deklaration ab 0.</summary>
    Line: Integer;
    /// <summary>Terme, sortiert und eindeutig.</summary>
    Terms: TArray<string>;
    /// <summary>Gewichtete Häufigkeit je Term (parallel zu Terms).</summary>
    Weights: TArray<Single>;
    /// <summary>Felder je Term (parallel zu Terms).</summary>
    Fields: TArray<TMeaningFields>;
    /// <summary>Summe der Gewichte (Länge für BM25).</summary>
    Size: Single;
  end;

  /// <summary>Sammelt Texte eines Dokuments nach Feld und liefert es fertig.</summary>
  TMeaningDocumentBuilder = class
  private
    FWeights: TDictionary<string, Single>;
    FFields: TDictionary<string, TMeaningFields>;
  public
    /// <summary>Leerer Builder.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Terme von AText im Feld AField hinzufügen.</summary>
    procedure Add(AField: TMeaningField; const AText: string);
    /// <summary>Dokument mit den gesammelten Termen; leert den Builder.</summary>
    function Finish(const AName: string; AKind: TMeaningKind; const AUnitName, AFileName: string;
      ALine: Integer): TMeaningDocument;
    /// <summary>Gewicht des Felds: Name 3, Doku 2, alle anderen 1.</summary>
    class function FieldWeight(AField: TMeaningField): Single; static;
  end;

  /// <summary>Wort einer Frage mit seinen Varianten (Term zuerst, dann Synonyme).</summary>
  TMeaningQueryWord = record
    Word: string;
    Variants: TArray<string>;
    /// <summary>Variants zum Anzeigen (Wörter statt Stämme), gleich lang; nil = Variants.</summary>
    Shown: TArray<string>;
  end;

  /// <summary>Wie ein Wort der Frage ein Dokument getroffen hat.</summary>
  TMeaningMatch = record
    Word: string;
    /// <summary>Getroffener Term (bei Synonymen der Term des Synonyms).</summary>
    Term: string;
    Synonym: Boolean;
    Fields: TMeaningFields;
  end;

  TMeaningHit = record
    Document: TMeaningDocument;
    Score: Double;
    Matches: TArray<TMeaningMatch>;
  end;

  TMeaningIndex = class
  public const
    cK1 = 1.2;
    cB = 0.75;
    cSynonymFactor = 0.8;
  private type
    TPosting = record
      Document: Integer;
      Weight: Single;
      Fields: TMeaningFields;
    end;
  private
    FFiles: TDictionary<string, TArray<TMeaningDocument>>;
    FDocuments: TArray<TMeaningDocument>;
    FPostings: TObjectDictionary<string, TList<TPosting>>;
    FAverage: Double;
    FDirty: Boolean;
    /// <summary>Baut Dokumentliste, Postinglisten und mittlere Länge aus den Dateien neu (Dateien sortiert, damit die
    /// Nummern gleich bleiben).</summary>
    procedure Rebuild;
    /// <summary>Inverse Dokumenthäufigkeit nach BM25 für einen Term in ADocumentFrequency Dokumenten.</summary>
    function Idf(ADocumentFrequency: Integer): Double;
    /// <summary>Addiert je Dokument die beste BM25-Bewertung einer Variante von AWord (Synonyme mit cSynonymFactor) zu
    /// AScores und merkt den Treffer in AMatches.</summary>
    procedure ScoreWord(const AWord: TMeaningQueryWord; var AScores: TArray<Double>;
      var AMatches: TArray<TArray<TMeaningMatch>>);
  public
    /// <summary>Leerer Index.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Ersetzt die Dokumente der Datei AFileName; der Index wird bei der nächsten Suche neu
    /// aufgebaut.</summary>
    procedure SetFile(const AFileName: string; const ADocuments: TArray<TMeaningDocument>);
    /// <summary>Entfernt die Dokumente der Datei; unbekannte Dateien werden übergangen.</summary>
    procedure RemoveFile(const AFileName: string);
    /// <summary>Für AFileName liegen Dokumente vor (Schlüssel wie bei SetFile).</summary>
    function HasFile(const AFileName: string): Boolean;
    /// <summary>Dateien im Index (Schlüssel wie bei SetFile übergeben, unsortiert).</summary>
    function Files: TArray<string>;
    /// <summary>Zahl der Dokumente aller Dateien.</summary>
    function DocumentCount: Integer;
    /// <summary>Die besten ALimit Dokumente zu AWords; nur Dokumente mit mindestens einem Treffer.</summary>
    function Search(const AWords: TArray<TMeaningQueryWord>; ALimit: Integer): TArray<TMeaningHit>;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.Generics.Defaults,
  Atlas.Common.Index.Internals.Meaning.Terms;

{ TMeaningDocumentBuilder }

constructor TMeaningDocumentBuilder.Create;
begin
  inherited Create;
  FWeights := TDictionary<string, Single>.Create;
  FFields := TDictionary<string, TMeaningFields>.Create;
end;

destructor TMeaningDocumentBuilder.Destroy;
begin
  FFields.Free;
  FWeights.Free;
  inherited Destroy;
end;

class function TMeaningDocumentBuilder.FieldWeight(AField: TMeaningField): Single;
begin
  case AField of
    TMeaningField.Name:
      Result := 3;
    TMeaningField.Doc:
      Result := 2;
  else
    Result := 1;
  end;
end;

procedure TMeaningDocumentBuilder.Add(AField: TMeaningField; const AText: string);
var
  mTerm: string;
  mWeight: Single;
  mFields: TMeaningFields;
begin
  for mTerm in TMeaningTerms.Terms(AText) do
  begin
    if not FWeights.TryGetValue(mTerm, mWeight) then
    begin
      mWeight := 0;
    end;
    FWeights.AddOrSetValue(mTerm, mWeight + FieldWeight(AField));
    if not FFields.TryGetValue(mTerm, mFields) then
    begin
      mFields := [];
    end;
    FFields.AddOrSetValue(mTerm, mFields + [AField]);
  end;
end;

function TMeaningDocumentBuilder.Finish(const AName: string; AKind: TMeaningKind; const AUnitName,
  AFileName: string; ALine: Integer): TMeaningDocument;
var
  mIndex: Integer;
begin
  Result := Default(TMeaningDocument);
  Result.Name := AName;
  Result.Kind := AKind;
  Result.UnitName := AUnitName;
  Result.FileName := AFileName;
  Result.Line := ALine;
  Result.Terms := FWeights.Keys.ToArray;
  TArray.Sort<string>(Result.Terms);
  SetLength(Result.Weights, Length(Result.Terms));
  SetLength(Result.Fields, Length(Result.Terms));
  for mIndex := 0 to High(Result.Terms) do
  begin
    Result.Weights[mIndex] := FWeights[Result.Terms[mIndex]];
    Result.Fields[mIndex] := FFields[Result.Terms[mIndex]];
    Result.Size := Result.Size + Result.Weights[mIndex];
  end;
  FWeights.Clear;
  FFields.Clear;
end;

{ TMeaningIndex }

constructor TMeaningIndex.Create;
begin
  inherited Create;
  FFiles := TDictionary<string, TArray<TMeaningDocument>>.Create;
  FPostings := TObjectDictionary<string, TList<TPosting>>.Create([doOwnsValues]);
end;

destructor TMeaningIndex.Destroy;
begin
  FPostings.Free;
  FFiles.Free;
  inherited Destroy;
end;

procedure TMeaningIndex.SetFile(const AFileName: string; const ADocuments: TArray<TMeaningDocument>);
begin
  FFiles.AddOrSetValue(AFileName, ADocuments);
  FDirty := True;
end;

procedure TMeaningIndex.RemoveFile(const AFileName: string);
begin
  if FFiles.ContainsKey(AFileName) then
  begin
    FFiles.Remove(AFileName);
    FDirty := True;
  end;
end;

function TMeaningIndex.HasFile(const AFileName: string): Boolean;
begin
  Result := FFiles.ContainsKey(AFileName);
end;

function TMeaningIndex.Files: TArray<string>;
begin
  Result := FFiles.Keys.ToArray;
end;

function TMeaningIndex.DocumentCount: Integer;
var
  mDocuments: TArray<TMeaningDocument>;
begin
  Result := 0;
  for mDocuments in FFiles.Values do
  begin
    Inc(Result, Length(mDocuments));
  end;
end;

procedure TMeaningIndex.Rebuild;
var
  mFiles: TArray<string>;
  mFile: string;
  mDocument: TMeaningDocument;
  mIndex, mCount: Integer;
  mPosting: TPosting;
  mList: TList<TPosting>;
  mTotal: Double;
begin
  // Dateien sortiert: dieselben Dokumentnummern bei gleichem Inhalt.
  mFiles := Files;
  TArray.Sort<string>(mFiles);
  FDocuments := nil;
  SetLength(FDocuments, DocumentCount);
  FPostings.Clear;
  mCount := 0;
  mTotal := 0;
  for mFile in mFiles do
  begin
    for mDocument in FFiles[mFile] do
    begin
      FDocuments[mCount] := mDocument;
      mTotal := mTotal + mDocument.Size;
      for mIndex := 0 to High(mDocument.Terms) do
      begin
        if not FPostings.TryGetValue(mDocument.Terms[mIndex], mList) then
        begin
          mList := TList<TPosting>.Create;
          FPostings.Add(mDocument.Terms[mIndex], mList);
        end;
        mPosting.Document := mCount;
        mPosting.Weight := mDocument.Weights[mIndex];
        mPosting.Fields := mDocument.Fields[mIndex];
        mList.Add(mPosting);
      end;
      Inc(mCount);
    end;
  end;
  FAverage := 1;
  if mCount > 0 then
  begin
    FAverage := Max(1, mTotal / mCount);
  end;
  FDirty := False;
end;

function TMeaningIndex.Idf(ADocumentFrequency: Integer): Double;
begin
  Result := Ln(1 + (Length(FDocuments) - ADocumentFrequency + 0.5) / (ADocumentFrequency + 0.5));
end;

procedure TMeaningIndex.ScoreWord(const AWord: TMeaningQueryWord; var AScores: TArray<Double>;
  var AMatches: TArray<TArray<TMeaningMatch>>);
var
  mBest: TArray<Double>;
  mBestMatch: TArray<TMeaningMatch>;
  mVariant, mDocument: Integer;
  mList: TList<TPosting>;
  mPosting: TPosting;
  mIdf, mScore, mNorm: Double;
begin
  SetLength(mBest, Length(FDocuments));
  SetLength(mBestMatch, Length(FDocuments));
  for mVariant := 0 to High(AWord.Variants) do
  begin
    if not FPostings.TryGetValue(AWord.Variants[mVariant], mList) then
    begin
      Continue;
    end;
    mIdf := Idf(mList.Count);
    for mPosting in mList do
    begin
      mNorm := cK1 * (1 - cB + cB * FDocuments[mPosting.Document].Size / FAverage);
      mScore := mIdf * mPosting.Weight * (cK1 + 1) / (mPosting.Weight + mNorm);
      if mVariant > 0 then
      begin
        mScore := mScore * cSynonymFactor;
      end;
      if mScore > mBest[mPosting.Document] then
      begin
        mBest[mPosting.Document] := mScore;
        mBestMatch[mPosting.Document].Word := AWord.Word;
        mBestMatch[mPosting.Document].Term := AWord.Variants[mVariant];
        mBestMatch[mPosting.Document].Synonym := mVariant > 0;
        mBestMatch[mPosting.Document].Fields := mPosting.Fields;
      end;
    end;
  end;
  for mDocument := 0 to High(FDocuments) do
  begin
    if mBest[mDocument] > 0 then
    begin
      AScores[mDocument] := AScores[mDocument] + mBest[mDocument];
      AMatches[mDocument] := AMatches[mDocument] + [mBestMatch[mDocument]];
    end;
  end;
end;

function CompareHits(const A, B: TMeaningHit): Integer;
begin
  Result := CompareValue(B.Score, A.Score);
  if Result = 0 then
  begin
    Result := CompareStr(A.Document.Name, B.Document.Name);
  end;
  if Result = 0 then
  begin
    Result := CompareStr(A.Document.FileName, B.Document.FileName);
  end;
  if Result = 0 then
  begin
    Result := CompareValue(A.Document.Line, B.Document.Line);
  end;
end;

function TMeaningIndex.Search(const AWords: TArray<TMeaningQueryWord>; ALimit: Integer): TArray<TMeaningHit>;
var
  mScores: TArray<Double>;
  mMatches: TArray<TArray<TMeaningMatch>>;
  mWord: TMeaningQueryWord;
  mDocument, mCount: Integer;
begin
  if FDirty or (FDocuments = nil) then
  begin
    Rebuild;
  end;
  SetLength(mScores, Length(FDocuments));
  SetLength(mMatches, Length(FDocuments));
  for mWord in AWords do
  begin
    ScoreWord(mWord, mScores, mMatches);
  end;
  Result := nil;
  SetLength(Result, Length(FDocuments));
  mCount := 0;
  for mDocument := 0 to High(FDocuments) do
  begin
    if mScores[mDocument] > 0 then
    begin
      Result[mCount].Document := FDocuments[mDocument];
      Result[mCount].Score := mScores[mDocument];
      Result[mCount].Matches := mMatches[mDocument];
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
  TArray.Sort<TMeaningHit>(Result, TComparer<TMeaningHit>.Construct(CompareHits));
  if Length(Result) > ALimit then
  begin
    SetLength(Result, Max(0, ALimit));
  end;
end;

end.
