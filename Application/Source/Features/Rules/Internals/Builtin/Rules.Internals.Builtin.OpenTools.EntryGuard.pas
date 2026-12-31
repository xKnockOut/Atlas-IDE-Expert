/// <summary>Regel ota-entry-without-guard: Methode, die die IDE aufruft, lässt eine Ausnahme in die IDE
/// durch.</summary>
/// <remarks>
/// Prüfregel ota-entry-without-guard (Teil von Rules.Internals.Builtin.OpenTools, dort registriert): Eine
/// Methode, die die IDE aufruft, kann eine Ausnahme in die IDE durchlassen. Die IDE zeigt sie als Fehlermeldung,
/// im schlimmsten Fall bricht sie Speichern oder Laden ab.
///
/// Einstiegspunkte sind
///   - die public- und published-Methoden einer Klasse, die (auch über Vorfahren) ein Interface aus der Option
///     "interfaces" implementiert (Vorgabe IOTA*Notifier*, INTA*Notifier*, IOTA*Wizard*, IOTAKeyboardBinding …),
///   - Methoden, die eine solche Klasse an AddKeyBinding bzw. AddMenuCommand übergibt (gebundene Tasten),
///   - in Units eines Packages, die Einträge in Menüs der IDE hängen (HooksIdeMenu), Methoden, die als OnClick bzw.
///     OnExecute eines TMenuItem oder TAction zugewiesen werden, das die Routine anlegt oder nennt.
///
/// Gemeldet wird ein Rumpf, der werfen kann (Aufruf, raise, Umwandlung mit as), außerhalb eines try … except, das
/// alle Ausnahmen fängt, und außerhalb einer Schutzroutine aus "guards". Nicht als Wurf zählen eingebaute und
/// reine RTL-Routinen, Typumwandlungen, inherited, anonyme Methoden (laufen später) und Aufrufe von Routinen der
/// Unit, deren Rumpf selbst nicht werfen kann. Rümpfe, die nur Werte zuweisen (Felder, Result), bleiben still.
/// Die Bewertung "kann werfen" und die Korrekturen stehen in Rules.Internals.Builtin.OpenTools.ThrowRisk (gemeinsam mit
/// windows-hook-unsafe).
/// </remarks>
unit Rules.Internals.Builtin.OpenTools.EntryGuard;

interface

uses
  Rules.Contract;

type
  TOtaEntryWithoutGuardRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Internals.Derived,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Semantics.Ancestry,
  Rules.Internals.Builtin.Concurrency.Syntax,
  Rules.Internals.Builtin.Flow.Shared,
  Rules.Internals.Builtin.Unused.Shared,
  Rules.Internals.Builtin.OpenTools.ThrowRisk,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Names,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Projects.Contract.Group,
  Rules.Internals.Trees,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen.</summary>
  TEntryGuardText = (Title, EscapesCall, EscapesRaise, EscapesAs);

const
  cTexts: array[TEntryGuardText] of TAtlasText = (
    (De: 'Einstiegspunkt der IDE lässt Ausnahmen durch'; En: 'IDE entry point lets exceptions through'),
    (De: 'Die IDE ruft %0:s auf; eine Ausnahme aus %1:s erreicht die IDE. Den Rumpf in try … except legen oder ' +
      'über eine Schutzroutine laufen lassen.';
     En: 'The IDE calls %0:s; an exception from %1:s reaches the IDE. Put the body into try … except or run it ' +
      'through a guard routine.'),
    (De: 'Die IDE ruft %0:s auf; raise erreicht die IDE. Den Rumpf in try … except legen oder über eine ' +
      'Schutzroutine laufen lassen.';
     En: 'The IDE calls %0:s; raise reaches the IDE. Put the body into try … except or run it through a guard ' +
      'routine.'),
    (De: 'Die IDE ruft %0:s auf; eine fehlschlagende Umwandlung mit as erreicht die IDE. Den Rumpf in try … except ' +
      'legen oder über eine Schutzroutine laufen lassen.';
     En: 'The IDE calls %0:s; a failing cast with as reaches the IDE. Put the body into try … except or run it ' +
      'through a guard routine.'));

{$SCOPEDENUMS OFF}

const
  cBindings: array[0..1] of string = ('AddKeyBinding', 'AddMenuCommand');
  cMenuEvents: array[0..1] of string = ('OnClick', 'OnExecute');
  cMenuClasses: array[0..1] of string = ('TMenuItem', 'TAction');
  /// <summary>Namen, über die eine Unit Menüeinträge in die IDE hängt (Hauptmenü über INTAServices, Editor- und
  /// Projektmenü). MainMenu und TMainMenu allein zählen nicht: Jede VCL-Anwendung hat ein Hauptmenü, auch ein
  /// Laufzeit-Package, das es baut (BuildMainMenu(AMenu: TMainMenu)).</summary>
  cIdeMenuHooks: array[0..4] of string = ('INTAServices', 'AddActionMenu', 'GetEditorLocalMenu', 'EditorLocalMenu',
    'IOTAProjectManagerMenu');

/// <summary>Vorgabe der Option interfaces.</summary>
function DefaultInterfaces: TArray<string>;
begin
  Result := TArray<string>.Create('IOTA*Notifier*', 'INTA*Notifier*', 'IOTA*Wizard*', 'IOTAKeyboardBinding',
    'INTACustomDrawMessage', 'IOTALocalMenu', 'IOTAProjectManagerMenu');
end;

type
  /// <summary>Ein Lauf der Regel über eine Unit.</summary>
  TEntryGuardScan = class
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FAncestry: TAncestry;
    FRoutines: TArray<TSyntaxNode>;
    FInterfaces: TArray<string>;
    /// <summary>Einstiegspunkte als Klasse.Methode.</summary>
    FEntries: TArray<string>;
    FRiskScan: TThrowRiskScan;
    function TargetText(ATarget: TSyntaxNode): string;
    function ClassSymbol(const AClass: string; out AType: TSymbolLocation): Boolean;
    function ImplementsEntryInterface(const AClass: string): Boolean;
    function PublicMethods(const AClass: string): TArray<string>;
    procedure AddBindings(ARoutine: TSyntaxNode);
    procedure AddMenuHandlers(ARoutine: TSyntaxNode);
    function HooksIdeMenu: Boolean;
    procedure CollectEntries;
    procedure CheckEntry(ARoutine: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    destructor Destroy; override;
    procedure Run;
  end;

{ TEntryGuardScan }

constructor TEntryGuardScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
  FRoutines := TRuleDerived.Routines(TRuleDerived.Open(FContext), FContext);
  FAncestry := TAncestry.Create(FContext.Index, TRuleDerived.UnitIndex(TRuleDerived.Open(FContext), FContext));
  FInterfaces := TRuleOptions.Strings(FContext.Options, 'interfaces', DefaultInterfaces);
  FRiskScan := TThrowRiskScan.Create(FContext, FRoutines, FAncestry, TRuleOptions.Strings(FContext.Options, 'guards',
    []), nil);
end;

destructor TEntryGuardScan.Destroy;
begin
  FRiskScan.Free;
  FAncestry.Free;
  FRoutines := nil;
  FInterfaces := nil;
  FEntries := nil;
  inherited;
end;

function TEntryGuardScan.TargetText(ATarget: TSyntaxNode): string;
begin
  Result := StringReplace(SourceText(FContext.Text, ATarget), ' ', '', [rfReplaceAll]);
end;

// Klasse AClass dieser Unit, auch eingebettet (TAußen.TInnen).
function TEntryGuardScan.ClassSymbol(const AClass: string; out AType: TSymbolLocation): Boolean;
begin
  if Pos('.', AClass) > 0 then
  begin
    Result := FAncestry.FindNestedType(ClassPart(AClass), MethodPart(AClass), AType);
  end
  else
  begin
    Result := FAncestry.FindClass(AClass, AType);
  end;
end;

function TEntryGuardScan.ImplementsEntryInterface(const AClass: string): Boolean;
var
  mType, mStep: TSymbolLocation;
  mChain: TArray<TSymbolLocation>;
  mComplete, mMissing: Boolean;
  mAncestor, mPattern: string;
begin
  Result := False;
  if not ClassSymbol(AClass, mType) then
  begin
    Exit;
  end;
  mChain := TArray<TSymbolLocation>.Create(mType) + FAncestry.Ancestors(mType, mComplete, mMissing);
  for mStep in mChain do
  begin
    for mAncestor in mStep.Symbol.Ancestors do
    begin
      for mPattern in FInterfaces do
      begin
        if MatchesWildcard(TTextNames.BareTypeName(mAncestor), mPattern) then
        begin
          Exit(True);
        end;
      end;
    end;
  end;
end;

// Nur die Deklarationen in der Klasse zählen: Die Symbole der Methodenrümpfe tragen keine Sichtbarkeit.
function TEntryGuardScan.PublicMethods(const AClass: string): TArray<string>;
var
  mType: TSymbolLocation;
  mSymbol: TIndexSymbol;
begin
  Result := nil;
  if not ClassSymbol(AClass, mType) then
  begin
    Exit;
  end;
  for mSymbol in FAncestry.Local.Symbols do
  begin
    if (mSymbol.Kind = TIndexSymbolKind.Method) and SameText(mSymbol.Container, ShortName(AClass)) and
      (mSymbol.Visibility in [TIndexVisibility.Public, TIndexVisibility.Published]) and
      mType.Symbol.Range.Contains(mSymbol.SelectionRange.StartPos) and not SameText(mSymbol.Name, 'Destroy') then
    begin
      Result := Result + [AClass + '.' + mSymbol.Name];
    end;
  end;
end;

// Methoden der eigenen Klasse, die ARoutine an AddKeyBinding bzw. AddMenuCommand übergibt.
procedure TEntryGuardScan.AddBindings(ARoutine: TSyntaxNode);
var
  mClass: string;
  mFound: TArray<string>;
  mName: string;
begin
  mClass := ClassPart(ARoutine.Name);
  mFound := nil;
  ARoutine.Walk(
    function(ANode: TSyntaxNode): Boolean
    var
      mIndex: Integer;
    begin
      Result := True;
      if (ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount > 1) and
        MatchText(ShortName(TargetText(ANode[0])), cBindings) then
      begin
        for mIndex := 1 to ANode.ChildCount - 1 do
        begin
          if ANode[mIndex].Kind = TSyntaxKind.Identifier then
          begin
            mFound := mFound + [mClass + '.' + ANode[mIndex].Name];
          end;
        end;
      end;
    end);
  for mName in mFound do
  begin
    if not MatchText(mName, FEntries) then
    begin
      FEntries := FEntries + [mName];
    end;
  end;
end;

// In Packages: Methoden, die ARoutine einem OnClick/OnExecute zuweist, wenn sie TMenuItem oder TAction nennt.
procedure TEntryGuardScan.AddMenuHandlers(ARoutine: TSyntaxNode);
var
  mClass: string;
  mNamesMenu: Boolean;
  mFound: TArray<string>;
  mName: string;
begin
  mClass := ClassPart(ARoutine.Name);
  mNamesMenu := ARoutine.Search(
    function(ANode: TSyntaxNode): TSyntaxSearchStep
    begin
      Result := TSyntaxSearchStep.Descend;
      if (ANode.Kind in [TSyntaxKind.Identifier, TSyntaxKind.TypeReference]) and
        MatchText(ShortName(ANode.Name), cMenuClasses) then
      begin
        Result := TSyntaxSearchStep.Found;
      end;
    end) <> nil;
  if not mNamesMenu then
  begin
    Exit;
  end;
  mFound := nil;
  ARoutine.Walk(
    function(ANode: TSyntaxNode): Boolean
    var
      mValue: string;
    begin
      Result := True;
      if (ANode.Kind = TSyntaxKind.AssignStatement) and (ANode.ChildCount = 2) and
        (ANode[0].Kind = TSyntaxKind.MemberAccess) and MatchText(ANode[0].Name, cMenuEvents) then
      begin
        mValue := VariableName(ANode[1]);
        if mValue <> '' then
        begin
          mFound := mFound + [mValue];
        end;
      end;
    end);
  for mName in mFound do
  begin
    if (mClass <> '') and not MatchText(mClass + '.' + mName, FEntries) then
    begin
      FEntries := FEntries + [mClass + '.' + mName];
    end;
  end;
end;

// Hängt die Unit Menüeinträge in die IDE? Handler eigener Kontextmenüs fängt die Anwendung wie gewohnt.
function TEntryGuardScan.HooksIdeMenu: Boolean;
var
  mRoutine: TSyntaxNode;
begin
  for mRoutine in FRoutines do
  begin
    if mRoutine.Search(
      function(ANode: TSyntaxNode): TSyntaxSearchStep
      begin
        Result := TSyntaxSearchStep.Descend;
        if (ANode.Kind in [TSyntaxKind.Identifier, TSyntaxKind.TypeReference, TSyntaxKind.MemberAccess]) and
          MatchText(ShortName(ANode.Name), cIdeMenuHooks) then
        begin
          Result := TSyntaxSearchStep.Found;
        end;
      end) <> nil then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

procedure TEntryGuardScan.CollectEntries;
var
  mRoutine: TSyntaxNode;
  mClass, mName: string;
  mClasses: TArray<string>;
  mPackage: Boolean;
begin
  FEntries := nil;
  mClasses := nil;
  mPackage := (FContext.Application = TApplicationKind.Package) and HooksIdeMenu;
  for mRoutine in FRoutines do
  begin
    mClass := ClassPart(mRoutine.Name);
    if mClass = '' then
    begin
      Continue;
    end;
    if not MatchText(mClass, mClasses) then
    begin
      mClasses := mClasses + [mClass];
      if ImplementsEntryInterface(mClass) then
      begin
        for mName in PublicMethods(mClass) do
        begin
          FEntries := FEntries + [mName];
        end;
      end;
    end;
    if MatchText(mRoutine.Name, FEntries) then
    begin
      AddBindings(mRoutine);
    end;
    if mPackage then
    begin
      AddMenuHandlers(mRoutine);
    end;
  end;
end;

procedure TEntryGuardScan.CheckEntry(ARoutine: TSyntaxNode);
var
  mRange: TTextRange;
  mName: string;
  mFixes: TArray<TRuleFix>;
begin
  if FRiskScan.Escaping(ARoutine) = nil then
  begin
    Exit;
  end;
  mName := MethodPart(ARoutine.Name);
  mRange := HeaderNameRange(FContext, ARoutine);
  mFixes := FRiskScan.Fixes(ARoutine);
  case FRiskScan.Risk of
    TThrowRisk.Raising:
      FReport.Add(mRange, cTexts[TEntryGuardText.EscapesRaise].Fmt([mName]), TRuleConfidence.High, mFixes);
    TThrowRisk.AsCast:
      FReport.Add(mRange, cTexts[TEntryGuardText.EscapesAs].Fmt([mName]), TRuleConfidence.High, mFixes);
  else
    FReport.Add(mRange, cTexts[TEntryGuardText.EscapesCall].Fmt([mName, FRiskScan.RiskText]), TRuleConfidence.High,
      mFixes);
  end;
end;

procedure TEntryGuardScan.Run;
var
  mRoutine: TSyntaxNode;
begin
  CollectEntries;
  if FEntries = nil then
  begin
    Exit;
  end;
  for mRoutine in FRoutines do
  begin
    if (mRoutine.Parent <> nil) and (mRoutine.Parent.Kind = TSyntaxKind.ImplementationSection) and
      MatchText(mRoutine.Name, FEntries) then
    begin
      CheckEntry(mRoutine);
    end;
  end;
end;

{ TOtaEntryWithoutGuardRule }

function TOtaEntryWithoutGuardRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('ota-entry-without-guard', TRuleSeverity.Warning,
    cTexts[TEntryGuardText.Title].Text);
end;

procedure TOtaEntryWithoutGuardRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TEntryGuardScan;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  mScan := TEntryGuardScan.Create(AContext, AReport);
  try
    mScan.Run;
  finally
    mScan.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.OpenTools.EntryGuard', cTexts);

end.
