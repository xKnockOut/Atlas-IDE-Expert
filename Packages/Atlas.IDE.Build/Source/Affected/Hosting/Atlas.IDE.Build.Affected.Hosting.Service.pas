unit Atlas.IDE.Build.Affected.Hosting.Service;

// „Betroffene bauen“ (#565): fragt den Server (atlas.server.groupAffected) nach den Projekten der geöffneten
// Gruppe, die seit ihrem letzten erfolgreichen Build eine geänderte Unit enthalten oder von einem betroffenen Package
// abhängen, zeigt sie mit dem Grund je Projekt zur Auswahl und baut die gewählten in der Reihenfolge des Servers
// (Packages zuerst). Ist nichts betroffen, meldet sie „nichts zu tun“ statt eines Builds. Nur im Hauptthread.

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Build.Affected.Contract;

type
  TAtlasAffectedService = class
  private
    FServices: TAtlasAffectedServices;
    function Arguments(const AGroup: string): string;
    procedure Answered(const AAnswer: string);
    procedure Offer(const AProjects: TArray<TAtlasAffectedProject>; ATotal: Integer);
    procedure BuildChosen(const AFiles: TArray<string>; ATotal: Integer);
    procedure ReportNothing(const APending: TArray<string>);
  public
    constructor Create(const AServices: TAtlasAffectedServices);
    /// <summary>Ermittelt die betroffenen Projekte und fragt, was gebaut wird.</summary>
    procedure Run;
    /// <summary>Liest die betroffenen Projekte aus der Antwort des Servers; leer ohne.</summary>
    class function ReadProjects(AAnswer: TJSONObject): TArray<TAtlasAffectedProject>; static;
    /// <summary>Der Grund eines Projekts als Text („Foo.pas geändert“, „hängt von Core ab“).</summary>
    class function ReasonText(const AProject: TAtlasAffectedProject): string; static;
  end;

implementation

uses
  Atlas.Text.Json,
  Atlas.IDE.Build.Affected.Hosting.Texts;

const
  cListSeparator = ', ';

const
  cReasonTexts: array[TAtlasAffectedReason] of TAtlasAffectedTextId = (
    TAtlasAffectedTextId.ReasonUnits, TAtlasAffectedTextId.ReasonOptions, TAtlasAffectedTextId.ReasonNever,
    TAtlasAffectedTextId.ReasonDependsOn);

function ReasonOf(const AName: string): TAtlasAffectedReason;
begin
  if SameText(AName, 'options') then
  begin
    Result := TAtlasAffectedReason.OptionsChanged;
  end
  else if SameText(AName, 'never') then
  begin
    Result := TAtlasAffectedReason.NeverBuilt;
  end
  else if SameText(AName, 'dependsOn') then
  begin
    Result := TAtlasAffectedReason.DependsOn;
  end
  else
  begin
    Result := TAtlasAffectedReason.UnitsChanged;
  end;
end;

function Joined(const AItems: TArray<string>): string;
begin
  Result := string.Join(cListSeparator, AItems);
end;

{ TAtlasAffectedService }

constructor TAtlasAffectedService.Create(const AServices: TAtlasAffectedServices);
begin
  inherited Create;
  FServices := AServices;
end;

class function TAtlasAffectedService.ReadProjects(AAnswer: TJSONObject): TArray<TAtlasAffectedProject>;
var
  mItem: TJSONObject;
  mProject: TAtlasAffectedProject;
begin
  Result := nil;
  for mItem in TJsonRead.Objects(AAnswer, 'affected') do
  begin
    mProject.FileName := TJsonRead.Text(mItem, 'file');
    mProject.Name := TJsonRead.Text(mItem, 'name');
    mProject.Reason := ReasonOf(TJsonRead.Text(mItem, 'reason'));
    mProject.Detail := TJsonRead.Text(mItem, 'detail');
    Result := Result + [mProject];
  end;
end;

class function TAtlasAffectedService.ReasonText(const AProject: TAtlasAffectedProject): string;
begin
  Result := TAtlasAffectedTexts.Fmt(cReasonTexts[AProject.Reason], [AProject.Detail]);
end;

function TAtlasAffectedService.Arguments(const AGroup: string): string;
begin
  Result := '[{"groupFile":' + TJsonText.Quote(AGroup) + ',"compiler":' + TJsonText.Quote(FServices.Compiler()) +
    ',"projects":' + FServices.Targets() + '}]';
end;

procedure TAtlasAffectedService.ReportNothing(const APending: TArray<string>);
begin
  if Length(APending) > 0 then
  begin
    FServices.Message(TAtlasAffectedTexts.Fmt(TAtlasAffectedTextId.NotReady, [Joined(APending)]));
  end
  else
  begin
    FServices.Message(TAtlasAffectedTexts.Text(TAtlasAffectedTextId.NothingToDo));
  end;
end;

procedure TAtlasAffectedService.BuildChosen(const AFiles: TArray<string>; ATotal: Integer);
var
  mNames: TArray<string>;
  mFile: string;
begin
  mNames := nil;
  for mFile in AFiles do
  begin
    mNames := mNames + [ChangeFileExt(ExtractFileName(mFile), '')];
  end;
  if FServices.Build(AFiles) then
  begin
    FServices.Message(TAtlasAffectedTexts.Fmt(TAtlasAffectedTextId.Started, [Length(AFiles), ATotal, Joined(mNames)]));
  end
  else
  begin
    FServices.Message(TAtlasAffectedTexts.Text(TAtlasAffectedTextId.StartFailed));
  end;
end;

procedure TAtlasAffectedService.Offer(const AProjects: TArray<TAtlasAffectedProject>; ATotal: Integer);
begin
  // Die Frage ist modal: nicht im Rückruf des Servers, sondern danach im Hauptthread.
  FServices.Defer(
    procedure
    var
      mFiles: TArray<string>;
    begin
      mFiles := FServices.Choose(AProjects);
      if Length(mFiles) > 0 then
      begin
        BuildChosen(mFiles, ATotal);
      end;
    end);
end;

procedure TAtlasAffectedService.Answered(const AAnswer: string);
var
  mRoot: TJSONObject;
  mProjects: TArray<TAtlasAffectedProject>;
  mPending: TArray<string>;
  mTotal: Integer;
begin
  mRoot := TJsonRead.ParseObject(AAnswer);
  if mRoot = nil then
  begin
    FServices.Message(TAtlasAffectedTexts.Text(TAtlasAffectedTextId.AnswerInvalid));
    Exit;
  end;
  try
    mProjects := ReadProjects(mRoot);
    mPending := TJsonRead.Strings(mRoot, 'pending');
    mTotal := TJsonRead.Int(mRoot, 'total');
  finally
    mRoot.Free;
  end;
  if Length(mProjects) = 0 then
  begin
    ReportNothing(mPending);
    Exit;
  end;
  if Length(mPending) > 0 then
  begin
    FServices.Message(TAtlasAffectedTexts.Fmt(TAtlasAffectedTextId.Pending, [Joined(mPending)]));
  end;
  Offer(mProjects, mTotal);
end;

procedure TAtlasAffectedService.Run;
var
  mGroup: string;
begin
  mGroup := FServices.GroupFile();
  if mGroup = '' then
  begin
    FServices.Message(TAtlasAffectedTexts.Text(TAtlasAffectedTextId.NoGroup));
    Exit;
  end;
  if not FServices.Run(Arguments(mGroup),
    procedure(AAnswer: string)
    begin
      Answered(AAnswer);
    end) then
  begin
    FServices.Message(TAtlasAffectedTexts.Text(TAtlasAffectedTextId.ServerUnavailable));
  end;
end;

end.
