unit Rules.Internals.Profiles.Tests;

// Tests für Regelprofile, Pfadregeln und das Erkennen von Test-Units (#146).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRuleProfilesTests = class
  public
    [Test]
    procedure StandardKeepsDefault;
    [Test]
    procedure FastKeepsOnlyBugsAndVulnerabilities;
    [Test]
    procedure SecurityAndStyleFilterCategories;
    [Test]
    procedure StrictEnablesExperimentalAndLowConfidence;
    /// <summary>#145: Experimentell ist, was laut "profiles" im Katalog nicht im Profil standard läuft.</summary>
    [Test]
    procedure ExperimentalComesFromCatalog;
    [Test]
    procedure ExplicitMinConfidenceWinsOverProfile;
    [Test]
    procedure BuiltinProfilesActivateExpectedRules;
    [Test]
    procedure TestProfileAppliesToTestUnits;
    [Test]
    procedure OwnProfileExtendsBuiltin;
    [Test]
    procedure ConfigRulesWinOverProfile;
    [Test]
    procedure OverrideMatchesPathOnly;
    [Test]
    procedure OverrideDowngradesWarningInTests;
    [Test]
    procedure OverrideWildcardHitsAllRules;
    [Test]
    procedure CyclicProfilesTerminate;
    [Test]
    procedure ParsesProfileForEditorAndCli;
    [Test]
    procedure ReportsUnknownProfile;
    [Test]
    procedure DetectsTestUnits;
    [Test]
    procedure DetectsTestProjects;
    [Test]
    procedure CatalogKnowsCategories;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Pascal.Lexer,
  Rules.Contract,
  Rules.Internals.Engine,
  Rules.Internals.Builtin,
  Rules.Internals.Profiles,
  Atlas.Common.Severity.Contract;

function Settings(const AJson: string): TServerSettings;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  Result := TConfigurationParser.Parse(AJson, mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)), 'Konfiguration fehlerhaft');
end;

function SeverityOf(const ASettings: TServerSettings; const ACategory: string;
  ADefault: TRuleSeverity; const APath: string): TRuleSeverity; overload;
var
  mEnabled: Boolean;
begin
  Result := TRuleProfiles.Severity(ASettings, ASettings.Profile,
    TRuleDescriptor.Create('probe', ADefault, 'Probe'), ACategory, APath, mEnabled);
end;

function SeverityOf(const ASettings: TServerSettings; const ACategory: string): TRuleSeverity; overload;
begin
  Result := SeverityOf(ASettings, ACategory, TRuleSeverity.Warning, 'Source/Main.pas');
end;

function SeverityOf(const ASettings: TServerSettings; const ACategory: string; ADefault: TRuleSeverity): TRuleSeverity;
  overload;
begin
  Result := SeverityOf(ASettings, ACategory, ADefault, 'Source/Main.pas');
end;

{ TRuleProfilesTests }

procedure TRuleProfilesTests.StandardKeepsDefault;
begin
  Assert.AreEqual(Ord(TRuleSeverity.Hint), Ord(SeverityOf(TServerSettings.Default, 'code-smell', TRuleSeverity.Hint)));
  Assert.AreEqual(Ord(TRuleSeverity.Hint), Ord(SeverityOf(Settings('{"profile":"standard"}'), 'code-smell', TRuleSeverity.Hint)));
end;

procedure TRuleProfilesTests.FastKeepsOnlyBugsAndVulnerabilities;
var
  mFast: TServerSettings;
begin
  mFast := Settings('{"profile":"fast"}');
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(SeverityOf(mFast, 'bug')));
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(SeverityOf(mFast, 'vulnerability')));
  Assert.AreEqual(Ord(TRuleSeverity.Off), Ord(SeverityOf(mFast, 'code-smell')));
  Assert.AreEqual(Ord(TRuleSeverity.Off), Ord(SeverityOf(mFast, 'security-hotspot')));
  // Regeln ohne Katalogeintrag bleiben an.
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(SeverityOf(mFast, '')));
end;

procedure TRuleProfilesTests.SecurityAndStyleFilterCategories;
begin
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(SeverityOf(Settings('{"profile":"security"}'), 'security-hotspot')));
  Assert.AreEqual(Ord(TRuleSeverity.Off), Ord(SeverityOf(Settings('{"profile":"security"}'), 'bug')));
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(SeverityOf(Settings('{"profile":"style"}'), 'code-smell')));
  Assert.AreEqual(Ord(TRuleSeverity.Off), Ord(SeverityOf(Settings('{"profile":"style"}'), 'vulnerability')));
end;

procedure TRuleProfilesTests.StrictEnablesExperimentalAndLowConfidence;
var
  mStreng: TServerSettings;
  mEnabled: Boolean;
begin
  mStreng := Settings('{"profile":"strict"}');
  Assert.AreEqual(Ord(TRuleSeverity.Hint), Ord(SeverityOf(mStreng, 'code-smell', TRuleSeverity.Hint)));
  Assert.AreEqual(Ord(TRuleConfidence.Low), Ord(TRuleProfiles.MinConfidence(mStreng, mStreng.Profile)));
  Assert.AreEqual(Ord(TRuleConfidence.Medium), Ord(TRuleProfiles.MinConfidence(mStreng, 'fast')));
  Assert.AreEqual(Ord(TRuleConfidence.Low), Ord(TRuleProfiles.MinConfidence(
    Settings('{"profile":"ci","profiles":{"ci":{"extends":"strict"}}}'), 'ci')));
  TRuleProfiles.Severity(mStreng, mStreng.Profile, TRuleDescriptor.Create('probe', TRuleSeverity.Hint, 'Probe'),
    'bug', '', mEnabled);
  Assert.IsTrue(mEnabled);
  TRuleProfiles.Severity(TServerSettings.Default, '', TRuleDescriptor.Create('probe', TRuleSeverity.Hint, 'Probe'),
    'bug', '', mEnabled);
  Assert.IsFalse(mEnabled);
end;

procedure TRuleProfilesTests.ExperimentalComesFromCatalog;
begin
  Assert.IsTrue(TRuleProfiles.IsExperimental('magic-number'));
  Assert.IsTrue(TRuleProfiles.IsExperimental('Line-Length'));
  Assert.IsFalse(TRuleProfiles.IsExperimental('empty-except'));
  // Gespeicherte Abfragen und unbekannte Kennungen stehen nicht im Katalog.
  Assert.IsFalse(TRuleProfiles.IsExperimental('probe'));
end;

procedure TRuleProfilesTests.ExplicitMinConfidenceWinsOverProfile;
var
  mGiven: TServerSettings;
begin
  mGiven := Settings('{"profile":"strict","minConfidence":"high"}');
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(TRuleProfiles.MinConfidence(mGiven, mGiven.Profile)));
end;

/// <summary>Aktive eingebaute Regeln unter AProfile, sortiert und mit Komma getrennt.</summary>
function ActiveRules(const AProfile: string): string;
var
  mRule: IRule;
  mConfig: TServerSettings;
  mEnabled: Boolean;
  mIds: TArray<string>;
begin
  mConfig := TServerSettings.Default;
  mConfig.Profile := AProfile;
  mIds := nil;
  for mRule in BuiltinRules do
  begin
    if (TRuleEngine.EffectiveSeverity(mRule.Descriptor, mConfig, '', mEnabled) <> TRuleSeverity.Off) and
      (mEnabled or not TRuleProfiles.IsExperimental(mRule.Descriptor.Id)) then
    begin
      mIds := mIds + [mRule.Descriptor.Id];
    end;
  end;
  TArray.Sort<string>(mIds);
  Result := string.Join(',', mIds);
end;

/// <summary>AList um AExtra ergänzt und sortiert wie ActiveRules.</summary>
function Merged(const AList: string; const AExtra: array of string): string;
var
  mIds: TArray<string>;
  mId: string;
begin
  mIds := AList.Split([',']);
  for mId in AExtra do
  begin
    mIds := mIds + [mId];
  end;
  TArray.Sort<string>(mIds);
  Result := string.Join(',', mIds);
end;

procedure TRuleProfilesTests.BuiltinProfilesActivateExpectedRules;
const
  cThreads = 'thread-free-with-free-on-terminate,thread-use-after-free-on-terminate,thread-vcl-access';
  cAll = 'abstract-class-instantiated,abstract-declaration-invalid,access-after-negative-check,anonymous-capture-invalid,anonymous-method-self-cycle,anonymous-thread-not-started,ansi-api-call,application-startup-order,argument-count-mismatch,asm-invalid,asm-without-win64,assert-side-effect,assign-to-property-member,attribute-usage-invalid,automation-invalid,bidi-control,blocking-call-in-main-thread,bool-compare,boolean-assign-if,calling-convention-required,caption-string-helper,captured-loop-variable,case-insensitive-compare,case-missing-enum-value,case-selector-not-ordinal,char-count-as-bytes,char-to-pchar,class-constant-unqualified,' +
    'class-reference-nonvirtual-constructor,codepage-char-constant,collection-modified-in-loop,commented-out-code,comparison-always-constant,comparison-as-statement,compiler-directive-invalid,compiler-hints,compiler-warnings-disabled,component-create-without-override,component-default-mismatch,component-fixed-pixels,' +
    'component-hardcoded-color,component-interface-dangling,component-known-vulnerability,component-missing-free-notification,component-missing-inherited,' +
    'component-palette-icon,component-setter-without-invalidate,condition-not-boolean,conditional-directive-unbalanced,conditional-expression-version,confusable-identifier,constant-condition,constant-expression-error,constant-initializer-mismatch,constructor-on-instance,container-items-not-freed,control-char,control-fixed-bounds,control-without-parent,conversion-always-fails,create-result-discarded,create-to-const-interface-param,create-without-assignment,created-result-not-freed,createprocess-readonly-commandline,dataset-edit-without-post,dataset-loop-without-next,debug-display-placeholder,declaration-invalid,declared-not-implemented,default-parameter-invalid,default-property-invalid,delimited-text-without-strict,deprecated-symbol,deref-before-nil-check,destroy-called-directly,destroy-without-override,destructor-not-nil-safe,' +
    'dfm-circular-datasource,dfm-control-field-type-mismatch,dfm-duplicate-binding,' +
    'dfm-master-without-fields,dfm-property,dfm-reference-unit-missing,dfm-required-field-without-control,dictionary-get-without-check,directive-typo,dispinterface-invalid,dll-export-unsafe,dunitx-areequal-length,dunitx-assert-pass,dunitx-category-empty,dunitx-category-required,dunitx-duplicate-attribute,dunitx-fixed-sleep,dunitx-fixture-not-registered,dunitx-fixture-without-test,dunitx-ignore-without-reason,dunitx-istrue-equality,dunitx-leak-monitor,dunitx-setup-not-torn-down,dunitx-swapped-expected,dunitx-test-without-assert,dunitx-testcase-mismatch,dunitx-willraise-any,duplicate-assignment,duplicate-case-label,duplicate-condition,duplicate-declaration,duplicate-interface-guid,' +
    'dynamic-array-misuse,empty-except,empty-finally,empty-routine,empty-statement,enum-hides-keyword,equals-without-gethashcode,event-call-without-assigned,event-handler-not-unhooked,except-handler-order,exception-freed,exception-in-destructor,exception-not-raised,exception-rewrapped,exit-array-literal,exports-invalid,extractfile-forward-slash,field-after-method,field-free-without-nil,field-not-freed,field-overwritten-without-free,fieldbyname-not-selected,file-encoding-unsupported,filename-compare-case,first-char-address,float-equality,for-high-to-low,for-in-not-enumerable,for-variable-after-loop,for-variable-misuse,forbidden-uses,' +
    'foreign-form-control-access,form-access-before-create,form-autocreate-and-manual,form-field-type-mismatch,form-field-without-object,form-object-without-field,form-resource-missing,format-args,format-without-settings,generic-constraint-violated,generic-declaration-invalid,generic-exception-raised,generic-inference-failed,getter-side-effect,global-formatsettings-modified,guid-syntax-invalid,handle-as-integer,handle-leak,hardcoded-path,hash-overflow-checked,hides-virtual,' +
    'hresult-integer-mix,ifthen-side-effect,ignored-result,implemented-not-declared,implements-clause-invalid,implicit-package-import,inaccessible-member,inactive-branch-syntax,index-beyond-known-count,index-equals-count,indexof-result-unchecked,infinite-loop,inherited-abstract-call,inherited-constructor-after-try,inherited-form-handler-without-inherited,inherited-order,inherited-without-ancestor,inherited-wrong-method,initialization-not-finalized,inline-not-expanded,inline-reference-type,int32-mul-overflow,integer-division-to-float,interface-declaration-invalid,interface-guid,interface-not-implemented,interface-object-mixed,interface-uses-missing,invalid-var-argument,invisible-char,jump-outside-allowed-scope,label-misuse,license-not-allowed,license-review,line-break-split-replace,linear-lookup-in-loop,' +
    'load-without-encoding,local-object-not-freed,local-routine-as-callback,lock-without-finally,loop-condition-unchanged,loop-off-by-one,loop-runs-at-most-once,managed-result-read-before-set,managed-type-raw-memory,member-hides-ancestor,member-hides-unit-symbol,memory-manager-not-first,merge-conflict-marker,message-handler-without-inherited,message-method-invalid,method-reference-called,metric-boolean-operands,metric-class-size,metric-cognitive-complexity,metric-cyclomatic-complexity,metric-exit-points,metric-inheritance-depth,metric-local-count,metric-method-length,metric-nesting-depth,metric-parameter-count,' +
    'metric-unit-length,metric-uses-count,missing-begin-end,missing-inherited,modal-in-ide-callback,multiple-create-in-try,nil-result-dereferenced,noreturn-returns,now-for-elapsed-time,null-compare,obsolete-version-branch,operator-declaration-invalid,operator-precedence,ota-entry-without-guard,ota-notifier-not-removed,out-param-read,overload-directive-missing,overload-resolution,override-only-inherited,override-target-missing,owned-field-free-unclear,owned-item-freed,package-kind-mismatch,pair-without-finally,parallel-for-shared-write,path-concat-without-delimiter,pchar-of-temporary,pointer-integer-cast,pos-arguments-swapped,' +
    'possibly-uninitialized,power-integer-arguments,processmessages-in-loop,project-define-scope,project-files-out-of-sync,project-form-comment,project-output-shared,project-source-layout,project-unit-not-listed,property-accessor-invalid,property-redeclaration-invalid,published-type-invalid,queue-nil-in-package,queue-without-remove,raise-in-finally,raw-memory-leak,readonly-property-assigned,record-array-shared,redundant-assigned-free,redundant-cast,redundant-jump,register-does-work,registry-hklm-write,release-build-events,release-config-debug,reraise-exception-object,reraise-outside-handler,result-not-set,sbom-component-incomplete,' +
    'search-path-invalid,security-command-injection,security-hardcoded-credential,security-insecure-http,security-insecure-random,security-sql-injection,' +
    'security-tls-verification-disabled,security-weak-crypto,self-as-interface-in-constructor,self-assignment,self-free-in-event-handler,sender-cast-mismatch,setlength-in-loop,setter-recursion,shadowed-name,signature-mismatch,signed-unsigned-mix,sizeof-pointer,slash-command,sleep-polling-loop,sorted-list-modify,sql-write-without-where,stream-read-at-end,stream-wrapper-owns-nothing,stream-write-nativeint,string-conversion,string-index-base,string-length-limit,stringlist-objects-leak,stringlist-unsorted,suspicious-string-pointer-cast,synchronize-in-destructor,task-exception-unobserved,text-after-final-end,text-concat-without-space,thread-execute-without-except,thread-free-with-free-on-terminate,thread-loop-without-terminated,thread-resume-suspend,' +
    'thread-unsafe-increment,thread-use-after-free-on-terminate,thread-vcl-access,threadvar-managed,transaction-without-rollback,trivial-accessor,trygetvalue-out-default,type-kind-required,type-mismatch,type-restriction-violated,type-too-large,type-used-before-declaration,typed-constant-modified,typeinfo-invalid,' +
    'ui-call-in-console-or-service,unchecked-conversion,unchecked-enum-cast,unconditional-recursion,undefined-conditional,unit-name-conflict,unit-name-mismatch,unit-without-test,unneeded-forward-declaration,unreachable-code,unrelated-class-cast,unresolved-attribute,unresolved-identifier,unresolved-type,unsafe-code,unsatisfied-forward,untyped-pointer-refcount,unused-assignment,unused-declaration,unused-local,unused-parameter,unused-private-member,unused-public-member,unused-unit,unused-uses,use-after-free,uses-cycle,uses-only-in-implementation,uses-order-hides-type,uses-unit-not-found,variant-null-to-scalar,variant-record-managed-field,virtual-call-in-constructor,virtual-instead-of-override,winapi-declaration-missing,winapi-uses-missing,' +
    'window-long-ptr,windows-hook-unsafe,with-statement,' +
    'write-only-property,writeln-in-gui-app,xmldoc-inheritdoc,xmldoc-mismatch';
begin
  Assert.AreEqual(cAll, ActiveRules('standard'));
  // strict schaltet experimentelle Regeln ein (#146): security-path-traversal (#149), file-header und
  // hardcoded-string (#56), random-without-randomize (#153), die freiwillige Regel todo-comment (#68),
  // die Architekturregeln des Rollenkonzepts (ohne "prefixes" stumm), prefer-case (#646),
  // method-without-self (#686), method-order (#1840), duplicate-routine-body, field-lock-inconsistent (#3920),
  // metric-routine-span (#4390).
  Assert.AreEqual(Merged(cAll, ['architecture-contract-content', 'architecture-feature-cycle',
    'architecture-role-import', 'catch-all-without-raise', 'default-parameter',
    'duplicate-routine-body', 'field-lock-inconsistent', 'file-header', 'forbidden-symbol',
    'global-variable', 'hardcoded-string',
    'implicit-variants-unit', 'interface-cycle-without-weak', 'legacy-stack-queue', 'legacy-tlist', 'line-length', 'loop-invariant-call', 'magic-number',
    'managed-param-without-const', 'method-order', 'method-without-self', 'metric-routine-span', 'missing-begin-update', 'money-as-float',
    'naming-prefix',
    'narrowing-assignment',
    'override-case-mismatch', 'prefer-case', 'project-unit-orphan', 'public-field', 'random-without-randomize', 'redundant-begin-end',
    'redundant-parens', 'security-path-traversal', 'sql-select-star', 'string-concat-in-loop', 'string-if-chain',
    'todo-comment']), ActiveRules('strict'));
  Assert.AreEqual('abstract-class-instantiated,abstract-declaration-invalid,access-after-negative-check,anonymous-capture-invalid,anonymous-method-self-cycle,anonymous-thread-not-started,ansi-api-call,application-startup-order,argument-count-mismatch,asm-invalid,asm-without-win64,assert-side-effect,assign-to-property-member,attribute-usage-invalid,automation-invalid,bidi-control,calling-convention-required,caption-string-helper,captured-loop-variable,case-missing-enum-value,case-selector-not-ordinal,char-count-as-bytes,char-to-pchar,class-constant-unqualified,' +
    'class-reference-nonvirtual-constructor,codepage-char-constant,collection-modified-in-loop,comparison-always-constant,comparison-as-statement,' +
    'compiler-directive-invalid,component-create-without-override,component-default-mismatch,component-interface-dangling,component-known-vulnerability,component-missing-free-notification,component-missing-inherited,condition-not-boolean,conditional-directive-unbalanced,conditional-expression-version,constant-condition,constant-expression-error,constant-initializer-mismatch,constructor-on-instance,container-items-not-freed,control-char,control-without-parent,conversion-always-fails,create-result-discarded,create-to-const-interface-param,create-without-assignment,created-result-not-freed,createprocess-readonly-commandline,dataset-edit-without-post,dataset-loop-without-next,debug-display-placeholder,declaration-invalid,declared-not-implemented,default-parameter-invalid,default-property-invalid,delimited-text-without-strict,' +
    'deref-before-nil-check,destroy-called-directly,destroy-without-override,destructor-not-nil-safe,dfm-circular-datasource,dfm-control-field-type-mismatch,dfm-duplicate-binding,dfm-master-without-fields,dfm-reference-unit-missing,dfm-required-field-without-control,dictionary-get-without-check,directive-typo,dispinterface-invalid,' +
    'dll-export-unsafe,dunitx-areequal-length,dunitx-category-empty,dunitx-fixture-not-registered,dunitx-fixture-without-test,' +
    'dunitx-setup-not-torn-down,dunitx-testcase-mismatch,duplicate-assignment,duplicate-case-label,duplicate-condition,duplicate-declaration,duplicate-interface-guid,dynamic-array-misuse,empty-statement,enum-hides-keyword,equals-without-gethashcode,event-call-without-assigned,event-handler-not-unhooked,except-handler-order,exception-freed,exception-in-destructor,exception-not-raised,exit-array-literal,exports-invalid,extractfile-forward-slash,field-after-method,field-free-without-nil,field-not-freed,field-overwritten-without-free,fieldbyname-not-selected,file-encoding-unsupported,' +
    'filename-compare-case,first-char-address,float-equality,for-high-to-low,for-in-not-enumerable,for-variable-after-loop,for-variable-misuse,form-access-before-create,form-autocreate-and-manual,form-field-type-mismatch,form-field-without-object,form-object-without-field,form-resource-missing,format-args,generic-constraint-violated,generic-declaration-invalid,generic-inference-failed,global-formatsettings-modified,guid-syntax-invalid,handle-as-integer,handle-leak,hash-overflow-checked,hides-virtual,' +
    'hresult-integer-mix,ifthen-side-effect,ignored-result,implemented-not-declared,implements-clause-invalid,inaccessible-member,inactive-branch-syntax,index-beyond-known-count,index-equals-count,indexof-result-unchecked,infinite-loop,inherited-abstract-call,inherited-constructor-after-try,inherited-form-handler-without-inherited,inherited-order,inherited-wrong-method,initialization-not-finalized,inline-reference-type,int32-mul-overflow,integer-division-to-float,interface-declaration-invalid,interface-guid,interface-not-implemented,interface-object-mixed,interface-uses-missing,invalid-var-argument,jump-outside-allowed-scope,label-misuse,line-break-split-replace,load-without-encoding,local-object-not-freed,local-routine-as-callback,lock-without-finally,loop-condition-unchanged,' +
    'loop-off-by-one,loop-runs-at-most-once,managed-result-read-before-set,managed-type-raw-memory,member-hides-ancestor,member-hides-unit-symbol,memory-manager-not-first,merge-conflict-marker,message-handler-without-inherited,message-method-invalid,method-reference-called,missing-inherited,modal-in-ide-callback,multiple-create-in-try,nil-result-dereferenced,noreturn-returns,operator-declaration-invalid,operator-precedence,ota-entry-without-guard,ota-notifier-not-removed,out-param-read,overload-directive-missing,overload-resolution,override-target-missing,owned-field-free-unclear,owned-item-freed,package-kind-mismatch,pair-without-finally,parallel-for-shared-write,path-concat-without-delimiter,pchar-of-temporary,pointer-integer-cast,' +
    'pos-arguments-swapped,possibly-uninitialized,power-integer-arguments,project-define-scope,property-accessor-invalid,property-redeclaration-invalid,published-type-invalid,queue-nil-in-package,queue-without-remove,raise-in-finally,raw-memory-leak,readonly-property-assigned,record-array-shared,registry-hklm-write,reraise-outside-handler,result-not-set,security-command-injection,security-hardcoded-credential,security-sql-injection,security-tls-verification-disabled,self-as-interface-in-constructor,self-assignment,self-free-in-event-handler,sender-cast-mismatch,setter-recursion,signature-mismatch,' +
    'signed-unsigned-mix,sizeof-pointer,sorted-list-modify,' +
    'sql-write-without-where,stream-read-at-end,stream-wrapper-owns-nothing,stream-write-nativeint,string-conversion,string-index-base,string-length-limit,stringlist-objects-leak,stringlist-unsorted,suspicious-string-pointer-cast,synchronize-in-destructor,text-concat-without-space,thread-execute-without-except,thread-free-with-free-on-terminate,thread-loop-without-terminated,thread-unsafe-increment,thread-use-after-free-on-terminate,' +
    'thread-vcl-access,threadvar-managed,transaction-without-rollback,trygetvalue-out-default,type-kind-required,type-mismatch,type-restriction-violated,type-too-large,type-used-before-declaration,typed-constant-modified,typeinfo-invalid,ui-call-in-console-or-service,unchecked-conversion,unchecked-enum-cast,unconditional-recursion,undefined-conditional,unit-name-conflict,unit-name-mismatch,unreachable-code,unrelated-class-cast,unresolved-attribute,unresolved-identifier,unresolved-type,unsatisfied-forward,untyped-pointer-refcount,use-after-free,uses-order-hides-type,uses-unit-not-found,' +
    'variant-null-to-scalar,variant-record-managed-field,virtual-call-in-constructor,virtual-instead-of-override,winapi-declaration-missing,winapi-uses-missing,window-long-ptr,windows-hook-unsafe,writeln-in-gui-app',
    ActiveRules('fast'));
  Assert.AreEqual('bidi-control,component-known-vulnerability,confusable-identifier,invisible-char,security-command-injection,' +
    'security-hardcoded-credential,security-insecure-http,security-insecure-random,security-sql-injection,' +
    'security-tls-verification-disabled,security-weak-crypto',
    ActiveRules('security'));
  Assert.AreEqual('blocking-call-in-main-thread,bool-compare,boolean-assign-if,case-insensitive-compare,commented-out-code,compiler-hints,compiler-warnings-disabled,component-fixed-pixels,' +
    'component-hardcoded-color,component-palette-icon,component-setter-without-invalidate,control-fixed-bounds,deprecated-symbol,dfm-property,dunitx-assert-pass,dunitx-category-required,dunitx-duplicate-attribute,dunitx-fixed-sleep,dunitx-ignore-without-reason,dunitx-istrue-equality,dunitx-leak-monitor,dunitx-swapped-expected,dunitx-test-without-assert,dunitx-willraise-any,empty-except,empty-finally,empty-routine,exception-rewrapped,forbidden-uses,foreign-form-control-access,format-without-settings,generic-exception-raised,getter-side-effect,hardcoded-path,implicit-package-import,inherited-without-ancestor,inline-not-expanded,' +
    'license-not-allowed,license-review,linear-lookup-in-loop,metric-boolean-operands,metric-class-size,metric-cognitive-complexity,metric-cyclomatic-complexity,metric-exit-points,metric-inheritance-depth,metric-local-count,metric-method-length,metric-nesting-depth,metric-parameter-count,metric-unit-length,metric-uses-count,missing-begin-end,now-for-elapsed-time,null-compare,obsolete-version-branch,override-only-inherited,processmessages-in-loop,project-files-out-of-sync,project-form-comment,project-output-shared,project-source-layout,project-unit-not-listed,redundant-assigned-free,redundant-cast,redundant-jump,' +
    'register-does-work,release-build-events,release-config-debug,reraise-exception-object,sbom-component-incomplete,search-path-invalid,setlength-in-loop,shadowed-name,slash-command,sleep-polling-loop,task-exception-unobserved,text-after-final-end,thread-resume-suspend,trivial-accessor,unit-without-test,unneeded-forward-declaration,unsafe-code,unused-assignment,unused-declaration,unused-local,' +
    'unused-parameter,unused-private-member,unused-public-member,unused-unit,unused-uses,uses-cycle,uses-only-in-implementation,with-statement,write-only-property,xmldoc-inheritdoc,xmldoc-mismatch',
    ActiveRules('style'));
end;

procedure TRuleProfilesTests.TestProfileAppliesToTestUnits;
var
  mConfig: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mConfig := Settings('{"testProfile":"lasch","profiles":{"lasch":{"categories":["bug"]}}}');
  Assert.AreEqual('lasch', mConfig.TestProfile);
  TConfigurationParser.Parse('{"testProfile":"fehlt"}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
end;

procedure TRuleProfilesTests.OwnProfileExtendsBuiltin;
var
  mOwn: TServerSettings;
begin
  mOwn := Settings('{"profile":"team","profiles":{"team":{"extends":"fast","rules":{"probe":"error"}}}}');
  Assert.AreEqual(Ord(TRuleSeverity.Error), Ord(SeverityOf(mOwn, 'bug')));
  Assert.AreEqual(Ord(TRuleSeverity.Error), Ord(SeverityOf(mOwn, 'code-smell')), 'Ausdrückliche Profilregel schlägt den Kategoriefilter');
  mOwn := Settings('{"profile":"nur-stil","profiles":{"nur-stil":{"categories":["code-smell"]}}}');
  Assert.AreEqual(Ord(TRuleSeverity.Off), Ord(SeverityOf(mOwn, 'bug')));
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(SeverityOf(mOwn, 'code-smell')));
end;

procedure TRuleProfilesTests.ConfigRulesWinOverProfile;
begin
  Assert.AreEqual(Ord(TRuleSeverity.Hint), Ord(SeverityOf(Settings('{"profile":"fast","rules":{"probe":"hint"}}'), 'code-smell')));
end;

procedure TRuleProfilesTests.OverrideMatchesPathOnly;
var
  mPaths: TServerSettings;
begin
  mPaths := Settings('{"overrides":[{"files":["Tests/**"],"rules":{"probe":"off"}}]}');
  Assert.AreEqual(Ord(TRuleSeverity.Off), Ord(SeverityOf(mPaths, 'bug', TRuleSeverity.Warning, 'Tests/Unit1.Tests.pas')));
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(SeverityOf(mPaths, 'bug', TRuleSeverity.Warning, 'Source/Unit1.pas')));
end;

procedure TRuleProfilesTests.OverrideDowngradesWarningInTests;
var
  mPaths: TServerSettings;
begin
  mPaths := Settings('{"overrides":[{"files":["Tests/**"],"rules":{"*":"hint"}}]}');
  Assert.AreEqual(Ord(TRuleSeverity.Hint), Ord(SeverityOf(mPaths, 'bug', TRuleSeverity.Warning, 'Tests/Sub/A.Tests.pas')));
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(SeverityOf(mPaths, 'bug', TRuleSeverity.Warning, 'Source/A.pas')));
end;

procedure TRuleProfilesTests.OverrideWildcardHitsAllRules;
var
  mPaths: TServerSettings;
begin
  mPaths := Settings('{"rules":{"probe":"error"},"overrides":[{"files":["Generated/*.pas"],"rules":{"*":"hint"}}]}');
  Assert.AreEqual(Ord(TRuleSeverity.Hint), Ord(SeverityOf(mPaths, 'bug', TRuleSeverity.Warning, 'Generated/Api.pas')));
  Assert.AreEqual(Ord(TRuleSeverity.Error), Ord(SeverityOf(mPaths, 'bug', TRuleSeverity.Warning, 'Source/Api.pas')));
end;

procedure TRuleProfilesTests.CyclicProfilesTerminate;
var
  mCycle: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mCycle := TConfigurationParser.Parse('{"profile":"a","profiles":{"a":{"extends":"b"},"b":{"extends":"a"}}}', mIssues);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(SeverityOf(mCycle, 'bug')));
end;

procedure TRuleProfilesTests.ParsesProfileForEditorAndCli;
var
  mBoth: TServerSettings;
begin
  mBoth := Settings('{"profile":{"editor":"fast","cli":"strict"},"excludeTests":true}');
  Assert.AreEqual('fast', mBoth.Profile);
  Assert.AreEqual('strict', mBoth.CliProfile);
  Assert.IsTrue(mBoth.ExcludeTests);
end;

procedure TRuleProfilesTests.ReportsUnknownProfile;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  TConfigurationParser.Parse('{"profile":"gibtsnicht"}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.Contains(mIssues[0].Message, 'gibtsnicht');
  TConfigurationParser.Parse('{"profiles":{"x":{"extends":"fehlt"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  TConfigurationParser.Parse('{"overrides":[{"rules":{"a":"off"}}]}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'Pfadregel ohne files');
end;

procedure TRuleProfilesTests.DetectsTestUnits;
begin
  Assert.IsTrue(TRuleProfiles.IsTestUnit(TPascalLexer.Tokenize(
    'unit A.Tests;'#10'interface'#10'uses'#10'  DUnitX.TestFramework;'#10'implementation'#10'end.')));
  Assert.IsTrue(TRuleProfiles.IsTestUnit(TPascalLexer.Tokenize(
    'unit B;'#10'interface'#10'implementation'#10'uses TestFramework, SysUtils;'#10'end.')));
  Assert.IsFalse(TRuleProfiles.IsTestUnit(TPascalLexer.Tokenize(
    'unit C;'#10'interface'#10'uses System.SysUtils;'#10'implementation'#10'end.')));
  // Dieselbe Entscheidung aus den uses-Listen des Index (Projektprüfung mit excludeTests).
  Assert.IsTrue(TPascalUses.UsesTestFramework(['System.SysUtils', 'dunitx.testframework']));
  Assert.IsTrue(TPascalUses.UsesTestFramework(['TestInsight.DUnitX']));
  Assert.IsFalse(TPascalUses.UsesTestFramework(['System.SysUtils', 'MyTestFrameworkHelpers']));
  Assert.IsFalse(TPascalUses.UsesTestFramework(nil));
end;

procedure TRuleProfilesTests.DetectsTestProjects;
begin
  // DUnitX-Konsolenprojekt
  Assert.IsTrue(TRuleProfiles.IsTestUnit(TPascalLexer.Tokenize(
    'program AppTests;'#10'{$APPTYPE CONSOLE}'#10'uses'#10'  System.SysUtils,'#10'  DUnitX.Loggers.Console,'#10 +
    '  DUnitX.TestFramework,'#10'  App.Tests in ''App.Tests.pas'';'#10'begin'#10'end.')));
  // DUnit-GUI-Projekt
  Assert.IsTrue(TRuleProfiles.IsTestUnit(TPascalLexer.Tokenize(
    'program LegacyTests;'#10'uses'#10'  Forms,'#10'  TestFramework,'#10'  GUITestRunner;'#10'begin'#10 +
    '  GUITestRunner.RunRegisteredTests;'#10'end.')));
  // Normales Projekt
  Assert.IsFalse(TRuleProfiles.IsTestUnit(TPascalLexer.Tokenize(
    'program App;'#10'uses'#10'  Vcl.Forms,'#10'  Main in ''Main.pas'';'#10'begin'#10'end.')));
end;

procedure TRuleProfilesTests.CatalogKnowsCategories;
begin
  Assert.AreEqual('bug', TRuleProfiles.CategoryOf('syntax'));
  Assert.AreEqual('', TRuleProfiles.CategoryOf('gibt-es-nicht'));
end;

initialization
  TDUnitX.RegisterTestFixture(TRuleProfilesTests);

end.
