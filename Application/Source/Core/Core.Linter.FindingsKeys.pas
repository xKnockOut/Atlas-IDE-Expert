/// <summary>Schlüssel des Befund-Caches für --check: was eine Unit außer ihrem Text sieht, und der Stand des
/// Projekts.</summary>
/// <remarks>
/// Host-Rolle Core: Schlüssel des Befund-Caches (#3957, Teil 2) aus dem Symbolindex; dieselben Schlüssel nimmt die
/// Zählung der Auflösungsgüte (#3958, Core.IndexResolutionStatus).
/// - UnitKey: Ein Eintrag gilt für die unit-lokalen Regeln, solange gleich sind: der Text der Unit, ihre
///   Formulardatei (.dfm/.fmx), ihre Include-Dateien und für jede Unit ihrer uses-Hülle deren sichtbarer Teil
///   (TInterfaceChanges.VisibleKey: Text bis vor implementation, bei inline/Generics mit implementation), deren
///   Include- und Formulardateien (geerbte Formulare). Die Hülle ist TUsesGraph.VisibleInterfaces, die Umkehrung von
///   RecompileSet: die direkt verwendeten Units und, über deren interface-uses weitergereicht, deren Units. Eine
///   Änderung nur im implementation-Teil einer Unit ändert also nur ihren eigenen Schlüssel; eine Änderung im
///   interface-Teil auch die Schlüssel aller Units, die sie so erreichen. Dazu die Namen aller Routinen mit noreturn
///   in den Projekt-Units und den verwendeten Bibliotheks-Units: Nach ihnen richtet sich der Kontrollfluss jeder Unit,
///   die einen solchen Namen ruft.
/// - Eine Datei, die der Index nicht als Projekt-Unit kennt, hat keine bekannte Hülle: Ihr Schlüssel folgt dem Stand
///   des ganzen Projekts.
///   Der Schlüssel besteht aus dem eigenen Teil (OwnPart: Text, Formulardatei und die Ressourcendateien aus {$R …},
///   die component-palette-icon liest) und dem der Hülle, damit der Cache sagen kann, welcher von beiden sich geändert
///   hat.
/// - ProjectKey: Inhalt (Hash im Index), Formular- und Include-Dateien aller Projekt-Units; Grundlage für die
///   projektweiten Regeln, die bei jeder Änderung neu rechnen.
/// - DeclarationsKey: was die Projekt-Units deklarieren, ohne ihre Rümpfe: Text bis vor implementation und Direktiven
///   danach (TInterfaceChanges.KeysOf), uses-Listen, Symbole des implementation-Teils ohne ihre Zeilen, was der Index
///   aus Rümpfen ableitet und an der Deklaration führt (Besitz der Parameter, Verweise von inline-Routinen),
///   Formular- und Include-Dateien. Solange er gleich ist, gelten auch die Befunde der projektweiten Regeln, die
///   keine fremden Rümpfe lesen (Rules.Scopes).
/// - Bibliotheks-Units (RTL, VCL, Bibliothekspfad) zählen mit ihrem ganzen Inhalt, weil sie sich selten ändern: im
///   Schlüssel jeder Unit, die sie direkt, über ihre Hülle oder über interface-uses der Bibliothek erreicht, und
///   zusammen in ProjectKey und DeclarationsKey. Unbenutzte zählen nicht: Der Server lädt den Rest der Bibliothek erst,
///   wenn die Prüfung schon läuft.
/// Lesen und Stempeln übernimmt der Aufrufer (Datei auf der Platte bzw. Speicher im Test). UnitKey ist threadsicher:
/// Es liest nur die im Konstruktor berechneten Teile und stempelt die eigenen Formular- und Ressourcendateien.</remarks>
unit Core.Linter.FindingsKeys;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Index.Contract,
  Atlas.Common.Architecture.InterfaceChange,
  Atlas.Common.Architecture.UsesGraph;

type
  /// <summary>Liest den Text der Datei AFileName; False, wenn es sie nicht gibt.</summary>
  TLinterTextReader = reference to function(const AFileName: string; out AText: string): Boolean;
  /// <summary>Stand der Datei AFileName als Text (z. B. Hash des Inhalts oder Größe und Zeitstempel); '' ohne Datei.
  /// </summary>
  TLinterFileStamp = reference to function(const AFileName: string): string;
  /// <summary>Zeitstempel der Datei AFileName, wie ihn der Index in TUnitIndex.IncludeStamps merkt; -1 ohne Datei.
  /// </summary>
  TLinterIndexStamp = reference to function(const AFileName: string): Int64;

  /// <summary>Woher die Schlüssel den Stand einer Datei nehmen.</summary>
  TLinterFileStates = record
    Stamp: TLinterFileStamp;
    IndexStamp: TLinterIndexStamp;
  end;

  /// <summary>Stand der Bibliotheks-Units, die Projekt-Units über uses erreichen.</summary>
  TLinterLibraryReach = class
  private
    FGraph: TUsesGraph;
    /// <summary>Knoten einer Bibliotheks-Unit → Hash über sie und alles, was sie über interface-uses erreicht.
    /// </summary>
    FHashes: TDictionary<Integer, string>;
    /// <summary>Hash der Bibliotheks-Unit ANode samt ihrer interface-uses; je Unit einmal gerechnet.</summary>
    function HashOf(ANode: Integer): string;
  public
    /// <summary>Graph über alle Units AUnits mit der Bibliothek; ANamespaces für uses-Namen ohne Präfix.</summary>
    constructor Create(const AUnits: TArray<TUnitIndex>; const ANamespaces: TArray<string>);
    destructor Destroy; override;
    /// <summary>Stand der Bibliotheks-Units, die die Datei AFileName in den Abschnitten ASections verwendet; '' ohne.
    /// </summary>
    function UsedBy(const AFileName: string; ASections: TUsesSections): string;
    /// <summary>True, wenn UsedBy die Bibliotheks-Unit AFileName bisher erreicht hat.</summary>
    function Reached(const AFileName: string): Boolean;
    /// <summary>Stand aller bisher mit UsedBy erreichten Bibliotheks-Units.</summary>
    function Total: string;
  end;

  TLinterFindingsKeys = class
  private
    FReader: TLinterTextReader;
    FFiles: TLinterFileStates;
    /// <summary>Datei (PathKey) → Teile des Schlüssels außer Text und eigener Formulardatei: Include-Dateien,
    /// Routinen mit noreturn und Hülle.</summary>
    FInputs: TDictionary<string, string>;
    /// <summary>Datei (PathKey) → Hash ihres Inhalts im Index (Projekt-Units).</summary>
    FHashes: TDictionary<string, string>;
    /// <summary>Datei (PathKey) → Schlüssel ihres sichtbaren Teils; nur während des Konstruktors gefüllt.</summary>
    FInterfaces: TDictionary<string, TInterfaceKeys>;
    /// <summary>Erreichte Bibliotheks-Units; nur während des Konstruktors.</summary>
    FLibrary: TLinterLibraryReach;
    FProjectKey: string;
    FDeclarationsKey: string;
    /// <summary>Schlüssel eines Pfads: Kleinbuchstaben, „\“ als „/“.</summary>
    class function PathKey(const AFileName: string): string; static;
    /// <summary>Stand der Formulardateien (.dfm, .fmx) neben AFileName.</summary>
    function FormStamps(const AFileName: string): string;
    /// <summary>Stand der Ressourcendateien, die AText per {$R Datei} einbindet, relativ zu AFileName oder mit vollem
    /// Pfad; „*“ steht für den Namen der Unit. Dazu die .rc gleichen Namens, aus der die IDE die .res erzeugt, und bei
    /// einem Namen ohne .res die Datei mit dieser Endung (compiler-directive-invalid fragt nach beiden).</summary>
    function ResourceStamps(const AFileName, AText: string): string;
    /// <summary>True, wenn der Index AUnit mit den jetzigen Fassungen ihrer Include-Dateien gelesen hat.</summary>
    function IndexHasIncludes(const AUnit: TUnitIndex): Boolean;
    /// <summary>Stand der Include-Dateien von AUnit. Hat der Index noch eine ältere Fassung gelesen, rechnen die Regeln
    /// mit ihr; dann stehen auch deren Zeitstempel darin, und der Schlüssel gilt nur, bis der Index nachzieht.
    /// </summary>
    function IncludeStamps(const AUnit: TUnitIndex): string;
    /// <summary>Schlüssel des sichtbaren Teils der Datei AFileName, je Datei einmal gelesen. Ist sie nicht lesbar oder
    /// ihr Inhalt ein anderer als im Index, steht der Hash AHash aus dem Index dafür: Die Regeln rechnen mit der
    /// Fassung im Index, ihre Befunde dürfen nicht unter dem neuen Inhalt stehen. Ohne AHash (Index aus Texten im
    /// Speicher) zählt der gelesene Text.</summary>
    function InterfaceOf(const AFileName, AHash: string): TInterfaceKeys;
    /// <summary>Was AUnit deklariert, ohne Rümpfe (DeclarationsKey).</summary>
    function DeclarationsOf(const AUnit: TUnitIndex): string;
    /// <summary>Was andere Units vom Knoten ANode sehen: sichtbarer Teil, Include- und Formulardateien und die
    /// Bibliotheks-Units seiner interface-uses.</summary>
    function VisibleOf(AGraph: TUsesGraph; ANode: Integer; const AUnits: TDictionary<string, TUnitIndex>): string;
    /// <summary>Hash über das, was ANode von seiner Hülle sieht; AVisible: bereits berechnete Teile je Knoten.
    /// </summary>
    function HullOf(AGraph: TUsesGraph; ANode: Integer; const AUnits: TDictionary<string, TUnitIndex>;
      AVisible: TDictionary<Integer, string>): string;
    /// <summary>Units, deren Routinen mit noreturn zählen: die des Projekts und die Bibliotheks-Units, die sie
    /// erreichen. Die übrigen nicht: Der Server lädt sie erst während der Prüfung, danach gälte kein Schlüssel mehr.
    /// </summary>
    function CountedUnits(const AUnits: TArray<TUnitIndex>): TArray<TUnitIndex>;
    /// <summary>Füllt FInputs für jede Projekt-Unit aus AUnits (Bibliotheks-Units zählen nicht); ANamespaces für
    /// uses-Namen ohne Präfix.</summary>
    procedure AddInputs(const AUnits: TArray<TUnitIndex>; const ANamespaces: TArray<string>);
    /// <summary>Setzt FProjectKey aus Datei und Hash der Projekt-Units und FDeclarationsKey aus dem, was sie
    /// deklarieren, beide mit dem Stand ihrer Formular- und Include-Dateien und dem der Bibliotheks-Units, die AddInputs
    /// erreicht hat; unabhängig von der Reihenfolge in AUnits.</summary>
    procedure AddTotals(const AUnits: TArray<TUnitIndex>);
  public
    /// <summary>Schlüssel für die Units AUnits des Index; ANamespaces für uses-Namen ohne Präfix.</summary>
    constructor Create(const AUnits: TArray<TUnitIndex>; const ANamespaces: TArray<string>;
      const AReader: TLinterTextReader; const AFiles: TLinterFileStates);
    destructor Destroy; override;
    /// <summary>Stand der Datei AFileName auf der Platte: Größe und Zeitstempel; '' ohne Datei.</summary>
    class function DiskStamp(const AFileName: string): string; static;
    /// <summary>Stand der Dateien auf der Platte nach DiskStamp.</summary>
    class function DiskStates: TLinterFileStates; static;
    /// <summary>Schlüssel der unit-lokalen Eingaben der Datei AFileName mit dem Inhalt AText: eigener Teil und Hülle.
    /// Threadsicher.</summary>
    function UnitKey(const AFileName, AText: string): string;
    /// <summary>Eigener Teil (Text, Formular- und Ressourcendateien) des Schlüssels AUnitKey aus UnitKey.</summary>
    class function OwnPart(const AUnitKey: string): string; static;
    /// <summary>True, wenn AFileName eine Projekt-Unit des Index ist; ihre Deklarationen stehen in DeclarationsKey.
    /// </summary>
    function Knows(const AFileName: string): Boolean;
    /// <summary>False, wenn der Index die Datei AFileName mit einem anderen Inhalt als AText kennt, z. B. gleich nach
    /// dem Speichern: Befunde aus Text und Index passen dann nicht zusammen. Threadsicher.</summary>
    function Covers(const AFileName, AText: string): Boolean;
    /// <summary>Stand aller Projekt-Units für die projektweiten Regeln.</summary>
    property ProjectKey: string read FProjectKey;
    /// <summary>Stand der Deklarationen aller Projekt-Units, ohne Rümpfe.</summary>
    property DeclarationsKey: string read FDeclarationsKey;
  end;

implementation

uses
  System.Classes,
  System.StrUtils,
  System.IOUtils,
  System.Hash,
  System.RegularExpressions,
  Atlas.Common.Index.Cache,
  Atlas.Common.Projects.Paths;

const
  cFormExtensions: array[0..1] of string = ('.dfm', '.fmx');
  /// <summary>Direktive der Routinen, die nicht zurückkehren.</summary>
  cNoReturn = 'noreturn';
  /// <summary>Trennt in UnitKey den eigenen Teil von der Hülle.</summary>
  cKeyPartMark = '.';
  /// <summary>{$R Datei} bzw. {$RESOURCE 'Datei' 'Datei.rc'}; die Gruppe ist die erste Datei. {$R+} und {$R-} (die
  /// Bereichsprüfung) haben kein Leerzeichen.</summary>
  cResourcePattern = '\{\$R(?:ESOURCE)?\s+(?:''([^'']+)''|([^''\s}]+))';

/// <summary>Was andere Units über den Index von ASymbol sehen, ohne seine Stelle. Ein Symbol des interface-Teils steht
/// schon im Text bis vor implementation; bei ihm zählt nur, was der Index aus seinem Rumpf ableitet.</summary>
function SymbolText(const ASymbol: TIndexSymbol): string;
begin
  Result := ASymbol.ParamOwnership + '|' + string.Join(',', ASymbol.InlineRefs);
  if not ASymbol.InInterface then
  begin
    Result := Result + '|' + ASymbol.Signature + '|' + ASymbol.TypeName + '|' + ASymbol.TypeArgs + '|' +
      ASymbol.TypeParams + '|' + string.Join(',', ASymbol.Ancestors) + '|' + string.Join(',', ASymbol.AncestorArgs) +
      '|' + string.Join(',', ASymbol.ParamTypes) + '|' + string.Join(',', ASymbol.Directives) + '|' +
      string.Join(',', ASymbol.Resolutions) + '|' + ASymbol.DeprecatedText + '|' + ASymbol.Condition + '|' +
      ASymbol.VariantBranch + '|' + Format('%d|%d|%d|%d', [Ord(ASymbol.Visibility), ASymbol.MinArgs, ASymbol.MaxArgs,
      Ord(ASymbol.IsDefault) + 2 * Ord(ASymbol.IsVirtual) + 4 * Ord(ASymbol.Unavailable) + 8 * Ord(ASymbol.ScopedEnum)]);
  end
  else if Length(Result) = 1 then
  begin
    Exit('');
  end;
  Result := IntToStr(Ord(ASymbol.Kind)) + '|' + ASymbol.QualifiedName + '|' + Result;
end;

/// <summary>SymbolText aller Symbole in ASymbols, je Symbol eine Zeile.</summary>
procedure AddSymbols(const ASymbols: TArray<TIndexSymbol>; ALines: TStrings);
var
  mSymbol: TIndexSymbol;
  mText: string;
begin
  for mSymbol in ASymbols do
  begin
    mText := SymbolText(mSymbol);
    if mText <> '' then
    begin
      ALines.Add(mText);
    end;
  end;
end;

type
  /// <summary>Namen der Routinen mit der Direktive noreturn. Ein Aufruf eines solchen Namens beendet für die Regeln den
  /// Ablauf, wenn keine Routine gleichen Namens sie nicht trägt (Rules.Derived, TNoReturnMemo); gefragt wird der ganze
  /// Index, nicht nur die uses-Hülle. Welche Units zählen, entscheidet TLinterFindingsKeys.CountedUnits.</summary>
  TNoReturnNames = class
  private
    /// <summary>Name (klein) → True, solange jede Routine dieses Namens die Direktive trägt.</summary>
    FNames: TDictionary<string, Boolean>;
    /// <summary>Längen der Namen: Die meisten Symbole scheiden damit ohne Suche aus.</summary>
    FLengths: TDictionary<Integer, Boolean>;
    /// <summary>Sammelt die Namen mit der Direktive aus ASymbols.</summary>
    procedure Collect(const ASymbols: TArray<TIndexSymbol>);
    /// <summary>Merkt für die gesammelten Namen, ob ASymbols sie auch ohne die Direktive enthält.</summary>
    procedure Check(const ASymbols: TArray<TIndexSymbol>);
  public
    /// <summary>Namen aus allen Units AUnits.</summary>
    constructor Create(const AUnits: TArray<TUnitIndex>);
    destructor Destroy; override;
    /// <summary>Namen, bei denen ein Aufruf den Ablauf beendet, sortiert und mit Komma.</summary>
    function Text: string;
  end;

constructor TNoReturnNames.Create(const AUnits: TArray<TUnitIndex>);
var
  mUnit: TUnitIndex;
begin
  inherited Create;
  FNames := TDictionary<string, Boolean>.Create;
  FLengths := TDictionary<Integer, Boolean>.Create;
  for mUnit in AUnits do
  begin
    Collect(mUnit.Symbols);
  end;
  if FNames.Count > 0 then
  begin
    for mUnit in AUnits do
    begin
      Check(mUnit.Symbols);
    end;
  end;
end;

destructor TNoReturnNames.Destroy;
begin
  FLengths.Free;
  FNames.Free;
  inherited Destroy;
end;

procedure TNoReturnNames.Collect(const ASymbols: TArray<TIndexSymbol>);
var
  mSymbol: TIndexSymbol;
begin
  for mSymbol in ASymbols do
  begin
    if (mSymbol.Directives <> nil) and mSymbol.HasDirective(cNoReturn) then
    begin
      FNames.AddOrSetValue(LowerCase(mSymbol.Name), True);
      FLengths.AddOrSetValue(Length(mSymbol.Name), True);
    end;
  end;
end;

procedure TNoReturnNames.Check(const ASymbols: TArray<TIndexSymbol>);
var
  mSymbol: TIndexSymbol;
begin
  for mSymbol in ASymbols do
  begin
    if FLengths.ContainsKey(Length(mSymbol.Name)) and FNames.ContainsKey(LowerCase(mSymbol.Name)) and
      not mSymbol.HasDirective(cNoReturn) then
    begin
      FNames.AddOrSetValue(LowerCase(mSymbol.Name), False);
    end;
  end;
end;

function TNoReturnNames.Text: string;
var
  mPair: TPair<string, Boolean>;
  mNames: TStringList;
begin
  mNames := TStringList.Create;
  try
    for mPair in FNames do
    begin
      if mPair.Value then
      begin
        mNames.Add(mPair.Key);
      end;
    end;
    mNames.Sort;
    Result := mNames.CommaText;
  finally
    mNames.Free;
  end;
end;

/// <summary>TNoReturnNames.Text für AUnits.</summary>
function NoReturnsOf(const AUnits: TArray<TUnitIndex>): string;
var
  mNames: TNoReturnNames;
begin
  mNames := TNoReturnNames.Create(AUnits);
  try
    Result := mNames.Text;
  finally
    mNames.Free;
  end;
end;

{ TLinterLibraryReach }

constructor TLinterLibraryReach.Create(const AUnits: TArray<TUnitIndex>; const ANamespaces: TArray<string>);
var
  mOptions: TUsesGraphOptions;
begin
  inherited Create;
  mOptions := TUsesGraphOptions.Default;
  mOptions.IncludeLibrary := True;
  mOptions.Namespaces := ANamespaces;
  FGraph := TUsesGraph.Create(AUnits, mOptions);
  FHashes := TDictionary<Integer, string>.Create;
end;

destructor TLinterLibraryReach.Destroy;
begin
  FHashes.Free;
  FGraph.Free;
  inherited Destroy;
end;

function TLinterLibraryReach.HashOf(ANode: Integer): string;
var
  mNode: TUsesNode;
  mOther: Integer;
  mText: string;
begin
  if FHashes.TryGetValue(ANode, Result) then
  begin
    Exit;
  end;
  mNode := FGraph.Node(ANode);
  mText := mNode.UnitName + '|' + mNode.Hash;
  // Gilt, falls die interface-uses im Kreis laufen (ungültiger Quelltext); sonst ersetzt ihn der Hash unten.
  FHashes.Add(ANode, mText);
  for mOther in FGraph.DirectDependencies(ANode, cInterfaceUsesOnly) do
  begin
    if FGraph.Node(mOther).Library_ then
    begin
      mText := mText + '|' + HashOf(mOther);
    end;
  end;
  Result := THashSHA2.GetHashString(mText);
  FHashes.AddOrSetValue(ANode, Result);
end;

function TLinterLibraryReach.UsedBy(const AFileName: string; ASections: TUsesSections): string;
var
  mNode, mOther: Integer;
begin
  Result := '';
  mNode := FGraph.IndexOfFile(AFileName);
  if mNode < 0 then
  begin
    Exit;
  end;
  for mOther in FGraph.DirectDependencies(mNode, ASections) do
  begin
    if FGraph.Node(mOther).Library_ then
    begin
      Result := Result + '|' + HashOf(mOther);
    end;
  end;
end;

function TLinterLibraryReach.Reached(const AFileName: string): Boolean;
var
  mNode: Integer;
begin
  mNode := FGraph.IndexOfFile(AFileName);
  Result := (mNode >= 0) and FHashes.ContainsKey(mNode);
end;

function TLinterLibraryReach.Total: string;
var
  mHashes: TStringList;
  mHash: string;
begin
  mHashes := TStringList.Create;
  try
    for mHash in FHashes.Values do
    begin
      mHashes.Add(mHash);
    end;
    mHashes.Sort;
    Result := THashSHA2.GetHashString(mHashes.Text);
  finally
    mHashes.Free;
  end;
end;

{ TLinterFindingsKeys }

constructor TLinterFindingsKeys.Create(const AUnits: TArray<TUnitIndex>; const ANamespaces: TArray<string>;
  const AReader: TLinterTextReader; const AFiles: TLinterFileStates);
begin
  inherited Create;
  FReader := AReader;
  FFiles := AFiles;
  FInputs := TDictionary<string, string>.Create;
  FHashes := TDictionary<string, string>.Create;
  FInterfaces := TDictionary<string, TInterfaceKeys>.Create;
  FLibrary := TLinterLibraryReach.Create(AUnits, ANamespaces);
  AddInputs(AUnits, ANamespaces);
  AddTotals(AUnits);
  // Nur zum Aufbau: Danach fragt UnitKey nur noch die fertigen Teile.
  FreeAndNil(FLibrary);
  FreeAndNil(FInterfaces);
end;

destructor TLinterFindingsKeys.Destroy;
begin
  FLibrary.Free;
  FInterfaces.Free;
  FHashes.Free;
  FInputs.Free;
  inherited Destroy;
end;

class function TLinterFindingsKeys.DiskStamp(const AFileName: string): string;
begin
  Result := '';
  if TFile.Exists(AFileName) then
  begin
    Result := Format('%d|%s', [TFile.GetSize(AFileName),
      FormatDateTime('yyyymmddhhnnsszzz', TFile.GetLastWriteTimeUtc(AFileName))]);
  end;
end;

/// <summary>Zeitstempel einer Datei wie TDiskIndexFileSystem.FileStamp; -1 ohne Datei.</summary>
function IndexStampOf(const AFileName: string): Int64;
var
  mAge: TDateTime;
begin
  Result := -1;
  if FileAge(AFileName, mAge) then
  begin
    Result := Round(mAge * MSecsPerDay);
  end;
end;

class function TLinterFindingsKeys.DiskStates: TLinterFileStates;
begin
  Result.Stamp :=
    function(const AFileName: string): string
    begin
      Result := DiskStamp(AFileName);
    end;
  Result.IndexStamp :=
    function(const AFileName: string): Int64
    begin
      Result := IndexStampOf(AFileName);
    end;
end;

class function TLinterFindingsKeys.PathKey(const AFileName: string): string;
begin
  Result := LowerCase(StringReplace(AFileName, '\', '/', [rfReplaceAll]));
end;

function TLinterFindingsKeys.FormStamps(const AFileName: string): string;
var
  mExtension: string;
begin
  Result := '';
  for mExtension in cFormExtensions do
  begin
    Result := Result + '|' + FFiles.Stamp(ChangeFileExt(AFileName, mExtension));
  end;
end;

function TLinterFindingsKeys.ResourceStamps(const AFileName, AText: string): string;
var
  mMatch: TMatch;
  mName, mFile: string;
begin
  Result := '';
  for mMatch in TRegEx.Matches(AText, cResourcePattern, [roIgnoreCase]) do
  begin
    mName := mMatch.Groups[mMatch.Groups.Count - 1].Value.Replace('*', TProjectPaths.BaseName(AFileName));
    // Die Formulardatei zählt FormStamps schon.
    if not MatchText(TProjectPaths.Extension(mName), cFormExtensions) then
    begin
      mFile := TProjectPaths.Combine(TProjectPaths.DirectoryOf(AFileName), mName);
      Result := Result + '|' + mName + '=' + FFiles.Stamp(mFile) + '|' + FFiles.Stamp(ChangeFileExt(mFile, '.rc')) + '|' +
        FFiles.Stamp(mFile + '.res');
    end;
  end;
end;

function TLinterFindingsKeys.IndexHasIncludes(const AUnit: TUnitIndex): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(AUnit.IncludeStamps) = Length(AUnit.Includes);
  mIndex := 0;
  while Result and (mIndex < Length(AUnit.Includes)) do
  begin
    Result := FFiles.IndexStamp(AUnit.Includes[mIndex]) = AUnit.IncludeStamps[mIndex];
    Inc(mIndex);
  end;
end;

function TLinterFindingsKeys.IncludeStamps(const AUnit: TUnitIndex): string;
var
  mInclude: string;
  mStamp: Int64;
begin
  Result := '';
  for mInclude in AUnit.Includes do
  begin
    Result := Result + '|' + mInclude + '=' + FFiles.Stamp(mInclude);
  end;
  if IndexHasIncludes(AUnit) then
  begin
    Exit;
  end;
  Result := Result + '|index';
  for mStamp in AUnit.IncludeStamps do
  begin
    Result := Result + '|' + IntToStr(mStamp);
  end;
end;

function TLinterFindingsKeys.InterfaceOf(const AFileName, AHash: string): TInterfaceKeys;
var
  mText: string;
begin
  if FInterfaces.TryGetValue(PathKey(AFileName), Result) then
  begin
    Exit;
  end;
  if FReader(AFileName, mText) and ((AHash = '') or (TIndexCache.HashOf(mText) = AHash)) then
  begin
    Result := TInterfaceChanges.KeysOf(mText);
  end
  else
  begin
    Result.Visible := 'hash:' + AHash;
    Result.Declarations := Result.Visible;
  end;
  FInterfaces.Add(PathKey(AFileName), Result);
end;

function TLinterFindingsKeys.DeclarationsOf(const AUnit: TUnitIndex): string;
var
  mParts: TStringList;
begin
  mParts := TStringList.Create;
  try
    mParts.Add(InterfaceOf(AUnit.FileName, AUnit.Hash).Declarations);
    mParts.Add(string.Join(',', AUnit.InterfaceUses) + '|' + string.Join(',', AUnit.ImplementationUses) + '|' +
      string.Join(',', AUnit.InactiveUses));
    mParts.Add(BoolToStr(AUnit.ParseErrorLine > 0, True) + '|' + BoolToStr(AUnit.HasInitialization, True));
    AddSymbols(AUnit.Symbols, mParts);
    mParts.Add('unavailable');
    AddSymbols(AUnit.Unavailable, mParts);
    Result := AUnit.FileName + '|' + THashSHA2.GetHashString(mParts.Text);
  finally
    mParts.Free;
  end;
end;

procedure TLinterFindingsKeys.AddTotals(const AUnits: TArray<TUnitIndex>);
var
  mProject, mDeclarations: TStringList;
  mUnit: TUnitIndex;
  mStamps: string;
begin
  mProject := TStringList.Create;
  mDeclarations := TStringList.Create;
  try
    for mUnit in AUnits do
    begin
      if not mUnit.Library_ then
      begin
        mStamps := FormStamps(mUnit.FileName) + IncludeStamps(mUnit);
        mProject.Add(mUnit.FileName + '|' + mUnit.Hash + mStamps);
        mDeclarations.Add(DeclarationsOf(mUnit) + mStamps);
      end;
    end;
    // Die Reihenfolge des Index ist nicht zugesichert.
    mProject.Sort;
    mDeclarations.Sort;
    mProject.Add(FLibrary.Total);
    mDeclarations.Add(FLibrary.Total);
    FProjectKey := THashSHA2.GetHashString(mProject.Text);
    FDeclarationsKey := THashSHA2.GetHashString(mDeclarations.Text);
  finally
    mDeclarations.Free;
    mProject.Free;
  end;
end;

function TLinterFindingsKeys.VisibleOf(AGraph: TUsesGraph; ANode: Integer;
  const AUnits: TDictionary<string, TUnitIndex>): string;
var
  mNode: TUsesNode;
  mUnit: TUnitIndex;
begin
  mNode := AGraph.Node(ANode);
  Result := mNode.UnitName + '|' + InterfaceOf(mNode.FileName, mNode.Hash).Visible + FormStamps(mNode.FileName) +
    '|library:' + FLibrary.UsedBy(mNode.FileName, cInterfaceUsesOnly);
  if AUnits.TryGetValue(PathKey(mNode.FileName), mUnit) then
  begin
    Result := Result + IncludeStamps(mUnit);
  end;
end;

function TLinterFindingsKeys.HullOf(AGraph: TUsesGraph; ANode: Integer;
  const AUnits: TDictionary<string, TUnitIndex>; AVisible: TDictionary<Integer, string>): string;
var
  mParts: TStringList;
  mOther: Integer;
  mVisible: string;
begin
  mParts := TStringList.Create;
  try
    // VisibleInterfaces ist nach Name sortiert.
    for mOther in AGraph.VisibleInterfaces(ANode) do
    begin
      if not AVisible.TryGetValue(mOther, mVisible) then
      begin
        mVisible := VisibleOf(AGraph, mOther, AUnits);
        AVisible.Add(mOther, mVisible);
      end;
      mParts.Add(mVisible);
    end;
    Result := THashSHA2.GetHashString(mParts.Text);
  finally
    mParts.Free;
  end;
end;

function TLinterFindingsKeys.CountedUnits(const AUnits: TArray<TUnitIndex>): TArray<TUnitIndex>;
var
  mUnit: TUnitIndex;
  mCount: Integer;
begin
  // Erst alle Projekt-Units fragen: Reached kennt nur, was UsedBy schon erreicht hat.
  for mUnit in AUnits do
  begin
    if not mUnit.Library_ then
    begin
      FLibrary.UsedBy(mUnit.FileName, cAllUsesSections);
    end;
  end;
  SetLength(Result, Length(AUnits));
  mCount := 0;
  for mUnit in AUnits do
  begin
    if not mUnit.Library_ or FLibrary.Reached(mUnit.FileName) then
    begin
      Result[mCount] := mUnit;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

procedure TLinterFindingsKeys.AddInputs(const AUnits: TArray<TUnitIndex>; const ANamespaces: TArray<string>);
var
  mOptions: TUsesGraphOptions;
  mGraph: TUsesGraph;
  mUnits: TDictionary<string, TUnitIndex>;
  mVisible: TDictionary<Integer, string>;
  mUnit: TUnitIndex;
  mNode: Integer;
  mNoReturns: string;
begin
  mNoReturns := '|noreturn:' + NoReturnsOf(CountedUnits(AUnits));
  mOptions := TUsesGraphOptions.Default;
  mOptions.Namespaces := ANamespaces;
  mGraph := TUsesGraph.Create(AUnits, mOptions);
  mUnits := TDictionary<string, TUnitIndex>.Create;
  mVisible := TDictionary<Integer, string>.Create;
  try
    for mUnit in AUnits do
    begin
      if not mUnit.Library_ then
      begin
        mUnits.AddOrSetValue(PathKey(mUnit.FileName), mUnit);
        FHashes.AddOrSetValue(PathKey(mUnit.FileName), mUnit.Hash);
      end;
    end;
    for mUnit in mUnits.Values do
    begin
      mNode := mGraph.IndexOfFile(mUnit.FileName);
      if mNode >= 0 then
      begin
        FInputs.AddOrSetValue(PathKey(mUnit.FileName), IncludeStamps(mUnit) + mNoReturns + '|library:' +
          FLibrary.UsedBy(mUnit.FileName, cAllUsesSections) + '|hull:' + HullOf(mGraph, mNode, mUnits, mVisible));
      end;
    end;
  finally
    mVisible.Free;
    mUnits.Free;
    mGraph.Free;
  end;
end;

function TLinterFindingsKeys.UnitKey(const AFileName, AText: string): string;
var
  mInputs: string;
begin
  if not FInputs.TryGetValue(PathKey(AFileName), mInputs) then
  begin
    mInputs := 'project:' + FProjectKey;
  end;
  Result := THashSHA2.GetHashString(THashSHA2.GetHashString(AText) + FormStamps(AFileName) +
    ResourceStamps(AFileName, AText)) + cKeyPartMark + THashSHA2.GetHashString(mInputs);
end;

function TLinterFindingsKeys.Knows(const AFileName: string): Boolean;
begin
  Result := FInputs.ContainsKey(PathKey(AFileName));
end;

function TLinterFindingsKeys.Covers(const AFileName, AText: string): Boolean;
var
  mHash: string;
begin
  Result := not FHashes.TryGetValue(PathKey(AFileName), mHash) or (mHash = TIndexCache.HashOf(AText));
end;

class function TLinterFindingsKeys.OwnPart(const AUnitKey: string): string;
begin
  Result := Copy(AUnitKey, 1, Pos(cKeyPartMark, AUnitKey) - 1);
end;

end.
