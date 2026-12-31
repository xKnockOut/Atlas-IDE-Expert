/// <summary>Regel inactive-branch-syntax: Syntaxfehler in einem inaktiven Zweig der bedingten Übersetzung.</summary>
/// <remarks>
/// Syntaxfehler in inaktiven Zweigen (inactive-branch-syntax, #564): Code in Zweigen, die für die aktive
/// Konfiguration nicht gelten ({$IFDEF RELEASE} beim Arbeiten in Debug, {$IFDEF WIN32} unter Win64), sieht der
/// Compiler nie; Fehler darin fallen erst in der anderen Konfiguration auf. Die Regel liest die Datei unter Symbolen,
/// die solche Zweige einschalten (Atlas.Common.Pascal.InactiveSyntax), und meldet den ersten Syntaxfehler je Zweig
/// als Warnung mit dem Hinweis „nur aktiv in: Release“ bzw. „nur aktiv mit Symbol X“. Über Zweige verteilte
/// begin/end-Paare werden mit dem jeweils geltenden Gegenstück gelesen; was sich nicht auflösen lässt, bleibt still.
///
/// Option ignoreSymbols (Vorgabe NEVER, FPC): Zweige, deren Bedingung eines dieser Symbole nennt, werden nicht
/// geprüft. Zweige ohne Symbol ({$IF False}, {$IF CompilerVersion >= 30}) kann die Regel nicht einschalten.
/// </remarks>
unit Rules.Internals.Builtin.InactiveBranches;

interface

uses
  Rules.Contract,
  Rules.Internals.Registry;

const
  cInactiveBranchSyntaxRuleId = 'inactive-branch-syntax';

type
  TInactiveBranchSyntaxRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Meldet inactive-branch-syntax in ARegistry an.</summary>
procedure RegisterInactiveBranchRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.InactiveSyntax,
  Atlas.Common.Pascal.Preprocessor;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TInactiveBranchText = (Title, Found, ScopeIn, ScopeWith, ScopeWithout);

const
  cTexts: array[TInactiveBranchText] of TAtlasText = (
    (De: 'Syntaxfehler in einem inaktiven Zweig'; En: 'Syntax error in an inactive branch'),
    (De: 'Syntaxfehler im inaktiven Zweig: %s (%s)'; En: 'Syntax error in the inactive branch: %s (%s)'),
    (De: 'nur aktiv in: %s'; En: 'only active in: %s'),
    (De: 'nur aktiv mit Symbol %s'; En: 'only active with symbol %s'),
    (De: 'nur aktiv ohne Symbol %s'; En: 'only active without symbol %s'));

{$SCOPEDENUMS OFF}

const
  /// <summary>Symbole, die eine Konfiguration oder Plattform benennen, und ihre Anzeigenamen.</summary>
  cScopeSymbols: array[0..9] of string = ('RELEASE', 'DEBUG', 'WIN32', 'WIN64', 'MSWINDOWS', 'MACOS', 'LINUX',
    'ANDROID', 'IOS', 'POSIX');
  cScopeNames: array[0..9] of string = ('Release', 'Debug', 'Win32', 'Win64', 'Windows', 'macOS', 'Linux',
    'Android', 'iOS', 'POSIX');

/// <summary>Der Anzeigename der Konfiguration oder Plattform, die ASymbol benennt; '' bei anderen Symbolen.</summary>
function ScopeName(const ASymbol: string): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := Low(cScopeSymbols) to High(cScopeSymbols) do
  begin
    if SameText(cScopeSymbols[mIndex], ASymbol) then
    begin
      Result := cScopeNames[mIndex];
    end;
  end;
end;

/// <summary>AMessage ohne den Schlusspunkt, damit der Hinweis dahinter nicht nach einem Punkt in Klammern steht.
/// </summary>
function WithoutPeriod(const AMessage: string): string;
begin
  Result := AMessage;
  while (Result <> '') and (Result[Length(Result)] = '.') do
  begin
    SetLength(Result, Length(Result) - 1);
  end;
end;

/// <summary>Hinweis, wann der Zweig gilt: „nur aktiv in: Release“, „nur aktiv mit Symbol X“ oder „ohne Symbol X“.
/// </summary>
function ScopeText(const AIssue: TInactiveSyntaxIssue): string;
begin
  if AIssue.Without then
  begin
    Result := cTexts[TInactiveBranchText.ScopeWithout].Fmt([AIssue.Symbol]);
  end
  else if ScopeName(AIssue.Symbol) <> '' then
  begin
    Result := cTexts[TInactiveBranchText.ScopeIn].Fmt([ScopeName(AIssue.Symbol)]);
  end
  else
  begin
    Result := cTexts[TInactiveBranchText.ScopeWith].Fmt([AIssue.Symbol]);
  end;
end;

{ TInactiveBranchSyntaxRule }

function TInactiveBranchSyntaxRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cInactiveBranchSyntaxRuleId, TRuleSeverity.Warning,
    cTexts[TInactiveBranchText.Title].Text);
end;

procedure TInactiveBranchSyntaxRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mIssue: TInactiveSyntaxIssue;
  mIgnore: TArray<string>;
begin
  mIgnore := TRuleOptions.Strings(AContext.Options, 'ignoreSymbols', TArray<string>.Create('NEVER', 'FPC'));
  for mIssue in TInactiveBranchSyntax.Find(AContext.Text, TPascalPreprocessor.SourceOptions(AContext.Source),
    mIgnore) do
  begin
    AReport.Add(mIssue.Range, cTexts[TInactiveBranchText.Found].Fmt([WithoutPeriod(mIssue.Message),
      ScopeText(mIssue)]));
  end;
end;

procedure RegisterInactiveBranchRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TInactiveBranchSyntaxRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.InactiveBranches', cTexts);

end.
