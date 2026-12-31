/// <summary>Vertrag von „kein Zugriff auf Wert“: Ursachen, Tatsachen, Erklärung, Projektoptionen und Logik.</summary>
/// <remarks>
/// Vertrag von „kein Zugriff auf Wert“ (#840, #3093): Ursachen, Tatsachen, Erklärung, Projektoptionen und die
/// Logik, die das Hosting über TAtlasDebugUnavailableSlot erreicht (gefüllt aus
/// Atlas.IDE.Debugger.Debug.Internals.Unavailable und Atlas.IDE.Debugger.Debug.Internals.UnavailableNote).</remarks>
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

  TAtlasUnavailableExplain = reference to function(const AFacts: TAtlasUnavailableFacts):
    TAtlasUnavailableExplanation;

  /// <summary>Logik von „kein Zugriff auf Wert“ für das Hosting.</summary>
  IAtlasDebugUnavailableLogic = interface
    ['{FFD3C052-8C00-4848-B1B5-64C20DA2C8E3}']
    /// <summary>Muster aus der Datei der Ergänzungen.</summary>
    function ParsePatterns(const AText: string): TArray<string>;
    /// <summary>Text zu Text (erster Bezeichner eines Ausdrucks).</summary>
    function RootName(const AText: string): string;
    /// <summary>Wert einer Projektoption als Schalter.</summary>
    function OptionOn(const AValue: string; ADefault: Boolean): Boolean;
    /// <summary>Ursache, geprüfte Punkte und Korrekturen in der Reihenfolge oben.</summary>
    function Explain(const AFacts: TAtlasUnavailableFacts): TAtlasUnavailableExplanation;
    /// <summary>Vorschau einer Textkorrektur: je Einfügung „Zeile n: Text“ (1-basiert).</summary>
    function PreviewLines(const AEdit: TLspWorkspaceEdit): TArray<string>;
    /// <summary>Antwort von atlas/debugUnavailable in AFacts übernehmen.</summary>
    procedure ReadServer(var AFacts: TAtlasUnavailableFacts; const AValue: TJSONValue);
    /// <summary>Wert erklären: Auswertung gescheitert mit einem bekannten Text (APatterns: eigene Texte).</summary>
    function CanExplain(const AValue: TAtlasDebugValue; const APatterns: TArray<string>): Boolean;
    /// <summary>Server fragen: Sitzung, Editor der Datei des Halts und Name da; sonst nur mit dem Bekannten.
    /// </summary>
    function AskServer(AHasSession, AHasBuffer: Boolean; const AName: string): Boolean;
    /// <summary>Projektoption der Ursache für den Ursprung; '' ohne.</summary>
    function OptionOf(ACause: TAtlasUnavailableCause): string;
    /// <summary>Ursache mit Lage zur Verwendung der Variablen („noch nicht“, „nicht mehr“).</summary>
    function WithLifetime(ACause: TAtlasUnavailableCause): Boolean;
    /// <summary>Woher der Schalter kommt: Projektoption, Compilerdirektive in der Unit oder unbekannt.</summary>
    function OriginOf(const ASwitch: TAtlasUnavailableSwitch): TAtlasUnavailableOrigin;
    /// <summary>Zwei Sätze mit Leerzeichen; ohne zweiten nur der erste.</summary>
    function Joined(const AFirst, ASecond: string): string;
    /// <summary>Korrektur zum Knopf AIndex des Hinweises; False ohne Knopf oder mit fremder Kennung.</summary>
    function FixOf(const AValue: TAtlasDebugValue; AIndex: Integer; out AFix: TAtlasUnavailableFix): Boolean;
    /// <summary>Korrektur gehört zur letzten Erklärung (derselbe Ausdruck, sie bietet AFix an).</summary>
    function FixAllowed(const AExpression, ALastExpression: string; const AExplanation: TAtlasUnavailableExplanation;
      AFix: TAtlasUnavailableFix): Boolean;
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
