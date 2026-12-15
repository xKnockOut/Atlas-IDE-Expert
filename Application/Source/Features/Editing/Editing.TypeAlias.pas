unit Editing.TypeAlias;

// Typ-Alias einführen und auflösen (#681):
//   - Targets: Typausdrücke an einer Stelle, für die ein Alias lohnt
//     (generische Typen mit Argumenten, Arrays, Mengen, Methodenreferenzen
//     und prozedurale Typen), der äußere zuerst; mit Namensvorschlag aus
//     dem Zusammenhang (Feld FGroups mit TList<TKunde> -> TKundeGroups).
//     Offene generische Parameter (TList<T> in TBox<T>) ergeben keinen
//     Alias, Delphi kennt keine generischen Aliase; OpenParams nennt sie.
//   - Introduce: schreibt "TName = Ausdruck;" in den type-Abschnitt vor der
//     ersten Verwendung (bei Bedarf mit Vorwärtsdeklaration der eigenen
//     Klasse), im Projekt immer in den interface-Teil, und ersetzt die
//     Stelle, alle gleichen Ausdrücke der Unit oder des Projekts. Gleich
//     heißt: gleiche aufgelöste Typen (TTypeAliasLookup.Key), nicht gleicher
//     Text. Andere Units nur, wenn sie die Unit einbinden.
//   - InlineAlias: ersetzt die Verwendungen eines Alias X = Y durch Y und
//     entfernt ihn, wenn keine bleibt. Ohne Typnamen (Array, Menge,
//     prozeduraler Typ) nur dort, wo Delphi einen Typausdruck annimmt
//     (Feld, Variable, Konstante, Typdeklaration, Element eines Arrays);
//     Parameter, Ergebnisse, Properties, Typargumente und Ausdrücke behalten
//     den Alias. X = type Y ist ein eigener Typ und wird nicht aufgelöst.
// Atlas schreibt immer die zuweisungsverträgliche Form X = Y.

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Editing.TypeAlias.Shared;

type
  // Typen liegen in Editing.TypeAlias.Shared (#3901); hier bleiben sie für Aufrufer erreichbar.
  TTypeAliasScope = Editing.TypeAlias.Shared.TTypeAliasScope;
  TTypeKeyFunc = Editing.TypeAlias.Shared.TTypeKeyFunc;
  TTypeNameTakenFunc = Editing.TypeAlias.Shared.TTypeNameTakenFunc;
  TTypeUnitFunc = Editing.TypeAlias.Shared.TTypeUnitFunc;
  TTypeAliasLookup = Editing.TypeAlias.Shared.TTypeAliasLookup;
  TTypeAliasTarget = Editing.TypeAlias.Shared.TTypeAliasTarget;
  TTypeAliasSource = Editing.TypeAlias.Shared.TTypeAliasSource;
  TTypeAliasFileEdits = Editing.TypeAlias.Shared.TTypeAliasFileEdits;
  TTypeAliasResult = Editing.TypeAlias.Shared.TTypeAliasResult;
  TInlineAliasTarget = Editing.TypeAlias.Shared.TInlineAliasTarget;
  TTypeAliasRequest = Editing.TypeAlias.Shared.TTypeAliasRequest;

  TTypeAlias = class
  public
    class function IntroduceTitle: string; static;
    class function HereTitle: string; static;
    class function UnitTitle: string; static;
    class function ProjectTitle: string; static;
    class function InlineTitle: string; static;
    /// <summary>Grund bei offenen generischen Parametern (%s: die Parameter).</summary>
    class function OpenParamsReason: string; static;
    class function CompatibilityNote: string; static;
    /// <summary>Typausdrücke an APosition, für die ein Alias lohnt: der äußere zuerst, dann der innerste, wenn
    /// er ein anderer ist. Leer ohne Treffer.</summary>
    class function Targets(const AText: string; ATree: TSyntaxTree; const AFileName: string;
      const APosition: TTextPosition; const ALookup: TTypeAliasLookup): TArray<TTypeAliasTarget>; static;
    /// <summary>Schlüssel für die Gleichheit von Typausdrücken: aufgelöste Namen, Typargumente und der Text der
    /// übrigen Teile ohne Groß-/Kleinschreibung und Kommentare.</summary>
    class function KeyOf(ATree: TSyntaxTree; const AFileName: string; ANode: TSyntaxNode;
      const ALookup: TTypeAliasLookup): string; static;
    /// <summary>Alias ARequest.Name für den Ausdruck, der an ARequest.Position beginnt (aus Targets), in
    /// ADeclaring; im Projekt auch gleiche Ausdrücke in AOthers. False mit Grund, wenn es nicht geht.</summary>
    class function Introduce(const ADeclaring: TTypeAliasSource; const AOthers: TArray<TTypeAliasSource>;
      const ARequest: TTypeAliasRequest; out AResult: TTypeAliasResult; out AReason: string): Boolean; static;
    /// <summary>Alias X = Y, dessen Name in der Deklaration APosition enthält.</summary>
    class function InlineTarget(const AText: string; ATree: TSyntaxTree; const APosition: TTextPosition;
      out ATarget: TInlineAliasTarget; out AReason: string): Boolean; static;
    /// <summary>Löst den Alias an APosition (Name in der Deklaration in ADeclaring) auf; die Verwendungen stehen in
    /// den Offsets von ADeclaring und AOthers.</summary>
    class function InlineAlias(const ADeclaring: TTypeAliasSource; const AOthers: TArray<TTypeAliasSource>;
      const APosition: TTextPosition; const ALookup: TTypeAliasLookup; out AResult: TTypeAliasResult;
      out AReason: string): Boolean; static;
    /// <summary>Name der Reichweite für Befehlsargumente und Einstellungen: here, unit, project.</summary>
    class function ScopeName(AScope: TTypeAliasScope): string; static;
    class function ScopeOf(const AName: string; out AScope: TTypeAliasScope): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Editing.TypeAlias.Texts,
  Editing.TypeAlias.Introduction,
  Editing.TypeAlias.Inlining;

{ TTypeAlias }

class function TTypeAlias.IntroduceTitle: string;
begin
  Result := cTexts[TEditingTypeAliasText.IntroduceTypeAlias].Text;
end;

class function TTypeAlias.HereTitle: string;
begin
  Result := cTexts[TEditingTypeAliasText.IntroduceTypeAliasThisPlace].Text;
end;

class function TTypeAlias.UnitTitle: string;
begin
  Result := cTexts[TEditingTypeAliasText.IntroduceTypeAliasInThe].Text;
end;

class function TTypeAlias.ProjectTitle: string;
begin
  Result := cTexts[TEditingTypeAliasText.IntroduceTypeAliasInThe2].Text;
end;

class function TTypeAlias.InlineTitle: string;
begin
  Result := cTexts[TEditingTypeAliasText.ResolveAlias].Text;
end;

class function TTypeAlias.OpenParamsReason: string;
begin
  Result := cTexts[TEditingTypeAliasText.NoTypeAliasTheExpression].Text;
end;

class function TTypeAlias.CompatibilityNote: string;
begin
  Result := cTexts[TEditingTypeAliasText.AtlasWritesXYAssignment].Text;
end;

{ TTypeAlias }

class function TTypeAlias.ScopeName(AScope: TTypeAliasScope): string;
begin
  case AScope of
    TTypeAliasScope.Here:
      Result := 'here';
    TTypeAliasScope.Project:
      Result := 'project';
  else
    Result := 'unit';
  end;
end;

class function TTypeAlias.ScopeOf(const AName: string; out AScope: TTypeAliasScope): Boolean;
begin
  Result := True;
  if SameText(AName, 'here') then
  begin
    AScope := TTypeAliasScope.Here;
  end
  else if SameText(AName, 'unit') then
  begin
    AScope := TTypeAliasScope.InUnit;
  end
  else if SameText(AName, 'project') then
  begin
    AScope := TTypeAliasScope.Project;
  end
  else
  begin
    AScope := TTypeAliasScope.InUnit;
    Result := False;
  end;
end;

class function TTypeAlias.KeyOf(ATree: TSyntaxTree; const AFileName: string; ANode: TSyntaxNode;
  const ALookup: TTypeAliasLookup): string;
begin
  Result := TypeKeyOf(ATree, AFileName, ANode, ALookup);
end;

class function TTypeAlias.Targets(const AText: string; ATree: TSyntaxTree; const AFileName: string;
  const APosition: TTextPosition; const ALookup: TTypeAliasLookup): TArray<TTypeAliasTarget>;
begin
  Result := AliasTargets(AText, ATree, AFileName, APosition, ALookup);
end;

class function TTypeAlias.Introduce(const ADeclaring: TTypeAliasSource; const AOthers: TArray<TTypeAliasSource>;
  const ARequest: TTypeAliasRequest; out AResult: TTypeAliasResult; out AReason: string): Boolean;
begin
  Result := IntroduceCore(ADeclaring, AOthers, ARequest, AResult, AReason);
end;

class function TTypeAlias.InlineTarget(const AText: string; ATree: TSyntaxTree; const APosition: TTextPosition;
  out ATarget: TInlineAliasTarget; out AReason: string): Boolean;
begin
  Result := InlineTargetCore(AText, ATree, APosition, ATarget, AReason);
end;

class function TTypeAlias.InlineAlias(const ADeclaring: TTypeAliasSource; const AOthers: TArray<TTypeAliasSource>;
  const APosition: TTextPosition; const ALookup: TTypeAliasLookup; out AResult: TTypeAliasResult;
  out AReason: string): Boolean;
begin
  Result := InlineAliasCore(ADeclaring, AOthers, APosition, ALookup, AResult, AReason);
end;

end.
