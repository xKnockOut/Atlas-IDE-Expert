/// <summary>check_changes (#3923): prüft die geplanten Texte mehrerer Dateien zusammen, ohne zu schreiben.</summary>
/// <remarks>
/// Die geplanten Units liegen als Überlagerung in einer Kopie des Index (der Index selbst bleibt unverändert), und
/// check_code prüft jede geplante Datei gegen diese Kopie, Namen wie Regeln: Was die anderen geplanten Dateien
/// deklarieren, gilt dort. Regeln, die in den Rümpfen anderer Units lesen (etwa unused-public-member, field-not-freed
/// und virtual-call-in-constructor), und gespeicherte Abfragen laufen nicht mit, der Kopf des Berichts verweist dafür
/// auf check_code; die Überlagerung hat nur Deklarationen, und auf der Platte steht noch der
/// alte Text. Danach vergleicht es die Deklarationen im interface vorher und nachher und sucht in den nicht geänderten
/// Units, die eine geänderte Unit einbinden, Stellen, die nicht mehr passen: entfernte oder umbenannte Deklarationen
/// (nicht mehr auflösbar oder nur noch privat, auch als Typ einer Deklaration), Aufrufe, deren Argumentzahl nur zur
/// alten Signatur passt, Overrides und Umsetzungen von Interface-Methoden in der alten Form, Klassen, denen eine neue
/// Interface-Methode fehlt, Zuweisungen geänderter Routinen, Aufrufe entfernter Überladungen und Verwendungen von
/// Routinen, Feldern und Eigenschaften mit geänderten Typen (zum Prüfen genannt). Es ersetzt den Compiler nicht; der
/// Bericht nennt, wonach er gesucht hat.</remarks>
unit Mcp.Internals.ChangeCheck;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.References,
  Mcp.Internals.RuleScope,
  Mcp.Internals.CodeTools;

type
  /// <summary>Geplanter Text einer Datei: die ganze Unit oder mit StartLine &gt; 0 der Ersatz für die Zeilen
  /// StartLine..EndLine (wie check_code).</summary>
  TMcpPlannedFile = record
    FileName: string;
    Text: string;
    StartLine: Integer;
    EndLine: Integer;
  end;

  TMcpChangeCheckRequest = record
    Files: TArray<TMcpPlannedFile>;
    /// <summary>Nicht geänderte Verwender geänderter Deklarationen prüfen.</summary>
    Dependents: Boolean;
    /// <summary>Zeitlimit der Verwender-Prüfung in ms; 0 = ohne.</summary>
    TimeoutMs: Integer;
    /// <summary>Abbruch des Clients; nil = nie.</summary>
    Cancelled: TFunc<Boolean>;
    /// <summary>Argumente von check_changes; AResolve prüft und löst jeden Pfad auf. EMcpToolError ohne Dateien,
    /// mit mehr als 20, mit einer Datei doppelt oder mit einem Eintrag ohne file oder text.</summary>
    class function Parse(const AArguments: TJSONObject; const AResolve: TFunc<string, string>):
      TMcpChangeCheckRequest; static;
  end;

  TMcpChangeCheck = class
  private
    FCode: TMcpCodeTools;
    FIndex: ISymbolIndex;
    FReadText: TReferenceReadText;
  public
    /// <summary>ACode prüft wie check_code, AIndex ist der gespeicherte Stand, AReadText liest gespeicherte
    /// Dateien. ACode gehört dem Aufrufer.</summary>
    constructor Create(ACode: TMcpCodeTools; const AIndex: ISymbolIndex; const AReadText: TReferenceReadText);
    /// <summary>Bericht von check_changes: Befunde je geplanter Datei, geänderte Deklarationen und Verwender, die
    /// nicht mehr passen.</summary>
    function Run(const AScope: TMcpRuleScope; const ARequest: TMcpChangeCheckRequest): string;
  end;

implementation

uses
  System.Classes,
  System.Diagnostics,
  System.StrUtils,
  System.Generics.Collections,
  System.Math,
  Atlas.Common.Findings.Contract,
  Atlas.Common.JsonRpc.CurrentRequest,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.StringLiterals,
  Atlas.Common.Semantics.UnresolvedNames,
  Mcp.Contract.Errors,
  Atlas.Text.Names,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Localization.RequestTexts;

type
{$SCOPEDENUMS ON}
  TChangeCheckText = (TooManyFiles, FileTwice, EntryInvalid, Header, NoDeclarationChanges, DeclarationChanges,
    Removed, Changed, OverloadChanged, DependentsOff, DependentsClean, DependentsFound, RemovedUse, ArityUse,
    OverrideUse, ImplementationUse, TypesUse, MoreSites, MoreDependents, TimeLimit, Cancelled, SameNames,
    DependentsPartly, RemovedUnchecked, Added);

  /// <summary>Art einer geänderten Deklaration: entfernt, andere Parameterzahl, andere Typen, eine von mehreren
  /// Überladungen entfernt oder geändert (welche neue ihr entspricht, ist offen), Methode neu im Interface.</summary>
  TChangeKind = (Removed, Arity, Types, Overload, Added);
{$SCOPEDENUMS OFF}

  TDeclarationChange = record
    Kind: TChangeKind;
    UnitName: string;
    /// <summary>Frühere Deklaration; bei Overload die Fassung, die es so nicht mehr gibt, bei Added die neue.</summary>
    Before: TIndexSymbol;
    /// <summary>Jetzige Deklarationen des Namens, bei Overload alle Fassungen; leer bei Removed.</summary>
    Versions: TArray<TIndexSymbol>;
    /// <summary>Mitglied eines Interface: Klassen setzen es ohne override um.</summary>
    OfInterface: Boolean;
    /// <summary>Passt eine der jetzigen Fassungen zu ACount Argumenten?</summary>
    function FitsNow(ACount: Integer): Boolean;
    /// <summary>Hat bei anderer Parameterzahl auch das Ergebnis oder einer der ersten ACount Parameter einen anderen
    /// Typ?</summary>
    function OtherTypes(ACount: Integer): Boolean;
    /// <summary>Köpfe der jetzigen Fassungen.</summary>
    function NowText: string;
  end;

  /// <summary>Symbole nach qualifiziertem Namen in Großschrift, je Name alle Überladungen.</summary>
  TSymbolsByName = TDictionary<string, TArray<TIndexSymbol>>;

  /// <summary>Geplante Unit: neuer Text, Stand im Index vorher (HasBefore) und nachher.</summary>
  TPlannedUnit = record
    FileName: string;
    Text: string;
    HasBefore: Boolean;
    Before: TUnitIndex;
    After: TUnitIndex;
  end;

  /// <summary>Nicht geänderte Unit, die eine geänderte einbindet, mit den Änderungen, die sie sehen kann.</summary>
  TDependent = record
    FileName: string;
    Changes: TArray<TDeclarationChange>;
  end;

  /// <summary>Stelle eines Verwenders: Zeile ab 1 und Meldung.</summary>
  TSite = record
    FileName: string;
    Line: Integer;
    Message: string;
    /// <summary>Quelltext der Zeile ohne Einrückung.</summary>
    Code: string;
  end;

  /// <summary>Nachfahren von Typen in der Überlagerung (abgeleitete Klassen und Interfaces, umsetzende Klassen, über
  /// alle Stufen); je Typ einmal ermittelt, weil jeder Verwender danach fragt.</summary>
  TTypeHeirs = class
  private
    FIndex: ISymbolIndex;
    FKnown: TObjectDictionary<string, TDictionary<string, Boolean>>;
    /// <summary>Nachfahren von ATypeName nach qualifiziertem Namen in Großschrift; gehört FKnown.</summary>
    function HeirsOf(const ATypeName: string): TDictionary<string, Boolean>;
  public
    /// <summary>Nachfahren nach dem Index AIndex.</summary>
    constructor Create(const AIndex: ISymbolIndex);
    destructor Destroy; override;
    /// <summary>Stammt AHeir (qualifiziert) von ATypeName ab?</summary>
    function IsHeir(const ATypeName, AHeir: string): Boolean;
  end;

  /// <summary>Womit die Verwender geprüft werden: Werkzeuge und Nachfahren über der Überlagerung Overlay, Regeln und
  /// Einstellungen aus Scope.</summary>
  TDependentTools = record
    Code: TMcpCodeTools;
    Overlay: ISymbolIndex;
    Heirs: TTypeHeirs;
    Scope: TMcpRuleScope;
  end;

const
  cMaxFiles = 20;
  cMaxDependents = 200;
  cMaxSites = 100;
  /// <summary>ArgumentsAfter: Name ohne Klammer, also Aufruf ohne Argumente oder die Routine als Wert.</summary>
  cNoCall = -1;
  /// <summary>Regel, die Zugriffe auf Mitglieder findet, die es nur noch als private gibt; die Namensprüfung löst sie
  /// noch auf.</summary>
  cPrivateUseRule = 'inaccessible-member';
  /// <summary>Regel, die Klassen ohne eine Methode ihrer Interfaces findet.</summary>
  cMissingMethodRule = 'interface-not-implemented';
  /// <summary>Arten von Symbolen, die ein Typ sind.</summary>
  cTypeKinds = [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType, TIndexSymbolKind.RecordType,
    TIndexSymbolKind.InterfaceType, TIndexSymbolKind.HelperType, TIndexSymbolKind.EnumType,
    TIndexSymbolKind.TypeAlias];

  cTexts: array[TChangeCheckText] of TAtlasText = (
    (De: 'Höchstens %d Dateien, angegeben sind %d'; En: 'At most %d files, %d are given'),
    (De: 'Datei %s steht mehrfach in files'; En: 'File %s is listed more than once in files'),
    (De: 'Jeder Eintrag in files braucht file und text'; En: 'Every entry in files needs file and text'),
    (De: '%d geplante Dateien zusammen geprüft (nicht geprüft: Regeln, die auch Rümpfe anderer Units lesen, etwa ' +
      'unused-public-member, field-not-freed und virtual-call-in-constructor, und gespeicherte Abfragen; ' +
      'check_code prüft sie je Datei gegen den gespeicherten Stand):';
     En: '%d planned files checked together (not checked: rules that also read bodies of other units, such as ' +
      'unused-public-member, field-not-freed and virtual-call-in-constructor, and saved queries; check_code checks ' +
      'them per file against the saved state):'),
    (De: 'Keine geänderten Deklarationen im interface.'; En: 'No changed declarations in the interface.'),
    (De: 'Geänderte Deklarationen im interface: %d'; En: 'Changed declarations in the interface: %d'),
    (De: '  %s: %s entfernt'; En: '  %s: %s removed'),
    (De: '  %s: %s → %s'; En: '  %s: %s → %s'),
    (De: '  %s: Überladung %s entfernt oder geändert, jetzt %s';
     En: '  %s: overload %s removed or changed, now %s'),
    (De: 'Verwender nicht geprüft (dependents = false).'; En: 'Dependents not checked (dependents = false).'),
    (De: 'Verwender: %d Units geprüft, keine unpassende Stelle gefunden (gesucht: entfernte Namen, Argumentzahl, ' +
      'Zuweisungen von Routinen, Overrides, Umsetzungen von Interface-Methoden).';
     En: 'Dependents: %d units checked, no unfitting place found (searched for: removed names, argument count, ' +
      'assignments of routines, overrides, implementations of interface methods).'),
    (De: 'Verwender: %d Units geprüft, %d Stellen passen nicht mehr oder sind zu prüfen:';
     En: 'Dependents: %d units checked, %d places no longer fit or need a check:'),
    (De: '"%s" gibt es nicht mehr (%s)'; En: '"%s" no longer exists (%s)'),
    (De: '%d Argumente, erwartet jetzt %s'; En: '%d arguments, now expects %s'),
    (De: 'override %s passt nicht mehr zu %s'; En: 'override %s no longer matches %s'),
    (De: '%s setzt die Interface-Methode nicht mehr um: %s'; En: '%s no longer implements the interface method: %s'),
    (De: 'prüfen: jetzt %s, vorher %s'; En: 'check: now %s, before %s'),
    (De: '  … %d weitere Stellen'; En: '  … %d more places'),
    (De: 'Höchstzahl von %d Verwendern erreicht: %d nicht geprüft.';
     En: 'Maximum of %d dependents reached: %d not checked.'),
    (De: 'Zeitlimit von %d ms erreicht: %d Verwender nicht geprüft.';
     En: 'Time limit of %d ms reached: %d dependents not checked.'),
    (De: 'Abgebrochen: %d Verwender nicht geprüft.'; En: 'Cancelled: %d dependents not checked.'),
    (De: 'Hinweis: Verwender werden über den Namen gefunden; gleichnamige Mitglieder anderer Typen können ' +
      'mitgezählt sein.';
     En: 'Note: dependents are found by name; members of the same name in other types may be included.'),
    (De: 'Verwender: %d Units geprüft, keine Stelle gefunden; entfernte Deklarationen außer Typen wurden dort ' +
      'nicht geprüft: Unit System ist nicht im Index.';
     En: 'Dependents: %d units checked, no place found; removed declarations other than types were not checked ' +
      'there: unit System is not in the index.'),
    (De: 'Entfernte Deklarationen außer Typen wurden dort nicht geprüft: Unit System ist nicht im Index.';
     En: 'Removed declarations other than types were not checked there: unit System is not in the index.'),
    (De: '  %s: %s neu im Interface'; En: '  %s: %s added to the interface type'));

{ TMcpChangeCheckRequest }

function PlannedOf(AValue: TJSONValue; const AResolve: TFunc<string, string>): TMcpPlannedFile;
var
  mEntry: TJSONObject;
  mFileName: string;
begin
  Result := Default(TMcpPlannedFile);
  if not (AValue is TJSONObject) then
  begin
    raise EMcpToolError.Create(cTexts[TChangeCheckText.EntryInvalid].Text);
  end;
  mEntry := TJSONObject(AValue);
  if not mEntry.TryGetValue<string>('file', mFileName) or not mEntry.TryGetValue<string>('text', Result.Text) then
  begin
    raise EMcpToolError.Create(cTexts[TChangeCheckText.EntryInvalid].Text);
  end;
  Result.FileName := AResolve(mFileName);
  if not mEntry.TryGetValue<Integer>('startLine', Result.StartLine) then
  begin
    Result.StartLine := 0;
  end;
  if not mEntry.TryGetValue<Integer>('endLine', Result.EndLine) then
  begin
    Result.EndLine := Result.StartLine;
  end;
end;

procedure CheckDistinct(const AFiles: TArray<TMcpPlannedFile>);
var
  mIndex, mOther: Integer;
begin
  for mIndex := 1 to High(AFiles) do
  begin
    for mOther := 0 to mIndex - 1 do
    begin
      if TPathKeys.Same(AFiles[mIndex].FileName, AFiles[mOther].FileName) then
      begin
        raise EMcpToolError.Create(cTexts[TChangeCheckText.FileTwice].Fmt([AFiles[mIndex].FileName]));
      end;
    end;
  end;
end;

class function TMcpChangeCheckRequest.Parse(const AArguments: TJSONObject;
  const AResolve: TFunc<string, string>): TMcpChangeCheckRequest;
var
  mFiles: TJSONArray;
  mIndex: Integer;
begin
  Result := Default(TMcpChangeCheckRequest);
  if (AArguments = nil) or not AArguments.TryGetValue<TJSONArray>('files', mFiles) or (mFiles.Count = 0) then
  begin
    raise EMcpToolError.Create(TRequestTexts.Missing(['files']));
  end;
  if mFiles.Count > cMaxFiles then
  begin
    raise EMcpToolError.Create(cTexts[TChangeCheckText.TooManyFiles].Fmt([cMaxFiles, mFiles.Count]));
  end;
  SetLength(Result.Files, mFiles.Count);
  for mIndex := 0 to mFiles.Count - 1 do
  begin
    Result.Files[mIndex] := PlannedOf(mFiles.Items[mIndex], AResolve);
  end;
  CheckDistinct(Result.Files);
  if not AArguments.TryGetValue<Boolean>('dependents', Result.Dependents) then
  begin
    Result.Dependents := True;
  end;
end;

{ Deklarationen vorher und nachher }

function IsRoutine(AKind: TIndexSymbolKind): Boolean;
begin
  Result := AKind in [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_, TIndexSymbolKind.Routine];
end;

/// <summary>Von anderen Units aus sichtbar: im interface, nicht privat, unter der aktiven Konfiguration.</summary>
function Visible(const ASymbol: TIndexSymbol): Boolean;
begin
  Result := ASymbol.InInterface and not ASymbol.Unavailable and
    not (ASymbol.Visibility in [TIndexVisibility.Private, TIndexVisibility.StrictPrivate]);
end;

/// <summary>Sichtbare Symbole in AUnit nach ihrem qualifizierten Namen in Großschrift (je Name die Überladungen).
/// Eine erzeugte Unit hat Tausende Konstanten; je Name alle zu durchlaufen dauerte Minuten.</summary>
function VisibleByName(const AUnit: TUnitIndex): TSymbolsByName;
var
  mSymbol: TIndexSymbol;
  mKey: string;
  mSame: TArray<TIndexSymbol>;
begin
  Result := TSymbolsByName.Create(Length(AUnit.Symbols));
  for mSymbol in AUnit.Symbols do
  begin
    if Visible(mSymbol) then
    begin
      mKey := UpperCase(mSymbol.QualifiedName);
      if not Result.TryGetValue(mKey, mSame) then
      begin
        mSame := nil;
      end;
      Result.AddOrSetValue(mKey, mSame + [mSymbol]);
    end;
  end;
end;

function SameTypes(const ABefore, AAfter: TIndexSymbol): Boolean;
var
  mIndex: Integer;
begin
  Result := SameText(ABefore.TypeName, AAfter.TypeName) and (Length(ABefore.ParamTypes) = Length(AAfter.ParamTypes));
  for mIndex := 0 to High(ABefore.ParamTypes) do
  begin
    Result := Result and SameText(ABefore.ParamTypes[mIndex], AAfter.ParamTypes[mIndex]);
  end;
end;

/// <summary>Art der Änderung von ABefore zu AAfter, der einzigen Deklaration des Namens vorher und nachher; False ohne
/// Änderung.</summary>
function KindOf(const ABefore, AAfter: TIndexSymbol; out AKind: TChangeKind): Boolean;
begin
  AKind := TChangeKind.Types;
  if IsRoutine(ABefore.Kind) and ((ABefore.MinArgs <> AAfter.MinArgs) or (ABefore.MaxArgs <> AAfter.MaxArgs)) then
  begin
    AKind := TChangeKind.Arity;
    Exit(True);
  end;
  Result := (IsRoutine(ABefore.Kind) or (ABefore.Kind in [TIndexSymbolKind.Field, TIndexSymbolKind.Property_,
    TIndexSymbolKind.Variable, TIndexSymbolKind.Constant])) and not SameTypes(ABefore, AAfter);
end;

/// <summary>Gibt es die Routine AOld mit denselben Parametern und demselben Ergebnis in AVersions?</summary>
function HasVersion(const AVersions: TArray<TIndexSymbol>; const AOld: TIndexSymbol): Boolean;
var
  mVersion: TIndexSymbol;
begin
  for mVersion in AVersions do
  begin
    if (mVersion.MinArgs = AOld.MinArgs) and (mVersion.MaxArgs = AOld.MaxArgs) and SameTypes(AOld, mVersion) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Mitglied eines Typs, den AAfter nicht mehr hat: Das meldet schon der Typ.</summary>
function InRemovedType(const ASymbol: TIndexSymbol; AAfter: TSymbolsByName): Boolean;
begin
  Result := (ASymbol.Container <> '') and not AAfter.ContainsKey(UpperCase(ASymbol.Container));
end;

/// <summary>Je Routine aus ABefore, die es unter den jetzigen Fassungen AChange.Versions nicht mehr gibt, eine Kopie
/// von AChange.</summary>
function OverloadChanges(const AChange: TDeclarationChange; const ABefore: TArray<TIndexSymbol>):
  TArray<TDeclarationChange>;
var
  mOld: TIndexSymbol;
  mChange: TDeclarationChange;
begin
  Result := nil;
  for mOld in ABefore do
  begin
    if IsRoutine(mOld.Kind) and not HasVersion(AChange.Versions, mOld) then
    begin
      mChange := AChange;
      mChange.Kind := TChangeKind.Overload;
      mChange.Before := mOld;
      Result := Result + [mChange];
    end;
  end;
end;

/// <summary>Ist der Typ, zu dem ASymbol gehört, in AAfter ein Interface?</summary>
function InInterfaceType(const ASymbol: TIndexSymbol; AAfter: TSymbolsByName): Boolean;
var
  mTypes: TArray<TIndexSymbol>;
begin
  Result := (ASymbol.Container <> '') and AAfter.TryGetValue(UpperCase(ASymbol.Container), mTypes) and
    (mTypes[0].Kind = TIndexSymbolKind.InterfaceType);
end;

/// <summary>Änderungen der Deklarationen ABefore (alle Überladungen eines Namens) in der Unit AUnitName zu denen in
/// AAfter; leer ohne.</summary>
function ChangesOfName(const AUnitName: string; const ABefore: TArray<TIndexSymbol>; AAfter: TSymbolsByName):
  TArray<TDeclarationChange>;
var
  mChange: TDeclarationChange;
  mKept: Boolean;
begin
  Result := nil;
  mChange := Default(TDeclarationChange);
  mChange.UnitName := AUnitName;
  mChange.Before := ABefore[0];
  mChange.OfInterface := InInterfaceType(ABefore[0], AAfter);
  mKept := AAfter.TryGetValue(UpperCase(ABefore[0].QualifiedName), mChange.Versions);
  if not mKept then
  begin
    mChange.Kind := TChangeKind.Removed;
    mChange.Versions := nil;
    if not InRemovedType(ABefore[0], AAfter) then
    begin
      Result := Result + [mChange];
    end;
  end
  else if (Length(ABefore) <> 1) or (Length(mChange.Versions) <> 1) then
  begin
    Result := OverloadChanges(mChange, ABefore);
  end
  else if KindOf(ABefore[0], mChange.Versions[0], mChange.Kind) then
  begin
    Result := Result + [mChange];
  end;
end;

/// <summary>ASymbol aus der Unit AUnitName als neue Methode, wenn es sie in einem Interface gibt, das ABefore schon
/// kannte, und sie nicht nur eine frühere ersetzt; leer sonst. In einer Klasse stört eine neue Methode niemanden.
/// </summary>
function AddedMethod(const AUnitName: string; const ASymbol: TIndexSymbol; ABefore, AAfter: TSymbolsByName):
  TArray<TDeclarationChange>;
var
  mChange: TDeclarationChange;
  mOld: TArray<TIndexSymbol>;
begin
  Result := nil;
  if not IsRoutine(ASymbol.Kind) or not InInterfaceType(ASymbol, AAfter) or not InInterfaceType(ASymbol, ABefore) then
  begin
    Exit;
  end;
  if not ABefore.TryGetValue(UpperCase(ASymbol.QualifiedName), mOld) then
  begin
    mOld := nil;
  end;
  mChange := Default(TDeclarationChange);
  mChange.Kind := TChangeKind.Added;
  mChange.UnitName := AUnitName;
  mChange.Before := ASymbol;
  mChange.OfInterface := True;
  mChange.Versions := AAfter[UpperCase(ASymbol.QualifiedName)];
  if (Length(mChange.Versions) > Length(mOld)) and not HasVersion(mOld, ASymbol) then
  begin
    Result := Result + [mChange];
  end;
end;

/// <summary>Geänderte Deklarationen im interface von ABefore zu AAfter.</summary>
function ChangesOf(const ABefore, AAfter: TUnitIndex): TArray<TDeclarationChange>;
var
  mBefore, mAfter: TSymbolsByName;
  mChanges: TList<TDeclarationChange>;
  mSymbol: TIndexSymbol;
  mKey: string;
  mOld: TArray<TIndexSymbol>;
begin
  mAfter := nil;
  mChanges := nil;
  mBefore := VisibleByName(ABefore);
  try
    mAfter := VisibleByName(AAfter);
    mChanges := TList<TDeclarationChange>.Create;
    for mSymbol in AAfter.Symbols do
    begin
      if Visible(mSymbol) then
      begin
        mChanges.AddRange(AddedMethod(AAfter.UnitName, mSymbol, mBefore, mAfter));
      end;
    end;
    // In der Reihenfolge der Unit; jeder Name einmal, bei seiner ersten Deklaration.
    for mSymbol in ABefore.Symbols do
    begin
      mKey := UpperCase(mSymbol.QualifiedName);
      if Visible(mSymbol) and mBefore.TryGetValue(mKey, mOld) then
      begin
        mBefore.Remove(mKey);
        mChanges.AddRange(ChangesOfName(ABefore.UnitName, mOld, mAfter));
      end;
    end;
    Result := mChanges.ToArray;
  finally
    mChanges.Free;
    mAfter.Free;
    mBefore.Free;
  end;
end;

{ Stellen in einem Verwender }

/// <summary>Tokens ohne Kommentare und Direktiven.</summary>
function CodeTokens(const AText: string): TArray<TPascalToken>;
begin
  Result := TPascalLexer.CodeTokens(AText);
end;

/// <summary>Steht der Name an AIndex im Kopf einer Routine oder Eigenschaft (procedure TFoo.Bar)?</summary>
function InDeclaration(const ATokens: TArray<TPascalToken>; AIndex: Integer): Boolean;
var
  mBefore: Integer;
begin
  mBefore := AIndex - 1;
  if (mBefore >= 1) and ATokens[mBefore].IsSymbol('.') then
  begin
    mBefore := mBefore - 2;
  end;
  Result := (mBefore >= 0) and (ATokens[mBefore].IsKeyword('procedure') or ATokens[mBefore].IsKeyword('function') or
    ATokens[mBefore].IsKeyword('constructor') or ATokens[mBefore].IsKeyword('destructor') or
    ATokens[mBefore].IsKeyword('property'));
end;

/// <summary>Stelle hinter den Typargumenten "&lt;…&gt;", die bei AIndex beginnen; AIndex selbst, wenn dort keine
/// stehen (auch kein Vergleich).</summary>
function AfterTypeArguments(const ATokens: TArray<TPascalToken>; AIndex: Integer): Integer;
var
  mDepth, mPos: Integer;
begin
  mDepth := 0;
  mPos := AIndex;
  while mPos <= High(ATokens) do
  begin
    if ATokens[mPos].IsSymbol('<') then
    begin
      Inc(mDepth);
    end
    else if (mDepth > 0) and ATokens[mPos].IsSymbol('>') then
    begin
      Dec(mDepth);
      if mDepth = 0 then
      begin
        Exit(mPos + 1);
      end;
    end
    else if (mDepth = 0) or ((ATokens[mPos].Kind <> TPascalTokenKind.Identifier) and
      not ATokens[mPos].IsSymbol('.') and not ATokens[mPos].IsSymbol(',') and
      not ATokens[mPos].IsKeyword('string')) then
    begin
      Break;
    end;
    Inc(mPos);
  end;
  Result := AIndex;
end;

/// <summary>Zahl der Argumente hinter dem Namen an AIndex (und seinen Typargumenten): cNoCall ohne Klammer, sonst die
/// Kommas auf oberster Ebene plus eins.</summary>
function ArgumentsAfter(const ATokens: TArray<TPascalToken>; AIndex: Integer): Integer;
var
  mDepth, mPos: Integer;
begin
  mPos := AfterTypeArguments(ATokens, AIndex + 1);
  if (mPos > High(ATokens)) or not ATokens[mPos].IsSymbol('(') then
  begin
    Exit(cNoCall);
  end;
  if (mPos < High(ATokens)) and ATokens[mPos + 1].IsSymbol(')') then
  begin
    Exit(0);
  end;
  Result := 1;
  mDepth := 0;
  while mPos <= High(ATokens) do
  begin
    if ATokens[mPos].IsSymbol('(') or ATokens[mPos].IsSymbol('[') then
    begin
      Inc(mDepth);
    end
    else if ATokens[mPos].IsSymbol(')') or ATokens[mPos].IsSymbol(']') then
    begin
      Dec(mDepth);
      if mDepth = 0 then
      begin
        Break;
      end;
    end
    else if (mDepth = 1) and ATokens[mPos].IsSymbol(',') then
    begin
      Inc(Result);
    end;
    Inc(mPos);
  end;
end;

function Fits(const ASymbol: TIndexSymbol; ACount: Integer): Boolean;
begin
  Result := (ACount >= ASymbol.MinArgs) and (ACount <= ASymbol.MaxArgs);
end;

/// <summary>Kopf der Deklaration; ohne gespeicherten Kopf Name und Typ.</summary>
function HeadOf(const ASymbol: TIndexSymbol): string;
begin
  Result := ASymbol.Signature;
  if Result = '' then
  begin
    Result := ASymbol.QualifiedName + ': ' + ASymbol.TypeName;
  end;
end;

{ TDeclarationChange }

function TDeclarationChange.FitsNow(ACount: Integer): Boolean;
var
  mVersion: TIndexSymbol;
begin
  Result := False;
  for mVersion in Versions do
  begin
    Result := Result or Fits(mVersion, ACount);
  end;
end;

function TDeclarationChange.OtherTypes(ACount: Integer): Boolean;
var
  mIndex: Integer;
begin
  Result := (Kind = TChangeKind.Arity) and not SameText(Before.TypeName, Versions[0].TypeName);
  if Kind = TChangeKind.Arity then
  begin
    for mIndex := 0 to Min(ACount, Min(Length(Before.ParamTypes), Length(Versions[0].ParamTypes))) - 1 do
    begin
      Result := Result or not SameText(Before.ParamTypes[mIndex], Versions[0].ParamTypes[mIndex]);
    end;
  end;
end;

function TDeclarationChange.NowText: string;
var
  mVersion: TIndexSymbol;
begin
  Result := '';
  for mVersion in Versions do
  begin
    if Result <> '' then
    begin
      Result := Result + ' | ';
    end;
    Result := Result + HeadOf(mVersion);
  end;
end;

{ TTypeHeirs }

constructor TTypeHeirs.Create(const AIndex: ISymbolIndex);
begin
  inherited Create;
  FIndex := AIndex;
  FKnown := TObjectDictionary<string, TDictionary<string, Boolean>>.Create([doOwnsValues]);
end;

destructor TTypeHeirs.Destroy;
begin
  FKnown.Free;
  inherited Destroy;
end;

function TTypeHeirs.HeirsOf(const ATypeName: string): TDictionary<string, Boolean>;
var
  mPending: TQueue<string>;
  mHeir: TSymbolLocation;
  mName: string;
begin
  if FKnown.TryGetValue(UpperCase(ATypeName), Result) then
  begin
    Exit;
  end;
  Result := TDictionary<string, Boolean>.Create;
  FKnown.Add(UpperCase(ATypeName), Result);
  mPending := TQueue<string>.Create;
  try
    mPending.Enqueue(ATypeName);
    while mPending.Count > 0 do
    begin
      for mHeir in FIndex.Descendants(mPending.Dequeue) do
      begin
        mName := mHeir.Symbol.QualifiedName;
        if not Result.ContainsKey(UpperCase(mName)) then
        begin
          Result.Add(UpperCase(mName), True);
          mPending.Enqueue(mName);
        end;
      end;
    end;
  finally
    mPending.Free;
  end;
end;

function TTypeHeirs.IsHeir(const ATypeName, AHeir: string): Boolean;
begin
  Result := HeirsOf(ATypeName).ContainsKey(UpperCase(AHeir));
end;

{ Stellen in einem Verwender: Aufrufe, Overrides, entfernte Namen }

function SiteOf(const AFileName: string; ALine: Integer; const AMessage: string): TSite;
begin
  Result.FileName := AFileName;
  Result.Line := ALine;
  Result.Message := AMessage;
  Result.Code := '';
end;

/// <summary>Trägt ein Feld, ein Parameter oder eine Variable in ATokens den Namen AName ("AName: Typ")? Dann meint
/// er dort meist diese und nicht die Routine.</summary>
function NamesValue(const ATokens: TArray<TPascalToken>; const AName: string): Boolean;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ATokens) - 1 do
  begin
    if (ATokens[mIndex].Kind = TPascalTokenKind.Identifier) and ATokens[mIndex + 1].IsSymbol(':') and
      SameText(ATokens[mIndex].Text, AName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Erstes Token des Namens an AIndex samt der Bezeichner davor: M in M.FMotor.Start.</summary>
function NameStart(const ATokens: TArray<TPascalToken>; AIndex: Integer): Integer;
begin
  Result := AIndex;
  while (Result >= 2) and ATokens[Result - 1].IsSymbol('.') and
    (ATokens[Result - 2].Kind = TPascalTokenKind.Identifier) do
  begin
    Dec(Result, 2);
  end;
end;

/// <summary>Kann der Name an AIndex ohne Klammer die Routine selbst meinen (F := M.Start, @Start, Melde(Start))? Als
/// Anweisung ist er ein Aufruf.</summary>
function InValuePlace(const ATokens: TArray<TPascalToken>; AIndex: Integer): Boolean;
var
  mBefore: Integer;
begin
  mBefore := NameStart(ATokens, AIndex) - 1;
  Result := (mBefore >= 0) and (ATokens[mBefore].IsSymbol(':=') or ATokens[mBefore].IsSymbol('@') or
    ATokens[mBefore].IsSymbol('(') or ATokens[mBefore].IsSymbol(',') or ATokens[mBefore].IsSymbol('='));
end;

/// <summary>Meldung zu einer Verwendung der geänderten Routine mit ACount Argumenten (ArgumentsAfter); '' wenn sie
/// passt oder schon vorher nicht passte. AValuePlace: Der Name steht, wo auch ein Methodenzeiger stehen kann.</summary>
function CallMessage(const AChange: TDeclarationChange; ACount: Integer; AValuePlace: Boolean): string;
var
  mCount: Integer;
  mAsValue: Boolean;
begin
  Result := '';
  mCount := Max(ACount, 0);
  // Ohne Klammer, obwohl sie Argumente braucht: Methodenzeiger, dessen Typ zur neuen Form passen muss. Von einem
  // Konstruktor gibt es keinen: TSport.Create meint dann einen anderen Typ.
  mAsValue := (ACount = cNoCall) and AValuePlace and (AChange.Before.MinArgs > 0) and
    (AChange.Before.Kind <> TIndexSymbolKind.Constructor_);
  if not mAsValue and not Fits(AChange.Before, mCount) then
  begin
    Exit;
  end;
  if not mAsValue and not AChange.FitsNow(mCount) then
  begin
    Result := cTexts[TChangeCheckText.ArityUse].Fmt([mCount, AChange.NowText]);
  end
  else if mAsValue or (AChange.Kind = TChangeKind.Overload) or AChange.OtherTypes(mCount) then
  begin
    Result := cTexts[TChangeCheckText.TypesUse].Fmt([AChange.NowText, HeadOf(AChange.Before)]);
  end;
end;

/// <summary>Meldung zur Stelle ATokens[AIndex] für AChange; '' wenn sie passt. ANamesValue: Der Verwender hat einen
/// eigenen Wert dieses Namens (NamesValue).</summary>
function UseMessage(const ATokens: TArray<TPascalToken>; AIndex: Integer; const AChange: TDeclarationChange;
  ANamesValue: Boolean): string;
var
  mCount: Integer;
begin
  Result := '';
  if InDeclaration(ATokens, AIndex) then
  begin
    Exit;
  end;
  if AChange.Kind = TChangeKind.Types then
  begin
    Exit(cTexts[TChangeCheckText.TypesUse].Fmt([AChange.NowText, HeadOf(AChange.Before)]));
  end;
  mCount := ArgumentsAfter(ATokens, AIndex);
  // Hinter einem Punkt steht nie der eigene Wert.
  if (mCount <> cNoCall) or not ANamesValue or (NameStart(ATokens, AIndex) < AIndex) then
  begin
    Result := CallMessage(AChange, mCount, InValuePlace(ATokens, AIndex));
  end;
end;

/// <summary>Aufrufe und Verwendungen in ATokens, die zu einer geänderten Signatur oder einem geänderten Typ nicht
/// mehr passen; je Zeile und Änderung eine Stelle. Entfernte Deklarationen meldet RemovedSites.</summary>
function UseSites(const AFileName: string; const ATokens: TArray<TPascalToken>;
  const AChanges: TArray<TDeclarationChange>): TArray<TSite>;
var
  mIndex, mLastLine: Integer;
  mChange: TDeclarationChange;
  mNamesValue: Boolean;
  mMessage: string;
begin
  Result := nil;
  for mChange in AChanges do
  begin
    if mChange.Kind in [TChangeKind.Removed, TChangeKind.Added] then
    begin
      Continue;
    end;
    mLastLine := -1;
    mNamesValue := NamesValue(ATokens, mChange.Before.Name);
    for mIndex := 0 to High(ATokens) do
    begin
      if (ATokens[mIndex].Kind = TPascalTokenKind.Identifier) and (ATokens[mIndex].StartPos.Line <> mLastLine) and
        SameText(ATokens[mIndex].Text, mChange.Before.Name) then
      begin
        mMessage := UseMessage(ATokens, mIndex, mChange, mNamesValue);
        if mMessage <> '' then
        begin
          mLastLine := ATokens[mIndex].StartPos.Line;
          Result := Result + [SiteOf(AFileName, mLastLine + 1, mMessage)];
        end;
      end;
    end;
  end;
end;

/// <summary>Hat die Methode ASymbol die frühere Form der Deklaration in AChange und keine der jetzigen? Bei anderer
/// Parameterzahl genügt diese; ein neuer Vorgabewert allein stört keinen Override.</summary>
function HasOldForm(const ASymbol: TIndexSymbol; const AChange: TDeclarationChange): Boolean;
var
  mVersion: TIndexSymbol;
begin
  if (AChange.Kind = TChangeKind.Arity) and
    (Length(AChange.Before.ParamTypes) <> Length(AChange.Versions[0].ParamTypes)) then
  begin
    Exit(Length(ASymbol.ParamTypes) = Length(AChange.Before.ParamTypes));
  end;
  Result := SameTypes(ASymbol, AChange.Before);
  for mVersion in AChange.Versions do
  begin
    Result := Result and not SameTypes(ASymbol, mVersion);
  end;
end;

/// <summary>Meldung zur Methode ASymbol eines Verwenders, die als Override oder Umsetzung einer Interface-Methode zur
/// früheren Form in AChange gehört; '' sonst.</summary>
function MemberMessage(const ASymbol: TIndexSymbol; const AChange: TDeclarationChange; AHeirs: TTypeHeirs): string;
var
  mOverride: Boolean;
begin
  Result := '';
  mOverride := ASymbol.HasDirective('override');
  if not SameText(ASymbol.Name, AChange.Before.Name) or not IsRoutine(AChange.Before.Kind) or
    not (mOverride or (AChange.OfInterface and (AChange.Kind <> TChangeKind.Removed))) then
  begin
    Exit;
  end;
  if not HasOldForm(ASymbol, AChange) or not AHeirs.IsHeir(AChange.Before.Container, ASymbol.Container) then
  begin
    Exit;
  end;
  if AChange.Kind = TChangeKind.Removed then
  begin
    Result := cTexts[TChangeCheckText.RemovedUse].Fmt([AChange.Before.QualifiedName, AChange.UnitName]);
  end
  else if mOverride then
  begin
    Result := cTexts[TChangeCheckText.OverrideUse].Fmt([ASymbol.QualifiedName, AChange.NowText]);
  end
  else
  begin
    Result := cTexts[TChangeCheckText.ImplementationUse].Fmt([ASymbol.QualifiedName, AChange.NowText]);
  end;
end;

/// <summary>Overrides und Umsetzungen von Interface-Methoden in AUnit, die nur zur früheren Form einer geänderten
/// Methode passen, an ihrer Deklaration.</summary>
function MemberSites(const AUnit: TUnitIndex; const AChanges: TArray<TDeclarationChange>; AHeirs: TTypeHeirs):
  TArray<TSite>;
var
  mSymbol: TIndexSymbol;
  mChange: TDeclarationChange;
  mSeen: TDictionary<string, Boolean>;
  mKey, mMessage: string;
begin
  Result := nil;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mSymbol in AUnit.Symbols do
    begin
      if (mSymbol.Container = '') or not IsRoutine(mSymbol.Kind) then
      begin
        Continue;
      end;
      // Der Rumpf steht unter demselben Namen noch einmal im Index, hinter der Deklaration.
      mKey := UpperCase(mSymbol.QualifiedName + '(' + string.Join(',', mSymbol.ParamTypes));
      if mSeen.ContainsKey(mKey) then
      begin
        Continue;
      end;
      mSeen.Add(mKey, True);
      for mChange in AChanges do
      begin
        mMessage := MemberMessage(mSymbol, mChange, AHeirs);
        if mMessage <> '' then
        begin
          Result := Result + [SiteOf(AUnit.FileName, mSymbol.SelectionRange.StartPos.Line + 1, mMessage)];
        end;
      end;
    end;
  finally
    mSeen.Free;
  end;
end;

/// <summary>Die entfernte Deklaration zum nicht auflösbaren Namen AName; False, wenn keine passt.</summary>
function RemovedNamed(const AChanges: TArray<TDeclarationChange>; const AName: string;
  out AChange: TDeclarationChange): Boolean;
var
  mChange: TDeclarationChange;
begin
  for mChange in AChanges do
  begin
    if (mChange.Kind = TChangeKind.Removed) and (SameText(AName, mChange.Before.Name) or
      EndsText('.' + mChange.Before.Name, AName)) then
    begin
      AChange := mChange;
      Exit(True);
    end;
  end;
  AChange := Default(TDeclarationChange);
  Result := False;
end;

{ TMcpChangeCheck }

constructor TMcpChangeCheck.Create(ACode: TMcpCodeTools; const AIndex: ISymbolIndex;
  const AReadText: TReferenceReadText);
begin
  inherited Create;
  FCode := ACode;
  FIndex := AIndex;
  FReadText := AReadText;
end;

/// <summary>Stand der geplanten Unit AAfter vorher: aus dem Index, sonst aus der gespeicherten Datei, sonst die
/// gleichnamige Unit an ihrem alten Ort; False für eine neue Unit.</summary>
function FindBefore(ACode: TMcpCodeTools; const AIndex: ISymbolIndex; const AReadText: TReferenceReadText;
  const AAfter: TUnitIndex; out ABefore: TUnitIndex): Boolean;
var
  mSaved: string;
begin
  Result := AIndex.FindFile(AAfter.FileName, ABefore);
  if Result then
  begin
    Exit;
  end;
  if Assigned(AReadText) and AReadText(AAfter.FileName, mSaved) then
  begin
    ABefore := ACode.UnitOf(AAfter.FileName, mSaved);
    Exit(True);
  end;
  Result := TMcpCodeTools.SavedUnit(AIndex, AAfter, ABefore);
end;

/// <summary>Geplante Units: neuer Text samt Stand vorher und nachher, beide gelesen wie der Index.</summary>
function PlannedUnits(ACode: TMcpCodeTools; const AIndex: ISymbolIndex; const AReadText: TReferenceReadText;
  const AFiles: TArray<TMcpPlannedFile>): TArray<TPlannedUnit>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(AFiles));
  for mIndex := 0 to High(AFiles) do
  begin
    Result[mIndex].FileName := AFiles[mIndex].FileName;
    Result[mIndex].Text := ACode.CheckedText(AFiles[mIndex].FileName, AFiles[mIndex].Text, AFiles[mIndex].StartLine,
      AFiles[mIndex].EndLine);
    Result[mIndex].After := ACode.UnitOf(AFiles[mIndex].FileName, Result[mIndex].Text);
    Result[mIndex].HasBefore := FindBefore(ACode, AIndex, AReadText, Result[mIndex].After, Result[mIndex].Before);
  end;
end;

function IsPlanned(const APlanned: TArray<TPlannedUnit>; const AFileName: string): Boolean;
var
  mPlanned: TPlannedUnit;
begin
  for mPlanned in APlanned do
  begin
    if TPathKeys.Same(mPlanned.FileName, AFileName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Kopie von AIndex mit den geplanten Units statt der gespeicherten; AIndex bleibt unverändert.</summary>
function OverlayOf(const AIndex: ISymbolIndex; const APlanned: TArray<TPlannedUnit>): ISymbolIndex;
var
  mUnits: TArray<TUnitIndex>;
  mIndex: Integer;
begin
  SetLength(mUnits, Length(APlanned));
  for mIndex := 0 to High(APlanned) do
  begin
    mUnits[mIndex] := APlanned[mIndex].After;
  end;
  Result := TMcpCodeTools.Overlay(AIndex, mUnits);
end;

function UsesUnit(const AUnit: TUnitIndex; const AUnitName: string): Boolean;
var
  mName: string;
begin
  for mName in AUnit.InterfaceUses + AUnit.ImplementationUses do
  begin
    if SameText(mName, AUnitName) or EndsText('.' + mName, AUnitName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Nicht geänderte Projekt-Units der Überlagerung AOverlay, die eine Unit mit geänderten Deklarationen
/// einbinden.</summary>
function DependentsOf(const AOverlay: ISymbolIndex; const APlanned: TArray<TPlannedUnit>;
  const AChanges: TArray<TDeclarationChange>): TArray<TDependent>;
var
  mUnit: TUnitIndex;
  mChange: TDeclarationChange;
  mDependent: TDependent;
begin
  Result := nil;
  for mUnit in AOverlay.Units do
  begin
    if mUnit.Library_ or IsPlanned(APlanned, mUnit.FileName) then
    begin
      Continue;
    end;
    mDependent.FileName := mUnit.FileName;
    mDependent.Changes := nil;
    for mChange in AChanges do
    begin
      if UsesUnit(mUnit, mChange.UnitName) then
      begin
        mDependent.Changes := mDependent.Changes + [mChange];
      end;
    end;
    if Length(mDependent.Changes) > 0 then
    begin
      Result := Result + [mDependent];
    end;
  end;
end;

/// <summary>Gibt es in AChanges eine entfernte Deklaration, die kein Typ ist? Nur sie braucht die Namensauflösung,
/// Typen findet RemovedTypeSites am Namen.</summary>
function HasRemovedValue(const AChanges: TArray<TDeclarationChange>): Boolean;
var
  mChange: TDeclarationChange;
begin
  for mChange in AChanges do
  begin
    if (mChange.Kind = TChangeKind.Removed) and not (mChange.Before.Kind in cTypeKinds) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Gibt es in AChanges eine neue Methode eines Interface?</summary>
function HasAddedMethod(const AChanges: TArray<TDeclarationChange>): Boolean;
var
  mChange: TDeclarationChange;
begin
  Result := False;
  for mChange in AChanges do
  begin
    Result := Result or (mChange.Kind = TChangeKind.Added);
  end;
end;

/// <summary>Trägt zu jeder Stelle den Quelltext ihrer Zeile ein.</summary>
procedure AddCode(var ASites: TArray<TSite>; const AText: string);
var
  mLines: TArray<string>;
  mIndex: Integer;
begin
  mLines := TTextLines.SplitLines(AText);
  for mIndex := 0 to High(ASites) do
  begin
    ASites[mIndex].Code := Trim(TTextLines.LineAt(mLines, ASites[mIndex].Line - 1));
  end;
end;

/// <summary>Sieht AUnit den Typ AName noch, weil sie ihn selbst deklariert oder eine andere Unit ihrer uses-Listen (er
/// ist umgezogen oder heißt wie ein anderer)?</summary>
function SeesType(const AOverlay: ISymbolIndex; const AUnit: TUnitIndex; const AName: string): Boolean;
var
  mFound: TSymbolLocation;
begin
  for mFound in AOverlay.FindSymbols(AName) do
  begin
    if (mFound.Symbol.Kind in cTypeKinds) and (TPathKeys.Same(mFound.FileName, AUnit.FileName) or
      (mFound.Symbol.InInterface and UsesUnit(AUnit, mFound.UnitName))) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Jede Nennung des entfernten Typs aus AChange in ATokens, einem Verwender: als Vorfahr, Feld-, Parameter-
/// und Variablentyp oder im Ausdruck. Über den Namen statt über die Regel unresolved-type: Die schweigt in Klassen mit
/// unbekanntem Vorfahren, etwa in Formularen ohne VCL im Index.</summary>
function TypeSites(const AFileName: string; const ATokens: TArray<TPascalToken>; const AChange: TDeclarationChange):
  TArray<TSite>;
var
  mToken: TPascalToken;
begin
  Result := nil;
  for mToken in ATokens do
  begin
    if (mToken.Kind = TPascalTokenKind.Identifier) and SameText(mToken.Text, AChange.Before.Name) then
    begin
      Result := Result + [SiteOf(AFileName, mToken.StartPos.Line + 1,
        cTexts[TChangeCheckText.RemovedUse].Fmt([AChange.Before.Name, AChange.UnitName]))];
    end;
  end;
end;

/// <summary>Nennungen aller entfernten Typen in AText, dem Inhalt des Verwenders ADependent mit dem Index-Eintrag
/// AUnit.</summary>
function RemovedTypeSites(const ATools: TDependentTools; const AText: string; const ADependent: TDependent;
  const AUnit: TUnitIndex): TArray<TSite>;
var
  mTokens: TArray<TPascalToken>;
  mChange: TDeclarationChange;
begin
  Result := nil;
  mTokens := CodeTokens(AText);
  for mChange in ADependent.Changes do
  begin
    if (mChange.Kind = TChangeKind.Removed) and (mChange.Before.Kind in cTypeKinds) and
      not SeesType(ATools.Overlay, AUnit, mChange.Before.Name) then
    begin
      Result := Result + TypeSites(ADependent.FileName, mTokens, mChange);
    end;
  end;
end;

/// <summary>Verwendungen entfernter Deklarationen in AText, dem Inhalt des Verwenders ADependent, die sich über der
/// Überlagerung nicht mehr auflösen lassen oder nur noch private Mitglieder meinen.</summary>
function RemovedSites(const ATools: TDependentTools; const AText: string; const ADependent: TDependent):
  TArray<TSite>;
var
  mName: TUnresolvedName;
  mFinding: TRuleFinding;
  mChange: TDeclarationChange;
begin
  Result := nil;
  // Zuerst die Namen: Sie laden benutzte Units in die Überlagerung nach, CheckOver lädt selbst nichts.
  for mName in ATools.Code.UnresolvedNames(ADependent.FileName, AText) do
  begin
    if RemovedNamed(ADependent.Changes, mName.Name, mChange) then
    begin
      Result := Result + [SiteOf(ADependent.FileName, mName.Range.StartPos.Line + 1,
        cTexts[TChangeCheckText.RemovedUse].Fmt([mName.Name, mChange.UnitName]))];
    end;
  end;
  for mFinding in ATools.Scope.Checks.CheckOver(ATools.Overlay, TArray<string>.Create(cPrivateUseRule),
    ADependent.FileName, TTextNames.RelativeTo(ATools.Scope.Root, ADependent.FileName), AText,
    ATools.Scope.Settings) do
  begin
    // Syntaxfehler und Sprachmerkmale meldet CheckOver auch bei einer Auswahl der Regeln.
    if SameText(mFinding.RuleId, cPrivateUseRule) and
      RemovedNamed(ADependent.Changes, TStringLiterals.TextOf(AText, mFinding.Range), mChange) then
    begin
      Result := Result + [SiteOf(ADependent.FileName, mFinding.Range.StartPos.Line + 1, mFinding.Message)];
    end;
  end;
end;

/// <summary>Klassen in AText, dem Inhalt des Verwenders ADependent, denen eine neue Interface-Methode fehlt.</summary>
function MissingMethodSites(const ATools: TDependentTools; const AText: string; const ADependent: TDependent):
  TArray<TSite>;
var
  mFinding: TRuleFinding;
  mChange: TDeclarationChange;
begin
  Result := nil;
  if not HasAddedMethod(ADependent.Changes) then
  begin
    Exit;
  end;
  for mFinding in ATools.Scope.Checks.CheckOver(ATools.Overlay, TArray<string>.Create(cMissingMethodRule),
    ADependent.FileName, TTextNames.RelativeTo(ATools.Scope.Root, ADependent.FileName), AText,
    ATools.Scope.Settings) do
  begin
    for mChange in ADependent.Changes do
    begin
      // Nur Fehlendes aus diesem Plan: Die Meldung nennt die Methoden.
      if (mChange.Kind = TChangeKind.Added) and SameText(mFinding.RuleId, cMissingMethodRule) and
        ContainsText(mFinding.Message, mChange.Before.Name) then
      begin
        Result := Result + [SiteOf(ADependent.FileName, mFinding.Range.StartPos.Line + 1, mFinding.Message)];
      end;
    end;
  end;
end;

/// <summary>ASites eines Verwenders ohne Wiederholungen (gleiche Zeile und Meldung): Zwei geänderte Überladungen und
/// zwei Wege zu einem entfernten Namen nennen dieselbe Stelle.</summary>
function DistinctSites(const ASites: TArray<TSite>): TArray<TSite>;
var
  mSeen: TDictionary<string, Boolean>;
  mSite: TSite;
  mKey: string;
begin
  Result := nil;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mSite in ASites do
    begin
      mKey := IntToStr(mSite.Line) + '|' + mSite.Message;
      if not mSeen.ContainsKey(mKey) then
      begin
        mSeen.Add(mKey, True);
        Result := Result + [mSite];
      end;
    end;
  finally
    mSeen.Free;
  end;
end;

/// <summary>Stellen eines Verwenders: Aufrufe und Verwendungen geänderter Signaturen, Overrides und Umsetzungen in der
/// alten Form, Klassen ohne eine neue Interface-Methode und entfernte Deklarationen.</summary>
function DependentSites(const ATools: TDependentTools; const AText: string; const ADependent: TDependent):
  TArray<TSite>;
var
  mUnit: TUnitIndex;
begin
  Result := UseSites(ADependent.FileName, CodeTokens(AText), ADependent.Changes) + MissingMethodSites(ATools, AText,
    ADependent);
  if ATools.Overlay.FindFile(ADependent.FileName, mUnit) then
  begin
    Result := Result + MemberSites(mUnit, ADependent.Changes, ATools.Heirs) + RemovedTypeSites(ATools, AText,
      ADependent, mUnit);
  end;
  if HasRemovedValue(ADependent.Changes) then
  begin
    Result := Result + RemovedSites(ATools, AText, ADependent);
  end;
  Result := DistinctSites(Result);
  AddCode(Result, AText);
end;

/// <summary>Grund, die Prüfung der Verwender zu beenden, mit der Zahl der übrigen; '' = weiter.</summary>
function StopReason(const ARequest: TMcpChangeCheckRequest; const AWatch: TStopwatch; AChecked, ATotal: Integer):
  string;
begin
  Result := '';
  if Assigned(ARequest.Cancelled) and ARequest.Cancelled() then
  begin
    Result := cTexts[TChangeCheckText.Cancelled].Fmt([ATotal - AChecked]);
  end
  else if (ARequest.TimeoutMs > 0) and (AWatch.ElapsedMilliseconds >= ARequest.TimeoutMs) then
  begin
    Result := cTexts[TChangeCheckText.TimeLimit].Fmt([ARequest.TimeoutMs, ATotal - AChecked]);
  end
  else if AChecked >= cMaxDependents then
  begin
    Result := cTexts[TChangeCheckText.MoreDependents].Fmt([cMaxDependents, ATotal - AChecked]);
  end;
end;

function AllChanges(const APlanned: TArray<TPlannedUnit>): TArray<TDeclarationChange>;
var
  mPlanned: TPlannedUnit;
begin
  Result := nil;
  for mPlanned in APlanned do
  begin
    if mPlanned.HasBefore then
    begin
      Result := Result + ChangesOf(mPlanned.Before, mPlanned.After);
    end;
  end;
end;

procedure AddChanges(ALines: TStrings; const AChanges: TArray<TDeclarationChange>);
var
  mChange: TDeclarationChange;
begin
  ALines.Add('');
  if Length(AChanges) = 0 then
  begin
    ALines.Add(cTexts[TChangeCheckText.NoDeclarationChanges].Text);
    Exit;
  end;
  ALines.Add(cTexts[TChangeCheckText.DeclarationChanges].Fmt([Length(AChanges)]));
  for mChange in AChanges do
  begin
    case mChange.Kind of
      TChangeKind.Removed:
        ALines.Add(cTexts[TChangeCheckText.Removed].Fmt([mChange.UnitName, mChange.Before.QualifiedName]));
      TChangeKind.Added:
        ALines.Add(cTexts[TChangeCheckText.Added].Fmt([mChange.UnitName, HeadOf(mChange.Before)]));
      TChangeKind.Overload:
        ALines.Add(cTexts[TChangeCheckText.OverloadChanged].Fmt([mChange.UnitName, HeadOf(mChange.Before),
          mChange.NowText]));
    else
      ALines.Add(cTexts[TChangeCheckText.Changed].Fmt([mChange.UnitName, HeadOf(mChange.Before), mChange.NowText]));
    end;
  end;
end;

/// <summary>Trägt die Stellen ASites aus AChecked Verwendern ein. ARemovedUnchecked: Entfernte Deklarationen ließen
/// sich dort nicht prüfen; keine Stelle ist dann keine Entwarnung.</summary>
procedure AddSites(ALines: TStrings; const ARoot: string; AChecked: Integer; const ASites: TArray<TSite>;
  ARemovedUnchecked: Boolean);
var
  mIndex: Integer;
  mNone: TChangeCheckText;
begin
  ALines.Add('');
  if Length(ASites) = 0 then
  begin
    mNone := TChangeCheckText.DependentsClean;
    if ARemovedUnchecked then
    begin
      mNone := TChangeCheckText.DependentsPartly;
    end;
    ALines.Add(cTexts[mNone].Fmt([AChecked]));
    Exit;
  end;
  ALines.Add(cTexts[TChangeCheckText.DependentsFound].Fmt([AChecked, Length(ASites)]));
  for mIndex := 0 to High(ASites) do
  begin
    if mIndex >= cMaxSites then
    begin
      ALines.Add(cTexts[TChangeCheckText.MoreSites].Fmt([Length(ASites) - cMaxSites]));
      Break;
    end;
    ALines.Add(Format('  %s(%d): %s – %s', [TTextNames.RelativeTo(ARoot, ASites[mIndex].FileName), ASites[mIndex].Line,
      ASites[mIndex].Code, ASites[mIndex].Message]));
  end;
  ALines.Add(cTexts[TChangeCheckText.SameNames].Text);
  if ARemovedUnchecked then
  begin
    ALines.Add(cTexts[TChangeCheckText.RemovedUnchecked].Text);
  end;
end;

/// <summary>Prüft die Verwender der geänderten Deklarationen bis zum Zeitlimit, zum Abbruch oder zur Höchstzahl
/// und hängt die Stellen an ALines.</summary>
procedure AddDependents(ALines: TStrings; const ATools: TDependentTools; const AReadText: TReferenceReadText;
  const APlanned: TArray<TPlannedUnit>; const AChanges: TArray<TDeclarationChange>;
  const ARequest: TMcpChangeCheckRequest);
var
  mDependents: TArray<TDependent>;
  mSites: TArray<TSite>;
  mWatch: TStopwatch;
  mChecked: Integer;
  mText, mStop: string;
begin
  mDependents := DependentsOf(ATools.Overlay, APlanned, AChanges);
  mWatch := TStopwatch.StartNew;
  mSites := nil;
  mChecked := 0;
  mStop := '';
  while mChecked < Length(mDependents) do
  begin
    mStop := StopReason(ARequest, mWatch, mChecked, Length(mDependents));
    if mStop <> '' then
    begin
      Break;
    end;
    if AReadText(mDependents[mChecked].FileName, mText) then
    begin
      mSites := mSites + DependentSites(ATools, mText, mDependents[mChecked]);
    end;
    Inc(mChecked);
  end;
  AddSites(ALines, ATools.Scope.Root, mChecked, mSites, (mChecked > 0) and HasRemovedValue(AChanges) and
    not TUnresolvedNames.Available(ATools.Overlay));
  if mStop <> '' then
  begin
    ALines.Add(mStop);
  end;
end;

function TMcpChangeCheck.Run(const AScope: TMcpRuleScope; const ARequest: TMcpChangeCheckRequest): string;
var
  mPlanned: TArray<TPlannedUnit>;
  mPlannedUnit: TPlannedUnit;
  mTools: TDependentTools;
  mLines: TStringList;
  mChanges: TArray<TDeclarationChange>;
begin
  mPlanned := PlannedUnits(FCode, FIndex, FReadText, ARequest.Files);
  mTools := Default(TDependentTools);
  mTools.Scope := AScope;
  mTools.Overlay := OverlayOf(FIndex, mPlanned);
  mLines := TStringList.Create;
  try
    mTools.Code := FCode.OverIndex(mTools.Overlay);
    mTools.Heirs := TTypeHeirs.Create(mTools.Overlay);
    mLines.Add(cTexts[TChangeCheckText.Header].Fmt([Length(mPlanned)]));
    for mPlannedUnit in mPlanned do
    begin
      TJsonRpcCurrentRequest.ThrowIfCancellationRequested;
      mLines.Add('');
      mLines.Add(mTools.Code.CheckCode(AScope, mPlannedUnit.FileName, mPlannedUnit.Text, 0, 0));
    end;
    mChanges := AllChanges(mPlanned);
    AddChanges(mLines, mChanges);
    if not ARequest.Dependents then
    begin
      mLines.Add(cTexts[TChangeCheckText.DependentsOff].Text);
    end
    else if Length(mChanges) > 0 then
    begin
      AddDependents(mLines, mTools, FReadText, mPlanned, mChanges, ARequest);
    end;
    Result := TrimRight(mLines.Text);
  finally
    mTools.Heirs.Free;
    mTools.Code.Free;
    mLines.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.ChangeCheck', cTexts);

end.
