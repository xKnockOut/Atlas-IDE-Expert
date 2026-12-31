/// <summary>Stellt die Entscheidungen der Änderungsmarken als IAtlasLineChangesPlan für das Hosting bereit.</summary>
/// <remarks>
/// Stellt die Entscheidungen der Änderungsmarken (Atlas.IDE.VersionControl.LineChanges.Internals.Plan) als
/// IAtlasLineChangesPlan für das Hosting bereit; reicht nur weiter.</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Providers.Plan;

interface

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.LineChanges.Contract;

type
  TAtlasLineChangesPlanProvider = class(TInterfacedObject, IAtlasLineChangesPlan)
  public
    /// <inheritdoc/>
    function Active(AGutter, ABlame, ADisabled: Boolean): Boolean;
    /// <inheritdoc/>
    function ComparesNow(AHeadOk, ABusy: Boolean; const AText, ACompared: string; AChangedAt, ANowMs: UInt64): Boolean;
    /// <inheritdoc/>
    function Fresh(AHeadOk: Boolean; const ACompared, AText: string; AHasLines: Boolean): Boolean;
    /// <inheritdoc/>
    function ReloadsForMessages(ABlameOk, ALoadedWithMessages, AWanted: Boolean): Boolean;
    /// <inheritdoc/>
    function EntryOf(const ALines: TArray<TAtlasVcsBlameLine>; ADiskLine: Integer): Integer;
    /// <inheritdoc/>
    function BarWidth(ARowHeight: Integer): Integer;
    /// <inheritdoc/>
    function DeletedSize(ARowHeight: Integer): Integer;
    /// <inheritdoc/>
    function MarkStillThere(const ARowFile, AViewFile: string; ARowTop, AViewTop, AChange,
      AHighChange: Integer): Boolean;
    /// <inheritdoc/>
    function OpensChange(ALeftButton, AModifier, AGutterOn, AFresh: Boolean): Boolean;
    /// <inheritdoc/>
    function BlameOnLine(AEnabled, ABlameOk, ASameFile, AFresh: Boolean; ACursorLine, ALine: Integer): Boolean;
    /// <inheritdoc/>
    function CommitShown(AUnsaved, AHasEntry, AUncommitted: Boolean): Boolean;
    /// <inheritdoc/>
    function ChangeTipStep(AInside, AEntered: Boolean): TAtlasChangeTipStep;
    /// <inheritdoc/>
    function BlameHoverStep(AInside, ATipShown: Boolean; ASince, ANowMs: UInt64): TAtlasBlameHoverStep;
  end;

implementation

uses
  Atlas.IDE.VersionControl.LineChanges.Internals.Plan;

{ TAtlasLineChangesPlanProvider }

function TAtlasLineChangesPlanProvider.Active(AGutter, ABlame, ADisabled: Boolean): Boolean;
begin
  Result := TAtlasLineChangesPlan.Active(AGutter, ABlame, ADisabled);
end;

function TAtlasLineChangesPlanProvider.ComparesNow(AHeadOk, ABusy: Boolean; const AText,
  ACompared: string; AChangedAt, ANowMs: UInt64): Boolean;
begin
  Result := TAtlasLineChangesPlan.ComparesNow(AHeadOk, ABusy, AText, ACompared, AChangedAt, ANowMs);
end;

function TAtlasLineChangesPlanProvider.Fresh(AHeadOk: Boolean; const ACompared,
  AText: string; AHasLines: Boolean): Boolean;
begin
  Result := TAtlasLineChangesPlan.Fresh(AHeadOk, ACompared, AText, AHasLines);
end;

function TAtlasLineChangesPlanProvider.ReloadsForMessages(ABlameOk, ALoadedWithMessages, AWanted: Boolean): Boolean;
begin
  Result := TAtlasLineChangesPlan.ReloadsForMessages(ABlameOk, ALoadedWithMessages, AWanted);
end;

function TAtlasLineChangesPlanProvider.EntryOf(const ALines: TArray<TAtlasVcsBlameLine>; ADiskLine: Integer): Integer;
begin
  Result := TAtlasLineChangesPlan.EntryOf(ALines, ADiskLine);
end;

function TAtlasLineChangesPlanProvider.BarWidth(ARowHeight: Integer): Integer;
begin
  Result := TAtlasLineChangesPlan.BarWidth(ARowHeight);
end;

function TAtlasLineChangesPlanProvider.DeletedSize(ARowHeight: Integer): Integer;
begin
  Result := TAtlasLineChangesPlan.DeletedSize(ARowHeight);
end;

function TAtlasLineChangesPlanProvider.MarkStillThere(const ARowFile, AViewFile: string; ARowTop, AViewTop,
  AChange, AHighChange: Integer): Boolean;
begin
  Result := TAtlasLineChangesPlan.MarkStillThere(ARowFile, AViewFile, ARowTop, AViewTop, AChange, AHighChange);
end;

function TAtlasLineChangesPlanProvider.OpensChange(ALeftButton, AModifier, AGutterOn, AFresh: Boolean): Boolean;
begin
  Result := TAtlasLineChangesPlan.OpensChange(ALeftButton, AModifier, AGutterOn, AFresh);
end;

function TAtlasLineChangesPlanProvider.BlameOnLine(AEnabled, ABlameOk, ASameFile, AFresh: Boolean; ACursorLine,
  ALine: Integer): Boolean;
begin
  Result := TAtlasLineChangesPlan.BlameOnLine(AEnabled, ABlameOk, ASameFile, AFresh, ACursorLine, ALine);
end;

function TAtlasLineChangesPlanProvider.CommitShown(AUnsaved, AHasEntry, AUncommitted: Boolean): Boolean;
begin
  Result := TAtlasLineChangesPlan.CommitShown(AUnsaved, AHasEntry, AUncommitted);
end;

function TAtlasLineChangesPlanProvider.ChangeTipStep(AInside, AEntered: Boolean): TAtlasChangeTipStep;
begin
  Result := TAtlasLineChangesPlan.ChangeTipStep(AInside, AEntered);
end;

function TAtlasLineChangesPlanProvider.BlameHoverStep(AInside, ATipShown: Boolean; ASince,
  ANowMs: UInt64): TAtlasBlameHoverStep;
begin
  Result := TAtlasLineChangesPlan.BlameHoverStep(AInside, ATipShown, ASince, ANowMs);
end;

end.
