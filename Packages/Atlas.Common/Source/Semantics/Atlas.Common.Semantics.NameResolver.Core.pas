/// <summary>Kern der Namensauflösung: legt die Teile von TNameResolver an, verbindet sie und gibt sie frei.</summary>
/// <remarks>
/// Kern der Namensauflösung: legt die Teile von TNameResolver an, verbindet sie (der Typ von Inline-Variablen
/// kommt aus den Ausdrücken) und gibt sie rückwärts frei. TNameResolver reicht seine Aufrufe an diese Teile
/// weiter.</remarks>
unit Atlas.Common.Semantics.NameResolver.Core;

interface

uses
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.Contract,
  Atlas.Common.Semantics.NameResolver.Symbols,
  Atlas.Common.Semantics.NameResolver.Place,
  Atlas.Common.Semantics.NameResolver.Units,
  Atlas.Common.Semantics.NameResolver.Lookup,
  Atlas.Common.Semantics.NameResolver.Typing,
  Atlas.Common.Semantics.NameResolver.Members,
  Atlas.Common.Semantics.NameResolver.Locals,
  Atlas.Common.Semantics.NameResolver.Expressions,
  Atlas.Common.Semantics.NameResolver.Chains,
  Atlas.Common.Semantics.NameResolver.Candidates,
  Atlas.Common.Semantics.NameResolver.Queries;

type
  TResolverCore = class
  private
    FParts: TResolverParts;
    FExpressions: TResolverExpressions;
    FChains: TResolverChains;
    FCandidates: TResolverCandidates;
    FQueries: TResolverQueries;
    /// <summary>Typ eines Ausdrucks für TResolverTyping (Inline-Variablen ohne Typangabe).</summary>
    function InferFunc: TResolverInferFunc;
  public
    /// <summary>Legt alle Teile über AIndex an und verbindet sie; AEnsureUnit lädt fehlende Units nach (nil: nur der
    /// Index), ATreeUnits teilt die Auswertung des Baums (darf nil sein).</summary>
    constructor Create(const AIndex: ISymbolIndex; const AEnsureUnit: TEnsureUnitFunc; const ATreeUnits: ITreeUnits);
    destructor Destroy; override;
    /// <summary>Ort der Auflösung (Baum, Stelle, Unit); gehört dem Kern.</summary>
    property Place: TResolverPlace read FParts.Place;
    /// <summary>Suche nach Units und uses; gehört dem Kern.</summary>
    property Units: TResolverUnits read FParts.Units;
    /// <summary>Namenssuche auf Unit-Ebene samt uses; gehört dem Kern.</summary>
    property Lookup: TResolverLookup read FParts.Lookup;
    /// <summary>Typen von Symbolen und Vorfahren; gehört dem Kern.</summary>
    property Typing: TResolverTyping read FParts.Typing;
    /// <summary>Mitglieder von Typen; gehört dem Kern.</summary>
    property Members: TResolverMembers read FParts.Members;
    /// <summary>Lokale Namen der umgebenden Routinen (Parameter, Variablen, lokale Routinen); gehört dem
    /// Kern.</summary>
    property Locals: TResolverLocals read FParts.Locals;
    /// <summary>Auflösung von Ausdrücken; gehört dem Kern.</summary>
    property Expressions: TResolverExpressions read FExpressions;
    /// <summary>Auflösung von Namensketten (A.B.C); gehört dem Kern.</summary>
    property Chains: TResolverChains read FChains;
    /// <summary>Kandidaten für die Vervollständigung, innerster Bereich zuerst; gehört dem Kern.</summary>
    property Candidates: TResolverCandidates read FCandidates;
    /// <summary>Abfragen für Prüfregeln, Codeaktionen und Navigation; gehören dem Kern.</summary>
    property Queries: TResolverQueries read FQueries;
  end;

implementation

uses
  Atlas.Common.Pascal.SyntaxTree;

{ TResolverCore }

constructor TResolverCore.Create(const AIndex: ISymbolIndex; const AEnsureUnit: TEnsureUnitFunc;
  const ATreeUnits: ITreeUnits);
begin
  inherited Create;
  FParts.Place := TResolverPlace.Create(AIndex, ATreeUnits);
  FParts.Units := TResolverUnits.Create(FParts.Place, AEnsureUnit);
  FParts.Lookup := TResolverLookup.Create(FParts.Place, FParts.Units);
  FParts.Typing := TResolverTyping.Create(FParts.Place, FParts.Units, FParts.Lookup);
  FParts.Members := TResolverMembers.Create(FParts.Place, FParts.Units, FParts.Typing);
  FParts.Locals := TResolverLocals.Create(FParts.Place, FParts.Units, FParts.Lookup);
  FExpressions := TResolverExpressions.Create(FParts);
  FChains := TResolverChains.Create(FParts, FExpressions);
  FCandidates := TResolverCandidates.Create(FParts, FExpressions, FChains);
  FQueries := TResolverQueries.Create(FParts, FExpressions, FChains);
  FParts.Typing.Infer := InferFunc();
  FParts.Typing.Locals := FParts.Locals;
end;

destructor TResolverCore.Destroy;
begin
  if FParts.Typing <> nil then
  begin
    FParts.Typing.Infer := nil;
    FParts.Typing.Locals := nil;
  end;
  FQueries.Free;
  FCandidates.Free;
  FChains.Free;
  FExpressions.Free;
  FParts.Locals.Free;
  FParts.Members.Free;
  FParts.Typing.Free;
  FParts.Lookup.Free;
  FParts.Units.Free;
  FParts.Place.Free;
  inherited;
end;

function TResolverCore.InferFunc: TResolverInferFunc;
var
  mExpressions: TResolverExpressions;
begin
  // Eigene Routine, damit die Methodenreferenz nur diese Variable einfängt (kein Kreis über Self).
  mExpressions := FExpressions;
  Result :=
    function(ANode: TSyntaxNode; out AResult: TResolvedSymbol): Boolean
    begin
      // var X := Überladung(Unbekannt): Typ offen, nicht der der ersten Überladung.
      Result := mExpressions.ExprSymbol(ANode, AResult) and not mExpressions.AmbiguousResult(ANode);
    end;
end;

end.
