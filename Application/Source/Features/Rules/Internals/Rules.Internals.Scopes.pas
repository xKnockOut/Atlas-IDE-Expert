/// <summary>Reichweite der Prüfregeln für den Befund-Cache: welche Regeln projektweit lesen und deshalb neu
/// rechnen, sobald sich eine Datei des Projekts ändert.</summary>
/// <remarks>
/// Reichweite der Prüfregeln (#3957, Befund-Cache Teil 2). Der Befund-Cache übernimmt die Befunde einer Unit, solange
/// sie selbst, ihre Formulardatei und der sichtbare Teil ihrer uses-Hülle gleich sind. Das gilt nur für Regeln, die
/// nichts außerhalb davon lesen (unit-lokal). Projektweite Regeln lesen andere Units (Verwender, Nachfahren,
/// Verwendungen im Index, Namen in allen Units), weitere Dateien oder Ordner oder projektweite Dienste des Kontexts;
/// sie rechnen neu, sobald sich irgendeine Datei des Projekts geändert hat. Gespeicherte Abfragen (query:&lt;name&gt;)
/// lesen den ganzen Index und gelten immer als projektweit.
///
/// Von den projektweiten Regeln lesen nur wenige, was in den Rümpfen anderer Units steht (Verwendungen im Index, Texte
/// anderer Units): Reichweite Bodies. Den übrigen (Declarations) genügt, was andere Units deklarieren (Symbole,
/// uses-Listen, Direktiven), was der Index aus Rümpfen ableitet und an der Deklaration führt (ob eine Routine ihren
/// Parameter freigibt), und Projekt-, Formular- und Include-Dateien; ihre Befunde bleiben gültig, wenn sich in anderen
/// Units sonst nur Rümpfe ändern (Teil 4).
///
/// Das Kennzeichen steht hier statt im Regelkatalog, weil die Katalogdaten gesondert gepflegt werden. Eine Regel, die
/// hier fehlt, gilt als unit-lokal; Rules.Internals.Scopes.Tests belegt das für jede eingebaute Regel mit einem Wächter über
/// ihren Quelltext und den ihrer Hilfs-Units (bewusst grob: lieber zu viel als zu wenig).</remarks>
unit Rules.Internals.Scopes;

interface

uses
  Atlas.Common.Findings.Contract,
  Atlas.Common.Checks.Contract,
  Rules.Contract;

type
  TRuleScopes = record
  public
    /// <summary>Kennungen (klein) der projektweiten eingebauten Regeln, sortiert.</summary>
    class function ProjectIds: TArray<string>; static;
    /// <summary>True, wenn die Regel ARuleId projektweit liest (Groß-/Kleinschreibung egal).</summary>
    class function IsProject(const ARuleId: string): Boolean; static;
    /// <summary>Kennungen (klein) der eingebauten Regeln mit der Reichweite Bodies, sortiert.</summary>
    class function BodyIds: TArray<string>; static;
    /// <summary>Reichweite der Regel ARuleId (Groß-/Kleinschreibung egal).</summary>
    class function ReachOf(const ARuleId: string): TRuleReach; static;
    /// <summary>Ab welcher Reichweite Regeln beim Treffer AHit im Befund-Cache neu rechnen; Hull (alle) bei None.
    /// </summary>
    class function ReachAt(AHit: TFindingsCacheHit): TRuleReach; static;
    /// <summary>Die Regeln aus ARules ab der Reichweite AReach, dazu die, die neue Namen vorgeben (IRuleNewNames):
    /// Korrekturen tragen so dieselben Namen wie in der Prüfung mit allen Regeln. Ebenso die, vor denen eine von ihnen
    /// zurücktritt (IRuleYields), sonst stünde neben deren Befund ein zweiter. Befunde danach mit FindingsFrom
    /// auswählen.</summary>
    class function RulesFrom(AReach: TRuleReach; const ARules: TArray<IRule>): TArray<IRule>; static;
    /// <summary>Die Befunde aus AFindings, deren Regel mindestens die Reichweite AReach hat, dazu jede gescheiterte
    /// Regel (rule-failed): Ihr Ergebnis fehlt, der Aufrufer darf den Lauf nicht für vollständig halten.</summary>
    class function FindingsFrom(AReach: TRuleReach; const AFindings: TArray<TRuleFinding>): TArray<TRuleFinding>;
      static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils;

const
  /// <summary>Präfix der gespeicherten Abfragen als Regeln (TSavedQueryRule).</summary>
  cQueryPrefix = 'query:';
  cProjectIds: array[0..244] of string = (
    'abstract-class-instantiated', 'abstract-declaration-invalid', 'application-startup-order',
    'architecture-contract-content', 'architecture-feature-cycle', 'architecture-role-import',
    'argument-count-mismatch', 'assert-side-effect', 'assign-to-property-member', 'attribute-usage-invalid',
    'bidi-control', 'blocking-call-in-main-thread', 'case-missing-enum-value', 'catch-all-without-raise',
    'char-to-pchar', 'class-constant-unqualified', 'class-reference-nonvirtual-constructor', 'comparison-as-statement',
    'compiler-directive-invalid', 'compiler-hints', 'component-create-without-override', 'component-default-mismatch',
    'component-fixed-pixels', 'component-hardcoded-color', 'component-interface-dangling',
    'component-known-vulnerability', 'component-missing-free-notification', 'component-missing-inherited',
    'component-palette-icon', 'component-setter-without-invalidate', 'condition-not-boolean', 'confusable-identifier',
    'constant-expression-error', 'constructor-on-instance', 'container-items-not-freed', 'control-char',
    'control-fixed-bounds', 'control-without-parent', 'create-result-discarded', 'create-to-const-interface-param',
    'create-without-assignment', 'created-result-not-freed', 'createprocess-readonly-commandline',
    'dataset-edit-without-post', 'dataset-loop-without-next', 'declared-not-implemented', 'default-parameter',
    'default-parameter-invalid', 'default-property-invalid', 'delimited-text-without-strict', 'deprecated-symbol',
    'destroy-called-directly', 'destroy-without-override', 'dfm-circular-datasource', 'dfm-control-field-type-mismatch',
    'dfm-duplicate-binding', 'dfm-master-without-fields', 'dfm-property', 'dfm-reference-unit-missing',
    'dfm-required-field-without-control', 'dictionary-get-without-check', 'dll-export-unsafe',
    'dunitx-fixture-not-registered', 'dunitx-istrue-equality', 'dunitx-leak-monitor', 'dunitx-swapped-expected',
    'dunitx-test-without-assert', 'dunitx-willraise-any', 'duplicate-case-label', 'duplicate-declaration',
    'duplicate-routine-body', 'dynamic-array-misuse', 'empty-statement', 'enum-hides-keyword',
    'equals-without-gethashcode', 'event-call-without-assigned', 'except-handler-order', 'exception-freed',
    'exception-in-destructor', 'exception-not-raised', 'exports-invalid', 'field-lock-inconsistent', 'field-not-freed',
    'file-encoding-unsupported', 'first-char-address', 'float-equality', 'for-high-to-low', 'for-in-not-enumerable',
    'forbidden-symbol', 'forbidden-uses', 'foreign-form-control-access', 'form-access-before-create',
    'form-autocreate-and-manual', 'form-field-type-mismatch', 'form-field-without-object', 'form-object-without-field',
    'form-resource-missing', 'format-without-settings', 'generic-constraint-violated', 'generic-declaration-invalid',
    'generic-exception-raised', 'generic-inference-failed', 'getter-side-effect', 'global-formatsettings-modified',
    'hides-virtual', 'hresult-integer-mix', 'ifthen-side-effect', 'implemented-not-declared', 'implicit-package-import',
    'implicit-variants-unit', 'inaccessible-member', 'inherited-abstract-call', 'inherited-constructor-after-try',
    'inherited-form-handler-without-inherited', 'inherited-order', 'inherited-without-ancestor',
    'inherited-wrong-method', 'initialization-not-finalized', 'inline-not-expanded', 'inline-reference-type',
    'int32-mul-overflow', 'interface-cycle-without-weak', 'interface-not-implemented', 'interface-object-mixed',
    'invisible-char', 'legacy-stack-queue', 'legacy-tlist', 'license-not-allowed', 'license-review',
    'local-object-not-freed', 'local-routine-as-callback', 'lock-without-finally', 'loop-invariant-call',
    'managed-param-without-const', 'managed-type-raw-memory', 'member-hides-ancestor', 'member-hides-unit-symbol',
    'memory-manager-not-first', 'message-handler-without-inherited', 'method-reference-called',
    'metric-inheritance-depth', 'missing-begin-update', 'missing-inherited', 'modal-in-ide-callback',
    'multiple-create-in-try', 'naming-prefix', 'narrowing-assignment', 'noreturn-returns',
    'operator-declaration-invalid', 'ota-entry-without-guard', 'out-param-read', 'overload-directive-missing',
    'overload-resolution', 'override-case-mismatch', 'override-only-inherited', 'override-target-missing',
    'owned-field-free-unclear', 'owned-item-freed', 'package-kind-mismatch', 'pair-without-finally',
    'parallel-for-shared-write', 'pchar-of-temporary', 'possibly-uninitialized', 'processmessages-in-loop',
    'project-define-scope', 'project-files-out-of-sync', 'project-form-comment', 'project-output-shared',
    'project-source-layout', 'project-unit-not-listed', 'project-unit-orphan', 'property-accessor-invalid',
    'property-redeclaration-invalid', 'published-type-invalid', 'queue-nil-in-package', 'queue-without-remove',
    'random-without-randomize', 'raw-memory-leak', 'readonly-property-assigned', 'register-does-work',
    'release-build-events', 'release-config-debug', 'reraise-exception-object', 'reraise-outside-handler',
    'result-not-set', 'sbom-component-incomplete', 'search-path-invalid', 'self-as-interface-in-constructor',
    'self-assignment', 'self-free-in-event-handler', 'sender-cast-mismatch', 'setlength-in-loop', 'shadowed-name',
    'signature-mismatch', 'signed-unsigned-mix', 'sizeof-pointer', 'sleep-polling-loop', 'stream-read-at-end',
    'stream-wrapper-owns-nothing', 'string-concat-in-loop', 'string-length-limit', 'stringlist-objects-leak',
    'stringlist-unsorted', 'text-after-final-end', 'thread-execute-without-except', 'thread-loop-without-terminated',
    'thread-resume-suspend', 'thread-unsafe-increment', 'thread-vcl-access', 'threadvar-managed',
    'transaction-without-rollback', 'type-kind-required', 'type-restriction-violated', 'type-too-large',
    'typed-constant-modified', 'typeinfo-invalid', 'ui-call-in-console-or-service', 'unchecked-conversion',
    'unchecked-enum-cast', 'undefined-conditional', 'unit-name-conflict', 'unit-name-mismatch', 'unit-without-test',
    'unreachable-code', 'unresolved-attribute', 'unresolved-type', 'untyped-pointer-refcount', 'unused-assignment',
    'unused-declaration', 'unused-local', 'unused-parameter', 'unused-private-member', 'unused-public-member',
    'unused-unit', 'unused-uses', 'uses-cycle', 'uses-only-in-implementation', 'uses-unit-not-found',
    'variant-record-managed-field', 'virtual-call-in-constructor', 'virtual-instead-of-override', 'windows-hook-unsafe',
    'writeln-in-gui-app', 'xmldoc-inheritdoc', 'xmldoc-mismatch');

  /// <summary>Projektweite Regeln, die fremde Rümpfe lesen; Rules.Internals.Scopes.Tests belegt für alle übrigen, dass sie es
  /// nicht tun.</summary>
  cBodyIds: array[0..24] of string = (
    'blocking-call-in-main-thread', 'catch-all-without-raise', 'dfm-property', 'dunitx-fixture-not-registered',
    'dunitx-leak-monitor', 'dunitx-test-without-assert', 'dunitx-willraise-any', 'duplicate-routine-body',
    'field-not-freed', 'generic-declaration-invalid', 'initialization-not-finalized', 'legacy-stack-queue',
    'legacy-tlist', 'managed-param-without-const', 'modal-in-ide-callback', 'owned-field-free-unclear',
    'processmessages-in-loop', 'queue-nil-in-package', 'queue-without-remove', 'random-without-randomize',
    'thread-execute-without-except', 'unit-without-test', 'unused-public-member', 'virtual-call-in-constructor',
    'xmldoc-inheritdoc');

/// <summary>AIds als dynamisches Array.</summary>
function ToArray(const AIds: array of string): TArray<string>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(AIds));
  for mIndex := 0 to High(AIds) do
  begin
    Result[mIndex] := AIds[mIndex];
  end;
end;

class function TRuleScopes.ProjectIds: TArray<string>;
begin
  Result := ToArray(cProjectIds);
end;

class function TRuleScopes.BodyIds: TArray<string>;
begin
  Result := ToArray(cBodyIds);
end;

class function TRuleScopes.IsProject(const ARuleId: string): Boolean;
begin
  Result := ReachOf(ARuleId) <> TRuleReach.Hull;
end;

class function TRuleScopes.ReachOf(const ARuleId: string): TRuleReach;
var
  mId: string;
begin
  mId := LowerCase(ARuleId);
  if StartsStr(cQueryPrefix, mId) or (IndexStr(mId, cBodyIds) >= 0) then
  begin
    Exit(TRuleReach.Bodies);
  end;
  Result := TRuleReach.Hull;
  if IndexStr(mId, cProjectIds) >= 0 then
  begin
    Result := TRuleReach.Declarations;
  end;
end;

class function TRuleScopes.ReachAt(AHit: TFindingsCacheHit): TRuleReach;
begin
  case AHit of
    TFindingsCacheHit.BodiesOnly:
      Result := TRuleReach.Bodies;
    TFindingsCacheHit.UnitOnly:
      Result := TRuleReach.Declarations;
  else
    Result := TRuleReach.Hull;
  end;
end;

/// <summary>Kennungen der Regeln, vor denen die Regeln aus ARules ab der Reichweite AReach zurücktreten.</summary>
function CoveringIds(AReach: TRuleReach; const ARules: TArray<IRule>): TArray<string>;
var
  mRule: IRule;
  mYields: IRuleYields;
begin
  Result := nil;
  for mRule in ARules do
  begin
    if Supports(mRule, IRuleYields, mYields) and (TRuleScopes.ReachOf(mRule.Descriptor.Id) >= AReach) then
    begin
      Result := Result + [mYields.YieldsTo];
    end;
  end;
end;

class function TRuleScopes.RulesFrom(AReach: TRuleReach; const ARules: TArray<IRule>): TArray<IRule>;
var
  mRule: IRule;
  mNames: IRuleNewNames;
  mCovering: TArray<string>;
begin
  Result := nil;
  mCovering := CoveringIds(AReach, ARules);
  for mRule in ARules do
  begin
    if (ReachOf(mRule.Descriptor.Id) >= AReach) or Supports(mRule, IRuleNewNames, mNames) or
      MatchText(mRule.Descriptor.Id, mCovering) then
    begin
      Result := Result + [mRule];
    end;
  end;
end;

class function TRuleScopes.FindingsFrom(AReach: TRuleReach; const AFindings: TArray<TRuleFinding>):
  TArray<TRuleFinding>;
var
  mFinding: TRuleFinding;
begin
  Result := nil;
  for mFinding in AFindings do
  begin
    if (ReachOf(mFinding.RuleId) >= AReach) or SameText(mFinding.RuleId, cRuleFailedRuleId) then
    begin
      Result := Result + [mFinding];
    end;
  end;
end;

end.
