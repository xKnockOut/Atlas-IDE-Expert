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
/// Das Kennzeichen steht hier statt im Regelkatalog, weil die Katalogdaten gesondert gepflegt werden. Eine Regel, die
/// hier fehlt, gilt als unit-lokal; Rules.Scopes.Tests belegt das für jede eingebaute Regel mit einem Wächter über
/// ihren Quelltext und den ihrer Hilfs-Units (bewusst grob: lieber zu viel als zu wenig).</remarks>
unit Rules.Scopes;

interface

type
  TRuleScopes = record
  public
    /// <summary>Kennungen (klein) der projektweiten eingebauten Regeln, sortiert.</summary>
    class function ProjectIds: TArray<string>; static;
    /// <summary>True, wenn die Regel ARuleId projektweit liest (Groß-/Kleinschreibung egal).</summary>
    class function IsProject(const ARuleId: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils;

const
  /// <summary>Präfix der gespeicherten Abfragen als Regeln (TSavedQueryRule).</summary>
  cQueryPrefix = 'query:';
  cProjectIds: array[0..200] of string = (
    'application-startup-order', 'architecture-contract-content', 'architecture-feature-cycle',
    'architecture-role-import', 'argument-count-mismatch', 'assert-side-effect', 'assign-to-property-member',
    'attribute-usage-invalid', 'bidi-control', 'blocking-call-in-main-thread', 'case-missing-enum-value',
    'catch-all-without-raise', 'char-to-pchar', 'class-constant-unqualified',
    'class-reference-nonvirtual-constructor', 'comparison-as-statement', 'compiler-directive-invalid',
    'compiler-hints', 'component-create-without-override', 'component-default-mismatch', 'component-fixed-pixels',
    'component-hardcoded-color', 'component-known-vulnerability', 'component-missing-free-notification',
    'component-missing-inherited', 'component-palette-icon', 'component-setter-without-invalidate',
    'condition-not-boolean', 'confusable-identifier',
    'constant-expression-error', 'constructor-on-instance', 'control-char', 'control-fixed-bounds',
    'create-without-assignment', 'createprocess-readonly-commandline', 'dataset-edit-without-post',
    'dataset-loop-without-next', 'declared-not-implemented', 'default-parameter-invalid', 'deprecated-symbol',
    'destroy-called-directly', 'destroy-without-override', 'dfm-circular-datasource',
    'dfm-control-field-type-mismatch', 'dfm-duplicate-binding', 'dfm-master-without-fields', 'dfm-property',
    'dfm-reference-unit-missing', 'dfm-required-field-without-control', 'dll-export-unsafe',
    'dunitx-fixture-not-registered', 'dunitx-istrue-equality', 'dunitx-leak-monitor', 'dunitx-swapped-expected',
    'dunitx-test-without-assert', 'dunitx-willraise-any', 'duplicate-case-label', 'duplicate-routine-body',
    'dynamic-array-misuse', 'empty-statement', 'enum-hides-keyword', 'equals-without-gethashcode',
    'event-call-without-assigned', 'except-handler-order', 'exception-freed', 'exception-in-destructor',
    'exception-not-raised', 'exports-invalid', 'field-not-freed', 'file-encoding-unsupported', 'first-char-address',
    'float-equality', 'for-high-to-low', 'for-in-not-enumerable', 'forbidden-symbol', 'forbidden-uses',
    'foreign-form-control-access', 'form-access-before-create', 'form-autocreate-and-manual',
    'form-field-type-mismatch', 'form-field-without-object', 'form-object-without-field', 'form-resource-missing',
    'format-without-settings', 'generic-constraint-violated', 'generic-declaration-invalid',
    'generic-exception-raised', 'generic-inference-failed', 'getter-side-effect', 'global-formatsettings-modified',
    'hides-virtual', 'hresult-integer-mix', 'ifthen-side-effect', 'implemented-not-declared',
    'implicit-variants-unit', 'inaccessible-member', 'inherited-constructor-after-try',
    'inherited-form-handler-without-inherited', 'inherited-order', 'inherited-without-ancestor',
    'inherited-wrong-method', 'initialization-not-finalized', 'inline-not-expanded', 'inline-reference-type',
    'int32-mul-overflow', 'interface-not-implemented', 'invisible-char', 'legacy-stack-queue', 'legacy-tlist',
    'license-not-allowed', 'license-review', 'local-routine-as-callback', 'lock-without-finally',
    'loop-invariant-call', 'managed-param-without-const', 'member-hides-unit-symbol', 'memory-manager-not-first',
    'message-handler-without-inherited', 'method-reference-called', 'missing-begin-update', 'missing-inherited',
    'modal-in-ide-callback',
    'naming-prefix', 'narrowing-assignment', 'noreturn-returns', 'operator-declaration-invalid',
    'ota-entry-without-guard', 'out-param-read', 'overload-directive-missing', 'overload-resolution',
    'override-case-mismatch', 'override-only-inherited', 'override-target-missing', 'owned-field-free-unclear',
    'owned-item-freed', 'package-kind-mismatch', 'pair-without-finally', 'possibly-uninitialized',
    'processmessages-in-loop', 'project-define-scope', 'project-files-out-of-sync', 'project-form-comment',
    'project-output-shared', 'project-source-layout', 'project-unit-not-listed', 'project-unit-orphan',
    'queue-nil-in-package', 'queue-without-remove', 'random-without-randomize', 'raw-memory-leak',
    'readonly-property-assigned', 'release-build-events', 'release-config-debug', 'reraise-exception-object',
    'reraise-outside-handler', 'result-not-set', 'sbom-component-incomplete', 'search-path-invalid',
    'self-as-interface-in-constructor', 'self-assignment', 'self-free-in-event-handler', 'setlength-in-loop',
    'shadowed-name', 'signature-mismatch', 'signed-unsigned-mix', 'sizeof-pointer', 'string-concat-in-loop',
    'string-length-limit', 'text-after-final-end', 'thread-execute-without-except', 'thread-vcl-access',
    'transaction-without-rollback', 'type-kind-required', 'type-too-large', 'typed-constant-modified',
    'typeinfo-invalid', 'unchecked-conversion', 'unchecked-enum-cast', 'undefined-conditional', 'unit-name-conflict',
    'unit-name-mismatch', 'unit-without-test', 'unreachable-code', 'unresolved-attribute', 'unresolved-type',
    'untyped-pointer-refcount', 'unused-assignment', 'unused-declaration', 'unused-local', 'unused-parameter',
    'unused-private-member', 'unused-public-member', 'unused-unit', 'unused-uses', 'uses-cycle',
    'uses-only-in-implementation', 'uses-unit-not-found', 'virtual-call-in-constructor',
    'virtual-instead-of-override', 'writeln-in-gui-app', 'xmldoc-inheritdoc');

class function TRuleScopes.ProjectIds: TArray<string>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(cProjectIds));
  for mIndex := 0 to High(cProjectIds) do
  begin
    Result[mIndex] := cProjectIds[mIndex];
  end;
end;

class function TRuleScopes.IsProject(const ARuleId: string): Boolean;
var
  mId: string;
begin
  mId := LowerCase(ARuleId);
  Result := StartsStr(cQueryPrefix, mId) or (IndexStr(mId, cProjectIds) >= 0);
end;

end.
