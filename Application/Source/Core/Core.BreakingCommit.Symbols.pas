/// <summary>Findet die Symbole, die ein Commit geändert hat und die im Aufrufpfad der gesuchten Tests liegen.</summary>
/// <remarks>
/// Host-Rolle Core: geänderte Symbole des Verursachers für find_breaking_commit (#3932).
///
/// Weg: "git diff -U0" des Commits gegen seinen ersten Vorgänger gibt die geänderten Zeilen, TAffectedTests.MapPascal
/// ordnet sie in der Fassung des Commits den Symbolen zu. Zeilen dieser Fassung passen nicht zum jetzigen Stand,
/// deshalb sucht der Symbolindex dieselben Symbole nach Typ und Name wieder; was es nicht mehr gibt, entfällt. Bleibt
/// ein Symbol, das über TImpactAnalysis einen der gesuchten Tests erreicht; sein Pfad ist wie seine Zeile der des
/// jetzigen Stands. Die Vorsätze a/ und b/ stehen fest im Aufruf: Mit diff.noprefix des Benutzers fehlten sie, und
/// keine Datei würde erkannt.
///
/// Nur Pascal-Quellen; Formulare, uses und initialization nennen kein Symbol. Ein Fehler von Git (erster Commit ohne
/// Vorgänger, Datei nicht lesbar) ergibt keine Symbole statt eines Fehlers: Die Suche selbst ist da schon fertig.
/// </remarks>
unit Core.BreakingCommit.Symbols;

interface

uses
  Atlas.Common.Semantics.Impact,
  Core.AffectedTests,
  Core.BreakingCommit,
  Core.CheckCi;

type
  /// <summary>Woraus die Suche liest.</summary>
  TBreakingCommitSymbolSources = record
    /// <summary>Zugang zu Git.</summary>
    Git: TCheckCiGit;
    /// <summary>Namensauflösung, Symbolindex und Dateitexte des jetzigen Stands.</summary>
    Current: TCoreAffectedSources;
    /// <summary>Projektdateien, in denen die Analyse Verweise sucht.</summary>
    Files: TArray<string>;
    /// <summary>Tiefe, Treffersicherheit, Testunits und Zeitlimit.</summary>
    Options: TImpactOptions;
  end;

  /// <summary>Suche nach den geänderten Symbolen im Aufrufpfad.</summary>
  TBreakingCommitSymbolSearch = class
  public const
    /// <summary>Höchstzahl der genannten Symbole; die nächsten am Test zuerst.</summary>
    cMaxSymbols = 10;
  public
    /// <summary>Symbole, die ACommit im Repository ARoot geändert hat und die einen der Tests ATests
    /// (Unit.Fixture.Methode oder Unit.Fixture) erreichen, der kürzeste Weg zuerst.</summary>
    class function Find(const ASources: TBreakingCommitSymbolSources; const ARoot, ACommit: string;
      const ATests: TArray<string>): TArray<TBreakingCommitSymbol>; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Common.History.ChangedFiles,
  Atlas.Common.History.Commits,
  Atlas.Common.Index.Contract,
  Atlas.Common.Projects.Paths,
  Atlas.Common.Semantics.Hierarchies,
  Atlas.Common.Testing.AffectedTests,
  Atlas.Common.Testing.AffectedTests.Types,
  Atlas.Text.Lines;

const
  /// <summary>Endung der Dateien, deren Symbole gesucht werden.</summary>
  cPascalExt = '.pas';

type
  /// <summary>Gefundenes Symbol mit seinem Abstand zum nächsten der gesuchten Tests.</summary>
  TReachingSymbol = record
    /// <summary>Das Symbol.</summary>
    Symbol: TBreakingCommitSymbol;
    /// <summary>Aufrufe bis zum nächsten der Tests.</summary>
    Level: Integer;
    /// <summary>Platz in der Reihenfolge des Diffs, für gleiche Abstände.</summary>
    Order: Integer;
  end;

  /// <summary>Eine Suche: sammelt die Symbole im jetzigen Stand und ordnet sie nach ihrem Abstand.</summary>
  TSymbolSearchRun = class
  private
    /// <summary>Woraus die Suche liest.</summary>
    FSources: TBreakingCommitSymbolSources;
    /// <summary>Wurzel des Repositorys.</summary>
    FRoot: string;
    /// <summary>Der untersuchte Commit.</summary>
    FCommit: string;
    /// <summary>Geänderte Symbole im jetzigen Stand.</summary>
    FItems: TArray<THierarchyItem>;
    /// <summary>Merkt AItem, wenn es noch nicht in der Liste steht.</summary>
    procedure AddItem(const AItem: THierarchyItem);
    /// <summary>Sucht das Symbol der Änderung AChange im jetzigen Stand.</summary>
    procedure AddCurrent(const AChange: TAffectedChange);
    /// <summary>Ordnet die geänderten Zeilen einer Datei in der Fassung des Commits zu.</summary>
    procedure AddFile(const ALines: TChangedLines);
  public
    /// <summary>Suche in ASources nach ACommit im Repository ARoot.</summary>
    constructor Create(const ASources: TBreakingCommitSymbolSources; const ARoot, ACommit: string);
    /// <summary>Symbole, die einen Test aus ATests erreichen.</summary>
    function Execute(const ATests: TArray<string>): TArray<TBreakingCommitSymbol>;
  end;

/// <summary>Kürzester Weg in AFound zu einem der gesuchten Tests; False, wenn keiner erreicht wird.</summary>
function LevelOf(const AFound: TImpactResult; const AWanted: TArray<string>; out ALevel: Integer): Boolean;
var
  mTest: TImpactTest;
begin
  Result := False;
  ALevel := 0;
  for mTest in AFound.Tests do
  begin
    if TCoreAffectedTests.IsWanted(mTest.Name, AWanted) and (not Result or (mTest.Level < ALevel)) then
    begin
      ALevel := mTest.Level;
      Result := True;
    end;
  end;
end;

/// <summary>Ordnet nach dem Abstand zum Test, bei Gleichstand nach der Reihenfolge im Diff.</summary>
procedure SortByLevel(var AFound: TArray<TReachingSymbol>);
begin
  TArray.Sort<TReachingSymbol>(AFound, TComparer<TReachingSymbol>.Construct(
    function(const ALeft, ARight: TReachingSymbol): Integer
    begin
      Result := ALeft.Level - ARight.Level;
      if Result = 0 then
      begin
        Result := ALeft.Order - ARight.Order;
      end;
    end));
end;

/// <summary>Symbole aus AFound ohne Doppelte, höchstens cMaxSymbols. Der Index nennt eine Methode mit Deklaration und
/// Umsetzung; die Deklaration steht vorn und bleibt.</summary>
function DistinctSymbols(const AFound: TArray<TReachingSymbol>): TArray<TBreakingCommitSymbol>;
var
  mFound: TReachingSymbol;
  mSeen: TDictionary<string, Boolean>;
begin
  Result := nil;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mFound in AFound do
    begin
      if (Length(Result) < TBreakingCommitSymbolSearch.cMaxSymbols) and
        mSeen.TryAdd(UpperCase(mFound.Symbol.FileName + '|' + mFound.Symbol.Name), True) then
      begin
        Result := Result + [mFound.Symbol];
      end;
    end;
  finally
    mSeen.Free;
  end;
end;

{ TSymbolSearchRun }

constructor TSymbolSearchRun.Create(const ASources: TBreakingCommitSymbolSources; const ARoot, ACommit: string);
begin
  inherited Create;
  FSources := ASources;
  FRoot := ARoot;
  FCommit := ACommit;
end;

procedure TSymbolSearchRun.AddItem(const AItem: THierarchyItem);
var
  mItem: THierarchyItem;
begin
  for mItem in FItems do
  begin
    if SameText(mItem.FileName, AItem.FileName) and
      (mItem.SelectionRange.StartPos.Line = AItem.SelectionRange.StartPos.Line) and
      (mItem.SelectionRange.StartPos.Character = AItem.SelectionRange.StartPos.Character) then
    begin
      Exit;
    end;
  end;
  FItems := FItems + [AItem];
end;

procedure TSymbolSearchRun.AddCurrent(const AChange: TAffectedChange);
var
  mUnit: TUnitIndex;
  mSymbol: TIndexSymbol;
begin
  // Verschobene Units findet der Index nur noch über ihren Namen.
  if not FSources.Current.Index.FindFile(AChange.Item.FileName, mUnit) and
    not FSources.Current.Index.FindUnit(AChange.Item.UnitName, mUnit) then
  begin
    Exit;
  end;
  for mSymbol in mUnit.Symbols do
  begin
    if SameText(mSymbol.Name, AChange.Item.Name) and SameText(mSymbol.Container, AChange.Item.Container) then
    begin
      AddItem(THierarchies.ItemOf(mUnit.UnitName, mUnit.FileName, mSymbol));
    end;
  end;
end;

procedure TSymbolSearchRun.AddFile(const ALines: TChangedLines);
var
  mText: string;
  mChange: TAffectedChange;
begin
  if not SameText(ExtractFileExt(ALines.Path), cPascalExt) or
    not FSources.Git(FRoot, ['show', FCommit + ':' + ALines.Path], mText) then
  begin
    Exit;
  end;
  for mChange in TAffectedTests.MapPascal(TChangedFiles.FullPath(FRoot, ALines.Path), mText, ALines) do
  begin
    if mChange.Kind = TAffectedChangeKind.Symbol then
    begin
      AddCurrent(mChange);
    end;
  end;
end;

function TSymbolSearchRun.Execute(const ATests: TArray<string>): TArray<TBreakingCommitSymbol>;
var
  mDiff: string;
  mLines: TChangedLines;
  mResults: TArray<TImpactResult>;
  mReaching: TArray<TReachingSymbol>;
  mFound: TReachingSymbol;
  mIndex: Integer;
begin
  Result := nil;
  if not FSources.Git(FRoot, TArray<string>.Create('diff', '-U0', '-M') + TSymbolCommits.PatchOptions +
    TArray<string>.Create(FCommit + '^', FCommit), mDiff) then
  begin
    Exit;
  end;
  for mLines in TChangedFiles.ParseHunks(TTextLines.SplitLines(mDiff)) do
  begin
    AddFile(mLines);
  end;
  if FItems = nil then
  begin
    Exit;
  end;
  mResults := TImpactAnalysis.AnalyzeEach(FSources.Current.Resolver, FSources.Current.Index, FItems,
    TImpactSources.Create(FSources.Files, FSources.Current.ReadText), FSources.Options, nil);
  mReaching := nil;
  for mIndex := 0 to High(mResults) do
  begin
    if LevelOf(mResults[mIndex], ATests, mFound.Level) then
    begin
      mFound.Symbol.Name := FItems[mIndex].QualifiedName;
      mFound.Symbol.FileName := TProjectPaths.RelativeTo(FRoot, FItems[mIndex].FileName).Replace('\', '/');
      mFound.Symbol.Line := FItems[mIndex].SelectionRange.StartPos.Line + 1;
      mFound.Order := mIndex;
      mReaching := mReaching + [mFound];
    end;
  end;
  SortByLevel(mReaching);
  Result := DistinctSymbols(mReaching);
end;

{ TBreakingCommitSymbolSearch }

class function TBreakingCommitSymbolSearch.Find(const ASources: TBreakingCommitSymbolSources; const ARoot,
  ACommit: string; const ATests: TArray<string>): TArray<TBreakingCommitSymbol>;
var
  mRun: TSymbolSearchRun;
begin
  mRun := TSymbolSearchRun.Create(ASources, ARoot, ACommit);
  try
    Result := mRun.Execute(ATests);
  finally
    mRun.Free;
  end;
end;

end.
