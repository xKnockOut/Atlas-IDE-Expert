/// <summary>Entscheidungen der Issue-Kennungen im Editor, ohne IDE prüfbar; Regeln über IAtlasCodeLinkRules.</summary>
/// <remarks>
/// Entscheidungen der Issue-Kennungen im Editor (#1265) ohne IDE prüfbar (#1967); die IDE
/// (Atlas.IDE.Tracker.Issues.Hosting.CodeLinks) ruft sie über IAtlasCodeLinkRules und selbst nur Editor, Zeitgeber,
/// Maus und Menü:
/// - welche Dateien Kennungen zeigen und wann ein Stand neu gerechnet wird (Datei, Pufferstand, Muster);
/// - welche Zeile des Stands eine gezeichnete Zeile des Editors ist;
/// - welche Klicks Atlas vor dem Editor abfängt und welcher Befehl ein Strg+Klick ist.</remarks>
unit Atlas.IDE.Tracker.Issues.CodeLinkPlan;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CodeLinks;

type
  TAtlasCodeLinkPlan = class
  public const
    cMenuShow = cAtlasCodeLinkShow;
    cMenuBrowse = cAtlasCodeLinkBrowse;
    cMenuCopy = cAtlasCodeLinkCopy;
    cMenuStart = cAtlasCodeLinkStart;
  public
    /// <summary>Schlüssel des Musters: Tracker ATarget und Commit-Präfix ACommit.</summary>
    class function PatternKey(const ATarget: TAtlasTrackerTarget; const ACommit: string): string; static;
    /// <summary>Zeigt AFileName Kennungen (Pascal-Quelltext)?</summary>
    class function IsPascal(const AFileName: string): Boolean; static;
    /// <summary>Gilt der gemerkte Stand (AFileName, AVersion, APatternKey) noch für den Puffer ASnapshotFile mit
    /// ASnapshotVersion und das Muster AKey? Dateinamen ohne Groß-/Kleinschreibung.</summary>
    class function Unchanged(ASnapshotVersion: Cardinal; const ASnapshotFile, AKey: string; AVersion: Cardinal;
      const AFileName, APatternKey: string): Boolean; static;
    /// <summary>Zeile (0-basiert) von ALines, die der Editor als logische Zeile ALineNum (1-basiert) mit dem Text
    /// AText zeichnet; -1, wenn sie außerhalb liegt oder der Text (ohne Leerraum am Ende) abweicht.</summary>
    class function PaintedLine(ALineNum: Integer; const AText: string; const ALines: TArray<string>): Integer;
      static;
    /// <summary>Fängt Atlas den Klick ab? Strg+Linksklick oder Rechtsklick ohne Umschalt (Umschalt+Rechtsklick:
    /// Kontextmenü der IDE).</summary>
    class function Catches(ALeft, ARight, ACtrl, AShift: Boolean): Boolean; static;
    /// <summary>Befehl zum Strg+Klick: Vorschau, mit Umschalt der Browser.</summary>
    class function ClickCommand(AShift: Boolean): Integer; static;
  end;

  /// <summary>Regeln der Kennungen für den Editor (IAtlasCodeLinkRules) über TAtlasCodeLinks und
  /// TAtlasCodeLinkPlan; ohne Zustand.</summary>
  TAtlasCodeLinkRules = class(TInterfacedObject, IAtlasCodeLinkRules)
  public
    /// <inheritdoc/>
    function PatternFor(const ATarget: TAtlasTrackerTarget): TAtlasIssueKeyPattern;
    /// <inheritdoc/>
    function States(const ALines: TArray<string>): TArray<TAtlasCodeLinkState>;
    /// <inheritdoc/>
    function LineMatches(const APattern: TAtlasIssueKeyPattern; const ALine: string; AState: TAtlasCodeLinkState;
      const ACommitPattern: string): TArray<TAtlasIssueKeyMatch>;
    /// <inheritdoc/>
    function PatternKey(const ATarget: TAtlasTrackerTarget; const ACommit: string): string;
    /// <inheritdoc/>
    function IsPascal(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function Unchanged(ASnapshotVersion: Cardinal; const ASnapshotFile, AKey: string; AVersion: Cardinal;
      const AFileName, APatternKey: string): Boolean;
    /// <inheritdoc/>
    function PaintedLine(ALineNum: Integer; const AText: string; const ALines: TArray<string>): Integer;
    /// <inheritdoc/>
    function Catches(ALeft, ARight, ACtrl, AShift: Boolean): Boolean;
    /// <inheritdoc/>
    function ClickCommand(AShift: Boolean): Integer;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.PathKeys,
  Atlas.IDE.Tracker.Issues.Internals.CodeLinks;

class function TAtlasCodeLinkPlan.PatternKey(const ATarget: TAtlasTrackerTarget; const ACommit: string): string;
begin
  Result := ATarget.Provider + #1 + ATarget.Url + #1 + ATarget.Project + #1 + ACommit;
end;

class function TAtlasCodeLinkPlan.IsPascal(const AFileName: string): Boolean;
begin
  Result := MatchText(ExtractFileExt(AFileName), ['.pas', '.dpr', '.dpk', '.inc', '.lpr', '.pp']);
end;

class function TAtlasCodeLinkPlan.Unchanged(ASnapshotVersion: Cardinal; const ASnapshotFile, AKey: string;
  AVersion: Cardinal; const AFileName, APatternKey: string): Boolean;
begin
  Result := (ASnapshotVersion = AVersion) and TPathKeys.Same(ASnapshotFile, AFileName) and (AKey = APatternKey);
end;

class function TAtlasCodeLinkPlan.PaintedLine(ALineNum: Integer; const AText: string;
  const ALines: TArray<string>): Integer;
begin
  Result := ALineNum - 1;
  if (Result < 0) or (Result >= Length(ALines)) or (TrimRight(AText) <> TrimRight(ALines[Result])) then
  begin
    Result := -1;
  end;
end;

class function TAtlasCodeLinkPlan.Catches(ALeft, ARight, ACtrl, AShift: Boolean): Boolean;
begin
  Result := (ALeft and ACtrl) or (ARight and not AShift);
end;

class function TAtlasCodeLinkPlan.ClickCommand(AShift: Boolean): Integer;
begin
  Result := cMenuShow;
  if AShift then
  begin
    Result := cMenuBrowse;
  end;
end;

{ TAtlasCodeLinkRules }

function TAtlasCodeLinkRules.PatternFor(const ATarget: TAtlasTrackerTarget): TAtlasIssueKeyPattern;
begin
  Result := TAtlasCodeLinks.PatternFor(ATarget);
end;

function TAtlasCodeLinkRules.States(const ALines: TArray<string>): TArray<TAtlasCodeLinkState>;
begin
  Result := TAtlasCodeLinks.States(ALines);
end;

function TAtlasCodeLinkRules.LineMatches(const APattern: TAtlasIssueKeyPattern; const ALine: string;
  AState: TAtlasCodeLinkState; const ACommitPattern: string): TArray<TAtlasIssueKeyMatch>;
begin
  Result := TAtlasCodeLinks.LineMatches(APattern, ALine, AState, ACommitPattern);
end;

function TAtlasCodeLinkRules.PatternKey(const ATarget: TAtlasTrackerTarget; const ACommit: string): string;
begin
  Result := TAtlasCodeLinkPlan.PatternKey(ATarget, ACommit);
end;

function TAtlasCodeLinkRules.IsPascal(const AFileName: string): Boolean;
begin
  Result := TAtlasCodeLinkPlan.IsPascal(AFileName);
end;

function TAtlasCodeLinkRules.Unchanged(ASnapshotVersion: Cardinal; const ASnapshotFile, AKey: string;
  AVersion: Cardinal; const AFileName, APatternKey: string): Boolean;
begin
  Result := TAtlasCodeLinkPlan.Unchanged(ASnapshotVersion, ASnapshotFile, AKey, AVersion, AFileName, APatternKey);
end;

function TAtlasCodeLinkRules.PaintedLine(ALineNum: Integer; const AText: string; const ALines: TArray<string>):
  Integer;
begin
  Result := TAtlasCodeLinkPlan.PaintedLine(ALineNum, AText, ALines);
end;

function TAtlasCodeLinkRules.Catches(ALeft, ARight, ACtrl, AShift: Boolean): Boolean;
begin
  Result := TAtlasCodeLinkPlan.Catches(ALeft, ARight, ACtrl, AShift);
end;

function TAtlasCodeLinkRules.ClickCommand(AShift: Boolean): Integer;
begin
  Result := TAtlasCodeLinkPlan.ClickCommand(AShift);
end;

end.
