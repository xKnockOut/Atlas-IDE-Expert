/// <summary>Geerbte Mitglieder einer Klasse bzw. eines Interfaces je Vorfahr.</summary>
/// <remarks>
/// Geerbte Mitglieder einer Klasse bzw. eines Interfaces je Vorfahr (#2581, atlas.server.inheritedMembers):
///   - Vorfahren nächster zuerst, wie die Namensauflösung sie findet (auch generische Vorfahren und
///     Vorfahr-Interfaces); bricht die Kette ab, nennt Missing den Vorfahr, der nicht aufzulösen war.
///   - Je Vorfahr die von der abgeleiteten Klasse aus sichtbaren Methoden, Konstruktoren, Properties und Felder:
///     strict private nie, private nur aus derselben Datei.
///   - Overridden: Die eigene Klasse oder ein näherer Vorfahr überschreibt die Methode mit gleichem Namen und
///     gleichen Parametertypen (override); Überladungen mit anderer Signatur zählen nicht.
///   - IsAbstract: Methode mit der Direktive abstract; zusammen mit nicht Overridden fehlt eine
///     Überschreibung.</remarks>
unit Lsp.Internals.InheritedMembers;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver;

type
  /// <summary>Ein geerbtes Mitglied, wie es die Gliederung zeigt.</summary>
  TInheritedMember = record
    Name: string;
    Kind: TIndexSymbolKind;
    Visibility: TIndexVisibility;
    /// <summary>Kopf der Deklaration wie im Index.</summary>
    Signature: string;
    FileName: string;
    /// <summary>Stelle des Namens in FileName.</summary>
    Range: TTextRange;
    IsVirtual: Boolean;
    IsAbstract: Boolean;
    /// <summary>Die eigene Klasse oder ein näherer Vorfahr überschreibt die Methode.</summary>
    Overridden: Boolean;
  end;

  /// <summary>Ein Vorfahr samt seinen sichtbaren Mitgliedern.</summary>
  TInheritedAncestor = record
    Name: string;
    UnitName: string;
    FileName: string;
    /// <summary>1 = direkter Vorfahr.</summary>
    Depth: Integer;
    /// <summary>Aus RTL, VCL oder einer anderen Bibliothek (nicht aus dem Projekt).</summary>
    Library_: Boolean;
    Members: TArray<TInheritedMember>;
  end;

  TInheritedTypeMembers = record
    Found: Boolean;
    Ancestors: TArray<TInheritedAncestor>;
    /// <summary>Vorfahr, an dem die Kette abbrach; '' = vollständig bis TObject bzw. IInterface.</summary>
    Missing: string;
  end;

  TInheritedMembers = class
  public
    /// <summary>Geerbte Mitglieder des Typs ATypeName der Unit AUnit (Stand des Editors).</summary>
    class function Collect(AResolver: TNameResolver; const AUnit: TUnitIndex;
      const ATypeName: string): TInheritedTypeMembers; static;
    /// <summary>Schlüssel einer Methode für den Vergleich beim Überschreiben: Name und Parametertypen.</summary>
    class function SignatureKey(const ASymbol: TIndexSymbol): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Text.PathKeys,
  Atlas.Common.Semantics.NameResolver.Symbols;

const
  cMemberKinds = [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_, TIndexSymbolKind.Property_,
    TIndexSymbolKind.Field];
  cRootTypes: array [0 .. 2] of string = ('TObject', 'IInterface', 'IUnknown');

function HasDirective(const ASymbol: TIndexSymbol; const ADirective: string): Boolean;
begin
  Result := MatchText(ADirective, ASymbol.Directives);
end;

/// <summary>Von der abgeleiteten Klasse aus sichtbar: strict private nie, private nur in derselben Datei.
/// </summary>
function VisibleFromDescendant(const ASymbol: TIndexSymbol; ASameFile: Boolean): Boolean;
begin
  Result := (ASymbol.Visibility <> TIndexVisibility.StrictPrivate) and
    ((ASymbol.Visibility <> TIndexVisibility.Private) or ASameFile);
end;

/// <summary>Steht ASymbol in der Deklaration des Typs ATypeRange (nicht als Rumpf im implementation-Teil)?
/// </summary>
function DeclaredInside(const ASymbol: TIndexSymbol; const ATypeRange: TTextRange): Boolean;
begin
  Result := (ASymbol.FileName <> '') or ((ASymbol.Range.StartPos.Line >= ATypeRange.StartPos.Line) and
    (ASymbol.Range.StartPos.Line <= ATypeRange.EndPos.Line));
end;

/// <summary>Merkt die Methoden von AContainer in AUnit, die mit override überschreiben.</summary>
procedure AddOverrides(AOverrides: TDictionary<string, Boolean>; const AUnit: TUnitIndex;
  const AContainer: string);
var
  mSymbol: TIndexSymbol;
begin
  for mSymbol in AUnit.Symbols do
  begin
    if SameText(mSymbol.Container, AContainer) and HasDirective(mSymbol, 'override') then
    begin
      AOverrides.AddOrSetValue(TInheritedMembers.SignatureKey(mSymbol), True);
    end;
  end;
end;

function MemberOf(const AUnit: TUnitIndex; const ASymbol: TIndexSymbol;
  AOverrides: TDictionary<string, Boolean>): TInheritedMember;
begin
  Result := Default(TInheritedMember);
  Result.Name := ASymbol.Name;
  Result.Kind := ASymbol.Kind;
  Result.Visibility := ASymbol.Visibility;
  Result.Signature := ASymbol.Signature;
  Result.FileName := IfThen(ASymbol.FileName <> '', ASymbol.FileName, AUnit.FileName);
  Result.Range := ASymbol.SelectionRange;
  Result.IsVirtual := ASymbol.IsVirtual;
  Result.IsAbstract := HasDirective(ASymbol, 'abstract');
  Result.Overridden := (ASymbol.Kind = TIndexSymbolKind.Method) and
    AOverrides.ContainsKey(TInheritedMembers.SignatureKey(ASymbol));
end;

function AncestorOf(const AAncestor: TResolvedSymbol; const AUnit: TUnitIndex; ADepth: Integer;
  const AOwnFile: string; AOverrides: TDictionary<string, Boolean>): TInheritedAncestor;
var
  mSymbol: TIndexSymbol;
  mSameFile: Boolean;
begin
  Result := Default(TInheritedAncestor);
  Result.Name := AAncestor.QualifiedName;
  Result.UnitName := AUnit.UnitName;
  Result.FileName := AUnit.FileName;
  Result.Depth := ADepth;
  Result.Library_ := AUnit.Library_;
  mSameFile := TPathKeys.Same(AUnit.FileName, AOwnFile);
  for mSymbol in AUnit.Symbols do
  begin
    if SameText(mSymbol.Container, AAncestor.QualifiedName) and (mSymbol.Kind in cMemberKinds) and
      not mSymbol.Unavailable and VisibleFromDescendant(mSymbol, mSameFile) and
      DeclaredInside(mSymbol, AAncestor.Range) then
    begin
      Result.Members := Result.Members + [MemberOf(AUnit, mSymbol, AOverrides)];
    end;
  end;
end;

/// <summary>Erster Vorfahr von ASymbol, wenn er kein Wurzeltyp ist; sonst ''.</summary>
function OpenAncestor(const ASymbol: TResolvedSymbol): string;
begin
  Result := '';
  if (Length(ASymbol.Ancestors) > 0) and not MatchText(ASymbol.Ancestors[0], cRootTypes) then
  begin
    Result := ASymbol.Ancestors[0];
  end;
end;

{ TInheritedMembers }

class function TInheritedMembers.SignatureKey(const ASymbol: TIndexSymbol): string;
begin
  Result := UpperCase(ASymbol.Name + '(' + string.Join(';', ASymbol.ParamTypes) + ')');
end;

class function TInheritedMembers.Collect(AResolver: TNameResolver; const AUnit: TUnitIndex;
  const ATypeName: string): TInheritedTypeMembers;
var
  mOwn, mLast: TResolvedSymbol;
  mOverrides: TDictionary<string, Boolean>;
  mList: TList<TInheritedAncestor>;
  mResult: TInheritedTypeMembers;
  mOwnFile: string;
begin
  mResult := Default(TInheritedTypeMembers);
  mResult.Found := AResolver.Queries.ResolveTypeFrom(AUnit, ATypeName, mOwn);
  if not mResult.Found then
  begin
    Exit(mResult);
  end;
  mLast := mOwn;
  // Lokal statt des const-Parameters: Die anonyme Methode fängt nur Variablen ein.
  mOwnFile := AUnit.FileName;
  mOverrides := TDictionary<string, Boolean>.Create;
  mList := TList<TInheritedAncestor>.Create;
  try
    AddOverrides(mOverrides, AUnit, mOwn.QualifiedName);
    AResolver.Queries.WalkAncestors(mOwn,
      procedure(const AAncestor: TResolvedSymbol; const AAncestorUnit: TUnitIndex; ADepth: Integer)
      begin
        mList.Add(AncestorOf(AAncestor, AAncestorUnit, ADepth, mOwnFile, mOverrides));
        // Was dieser Vorfahr überschreibt, ist für die weiter entfernten überschrieben.
        AddOverrides(mOverrides, AAncestorUnit, AAncestor.QualifiedName);
        mLast := AAncestor;
      end);
    mResult.Ancestors := mList.ToArray;
    mResult.Missing := OpenAncestor(mLast);
  finally
    mList.Free;
    mOverrides.Free;
  end;
  Result := mResult;
end;

end.
