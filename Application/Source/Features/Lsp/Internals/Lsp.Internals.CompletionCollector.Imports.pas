/// <summary>Vorschläge aus nicht eingebundenen Units für den Sammler der Vervollständigung: Symbole über den
/// Namensindex (#180, #617), Typen aus den IDE-Packages, Namen der Bibliothek (#4020), mit uses-Eintrag beim
/// Übernehmen.</summary>
/// <remarks>
/// Vorschläge aus nicht eingebundenen Units für den Sammler der Vervollständigung: Symbole über den Namensindex
/// (#180, #617), Typen aus den Packages der IDE, Mitglieder von Helpern (#456) und Namen aus dem leichten
/// Namensindex der Bibliothek (#4020), jeweils mit uses-Eintrag.</remarks>
unit Lsp.Internals.CompletionCollector.Imports;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Index.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Completion.Contract,
  Lsp.Internals.CompletionCollector.Shared;

{$SCOPEDENUMS ON}

type
  /// <summary>Lässt AddImports das Indexsymbol ASymbol zu?</summary>
  TImportFilter = reference to function(const ASymbol: TIndexSymbol): Boolean;

/// <summary>Wie AddFromOtherUnits; AWanted = nil heißt alle Namen, sonst nur diese (Großbuchstaben). AFilter
/// (optional) prüft jedes Symbol vor allen anderen Bedingungen.</summary>
procedure AddImports(ACollector: TCompletionCollectorCore; AWanted: TDictionary<string, Boolean>;
  const AFilter: TImportFilter = nil);

/// <summary>Eintrag für den IDE-Typ AType; AUsed: seine Unit steht schon im uses. False, wenn er nicht passt.
/// </summary>
function AddIdeType(ACollector: TCompletionCollectorCore; const AType: TIdeTypeEntry; AUsed: Boolean): Boolean;

/// <summary>Namen aus dem Namensindex der Bibliothek ANames (#4020): nur Units, die weder eingebunden noch die eigene
/// sind, nur Namen, die noch nicht in der Liste stehen (Index und Typen der IDE gehen vor), mit uses-Eintrag. Bei
/// gleichem Namen gewinnt die Unit aus RTL, VCL und FMX. Die Höchstzahl füllen zuerst die Namen, die mit dem Getippten
/// beginnen.</summary>
procedure AddLibraryNameImports(ACollector: TCompletionCollectorCore; const ANames: TLibraryNames);

/// <summary>Stufe des ersten Typs aus ATypes, zu dem der Zieltyp ATarget eines Helfers passt; -1 ohne.</summary>
function HelperDepth(const ATarget: string; const ATypes: TArray<TResolvedSymbol>): Integer;

/// <summary>Units, die keinen uses-Eintrag brauchen: die eigene, die eingebundenen, auch über die Namespaces des
/// Projekts und ANamespaces, sowie System und SysInit. Je Anfrage einmal bilden; der Aufrufer gibt die Menge frei.
/// </summary>
function ProvidedUnits(ACollector: TCompletionCollectorCore; const ANamespaces: TArray<string>): TUsedUnitSet;

/// <summary>Mitglieder des Helpers AHelperName aus AUnitInfo mit dem uses-Eintrag AEdit, Stufe ADepth.</summary>
procedure AddHelperMembers(ACollector: TCompletionCollectorCore; const AUnitInfo: TUnitIndex; const AHelperName: string;
  ADepth: Integer; const AEdit: TTextEdit; AKnown: TDictionary<string, Boolean>);

/// <summary>Mitglieder der Helfer aus dem Namensindex der Bibliothek ANames (#4020) für die Typen ATypes, mit
/// uses-Eintrag; nur aus nicht eingebundenen Units und nur Namen, die in AKnown fehlen. Bei gleichem Namen gewinnt die
/// Unit aus RTL, VCL und FMX.</summary>
procedure AddLibraryHelperMembers(ACollector: TCompletionCollectorCore; const ANames: TLibraryNames;
  const ATypes: TArray<TResolvedSymbol>; AKnown: TDictionary<string, Boolean>);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Index.LibraryUnits,
  Atlas.Common.Index.NameIndex,
  Atlas.Common.Pascal.UsesEdits,
  Atlas.Common.Completion.FuzzyMatch,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Completion.SymbolKinds;

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TCompletionCollectorText = (AddToUses);

const
  cTexts: array[TCompletionCollectorText] of TAtlasText = (
    (De: ' (uses ergänzen)'; En: ' (add to uses)'));

type
  /// <summary>Suche nach Symbolen nicht eingebundener Units (#180) über den Namensindex (#617).</summary>
  TImportScan = record
    Collector: TCompletionCollectorCore;
    Names: TImportNameIndex;
    QueryMask: UInt64;
    // Units ohne uses-Eintrag (ProvidedUnits).
    Provided: TUsedUnitSet;
    // Je Unit: 0 = noch nicht geprüft, 1 = überspringen (eigene oder schon eingebunden), 2 = vorschlagen.
    UnitState: TArray<Byte>;
    Known: TDictionary<string, Boolean>;
    // nil = alle Namen, sonst nur diese (Großbuchstaben).
    Wanted: TDictionary<string, Boolean>;
    // nil = ohne weitere Prüfung.
    Filter: TImportFilter;
    /// <summary>Kann AEntry passen (Zeichenmaske) und gehört er zu einer Unit, die nicht eingebunden ist?
    /// </summary>
    function Candidate(const AEntry: TImportNameEntry): Boolean;
    /// <summary>Soll ASymbol aus AUnitInfo erscheinen (gewünscht, neu, Art, Treffer, zugelassen)?</summary>
    function Wants(const AUnitInfo: TUnitIndex; const ASymbol: TIndexSymbol): Boolean;
  end;

/// <summary>Passt ASymbol aus AUnitInfo zum Getippten, und lässt der Filter von SetAdmit es zu?</summary>
function SymbolAdmitted(ACollector: TCompletionCollectorCore; const AUnitInfo: TUnitIndex;
  const ASymbol: TIndexSymbol): Boolean;
begin
  Result := (MatchScore(ASymbol.Name, ACollector.Context.Prefix, ACollector.Request.Matching) <>
    TFuzzyMatch.cNoMatch) and ACollector.Admits(AUnitInfo, ASymbol);
end;

function ProvidedUnits(ACollector: TCompletionCollectorCore; const ANamespaces: TArray<string>): TUsedUnitSet;
begin
  Result := TUsedUnitSet.Create(ACollector.UsedUnits, ACollector.Request.Resolver.Namespaces + ANamespaces);
  Result.Add(TPascalUses.OwnName(ACollector.Request.Tree.Tokens));
end;

{ TImportScan }

function TImportScan.Candidate(const AEntry: TImportNameEntry): Boolean;
var
  mUnitName: string;
begin
  if not TImportNameIndex.MayMatch(AEntry.Mask, QueryMask) then
  begin
    Exit(False);
  end;
  if UnitState[AEntry.UnitPos] = 0 then
  begin
    mUnitName := Names.Units[AEntry.UnitPos].UnitName;
    UnitState[AEntry.UnitPos] := 2;
    // Units, die nicht zum Framework des Projekts passen (FMX im VCL-Projekt, #3503), wie eingebundene überspringen.
    if Provided.Contains(mUnitName) or not Collector.UnitFits(mUnitName) then
    begin
      UnitState[AEntry.UnitPos] := 1;
    end;
  end;
  Result := UnitState[AEntry.UnitPos] = 2;
end;

function TImportScan.Wants(const AUnitInfo: TUnitIndex; const ASymbol: TIndexSymbol): Boolean;
var
  mName: string;
begin
  // Der Filter zuerst: Er verwirft bei der Suche nach Nachfahren fast alle Einträge (#4103).
  if Assigned(Filter) and not Filter(ASymbol) then
  begin
    Exit(False);
  end;
  mName := UpperCase(ASymbol.Name);
  Result := ((Wanted = nil) or Wanted.ContainsKey(mName)) and not Known.ContainsKey(mName) and
    KindAllowed(Collector, ASymbol.Kind) and SymbolAdmitted(Collector, AUnitInfo, ASymbol);
end;

/// <summary>Abzug für Symbole aus AUnitInfo: eingebundenes zuerst, dann Projekt-Units, dann RTL/VCL und andere
/// Bibliotheken.</summary>
function ImportPenalty(const AUnitInfo: TUnitIndex): Integer;
begin
  Result := cPenaltyProjectImport;
  if AUnitInfo.Library_ then
  begin
    Result := cPenaltyLibraryImport;
  end;
end;

/// <summary>Eintrag für ASymbol aus AUnitInfo mit dem uses-Eintrag AEdit; False, wenn er nicht passt.</summary>
function AddImport(ACollector: TCompletionCollectorCore; const AUnitInfo: TUnitIndex; const ASymbol: TIndexSymbol;
  const AEdit: TTextEdit): Boolean;
var
  mMember: TResolvedSymbol;
begin
  // Merkmale und Quelle aus dem Indexsymbol (sonst fehlten z. B. die Klammern bei ShowMessage aus
  // Vcl.Dialogs).
  mMember := Default(TResolvedSymbol);
  mMember.Name := ASymbol.Name;
  mMember.MinArgs := ASymbol.MinArgs;
  mMember.MaxArgs := ASymbol.MaxArgs;
  mMember.FileName := AUnitInfo.FileName;
  mMember.SelectionRange.StartPos := ASymbol.SelectionRange.StartPos;
  if ASymbol.Kind in [TIndexSymbolKind.ClassType, TIndexSymbolKind.InterfaceType] then
  begin
    ACollector.ImportType := TResolvedSymbol.FromIndex(AUnitInfo, ASymbol);
  end;
  try
    // Gleichnamige Symbole verschiedener Units bleiben alle wählbar.
    Result := ACollector.Add(ASymbol.Name, AUnitInfo.UnitName + cTexts[TCompletionCollectorText.AddToUses].Text,
      CompletionKindOf(ASymbol.Kind),
      ImportPenalty(AUnitInfo), mMember, [AEdit]);
  finally
    ACollector.ImportType := TResolvedSymbol.Empty;
  end;
end;

procedure AddImports(ACollector: TCompletionCollectorCore; AWanted: TDictionary<string, Boolean>;
  const AFilter: TImportFilter);
var
  mScan: TImportScan;
  mEntry: TImportNameEntry;
  mUnitInfo: TUnitIndex;
  mSymbol: TIndexSymbol;
  mEdit: TTextEdit;
  mAdded: Integer;
begin
  mScan := Default(TImportScan);
  mScan.Collector := ACollector;
  mScan.Wanted := AWanted;
  mScan.Filter := AFilter;
  mScan.Known := KnownNames(ACollector);
  try
    mScan.Provided := ProvidedUnits(ACollector, nil);
    // Projekt-Units vor der Bibliothek: Sonst füllen RTL/VCL die Höchstzahl, bevor eine
    // gerade getippte Klasse aus dem eigenen Projekt drankommt (#492). Der Namensindex (#617)
    // ist schon so sortiert und enthält nur importierbare Symbole; die Zeichenmaske spart den
    // unscharfen Vergleich für fast alle Namen.
    mScan.Names := TImportNames.Current(ACollector.Request.Index);
    mScan.QueryMask := TImportNameIndex.MaskOf(ACollector.Context.Prefix);
    SetLength(mScan.UnitState, Length(mScan.Names.Units));
    mAdded := 0;
    for mEntry in mScan.Names.Entries do
    begin
      if not mScan.Candidate(mEntry) then
      begin
        Continue;
      end;
      mUnitInfo := mScan.Names.Units[mEntry.UnitPos];
      mSymbol := mUnitInfo.Symbols[mEntry.SymbolPos];
      // LibraryUnitUsable zuletzt: Nur für Units, die sonst erschienen, sucht es in den Ordnern des Compilers.
      if not mScan.Wants(mUnitInfo, mSymbol) or
        (mUnitInfo.Library_ and not ACollector.LibraryUnitUsable(mUnitInfo.UnitName)) then
      begin
        Continue;
      end;
      // Fest #13#10 wie bisher (eigener Befund: uses-Eintrag in LF-Dateien, siehe CHANGELOG).
      if not TPascalUsesEdits.AddUnit(ACollector.Request.Tree.Tokens, ACollector.Context.Offset, mUnitInfo.UnitName,
        #13#10, mEdit) then
      begin
        Exit;
      end;
      if AddImport(ACollector, mUnitInfo, mSymbol, mEdit) then
      begin
        Inc(mAdded);
        if mAdded >= cCompletionMaxImportItems then
        begin
          ACollector.ImportsCapped := True;
          Exit;
        end;
      end;
    end;
  finally
    mScan.Provided.Free;
    mScan.Known.Free;
  end;
end;

type
  /// <summary>Suche im Namensindex der Bibliothek (#4020), wie TImportScan.</summary>
  TLibraryImportScan = record
    Collector: TCompletionCollectorCore;
    Names: TLibraryNames;
    QueryMask: UInt64;
    // Units ohne uses-Eintrag (ProvidedUnits).
    Provided: TUsedUnitSet;
    // Je Unit: 0 = noch nicht geprüft, 1 = überspringen, 2 = vorschlagen.
    UnitState: TArray<Byte>;
    Known: TDictionary<string, Boolean>;
    // Kein uses-Eintrag möglich (keine uses-Liste an dieser Stelle): keine weiteren Vorschläge (wie AddImports).
    Blocked: Boolean;
    /// <summary>Kann AEntry passen (Zeichenmaske) und gehört er zu einer Unit, die nicht eingebunden ist?</summary>
    function Candidate(const AEntry: TLibraryNameEntry): Boolean;
    /// <summary>Soll AName erscheinen (neu, Art, Treffer)?</summary>
    function Wants(const AName: TLibraryName): Boolean;
    /// <summary>Abzug nach der Herkunft der Unit AUnitName.</summary>
    function PenaltyOf(const AUnitName: string): Integer;
    /// <summary>Nimmt die passenden Namen auf, mit APrefixOnly nur die, die mit dem Getippten beginnen; AAdded zählt
    /// sie. False, wenn die Höchstzahl erreicht oder kein uses-Eintrag möglich ist.</summary>
    function Take(APrefixOnly: Boolean; var AAdded: Integer): Boolean;
    /// <summary>Eintrag für AName aus AUnit; False, wenn er nicht passt oder kein uses-Eintrag möglich ist.</summary>
    function Add(const AUnit: TLibraryNameUnit; const AName: TLibraryName): Boolean;
  end;

/// <summary>Höchstzahl der Parameter von AName. Sie steht nicht im Namensindex; 1 genügt dafür, dass ein Name mit
/// Klammern im Kopf auch beim Übernehmen welche bekommt.</summary>
function ArgsHint(const AName: TLibraryName): Integer;
begin
  Result := Ord(Pos('(', AName.Signature) > 0);
end;

function TLibraryImportScan.Candidate(const AEntry: TLibraryNameEntry): Boolean;
var
  mUnitName: string;
begin
  if not TImportNameIndex.MayMatch(AEntry.Mask, QueryMask) then
  begin
    Exit(False);
  end;
  if UnitState[AEntry.UnitPos] = 0 then
  begin
    mUnitName := Names.Units[AEntry.UnitPos].UnitName;
    UnitState[AEntry.UnitPos] := 2;
    if Provided.Contains(mUnitName) or not Collector.UnitFits(mUnitName) then
    begin
      UnitState[AEntry.UnitPos] := 1;
    end;
  end;
  Result := UnitState[AEntry.UnitPos] = 2;
end;

function TLibraryImportScan.Wants(const AName: TLibraryName): Boolean;
begin
  Result := not Known.ContainsKey(UpperCase(AName.Name)) and KindAllowed(Collector, AName.Kind) and
    (MatchScore(AName.Name, Collector.Context.Prefix, Collector.Request.Matching) <> TFuzzyMatch.cNoMatch);
end;

function TLibraryImportScan.Add(const AUnit: TLibraryNameUnit; const AName: TLibraryName): Boolean;
var
  mEdit: TTextEdit;
  mMember: TResolvedSymbol;
begin
  // Fest #13#10 wie bei AddImports.
  if not TPascalUsesEdits.AddUnit(Collector.Request.Tree.Tokens, Collector.Context.Offset, AUnit.UnitName, #13#10,
    mEdit) then
  begin
    Blocked := True;
    Exit(False);
  end;
  mMember := Default(TResolvedSymbol);
  mMember.Name := AName.Name;
  mMember.SymbolKind := AName.Kind;
  mMember.FileName := AUnit.FileName;
  mMember.SelectionRange.StartPos.Line := AName.Line;
  mMember.MaxArgs := ArgsHint(AName);
  Result := Collector.Add(AName.Name, AUnit.UnitName + cTexts[TCompletionCollectorText.AddToUses].Text,
    CompletionKindOf(AName.Kind), PenaltyOf(AUnit.UnitName), mMember, [mEdit]);
  if Result then
  begin
    Known.AddOrSetValue(UpperCase(AName.Name), True);
  end;
end;

function TLibraryImportScan.PenaltyOf(const AUnitName: string): Integer;
begin
  Result := cPenaltyComponentName;
  if TLibraryUnits.IsLibraryUnit(AUnitName) then
  begin
    Result := cPenaltyLibraryName;
  end;
end;

function TLibraryImportScan.Take(APrefixOnly: Boolean; var AAdded: Integer): Boolean;
var
  mEntry: TLibraryNameEntry;
  mName: TLibraryName;
begin
  for mEntry in Names.Entries do
  begin
    if not Candidate(mEntry) then
    begin
      Continue;
    end;
    mName := Names.Units[mEntry.UnitPos].Names[mEntry.NamePos];
    if (APrefixOnly and not StartsText(Collector.Context.Prefix, mName.Name)) or not Wants(mName) then
    begin
      Continue;
    end;
    // Quelltext nur im Browsing-Pfad: Der Compiler fände die Unit nicht.
    if not Collector.LibraryUnitUsable(Names.Units[mEntry.UnitPos].UnitName) then
    begin
      UnitState[mEntry.UnitPos] := 1;
      Continue;
    end;
    if Add(Names.Units[mEntry.UnitPos], mName) then
    begin
      Inc(AAdded);
      if AAdded >= cCompletionMaxImportItems then
      begin
        Collector.ImportsCapped := True;
        Exit(False);
      end;
    end;
    if Blocked then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

procedure AddLibraryNameImports(ACollector: TCompletionCollectorCore; const ANames: TLibraryNames);
var
  mScan: TLibraryImportScan;
  mAdded: Integer;
begin
  mScan := Default(TLibraryImportScan);
  mScan.Collector := ACollector;
  mScan.Names := ANames;
  mScan.Known := KnownNames(ACollector);
  try
    mScan.Provided := ProvidedUnits(ACollector, ['System']);
    mScan.QueryMask := TImportNameIndex.MaskOf(ACollector.Context.Prefix);
    SetLength(mScan.UnitState, Length(ANames.Units));
    mAdded := 0;
    // Zwei Durchgänge: Unscharfe Treffer verdrängen sonst über die Höchstzahl den Namen, der genau so beginnt.
    if mScan.Take(True, mAdded) and (ACollector.Context.Prefix <> '') then
    begin
      mScan.Take(False, mAdded);
    end;
  finally
    mScan.Provided.Free;
    mScan.Known.Free;
  end;
end;

function AddIdeType(ACollector: TCompletionCollectorCore; const AType: TIdeTypeEntry; AUsed: Boolean): Boolean;
var
  mEdit: TTextEdit;
begin
  if AUsed then
  begin
    Exit(ACollector.Add(AType.Name, AType.UnitName, cKindClass, Default(TResolvedSymbol)));
  end;
  // Fest #13#10 wie bei AddImports.
  Result := TPascalUsesEdits.AddUnit(ACollector.Request.Tree.Tokens, ACollector.Context.Offset, AType.UnitName,
    #13#10, mEdit) and ACollector.Add(AType.Name, AType.UnitName + cTexts[TCompletionCollectorText.AddToUses].Text,
    cKindClass, cPenaltyLibraryImport, Default(TResolvedSymbol), [mEdit]);
end;

function HelperDepth(const ATarget: string; const ATypes: TArray<TResolvedSymbol>): Integer;
var
  mPosition: Integer;
begin
  Result := -1;
  for mPosition := 0 to High(ATypes) do
  begin
    if TResolverText.HelperTargets(ATarget, ATypes[mPosition]) then
    begin
      Exit(mPosition);
    end;
  end;
end;

/// <summary>Kommt AMember als öffentliches, neues und passendes Mitglied des Helpers AHelperName in Frage?
/// </summary>
function HelperMemberWanted(ACollector: TCompletionCollectorCore; const AMember: TIndexSymbol;
  const AHelperName: string; AKnown: TDictionary<string, Boolean>): Boolean;
begin
  Result := SameText(AMember.Container, AHelperName) and
    (AMember.Visibility in [TIndexVisibility.Public, TIndexVisibility.Published]) and
    not AKnown.ContainsKey(UpperCase(AMember.Name)) and ((ACollector.Context.Prefix = '') or
    (MatchScore(AMember.Name, ACollector.Context.Prefix, ACollector.Request.Matching) <> TFuzzyMatch.cNoMatch));
end;

procedure AddHelperMembers(ACollector: TCompletionCollectorCore; const AUnitInfo: TUnitIndex; const AHelperName: string;
  ADepth: Integer; const AEdit: TTextEdit; AKnown: TDictionary<string, Boolean>);
var
  mSymbol: TIndexSymbol;
  mMember: TResolvedSymbol;
begin
  for mSymbol in AUnitInfo.Symbols do
  begin
    if not HelperMemberWanted(ACollector, mSymbol, AHelperName, AKnown) then
    begin
      Continue;
    end;
    mMember := TResolvedSymbol.FromIndex(AUnitInfo, mSymbol);
    mMember.IsHelper := True;
    mMember.Depth := ADepth;
    if ACollector.Add(mSymbol.Name, AUnitInfo.UnitName + cTexts[TCompletionCollectorText.AddToUses].Text,
      CompletionKindOf(mSymbol.Kind),
      ImportPenalty(AUnitInfo), mMember, [AEdit]) then
    begin
      AKnown.AddOrSetValue(UpperCase(mSymbol.Name), True);
    end;
  end;
end;

/// <summary>AHelper aus AUnit als Unit des Index, die nur seine Mitglieder enthält.</summary>
function HelperIndexUnit(const AUnit: TLibraryNameUnit; const AHelper: TLibraryHelper): TUnitIndex;
var
  mIndex: Integer;
begin
  Result := Default(TUnitIndex);
  Result.UnitName := AUnit.UnitName;
  Result.FileName := AUnit.FileName;
  Result.Library_ := True;
  SetLength(Result.Symbols, Length(AHelper.Members));
  for mIndex := 0 to High(AHelper.Members) do
  begin
    Result.Symbols[mIndex].Name := AHelper.Members[mIndex].Name;
    Result.Symbols[mIndex].Kind := AHelper.Members[mIndex].Kind;
    Result.Symbols[mIndex].Container := AHelper.Name;
    Result.Symbols[mIndex].Signature := AHelper.Members[mIndex].Signature;
    Result.Symbols[mIndex].InInterface := True;
    Result.Symbols[mIndex].SelectionRange.StartPos.Line := AHelper.Members[mIndex].Line;
    Result.Symbols[mIndex].MaxArgs := ArgsHint(AHelper.Members[mIndex]);
  end;
end;

procedure AddLibraryHelperMembers(ACollector: TCompletionCollectorCore; const ANames: TLibraryNames;
  const ATypes: TArray<TResolvedSymbol>; AKnown: TDictionary<string, Boolean>);
var
  mProvided: TUsedUnitSet;
  mEntry: TLibraryHelperEntry;
  mUnit: TLibraryNameUnit;
  mHelper: TLibraryHelper;
  mDepth: Integer;
  mEdit: TTextEdit;
begin
  mProvided := ProvidedUnits(ACollector, ['System']);
  try
    for mEntry in ANames.Helpers do
    begin
      mUnit := ANames.Units[mEntry.UnitPos];
      mHelper := mUnit.Helpers[mEntry.HelperPos];
      mDepth := HelperDepth(mHelper.Target, ATypes);
      if (mDepth < 0) or mProvided.Contains(mUnit.UnitName) or not ACollector.UnitFits(mUnit.UnitName) or
        not ACollector.LibraryUnitUsable(mUnit.UnitName) then
      begin
        Continue;
      end;
      // Fest #13#10 wie bei AddImports.
      if not TPascalUsesEdits.AddUnit(ACollector.Request.Tree.Tokens, ACollector.Context.Offset, mUnit.UnitName, #13#10,
        mEdit) then
      begin
        Exit;
      end;
      AddHelperMembers(ACollector, HelperIndexUnit(mUnit, mHelper), mHelper.Name, mDepth, mEdit, AKnown);
    end;
  finally
    mProvided.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Lsp.Internals.CompletionCollector', cTexts);

end.
