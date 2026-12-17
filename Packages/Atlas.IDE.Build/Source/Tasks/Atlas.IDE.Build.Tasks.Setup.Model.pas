/// <summary>Projektaufgaben einrichten, Teil ohne VCL: der Stand des Dialogs.</summary>
/// <remarks>
/// Projektaufgaben einrichten (#2298), Teil ohne VCL: der Stand des Dialogs. Welche Kandidaten angehakt sind, welche
/// Gruppe und welches Muster sie bekommen, welches Ziel gilt und ob „vor dem Build: warn“ gesetzt ist. Der Dialog
/// (Atlas.IDE.Build.Tasks.Hosting.SetupDialog) zeigt ihn nur an; Auswahl, Vorschau und Knopf-Aufschrift ergeben sich
/// hier. Kandidaten, deren Name es schon gibt, sind nicht wählbar.</remarks>
unit Atlas.IDE.Build.Tasks.Setup.Model;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Setup.Contract,
  Atlas.IDE.Build.Tasks.Setup.Flow;

type
  TAtlasTaskSetupModel = class(TInterfacedObject, IAtlasTaskSetupModel)
  private
    FPlan: TAtlasTaskSetupPlan;
    FCandidates: TAtlasTaskCandidates;
    FChecked: TArray<Boolean>;
    FTarget: Integer;
    FBeforeBuildWarn: Boolean;
  public
    /// <summary>Vorab angehakt sind die neuen Prüfungen, Tests und Builds ohne Pflichtparameter.</summary>
    constructor Create(const APlan: TAtlasTaskSetupPlan);
    /// <inheritdoc/>
    function Count: Integer;
    /// <inheritdoc/>
    function Candidate(AIndex: Integer): TAtlasTaskCandidate;
    /// <summary>Gibt es den Namen noch nicht?</summary>
    function IsNew(AIndex: Integer): Boolean;
    /// <inheritdoc/>
    function Checked(AIndex: Integer): Boolean;
    /// <inheritdoc/>
    procedure SetChecked(AIndex: Integer; AValue: Boolean);
    /// <inheritdoc/>
    procedure SetGroup(AIndex: Integer; AGroup: TAtlasTaskGroup);
    /// <inheritdoc/>
    procedure SetMatcher(AIndex: Integer; AKind: TAtlasTaskMatcherKind);
    /// <inheritdoc/>
    function Selected: TAtlasTaskCandidates;
    /// <inheritdoc/>
    function SelectedCount: Integer;
    /// <inheritdoc/>
    function HasSelectedCheck: Boolean;
    /// <inheritdoc/>
    function CanApply: Boolean;
    /// <inheritdoc/>
    function Preview: string;
    /// <inheritdoc/>
    function GetTarget: Integer;
    /// <summary>Ein Index außerhalb von Plan.Targets bleibt ohne Wirkung.</summary>
    procedure SetTarget(AValue: Integer);
    /// <inheritdoc/>
    function GetBeforeBuildWarn: Boolean;
    /// <inheritdoc/>
    procedure SetBeforeBuildWarn(AValue: Boolean);
    /// <summary>Plan, aus dem die Kandidaten und Ziele stammen.</summary>
    property Plan: TAtlasTaskSetupPlan read FPlan;
    /// <summary>Index des Ziels in Plan.Targets.</summary>
    property Target: Integer read GetTarget write SetTarget;
    /// <inheritdoc/>
    property BeforeBuildWarn: Boolean read GetBeforeBuildWarn write SetBeforeBuildWarn;
  end;

implementation

uses
  Atlas.IDE.Build.Tasks.Setup.Candidates;

{ TAtlasTaskSetupModel }

constructor TAtlasTaskSetupModel.Create(const APlan: TAtlasTaskSetupPlan);
var
  mIndex: Integer;
begin
  inherited Create;
  FPlan := APlan;
  FCandidates := Copy(APlan.Candidates);
  SetLength(FChecked, Length(FCandidates));
  for mIndex := 0 to High(FCandidates) do
  begin
    FChecked[mIndex] := FPlan.IsNew(FCandidates[mIndex].Name) and
      TAtlasTaskCandidateSearch.SelectedByDefault(FCandidates[mIndex]);
  end;
end;

function TAtlasTaskSetupModel.GetTarget: Integer;
begin
  Result := FTarget;
end;

procedure TAtlasTaskSetupModel.SetTarget(AValue: Integer);
begin
  if (AValue >= 0) and (AValue < Length(FPlan.Targets)) then
  begin
    FTarget := AValue;
  end;
end;

function TAtlasTaskSetupModel.GetBeforeBuildWarn: Boolean;
begin
  Result := FBeforeBuildWarn;
end;

procedure TAtlasTaskSetupModel.SetBeforeBuildWarn(AValue: Boolean);
begin
  FBeforeBuildWarn := AValue;
end;

function TAtlasTaskSetupModel.Count: Integer;
begin
  Result := Length(FCandidates);
end;

function TAtlasTaskSetupModel.Candidate(AIndex: Integer): TAtlasTaskCandidate;
begin
  Result := FCandidates[AIndex];
end;

function TAtlasTaskSetupModel.IsNew(AIndex: Integer): Boolean;
begin
  Result := FPlan.IsNew(FCandidates[AIndex].Name);
end;

function TAtlasTaskSetupModel.Checked(AIndex: Integer): Boolean;
begin
  Result := FChecked[AIndex];
end;

procedure TAtlasTaskSetupModel.SetChecked(AIndex: Integer; AValue: Boolean);
begin
  FChecked[AIndex] := AValue and IsNew(AIndex);
end;

procedure TAtlasTaskSetupModel.SetGroup(AIndex: Integer; AGroup: TAtlasTaskGroup);
begin
  FCandidates[AIndex].Group := AGroup;
end;

procedure TAtlasTaskSetupModel.SetMatcher(AIndex: Integer; AKind: TAtlasTaskMatcherKind);
begin
  FCandidates[AIndex].Matcher := AKind;
end;

function TAtlasTaskSetupModel.Selected: TAtlasTaskCandidates;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(FCandidates) do
  begin
    if FChecked[mIndex] and IsNew(mIndex) then
    begin
      Result := Result + [FCandidates[mIndex]];
    end;
  end;
end;

function TAtlasTaskSetupModel.SelectedCount: Integer;
begin
  Result := Length(Selected);
end;

function TAtlasTaskSetupModel.HasSelectedCheck: Boolean;
var
  mCandidate: TAtlasTaskCandidate;
begin
  Result := False;
  for mCandidate in Selected do
  begin
    if mCandidate.Group = TAtlasTaskGroup.Check then
    begin
      Result := True;
    end;
  end;
end;

function TAtlasTaskSetupModel.CanApply: Boolean;
begin
  Result := SelectedCount > 0;
end;

function TAtlasTaskSetupModel.Preview: string;
begin
  Result := TAtlasTaskSetup.Preview(FPlan, Selected, FBeforeBuildWarn);
end;

end.
