unit Atlas.IDE.Rules.Ownership.Providers.Logic;

// IAtlasOwnershipLogic (Atlas.IDE.Rules.Ownership.Contract) über Atlas.IDE.Rules.Ownership.Marks und .Plan. Die
// Shell des Moduls erzeugt sie und reicht sie der Marke im Editor (#1877).

interface

uses
  Atlas.IDE.Rules.Ownership.Contract;

type
  TAtlasOwnershipLogic = class(TInterfacedObject, IAtlasOwnershipLogic)
  public
    function Arguments(const AUri: string): string;
    function Parse(const AJson: string): TArray<TAtlasOwnershipMark>;
    function Visible(const AMarks: TArray<TAtlasOwnershipMark>; AOnlyProblems: Boolean): TArray<TAtlasOwnershipMark>;
    function AtLine(const AMarks: TArray<TAtlasOwnershipMark>; ALine: Integer;
      const ALineText: string): TArray<TAtlasOwnershipMark>;
    function LineCaption(const AMarks: TArray<TAtlasOwnershipMark>; const ATexts: TAtlasOwnershipTexts): string;
    function LineTone(const AMarks: TArray<TAtlasOwnershipMark>): TAtlasOwnershipTone;
    function JumpLine(const AMarks: TArray<TAtlasOwnershipMark>): Integer;
    function TipTitle(const AMarks: TArray<TAtlasOwnershipMark>; const ATexts: TAtlasOwnershipTexts): string;
    function TipText(const AMarks: TArray<TAtlasOwnershipMark>; const ATexts: TAtlasOwnershipTexts): string;
    function Wanted(AEnabled, AHints, ADisabled: Boolean): Boolean;
    function MarksFile(const AFileName: string): Boolean;
    function ClickJumps(ALeftButton, AModifier, AHasHits, AWanted: Boolean): Boolean;
    function ForgetsHits(AHasHits: Boolean; AFirstTopRow, ATopRow: Integer): Boolean;
    function SameLine(const ALines: TArray<Integer>; ALine: Integer): Integer;
    function TipStep(AInside, ATipShown: Boolean; ASince, ANowMs, ADelayMs: UInt64): TAtlasOwnershipTipStep;
  end;

implementation

uses
  Atlas.IDE.Rules.Ownership.Marks,
  Atlas.IDE.Rules.Ownership.Plan;

{ TAtlasOwnershipLogic }

function TAtlasOwnershipLogic.Arguments(const AUri: string): string;
begin
  Result := TAtlasOwnershipMarks.Arguments(AUri);
end;

function TAtlasOwnershipLogic.Parse(const AJson: string): TArray<TAtlasOwnershipMark>;
begin
  Result := TAtlasOwnershipMarks.Parse(AJson);
end;

function TAtlasOwnershipLogic.Visible(const AMarks: TArray<TAtlasOwnershipMark>;
  AOnlyProblems: Boolean): TArray<TAtlasOwnershipMark>;
begin
  Result := TAtlasOwnershipMarks.Visible(AMarks, AOnlyProblems);
end;

function TAtlasOwnershipLogic.AtLine(const AMarks: TArray<TAtlasOwnershipMark>; ALine: Integer;
  const ALineText: string): TArray<TAtlasOwnershipMark>;
begin
  Result := TAtlasOwnershipMarks.AtLine(AMarks, ALine, ALineText);
end;

function TAtlasOwnershipLogic.LineCaption(const AMarks: TArray<TAtlasOwnershipMark>;
  const ATexts: TAtlasOwnershipTexts): string;
begin
  Result := TAtlasOwnershipMarks.LineCaption(AMarks, ATexts);
end;

function TAtlasOwnershipLogic.LineTone(const AMarks: TArray<TAtlasOwnershipMark>): TAtlasOwnershipTone;
begin
  Result := TAtlasOwnershipMarks.LineTone(AMarks);
end;

function TAtlasOwnershipLogic.JumpLine(const AMarks: TArray<TAtlasOwnershipMark>): Integer;
begin
  Result := TAtlasOwnershipMarks.JumpLine(AMarks);
end;

function TAtlasOwnershipLogic.TipTitle(const AMarks: TArray<TAtlasOwnershipMark>;
  const ATexts: TAtlasOwnershipTexts): string;
begin
  Result := TAtlasOwnershipMarks.TipTitle(AMarks, ATexts);
end;

function TAtlasOwnershipLogic.TipText(const AMarks: TArray<TAtlasOwnershipMark>;
  const ATexts: TAtlasOwnershipTexts): string;
begin
  Result := TAtlasOwnershipMarks.TipText(AMarks, ATexts);
end;

function TAtlasOwnershipLogic.Wanted(AEnabled, AHints, ADisabled: Boolean): Boolean;
begin
  Result := TAtlasOwnershipPlan.Wanted(AEnabled, AHints, ADisabled);
end;

function TAtlasOwnershipLogic.MarksFile(const AFileName: string): Boolean;
begin
  Result := TAtlasOwnershipPlan.MarksFile(AFileName);
end;

function TAtlasOwnershipLogic.ClickJumps(ALeftButton, AModifier, AHasHits, AWanted: Boolean): Boolean;
begin
  Result := TAtlasOwnershipPlan.ClickJumps(ALeftButton, AModifier, AHasHits, AWanted);
end;

function TAtlasOwnershipLogic.ForgetsHits(AHasHits: Boolean; AFirstTopRow, ATopRow: Integer): Boolean;
begin
  Result := TAtlasOwnershipPlan.ForgetsHits(AHasHits, AFirstTopRow, ATopRow);
end;

function TAtlasOwnershipLogic.SameLine(const ALines: TArray<Integer>; ALine: Integer): Integer;
begin
  Result := TAtlasOwnershipPlan.SameLine(ALines, ALine);
end;

function TAtlasOwnershipLogic.TipStep(AInside, ATipShown: Boolean;
  ASince, ANowMs, ADelayMs: UInt64): TAtlasOwnershipTipStep;
begin
  Result := TAtlasOwnershipPlan.TipStep(AInside, ATipShown, ASince, ANowMs, ADelayMs);
end;

end.
