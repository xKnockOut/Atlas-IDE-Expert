/// <summary>Regel property-redeclaration-invalid: neu deklarierte Property fehlt im Vorfahren.</summary>
/// <remarks>
/// Regel property-redeclaration-invalid aus Rules.Internals.Builtin.Properties (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Properties.PropertyRedeclarationInvalid;

interface

uses
  System.SysUtils,
  Rules.Contract;

const
  cPropertyRedeclarationInvalidRuleId = 'property-redeclaration-invalid';

type
  TPropertyRedeclarationInvalidRule = class(TInterfacedObject, IRule)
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
  Rules.Internals.Builtin.Properties.Shapes,
  Rules.Internals.Derived,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Semantics.Ancestry,
  Atlas.Text.Fuzzy,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Properties.Shared,
  Atlas.Common.Severity.Contract;

/// <summary>Sieht der Nachfahre den Member ASymbol des Vorfahren auf AType?</summary>
function Visible(const AType: TSymbolLocation; const ASymbol: TIndexSymbol): Boolean;
begin
  Result := (ASymbol.Visibility <> TIndexVisibility.StrictPrivate) and
    ((ASymbol.Visibility <> TIndexVisibility.Private) or (AType.FileName = ''));
end;

/// <summary>Nimmt die sichtbare Property AMember von ALocation in ANames auf (Vorschläge für E2147).</summary>
procedure AddVisibleProperty(const ALocation: TSymbolLocation; const AMember: TIndexSymbol;
  var ANames: TArray<string>);
begin
  if (AMember.Kind = TIndexSymbolKind.Property_) and Visible(ALocation, AMember) and
    not MatchText(AMember.Name, ANames) then
  begin
    ANames := ANames + [AMember.Name];
  end;
end;

/// <summary>Ist AMember (gleichen Namens) eine Property, die der Nachfahre nicht sieht? Merkt den ersten solchen
/// Vorfahren in AHidden. False, wenn sie sichtbar ist oder keine sichere Aussage möglich ist.</summary>
function HiddenProperty(const ALocation: TSymbolLocation; const AMember: TIndexSymbol; var AHidden: string): Boolean;
begin
  // Nur in einem inaktiven Zweig oder kein Property (Feld, Methode): keine sichere Aussage.
  Result := not AMember.Unavailable and (AMember.Kind = TIndexSymbolKind.Property_) and
    not Visible(ALocation, AMember);
  if Result and (AHidden = '') then
  begin
    AHidden := ALocation.Symbol.Name;
  end;
end;

type
  /// <summary>Ein Lauf von property-redeclaration-invalid über eine Datei.</summary>
  TRedeclarationScan = class
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FCache: IRuleDerivedCache;
    FAncestry: TAncestry;
    /// <summary>Sucht AName in den Vorfahren AChain. False: keine Meldung (sichtbar gefunden oder keine sichere
    /// Aussage). AHidden: Vorfahr, in dem die Property unsichtbar steht; ANames: sichtbare Properties.</summary>
    function Search(const AChain: TArray<TSymbolLocation>; const AName: string; out AHidden: string;
      out ANames: TArray<string>): Boolean;
    procedure ReportMissing(const AProperty: TIndexSymbol; const AChain: TArray<TSymbolLocation>;
      const ANames: TArray<string>);
    procedure CheckProperty(const AOwner: TIndexSymbol; const AProperty: TIndexSymbol);
    procedure CheckType(const AType: TIndexSymbol);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    destructor Destroy; override;
    procedure Run;
  end;

{ TRedeclarationScan }
constructor TRedeclarationScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
  FCache := TRuleDerived.Open(AContext);
  FAncestry := TAncestry.Create(AContext.Index, TRuleDerived.UnitIndex(FCache, AContext));
end;

destructor TRedeclarationScan.Destroy;
begin
  FAncestry.Free;
  inherited;
end;

function TRedeclarationScan.Search(const AChain: TArray<TSymbolLocation>; const AName: string; out AHidden: string;
  out ANames: TArray<string>): Boolean;
var
  mLocation: TSymbolLocation;
  mMember: TIndexSymbol;
begin
  AHidden := '';
  ANames := nil;
  for mLocation in AChain do
  begin
    for mMember in FAncestry.Members(mLocation) do
    begin
      if not SameText(mMember.Name, AName) then
      begin
        AddVisibleProperty(mLocation, mMember, ANames);
      end
      else if not HiddenProperty(mLocation, mMember, AHidden) then
      begin
        Exit(False);
      end;
    end;
  end;
  Result := True;
end;

procedure TRedeclarationScan.ReportMissing(const AProperty: TIndexSymbol; const AChain: TArray<TSymbolLocation>;
  const ANames: TArray<string>);
var
  mAncestor, mClosest: string;
begin
  mAncestor := 'TObject';
  if AChain <> nil then
  begin
    mAncestor := AChain[0].Symbol.Name;
  end;
  mClosest := TTextFuzzy.Closest(AProperty.Name, ANames);
  if mClosest <> '' then
  begin
    FReport.Add(AProperty.SelectionRange, cTexts[TPropertiesText.NoPropertyMeant].Fmt(
      [mAncestor, AProperty.Name, mClosest]), TRuleConfidence.High,
      [TRuleFix.Create(cTexts[TPropertiesText.UseName].Fmt([mClosest]), [TTextEdit.Create(AProperty.SelectionRange,
        mClosest)])]);
  end
  else
  begin
    FReport.Add(AProperty.SelectionRange, cTexts[TPropertiesText.NoProperty].Fmt([mAncestor,
      AProperty.Name]), TRuleConfidence.High);
  end;
end;

procedure TRedeclarationScan.CheckProperty(const AOwner: TIndexSymbol; const AProperty: TIndexSymbol);
var
  mChain: TArray<TSymbolLocation>;
  mComplete, mObjectMissing: Boolean;
  mHidden: string;
  mNames: TArray<string>;
begin
  mChain := FAncestry.Ancestors(AOwner.Name, mComplete, mObjectMissing);
  if not mComplete or not Search(mChain, AProperty.Name, mHidden, mNames) then
  begin
    Exit;
  end;
  if mHidden <> '' then
  begin
    FReport.Add(AProperty.SelectionRange, cTexts[TPropertiesText.Unreachable].Fmt(
      [AProperty.Name, mHidden]), TRuleConfidence.High);
  end
  else
  begin
    ReportMissing(AProperty, mChain, mNames);
  end;
end;

procedure TRedeclarationScan.CheckType(const AType: TIndexSymbol);
var
  mLocation: TSymbolLocation;
  mMember: TIndexSymbol;
begin
  mLocation := Default(TSymbolLocation);
  mLocation.Symbol := AType;
  // Neudeklaration: property Caption; bzw. property Align default alClient; (ohne Typ und Index).
  for mMember in FAncestry.Members(mLocation) do
  begin
    if (mMember.Kind = TIndexSymbolKind.Property_) and (mMember.TypeName = '') and (mMember.MaxArgs = 0) and
      not mMember.Unavailable and not mMember.HasDirective('class') then
    begin
      CheckProperty(AType, mMember);
    end;
  end;
end;

procedure TRedeclarationScan.Run;
var
  mSymbol: TIndexSymbol;
begin
  for mSymbol in FAncestry.Local.Symbols do
  begin
    if (mSymbol.Kind = TIndexSymbolKind.ClassType) and (mSymbol.Container = '') and not mSymbol.Unavailable and
      not TypeHasInclude(FContext.Tree.Tokens, mSymbol) then
    begin
      CheckType(mSymbol);
    end;
  end;
end;

{ TPropertyRedeclarationInvalidRule }
function TPropertyRedeclarationInvalidRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cPropertyRedeclarationInvalidRuleId, TRuleSeverity.Error,
    cTexts[TPropertiesText.RedeclaredTitle].Text);
end;

procedure TPropertyRedeclarationInvalidRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TRedeclarationScan;
begin
  if AContext.Tree = nil then
  begin
    Exit;
  end;
  mScan := TRedeclarationScan.Create(AContext, AReport);
  try
    mScan.Run;
  finally
    mScan.Free;
  end;
end;

end.
