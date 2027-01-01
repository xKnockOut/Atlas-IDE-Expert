/// <summary>Auflösungsgüte je Unit: Verwendungen eindeutig, unsicher oder nicht aufgelöst, mit Gründen.</summary>
/// <remarks>
/// Auflösungsgüte je Unit (#3958, get_index_coverage section=resolution): Wie viele Verwendungen einer Unit löst der
/// Namensauflöser eindeutig auf, wie viele nur unsicher und wie viele gar nicht, und warum. get_index_coverage
/// section=gaps (#2993) nennt Units, die im Index ganz fehlen; dies ist der Blick dazwischen.
///
/// Verwendung heißt dasselbe wie im Verwendungs-Index (#492, CollectUsages im Extractor): jeder Bezeichner außer an
/// einer Deklarationsstelle, ohne Schlüsselwörter, Direktiven, Self und Result. Typverweise zählen mit.
///
/// Einstufung wie bei find_references (#1119, TReferenceClassifier), aber für jede Verwendung statt für ein Symbol:
/// - eindeutig: der Auflöser findet eine Deklaration (TDefinitions.TargetsOf nicht leer),
/// - unsicher: er findet eine, aber die Stelle steht in einem inaktiven {$IFDEF}-Zweig oder die Überladung ist nicht
///   eindeutig (ResolveAll mit mehreren gleich guten Kandidaten; nur bei Routinen),
/// - unaufgelöst: keine Deklaration (find_references: Grund „unresolved“ bzw. „inactiveBranch“); der Grund wird
///   genauer bestimmt: inaktiver Zweig, Mitglied eines Typparameters (Generika), Mitglied eines Ausdrucks mit
///   unbekanntem Typ (Variant, untypisierter Zeiger, Ergebnis eines Aufrufs), with-Anweisung, fehlende Unit aus
///   uses (section=gaps), sonst unbekannter Bezeichner. Ein Mitglied eines unaufgelösten Empfängers übernimmt dessen
///   Grund; das Mitglied einer Variablen, deren deklarierter Typ nicht auflöst, während eine Unit aus uses fehlt,
///   zählt als fehlende Unit (U.Speichern mit U: TAusFehlenderUnit).
/// Text-Treffer (Namen in String-Literalen) sind keine Verwendung und kommen nicht vor.
///
/// Die Gründe bestimmt der Verwendungs-Index nicht beim Aufbau; die Zählung liest jede Unit des Bereichs, parst sie
/// und löst jede Verwendung einmal auf; im Server läuft sie dafür im Hintergrund (Core.IndexResolutionStatus) und
/// lässt sich über Cancelled abbrechen. Mit Memory zählt sie nur Units, deren Eingaben sich seit der letzten Zählung
/// geändert haben. Ausgabe: Atlas.Common.Semantics.ResolutionCoverage.Report.</remarks>
unit Atlas.Common.Semantics.ResolutionCoverage;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.InactiveRegions,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Coverage,
  Atlas.Common.Semantics.NameResolver;

type
{$SCOPEDENUMS ON}
  TResolutionLevel = (Sure, Uncertain, Unresolved);
  /// <summary>Warum eine Verwendung unsicher oder unaufgelöst ist.</summary>
  TResolutionReason = (UnknownType, WithStatement, Ambiguous, Generic, InactiveBranch, MissingUnit, UnknownName);
{$SCOPEDENUMS OFF}

  TResolutionCounts = array[TResolutionReason] of Integer;

  /// <summary>Einstufung einer Verwendung; Reason gilt nur, wenn Level nicht Sure ist.</summary>
  TResolutionHit = record
    Level: TResolutionLevel;
    Reason: TResolutionReason;
    /// <summary>Einstufung mit Stufe ALevel und Grund AReason.</summary>
    class function Make(ALevel: TResolutionLevel; AReason: TResolutionReason): TResolutionHit; static;
    /// <summary>Sicher aufgelöste Verwendung (ohne Grund).</summary>
    class function Sure: TResolutionHit; static;
  end;

  /// <summary>Zählung einer Unit oder (UnitName = '') des ganzen Bereichs.</summary>
  TUnitResolution = record
    UnitName: string;
    FileName: string;
    Usages: Integer;
    Sure: Integer;
    Uncertain: Integer;
    Unresolved: Integer;
    /// <summary>Unsichere und unaufgelöste Verwendungen je Grund; Summe = Uncertain + Unresolved.</summary>
    Reasons: TResolutionCounts;
    /// <summary>Anteil eindeutig aufgelöster Verwendungen (0..1); 1 ohne Verwendungen.</summary>
    function Share: Double;
    /// <summary>Höchstens ACount Gründe mit Zahl > 0, die häufigsten zuerst (bei Gleichstand in der Reihenfolge
    /// von TResolutionReason).</summary>
    function TopReasons(ACount: Integer): TArray<TResolutionReason>;
    /// <summary>Zählt die Verwendung AHit nach Stufe; bei unsicheren und unaufgelösten auch ihren Grund.</summary>
    procedure Add(const AHit: TResolutionHit);
    /// <summary>Zählt AOther dazu (für die Summe).</summary>
    procedure AddCounts(const AOther: TUnitResolution);
  end;

  /// <summary>Eine geparste Unit für die Zählung.</summary>
  TResolutionSource = record
    Tree: TSyntaxTree;
    FileName: string;
    /// <summary>Inaktive Bereiche der Datei (TReferenceClassifier.InactiveOf).</summary>
    Inactive: TArray<TInactiveRegion>;
    /// <summary>Eine Unit aus ihren uses-Listen fehlt im Index (section=gaps).</summary>
    MissingUses: Boolean;
    /// <summary>Quelle aus Baum, Dateiname, inaktiven Bereichen und der Angabe, ob eine Unit aus den uses im Index
    /// fehlt.</summary>
    class function Create(ATree: TSyntaxTree; const AFileName: string; const AInactive: TArray<TInactiveRegion>;
      AMissingUses: Boolean): TResolutionSource; static;
  end;

  TResolutionCensus = class
  public
    /// <summary>Zählt die Verwendungen in ASource.Tree.</summary>
    class function Count(AResolver: TNameResolver; const AIndex: ISymbolIndex;
      const ASource: TResolutionSource): TUnitResolution; static;
    /// <summary>Einstufung des Bezeichners ATokenIndex (der eine Verwendung sein muss).</summary>
    class function Classify(AResolver: TNameResolver; const AIndex: ISymbolIndex; const ASource: TResolutionSource;
      ATokenIndex: Integer): TResolutionHit; static;
    /// <summary>Ist das Token ATokenIndex eine Verwendung (Bezeichner, keine Deklaration, kein Self/Result)?
    /// </summary>
    class function IsUsage(AResolver: TNameResolver; const ASource: TResolutionSource;
      ATokenIndex: Integer): Boolean; static;
    /// <summary>Fehlt eine Unit aus den uses-Listen der Unit AUnitName (Name oder Dateipfad) im Index?</summary>
    class function HasMissingUses(const AIndex: ISymbolIndex; const AUnitName: string;
      const ANamespaces: TArray<string>): Boolean; static;
  end;

  /// <summary>Gedächtnis der Zählung je Unit (Atlas.Common.Semantics.ResolutionCoverage.Memory): Units mit gleichen
  /// Eingaben zählt eine neue Zählung nicht noch einmal.</summary>
  IResolutionMemory = interface
    ['{5E0C7B1D-9A34-4C56-8D2B-61F7A0C3E958}']
    /// <summary>Gemerkte Zahlen der Unit AUnit mit dem Inhalt AText; False, wenn sie neu zu zählen ist.</summary>
    function Find(const AUnit: TUnitIndex; const AText: string; out ACount: TUnitResolution): Boolean;
    /// <summary>Merkt die Zahlen ACount der Unit AUnit mit dem Inhalt AText.</summary>
    procedure Remember(const AUnit: TUnitIndex; const AText: string; const ACount: TUnitResolution);
  end;

  TResolutionCoverageOptions = record
    Scope: TIndexCoverageScope;
    /// <summary>Nur diese Unit (Name oder Dateipfad); '' = alle im Bereich.</summary>
    UnitFilter: string;
    Namespaces: TArray<string>;
    /// <summary>Text einer Datei, geöffnete Dokumente zuerst; Pflicht.</summary>
    ReadText: TDocumentReadText;
    /// <summary>Quelle der Symbole je Datei (Projekt); nil = Vordefinitionen.</summary>
    SourceOf: TPascalSourceFunc;
    /// <summary>Lädt fehlende Units nach (wie bei find_references); nil = nur der Index.</summary>
    EnsureUnit: TEnsureUnitFunc;
    /// <summary>Abbruchabfrage vor und nach jeder Unit; nil = nie abbrechen. Eine Unit, nach der abgebrochen wird,
    /// zählt nicht und kommt nicht in Memory.</summary>
    Cancelled: TFunc<Boolean>;
    /// <summary>Zahlen aus einer früheren Zählung; nil = jede Unit neu zählen.</summary>
    Memory: IResolutionMemory;
    /// <summary>Vorgaben: Bereich Projekt, alle Units, ohne Namespaces und ohne Leser (ReadText muss der Aufrufer
    /// setzen).</summary>
    class function Default: TResolutionCoverageOptions; static;
  end;

  TResolutionCoverage = record
    Generation: Int64;
    /// <summary>Summe über alle gezählten Units (UnitName = '').</summary>
    Total: TUnitResolution;
    /// <summary>Schlechteste Units zuerst (kleinster Anteil, dann meiste nicht eindeutige, dann Name).</summary>
    Units: TArray<TUnitResolution>;
    /// <summary>Units im Bereich, deren Datei nicht lesbar war.</summary>
    Unreadable: Integer;
    /// <summary>Neu gezählte Units; die übrigen kamen aus TResolutionCoverageOptions.Memory.</summary>
    Counted: Integer;
    /// <summary>Die Zählung brach über TResolutionCoverageOptions.Cancelled ab; Units und Total sind unvollständig.
    /// </summary>
    Cancelled: Boolean;
  end;

  TResolutionCoverageAnalysis = class
  public
    /// <summary>Zählt je Unit im Bereich, wie viele Verwendungen sicher, unsicher oder nicht aufgelöst sind,
    /// schlechteste zuerst. Ein UnitFilter, der nichts trifft, ergibt ein leeres Ergebnis.</summary>
    class function Analyze(const AIndex: ISymbolIndex; const AOptions: TResolutionCoverageOptions):
      TResolutionCoverage; static;
  end;

implementation

uses
  System.StrUtils,
  System.Generics.Defaults,
  Atlas.Text.PathKeys,
  Atlas.Common.Pascal.Preprocessor,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Index.Usages,
  Atlas.Common.Semantics.Definitions,
  Atlas.Common.Semantics.ReferenceConfidence;

const
  cRoutineKinds = [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_, TIndexSymbolKind.Routine];
  /// <summary>Typen aus System, deren Mitglieder nie bekannt sind; auch ohne System im Index unbekannter
  /// Ausdruckstyp, nicht fehlende Unit.</summary>
  cOpaqueTypes: array[0..2] of string = ('Variant', 'OleVariant', 'Pointer');

type
  /// <summary>Eine Zählung über einen Baum: Deklarationsstellen einmal bestimmt.</summary>
  TCensusRun = class
  private
    FResolver: TNameResolver;
    FIndex: ISymbolIndex;
    FSource: TResolutionSource;
    FDeclared: TDictionary<Int64, Boolean>;
    function Tokens: TArray<TPascalToken>;
    function Ambiguous(const APosition: TTextPosition; const AResolved: TResolvedSymbol): Boolean;
    function InWith(ATokenIndex: Integer): Boolean;
    function DeclaredTypeIndex(AReceiverIndex: Integer): Integer;
    function MemberReason(AReceiverIndex: Integer): TResolutionReason;
    function UnresolvedReason(ATokenIndex: Integer): TResolutionReason;
  public
    constructor Create(AResolver: TNameResolver; const AIndex: ISymbolIndex; const ASource: TResolutionSource);
    destructor Destroy; override;
    function IsUsage(ATokenIndex: Integer): Boolean;
    function Classify(ATokenIndex: Integer): TResolutionHit;
    function Count: TUnitResolution;
  end;

function PositionKey(const APosition: TTextPosition): Int64;
begin
  Result := (Int64(APosition.Line) shl 32) or Cardinal(APosition.Character);
end;

{ TResolutionHit }

class function TResolutionHit.Make(ALevel: TResolutionLevel; AReason: TResolutionReason): TResolutionHit;
begin
  Result.Level := ALevel;
  Result.Reason := AReason;
end;

class function TResolutionHit.Sure: TResolutionHit;
begin
  Result := Make(TResolutionLevel.Sure, Low(TResolutionReason));
end;

{ TUnitResolution }

function TUnitResolution.Share: Double;
begin
  if Usages = 0 then
  begin
    Exit(1);
  end;
  Result := Sure / Usages;
end;

function TUnitResolution.TopReasons(ACount: Integer): TArray<TResolutionReason>;
var
  mReasons: TList<TResolutionReason>;
  mReason: TResolutionReason;
  mCounts: TResolutionCounts;
begin
  mCounts := Reasons;
  mReasons := TList<TResolutionReason>.Create;
  try
    for mReason := Low(TResolutionReason) to High(TResolutionReason) do
    begin
      if mCounts[mReason] > 0 then
      begin
        mReasons.Add(mReason);
      end;
    end;
    mReasons.Sort(TComparer<TResolutionReason>.Construct(
      function(const ALeft, ARight: TResolutionReason): Integer
      begin
        Result := mCounts[ARight] - mCounts[ALeft];
        if Result = 0 then
        begin
          Result := Ord(ALeft) - Ord(ARight);
        end;
      end));
    while mReasons.Count > ACount do
    begin
      mReasons.Delete(mReasons.Count - 1);
    end;
    Result := mReasons.ToArray;
  finally
    mReasons.Free;
  end;
end;

procedure TUnitResolution.Add(const AHit: TResolutionHit);
begin
  Inc(Usages);
  case AHit.Level of
    TResolutionLevel.Sure:
      Inc(Sure);
    TResolutionLevel.Uncertain:
      Inc(Uncertain);
  else
    Inc(Unresolved);
  end;
  if AHit.Level <> TResolutionLevel.Sure then
  begin
    Inc(Reasons[AHit.Reason]);
  end;
end;

procedure TUnitResolution.AddCounts(const AOther: TUnitResolution);
var
  mReason: TResolutionReason;
begin
  Inc(Usages, AOther.Usages);
  Inc(Sure, AOther.Sure);
  Inc(Uncertain, AOther.Uncertain);
  Inc(Unresolved, AOther.Unresolved);
  for mReason := Low(TResolutionReason) to High(TResolutionReason) do
  begin
    Inc(Reasons[mReason], AOther.Reasons[mReason]);
  end;
end;

{ TResolutionSource }

class function TResolutionSource.Create(ATree: TSyntaxTree; const AFileName: string;
  const AInactive: TArray<TInactiveRegion>; AMissingUses: Boolean): TResolutionSource;
begin
  Result.Tree := ATree;
  Result.FileName := AFileName;
  Result.Inactive := AInactive;
  Result.MissingUses := AMissingUses;
end;

{ TCensusRun }

constructor TCensusRun.Create(AResolver: TNameResolver; const AIndex: ISymbolIndex;
  const ASource: TResolutionSource);
var
  mSymbol: TIndexSymbol;
begin
  inherited Create;
  FResolver := AResolver;
  FIndex := AIndex;
  FSource := ASource;
  FDeclared := TDictionary<Int64, Boolean>.Create;
  // Den Baum einmal auswerten statt bei jeder Auflösung (UnpinTree im Destruktor).
  AResolver.PinTree(ASource.Tree, ASource.FileName);
  // Wie CollectUsages: Die Deklaration selbst ist keine Verwendung; Symbole aus $I-Dateien stehen woanders.
  for mSymbol in AResolver.ExtractedUnit(ASource.Tree, ASource.FileName).Symbols do
  begin
    if mSymbol.FileName = '' then
    begin
      FDeclared.AddOrSetValue(PositionKey(mSymbol.SelectionRange.StartPos), True);
    end;
  end;
end;

destructor TCensusRun.Destroy;
begin
  FResolver.UnpinTree;
  FDeclared.Free;
  inherited;
end;

function TCensusRun.Tokens: TArray<TPascalToken>;
begin
  Result := FSource.Tree.Tokens;
end;

function TCensusRun.IsUsage(ATokenIndex: Integer): Boolean;
var
  mToken: TPascalToken;
  mName: string;
begin
  if (ATokenIndex < 0) or (ATokenIndex > High(Tokens)) then
  begin
    Exit(False);
  end;
  mToken := Tokens[ATokenIndex];
  if mToken.Kind <> TPascalTokenKind.Identifier then
  begin
    Exit(False);
  end;
  mName := mToken.Text;
  if mName.StartsWith('&') then
  begin
    mName := Copy(mName, 2, MaxInt);
  end;
  Result := TIndexUsages.Counted(mName) and not FDeclared.ContainsKey(PositionKey(mToken.StartPos));
end;

function TCensusRun.Ambiguous(const APosition: TTextPosition; const AResolved: TResolvedSymbol): Boolean;
begin
  // ResolveAll nur bei Routinen: Sonst gibt es keinen zweiten gleich guten Kandidaten.
  Result := (AResolved.Kind = TResolvedKind.Symbol) and (AResolved.SymbolKind in cRoutineKinds) and
    (Length(FResolver.ResolveAll(FSource.Tree, FSource.FileName, APosition)) > 1);
end;

function TCensusRun.InWith(ATokenIndex: Integer): Boolean;
var
  mNode: TSyntaxNode;
begin
  mNode := FSource.Tree.InnermostAt(Tokens[ATokenIndex].Offset);
  while mNode <> nil do
  begin
    if mNode.Kind = TSyntaxKind.WithStatement then
    begin
      Exit(True);
    end;
    mNode := mNode.Parent;
  end;
  Result := False;
end;

function TCensusRun.DeclaredTypeIndex(AReceiverIndex: Integer): Integer;
var
  mReceiver: TResolvedSymbol;
  mIndex: Integer;
begin
  // Token des deklarierten Typs der Variablen, des Felds oder Parameters in derselben Datei (A: T); -1 ohne.
  mReceiver := FResolver.Resolve(FSource.Tree, FSource.FileName, Tokens[AReceiverIndex].StartPos);
  mIndex := -1;
  if (mReceiver.Kind <> TResolvedKind.None) and TPathKeys.Same(mReceiver.FileName, FSource.FileName) then
  begin
    mIndex := FSource.Tree.IdentifierAt(mReceiver.SelectionRange.StartPos);
  end;
  if mIndex < 0 then
  begin
    Exit(-1);
  end;
  mIndex := NextCodeAfter(Tokens, mIndex);
  // A, B: T
  while (mIndex < High(Tokens)) and Tokens[mIndex].IsSymbol(',') do
  begin
    mIndex := NextCodeAfter(Tokens, NextCodeAfter(Tokens, mIndex));
  end;
  if (mIndex >= High(Tokens)) or not Tokens[mIndex].IsSymbol(':') then
  begin
    Exit(-1);
  end;
  Result := NextCodeAfter(Tokens, mIndex);
  if (Result > High(Tokens)) or (Tokens[Result].Kind <> TPascalTokenKind.Identifier) then
  begin
    Result := -1;
  end;
end;

function TCensusRun.MemberReason(AReceiverIndex: Integer): TResolutionReason;
var
  mReceiver: TResolutionHit;
  mTypeIndex: Integer;
  mType: TResolvedSymbol;
begin
  // Empfänger ohne Namen (Aufrufergebnis, Index, Klammer): Typ des Ausdrucks unbekannt.
  if not IsUsage(AReceiverIndex) then
  begin
    Exit(TResolutionReason.UnknownType);
  end;
  mReceiver := Classify(AReceiverIndex);
  if mReceiver.Level = TResolutionLevel.Unresolved then
  begin
    Exit(mReceiver.Reason);
  end;
  // Der Typ eines Typparameters ist unbekannt (TypeOf liefert False): A: T mit T aus TBox<T>. Ein Typ aus einer
  // fehlenden Unit löst gar nicht auf.
  mTypeIndex := DeclaredTypeIndex(AReceiverIndex);
  if (mTypeIndex >= 0) and not MatchText(Tokens[mTypeIndex].Text, cOpaqueTypes) then
  begin
    mType := FResolver.Resolve(FSource.Tree, FSource.FileName, Tokens[mTypeIndex].StartPos);
    if mType.IsTypeParameter then
    begin
      Exit(TResolutionReason.Generic);
    end;
    if (mType.Kind = TResolvedKind.None) and FSource.MissingUses then
    begin
      Exit(TResolutionReason.MissingUnit);
    end;
  end;
  Result := TResolutionReason.UnknownType;
end;

function TCensusRun.UnresolvedReason(ATokenIndex: Integer): TResolutionReason;
var
  mPrevious: Integer;
begin
  mPrevious := PreviousCode(Tokens, ATokenIndex);
  if (mPrevious >= 0) and Tokens[mPrevious].IsSymbol('.') then
  begin
    Exit(MemberReason(PreviousCode(Tokens, mPrevious)));
  end;
  if InWith(ATokenIndex) then
  begin
    Exit(TResolutionReason.WithStatement);
  end;
  if FSource.MissingUses then
  begin
    Exit(TResolutionReason.MissingUnit);
  end;
  Result := TResolutionReason.UnknownName;
end;

function TCensusRun.Classify(ATokenIndex: Integer): TResolutionHit;
var
  mPosition: TTextPosition;
  mResolved: TResolvedSymbol;
  mInactive: Boolean;
  mCondition: string;
begin
  mPosition := Tokens[ATokenIndex].StartPos;
  mInactive := TReferenceClassifier.RegionAt(FSource.Inactive, mPosition, mCondition);
  mResolved := FResolver.Resolve(FSource.Tree, FSource.FileName, mPosition);
  if Length(TDefinitions.TargetsOf(FResolver, FIndex, TDefinitionQuery.Create(FSource.Tree, FSource.FileName,
    mPosition, True), mResolved)) = 0 then
  begin
    if mInactive then
    begin
      Exit(TResolutionHit.Make(TResolutionLevel.Unresolved, TResolutionReason.InactiveBranch));
    end;
    Exit(TResolutionHit.Make(TResolutionLevel.Unresolved, UnresolvedReason(ATokenIndex)));
  end;
  if mInactive then
  begin
    Exit(TResolutionHit.Make(TResolutionLevel.Uncertain, TResolutionReason.InactiveBranch));
  end;
  if Ambiguous(mPosition, mResolved) then
  begin
    Exit(TResolutionHit.Make(TResolutionLevel.Uncertain, TResolutionReason.Ambiguous));
  end;
  Result := TResolutionHit.Sure;
end;

function TCensusRun.Count: TUnitResolution;
var
  mIndex: Integer;
begin
  Result := Default(TUnitResolution);
  Result.FileName := FSource.FileName;
  for mIndex := 0 to High(Tokens) do
  begin
    if IsUsage(mIndex) then
    begin
      Result.Add(Classify(mIndex));
    end;
  end;
end;

{ TResolutionCensus }

class function TResolutionCensus.Count(AResolver: TNameResolver; const AIndex: ISymbolIndex;
  const ASource: TResolutionSource): TUnitResolution;
var
  mRun: TCensusRun;
begin
  mRun := TCensusRun.Create(AResolver, AIndex, ASource);
  try
    Result := mRun.Count;
  finally
    mRun.Free;
  end;
end;

class function TResolutionCensus.Classify(AResolver: TNameResolver; const AIndex: ISymbolIndex;
  const ASource: TResolutionSource; ATokenIndex: Integer): TResolutionHit;
var
  mRun: TCensusRun;
begin
  mRun := TCensusRun.Create(AResolver, AIndex, ASource);
  try
    Result := mRun.Classify(ATokenIndex);
  finally
    mRun.Free;
  end;
end;

class function TResolutionCensus.IsUsage(AResolver: TNameResolver; const ASource: TResolutionSource;
  ATokenIndex: Integer): Boolean;
var
  mRun: TCensusRun;
begin
  mRun := TCensusRun.Create(AResolver, nil, ASource);
  try
    Result := mRun.IsUsage(ATokenIndex);
  finally
    mRun.Free;
  end;
end;

class function TResolutionCensus.HasMissingUses(const AIndex: ISymbolIndex; const AUnitName: string;
  const ANamespaces: TArray<string>): Boolean;
begin
  Result := TIndexCoverageAnalysis.NoteFor(AIndex, AUnitName, ANamespaces, 0).Any;
end;

{ TResolutionCoverageOptions }

class function TResolutionCoverageOptions.Default: TResolutionCoverageOptions;
begin
  Result := System.Default(TResolutionCoverageOptions);
  Result.Scope := TIndexCoverageScope.Project;
end;

{ TResolutionCoverageAnalysis }

function InScope(const AUnit: TUnitIndex; AScope: TIndexCoverageScope): Boolean;
begin
  case AScope of
    TIndexCoverageScope.Project:
      Result := not AUnit.Library_;
    TIndexCoverageScope.Library_:
      Result := AUnit.Library_;
  else
    Result := True;
  end;
end;

/// <summary>Zählung der Unit AUnit aus ihrem Text AText.</summary>
function CountUnit(AResolver: TNameResolver; const AIndex: ISymbolIndex; const AUnit: TUnitIndex;
  const AText: string; const AOptions: TResolutionCoverageOptions): TUnitResolution;
var
  mTree: TSyntaxTree;
begin
  mTree := TSyntaxTreeCache.Parse(AText);
  try
    Result := TResolutionCensus.Count(AResolver, AIndex, TResolutionSource.Create(mTree, AUnit.FileName,
      TReferenceClassifier.InactiveOf(AText, TPascalPreprocessor.SourceFor(AOptions.SourceOf, AUnit.FileName)),
      TResolutionCensus.HasMissingUses(AIndex, AUnit.UnitName, AOptions.Namespaces)));
  finally
    mTree.Free;
  end;
  Result.UnitName := AUnit.UnitName;
end;

/// <summary>True, wenn der Aufrufer die Zählung nicht mehr will.</summary>
function IsCancelled(const AOptions: TResolutionCoverageOptions): Boolean;
begin
  Result := Assigned(AOptions.Cancelled) and AOptions.Cancelled();
end;

/// <summary>Zahlen ACount der Unit AUnit aus dem Gedächtnis oder neu gezählt; ACounted zählt die neuen. False, wenn
/// währenddessen abgebrochen wurde: Beim Beenden des Servers kann der Parser seine Anbieter schon verloren haben, dann
/// wären die Zahlen falsch und blieben im Gedächtnis.</summary>
function RecallOrCount(AResolver: TNameResolver; const AIndex: ISymbolIndex; const AUnit: TUnitIndex;
  const AText: string; const AOptions: TResolutionCoverageOptions; var ACounted: Integer;
  out ACount: TUnitResolution): Boolean;
begin
  if (AOptions.Memory <> nil) and AOptions.Memory.Find(AUnit, AText, ACount) then
  begin
    Exit(True);
  end;
  ACount := CountUnit(AResolver, AIndex, AUnit, AText, AOptions);
  Result := not IsCancelled(AOptions);
  if not Result then
  begin
    Exit;
  end;
  Inc(ACounted);
  if AOptions.Memory <> nil then
  begin
    AOptions.Memory.Remember(AUnit, AText, ACount);
  end;
end;

procedure SortWorstFirst(const AItems: TList<TUnitResolution>);
begin
  AItems.Sort(TComparer<TUnitResolution>.Construct(
    function(const ALeft, ARight: TUnitResolution): Integer
    begin
      if ALeft.Share < ARight.Share then
      begin
        Exit(-1);
      end;
      if ALeft.Share > ARight.Share then
      begin
        Exit(1);
      end;
      Result := (ARight.Uncertain + ARight.Unresolved) - (ALeft.Uncertain + ALeft.Unresolved);
      if Result = 0 then
      begin
        Result := CompareText(ALeft.UnitName, ARight.UnitName);
      end;
    end));
end;

/// <summary>Gehört AUnit zur Auswahl (Bereich und Filter)? AFiltered: die Unit aus dem Filter.</summary>
function Selected(const AUnit: TUnitIndex; const AOptions: TResolutionCoverageOptions;
  const AFiltered: TUnitIndex): Boolean;
begin
  if AOptions.UnitFilter <> '' then
  begin
    Result := SameText(AUnit.UnitName, AFiltered.UnitName);
  end
  else
  begin
    Result := InScope(AUnit, AOptions.Scope);
  end;
end;

class function TResolutionCoverageAnalysis.Analyze(const AIndex: ISymbolIndex;
  const AOptions: TResolutionCoverageOptions): TResolutionCoverage;
var
  mResolver: TNameResolver;
  mItems: TList<TUnitResolution>;
  mUnit, mFiltered: TUnitIndex;
  mCount: TUnitResolution;
  mText: string;
begin
  Result := Default(TResolutionCoverage);
  Result.Generation := AIndex.Generation;
  if (AOptions.UnitFilter <> '') and not TIndexCoverageAnalysis.FindByNameOrFile(AIndex, AOptions.UnitFilter,
    mFiltered) then
  begin
    Exit;
  end;
  mResolver := TNameResolver.Create(AIndex, AOptions.EnsureUnit);
  mItems := TList<TUnitResolution>.Create;
  try
    mResolver.Namespaces := AOptions.Namespaces;
    for mUnit in AIndex.Units do
    begin
      if IsCancelled(AOptions) then
      begin
        Result.Cancelled := True;
        Break;
      end;
      if not Selected(mUnit, AOptions, mFiltered) then
      begin
        Continue;
      end;
      if not AOptions.ReadText(mUnit.FileName, mText) then
      begin
        Inc(Result.Unreadable);
        Continue;
      end;
      if not RecallOrCount(mResolver, AIndex, mUnit, mText, AOptions, Result.Counted, mCount) then
      begin
        Result.Cancelled := True;
        Break;
      end;
      mItems.Add(mCount);
      Result.Total.AddCounts(mCount);
    end;
    SortWorstFirst(mItems);
    Result.Units := mItems.ToArray;
  finally
    mItems.Free;
    mResolver.Free;
  end;
end;

end.
