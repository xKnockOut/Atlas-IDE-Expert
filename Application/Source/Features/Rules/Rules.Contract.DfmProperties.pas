/// <summary>Eigenschaftsregeln für Formulardateien (#309): was dfmPropertyRules je Regel verlangt.</summary>
/// <remarks>
/// Contract: Der Prüfkontext (Rules.Contract) reicht die Regeln an die Prüfung weiter; gelesen werden sie in
/// Rules.Internals.DfmProperties.Settings.</remarks>
unit Rules.Contract.DfmProperties;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Bedingung einer Eigenschaftsregel für Formulardateien (#309).</summary>
  TDfmCondition = (Equal, NotEqual, Contains, NotContains, Empty, NotEmpty);

  /// <summary>Korrektur: auto gilt als sicher (source.fixAll), prompt nur als Code-Aktion, none gar nicht.</summary>
  TDfmFixMode = (Prompt, Auto, None);

  /// <summary>Eigenschaftsregel aus dfmPropertyRules (#309).</summary>
  TDfmPropertyRule = record
    ClassName: string;
    /// <summary>Property-Pfad, auch Font.Name.</summary>
    PropertyPath: string;
    Condition: TDfmCondition;
    Value: string;
    /// <summary>Meldung; '' = aus Klasse, Property, Bedingung und Wert gebildet.</summary>
    Message: string;
    Severity: TRuleSeverity;
    IncludeDescendants: Boolean;
    Fix: TDfmFixMode;
    /// <summary>Glob-Muster für Dateien, die die Regel nicht prüft.</summary>
    Exclude: TArray<string>;
    /// <summary>Stellen von "class" und "property" in atlas.json für Meldungen mit Index (#309).</summary>
    ClassRange: TTextRange;
    PropertyRange: TTextRange;
  end;

implementation

end.
