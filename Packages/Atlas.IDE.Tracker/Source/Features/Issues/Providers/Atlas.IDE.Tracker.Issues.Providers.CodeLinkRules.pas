/// <summary>Regeln der Issue-Kennungen im Editor hinter IAtlasCodeLinkRules.</summary>
/// <remarks>
/// Reicht an TAtlasCodeLinkPlan und TAtlasCodeLinks weiter; beide bleiben im Feature.</remarks>
unit Atlas.IDE.Tracker.Issues.Providers.CodeLinkRules;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CodeLinks;

type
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
  Atlas.IDE.Tracker.Issues.Internals.CodeLinkPlan,
  Atlas.IDE.Tracker.Issues.Internals.CodeLinks;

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
