unit Atlas.IDE.Analysis.UnitSplit.Providers.Protocol;

// IAtlasUnitSplitProtocol (#2154) über TAtlasUnitSplitRules: So baut das Fenster „Unit aufteilen“ Argumente, liest
// Antworten und ändert die Zuordnung, ohne die Logik selbst einzubinden. Erzeugt von der Shell.

interface

uses
  Atlas.IDE.Analysis.UnitSplit.Contract;

type
  TAtlasUnitSplitProtocol = class(TInterfacedObject, IAtlasUnitSplitProtocol)
  public
    function Arguments(const AUri: string; const AModel: TAtlasUnitSplitModel; AWithGroups: Boolean): string;
    function Parse(const AAnswer: string; out AModel: TAtlasUnitSplitModel): Boolean;
    procedure MoveMember(var AModel: TAtlasUnitSplitModel; const AName: string; AGroup: Integer);
    function AddGroup(var AModel: TAtlasUnitSplitModel): Integer;
    procedure RenameGroup(var AModel: TAtlasUnitSplitModel; AGroup: Integer; const AUnitName: string);
    function Problem(const AModel: TAtlasUnitSplitModel; out AGroup: Integer): TAtlasUnitSplitProblem;
  end;

implementation

uses
  Atlas.IDE.Analysis.UnitSplit.Model;

{ TAtlasUnitSplitProtocol }

function TAtlasUnitSplitProtocol.Arguments(const AUri: string; const AModel: TAtlasUnitSplitModel;
  AWithGroups: Boolean): string;
begin
  Result := TAtlasUnitSplitRules.Arguments(AUri, AModel, AWithGroups);
end;

function TAtlasUnitSplitProtocol.Parse(const AAnswer: string; out AModel: TAtlasUnitSplitModel): Boolean;
begin
  Result := TAtlasUnitSplitRules.Parse(AAnswer, AModel);
end;

procedure TAtlasUnitSplitProtocol.MoveMember(var AModel: TAtlasUnitSplitModel; const AName: string; AGroup: Integer);
begin
  TAtlasUnitSplitRules.MoveMember(AModel, AName, AGroup);
end;

function TAtlasUnitSplitProtocol.AddGroup(var AModel: TAtlasUnitSplitModel): Integer;
begin
  Result := TAtlasUnitSplitRules.AddGroup(AModel);
end;

procedure TAtlasUnitSplitProtocol.RenameGroup(var AModel: TAtlasUnitSplitModel; AGroup: Integer;
  const AUnitName: string);
begin
  TAtlasUnitSplitRules.RenameGroup(AModel, AGroup, AUnitName);
end;

function TAtlasUnitSplitProtocol.Problem(const AModel: TAtlasUnitSplitModel;
  out AGroup: Integer): TAtlasUnitSplitProblem;
begin
  Result := TAtlasUnitSplitRules.Problem(AModel, AGroup);
end;

end.
