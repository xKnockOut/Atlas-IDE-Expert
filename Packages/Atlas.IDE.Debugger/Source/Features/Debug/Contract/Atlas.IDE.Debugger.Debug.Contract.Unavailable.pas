/// <summary>Vertrag von „kein Zugriff auf Wert“: Ursachen, Tatsachen, Erklärung, Projektoptionen und Logik.</summary>
/// <remarks>
/// Vertrag von „kein Zugriff auf Wert“ (#840, #3093): Ursachen, Tatsachen, Erklärung, Projektoptionen und die
/// Logik, die das Hosting über TAtlasDebugUnavailableSlot erreicht (gefüllt aus Atlas.IDE.Debugger.Debug.Internals.Unavailable
/// und Atlas.IDE.Debugger.Debug.Internals.UnavailableNote).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.Unavailable;

interface

uses
  System.JSON,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits,
  Atlas.Plugin.Hover.Contract.DebugValue;

type
  {$SCOPEDENUMS ON}
  TAtlasUnavailableCause = (Unknown, ReleaseBuild, NoDebugInfo, NoLocalSymbols, Optimization, Lifetime,
    InlineRoutine, LibraryFrame);
  /// <summary>Geprüfte Punkte in der Reihenfolge der Ursachen.</summary>
  TAtlasUnavailableCheck = (Configuration, Symbols, Optimization, Lifetime, InlineRoutine, LibraryFrame);
  TAtlasUnavailableFix = (RestartWithDebug, RoutineOptimization, UnitOptimization, DebugDcus, ShowDirective);
  TAtlasValueLifetime = (Unknown, Unused, Before, Within, After);
  TAtlasSwitchSource = (Default, Project, Directive, Include);
  {$SCOPEDENUMS OFF}

  TAtlasUnavailableChecks = TArray<TAtlasUnavailableCheck>;
  TAtlasUnavailableFixes = TArray<TAtlasUnavailableFix>;

  /// <summary>Schalter D, L oder O an der Stelle laut Server.</summary>
  TAtlasUnavailableSwitch = record
    Known: Boolean;
    /// <summary>„+“ oder „-“.</summary>
    Value: string;
    Source: TAtlasSwitchSource;
    /// <summary>Eigenschaft der .dproj bzw. Direktive („{$O+}“).</summary>
    OriginText: string;
    FileName: string;
    /// <summary>Zeile der Direktive, 0-basiert; -1 ohne.</summary>
    Line: Integer;
    /// <summary>Datei und Zeile einer Direktive bekannt.</summary>
    function IsDirective: Boolean;
  end;

  /// <summary>Beim Start der Debug-Sitzung festgehaltene Konfiguration; Werte wie in der .dproj.</summary>
  TAtlasUnavailableLaunch = record
    Known: Boolean;
    Configuration: string;
    /// <summary>DCC_DebugInformation, DCC_LocalDebugSymbols, DCC_Optimize, DCC_DebugDCUs; '' = Vorgabe.</summary>
    DebugInfo: string;
    LocalSymbols: string;
    Optimization: string;
    DebugDcus: string;
  end;

  TAtlasUnavailableFacts = record
    Launch: TAtlasUnavailableLaunch;
    /// <summary>Halt in einer Datei außerhalb des eigenen Codes (RTL, VCL, Komponenten).</summary>
    LibraryFrame: Boolean;
    /// <summary>Antwort des Servers gelesen.</summary>
    Server: Boolean;
    DebugInfo: TAtlasUnavailableSwitch;
    LocalSymbols: TAtlasUnavailableSwitch;
    Optimization: TAtlasUnavailableSwitch;
    RoutineName: string;
    RoutineInline: Boolean;
    /// <summary>Lokale Variable, Parameter, Result, Inline- oder Schleifenvariable.</summary>
    Local: Boolean;
    Parameter: Boolean;
    /// <summary>Erste und letzte Verwendung, 0-basiert; -1 ohne.</summary>
    FirstUse: Integer;
    LastUse: Integer;
    Lifetime: TAtlasValueLifetime;
    RoutineEdit: TLspWorkspaceEdit;
    UnitEdit: TLspWorkspaceEdit;
    /// <summary>Ohne Server: nur die Tatsachen des Plugins.</summary>
    class function Create(const ALaunch: TAtlasUnavailableLaunch; ALibraryFrame: Boolean): TAtlasUnavailableFacts;
      static;
  end;

  TAtlasUnavailableExplanation = record
    Cause: TAtlasUnavailableCause;
    /// <summary>Schalter, der die Ursache trägt (D, L oder O); Known False ohne.</summary>
    Switch: TAtlasUnavailableSwitch;
    /// <summary>Konfiguration des Starts (Ursache ReleaseBuild).</summary>
    Configuration: string;
    /// <summary>Bei Optimization und Lifetime: Lage des Halts zur Verwendung der Variablen.</summary>
    Lifetime: TAtlasValueLifetime;
    RoutineName: string;
    /// <summary>Geprüfte Punkte bis zur Ursache (bei Unknown alle).</summary>
    Checked: TAtlasUnavailableChecks;
    Fixes: TAtlasUnavailableFixes;
    /// <summary>Bietet die Erklärung die Abhilfe AFix an?</summary>
    function HasFix(AFix: TAtlasUnavailableFix): Boolean;
  end;

  {$SCOPEDENUMS ON}
  /// <summary>Woher ein Schalter kommt, für den Hinweis: unbekannt, Direktive mit Datei, Projektoption,
  /// Voreinstellung.</summary>
  TAtlasUnavailableOrigin = (None, Directive, Project, Default);
  {$SCOPEDENUMS OFF}

  /// <summary>Projektoptionen der Ursachen und die Datei eigener Fehlertexte.</summary>
  TAtlasUnavailableOptions = record
  public const
    cDebugInfoOption = 'DCC_DebugInformation';
    cLocalSymbolsOption = 'DCC_LocalDebugSymbols';
    cOptimizeOption = 'DCC_Optimize';
    cDebugDcusOption = 'DCC_DebugDCUs';
    cUserFileName = 'debug-unavailable.txt';
  end;

  /// <summary>Muster aus der Datei der Ergänzungen.</summary>
  TAtlasUnavailableParse = reference to function(const AText: string): TArray<string>;
  /// <summary>Text zu Text (erster Bezeichner eines Ausdrucks).</summary>
  TAtlasUnavailableText = reference to function(const AText: string): string;
  /// <summary>Wert einer Projektoption als Schalter.</summary>
  TAtlasUnavailableOptionOn = reference to function(const AValue: string; ADefault: Boolean): Boolean;
  TAtlasUnavailableExplain = reference to function(const AFacts: TAtlasUnavailableFacts):
    TAtlasUnavailableExplanation;
  TAtlasUnavailablePreview = reference to function(const AEdit: TLspWorkspaceEdit): TArray<string>;
  /// <summary>Antwort von atlas/debugUnavailable in AFacts übernehmen.</summary>
  TAtlasUnavailableReadServer = reference to procedure(var AFacts: TAtlasUnavailableFacts;
    const AValue: TJSONValue);
  TAtlasUnavailableCanExplain = reference to function(const AValue: TAtlasDebugValue;
    const APatterns: TArray<string>): Boolean;
  TAtlasUnavailableAskServer = reference to function(AHasSession, AHasBuffer: Boolean; const AName: string): Boolean;
  TAtlasUnavailableOptionOf = reference to function(ACause: TAtlasUnavailableCause): string;
  TAtlasUnavailableWithLifetime = reference to function(ACause: TAtlasUnavailableCause): Boolean;
  TAtlasUnavailableOriginOf = reference to function(const ASwitch: TAtlasUnavailableSwitch): TAtlasUnavailableOrigin;
  TAtlasUnavailableJoined = reference to function(const AFirst, ASecond: string): string;
  TAtlasUnavailableFixOf = reference to function(const AValue: TAtlasDebugValue; AIndex: Integer;
    out AFix: TAtlasUnavailableFix): Boolean;
  TAtlasUnavailableFixAllowed = reference to function(const AExpression, ALastExpression: string;
    const AExplanation: TAtlasUnavailableExplanation; AFix: TAtlasUnavailableFix): Boolean;

  /// <summary>Logik von „kein Zugriff auf Wert“ für das Hosting.</summary>
  TAtlasDebugUnavailableLogic = record
    ParsePatterns: TAtlasUnavailableParse;
    RootName: TAtlasUnavailableText;
    OptionOn: TAtlasUnavailableOptionOn;
    Explain: TAtlasUnavailableExplain;
    PreviewLines: TAtlasUnavailablePreview;
    ReadServer: TAtlasUnavailableReadServer;
    CanExplain: TAtlasUnavailableCanExplain;
    AskServer: TAtlasUnavailableAskServer;
    OptionOf: TAtlasUnavailableOptionOf;
    WithLifetime: TAtlasUnavailableWithLifetime;
    OriginOf: TAtlasUnavailableOriginOf;
    Joined: TAtlasUnavailableJoined;
    FixOf: TAtlasUnavailableFixOf;
    FixAllowed: TAtlasUnavailableFixAllowed;
  end;

implementation

{ TAtlasUnavailableSwitch }

function TAtlasUnavailableSwitch.IsDirective: Boolean;
begin
  Result := Known and (FileName <> '') and (Line >= 0) and
    ((Source = TAtlasSwitchSource.Directive) or (Source = TAtlasSwitchSource.Include));
end;

{ TAtlasUnavailableFacts }

class function TAtlasUnavailableFacts.Create(const ALaunch: TAtlasUnavailableLaunch;
  ALibraryFrame: Boolean): TAtlasUnavailableFacts;
begin
  Result := Default(TAtlasUnavailableFacts);
  Result.Launch := ALaunch;
  Result.LibraryFrame := ALibraryFrame;
  Result.FirstUse := -1;
  Result.LastUse := -1;
  Result.DebugInfo.Line := -1;
  Result.LocalSymbols.Line := -1;
  Result.Optimization.Line := -1;
end;

{ TAtlasUnavailableExplanation }

function TAtlasUnavailableExplanation.HasFix(AFix: TAtlasUnavailableFix): Boolean;
var
  mFix: TAtlasUnavailableFix;
begin
  Result := False;
  for mFix in Fixes do
  begin
    if mFix = AFix then
    begin
      Exit(True);
    end;
  end;
end;

end.
