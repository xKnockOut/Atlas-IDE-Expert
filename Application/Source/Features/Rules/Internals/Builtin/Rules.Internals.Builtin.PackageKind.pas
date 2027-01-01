/// <summary>Regel package-kind-mismatch: Laufzeit- und Entwurfszeit-Package vertauscht.</summary>
/// <remarks>
/// Laufzeit- und Entwurfszeit-Package vertauscht (package-kind-mismatch, #3486), gemeldet in der .dpk. Fälle (Option
/// cases, Vorgabe alle):
///   design-requires      {$RUNONLY}-Package requiret ein IDE-Package (Option packages, Vorgabe designide; am
///                        requires-Eintrag) oder eine Unit aus contains bindet eine IDE-Unit ein (Option units, Vorgabe
///                        DesignIntf, DesignEditors, ToolsAPI; an der Direktive). Korrektur nur, wenn keine Unit aus
///                        contains eine IDE-Unit einbindet und alle lesbar sind: den requires-Eintrag entfernen.
///   register             {$RUNONLY}-Package mit einer Unit aus contains, die im interface "procedure Register;"
///                        deklariert: Die IDE installiert es nie (an der Direktive, die Unit wird genannt).
///   requires-designonly  Ein Package ohne {$DESIGNONLY} requiret ein {$DESIGNONLY}-Package, dessen .dpk neben dieser
///                        oder in einem Nachbarordner gleichen Namens liegt (Name.dpk, ..\Name\Name.dpk).
/// Units und andere Packages liest die Regel über ReadFile; ohne lesbare Datei schweigt sie dafür. Direktiven und
/// uses in inaktiven Zweigen zählen nicht.
/// </remarks>
unit Rules.Internals.Builtin.PackageKind;

interface

uses
  Rules.Contract,
  Rules.Internals.Registry;

const
  cPackageKindMismatchRuleId = 'package-kind-mismatch';

type
  TPackageKindMismatchRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Meldet package-kind-mismatch in ARegistry an.</summary>
procedure RegisterPackageKindRules(ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.InactiveRegions,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Projects.PackageReader,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TPackageKindText = (Title, RequiresIde, UsesIde, RegisterInRuntime, RequiresDesignOnly, RemoveRequires);

const
  cTexts: array[TPackageKindText] of TAtlasText = (
    (De: 'Laufzeit- und Entwurfszeit-Package vertauscht'; En: 'Runtime and design-time package mixed up'),
    (De: '%s ist ein Laufzeit-Package ({$RUNONLY}), requiret aber %s aus der IDE; außerhalb der IDE lädt es nicht.';
     En: '%s is a runtime package ({$RUNONLY}) but requires %s from the IDE; it does not load outside the IDE.'),
    (De: '%s ist ein Laufzeit-Package ({$RUNONLY}), aber %s bindet %s aus der IDE ein.';
     En: '%s is a runtime package ({$RUNONLY}), but %s uses %s from the IDE.'),
    (De: '%s ist ein Laufzeit-Package ({$RUNONLY}), aber %s hat eine Register-Prozedur; die IDE installiert es nie.';
     En: '%s is a runtime package ({$RUNONLY}), but %s has a Register procedure; the IDE never installs it.'),
    (De: '%s ist kein Entwurfszeit-Package, requiret aber das Entwurfszeit-Package %s ({$DESIGNONLY}); ' +
      'Anwendungen mit Laufzeit-Packages starten damit nicht.';
     En: '%s is not a design-time package but requires the design-time package %s ({$DESIGNONLY}); applications ' +
      'with runtime packages do not start with it.'),
    (De: '%s aus requires entfernen'; En: 'Remove %s from requires'));

{$SCOPEDENUMS OFF}

type
  /// <summary>Art eines Packages aus seinen Direktiven.</summary>
  TPackageKind = record
    RunOnly: Boolean;
    DesignOnly: Boolean;
    /// <summary>Stelle von {$RUNONLY}; leer ohne.</summary>
    RunOnlyRange: TTextRange;
  end;

/// <summary>Aktive Token von AText (ohne inaktive Zweige der Vorgabe-Symbole); ADeclared beantwortet
/// Declared(X).</summary>
function ActiveTokensOf(const AText: string; const ADeclared: TDeclaredFunc): TArray<TPascalToken>;
begin
  Result := TPascalUses.ActiveTokens(TPascalLexer.Tokenize(AText), TInactiveRegions.Ranges(AText, nil, ADeclared));
end;

/// <summary>Ist die Direktive AText eingeschaltet ({$RUNONLY}, {$RUNONLY ON}, nicht {$RUNONLY OFF})?</summary>
function SwitchedOn(const AText: string): Boolean;
begin
  Result := not ContainsText(AText, ' OFF');
end;

/// <summary>{$RUNONLY} und {$DESIGNONLY} aus den aktiven Token ATokens.</summary>
function KindOf(const ATokens: TArray<TPascalToken>): TPackageKind;
var
  mToken: TPascalToken;
  mName: string;
begin
  Result := Default(TPackageKind);
  for mToken in ATokens do
  begin
    if mToken.Kind <> TPascalTokenKind.Directive then
    begin
      Continue;
    end;
    mName := TPascalLexer.DirectiveName(mToken.Text);
    if (mName = 'RUNONLY') and SwitchedOn(mToken.Text) then
    begin
      Result.RunOnly := True;
      Result.RunOnlyRange := TTextRange.Create(mToken.StartPos, mToken.EndPos);
    end
    else if (mName = 'DESIGNONLY') and SwitchedOn(mToken.Text) then
    begin
      Result.DesignOnly := True;
    end;
  end;
end;

/// <summary>Deklariert die Unit (aktive Token ATokens) im interface "procedure Register;"?</summary>
function DeclaresRegister(const ATokens: TArray<TPascalToken>): Boolean;
var
  mIndex: Integer;
  mInInterface: Boolean;
  mToken: TPascalToken;
begin
  mInInterface := False;
  mIndex := 0;
  while mIndex < Length(ATokens) do
  begin
    mToken := ATokens[mIndex];
    if mToken.Kind = TPascalTokenKind.Keyword then
    begin
      if SameText(mToken.Text, 'interface') then
      begin
        mInInterface := True;
      end
      else if SameText(mToken.Text, 'implementation') then
      begin
        Exit(False);
      end
      else if mInInterface and SameText(mToken.Text, 'procedure') and (mIndex + 2 < Length(ATokens)) and
        SameText(ATokens[mIndex + 1].Text, 'Register') and (ATokens[mIndex + 2].Text = ';') then
      begin
        Exit(True);
      end;
    end;
    Inc(mIndex);
  end;
  Result := False;
end;

type
  /// <summary>Ein Lauf von package-kind-mismatch über eine .dpk.</summary>
  TPackageKindCheck = record
    Context: TRuleContext;
    Report: IRuleReport;
    Source: TPackageSource;
    Cases: TArray<string>;
    function Enabled(const ACase: string): Boolean;
    function ReadText(const AFileName: string; out AText: string): Boolean;
    function RemoveFix(AIndex: Integer; const ATokens: TArray<TPascalToken>): TArray<TRuleFix>;
    procedure CheckRuntime(const AKind: TPackageKind; const ATokens: TArray<TPascalToken>);
    /// <summary>IDE-Packages in requires; mit ACanRemove (keine Unit braucht die IDE, alle gelesen) mit Korrektur.
    /// </summary>
    procedure CheckRequiresIde(ACanRemove: Boolean; const ATokens: TArray<TPascalToken>);
    procedure CheckRequiresDesignOnly;
  end;

function TPackageKindCheck.Enabled(const ACase: string): Boolean;
begin
  Result := IndexText(ACase, Cases) >= 0;
end;

function TPackageKindCheck.ReadText(const AFileName: string; out AText: string): Boolean;
var
  mBytes: TBytes;
  mFormat: TFileFormat;
begin
  AText := '';
  Result := Assigned(Context.ReadFile) and Context.ReadFile(AFileName, mBytes);
  if Result then
  begin
    AText := TFileEncoding.Decode(mBytes, mFormat);
  end;
end;

/// <summary>Korrektur, die den requires-Eintrag AIndex samt Komma entfernt; leer, wenn er der einzige ist oder
/// zwischen den Einträgen mehr als Komma und Leerraum steht.</summary>
function TPackageKindCheck.RemoveFix(AIndex: Integer; const ATokens: TArray<TPascalToken>): TArray<TRuleFix>;
var
  mRange: TTextRange;
  mToken: TPascalToken;
  mEntry: TPackageEntry;
begin
  Result := nil;
  mEntry := Source.Requires[AIndex];
  if AIndex < High(Source.Requires) then
  begin
    mRange := TTextRange.Create(mEntry.Range.StartPos, Source.Requires[AIndex + 1].Range.StartPos);
  end
  else if AIndex > 0 then
  begin
    mRange := TTextRange.Create(Source.Requires[AIndex - 1].Range.EndPos, mEntry.Range.EndPos);
  end
  else
  begin
    Exit;
  end;
  for mToken in ATokens do
  begin
    if (TTextPosition.Compare(mToken.StartPos, mRange.StartPos) >= 0) and
      (TTextPosition.Compare(mToken.StartPos, mRange.EndPos) < 0) and (mToken.Kind <> TPascalTokenKind.Identifier) and
      (mToken.Text <> ',') and (mToken.Text <> '.') then
    begin
      Exit;
    end;
  end;
  Result := [TRuleFix.Create(cTexts[TPackageKindText.RemoveRequires].Fmt([mEntry.Name]),
    [TTextEdit.Create(mRange, '')])];
  Result[0].Safe := True;
end;

procedure TPackageKindCheck.CheckRuntime(const AKind: TPackageKind; const ATokens: TArray<TPascalToken>);
var
  mDesignUnits, mUsed: TArray<string>;
  mEntry: TPackageEntry;
  mText, mUnit: string;
  mUnitTokens: TArray<TPascalToken>;
  mAllRead, mIdeUsed: Boolean;
begin
  mDesignUnits := TRuleOptions.Strings(Context.Options, 'units', TArray<string>.Create('DesignIntf',
    'DesignEditors', 'ToolsAPI'));
  mAllRead := True;
  mIdeUsed := False;
  for mEntry in Source.Contains do
  begin
    if (mEntry.Path = '') or not ReadText(mEntry.Path, mText) then
    begin
      mAllRead := False;
      Continue;
    end;
    mUnitTokens := ActiveTokensOf(mText, Context.Source.Declared);
    if Enabled('design-requires') then
    begin
      mUsed := TPascalUses.UsedUnits(mUnitTokens);
      for mUnit in mDesignUnits do
      begin
        if IndexText(mUnit, mUsed) >= 0 then
        begin
          mIdeUsed := True;
          Report.Add(AKind.RunOnlyRange, cTexts[TPackageKindText.UsesIde].Fmt([Source.Name, mEntry.Name, mUnit]));
          Break;
        end;
      end;
    end;
    if Enabled('register') and DeclaresRegister(mUnitTokens) then
    begin
      Report.Add(AKind.RunOnlyRange, cTexts[TPackageKindText.RegisterInRuntime].Fmt([Source.Name, mEntry.Name]));
    end;
  end;
  if Enabled('design-requires') then
  begin
    CheckRequiresIde(mAllRead and not mIdeUsed, ATokens);
  end;
end;

procedure TPackageKindCheck.CheckRequiresIde(ACanRemove: Boolean; const ATokens: TArray<TPascalToken>);
var
  mPackages: TArray<string>;
  mText: string;
  mIndex: Integer;
  mFixes: TArray<TRuleFix>;
begin
  mPackages := TRuleOptions.Strings(Context.Options, 'packages', TArray<string>.Create('designide'));
  for mIndex := 0 to High(Source.Requires) do
  begin
    if IndexText(Source.Requires[mIndex].Name, mPackages) < 0 then
    begin
      Continue;
    end;
    mText := cTexts[TPackageKindText.RequiresIde].Fmt([Source.Name, Source.Requires[mIndex].Name]);
    mFixes := nil;
    if ACanRemove then
    begin
      mFixes := RemoveFix(mIndex, ATokens);
    end;
    if mFixes = nil then
    begin
      Report.Add(Source.Requires[mIndex].Range, mText);
    end
    else
    begin
      Report.Add(Source.Requires[mIndex].Range, mText, mFixes);
    end;
  end;
end;

procedure TPackageKindCheck.CheckRequiresDesignOnly;
var
  mEntry: TPackageEntry;
  mText, mCandidate: string;
  mCandidates: TArray<string>;
begin
  for mEntry in Source.Requires do
  begin
    mCandidates := TArray<string>.Create(mEntry.Name + '.dpk', '..\' + mEntry.Name + '\' + mEntry.Name + '.dpk');
    for mCandidate in mCandidates do
    begin
      if ReadText(mCandidate, mText) then
      begin
        if KindOf(ActiveTokensOf(mText, Context.Source.Declared)).DesignOnly then
        begin
          Report.Add(mEntry.Range, cTexts[TPackageKindText.RequiresDesignOnly].Fmt([Source.Name, mEntry.Name]));
        end;
        Break;
      end;
    end;
  end;
end;

{ TPackageKindMismatchRule }

function TPackageKindMismatchRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cPackageKindMismatchRuleId, TRuleSeverity.Warning,
    cTexts[TPackageKindText.Title].Text);
end;

procedure TPackageKindMismatchRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCheck: TPackageKindCheck;
  mTokens: TArray<TPascalToken>;
  mKind: TPackageKind;
begin
  if not Assigned(AContext.ReadFile) or not SameText(ExtractFileExt(AContext.FileName), '.dpk') then
  begin
    Exit;
  end;
  mCheck := Default(TPackageKindCheck);
  mCheck.Source := TPackageReader.Read(AContext.Text);
  if not mCheck.Source.IsPackage then
  begin
    Exit;
  end;
  mCheck.Context := AContext;
  mCheck.Report := AReport;
  mCheck.Cases := TRuleOptions.Strings(AContext.Options, 'cases', TArray<string>.Create('design-requires',
    'register', 'requires-designonly'));
  mTokens := TPascalUses.ActiveTokens(TPascalLexer.Tokenize(AContext.Text), AContext.InactiveRanges);
  mKind := KindOf(mTokens);
  if mKind.RunOnly and not mKind.DesignOnly then
  begin
    mCheck.CheckRuntime(mKind, mTokens);
  end;
  if not mKind.DesignOnly and mCheck.Enabled('requires-designonly') then
  begin
    mCheck.CheckRequiresDesignOnly;
  end;
end;

procedure RegisterPackageKindRules(ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TPackageKindMismatchRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.PackageKind', cTexts);

end.
