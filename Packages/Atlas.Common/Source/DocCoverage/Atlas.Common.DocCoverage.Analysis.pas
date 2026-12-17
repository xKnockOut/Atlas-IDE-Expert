/// <summary>Zählt dokumentierte und undokumentierte Mitglieder aus dem Index für get_doc_coverage und --doc-coverage,
/// samt Lücken nach Verwendungen.</summary>
/// <remarks>
/// Doku-Abdeckung (#2428) für das MCP-Werkzeug get_doc_coverage und die Kommandozeile (--doc-coverage).
/// Gezählt werden aus dem Index Methoden, Konstruktoren und Properties von Typen im interface-Teil in der gewählten
/// Sichtbarkeit (diese und sichtbarere; all: jede Sichtbarkeit bis strict private, #4023) und freie Routinen im
/// interface-Teil. Wie requirePublic der Regel xmldoc-mismatch zählen override und Properties ohne Typ (geerbte Doku)
/// nicht. Dazu zählt jede Unit selbst als Mitglied der Art unit (#4023), wenn ihr Text lesbar ist und mit
/// "unit Name;" beginnt; dokumentiert ist sie mit einem ///-Block über diesem Kopf.
/// Dokumentiert ist ein Mitglied mit einem ///-Block mit nichtleerem &lt;summary&gt; oder mit &lt;inheritdoc/&gt;; mit
/// BodyDocs (hints.xmlDocAtBody, #2426) auch mit einem solchen Block über dem Rumpf, gefunden nach Name und
/// Parametertypen wie im Hover. Lücken stehen nach Verwendungen (Zählung des Index nach Name, wie die Spalte
/// „Verwendungen“ der Abfragen) absteigend, bei Gleichstand nach Name. Den Quelltext liest die Auswertung je Unit
/// einmal für den Kopf, den Baum nur für die Suche am Rumpf.</remarks>
unit Atlas.Common.DocCoverage.Analysis;

interface

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Gezählte Sichtbarkeit, jeweils mit den sichtbareren; All zählt jede Sichtbarkeit, auch private und
  /// strict private (#4023).</summary>
  TDocCoverageVisibility = (Published, Public, Protected, All);

{$SCOPEDENUMS OFF}

  /// <summary>Verwendungen eines Namens im Projekt.</summary>
  TDocCoverageUsageCount = reference to function(const AName: string): Integer;

  TDocCoverageOptions = record
    Visibility: TDocCoverageVisibility;
    /// <summary>Doku am Rumpf zählt (hints.xmlDocAtBody).</summary>
    BodyDocs: Boolean;
    /// <summary>Nur Lücken mit mindestens so vielen Verwendungen in Gaps und GapCount.</summary>
    MinReferences: Integer;
    /// <summary>Höchstzahl der Lücken in Gaps; 0 = alle.</summary>
    Limit: Integer;
    /// <summary>public, BodyDocs an, MinReferences 0, Limit 20.</summary>
    class function Default: TDocCoverageOptions; static;
    /// <summary>"published", "public", "protected" oder "all" ('' = public); False bei anderem Text.</summary>
    class function TryParseVisibility(const AText: string; out AVisibility: TDocCoverageVisibility): Boolean;
      static;
    /// <summary>Name der Sichtbarkeit wie in TryParseVisibility und im JSON: published, public, protected oder
    /// all.</summary>
    class function VisibilityName(AVisibility: TDocCoverageVisibility): string; static;
  end;

  /// <summary>Ein undokumentiertes Mitglied.</summary>
  TDocGap = record
    /// <summary>Container.Name bzw. Name.</summary>
    Name: string;
    /// <summary>method, constructor, property, routine oder unit (Unit-Kopf, #4023).</summary>
    Kind: string;
    Signature: string;
    /// <summary>Pfad relativ zur Wurzel mit „/“, sonst wie im Index.</summary>
    FileName: string;
    /// <summary>Zeile des Namens, ab 1.</summary>
    Line: Integer;
    References: Integer;
  end;

  /// <summary>Abdeckung eines Ordners bzw. einer Unit.</summary>
  TDocCoverageCount = record
    Name: string;
    Total: Integer;
    Documented: Integer;
    /// <summary>Prozent dokumentiert; 100 ohne Mitglieder.</summary>
    function Percent: Double;
  end;

  TDocCoverageResult = record
    Total: Integer;
    Documented: Integer;
    /// <summary>Je Ordner (relativ zur Wurzel, „.“ für die Wurzel), nach Name.</summary>
    Folders: TArray<TDocCoverageCount>;
    /// <summary>Je Unit, nach Name.</summary>
    Units: TArray<TDocCoverageCount>;
    /// <summary>Lücken mit mindestens MinReferences Verwendungen, geordnet, höchstens Limit.</summary>
    Gaps: TArray<TDocGap>;
    /// <summary>Alle Lücken mit mindestens MinReferences Verwendungen (auch über Limit hinaus).</summary>
    GapCount: Integer;
    /// <summary>Prozent dokumentiert über alle Mitglieder; 100 ohne Mitglieder.</summary>
    function Percent: Double;
  end;

  TDocCoverageInput = record
    Units: TArray<TUnitIndex>;
    /// <summary>Wurzel für relative Pfade; '' = Pfade wie im Index.</summary>
    Root: string;
    ReadText: TDocumentReadText;
    /// <summary>nil = keine Verwendungen (alle 0).</summary>
    UsageCount: TDocCoverageUsageCount;
    /// <summary>Vor jeder Unit gefragt; True hört auf, das Ergebnis ist dann unvollständig. nil = nie.</summary>
    Cancelled: TFunc<Boolean>;
  end;

  TDocCoverage = class
  public
    /// <summary>Zählt je Unit von AInput den Unit-Kopf und die Mitglieder in der Sichtbarkeit von AOptions, je Ordner
    /// und Unit, und sammelt die Lücken. Den Quelltext hält die Auswertung nur für die laufende Unit; bricht Cancelled
    /// ab, ist das Ergebnis unvollständig.</summary>
    class function Analyze(const AInput: TDocCoverageInput; const AOptions: TDocCoverageOptions):
      TDocCoverageResult; static;
    /// <summary>Analyze über die Units von AIndex, ausgewählt wie Select, mit den Verwendungen des Index.</summary>
    class function FromIndex(const AIndex: ISymbolIndex; const AFolder: string; const AFiles: TArray<string>;
      const ARoot: string; const AReadText: TDocumentReadText; const AOptions: TDocCoverageOptions):
      TDocCoverageResult; static;
    /// <summary>Projekt-Units (keine Bibliotheken) aus AUnits: mit AFiles die dort genannten Dateien, sonst mit
    /// AFolder die darunter, sonst alle. Pfade ohne Beachtung von Groß-/Kleinschreibung und Trenner.</summary>
    class function Select(const AUnits: TArray<TUnitIndex>; const AFolder: string;
      const AFiles: TArray<string>): TArray<TUnitIndex>; static;
    /// <summary>APath relativ zu ARoot mit „/“; außerhalb von ARoot (oder ohne ARoot) APath mit „/“.</summary>
    class function RelativePath(const APath, ARoot: string): string; static;
  end;

implementation

uses
  System.StrUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Pascal.BodyDoc,
  Atlas.Common.Pascal.XmlDoc,
  Atlas.Text.Lines;

const
  cMemberKinds = [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_, TIndexSymbolKind.Property_,
    TIndexSymbolKind.Routine];

{ TDocCoverageOptions }

class function TDocCoverageOptions.Default: TDocCoverageOptions;
begin
  Result.Visibility := TDocCoverageVisibility.Public;
  Result.BodyDocs := True;
  Result.MinReferences := 0;
  Result.Limit := 20;
end;

class function TDocCoverageOptions.TryParseVisibility(const AText: string;
  out AVisibility: TDocCoverageVisibility): Boolean;
var
  mVisibility: TDocCoverageVisibility;
begin
  AVisibility := TDocCoverageVisibility.Public;
  if Trim(AText) = '' then
  begin
    Exit(True);
  end;
  for mVisibility := Low(TDocCoverageVisibility) to High(TDocCoverageVisibility) do
  begin
    if SameText(Trim(AText), VisibilityName(mVisibility)) then
    begin
      AVisibility := mVisibility;
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TDocCoverageOptions.VisibilityName(AVisibility: TDocCoverageVisibility): string;
const
  cNames: array[TDocCoverageVisibility] of string = ('published', 'public', 'protected', 'all');
begin
  Result := cNames[AVisibility];
end;

{ TDocCoverageCount }

function TDocCoverageCount.Percent: Double;
begin
  Result := 100;
  if Total > 0 then
  begin
    Result := 100 * Documented / Total;
  end;
end;

{ TDocCoverageResult }

function TDocCoverageResult.Percent: Double;
begin
  Result := 100;
  if Total > 0 then
  begin
    Result := 100 * Documented / Total;
  end;
end;

function SlashPath(const APath: string): string;
begin
  Result := StringReplace(APath, '\', '/', [rfReplaceAll]);
end;

function WithSlash(const APath: string): string;
begin
  Result := SlashPath(APath);
  if (Result <> '') and not EndsStr('/', Result) then
  begin
    Result := Result + '/';
  end;
end;

{ TDocCoverage }

class function TDocCoverage.RelativePath(const APath, ARoot: string): string;
var
  mRoot: string;
begin
  Result := SlashPath(APath);
  mRoot := WithSlash(ARoot);
  if (mRoot <> '') and StartsText(mRoot, Result) then
  begin
    Result := Copy(Result, Length(mRoot) + 1, MaxInt);
  end;
end;

/// <summary>Schlüssel einer Datei für den Vergleich: Schrägstriche angeglichen, Groß-/Kleinschreibung egal.
/// </summary>
function FileKey(const APath: string): string;
begin
  Result := AnsiUpperCase(SlashPath(APath));
end;

class function TDocCoverage.Select(const AUnits: TArray<TUnitIndex>; const AFolder: string;
  const AFiles: TArray<string>): TArray<TUnitIndex>;
var
  mUnit: TUnitIndex;
  mFiles: TDictionary<string, Boolean>;
  mFile, mFolder: string;
  mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AUnits));
  mCount := 0;
  // Nachschlagen statt Durchsuchen: Eine Projektgruppe hat Tausende Dateien und Units (Atlas-Doku, atlas/docTree).
  mFiles := TDictionary<string, Boolean>.Create(Length(AFiles));
  try
    for mFile in AFiles do
    begin
      mFiles.AddOrSetValue(FileKey(mFile), True);
    end;
    mFolder := WithSlash(AFolder);
    for mUnit in AUnits do
    begin
      if mUnit.Library_ then
      begin
        Continue;
      end;
      if Length(AFiles) > 0 then
      begin
        if not mFiles.ContainsKey(FileKey(mUnit.FileName)) then
        begin
          Continue;
        end;
      end
      else if (mFolder <> '') and not StartsText(mFolder, SlashPath(mUnit.FileName)) then
      begin
        Continue;
      end;
      Result[mCount] := mUnit;
      Inc(mCount);
    end;
  finally
    mFiles.Free;
  end;
  SetLength(Result, mCount);
end;

/// <summary>Zählt die Sichtbarkeit unter AOptions?</summary>
function VisibleEnough(AVisibility: TIndexVisibility; ALimit: TDocCoverageVisibility): Boolean;
begin
  case ALimit of
    TDocCoverageVisibility.Published:
      Result := AVisibility = TIndexVisibility.Published;
    TDocCoverageVisibility.Public:
      Result := AVisibility in [TIndexVisibility.Public, TIndexVisibility.Published];
    TDocCoverageVisibility.Protected:
      Result := AVisibility in [TIndexVisibility.Public, TIndexVisibility.Published, TIndexVisibility.Protected,
        TIndexVisibility.StrictProtected];
  else
    Result := True;
  end;
end;

/// <summary>Gehört ASymbol zur Zählung? Wie requirePublic: override und Property ohne Typ nicht.</summary>
function Counts(const ASymbol: TIndexSymbol; ALimit: TDocCoverageVisibility): Boolean;
begin
  Result := ASymbol.InInterface and (ASymbol.Kind in cMemberKinds) and not ASymbol.HasDirective('override') and
    not ((ASymbol.Kind = TIndexSymbolKind.Property_) and (ASymbol.TypeName = ''));
  if Result and (ASymbol.Container <> '') then
  begin
    Result := VisibleEnough(ASymbol.Visibility, ALimit);
  end
  else if Result then
  begin
    // Auf Unit-Ebene nur freie Routinen; sie sind öffentlich, nicht published.
    Result := (ASymbol.Kind = TIndexSymbolKind.Routine) and (ALimit <> TDocCoverageVisibility.Published);
  end;
end;

/// <summary>Block mit nichtleerem summary oder inheritdoc?</summary>
function DocumentsMember(const AXml: string): Boolean;
var
  mDoc: TXmlDoc;
begin
  if Trim(AXml) = '' then
  begin
    Exit(False);
  end;
  mDoc := TXmlDoc.Parse(AXml);
  Result := mDoc.InheritDoc or (Trim(mDoc.Summary) <> '');
end;

function KindName(AKind: TIndexSymbolKind): string;
begin
  case AKind of
    TIndexSymbolKind.Constructor_:
      Result := 'constructor';
    TIndexSymbolKind.Property_:
      Result := 'property';
    TIndexSymbolKind.Routine:
      Result := 'routine';
  else
    Result := 'method';
  end;
end;

type
  /// <summary>Quelltext, Zeilen und Rumpfindex einer Datei, erst bei Bedarf gelesen.</summary>
  TDocSource = class
  strict private
    FFileName: string;
    FReadText: TDocumentReadText;
    FRead: Boolean;
    FText: string;
    FLines: TArray<string>;
    FTree: TSyntaxTree;
    FBodies: TBodyDocIndex;
    function EnsureRead: Boolean;
  public
    constructor Create(const AFileName: string; const AReadText: TDocumentReadText);
    destructor Destroy; override;
    /// <summary>Kommentar über der Deklaration in Zeile ALine (ab 0).</summary>
    function DocAbove(ALine: Integer): string;
    /// <summary>Kommentar über dem Rumpf von AQualified mit AParamTypes; '' ohne.</summary>
    function DocAtBody(const AQualified: string; const AParamTypes: TArray<string>): string;
    /// <summary>Zeile (ab 0) des Unit-Kopfs; -1 ohne Text oder ohne "unit Name;".</summary>
    function UnitLine: Integer;
    /// <summary>Kommentar über dem Unit-Kopf; '' ohne.</summary>
    function UnitDoc: string;
  end;

constructor TDocSource.Create(const AFileName: string; const AReadText: TDocumentReadText);
begin
  inherited Create;
  FFileName := AFileName;
  FReadText := AReadText;
end;

destructor TDocSource.Destroy;
begin
  FBodies.Free;
  FTree.Free;
  inherited;
end;

function TDocSource.EnsureRead: Boolean;
begin
  if not FRead then
  begin
    FRead := True;
    if Assigned(FReadText) and FReadText(FFileName, FText) then
    begin
      FLines := TTextLines.SplitLines(FText);
    end;
  end;
  Result := FLines <> nil;
end;

function TDocSource.DocAbove(ALine: Integer): string;
begin
  Result := '';
  if EnsureRead and (ALine >= 0) and (ALine <= High(FLines)) then
  begin
    Result := TXmlDoc.CommentAbove(FLines, ALine);
  end;
end;

function TDocSource.UnitLine: Integer;
begin
  Result := -1;
  if EnsureRead then
  begin
    Result := TXmlDoc.UnitHeaderLine(FLines);
  end;
end;

function TDocSource.UnitDoc: string;
begin
  Result := '';
  if EnsureRead then
  begin
    Result := TXmlDoc.UnitDoc(FLines);
  end;
end;

function TDocSource.DocAtBody(const AQualified: string; const AParamTypes: TArray<string>): string;
var
  mLine: Integer;
begin
  Result := '';
  if not EnsureRead then
  begin
    Exit;
  end;
  if FBodies = nil then
  begin
    FTree := TSyntaxTreeCache.Parse(FText);
    FBodies := TBodyDocIndex.Create(FTree, FText, FLines);
  end;
  Result := FBodies.Find(AQualified, AParamTypes, mLine);
end;

/// <summary>Zählt AGroups[AName] hoch.</summary>
procedure CountIn(AGroups: TDictionary<string, TDocCoverageCount>; const AName: string; ADocumented: Boolean);
var
  mCount: TDocCoverageCount;
begin
  if not AGroups.TryGetValue(AName, mCount) then
  begin
    mCount := Default(TDocCoverageCount);
    mCount.Name := AName;
  end;
  Inc(mCount.Total);
  if ADocumented then
  begin
    Inc(mCount.Documented);
  end;
  AGroups.AddOrSetValue(AName, mCount);
end;

function SortedCounts(AGroups: TDictionary<string, TDocCoverageCount>): TArray<TDocCoverageCount>;
begin
  Result := AGroups.Values.ToArray;
  TArray.Sort<TDocCoverageCount>(Result, TComparer<TDocCoverageCount>.Construct(
    function(const A, B: TDocCoverageCount): Integer
    begin
      Result := CompareText(A.Name, B.Name);
      if Result = 0 then
      begin
        Result := CompareStr(A.Name, B.Name);
      end;
    end));
end;

procedure SortGaps(var AGaps: TArray<TDocGap>);
begin
  TArray.Sort<TDocGap>(AGaps, TComparer<TDocGap>.Construct(
    function(const A, B: TDocGap): Integer
    begin
      Result := B.References - A.References;
      if Result = 0 then
      begin
        Result := CompareText(A.Name, B.Name);
      end;
      if Result = 0 then
      begin
        Result := CompareText(A.FileName, B.FileName);
      end;
      if Result = 0 then
      begin
        Result := A.Line - B.Line;
      end;
    end));
end;

function FolderOf(const ARelative: string): string;
begin
  Result := '.';
  if LastDelimiter('/', ARelative) > 0 then
  begin
    Result := Copy(ARelative, 1, LastDelimiter('/', ARelative) - 1);
  end;
end;

/// <summary>Ist ASymbol dokumentiert (Kurztext im Index, Block darüber, am Rumpf)?</summary>
function IsDocumented(const ASymbol: TIndexSymbol; ASource: TDocSource; ABodyDocs: Boolean): Boolean;
begin
  Result := (ASymbol.Summary <> '') or DocumentsMember(ASource.DocAbove(ASymbol.Range.StartPos.Line));
  if not Result and ABodyDocs and (ASymbol.Container <> '') and
    (ASymbol.Kind in [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_]) then
  begin
    Result := DocumentsMember(ASource.DocAtBody(ASymbol.QualifiedName, ASymbol.ParamTypes));
  end;
end;

function SourceFor(ASources: TObjectDictionary<string, TDocSource>; const AFileName: string;
  const AReadText: TDocumentReadText): TDocSource;
begin
  if not ASources.TryGetValue(AFileName, Result) then
  begin
    Result := TDocSource.Create(AFileName, AReadText);
    ASources.Add(AFileName, Result);
  end;
end;

function NewGap(const ASymbol: TIndexSymbol; const AFileName: string;
  const AUsageCount: TDocCoverageUsageCount): TDocGap;
begin
  Result := Default(TDocGap);
  Result.Name := ASymbol.QualifiedName;
  Result.Kind := KindName(ASymbol.Kind);
  Result.Signature := ASymbol.Signature;
  Result.FileName := AFileName;
  Result.Line := ASymbol.SelectionRange.StartPos.Line + 1;
  if Assigned(AUsageCount) then
  begin
    Result.References := AUsageCount(ASymbol.Name);
  end;
end;

type
  /// <summary>Zählung über alle Units: gesamt, je Ordner und je Unit, dazu die Lücken ab MinReferences.</summary>
  TDocTally = class
  strict private
    FFolders: TDictionary<string, TDocCoverageCount>;
    FUnits: TDictionary<string, TDocCoverageCount>;
    FGaps: TList<TDocGap>;
    FTotal: Integer;
    FDocumented: Integer;
    FMinReferences: Integer;
  public
    constructor Create(AMinReferences: Integer);
    destructor Destroy; override;
    /// <summary>Zählt ein Mitglied der Unit AUnitName im Ordner AFolder.</summary>
    procedure Add(const AFolder, AUnitName: string; ADocumented: Boolean);
    /// <summary>Merkt AGap, wenn es mindestens MinReferences Verwendungen hat.</summary>
    procedure AddGap(const AGap: TDocGap);
    /// <summary>Ergebnis mit höchstens ALimit Lücken (0 = alle).</summary>
    function ToResult(ALimit: Integer): TDocCoverageResult;
  end;

constructor TDocTally.Create(AMinReferences: Integer);
begin
  inherited Create;
  FMinReferences := AMinReferences;
  FFolders := TDictionary<string, TDocCoverageCount>.Create;
  FUnits := TDictionary<string, TDocCoverageCount>.Create;
  FGaps := TList<TDocGap>.Create;
end;

destructor TDocTally.Destroy;
begin
  FGaps.Free;
  FUnits.Free;
  FFolders.Free;
  inherited;
end;

procedure TDocTally.Add(const AFolder, AUnitName: string; ADocumented: Boolean);
begin
  Inc(FTotal);
  Inc(FDocumented, Ord(ADocumented));
  CountIn(FFolders, AFolder, ADocumented);
  CountIn(FUnits, AUnitName, ADocumented);
end;

procedure TDocTally.AddGap(const AGap: TDocGap);
begin
  if AGap.References >= FMinReferences then
  begin
    // Liste statt Array-Anhängen: das kopierte bei jeder Lücke alle bisherigen.
    FGaps.Add(AGap);
  end;
end;

/// <summary>AGaps sortiert in AResult, höchstens ALimit (0 = alle); GapCount zählt alle.</summary>
procedure SetGaps(var AResult: TDocCoverageResult; AGaps: TArray<TDocGap>; ALimit: Integer);
begin
  SortGaps(AGaps);
  AResult.GapCount := Length(AGaps);
  if (ALimit > 0) and (Length(AGaps) > ALimit) then
  begin
    SetLength(AGaps, ALimit);
  end;
  AResult.Gaps := AGaps;
end;

function TDocTally.ToResult(ALimit: Integer): TDocCoverageResult;
begin
  Result := Default(TDocCoverageResult);
  Result.Total := FTotal;
  Result.Documented := FDocumented;
  Result.Folders := SortedCounts(FFolders);
  Result.Units := SortedCounts(FUnits);
  SetGaps(Result, FGaps.ToArray, ALimit);
end;

/// <summary>Zählt den Kopf von AUnit als Mitglied der Art unit (#4023), wenn ihr Text mit "unit Name;" beginnt.
/// </summary>
procedure CountUnitHeader(ATally: TDocTally; const AUnit: TUnitIndex; const AFolder: string; ASource: TDocSource;
  const AInput: TDocCoverageInput);
var
  mLine: Integer;
  mDocumented: Boolean;
  mGap: TDocGap;
begin
  mLine := ASource.UnitLine;
  if mLine < 0 then
  begin
    Exit;
  end;
  mDocumented := DocumentsMember(ASource.UnitDoc);
  ATally.Add(AFolder, AUnit.UnitName, mDocumented);
  if mDocumented then
  begin
    Exit;
  end;
  mGap := Default(TDocGap);
  mGap.Name := AUnit.UnitName;
  mGap.Kind := 'unit';
  mGap.Signature := 'unit ' + AUnit.UnitName + ';';
  mGap.FileName := TDocCoverage.RelativePath(AUnit.FileName, AInput.Root);
  mGap.Line := mLine + 1;
  if Assigned(AInput.UsageCount) then
  begin
    mGap.References := AInput.UsageCount(AUnit.UnitName);
  end;
  ATally.AddGap(mGap);
end;

class function TDocCoverage.Analyze(const AInput: TDocCoverageInput; const AOptions: TDocCoverageOptions):
  TDocCoverageResult;
var
  mTally: TDocTally;
  mSources: TObjectDictionary<string, TDocSource>;
  mUnit: TUnitIndex;
  mSymbol: TIndexSymbol;
  mFile, mFolder: string;
  mDocumented: Boolean;
begin
  mTally := TDocTally.Create(AOptions.MinReferences);
  mSources := TObjectDictionary<string, TDocSource>.Create([doOwnsValues]);
  try
    for mUnit in AInput.Units do
    begin
      if Assigned(AInput.Cancelled) and AInput.Cancelled() then
      begin
        Break;
      end;
      // Text, Zeilen und Syntaxbaum nur für die laufende Unit (samt Include-Dateien) halten: Über alle Units
      // einer Projektgruppe gesammelt belegten sie Gigabytes, bis der ganze Baum fertig war.
      mSources.Clear;
      mFolder := FolderOf(TDocCoverage.RelativePath(mUnit.FileName, AInput.Root));
      CountUnitHeader(mTally, mUnit, mFolder, SourceFor(mSources, mUnit.FileName, AInput.ReadText), AInput);
      for mSymbol in mUnit.Symbols do
      begin
        if not Counts(mSymbol, AOptions.Visibility) then
        begin
          Continue;
        end;
        mFile := mUnit.SymbolFile(mSymbol);
        mDocumented := IsDocumented(mSymbol, SourceFor(mSources, mFile, AInput.ReadText), AOptions.BodyDocs);
        mTally.Add(mFolder, mUnit.UnitName, mDocumented);
        if not mDocumented then
        begin
          mTally.AddGap(NewGap(mSymbol, TDocCoverage.RelativePath(mFile, AInput.Root), AInput.UsageCount));
        end;
      end;
    end;
    Result := mTally.ToResult(AOptions.Limit);
  finally
    mSources.Free;
    mTally.Free;
  end;
end;

class function TDocCoverage.FromIndex(const AIndex: ISymbolIndex; const AFolder: string;
  const AFiles: TArray<string>; const ARoot: string; const AReadText: TDocumentReadText;
  const AOptions: TDocCoverageOptions): TDocCoverageResult;
var
  mInput: TDocCoverageInput;
  mIndex: ISymbolIndex;
begin
  mIndex := AIndex;
  mInput := Default(TDocCoverageInput);
  mInput.Units := TDocCoverage.Select(AIndex.Units, AFolder, AFiles);
  mInput.Root := ARoot;
  mInput.ReadText := AReadText;
  mInput.UsageCount :=
    function(const AName: string): Integer
    begin
      Result := mIndex.UsageCount(AName);
    end;
  Result := TDocCoverage.Analyze(mInput, AOptions);
end;

end.
