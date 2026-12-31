/// <summary>Typ-Alias einführen und auflösen ohne Protokollbezug.</summary>
/// <remarks>
/// Typ-Alias einführen und auflösen (#681):
///   - Targets: Typausdrücke an einer Stelle, für die ein Alias lohnt
///     (generische Typen mit Argumenten, Arrays, Mengen, Methodenreferenzen
///     und prozedurale Typen), der äußere zuerst; mit Namensvorschlag aus
///     dem Zusammenhang (Feld FGroups mit TList&lt;TKunde&gt; -&gt; TKundeGroups).
///     Offene generische Parameter (TList&lt;T&gt; in TBox&lt;T&gt;) ergeben keinen
///     Alias, Delphi kennt keine generischen Aliase; OpenParams nennt sie.
///   - Introduce: schreibt "TName = Ausdruck;" in den type-Abschnitt vor der
///     ersten Verwendung (bei Bedarf mit Vorwärtsdeklaration der eigenen
///     Klasse), im Projekt immer in den interface-Teil, und ersetzt die
///     Stelle, alle gleichen Ausdrücke der Unit oder des Projekts. Gleich
///     heißt: gleiche aufgelöste Typen (TTypeAliasLookup.Key), nicht gleicher
///     Text. Andere Units nur, wenn sie die Unit einbinden.
///   - InlineAlias: ersetzt die Verwendungen eines Alias X = Y durch Y und
///     entfernt ihn, wenn keine bleibt. Ohne Typnamen (Array, Menge,
///     prozeduraler Typ) nur dort, wo Delphi einen Typausdruck annimmt
///     (Feld, Variable, Konstante, Typdeklaration, Element eines Arrays);
///     Parameter, Ergebnisse, Properties, Typargumente und Ausdrücke behalten
///     den Alias. X = type Y ist ein eigener Typ und wird nicht aufgelöst.
/// Atlas schreibt immer die zuweisungsverträgliche Form X = Y.</remarks>
unit Editing.Internals.TypeAlias;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Editing.Internals.TypeAlias.Shared;

type
  // Typen liegen in Editing.Internals.TypeAlias.Shared (#3901); hier bleiben sie für Aufrufer erreichbar.
  TTypeAliasScope = Editing.Internals.TypeAlias.Shared.TTypeAliasScope;
  TTypeKeyFunc = Editing.Internals.TypeAlias.Shared.TTypeKeyFunc;
  TTypeNameTakenFunc = Editing.Internals.TypeAlias.Shared.TTypeNameTakenFunc;
  TTypeUnitFunc = Editing.Internals.TypeAlias.Shared.TTypeUnitFunc;
  TTypeAliasLookup = Editing.Internals.TypeAlias.Shared.TTypeAliasLookup;
  TTypeAliasTarget = Editing.Internals.TypeAlias.Shared.TTypeAliasTarget;
  TTypeAliasSource = Editing.Internals.TypeAlias.Shared.TTypeAliasSource;
  TTypeAliasFileEdits = Editing.Internals.TypeAlias.Shared.TTypeAliasFileEdits;
  TTypeAliasResult = Editing.Internals.TypeAlias.Shared.TTypeAliasResult;
  TInlineAliasTarget = Editing.Internals.TypeAlias.Shared.TInlineAliasTarget;
  TTypeAliasRequest = Editing.Internals.TypeAlias.Shared.TTypeAliasRequest;

  TTypeAlias = class
  public
    /// <summary>Formatvorlage des Titels „Typ-Alias einführen (%s)“ in der Sprache der Oberfläche.</summary>
    class function IntroduceTitle: string; static;
    /// <summary>Formatvorlage des Titels für „nur diese Stelle“ in der Sprache der Oberfläche.</summary>
    class function HereTitle: string; static;
    /// <summary>Formatvorlage des Titels für „in der Unit“ in der Sprache der Oberfläche.</summary>
    class function UnitTitle: string; static;
    /// <summary>Formatvorlage des Titels für „im Projekt“ in der Sprache der Oberfläche.</summary>
    class function ProjectTitle: string; static;
    /// <summary>Formatvorlage des Titels „Alias auflösen (%s)“ in der Sprache der Oberfläche.</summary>
    class function InlineTitle: string; static;
    /// <summary>Grund bei offenen generischen Parametern (%s: die Parameter).</summary>
    class function OpenParamsReason: string; static;
    /// <summary>Typausdrücke an APosition, für die ein Alias lohnt: der äußere zuerst, dann der innerste, wenn
    /// er ein anderer ist. Leer ohne Treffer.</summary>
    class function Targets(const AText: string; ATree: TSyntaxTree; const AFileName: string;
      const APosition: TTextPosition; const ALookup: TTypeAliasLookup): TArray<TTypeAliasTarget>; static;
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
    /// <summary>Umfang zum Protokollnamen AName ('here', 'unit' oder 'project'); False bei unbekanntem.</summary>
    class function ScopeOf(const AName: string; out AScope: TTypeAliasScope): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Editing.Internals.TypeAlias.Texts,
  Editing.Internals.TypeAlias.Introduction,
  Editing.Internals.TypeAlias.Inlining,
  Atlas.Common.Localization.Texts;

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
