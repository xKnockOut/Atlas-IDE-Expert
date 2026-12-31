/// <summary>Ablauf von „Betroffene bauen“: fragt den Server nach den betroffenen Projekten der Gruppe, bietet sie zur
/// Auswahl an und baut die gewählten.</summary>
/// <remarks>
/// „Betroffene bauen“ (#565): fragt den Server (atlas.server.groupAffected) nach den Projekten der geöffneten
/// Gruppe, die seit ihrem letzten erfolgreichen Build eine geänderte Unit enthalten oder von einem betroffenen Package
/// abhängen, zeigt sie mit dem Grund je Projekt zur Auswahl und baut die gewählten in der Reihenfolge des Servers
/// (Packages zuerst). Ist nichts betroffen, meldet sie „nichts zu tun“ statt eines Builds. Argumente und Antwort des
/// Befehls übersetzt der Dienst Logic (IAtlasAffectedLogic). Nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.Build.Affected.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Affected.Contract;

type
  TAtlasAffectedService = class
  private
    FServices: TAtlasAffectedServices;
    /// <summary>Wertet die Antwort des Servers aus: ungültig, nichts betroffen oder Projekte zur Auswahl.</summary>
    procedure Answered(const AAnswer: string);
    /// <summary>Zeigt die betroffenen Projekte im Hauptthread zur Auswahl an (verzögert, nicht im Rückruf des Servers);
    /// ATotal ist die Zahl der Projekte der Gruppe.</summary>
    procedure Offer(const AProjects: TArray<TAtlasAffectedProject>; ATotal: Integer);
    /// <summary>Baut die gewählten Projekte AFiles und meldet Erfolg oder Abbruch mit ihren Namen.</summary>
    procedure BuildChosen(const AFiles: TArray<string>; ATotal: Integer);
    /// <summary>Meldet, dass nichts zu bauen ist, oder nennt die Projekte APending, die der Server noch nicht
    /// beurteilen kann.</summary>
    procedure ReportNothing(const APending: TArray<string>);
  public
    /// <summary>Merkt die Dienste der IDE.</summary>
    constructor Create(const AServices: TAtlasAffectedServices);
    /// <summary>Ermittelt die betroffenen Projekte und fragt, was gebaut wird.</summary>
    procedure Run;
    /// <summary>Der Grund eines Projekts als Text („Foo.pas geändert“, „hängt von Core ab“).</summary>
    class function ReasonText(const AProject: TAtlasAffectedProject): string; static;
  end;

implementation

uses
  Atlas.IDE.Build.Affected.Hosting.Texts;

const
  cListSeparator = ', ';

const
  cReasonTexts: array[TAtlasAffectedReason] of TAtlasAffectedTextId = (
    TAtlasAffectedTextId.ReasonUnits, TAtlasAffectedTextId.ReasonOptions, TAtlasAffectedTextId.ReasonNever,
    TAtlasAffectedTextId.ReasonDependsOn);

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

class function TAtlasAffectedService.ReasonText(const AProject: TAtlasAffectedProject): string;
begin
  Result := TAtlasAffectedTexts.Fmt(cReasonTexts[AProject.Reason], [AProject.Detail]);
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
  mAnswer: TAtlasAffectedAnswer;
begin
  if not FServices.Logic.Read(AAnswer, mAnswer) then
  begin
    FServices.Message(TAtlasAffectedTexts.Text(TAtlasAffectedTextId.AnswerInvalid));
    Exit;
  end;
  if Length(mAnswer.Projects) = 0 then
  begin
    ReportNothing(mAnswer.Pending);
    Exit;
  end;
  if Length(mAnswer.Pending) > 0 then
  begin
    FServices.Message(TAtlasAffectedTexts.Fmt(TAtlasAffectedTextId.Pending, [Joined(mAnswer.Pending)]));
  end;
  Offer(mAnswer.Projects, mAnswer.Total);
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
  if not FServices.Run(FServices.Logic.Arguments(mGroup, FServices.Compiler(), FServices.Targets()),
    procedure(AAnswer: string)
    begin
      Answered(AAnswer);
    end) then
  begin
    FServices.Message(TAtlasAffectedTexts.Text(TAtlasAffectedTextId.ServerUnavailable));
  end;
end;

end.
