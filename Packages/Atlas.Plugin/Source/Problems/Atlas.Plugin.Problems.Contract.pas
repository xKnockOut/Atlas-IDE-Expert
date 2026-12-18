/// <summary>Probleme im Editor: Diagnosen des Servers und Fehler der IDE als Datensätze des Plugins.</summary>
/// <remarks>
/// Probleme im Editor (#398): Diagnosen des Servers (Syntaxfehler, Regeltreffer,
/// Compilermeldungen mit source "dcc") als Datensatz des Plugins. Positionen
/// sind 0-basiert in UTF-16-Einheiten wie im LSP.
/// TAtlasIdeError (#1819): ein Fehler aus Error Insight der IDE, roh wie in
/// TOTAError; das Modul Prüfregeln liefert ihn über IAtlasIdeErrors
/// (Atlas.IDE.Base.Foundation.Rules), umgerechnet wird in Atlas.Plugin.Problems.IdeErrors.
/// </remarks>
unit Atlas.Plugin.Problems.Contract;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Contract;

type
  /// <summary>Liegt im Lsp-Feature (die Protokollschicht liegt unten); Alias für bestehende Nutzer.</summary>
  TAtlasProblemSeverity = Atlas.Plugin.Lsp.Contract.TAtlasProblemSeverity;
  TAtlasProblem = Atlas.Plugin.Lsp.Contract.TAtlasProblem;
  TAtlasProblemRelated = Atlas.Plugin.Lsp.Contract.TAtlasProblemRelated;

  /// <summary>Ein Fehler aus Error Insight der IDE (#1819), Werte wie in TOTAError: Zeilen 1-basiert, Spalten
  /// (CharIndex) wie geliefert, Severity roh.</summary>
  TAtlasIdeError = record
    Text: string;
    StartLine: Integer;
    StartCharIndex: Integer;
    StopLine: Integer;
    StopCharIndex: Integer;
    Severity: Integer;
  end;

  {$SCOPEDENUMS ON}
  /// <summary>Spalte „Art“: Error (auch Bug), Warnung, Info (information und hint).</summary>
  TAtlasFindingKind = (Error, Warning, Info);
  TAtlasFindingCategory = (Bug, Vulnerability, CodeSmell, SecurityHotspot, Compiler, Other);
  /// <summary>Stufe einer Datei (#1108): Datei des oberen Editors, in der IDE geöffnet, nicht geöffnet.</summary>
  TAtlasFindingTier = (Active, Open, Closed);
  {$SCOPEDENUMS OFF}

  /// <summary>Ein Befund im Fenster „Atlas-Prüfung“ (#909); Spalte „Quelle“ liefert TAtlasIdeErrors.OriginText.
  /// </summary>
  TAtlasFinding = record
    FileName: string;
    Problem: TAtlasProblem;
    Kind: TAtlasFindingKind;
    Category: TAtlasFindingCategory;
    /// <summary>Betroffene Quelltextzeile ohne führenden und folgenden Leerraum; '' wenn unbekannt.</summary>
    LineText: string;
    /// <summary>Datei, Regel, Meldung und laufende Nummer: unabhängig von der Zeile.</summary>
    Key: string;
    /// <summary>Stufe der Datei (#1108); setzt TAtlasFindingsView aus den geöffneten Dateien.</summary>
    Tier: TAtlasFindingTier;
    /// <summary>"Unit1.pas:12:5" (1-basiert).</summary>
    function Location: string;
    /// <summary>Zeilentext, gekürzt auf AMax Zeichen mit „…“.</summary>
    function ShortLine(AMax: Integer): string;
    /// <summary>Regel-ID bzw. Meldungsnummer des Compilers.</summary>
    function Rule: string;
    /// <summary>Spalte „Compiler“ (#1024): "E2035", "E2034, E2035" oder "E2035 · Atlas + dcc" bei einem vom
    /// Build bestätigten Befund; '' ohne Code.</summary>
    function CompilerText: string;
    /// <summary>Meldung; ohne AShowCompilerCode (problems.showCompilerCode aus) ohne „(wie E2035)“.</summary>
    function MessageText(AShowCompilerCode: Boolean): string;
    /// <summary>AText ohne Leerraum außen, gekürzt auf AMax Zeichen mit „…“.</summary>
    class function Shorten(const AText: string; AMax: Integer): string; static;
  end;

  /// <summary>Spalten einer Editorzeile (1-basiert, Tabs aufgelöst), Last einschließlich;
  /// Last = MaxInt bis zum Zeilenende.</summary>
  TAtlasColumnSpan = record
    First: Integer;
    Last: Integer;
    /// <summary>Spalten AFirst bis ALast (einschließlich).</summary>
    class function Create(AFirst, ALast: Integer): TAtlasColumnSpan; static;
    /// <summary>Liegt die Spalte in einem der Bereiche?</summary>
    class function Contains(const ASpans: TArray<TAtlasColumnSpan>; AColumn: Integer): Boolean; static;
    /// <summary>Liegen alle Spalten AColumn .. AColumn + ACount - 1 in den Bereichen?</summary>
    class function Covers(const ASpans: TArray<TAtlasColumnSpan>; AColumn, ACount: Integer): Boolean; static;
  end;

  /// <summary>Zeilen von First bis Last (0-basiert, einschließlich) des Texts; Known = False: unbekannt.</summary>
  TAtlasLineRange = record
    Known: Boolean;
    First: Integer;
    Last: Integer;
    /// <summary>Bekannter Bereich der Zeilen AFirst bis ALast.</summary>
    class function Create(AFirst, ALast: Integer): TAtlasLineRange; static;
    /// <summary>Bereich, der nichts kennt.</summary>
    class function Unknown: TAtlasLineRange; static;
    /// <summary>Liegt die Zeile (0-basiert) im bekannten Bereich?</summary>
    function Contains(ALine: Integer): Boolean;
    /// <summary>Kleinster Bereich, der beide umfasst; ein unbekannter zählt nicht.</summary>
    function Union(const AOther: TAtlasLineRange): TAtlasLineRange;
  end;

  /// <summary>Sammelkorrektur (#1352) im Kontextmenü von „Atlas-Prüfung“; ein Modul stellt sie bereit (#1455, Modul
  /// Prüfregeln), das Fenster fragt laufende Module. Ohne Modul fehlt der Eintrag.</summary>
  IAtlasBulkFixer = interface
    ['{3B7E2D91-5A4C-4F68-9E13-C82D6A0F7B54}']
    /// <summary>Eintrag sichtbar (fix.bulk an).</summary>
    function CanFixAll: Boolean;
    /// <summary>Alle sicheren Treffer von ARule in den Dateien von AFindings (den angezeigten Befunden) korrigieren:
    /// Vorschau, dann die gewählten Dateien. Nur im Hauptthread.</summary>
    procedure FixAll(const ARule: string; const AFindings: TArray<TAtlasFinding>);
    /// <summary>Alle sicheren Treffer aller Regeln in AFileName korrigieren (#2571, „Alle behebbaren beheben“ in
    /// der Leiste oben im Editor): Vorschau, dann anwenden, ein Rückgängig-Schritt. Nur im Hauptthread.</summary>
    procedure FixUnit(const AFileName: string);
  end;

  /// <summary>Sichere Korrekturen von Compilermeldungen (#2618, #2631) im Fenster „Atlas-Prüfung“ und im Dialog
  /// „Erklären“; ein Modul stellt sie bereit (Modul Prüfregeln, wie IAtlasBulkFixer, daneben neu, damit der alte
  /// Vertrag bleibt). Ohne Modul fehlen die Knöpfe.</summary>
  IAtlasCompilerFixer = interface
    ['{F6BA3556-9F98-403B-8105-4E0E5B7D7196}']
    /// <summary>Eine sichere Korrektur zu einer Meldung (#2618): AAnswerJson im Format von atlas.server.fixFindings
    /// (TAtlasRuleExplanation.FixPreviewAnswer), ATitle benennt sie; Vorschau, dann anwenden (ein Rückgängig-Schritt).
    /// Nur im Hauptthread.</summary>
    procedure FixOne(const ATitle, AAnswerJson: string);
    /// <summary>Glühbirne und sichere Korrekturen für Compilermeldungen in der Meldungsliste (#2631) eingeschaltet
    /// (fix.compilerBulk).</summary>
    function CanFixMessages: Boolean;
    /// <summary>Welche der Compilermeldungen unter AFindings eine sichere Korrektur haben: Anfrage an den Server im
    /// Hintergrund, ADone danach im Hauptthread mit den Schlüsseln (TAtlasCompilerFixes.SafeKeys), nur solange das
    /// Modul läuft; ohne Meldungen, ohne Server oder mit der Einstellung aus sofort mit nil. Nur im Hauptthread.
    /// </summary>
    procedure ScanMessages(const AFindings: TArray<TAtlasFinding>; const ADone: TProc<TArray<string>>);
    /// <summary>Sichere Korrekturen der Compilermeldungen unter AFindings (alle Dateien): Vorschau mit Diff je Datei,
    /// dann die gewählten anwenden (ein Rückgängig-Schritt je Datei); ATitle benennt den Schritt. Nur im Hauptthread.
    /// </summary>
    procedure FixMessages(const ATitle: string; const AFindings: TArray<TAtlasFinding>);
  end;

implementation

uses
  System.Math;

{ TAtlasFinding }

function TAtlasFinding.Location: string;
begin
  Result := Format('%s:%d:%d', [ExtractFileName(FileName), Problem.StartLine + 1, Problem.StartCharacter + 1]);
end;

function TAtlasFinding.ShortLine(AMax: Integer): string;
begin
  Result := Shorten(LineText, AMax);
end;

function TAtlasFinding.Rule: string;
begin
  Result := Problem.Code;
end;

function TAtlasFinding.CompilerText: string;
begin
  Result := Problem.CompilerCodeText;
  if Problem.Confirmed then
  begin
    Result := Result + ' ' + #$00B7 + ' ' + TAtlasProblem.cConfirmedSource;
  end;
end;

function TAtlasFinding.MessageText(AShowCompilerCode: Boolean): string;
begin
  Result := Problem.Message;
  if not AShowCompilerCode then
  begin
    Result := TAtlasProblem.WithoutCompilerCode(Result);
  end;
end;

class function TAtlasFinding.Shorten(const AText: string; AMax: Integer): string;
begin
  Result := AText.Trim;
  if (AMax > 1) and (Length(Result) > AMax) then
  begin
    Result := Copy(Result, 1, AMax - 1).TrimRight + '…';
  end;
end;

{ TAtlasLineRange }

class function TAtlasLineRange.Create(AFirst, ALast: Integer): TAtlasLineRange;
begin
  Result.Known := True;
  Result.First := AFirst;
  Result.Last := ALast;
end;

class function TAtlasLineRange.Unknown: TAtlasLineRange;
begin
  Result := Default(TAtlasLineRange);
end;

function TAtlasLineRange.Contains(ALine: Integer): Boolean;
begin
  Result := Known and (ALine >= First) and (ALine <= Last);
end;

function TAtlasLineRange.Union(const AOther: TAtlasLineRange): TAtlasLineRange;
begin
  if not Known then
  begin
    Exit(AOther);
  end;
  if not AOther.Known then
  begin
    Exit(Self);
  end;
  Result := Create(Min(First, AOther.First), Max(Last, AOther.Last));
end;

{ TAtlasColumnSpan }

class function TAtlasColumnSpan.Create(AFirst, ALast: Integer): TAtlasColumnSpan;
begin
  Result.First := AFirst;
  Result.Last := ALast;
end;

class function TAtlasColumnSpan.Contains(const ASpans: TArray<TAtlasColumnSpan>; AColumn: Integer): Boolean;
var
  mSpan: TAtlasColumnSpan;
begin
  for mSpan in ASpans do
  begin
    if (AColumn >= mSpan.First) and (AColumn <= mSpan.Last) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TAtlasColumnSpan.Covers(const ASpans: TArray<TAtlasColumnSpan>; AColumn, ACount: Integer): Boolean;
var
  mColumn: Integer;
begin
  for mColumn := AColumn to AColumn + ACount - 1 do
  begin
    if not Contains(ASpans, mColumn) then
    begin
      Exit(False);
    end;
  end;
  Result := ACount > 0;
end;

end.
