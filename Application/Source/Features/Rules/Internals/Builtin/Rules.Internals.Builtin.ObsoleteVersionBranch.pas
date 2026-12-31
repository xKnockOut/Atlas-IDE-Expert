/// <summary>Regel obsolete-version-branch: Versionszweig, dessen Bedingung für alle unterstützten Delphi
/// feststeht.</summary>
/// <remarks>
/// Veraltete Versionszweige (obsolete-version-branch, #574): {$IF CompilerVersion &lt; 20}, {$IFDEF UNICODE} oder
/// {$IFDEF VER150}, deren Bedingung für alle unterstützten Delphi-Versionen denselben Wert hat. Unterstützt ist alles
/// ab
/// versions.minimum (sonst minDelphiVersion, sonst Delphi 12). Die Regel meldet die öffnende Direktive und bietet an,
/// den Zweig aufzulösen: Direktiven und der nie gewählte Teil verschwinden, der gewählte bleibt ohne Direktive stehen.
/// Die Rechnung (Compilerversionen, unbekannte Symbole mit beiden Werten) steht in TVersionBranches; die Übersicht über
/// alle Dateien des Projekts mit einer Vorschau je Datei liefert der Befehl atlas.server.obsoleteBranches.
/// </remarks>
unit Rules.Internals.Builtin.ObsoleteVersionBranch;

interface

uses
  Rules.Contract,
  Rules.Internals.Registry;

const
  cObsoleteVersionBranchRuleId = 'obsolete-version-branch';

type
  TObsoleteVersionBranchRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Meldet obsolete-version-branch in ARegistry an.</summary>
procedure RegisterObsoleteVersionBranchRules(ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Preprocessor,
  Atlas.Common.DelphiVersions.Supported,
  Atlas.Common.Pascal.VersionBranches,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TObsoleteVersionBranchText = (Title, NeverTrue, AlwaysTrue, Fix);

const
  cTexts: array[TObsoleteVersionBranchText] of TAtlasText = (
    (De: 'Veralteter Versionszweig'; En: 'Obsolete version branch'),
    (De: '%s ist für alle unterstützten Delphi-Versionen (ab %s) nie erfüllt; der Zweig ist veraltet.';
     En: '%s is never true for any supported Delphi version (from %s); the branch is obsolete.'),
    (De: '%s ist für alle unterstützten Delphi-Versionen (ab %s) erfüllt; die Bedingung ist veraltet.';
     En: '%s is true for every supported Delphi version (from %s); the condition is obsolete.'),
    (De: 'Veralteten Versionszweig auflösen'; En: 'Resolve obsolete version branch'));

{$SCOPEDENUMS OFF}

procedure ReportBranch(const AReport: IRuleReport; const ABranch: TObsoleteBranch; const AFrom: string);
var
  mText: TObsoleteVersionBranchText;
  mFixes: TArray<TRuleFix>;
begin
  if ABranch.Kept = 0 then
  begin
    mText := TObsoleteVersionBranchText.AlwaysTrue;
  end
  else
  begin
    mText := TObsoleteVersionBranchText.NeverTrue;
  end;
  mFixes := [TRuleFix.Create(cTexts[TObsoleteVersionBranchText.Fix].Text,
    [TTextEdit.Create(ABranch.Block, ABranch.Replacement)])];
  AReport.Add(ABranch.Opening, cTexts[mText].Fmt([ABranch.Directive, AFrom]), TRuleConfidence.High, mFixes);
end;

{ TObsoleteVersionBranchRule }

function TObsoleteVersionBranchRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cObsoleteVersionBranchRuleId, TRuleSeverity.Information,
    cTexts[TObsoleteVersionBranchText.Title].Text);
end;

procedure TObsoleteVersionBranchRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mMinimum: Double;
  mFrom: string;
  mBranch: TObsoleteBranch;
begin
  if not TPascalPreprocessor.HasConditionals(AContext.Text) then
  begin
    Exit;
  end;
  mMinimum := TSupportedVersions.CompilerVersionOf(AContext.SupportedMinimum);
  mFrom := TSupportedVersions.DisplayName(mMinimum);
  for mBranch in TVersionBranches.Find(AContext.Text, TSupportedVersions.Samples(mMinimum)) do
  begin
    // Ein Zweig in einem veralteten Zweig verschwindet mit dessen Auflösung.
    if not mBranch.Nested then
    begin
      ReportBranch(AReport, mBranch, mFrom);
    end;
  end;
end;

procedure RegisterObsoleteVersionBranchRules(ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TObsoleteVersionBranchRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.ObsoleteVersionBranch', cTexts);

end.
