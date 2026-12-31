/// <summary>Texte der Projektaufgaben für die Shell: Register, Frage nach der Zustimmung, Auslöser und Ergebnis.
/// </summary>
/// <remarks>
/// Setzt IAtlasTaskTexts aus den Texten des Features zusammen (Atlas.IDE.Build.Tasks.Internals.Texts).</remarks>
unit Atlas.IDE.Build.Tasks.Providers.Texts;

interface

uses
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Contract.Texts;

type
  TAtlasTaskShellTexts = class(TInterfacedObject, IAtlasTaskTexts)
  public
    /// <inheritdoc/>
    function Output: TAtlasTaskOutputTexts;
    /// <inheritdoc/>
    function TrustTitle: string;
    /// <inheritdoc/>
    function TrustQuestion(const ATask: TAtlasTaskDefinition; AKind: TAtlasTaskTrustKind): string;
    /// <inheritdoc/>
    function TrustCaptions: TAtlasTaskTrustCaptions;
    /// <inheritdoc/>
    function SaveTrigger(const AFiles: TArray<string>): string;
    /// <inheritdoc/>
    function LastResult(const ARun: TAtlasTaskRun): string;
    /// <inheritdoc/>
    function TasksOff: string;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.Tasks.Internals.Runs,
  Atlas.IDE.Build.Tasks.Internals.Texts;

{ TAtlasTaskShellTexts }

function TAtlasTaskShellTexts.Output: TAtlasTaskOutputTexts;
begin
  Result := Default(TAtlasTaskOutputTexts);
  Result.Group :=
    function: string
    begin
      Result := TAtlasTasksTexts.Text(TAtlasTasksTextId.Group);
    end;
  Result.Running :=
    function(AName, ACommandLine: string): string
    begin
      Result := TAtlasTaskTexts.Running(AName, ACommandLine);
    end;
  Result.Header :=
    function(ARun: TAtlasTaskRun; ATimeoutSec: Integer): string
    begin
      Result := TAtlasTaskTexts.Header(ARun, ATimeoutSec);
    end;
  Result.MoreLines :=
    function(ACount: Integer): string
    begin
      Result := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.MoreLines, [ACount]);
    end;
end;

function TAtlasTaskShellTexts.TrustTitle: string;
begin
  Result := TAtlasTasksTexts.Text(TAtlasTasksTextId.TrustTitle);
end;

/// <summary>Auslöser einer selbst startenden Aufgabe in der Frage (F-13).</summary>
function TrustKindText(AKind: TAtlasTaskTrustKind): string;
begin
  case AKind of
    TAtlasTaskTrustKind.BeforeBuild:
      Result := TAtlasTasksTexts.Text(TAtlasTasksTextId.TrustKindBeforeBuild);
    TAtlasTaskTrustKind.StartProfile:
      Result := TAtlasTasksTexts.Text(TAtlasTasksTextId.TrustKindStartProfile);
  else
    Result := TAtlasTasksTexts.Text(TAtlasTasksTextId.TrustKindSave);
  end;
end;

function TAtlasTaskShellTexts.TrustQuestion(const ATask: TAtlasTaskDefinition; AKind: TAtlasTaskTrustKind): string;
begin
  Result := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.TrustQuestion, [ATask.Name, TrustKindText(AKind), ATask.Command,
    string.Join(' ', ATask.Args), ATask.Cwd]);
end;

function TAtlasTaskShellTexts.TrustCaptions: TAtlasTaskTrustCaptions;
begin
  Result[TAtlasTaskTrustAnswer.Allow] := TAtlasTasksTexts.Text(TAtlasTasksTextId.TrustAllow);
  Result[TAtlasTaskTrustAnswer.NotNow] := TAtlasTasksTexts.Text(TAtlasTasksTextId.TrustNotNow);
  Result[TAtlasTaskTrustAnswer.Never] := TAtlasTasksTexts.Text(TAtlasTasksTextId.TrustNever);
end;

function TAtlasTaskShellTexts.SaveTrigger(const AFiles: TArray<string>): string;
begin
  Result := TAtlasTaskTexts.SaveTrigger(AFiles);
end;

function TAtlasTaskShellTexts.LastResult(const ARun: TAtlasTaskRun): string;
begin
  Result := TAtlasTaskTexts.LastResult(TAtlasTaskLastRun.From(ARun), True);
end;

function TAtlasTaskShellTexts.TasksOff: string;
begin
  Result := TAtlasTasksTexts.Text(TAtlasTasksTextId.WelcomeQuickReasonOff);
end;

end.
