/// <summary>Gemeinsame Teile der Regeln für nicht auflösbare Bezeichner.</summary>
/// <remarks>
/// Gemeinsame Teile der Regeln aus Rules.Internals.Builtin.Unresolved (#3096).
/// </remarks>
unit Rules.Internals.Builtin.Unresolved.Shared;

interface

uses
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Index.Contract,
  Rules.Contract,
  System.Generics.Collections,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Projects.Contract.UnitLookup;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TUnresolvedText = (Title, UndeclaredMeant, Undeclared, UsesTitle, OrSep, AddUses, UsesItself, FileNotFound,
    SystemNotFound, AddSearchPath, UseName, OutsidePaths, Similar, UnitNotFound, PackageNotFound, AttributeTitle,
    AttributeIgnored, TestsDontRun, LikeCode, UnitMissing, Candidates, NotType, RoutineNotType, ConstantNotType,
    TypeTitle, TypeUndeclared, MissingInUses, TypeCandidates, LikeE2564, LikeE2003, MemberWithoutObject,
    MemberMeant, PrefixObject);

const
  cTexts: array[TUnresolvedText] of TAtlasText = (
    (De: 'Bezeichner ist im Projekt und seinen Units nicht deklariert (wie Compilerfehler E2003).';
     En: 'Identifier is not declared in the project and its units (like compiler error E2003).'),
    (De: '"%s" ist nicht deklariert; gemeint ist %s? ({$SCOPEDENUMS ON})';
     En: '"%s" is not declared; is %s meant? ({$SCOPEDENUMS ON})'),
    (De: '"%s" ist nicht deklariert'; En: '"%s" is not declared'),
    (De: 'Unit in uses nicht gefunden (wie F2613)'; En: 'Unit in uses not found (like F2613)'),
    (De: ' oder '; En: ' or '),
    (De: 'uses %s ergänzen'; En: 'Add uses %s'),
    (De: '%s verwendet sich selbst (wie F2092).'; En: '%s uses itself (like F2092).'),
    (De: 'Datei %s für %s nicht gefunden (wie F1026).'; En: 'File %s for %s not found (like F1026).'),
    (De: 'Unit System nicht gefunden; der Bibliothekspfad der Installation fehlt (wie F1027).';
     En: 'Unit System not found; the library path of the installation is missing (like F1027).'),
    (De: 'Ordner %s in den Suchpfad aufnehmen'; En: 'Add folder %s to the search path'),
    (De: '%s verwenden'; En: 'Use %s'),
    (De: 'Unit %s nicht gefunden; sie liegt in %s außerhalb der Suchpfade (wie F2613).';
     En: 'Unit %s not found; it is in %s outside the search paths (like F2613).'),
    (De: 'Unit %s nicht gefunden; ähnlich: %s (wie F2613).'; En: 'Unit %s not found; similar: %s (like F2613).'),
    (De: 'Unit %s nicht gefunden (wie F2613).'; En: 'Unit %s not found (like F2613).'),
    (De: 'Package %s nicht gefunden (wie E2202).'; En: 'Package %s not found (like E2202).'),
    (De: 'Attribut nicht gefunden und vom Compiler still ignoriert (wie W1074)';
     En: 'Attribute not found and silently ignored by the compiler (like W1074)'),
    (De: 'Attribut %s nicht gefunden und wird ignoriert'; En: 'Attribute %s not found and is ignored'),
    (De: '; die Tests laufen nicht'; En: '; the tests do not run'),
    (De: ' (wie %s).'; En: ' (like %s).'),
    (De: ' Unit %s fehlt.'; En: ' Unit %s is missing.'),
    (De: ' In Frage kommen %s.'; En: ' Candidates are %s.'),
    (De: '%s ist kein Typ (wie E2005).'; En: '%s is not a type (like E2005).'),
    (De: '%s ist eine Routine, kein Typ (wie E2007).'; En: '%s is a routine, not a type (like E2007).'),
    (De: '%s ist eine Konstante, kein Typ; der Compiler liest sie als Anfang eines Teilbereichs %s..Ende (wie E2029).';
     En: '%s is a constant, not a type; the compiler reads it as the start of a subrange %s..end (like E2029).'),
    (De: 'Typ in einer Deklaration nicht gefunden'; En: 'Type not found in a declaration'),
    (De: 'Typ %s ist nicht deklariert'; En: 'Type %s is not declared'),
    (De: '; %s fehlt in uses'; En: '; %s is missing in uses'),
    (De: '; in Frage kommen %s'; En: '; candidates are %s'),
    (De: ' (wie E2564).'; En: ' (like E2564).'),
    (De: ' (wie E2003).'; En: ' (like E2003).'),
    (De: '"%s" ist nicht deklariert: %s ist ein Mitglied von %s, die freie Routine %s hat aber kein Self (wie E2003).';
     En: '"%s" is not declared: %s is a member of %s, but the free routine %s has no Self (like E2003).'),
    (De: ' Gemeint ist wohl %s.'; En: ' %s is probably meant.'),
    (De: '%s einsetzen'; En: 'Use %s'));

{$SCOPEDENUMS OFF}

type
  TUnresolvedIdentifierRule = class(TInterfacedObject, IRule, IRuleIndexDependency)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <inheritdoc/>
    function IndexDependency: TRuleIndexDependency;
  end;

/// <summary>Kennt die IDE den Typ ANames (Name, ggf. mit Unit davor) in einer Unit, die sichtbar ist: die vor dem
/// Punkt bzw. eine aus AUsed?</summary>
function IdeDeclares(const AIdeTypes: ICheckIdeTypes; const ANames, AUsed, ANamespaces: TArray<string>): Boolean;

/// <summary>Sind Index und alle verwendeten Units bekannt, sodass ein fehlender Name sicher fehlt?</summary>
function NamesCheckable(const AContext: TRuleContext): Boolean;

/// <summary>Beginnt der Quelltext mit "package"? contains und requires gibt es nur dort. In einer Unit sind es
/// Bezeichner, etwa Felder eines Records ("Requires: TArray&lt;TPackageEntry&gt;;" nach einem Semikolon).
/// </summary>
function IsPackageSource(const ATokens: TArray<TPascalToken>): Boolean;

/// <summary>"A", "A, B", "A, B oder C".</summary>
function Alternatives(const AItems: TArray<string>): string;

/// <summary>Mehrere gleichwertige Vorschläge: keiner bevorzugt.</summary>
procedure MarkAlternatives(var AFixes: TArray<TRuleFix>);

/// <summary>Je Unit in AUnits die Korrektur "uses Unit ergänzen" an der Stelle AOffset.</summary>
function UsesFixes(const ATokens: TArray<TPascalToken>; AOffset: Integer; const AUnits: TArray<string>;
  const ALineBreak: string): TArray<TRuleFix>;

/// <summary>Zeilen innerhalb von {$IF…}…{$ENDIF}: Element I gilt für Zeile I.</summary>
function ConditionalLines(const ATokens: TArray<TPascalToken>): TArray<Boolean>;

/// <summary>Liegt die Zeile ALine in einem bedingten Block (ConditionalLines)?</summary>
function InCondition(const ALines: TArray<Boolean>; ALine: Integer): Boolean;

/// <summary>Kandidaten ohne die, die eine andere Kandidatin im interface einbinden und den Typ weiterreichen
/// (Fassade vor Quelle); sortiert.</summary>
function WithoutForwarders(const AIndex: ISymbolIndex; ACandidates: TList<string>): TArray<string>;

/// <summary>Quelle der Suche aus der Option searchPaths: project (Vorgabe), atlas oder both.</summary>
function SourcesOf(const AOptions: string): TUnitSources;

implementation

uses
  Atlas.Common.Documents.Contract,
  Rules.Internals.Registry,
  Atlas.Common.Pascal.TokenCursor,
  Rules.Internals.Derived,
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.Lines,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Pascal.UsesEdits,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.SystemIntrinsics,
  Atlas.Common.Semantics.UnresolvedNames,
  Atlas.Common.Semantics.FreeRoutineMembers,
  Rules.Internals.Trees,
  Atlas.Common.Severity.Contract;

{ TUnresolvedIdentifierRule }
function TUnresolvedIdentifierRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('unresolved-identifier', TRuleSeverity.Warning,
    cTexts[TUnresolvedText.Title].Text);
end;

/// <summary>Meint der uses-Eintrag AUsed die Unit AUnit, auch über einen Namespace des Projekts?</summary>
function UsesNames(const AUsed, AUnit: string; const ANamespaces: TArray<string>): Boolean;
var
  mNamespace: string;
begin
  Result := SameText(AUsed, AUnit);
  for mNamespace in ANamespaces do
  begin
    Result := Result or SameText(mNamespace + '.' + AUsed, AUnit);
  end;
end;

/// <summary>Steht AUnit in AUsed (auch über ANamespaces)?</summary>
function UnitUsed(const AUnit: string; const AUsed, ANamespaces: TArray<string>): Boolean;
var
  mUsed: string;
begin
  for mUsed in AUsed do
  begin
    if UsesNames(mUsed, AUnit, ANamespaces) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Kennt die IDE den Typ ANames (Name, ggf. mit Unit davor) in einer Unit, die sichtbar ist: die vor dem
/// Punkt bzw. eine aus AUsed?</summary>
function IdeDeclares(const AIdeTypes: ICheckIdeTypes; const ANames, AUsed, ANamespaces: TArray<string>): Boolean;
var
  mUnit, mQualifier: string;
  mVisible: TArray<string>;
begin
  Result := False;
  if (AIdeTypes = nil) or (Length(ANames) = 0) then
  begin
    Exit;
  end;
  mVisible := AUsed;
  if Length(ANames) > 1 then
  begin
    mQualifier := string.Join('.', Copy(ANames, 0, High(ANames)));
    mVisible := TArray<string>.Create(mQualifier);
  end;
  for mUnit in AIdeTypes.UnitsOf(ANames[High(ANames)]) do
  begin
    Result := Result or UnitUsed(mUnit, mVisible, ANamespaces);
  end;
end;

/// <summary>Sind Index und alle verwendeten Units bekannt, sodass ein fehlender Name sicher fehlt?</summary>
function NamesCheckable(const AContext: TRuleContext): Boolean;
begin
  Result := (AContext.Tree <> nil) and (AContext.Tree.Root <> nil) and TUnresolvedNames.Available(AContext.Index);
  Result := Result and TUnresolvedNames.UsesKnown(AContext.Index, TPascalUses.UsedUnits(AContext.Tree.Tokens),
    AContext.Namespaces, AContext.EnsureUnit);
end;

/// <summary>Befund zu einem Mitglied ohne Objekt in einer freien Routine (#2309); Korrektur mit dem Parameter vom
/// Typ der Klasse.</summary>
procedure ReportMember(const AReport: IRuleReport; const AMember: TFreeRoutineMember; ACertain: Boolean);
var
  mMessage, mMeant: string;
  mFixes: TArray<TRuleFix>;
  mConfidence: TRuleConfidence;
begin
  mMessage := cTexts[TUnresolvedText.MemberWithoutObject].Fmt([AMember.Name, AMember.Name, AMember.Owner,
    AMember.Routine]);
  mFixes := nil;
  if AMember.Parameter <> '' then
  begin
    mMeant := AMember.Parameter + '.' + AMember.Name;
    mMessage := mMessage + cTexts[TUnresolvedText.MemberMeant].Fmt([mMeant]);
    mFixes := TArray<TRuleFix>.Create(TRuleFix.Create(cTexts[TUnresolvedText.PrefixObject].Fmt([mMeant]),
      [TTextEdit.Create(TTextRange.Create(AMember.Range.StartPos, AMember.Range.StartPos), AMember.Parameter + '.')]));
  end;
  mConfidence := TRuleConfidence.Medium;
  if ACertain then
  begin
    mConfidence := TRuleConfidence.High;
  end;
  AReport.Add(AMember.Range, mMessage, mConfidence, mFixes);
end;

function TUnresolvedIdentifierRule.IndexDependency: TRuleIndexDependency;
begin
  Result := TRuleIndexDependency.Partial;
end;

procedure TUnresolvedIdentifierRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mResolver: TNameResolver;
  mCache: IRuleDerivedCache;
  mName: TUnresolvedName;
  mUsed: TArray<string>;
  mMember: TFreeRoutineMember;
  mComplete: Boolean;
  mReported: TArray<TTextPosition>;

  function Reported(const APosition: TTextPosition): Boolean;
  var
    mPosition: TTextPosition;
  begin
    for mPosition in mReported do
    begin
      if (mPosition.Line = APosition.Line) and (mPosition.Character = APosition.Character) then
      begin
        Exit(True);
      end;
    end;
    Result := False;
  end;

begin
  if (AContext.Tree = nil) or (AContext.Index = nil) then
  begin
    Exit;
  end;
  // Resolver des Laufs (TRuleDerived.Resolver); gehört dem Cache.
  mCache := TRuleDerived.Open(AContext);
  mResolver := TRuleDerived.Resolver(mCache, AContext);
  mUsed := TPascalUses.UsedUnits(AContext.Tree.Tokens);
  mComplete := TUnresolvedNames.Available(AContext.Index) and TUnresolvedNames.UsesKnown(AContext.Index, mUsed,
    AContext.Namespaces, AContext.EnsureUnit);
  mReported := nil;
  for mMember in TFreeRoutineMembers.Find(mResolver, AContext.Tree, AContext.RelativePath, mComplete) do
  begin
    ReportMember(AReport, mMember, mComplete);
    mReported := mReported + [mMember.Range.StartPos];
  end;
  // Wie unresolved-type: Fehlt eine Unit aus uses im Index (Basis-Package beim Prüfen eines Moduls ohne seine
  // Quelle), kann jeder Name aus ihr stammen; sonst Hunderte Fehlalarme, unter denen echte Fehler untergehen (#2309).
  if not mComplete then
  begin
    Exit;
  end;
  for mName in TUnresolvedNames.Find(mResolver, AContext.Tree, AContext.RelativePath) do
  begin
    if Reported(mName.Range.StartPos) then
    begin
      Continue;
    end;
    // Typ aus einem Package der IDE, dessen Unit im uses steht (TFoo.Create).
    if (mName.Code = '') and IdeDeclares(AContext.IdeTypes, TArray<string>.Create(mName.Name), mUsed,
      AContext.Namespaces) then
    begin
      Continue;
    end;
    if mName.Code <> '' then
    begin
      AReport.Add(mName.Range, TUnresolvedNames.Describe(mName), TRuleConfidence.Medium);
    end
    else if mName.Suggestion <> '' then
    begin
      AReport.Add(mName.Range, cTexts[TUnresolvedText.UndeclaredMeant].Fmt(
        [mName.Name, mName.Suggestion]), TRuleConfidence.Medium);
    end
    else
    begin
      AReport.Add(mName.Range, cTexts[TUnresolvedText.Undeclared].Fmt([mName.Name]), TRuleConfidence.Medium);
    end;
  end;
end;

/// <summary>Beginnt der Quelltext mit "package"? contains und requires gibt es nur dort. In einer Unit sind es
/// Bezeichner, etwa Felder eines Records ("Requires: TArray&lt;TPackageEntry&gt;;" nach einem Semikolon).
/// </summary>
function IsPackageSource(const ATokens: TArray<TPascalToken>): Boolean;
var
  mToken: TPascalToken;
begin
  for mToken in ATokens do
  begin
    if IsCode(mToken) then
    begin
      Exit(SameText(mToken.Text, 'package'));
    end;
  end;
  Result := False;
end;

/// <summary>"A", "A, B", "A, B oder C".</summary>
function Alternatives(const AItems: TArray<string>): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to High(AItems) do
  begin
    if mIndex = 0 then
    begin
      Result := AItems[mIndex];
    end
    else if mIndex = High(AItems) then
    begin
      Result := Result + cTexts[TUnresolvedText.OrSep].Text + AItems[mIndex];
    end
    else
    begin
      Result := Result + ', ' + AItems[mIndex];
    end;
  end;
end;

/// <summary>Mehrere gleichwertige Vorschläge: keiner bevorzugt.</summary>
procedure MarkAlternatives(var AFixes: TArray<TRuleFix>);
var
  mIndex: Integer;
begin
  if Length(AFixes) > 1 then
  begin
    for mIndex := 0 to High(AFixes) do
    begin
      AFixes[mIndex].Alternative := True;
    end;
  end;
end;

/// <summary>Je Unit in AUnits die Korrektur "uses Unit ergänzen" an der Stelle AOffset.</summary>
function UsesFixes(const ATokens: TArray<TPascalToken>; AOffset: Integer; const AUnits: TArray<string>;
  const ALineBreak: string): TArray<TRuleFix>;
var
  mUnitName: string;
  mEdit: TTextEdit;
begin
  Result := nil;
  for mUnitName in AUnits do
  begin
    if TPascalUsesEdits.AddUnit(ATokens, AOffset, mUnitName, ALineBreak, mEdit) then
    begin
      Result := Result + [TRuleFix.Create(cTexts[TUnresolvedText.AddUses].Fmt([mUnitName]), [mEdit])];
    end;
  end;
  MarkAlternatives(Result);
end;

/// <summary>Beginnt die Anweisung AText ({$IF…} in Großbuchstaben) einen bedingten Block?</summary>
function OpensCondition(const AText: string): Boolean;
begin
  Result := StartsStr('{$IF', AText) or StartsStr('(*$IF', AText);
end;

/// <summary>Schließt die Anweisung AText einen bedingten Block?</summary>
function ClosesCondition(const AText: string): Boolean;
begin
  Result := StartsStr('{$ENDIF', AText) or StartsStr('{$IFEND', AText) or StartsStr('(*$ENDIF', AText) or
    StartsStr('(*$IFEND', AText);
end;

procedure MarkLines(var ALines: TArray<Boolean>; AFirst, ALast: Integer);
var
  mLine: Integer;
begin
  for mLine := AFirst to ALast do
  begin
    ALines[mLine] := True;
  end;
end;

/// <summary>Zeilen innerhalb von {$IF…}…{$ENDIF}: Element I gilt für Zeile I.</summary>
function ConditionalLines(const ATokens: TArray<TPascalToken>): TArray<Boolean>;
var
  mToken: TPascalToken;
  mText: string;
  mDepth, mLastLine, mStartLine: Integer;
begin
  mLastLine := 0;
  if ATokens <> nil then
  begin
    mLastLine := ATokens[High(ATokens)].EndPos.Line;
  end;
  SetLength(Result, mLastLine + 1);
  mDepth := 0;
  mStartLine := 0;
  for mToken in ATokens do
  begin
    if mToken.Kind <> TPascalTokenKind.Directive then
    begin
      Continue;
    end;
    mText := UpperCase(mToken.Text);
    if OpensCondition(mText) then
    begin
      if mDepth = 0 then
      begin
        mStartLine := mToken.StartPos.Line;
      end;
      Inc(mDepth);
    end
    else if (mDepth > 0) and ClosesCondition(mText) then
    begin
      Dec(mDepth);
      if mDepth = 0 then
      begin
        MarkLines(Result, mStartLine, mToken.EndPos.Line);
      end;
    end;
  end;
  if mDepth > 0 then
  begin
    MarkLines(Result, mStartLine, mLastLine);
  end;
end;

/// <summary>Liegt die Zeile ALine in einem bedingten Block (ConditionalLines)?</summary>
function InCondition(const ALines: TArray<Boolean>; ALine: Integer): Boolean;
begin
  Result := (ALine <= High(ALines)) and ALines[ALine];
end;

/// <summary>Kandidaten ohne die, die eine andere Kandidatin im interface einbinden und den Typ weiterreichen
/// (Fassade vor Quelle); sortiert.</summary>
function WithoutForwarders(const AIndex: ISymbolIndex; ACandidates: TList<string>): TArray<string>;
var
  mName, mOther: string;
  mFound: TUnitIndex;
  mUsed: Boolean;
begin
  Result := nil;
  for mName in ACandidates do
  begin
    mUsed := False;
    for mOther in ACandidates do
    begin
      if not SameText(mOther, mName) and AIndex.FindUnit(mOther, mFound) and
        (IndexText(mName, mFound.InterfaceUses) >= 0) then
      begin
        mUsed := True;
      end;
    end;
    if not mUsed then
    begin
      Result := Result + [mName];
    end;
  end;
  TArray.Sort<string>(Result);
end;

/// <summary>Quelle der Suche aus der Option searchPaths: project (Vorgabe), atlas oder both.</summary>
function SourcesOf(const AOptions: string): TUnitSources;
var
  mValue: string;
begin
  mValue := TRuleOptions.Text(AOptions, 'searchPaths', 'project');
  if SameText(mValue, 'atlas') then
  begin
    Result := [TUnitSource.Atlas];
  end
  else if SameText(mValue, 'both') then
  begin
    Result := [TUnitSource.Project, TUnitSource.Atlas];
  end
  else
  begin
    Result := [TUnitSource.Project];
  end;
end;

end.
