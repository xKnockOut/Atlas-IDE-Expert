/// <summary>Regel property-accessor-invalid: Getter oder Setter einer Property ungültig.</summary>
/// <remarks>
/// Regel property-accessor-invalid aus Rules.Internals.Builtin.Properties (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Properties.PropertyAccessorInvalid;

interface

uses
  System.SysUtils,
  Rules.Contract;

const
  cPropertyAccessorInvalidRuleId = 'property-accessor-invalid';

type
  TPropertyAccessorInvalidRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Internals.Builtin.Properties.Shapes,
  Rules.Internals.Derived,
  Atlas.Common.Semantics.Ancestry,
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.ClassActions.Contract,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Properties.Shared,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Ergebnis der Suche nach einem Mitglied: fehlt, gefunden, nur in einem inaktiven Zweig.</summary>
  TMemberLookup = (Missing, Found, Unknown);

{$SCOPEDENUMS OFF}

type
  /// <summary>Ein Lauf von property-accessor-invalid über eine Datei; FShape, FChain, FComplete und FWildcards
  /// beschreiben die gerade geprüfte Property.</summary>
  TAccessorScan = class
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FCache: IRuleDerivedCache;
    FTokens: TArray<TPascalToken>;
    FAncestry: TAncestry;
    FActions: TClassEditRequest;
    FShape: TPropertyShape;
    FChain: TArray<TSymbolLocation>;
    FComplete: Boolean;
    FWildcards: TArray<string>;
    function Range(const AAccessor: TPropertyAccessor): TTextRange;
    procedure Add(const AAccessor: TPropertyAccessor; const AMessage: string);
    /// <summary>Sieht die Klasse ASymbol auf der Stufe ALevel nicht (strict private, private einer anderen Unit)?
    /// </summary>
    function IsHidden(ALevel: Integer; const ASymbol: TIndexSymbol): Boolean;
    /// <summary>Mitglieder namens AName auf der Stufe ALevel nach AFound; AAny: es gibt dort eines. False, wenn
    /// eines nur in einem inaktiven Zweig steht.</summary>
    function LevelMembers(ALevel: Integer; const AName: string; var AFound: TArray<TIndexSymbol>;
      out AAny: Boolean): Boolean;
    /// <summary>Mitglieder namens AName auf der nächsten Stufe der Kette, die es dort gibt. False, wenn keine
    /// Aussage möglich ist (Kette bricht ab, nur in inaktivem Zweig, für die Klasse unsichtbar).</summary>
    function Lookup(const AName: string; out AFound: TArray<TIndexSymbol>): Boolean;
    /// <summary>Plan der fehlenden Zugriffsmethode; False, wenn keine Korrektur passt.</summary>
    function PlanOf(const AAccessor: TPropertyAccessor; out APlan: TAccessorPlan): Boolean;
    /// <summary>Korrektur "F/Get/SetName anlegen", wenn der fehlende Name der Konvention folgt.</summary>
    function CreateFixes(const AAccessor: TPropertyAccessor): TArray<TRuleFix>;
    /// <summary>Erwarteter Kopf der Zugriffsmethode, z. B. "function GetName(Index: Integer): string".</summary>
    function Expected(const AAccessor: TPropertyAccessor): string;
    /// <summary>Gleicher Typ oder einer der beiden nicht sicher bekannt?</summary>
    function SameOrOpen(const A, B: string): Boolean;
    /// <summary>Passt die Methode AMethod als Getter bzw. Setter? Typen zählen nur, wenn beide sicher sind.</summary>
    function Fits(const AAccessor: TPropertyAccessor; const AMethod: TIndexSymbol): Boolean;
    /// <summary>Record-Typ hinter dem Feld AField; False ohne sichere Aussage.</summary>
    function FieldType(const AField: TIndexSymbol; out ALocation: TSymbolLocation): Boolean;
    function FindMember(const ALocation: TSymbolLocation; const AName: string; out AHit: TIndexSymbol): TMemberLookup;
    /// <summary>Selektor ASelector hinter APath (Feld AField) prüfen; True: weiter mit dem Feld AHit, sonst Ende
    /// mit oder ohne Meldung.</summary>
    function SelectorStep(const AAccessor: TPropertyAccessor; const APath, ASelector: string;
      const AField: TIndexSymbol; out AHit: TIndexSymbol): Boolean;
    /// <summary>Feldselektoren ab dem Feld AField prüfen und einen Fehler melden.</summary>
    procedure CheckSelectors(const AAccessor: TPropertyAccessor; const AField: TIndexSymbol);
    procedure CheckField(const AAccessor: TPropertyAccessor; const AField: TIndexSymbol);
    /// <summary>Wählt bei Überladungen die passende nach AMethod; False, wenn keine passt (mit Meldung) oder das
    /// ohne Typ offen ist.</summary>
    function FittingOverload(const AAccessor: TPropertyAccessor; const AFound: TArray<TIndexSymbol>;
      var AMethod: TIndexSymbol): Boolean;
    /// <summary>Meldet Klassen- gegen Instanzmethode (E2355, E2356); True mit Meldung.</summary>
    function ReportsClassMismatch(const AAccessor: TPropertyAccessor; const AMethod: TIndexSymbol): Boolean;
    /// <summary>Meldet einen Setter mit var- oder out-Parameter (E2282); True mit Meldung.</summary>
    function ReportsVarSetter(const AAccessor: TPropertyAccessor; const AMethod: TIndexSymbol): Boolean;
    procedure CheckMethod(const AAccessor: TPropertyAccessor; const AMethod: TIndexSymbol);
    procedure CheckAccessor(const AAccessor: TPropertyAccessor);
    /// <summary>Index-Symbol der Property am Token AStart nach FShape.Symbol; False ohne bzw. inaktiv.</summary>
    function FindSymbol(AStart: Integer): Boolean;
    /// <summary>Typ der Property, sofern in dieser Datei und ohne Include-Dateien.</summary>
    function FindOwner(out AOwner: TSymbolLocation): Boolean;
    procedure CheckProperty(AStart: Integer);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    destructor Destroy; override;
    procedure Run;
  end;

{ TAccessorScan }
constructor TAccessorScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
  FCache := TRuleDerived.Open(AContext);
  FTokens := TRuleDerived.ActiveCodeTokens(FCache, AContext);
  FAncestry := TAncestry.Create(AContext.Index, TRuleDerived.UnitIndex(FCache, AContext));
  FActions := TClassEditRequest.Create(AContext.Text, 0);
  FActions.Index := AContext.Index;
  FActions.Namespaces := AContext.Namespaces;
  FActions.DelphiVersion := AContext.DelphiVersion;
  FActions.Style := AContext.Formatting;
  FActions.SourceOf := AContext.SourceOf;
end;

destructor TAccessorScan.Destroy;
begin
  FAncestry.Free;
  inherited;
end;

function TAccessorScan.Range(const AAccessor: TPropertyAccessor): TTextRange;
begin
  Result := TTextRange.Create(FTokens[AAccessor.First].StartPos, FTokens[AAccessor.Last].EndPos);
end;

procedure TAccessorScan.Add(const AAccessor: TPropertyAccessor; const AMessage: string);
begin
  FReport.Add(Range(AAccessor), AMessage, TRuleConfidence.High);
end;

function TAccessorScan.IsHidden(ALevel: Integer; const ASymbol: TIndexSymbol): Boolean;
begin
  // strict private sieht kein Nachfahre, private nur einer in derselben Unit.
  Result := (ALevel > 0) and ((ASymbol.Visibility = TIndexVisibility.StrictPrivate) or
    ((FChain[ALevel].FileName <> '') and (ASymbol.Visibility = TIndexVisibility.Private)));
end;

function TAccessorScan.LevelMembers(ALevel: Integer; const AName: string; var AFound: TArray<TIndexSymbol>;
  out AAny: Boolean): Boolean;
var
  mSymbol: TIndexSymbol;
begin
  AAny := False;
  for mSymbol in FAncestry.Members(FChain[ALevel]) do
  begin
    if not SameText(mSymbol.Name, AName) then
    begin
      Continue;
    end;
    AAny := True;
    if mSymbol.Unavailable then
    begin
      Exit(False);
    end;
    if not IsHidden(ALevel, mSymbol) then
    begin
      AFound := AFound + [mSymbol];
    end;
  end;
  Result := True;
end;

function TAccessorScan.Lookup(const AName: string; out AFound: TArray<TIndexSymbol>): Boolean;
var
  mLevel: Integer;
  mAny: Boolean;
begin
  AFound := nil;
  for mLevel := 0 to High(FChain) do
  begin
    if not LevelMembers(mLevel, AName, AFound, mAny) then
    begin
      Exit(False);
    end;
    if mAny then
    begin
      Exit(AFound <> nil);
    end;
  end;
  Result := FComplete;
end;

function TAccessorScan.PlanOf(const AAccessor: TPropertyAccessor; out APlan: TAccessorPlan): Boolean;
var
  mPlan: TAccessorPlan;
begin
  Result := False;
  APlan := Default(TAccessorPlan);
  if (AAccessor.Selectors <> nil) or FShape.IsClass or not FShape.SingleLine or (FShape.TypeText = '') then
  begin
    Exit;
  end;
  mPlan := Default(TAccessorPlan);
  mPlan.PropertyName := FShape.Symbol.Name;
  mPlan.PropertyType := FShape.TypeText;
  mPlan.IndexParameters := FShape.IndexText;
  if FShape.HasIndex then
  begin
    if mPlan.IndexParameters <> '' then
    begin
      mPlan.IndexParameters := mPlan.IndexParameters + '; ';
    end;
    mPlan.IndexParameters := mPlan.IndexParameters + 'AIndex: Integer';
  end;
  mPlan.MethodSection := 'private';
  if FContext.AccessorsProtected then
  begin
    mPlan.MethodSection := 'protected';
  end;
  if SameText(AAccessor.Name, mPlan.FieldName) and (mPlan.IndexParameters = '') then
  begin
    mPlan.Kind := TAccessorKind.Field;
  end
  else if not AAccessor.IsWrite and SameText(AAccessor.Name, 'Get' + mPlan.PropertyName) then
  begin
    mPlan.Kind := TAccessorKind.Getter;
  end
  else if AAccessor.IsWrite and SameText(AAccessor.Name, 'Set' + mPlan.PropertyName) then
  begin
    mPlan.Kind := TAccessorKind.Setter;
  end
  else
  begin
    Exit;
  end;
  APlan := mPlan;
  Result := True;
end;

function TAccessorScan.CreateFixes(const AAccessor: TPropertyAccessor): TArray<TRuleFix>;
var
  mPlan: TAccessorPlan;
  mAction: TCodeAction;
begin
  Result := nil;
  if PlanOf(AAccessor, mPlan) and (FContext.Refactorings.Classes <> nil) and
    FContext.Refactorings.Classes.CreateAccessor(FActions.At(FTokens[AAccessor.First].StartPos.Line), mPlan, mAction) then
  begin
    Result := [TRuleFix.Create(mAction.Title, mAction.Edits)];
  end;
end;

function TAccessorScan.Expected(const AAccessor: TPropertyAccessor): string;
var
  mParams: string;
begin
  mParams := FShape.IndexText;
  if FShape.HasIndex then
  begin
    if mParams <> '' then
    begin
      mParams := mParams + '; ';
    end;
    mParams := mParams + 'AIndex: Integer';
  end;
  if AAccessor.IsWrite then
  begin
    if mParams <> '' then
    begin
      mParams := mParams + '; ';
    end;
    Result := Format('procedure %s(%sconst Value: %s)', [AAccessor.Name, mParams, FShape.TypeText]);
  end
  else if mParams <> '' then
  begin
    Result := Format('function %s(%s): %s', [AAccessor.Name, mParams, FShape.TypeText]);
  end
  else
  begin
    Result := Format('function %s: %s', [AAccessor.Name, FShape.TypeText]);
  end;
  if FShape.IsClass then
  begin
    Result := 'class ' + Result + '; static';
  end;
end;

function TAccessorScan.SameOrOpen(const A, B: string): Boolean;
begin
  Result := FAncestry.SameType(A, B, FWildcards) or (A = '') or (B = '') or not FAncestry.KnownType(A) or
    not FAncestry.KnownType(B);
end;

function TAccessorScan.Fits(const AAccessor: TPropertyAccessor; const AMethod: TIndexSymbol): Boolean;
var
  mWanted: TArray<string>;
  mIndex: Integer;
  mKeyword: string;
begin
  mWanted := Copy(FShape.Symbol.ParamTypes);
  // Der Indexparameter hat den Typ der Indexkonstante (index aZwei: Aufzählung, PA4); '' passt zu jedem Typ.
  if FShape.HasIndex then
  begin
    mWanted := mWanted + [''];
  end;
  if AAccessor.IsWrite then
  begin
    mWanted := mWanted + [FShape.Symbol.TypeName];
  end;
  mKeyword := LowerCase(AMethod.Signature);
  if StartsStr('class ', mKeyword) then
  begin
    mKeyword := Trim(Copy(mKeyword, 7, MaxInt));
  end;
  if AAccessor.IsWrite then
  begin
    Result := StartsStr('procedure', mKeyword);
  end
  else
  begin
    Result := StartsStr('function', mKeyword);
  end;
  Result := Result and (AMethod.MaxArgs = Length(mWanted)) and (Length(AMethod.ParamTypes) = Length(mWanted));
  for mIndex := 0 to High(mWanted) do
  begin
    Result := Result and SameOrOpen(mWanted[mIndex], AMethod.ParamTypes[mIndex]);
  end;
  if Result and not AAccessor.IsWrite then
  begin
    Result := SameOrOpen(FShape.Symbol.TypeName, AMethod.TypeName);
  end;
end;

function TAccessorScan.FieldType(const AField: TIndexSymbol; out ALocation: TSymbolLocation): Boolean;
var
  mName: string;
begin
  mName := Copy(AField.TypeName, LastDelimiter('.', AField.TypeName) + 1, MaxInt);
  // Geschachtelte Typen der eigenen Klasse zuerst: private type TParts = record neben einer Klasse TParts anderswo.
  Result := (AField.TypeName <> '') and (AField.TypeArgs = '') and
    (FAncestry.FindNestedType(AField.Container, mName, ALocation) or FAncestry.FindAnyType(mName, ALocation)) and
    (ALocation.Symbol.Kind <> TIndexSymbolKind.TypeAlias);
end;

function TAccessorScan.FindMember(const ALocation: TSymbolLocation; const AName: string;
  out AHit: TIndexSymbol): TMemberLookup;
var
  mMember: TIndexSymbol;
begin
  AHit := Default(TIndexSymbol);
  for mMember in FAncestry.Members(ALocation) do
  begin
    if SameText(mMember.Name, AName) then
    begin
      AHit := mMember;
      if mMember.Unavailable then
      begin
        Exit(TMemberLookup.Unknown);
      end;
      Exit(TMemberLookup.Found);
    end;
  end;
  Result := TMemberLookup.Missing;
end;

function TAccessorScan.SelectorStep(const AAccessor: TPropertyAccessor; const APath, ASelector: string;
  const AField: TIndexSymbol; out AHit: TIndexSymbol): Boolean;
var
  mLocation: TSymbolLocation;
  mLookup: TMemberLookup;
begin
  Result := False;
  AHit := Default(TIndexSymbol);
  if not FieldType(AField, mLocation) then
  begin
    Exit;
  end;
  // Felder eines Records oder object-Typs (TSMObject = object) gehen als Selektor.
  if not (mLocation.Symbol.Kind in [TIndexSymbolKind.RecordType, TIndexSymbolKind.ObjectType]) then
  begin
    Add(AAccessor, cTexts[TPropertiesText.NotRecord].Fmt([APath, AField.TypeName, APath, ASelector]));
    Exit;
  end;
  mLookup := FindMember(mLocation, ASelector, AHit);
  if mLookup = TMemberLookup.Missing then
  begin
    Add(AAccessor, cTexts[TPropertiesText.NoField].Fmt([mLocation.Symbol.Name, ASelector]));
  end
  else if (mLookup = TMemberLookup.Found) and ((AHit.Kind <> TIndexSymbolKind.Field) or AHit.HasDirective('class'))
    then
  begin
    Add(AAccessor, cTexts[TPropertiesText.NotInstanceField].Fmt([mLocation.Symbol.Name, AHit.Name]));
  end
  else
  begin
    Result := mLookup = TMemberLookup.Found;
  end;
end;

procedure TAccessorScan.CheckSelectors(const AAccessor: TPropertyAccessor; const AField: TIndexSymbol);
var
  mCurrent, mHit: TIndexSymbol;
  mPath: string;
  mIndex: Integer;
begin
  mCurrent := AField;
  mPath := AAccessor.Name;
  mIndex := 0;
  while (mIndex <= High(AAccessor.Selectors)) and SelectorStep(AAccessor, mPath, AAccessor.Selectors[mIndex],
    mCurrent, mHit) do
  begin
    mCurrent := mHit;
    mPath := mPath + '.' + AAccessor.Selectors[mIndex];
    Inc(mIndex);
  end;
end;

procedure TAccessorScan.CheckField(const AAccessor: TPropertyAccessor; const AField: TIndexSymbol);
var
  mClause: string;
begin
  mClause := ClauseOf(AAccessor);
  // Mit index-Angabe nimmt dcc ein Feld hinter read und write an (PA1–PA3, mORMot2, SynEdit).
  if FShape.Symbol.MaxArgs > 0 then
  begin
    Add(AAccessor, cTexts[TPropertiesText.ArrayNeedsMethod].Fmt([FShape.Symbol.Name, mClause, AField.Name]));
  end
  else if FShape.IsClass and not AField.HasDirective('class') then
  begin
    Add(AAccessor, cTexts[TPropertiesText.ClassNeedsStatic].Fmt([FShape.Symbol.Name, mClause, AField.Name]));
  end
  else if not FShape.IsClass and AField.HasDirective('class') then
  begin
    Add(AAccessor, cTexts[TPropertiesText.ClassVar].Fmt([AField.Name, FShape.Symbol.Name]));
  end
  // Klassen-Properties lesen und schreiben nur ganze class vars (Cm.E2459, #1380).
  else if FShape.IsClass and (AAccessor.Selectors <> nil) then
  begin
    Add(AAccessor, cTexts[TPropertiesText.ClassSelector].Fmt([FShape.Symbol.Name, mClause, AField.Name,
      string.Join('.', AAccessor.Selectors)]));
  end
  else
  begin
    CheckSelectors(AAccessor, AField);
  end;
end;

function TAccessorScan.FittingOverload(const AAccessor: TPropertyAccessor; const AFound: TArray<TIndexSymbol>;
  var AMethod: TIndexSymbol): Boolean;
var
  mCandidate: TIndexSymbol;
  mRole: string;
begin
  // Von Überladungen nimmt dcc die passende (PA6, Graphics32); ohne Typ der Property ist das offen.
  if Length(AFound) <= 1 then
  begin
    Exit(True);
  end;
  Result := False;
  if FShape.TypeText = '' then
  begin
    Exit;
  end;
  for mCandidate in AFound do
  begin
    if Fits(AAccessor, mCandidate) then
    begin
      AMethod := mCandidate;
      Exit(True);
    end;
  end;
  mRole := 'Getter';
  if AAccessor.IsWrite then
  begin
    mRole := 'Setter';
  end;
  // Delphi 13 meldet E2250 (PG3, #1382).
  Add(AAccessor, cTexts[TPropertiesText.Overloaded].Fmt([AMethod.Name, mRole, FShape.Symbol.Name]));
end;

function TAccessorScan.ReportsClassMismatch(const AAccessor: TPropertyAccessor; const AMethod: TIndexSymbol): Boolean;
var
  mClass, mStatic: Boolean;
begin
  mClass := AMethod.HasDirective('class');
  mStatic := AMethod.HasDirective('static');
  Result := FShape.IsClass and not (mClass and mStatic);
  if Result and mClass then
  begin
    Add(AAccessor, cTexts[TPropertiesText.NotStatic].Fmt([FShape.Symbol.Name, AMethod.Name]));
  end
  else if Result then
  begin
    Add(AAccessor, cTexts[TPropertiesText.ClassInstanceMethod].Fmt([FShape.Symbol.Name, ClauseOf(AAccessor),
      AMethod.Name]));
  end
  // Eine Klassenmethode ohne static taugt als Getter einer Instanz-Property (PA5, HtmlViewer, Graphics32);
  // eine statische hat kein Self.
  else if not FShape.IsClass and mClass and mStatic then
  begin
    Result := True;
    Add(AAccessor, cTexts[TPropertiesText.StaticClassMethod].Fmt([AMethod.Name, FShape.Symbol.Name]));
  end;
end;

function TAccessorScan.ReportsVarSetter(const AAccessor: TPropertyAccessor; const AMethod: TIndexSymbol): Boolean;
var
  mModifiers: TArray<string>;
  mModifier: string;
begin
  Result := False;
  if not AAccessor.IsWrite then
  begin
    Exit;
  end;
  mModifiers := ParamModifiers(AMethod.Signature);
  if mModifiers = nil then
  begin
    Exit;
  end;
  mModifier := mModifiers[High(mModifiers)];
  Result := MatchText(mModifier, ['var', 'out']);
  if Result then
  begin
    Add(AAccessor, cTexts[TPropertiesText.SetterParam].Fmt([AMethod.Name, mModifier]));
  end;
end;

procedure TAccessorScan.CheckMethod(const AAccessor: TPropertyAccessor; const AMethod: TIndexSymbol);
begin
  // Ohne Typ übernimmt die Property Typ und Indexparameter vom Vorfahren.
  if ReportsClassMismatch(AAccessor, AMethod) or ReportsVarSetter(AAccessor, AMethod) or
    (FShape.TypeText = '') or Fits(AAccessor, AMethod) then
  begin
    Exit;
  end;
  // Delphi 13 meldet die falsche Signatur als E2008 (Fall Cm.E2234, PG2, #1382).
  if AAccessor.IsWrite then
  begin
    Add(AAccessor, cTexts[TPropertiesText.SetterMismatch].Fmt([AMethod.Name, FShape.Symbol.Name, Expected(AAccessor)]));
  end
  else
  begin
    Add(AAccessor, cTexts[TPropertiesText.GetterMismatch].Fmt([AMethod.Name, FShape.Symbol.Name, Expected(AAccessor)]));
  end;
end;

procedure TAccessorScan.CheckAccessor(const AAccessor: TPropertyAccessor);
var
  mFound: TArray<TIndexSymbol>;
  mSymbol: TIndexSymbol;
begin
  if not Lookup(AAccessor.Name, mFound) then
  begin
    Exit;
  end;
  if mFound = nil then
  begin
    FReport.Add(Range(AAccessor), cTexts[TPropertiesText.Undeclared].Fmt([AAccessor.Name,
      FChain[0].Symbol.Name]), TRuleConfidence.High, CreateFixes(AAccessor));
    Exit;
  end;
  mSymbol := mFound[0];
  if mSymbol.Kind = TIndexSymbolKind.Property_ then
  begin
    Add(AAccessor, cTexts[TPropertiesText.IsProperty].Fmt([mSymbol.Name, ClauseOf(AAccessor)]));
  end
  else if mSymbol.Kind = TIndexSymbolKind.Field then
  begin
    CheckField(AAccessor, mSymbol);
  end
  // Methode (ein Konstruktor ist nie ein passender Getter oder Setter).
  else if (AAccessor.Selectors = nil) and FittingOverload(AAccessor, mFound, mSymbol) then
  begin
    CheckMethod(AAccessor, mSymbol);
  end;
end;

function TAccessorScan.FindSymbol(AStart: Integer): Boolean;
var
  mSymbol: TIndexSymbol;
  mAt: TTextPosition;
begin
  mAt := FTokens[AStart].StartPos;
  for mSymbol in FAncestry.Local.Symbols do
  begin
    if (mSymbol.Kind = TIndexSymbolKind.Property_) and (mSymbol.Container <> '') and
      (mSymbol.Range.StartPos.Line = mAt.Line) and (mSymbol.Range.StartPos.Character = mAt.Character) then
    begin
      FShape.Symbol := mSymbol;
      Exit(not mSymbol.Unavailable);
    end;
  end;
  Result := False;
end;

function TAccessorScan.FindOwner(out AOwner: TSymbolLocation): Boolean;
begin
  // Zuerst die Klasse, in deren Rumpf die Property steht: TX<T> und TX heißen im Index gleich (#1326).
  Result := (FAncestry.OwnerOf(FShape.Symbol, AOwner) or FAncestry.FindAnyType(FShape.Symbol.Container, AOwner)) and
    (AOwner.FileName = '') and
    (AOwner.Symbol.Kind in [TIndexSymbolKind.ClassType, TIndexSymbolKind.RecordType, TIndexSymbolKind.ObjectType])
    and not TypeHasInclude(FContext.Tree.Tokens, AOwner.Symbol);
end;

procedure TAccessorScan.CheckProperty(AStart: Integer);
var
  mOwner: TSymbolLocation;
  mObjectMissing: Boolean;
  mAccessor: TPropertyAccessor;
begin
  if not ParseProperty(FContext.Text, FTokens, AStart, FShape) or (FShape.Accessors = nil) or
    not FindSymbol(AStart) then
  begin
    Exit;
  end;
  FShape.IsClass := FShape.Symbol.HasDirective('class');
  if not FindOwner(mOwner) then
  begin
    Exit;
  end;
  FChain := [mOwner];
  FComplete := True;
  if mOwner.Symbol.Kind = TIndexSymbolKind.ClassType then
  begin
    FChain := FChain + FAncestry.Ancestors(mOwner, FComplete, mObjectMissing);
  end;
  FWildcards := Wildcards(FChain);
  for mAccessor in FShape.Accessors do
  begin
    CheckAccessor(mAccessor);
  end;
end;

procedure TAccessorScan.Run;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FTokens) do
  begin
    if IsWord(FTokens[mIndex], 'property') then
    begin
      CheckProperty(mIndex);
    end;
  end;
end;

{ TPropertyAccessorInvalidRule }
function TPropertyAccessorInvalidRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cPropertyAccessorInvalidRuleId, TRuleSeverity.Error,
    cTexts[TPropertiesText.AccessorTitle].Text);
end;

procedure TPropertyAccessorInvalidRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TAccessorScan;
begin
  if AContext.Tree = nil then
  begin
    Exit;
  end;
  mScan := TAccessorScan.Create(AContext, AReport);
  try
    mScan.Run;
  finally
    mScan.Free;
  end;
end;

end.
