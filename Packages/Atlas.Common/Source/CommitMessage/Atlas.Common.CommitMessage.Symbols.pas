/// <summary>Ordnet eine geänderte Datei den neuen, geänderten und entfernten Symbolen zu (Vorschlag einer
/// Commit-Nachricht, #2587).</summary>
/// <remarks>
/// Zuordnung für den Vorschlag einer Commit-Nachricht (#2587). Beide Stände einer Datei kommen vom Aufrufer (Git
/// oder SVN), die geänderten Zeilen bestimmt TTextDiff, so sieht das Ergebnis für beide Versionsverwaltungen
/// gleich aus.
///
/// - Neu und entfernt: Symbole des Index (Typen, Methoden, Routinen, Felder, Konstanten …), die es nur im neuen
///   bzw. nur im alten Stand gibt. Mitglieder eines neuen bzw. entfernten Typs erscheinen nicht einzeln.
/// - Geändert: die Zuordnung geänderter Zeilen zu Symbolen der betroffenen Tests (TAffectedTests.MapPascal).
///   Verglichen werden die Zeilen ohne Kommentare und Einrückung, so zählen Leerzeilen, Kommentare und Einrückung
///   nicht. Ein eingefügter bzw. entfernter Block wird wie bei git so weit wie möglich nach unten geschoben, damit
///   ein angehängtes "end;" nicht der Routine davor zugeschlagen wird. Liegt die Änderung außerhalb jedes Symbols
///   (uses, initialization), gilt die Unit als geändert (WholeUnit).
/// - .dfm/.fmx: die Formularklasse der gleichnamigen Unit; .inc: die Datei als Ganzes.
/// - Umbenannte oder verschobene Datei: verglichen mit dem Stand unter dem alten Namen, dazu der alte Name (OldName).
/// - Gelöschte Datei: ihre Typen und Routinen als entfernt, Name der Unit aus dem alten Stand (Removed).
/// Felder, Konstanten, Variablen, Properties und Enum-Werte sind Member und werden in der Nachricht nur gezählt.
/// </remarks>
unit Atlas.Common.CommitMessage.Symbols;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Neu, geändert oder entfernt.</summary>
  TCommitSymbolState = (Added, Changed, Removed);
{$SCOPEDENUMS OFF}

  /// <summary>Eine geänderte Datei mit beiden Ständen.</summary>
  TCommitFile = record
    FileName: string;
    /// <summary>Stand vor der Änderung; leer bei einer neuen Datei.</summary>
    OldText: string;
    /// <summary>False: die Datei ist neu.</summary>
    HasOld: Boolean;
    NewText: string;
    /// <summary>True: die Datei gibt es nicht mehr, NewText ist leer.</summary>
    IsRemoved: Boolean;
    /// <summary>Bisheriger Dateiname einer umbenannten oder verschobenen Datei, sonst ''.</summary>
    OldFileName: string;
    /// <summary>Geänderte Datei AFileName mit dem alten Stand AOldText und dem neuen ANewText.</summary>
    class function Changed(const AFileName, AOldText, ANewText: string): TCommitFile; static;
    /// <summary>Neue Datei AFileName mit dem Text ANewText.</summary>
    class function Added(const AFileName, ANewText: string): TCommitFile; static;
    /// <summary>Gelöschte Datei AFileName mit dem letzten Stand AOldText.</summary>
    class function Removed(const AFileName, AOldText: string): TCommitFile; static;
    /// <summary>Von AOldFileName nach AFileName umbenannte oder verschobene Datei mit beiden Ständen; ohne Änderung
    /// am Inhalt dürfen beide Texte leer sein.</summary>
    class function Moved(const AOldFileName, AFileName, AOldText, ANewText: string): TCommitFile; static;
    /// <summary>Dateiname ohne Ordner (Trenner / und \, unabhängig von der Plattform).</summary>
    function BaseName: string;
  end;

  /// <summary>Ein Symbol der Commit-Nachricht.</summary>
  TCommitSymbol = record
    /// <summary>Name wie deklariert, bei Mitgliedern samt Typ (TFoo.Bar).</summary>
    Name: string;
    State: TCommitSymbolState;
    /// <summary>Feld, Konstante, Variable, Property oder Enum-Wert: wird nur gezählt.</summary>
    Member: Boolean;
  end;

  /// <summary>Geänderte Symbole einer Unit (bzw. eines Formulars oder einer Include-Datei).</summary>
  TCommitUnit = record
    /// <summary>Name der Unit; bei Include-Dateien der Dateiname.</summary>
    UnitName: string;
    FileName: string;
    Symbols: TArray<TCommitSymbol>;
    /// <summary>Geändert, ohne dass sich ein Symbol zuordnen lässt (uses, initialization, Include-Datei).</summary>
    WholeUnit: Boolean;
    /// <summary>Die Änderung betrifft das Formular (.dfm, .fmx).</summary>
    Form: Boolean;
    /// <summary>Die Datei ist gelöscht; WholeUnit heißt dann: gelöscht, ohne Symbole zu nennen.</summary>
    Removed: Boolean;
    /// <summary>Bisheriger Name einer umbenannten Unit; gleich UnitName, wenn nur der Ordner ein anderer ist; ''
    /// ohne Umbenennung und bei Formularen, die der Unit folgen.</summary>
    OldName: string;
  end;

  /// <summary>Zuordnung einer geänderten Datei zu Symbolen.</summary>
  TCommitSymbols = class
  public
    /// <summary>Symbole von AFile in AUnit; False für Dateien, die keine Pascal-, Formular- oder Include-Datei
    /// sind.</summary>
    class function TryOf(const AFile: TCommitFile; out AUnit: TCommitUnit): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.History.ChangedFiles,
  Atlas.Common.Testing.AffectedTests,
  Atlas.Common.Testing.AffectedTests.Types,
  Atlas.Text.Diff,
  Atlas.Text.Lines;

type
  /// <summary>Zuordnung einer Pascal-Datei: Symbole beider Stände nach Schlüssel.</summary>
  TCommitPascal = class
  private
    /// <summary>Die Datei mit beiden Ständen.</summary>
    FFile: TCommitFile;
    /// <summary>Symbole des alten Stands nach KeyOf.</summary>
    FOld: TDictionary<string, TIndexSymbol>;
    /// <summary>Symbole des neuen Stands nach KeyOf.</summary>
    FNew: TDictionary<string, TIndexSymbol>;
    /// <summary>Schon aufgenommene Namen (klein geschrieben).</summary>
    FSeen: TDictionary<string, Boolean>;
    /// <summary>Ergebnis, das Map aufbaut.</summary>
    FUnit: TCommitUnit;
    /// <summary>Schlüssel eines Symbols: Container.Name klein geschrieben.</summary>
    class function KeyOf(const AContainer, AName: string): string; static;
    /// <summary>Symbole von AIndex (ohne die aus Include-Dateien) in ASymbols.</summary>
    class procedure Fill(ASymbols: TDictionary<string, TIndexSymbol>; const AIndex: TUnitIndex); static;
    /// <summary>Nimmt das Symbol AName einmal auf.</summary>
    procedure Add(const AName: string; AState: TCommitSymbolState; AMember: Boolean);
    /// <summary>Symbole aus AIndex, die es in AOther nicht gibt (ohne Mitglieder eines ebensolchen Typs).</summary>
    procedure AddOnlyIn(const AIndex: TUnitIndex; AOther: TDictionary<string, TIndexSymbol>;
      AState: TCommitSymbolState);
    /// <summary>Symbole beider Stände, deren Zeilen sich geändert haben.</summary>
    procedure AddChanged;
    /// <summary>Geänderte Zeilen des neuen Stands, ohne Kommentare und Einrückung verglichen.</summary>
    function ChangedLines: TChangedLines;
  public
    /// <summary>Zuordnung für die Pascal-Datei AFile.</summary>
    constructor Create(const AFile: TCommitFile);
    destructor Destroy; override;
    /// <summary>Neue, geänderte und entfernte Symbole der Datei.</summary>
    function Map: TCommitUnit;
  end;

/// <summary>Je Zeile die Tokens ohne Kommentare, durch ein Leerzeichen getrennt.</summary>
function CodeLines(const AText: string): TArray<string>;
var
  mToken: TPascalToken;
  mLine: Integer;
begin
  Result := nil;
  SetLength(Result, Length(TTextLines.SplitLines(AText)));
  for mToken in TPascalLexer.Tokenize(AText) do
  begin
    mLine := mToken.StartPos.Line;
    if (mToken.Kind = TPascalTokenKind.Comment) or (mLine < 0) or (mLine > High(Result)) then
    begin
      Continue;
    end;
    if Result[mLine] <> '' then
    begin
      Result[mLine] := Result[mLine] + ' ';
    end;
    Result[mLine] := Result[mLine] + mToken.Text;
  end;
end;

/// <summary>Schiebt den Block ab AStart mit ACount Zeilen von ALines nach unten, solange seine erste Zeile der
/// Zeile hinter ihm gleicht; AOtherStart (Stelle auf der anderen Seite) wandert mit, ALimit: Anfang des nächsten
/// Blocks.</summary>
procedure SlideDown(var AStart, AOtherStart: Integer; ACount, ALimit: Integer; const ALines: TArray<string>);
begin
  while (AStart + ACount < ALimit) and (ALines[AStart] = ALines[AStart + ACount]) do
  begin
    Inc(AStart);
    Inc(AOtherStart);
  end;
end;

/// <summary>Geänderte Blöcke von AOld nach ANew, eingefügte und entfernte Blöcke nach unten geschoben.</summary>
function SlidHunks(const AOld, ANew: TArray<string>): TArray<TTextLineHunk>;
var
  mIndex, mOldLimit, mNewLimit: Integer;
begin
  Result := TTextDiff.Hunks(AOld, ANew);
  for mIndex := 0 to High(Result) do
  begin
    mOldLimit := Length(AOld);
    mNewLimit := Length(ANew);
    if mIndex < High(Result) then
    begin
      mOldLimit := Result[mIndex + 1].OldStart;
      mNewLimit := Result[mIndex + 1].NewStart;
    end;
    if (Result[mIndex].OldCount = 0) and (Result[mIndex].NewCount > 0) then
    begin
      SlideDown(Result[mIndex].NewStart, Result[mIndex].OldStart, Result[mIndex].NewCount, mNewLimit, ANew);
    end
    else if (Result[mIndex].NewCount = 0) and (Result[mIndex].OldCount > 0) then
    begin
      SlideDown(Result[mIndex].OldStart, Result[mIndex].NewStart, Result[mIndex].OldCount, mOldLimit, AOld);
    end;
  end;
end;

/// <summary>Wird in der Nachricht nur gezählt.</summary>
function IsMember(AKind: TIndexSymbolKind): Boolean;
begin
  Result := AKind in [TIndexSymbolKind.EnumMember, TIndexSymbolKind.Constant, TIndexSymbolKind.Variable,
    TIndexSymbolKind.Field, TIndexSymbolKind.Property_];
end;

{ TCommitFile }

class function TCommitFile.Changed(const AFileName, AOldText, ANewText: string): TCommitFile;
begin
  Result := Default(TCommitFile);
  Result.FileName := AFileName;
  Result.OldText := AOldText;
  Result.HasOld := True;
  Result.NewText := ANewText;
end;

class function TCommitFile.Added(const AFileName, ANewText: string): TCommitFile;
begin
  Result := Changed(AFileName, '', ANewText);
  Result.HasOld := False;
end;

class function TCommitFile.Removed(const AFileName, AOldText: string): TCommitFile;
begin
  Result := TCommitFile.Changed(AFileName, AOldText, '');
  Result.IsRemoved := True;
end;

class function TCommitFile.Moved(const AOldFileName, AFileName, AOldText, ANewText: string): TCommitFile;
begin
  Result := TCommitFile.Changed(AFileName, AOldText, ANewText);
  Result.OldFileName := AOldFileName;
end;

/// <summary>AFileName ohne Ordner (Trenner / und \).</summary>
function WithoutFolder(const AFileName: string): string;
begin
  Result := Copy(AFileName, LastDelimiter('/\', AFileName) + 1, MaxInt);
end;

function TCommitFile.BaseName: string;
begin
  Result := WithoutFolder(FileName);
end;

{ TCommitPascal }

constructor TCommitPascal.Create(const AFile: TCommitFile);
begin
  inherited Create;
  FFile := AFile;
  FOld := TDictionary<string, TIndexSymbol>.Create;
  FNew := TDictionary<string, TIndexSymbol>.Create;
  FSeen := TDictionary<string, Boolean>.Create;
end;

destructor TCommitPascal.Destroy;
begin
  FSeen.Free;
  FNew.Free;
  FOld.Free;
  inherited;
end;

class function TCommitPascal.KeyOf(const AContainer, AName: string): string;
begin
  Result := LowerCase(TIndexSymbol.QualifiedOf(AContainer, AName));
end;

class procedure TCommitPascal.Fill(ASymbols: TDictionary<string, TIndexSymbol>; const AIndex: TUnitIndex);
var
  mSymbol: TIndexSymbol;
begin
  for mSymbol in AIndex.Symbols do
  begin
    // Symbole aus Include-Dateien gehören zu deren Änderung.
    if mSymbol.FileName = '' then
    begin
      ASymbols.AddOrSetValue(KeyOf(mSymbol.Container, mSymbol.Name), mSymbol);
    end;
  end;
end;

procedure TCommitPascal.Add(const AName: string; AState: TCommitSymbolState; AMember: Boolean);
var
  mSymbol: TCommitSymbol;
begin
  if FSeen.ContainsKey(LowerCase(AName)) then
  begin
    Exit;
  end;
  FSeen.Add(LowerCase(AName), True);
  mSymbol.Name := AName;
  mSymbol.State := AState;
  mSymbol.Member := AMember;
  FUnit.Symbols := FUnit.Symbols + [mSymbol];
end;

procedure TCommitPascal.AddOnlyIn(const AIndex: TUnitIndex; AOther: TDictionary<string, TIndexSymbol>;
  AState: TCommitSymbolState);
var
  mSymbol: TIndexSymbol;
begin
  for mSymbol in AIndex.Symbols do
  begin
    if (mSymbol.FileName <> '') or AOther.ContainsKey(KeyOf(mSymbol.Container, mSymbol.Name)) then
    begin
      Continue;
    end;
    // Mitglieder eines Typs, der selbst neu bzw. entfernt ist, nennt der Typ.
    if (mSymbol.Container <> '') and not AOther.ContainsKey(LowerCase(mSymbol.Container)) then
    begin
      Continue;
    end;
    Add(TIndexSymbol.QualifiedOf(mSymbol.Container, mSymbol.Name), AState, IsMember(mSymbol.Kind));
  end;
end;

/// <summary>Zeile, für die die Zeile AIndex zählt: ein Attribut wie [Test] zählt für die Deklaration darunter, nicht
/// für die Klasse.</summary>
function DecoratedLine(const ALines: TArray<string>; AIndex: Integer): Integer;
begin
  Result := AIndex;
  while (Result < High(ALines)) and ALines[Result].StartsWith('[') and ALines[Result].EndsWith(']') do
  begin
    Inc(Result);
  end;
end;

function TCommitPascal.ChangedLines: TChangedLines;
var
  mHunk: TTextLineHunk;
  mSpan: TLineSpan;
  mNew: TArray<string>;
  mLine: Integer;
begin
  Result := Default(TChangedLines);
  mNew := CodeLines(FFile.NewText);
  for mHunk in SlidHunks(CodeLines(FFile.OldText), mNew) do
  begin
    if mHunk.NewCount = 0 then
    begin
      Result.Gaps := Result.Gaps + [mHunk.NewStart];
      Continue;
    end;
    for mLine := mHunk.NewStart to mHunk.NewStart + mHunk.NewCount - 1 do
    begin
      mSpan.First := DecoratedLine(mNew, mLine);
      mSpan.Last := mSpan.First;
      Result.Spans := Result.Spans + [mSpan];
    end;
  end;
end;

procedure TCommitPascal.AddChanged;
var
  mChange: TAffectedChange;
begin
  for mChange in TAffectedTests.MapPascal(FFile.FileName, FFile.NewText, ChangedLines) do
  begin
    if mChange.Kind = TAffectedChangeKind.WholeUnit then
    begin
      FUnit.WholeUnit := True;
    end
    else if FOld.ContainsKey(KeyOf(mChange.Item.Container, mChange.Item.Name)) then
    begin
      Add(mChange.Item.QualifiedName, TCommitSymbolState.Changed, IsMember(mChange.Item.SymbolKind));
    end;
  end;
end;

function TCommitPascal.Map: TCommitUnit;
var
  mOld, mNew: TUnitIndex;
begin
  FUnit := Default(TCommitUnit);
  FUnit.FileName := FFile.FileName;
  mNew := TIndexExtractor.ExtractText(FFile.NewText, FFile.FileName, nil);
  Fill(FNew, mNew);
  mOld := Default(TUnitIndex);
  if FFile.HasOld then
  begin
    mOld := TIndexExtractor.ExtractText(FFile.OldText, FFile.FileName, nil);
    Fill(FOld, mOld);
  end;
  FUnit.UnitName := mNew.UnitName;
  if FFile.IsRemoved then
  begin
    FUnit.UnitName := mOld.UnitName;
  end;
  FUnit.OldName := mOld.UnitName;
  if FUnit.UnitName = '' then
  begin
    FUnit.UnitName := ChangeFileExt(FFile.BaseName, '');
    FUnit.OldName := ChangeFileExt(WithoutFolder(FFile.OldFileName), '');
  end;
  if FFile.OldFileName = '' then
  begin
    FUnit.OldName := '';
  end;
  AddOnlyIn(mNew, FOld, TCommitSymbolState.Added);
  // Eine gelöschte Datei gilt als Ganzes; ihre Symbole gibt es alle nur noch im alten Stand.
  FUnit.WholeUnit := FFile.IsRemoved;
  if FFile.HasOld and not FFile.IsRemoved then
  begin
    AddChanged;
  end;
  if FFile.HasOld then
  begin
    AddOnlyIn(mOld, FNew, TCommitSymbolState.Removed);
  end;
  // Entfernte Routinen hinterlassen eine Lücke, die MapPascal der Unit zuschreibt; dann genügt das Symbol.
  FUnit.WholeUnit := FUnit.WholeUnit and (FUnit.Symbols = nil);
  Result := FUnit;
end;

{ TCommitSymbols }

function FormUnit(const AFile: TCommitFile): TCommitUnit;
var
  mClass: string;
  mSymbol: TCommitSymbol;
begin
  Result := Default(TCommitUnit);
  Result.FileName := AFile.FileName;
  Result.UnitName := ChangeFileExt(AFile.BaseName, '');
  Result.Form := True;
  // Folgt das Formular nur seiner Unit, nennt es schon deren Zeile.
  if (AFile.OldFileName <> '') and (AFile.OldText = AFile.NewText) then
  begin
    Exit;
  end;
  mClass := TAffectedTests.FormClass(AFile.NewText);
  if AFile.IsRemoved then
  begin
    mClass := TAffectedTests.FormClass(AFile.OldText);
  end;
  if mClass = '' then
  begin
    Result.WholeUnit := True;
    Exit;
  end;
  mSymbol.Name := mClass;
  mSymbol.State := TCommitSymbolState.Changed;
  if AFile.IsRemoved then
  begin
    mSymbol.State := TCommitSymbolState.Removed;
  end
  else if not AFile.HasOld then
  begin
    mSymbol.State := TCommitSymbolState.Added;
  end;
  mSymbol.Member := False;
  Result.Symbols := [mSymbol];
end;

class function TCommitSymbols.TryOf(const AFile: TCommitFile; out AUnit: TCommitUnit): Boolean;
var
  mExt: string;
  mPascal: TCommitPascal;
begin
  AUnit := Default(TCommitUnit);
  mExt := LowerCase(ExtractFileExt(AFile.FileName));
  Result := True;
  if (mExt = '.pas') or (mExt = '.dpr') or (mExt = '.dpk') then
  begin
    mPascal := TCommitPascal.Create(AFile);
    try
      AUnit := mPascal.Map;
    finally
      mPascal.Free;
    end;
  end
  else if (mExt = '.dfm') or (mExt = '.fmx') then
  begin
    AUnit := FormUnit(AFile);
  end
  else if mExt = '.inc' then
  begin
    AUnit.FileName := AFile.FileName;
    AUnit.UnitName := AFile.BaseName;
    AUnit.OldName := WithoutFolder(AFile.OldFileName);
    AUnit.WholeUnit := (AFile.OldFileName = '') or (AFile.OldText <> AFile.NewText);
  end
  else
  begin
    Result := False;
  end;
  AUnit.Removed := AFile.IsRemoved;
end;

end.
